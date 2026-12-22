#!/bin/zsh
# 脚本自述：
# - 脚本名称：ManageExtension.zsh（App 内部后台管理器）
# - 核心用途：一个入口管理本功能的安装 / 更新、卸载与构建产物清理。
# - 影响范围：当前用户 Finder 菜单、对应构建产物与专用功能配置；保留源码和业务数据。
# - 运行提示：直接打开 GUI，在面板选择安装 / 更新或卸载；底部实时日志允许复制。
# shell: zsh

# 保留原始路径字节；提示符展开在 C locale 会把中文转成可视转义。
# JOBS_SOURCE_LAYOUT_V1：源码同名包装与发布旧平铺目录分别解析，不改变运行时资源名。
# 保留实际文件路径；只有源码同名包装才向上还原原资源目录。
jobs_layout_directory() {
  local file="${1:A}" directory="${1:A:h}" levels="${2:-0}"
  [[ "${directory:t}" != "${file:t}" ]] || directory="${directory:h}"
  while (( levels > 0 )); do
    directory="${directory:h}"
    (( levels -= 1 ))
  done
  print -r -- "$directory"
}
# 优先兼容已发布的平铺文件，再尝试源码中的同名包装；不跟随链接文件。
jobs_layout_file() {
  local file="$1" directory="${1:h}" name="${1:t}" candidate="" prefixed=""
  if [[ -f "$file" && ! -L "$file" ]]; then
    print -r -- "$file"
    return 0
  fi
  case "$name" in
    EnableFinderExtension.zsh) prefixed="【MacOS@Xcode】$name" ;;
    *.zsh|*.command|*.sh) [[ "$name" == '【MacOS'* ]] && prefixed="$name" || prefixed="【MacOS】$name" ;;
    *.jxa) prefixed="$name" ;;
    *) print -r -- "$file"; return 0 ;;
  esac
  [[ "${directory:t}" != "$name" ]] || directory="${directory:h}"
  candidate="$directory/$prefixed/$prefixed"
  if [[ ! -L "$directory/$prefixed" && -f "$candidate" && ! -L "$candidate" ]]; then
    print -r -- "$candidate"
  else
    print -r -- "$file"
  fi
}

MANAGER_SCRIPT_SOURCE="${${${funcsourcetrace[1]:-}%:*}:-$0}"

# >>> Jobs terminal style protection v1 >>>
# 临时保护当前终端配色，业务进程自行管理原有退出清理。
jobs_terminal_style_run() {
    # 无法可靠保存原色时，沿用脚本已有的纯文本约定。
    jobs_terminal_style_plain() {
        PLAIN_OUTPUT=1
        NO_COLOR=1
        FORCE_COLOR=0
        CLICOLOR=0
        ANSI_COLORS_DISABLED=1
        npm_config_color=false
        export PLAIN_OUTPUT NO_COLOR FORCE_COLOR CLICOLOR ANSI_COLORS_DISABLED npm_config_color
        if "$@"; then
            jobs_style_exit_status=0
        else
            jobs_style_exit_status=$?
        fi
        exit "$jobs_style_exit_status"
    }
    if [ ! -t 0 ] || [ ! -t 1 ] || [ -z "${TERM:-}" ] ||
       [ "${TERM:-}" = dumb ] || [ "${NO_COLOR+x}" = x ] ||
       [ "${PLAIN_OUTPUT:-0}" = 1 ] || [ "${IS_SOURCETREE_RUNTIME:-0}" = 1 ] ||
       env | LC_ALL=C grep -qiE '^(SOURCETREE|SOURCE_TREE)'; then
        if "$@"; then
            jobs_style_exit_status=0
        else
            jobs_style_exit_status=$?
        fi
        exit "$jobs_style_exit_status"
    fi
    if [ -n "${TMUX:-}${STY:-}" ]; then
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_tty=$(tty 2>/dev/null) || jobs_terminal_style_plain "$@"
    if ! ps -o pgid= -o tpgid= -p "$$" 2>/dev/null |
         LC_ALL=C awk 'NF == 2 && $1 == $2 && $1 > 0 { foreground = 1 } END { exit !foreground }'; then
        jobs_terminal_style_plain "$@"
    fi
    case ${JOBS_TERMINAL_STYLE_OWNER:-} in
        ''|*[!0-9]*) ;;
        *)
            if [ "${JOBS_TERMINAL_STYLE_TTY:-}" = "$jobs_style_tty" ] &&
               kill -0 "$JOBS_TERMINAL_STYLE_OWNER" 2>/dev/null; then
                if "$@"; then
                    jobs_style_exit_status=0
                else
                    jobs_style_exit_status=$?
                fi
                exit "$jobs_style_exit_status"
            fi
            ;;
    esac
    jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || jobs_terminal_style_plain "$@"
    jobs_style_saved=''
    jobs_style_saved_rows=''
    jobs_style_original_rows=''
    jobs_style_applied_rows=''
    jobs_style_changed=0
    jobs_style_applied_complete=0
    jobs_style_query_active=0
    jobs_style_recovery=''
    jobs_style_exit_status=0
    jobs_style_esc=$(printf '\033')
    jobs_style_bel=$(printf '\007')
    # 完整颜色帧有界重发；设置核验与退出恢复容忍帧外回车和明确方向键。
    jobs_terminal_style_query() {
        jobs_style_query_key=$1
        jobs_style_reply=''
        jobs_style_query_buffer=''
        jobs_style_query_target_reply=''
        jobs_style_query_target_normalized=''
        jobs_style_query_target_rgb=''
        jobs_style_query_st="${jobs_style_esc}\\"
        jobs_style_query_stale_count=0
        jobs_style_query_phase=${2:-strict}
        jobs_style_query_cr=$(printf '\r')
        jobs_style_query_lf=$(printf '\n.')
        jobs_style_query_lf=${jobs_style_query_lf%.}
        jobs_style_query_failure='未收到目标颜色的完整答复（最多 3 次查询，每次约 2 秒）'
        for jobs_style_query_round in 1 2 3; do
            printf '\033]%s;?\007' "$jobs_style_query_key" > /dev/tty || {
                jobs_style_query_failure='无法向原终端发送配色查询'
                return 1
            }
            for jobs_style_attempt in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
                # 哨兵保留末尾换行，不能把只有回车的键盘输入误当成无答复。
                jobs_style_piece=$(dd bs=256 count=1 2>/dev/null < /dev/tty; printf '.')
                jobs_style_piece=${jobs_style_piece%.}
                jobs_style_query_buffer=$jobs_style_query_buffer$jobs_style_piece
                while [ -n "$jobs_style_query_buffer" ]; do
                    # 设置核验与退出恢复阶段允许帧外的明确控制键，普通文字仍然失败。
                    if [ "$jobs_style_query_phase" = cleanup ] || [ "$jobs_style_query_phase" = applied ]; then
                        jobs_style_query_control_sequence=''
                        jobs_style_query_control_partial=0
                        case $jobs_style_query_buffer in
                            "$jobs_style_query_cr"*) jobs_style_query_control_sequence=$jobs_style_query_cr ;;
                            "$jobs_style_query_lf"*) jobs_style_query_control_sequence=$jobs_style_query_lf ;;
                        esac
                        if [ -z "$jobs_style_query_control_sequence" ]; then
                            for jobs_style_query_direction in A B C D; do
                                for jobs_style_query_control_candidate in \
                                    "${jobs_style_esc}[${jobs_style_query_direction}" \
                                    "${jobs_style_esc}O${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;2${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;3${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;4${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;5${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;6${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;7${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;8${jobs_style_query_direction}"; do
                                    case $jobs_style_query_buffer in
                                        "$jobs_style_query_control_candidate"*)
                                            jobs_style_query_control_sequence=$jobs_style_query_control_candidate
                                            break 2
                                            ;;
                                    esac
                                    case $jobs_style_query_control_candidate in
                                        "$jobs_style_query_buffer"*) jobs_style_query_control_partial=1 ;;
                                    esac
                                done
                            done
                        fi
                        if [ -n "$jobs_style_query_control_sequence" ]; then
                            jobs_style_phase_control_keys=$(( ${jobs_style_phase_control_keys:-0} + 1 ))
                            if [ "$jobs_style_phase_control_keys" -gt 64 ]; then
                                jobs_style_query_failure='本阶段已识别控制键超过 64 个，已停止自动恢复'
                                return 1
                            fi
                            jobs_style_query_buffer=${jobs_style_query_buffer#"$jobs_style_query_control_sequence"}
                            continue
                        fi
                        if [ "$jobs_style_query_control_partial" = 1 ]; then
                            break
                        fi
                    fi
                    case $jobs_style_query_buffer in
                        "$jobs_style_esc"|"$jobs_style_esc]") break ;;
                        "$jobs_style_esc]"*) ;;
                        *) jobs_style_query_failure='收到非配色查询输入，已停止读取'; return 1 ;;
                    esac
                    jobs_style_query_head=''
                    jobs_style_query_terminator=''
                    case $jobs_style_query_buffer in
                        *"$jobs_style_bel"*)
                            jobs_style_query_head=${jobs_style_query_buffer%%"$jobs_style_bel"*}
                            jobs_style_query_terminator=$jobs_style_bel
                            ;;
                    esac
                    case $jobs_style_query_buffer in
                        *"$jobs_style_query_st"*)
                            jobs_style_query_st_head=${jobs_style_query_buffer%%"$jobs_style_query_st"*}
                            if [ -z "$jobs_style_query_terminator" ] ||
                               [ "${#jobs_style_query_st_head}" -lt "${#jobs_style_query_head}" ]; then
                                jobs_style_query_head=$jobs_style_query_st_head
                                jobs_style_query_terminator=$jobs_style_query_st
                            fi
                            ;;
                    esac
                    [ -n "$jobs_style_query_terminator" ] || break
                    jobs_style_query_frame=$jobs_style_query_head$jobs_style_query_terminator
                    jobs_style_query_buffer=${jobs_style_query_buffer#"$jobs_style_query_frame"}
                    jobs_style_query_body=${jobs_style_query_head#"$jobs_style_esc]"}
                    case $jobs_style_query_body in
                        *';rgb:'*) ;;
                        *) jobs_style_query_failure='配色答复格式或 RGB 数据无效'; return 1 ;;
                    esac
                    jobs_style_query_frame_key=${jobs_style_query_body%%';rgb:'*}
                    case $jobs_style_query_frame_key in
                        10|11|12|'4;'[0-9]|'4;1'[0-5]) ;;
                        *) jobs_style_query_failure='收到不属于本次颜色协议的答复'; return 1 ;;
                    esac
                    jobs_style_query_frame_rgb=${jobs_style_query_body#"$jobs_style_query_frame_key;rgb:"}
                    jobs_style_query_frame_normalized=$(printf '%s\n' "$jobs_style_query_frame_rgb" | LC_ALL=C awk -F/ '
                        BEGIN { valid = 1 }
                        NR != 1 || NF != 3 { valid = 0; exit }
                        {
                            for (i = 1; i <= 3; i++) {
                                h = tolower($i)
                                if (length(h) < 1 || length(h) > 4 || h ~ /[^0-9a-f]/) {
                                    valid = 0
                                    exit
                                }
                                n = 0
                                for (j = 1; j <= length(h); j++) n = n * 16 + index("0123456789abcdef", substr(h, j, 1)) - 1
                                value[i] = int(n * 65535 / (16 ^ length(h) - 1) + 0.5)
                            }
                        }
                        END {
                            if (!valid || NR != 1) exit 1
                            printf "%d/%d/%d", value[1], value[2], value[3]
                        }
                    ')
                    if [ -z "$jobs_style_query_frame_normalized" ]; then
                        jobs_style_query_failure='配色答复格式或 RGB 数据无效'
                        return 1
                    fi
                    if [ "$jobs_style_query_frame_key" = "$jobs_style_query_key" ]; then
                        if [ -n "$jobs_style_query_target_reply" ] &&
                           [ "$jobs_style_query_target_normalized" != "$jobs_style_query_frame_normalized" ]; then
                            jobs_style_query_failure='同一颜色的重复答复不一致，已停止自动恢复'
                            return 1
                        fi
                        jobs_style_query_target_reply=$jobs_style_query_frame
                        jobs_style_query_target_normalized=$jobs_style_query_frame_normalized
                        jobs_style_query_target_rgb=$jobs_style_query_frame_rgb
                    else
                        jobs_style_query_stale_count=$((jobs_style_query_stale_count + 1))
                        if [ "$jobs_style_query_stale_count" -gt 128 ]; then
                            jobs_style_query_failure='收到过多旧颜色答复，已停止读取'
                            return 1
                        fi
                    fi
                done
                if [ -n "$jobs_style_query_target_reply" ] && [ -z "$jobs_style_query_buffer" ]; then
                    jobs_style_reply=$jobs_style_query_target_reply
                    jobs_style_normalized=$jobs_style_query_target_normalized
                    jobs_style_rgb=$jobs_style_query_target_rgb
                    return 0
                fi
            done
            # 残缺帧不能通过重发拼成另一个答复，更不能被当成键盘空输入。
            if [ -n "$jobs_style_query_buffer" ]; then
                jobs_style_query_failure='配色答复帧不完整，已停止自动恢复'
                return 1
            fi
        done
        return 1
    }
    # 查询可用不代表终端允许改色，按目标值核对实际生效结果。
    jobs_terminal_style_accepts_target() {
        jobs_style_requested_hex=''
        case $1 in
            10|12) jobs_style_requested_hex=ffffff ;;
            11) jobs_style_requested_hex=000000 ;;
            '4;'*)
                jobs_style_requested_index=0
                for jobs_style_requested_color in 000000 ff5f56 5fd787 ffd75f 5fafff d787ff 5fd7ff eeeeee 9e9e9e ff8787 87ffaf ffff87 87bfff ffafff afffff ffffff; do
                    if [ "4;$jobs_style_requested_index" = "$1" ]; then
                        jobs_style_requested_hex=$jobs_style_requested_color
                        break
                    fi
                    jobs_style_requested_index=$((jobs_style_requested_index + 1))
                done
                ;;
        esac
        [ -n "$jobs_style_requested_hex" ] || return 1
        printf '%s|%s\n' "$jobs_style_normalized" "$jobs_style_requested_hex" | LC_ALL=C awk -F'|' '
            function hexbyte(h) {
                return (index("0123456789abcdef", substr(h, 1, 1)) - 1) * 16 + index("0123456789abcdef", substr(h, 2, 1)) - 1
            }
            {
                if (split($1, actual, "/") != 3 || length($2) != 6) exit 1
                for (i = 1; i <= 3; i++) {
                    difference = actual[i] - hexbyte(substr($2, i * 2 - 1, 2)) * 257
                    if (difference < -255 || difference > 255) exit 1
                }
            }
        '
    }
    # 核验中断时重新读取当前值，只撤回仍等于本轮目标值的颜色。
    jobs_terminal_style_rollback() {
        jobs_style_rollback_issue='无法读取或设置原终端输入模式'
        jobs_style_rollback_safe=''
        jobs_style_rollback_conflicts=''
        jobs_style_phase_control_keys=0
        jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || jobs_style_stty=''
        if [ -n "$jobs_style_stty" ] && stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty; then
            jobs_style_query_active=1
            jobs_style_rollback_ok=1
            while IFS='|' read -r jobs_style_key jobs_style_original_normalized jobs_style_original; do
                [ -n "$jobs_style_key" ] || continue
                if ! jobs_terminal_style_query "$jobs_style_key" cleanup; then
                    jobs_style_rollback_ok=0
                    jobs_style_rollback_issue="回退颜色项 $jobs_style_key：$jobs_style_query_failure"
                    break
                fi
                if [ "$jobs_style_normalized" = "$jobs_style_original_normalized" ]; then
                    continue
                elif jobs_terminal_style_accepts_target "$jobs_style_key"; then
                    jobs_style_rollback_safe=$jobs_style_rollback_safe$jobs_style_original
                else
                    jobs_style_rollback_conflicts="$jobs_style_rollback_conflicts $jobs_style_key"
                fi
            done <<JOBS_STYLE_ROLLBACK
$jobs_style_original_rows
JOBS_STYLE_ROLLBACK
            stty "$jobs_style_stty" 2>/dev/null < /dev/tty || { jobs_style_rollback_ok=0; jobs_style_rollback_issue='无法恢复原终端输入模式'; }
            jobs_style_query_active=0
            if [ "$jobs_style_rollback_ok" = 1 ] && printf '%s\033[0m' "$jobs_style_rollback_safe" > /dev/tty; then
                if [ -z "$jobs_style_rollback_conflicts" ]; then
                    rm -f "$jobs_style_recovery"
                    rmdir "${jobs_style_recovery%/*}" 2>/dev/null || :
                    return 0
                fi
                printf '检测到运行期间的配色变更，已保留这些项：%s\n' "$jobs_style_rollback_conflicts" >&2
                jobs_style_rollback_issue="核验中断后检测到其它配色变更：$jobs_style_rollback_conflicts"
            fi
        fi
        printf '终端配色未能安全自动恢复（%s）；确认覆盖当前配色后可运行：sh "%s"\n' "$jobs_style_rollback_issue" "$jobs_style_recovery" >&2
        return 1
    }
    # 检测到后续改色时只恢复仍由本次保护持有的项，保留独立恢复入口。
    jobs_terminal_style_cleanup() {
        jobs_style_result=$1
        trap '' HUP INT TERM
        if [ "$jobs_style_query_active" = 1 ]; then
            stty "$jobs_style_stty" 2>/dev/null < /dev/tty || :
            jobs_style_query_active=0
        fi
        if [ "$jobs_style_changed" = 1 ] && [ "$jobs_style_applied_complete" != 1 ]; then
            if jobs_terminal_style_rollback; then
                jobs_style_changed=0
            else
                [ "$jobs_style_result" -ne 0 ] || jobs_style_result=1
            fi
            if [ "${2:-}" = continue ]; then
                jobs_style_cleanup_status=$jobs_style_result
                return 0
            fi
            exit "$jobs_style_result"
        fi
        if [ "$jobs_style_changed" = 1 ]; then
            jobs_style_cleanup_ok=0
            jobs_style_cleanup_issue='无法读取或设置原终端输入模式，或临时配色未完成核验'
            jobs_style_conflicts=''
            jobs_style_restore_safe=''
            jobs_style_phase_control_keys=0
            if [ "$jobs_style_applied_complete" = 1 ]; then
                jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || jobs_style_stty=''
                if [ -n "$jobs_style_stty" ] && stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty; then
                    jobs_style_query_active=1
                    jobs_style_cleanup_ok=1
                    while IFS='|' read -r jobs_style_key jobs_style_expected jobs_style_original; do
                        [ -n "$jobs_style_key" ] || continue
                        if ! jobs_terminal_style_query "$jobs_style_key" cleanup; then
                            jobs_style_cleanup_ok=0
                            jobs_style_cleanup_issue="颜色项 $jobs_style_key：$jobs_style_query_failure"
                            break
                        fi
                        if [ "$jobs_style_normalized" = "$jobs_style_expected" ]; then
                            jobs_style_restore_safe=$jobs_style_restore_safe$jobs_style_original
                        else
                            jobs_style_conflicts="$jobs_style_conflicts $jobs_style_key"
                        fi
                    done <<JOBS_STYLE_APPLIED
$jobs_style_applied_rows
JOBS_STYLE_APPLIED
                    stty "$jobs_style_stty" 2>/dev/null < /dev/tty || { jobs_style_cleanup_ok=0; jobs_style_cleanup_issue='无法恢复原终端输入模式'; }
                    jobs_style_query_active=0
                fi
            fi
            if [ "$jobs_style_cleanup_ok" = 1 ] && printf '%s\033[0m' "$jobs_style_restore_safe" > /dev/tty; then
                if [ -z "$jobs_style_conflicts" ]; then
                    rm -f "$jobs_style_recovery"
                    rmdir "${jobs_style_recovery%/*}" 2>/dev/null || :
                else
                    printf '检测到运行期间的配色变更，已保留这些项：%s\n' "$jobs_style_conflicts" >&2
                    printf '确认要覆盖后续改色时才使用恢复入口：sh "%s"\n' "$jobs_style_recovery" >&2
                    [ "$jobs_style_result" -ne 0 ] || jobs_style_result=1
                fi
            else
                printf '终端配色未能安全自动恢复（%s）；确认覆盖当前配色后可运行：sh "%s"\n' "$jobs_style_cleanup_issue" "$jobs_style_recovery" >&2
                [ "$jobs_style_result" -ne 0 ] || jobs_style_result=1
            fi
        fi
        if [ "${2:-}" = continue ]; then
            jobs_style_cleanup_status=$jobs_style_result
            return 0
        fi
        exit "$jobs_style_result"
    }
    trap 'jobs_terminal_style_cleanup "$jobs_style_exit_status"' 0
    trap 'jobs_style_exit_status=129; jobs_terminal_style_cleanup 129 continue; jobs_style_changed=0; exit 129' HUP
    trap 'jobs_style_exit_status=130; jobs_terminal_style_cleanup 130 continue; jobs_style_changed=0; exit 130' INT
    trap 'jobs_style_exit_status=143; jobs_terminal_style_cleanup 143 continue; jobs_style_changed=0; exit 143' TERM
    if ! stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty; then
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_query_active=1
    jobs_style_probe_ok=1
    for jobs_style_key in 10 11 12 '4;0' '4;1' '4;2' '4;3' '4;4' '4;5' '4;6' '4;7' '4;8' '4;9' '4;10' '4;11' '4;12' '4;13' '4;14' '4;15'; do
        if ! jobs_terminal_style_query "$jobs_style_key"; then
            jobs_style_probe_ok=0
            break
        fi
        jobs_style_saved=$jobs_style_saved$jobs_style_reply
        jobs_style_original_rows="$jobs_style_original_rows$jobs_style_key|$jobs_style_normalized|$jobs_style_reply
"
        jobs_style_saved_rows="$jobs_style_saved_rows$jobs_style_key|$jobs_style_reply
"
    done
    stty "$jobs_style_stty" 2>/dev/null < /dev/tty || { jobs_style_exit_status=1; exit 1; }
    jobs_style_query_active=0
    if [ "$jobs_style_probe_ok" != 1 ]; then
        printf '%s\n' '终端不支持完整配色保存，或启动时收到其它输入；保留原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_recovery_dir=$(umask 077; mktemp -d "${TMPDIR:-/tmp}/jobs-terminal-style.XXXXXX") || jobs_terminal_style_plain "$@"
    jobs_style_recovery=$jobs_style_recovery_dir/restore.sh
    if ! (umask 077; {
        printf '#!/bin/sh\n'
        printf '[ -t 0 ] && [ "$(tty)" = '\''%s'\'' ] || { printf '\''请在原终端运行恢复入口。\\n'\'' >&2; exit 1; }\n' "$jobs_style_tty"
        printf 'printf '\''本操作会覆盖此终端当前配色。确认恢复脚本启动前的配色，请输入 YES：'\'' >&2\n'
        printf 'IFS= read -r jobs_restore_choice\n[ "$jobs_restore_choice" = YES ] || exit 1\n'
        printf 'printf '\''%%s\\033[0m'\'' '\''%s'\'' > /dev/tty\n' "$jobs_style_saved"
    } > "$jobs_style_recovery"); then
        printf '%s\n' '无法保存终端配色恢复入口；保留原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    printf '正在准备本次终端临时配色；强退后恢复入口：sh "%s"\n' "$jobs_style_recovery" >&2
    jobs_style_changed=1
    printf '\033]10;#ffffff\007\033]11;#000000\007\033]12;#ffffff\007' > /dev/tty
    jobs_style_index=0
    for jobs_style_color in 000000 ff5f56 5fd787 ffd75f 5fafff d787ff 5fd7ff eeeeee 9e9e9e ff8787 87ffaf ffff87 87bfff ffafff afffff ffffff; do
        printf '\033]4;%s;#%s\007' "$jobs_style_index" "$jobs_style_color" > /dev/tty
        jobs_style_index=$((jobs_style_index + 1))
    done
    printf '\033[0m' > /dev/tty
    jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || { jobs_style_exit_status=1; exit 1; }
    stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty || { jobs_style_exit_status=1; exit 1; }
    jobs_style_query_active=1
    jobs_style_probe_ok=1
    jobs_style_targets_ok=1
    jobs_style_phase_control_keys=0
    while IFS='|' read -r jobs_style_key jobs_style_original; do
        [ -n "$jobs_style_key" ] || continue
        if ! jobs_terminal_style_query "$jobs_style_key" applied; then
            jobs_style_probe_ok=0
            break
        fi
        jobs_style_applied_rows="$jobs_style_applied_rows$jobs_style_key|$jobs_style_normalized|$jobs_style_original
"
        if ! jobs_terminal_style_accepts_target "$jobs_style_key"; then
            jobs_style_targets_ok=0
        fi
    done <<JOBS_STYLE_ORIGINAL
$jobs_style_saved_rows
JOBS_STYLE_ORIGINAL
    stty "$jobs_style_stty" 2>/dev/null < /dev/tty || { jobs_style_exit_status=1; exit 1; }
    jobs_style_query_active=0
    if [ "$jobs_style_probe_ok" != 1 ]; then
        printf '临时配色核验失败（颜色项 %s：%s），正在核对原色恢复。\n' "$jobs_style_key" "$jobs_style_query_failure" >&2
        jobs_terminal_style_cleanup 0 continue
        jobs_style_changed=0
        if [ "$jobs_style_cleanup_status" != 0 ]; then
            jobs_style_exit_status=1
            exit 1
        fi
        trap 'jobs_style_exit_status=129; jobs_terminal_style_cleanup 129 continue; jobs_style_changed=0; exit 129' HUP
        trap 'jobs_style_exit_status=130; jobs_terminal_style_cleanup 130 continue; jobs_style_changed=0; exit 130' INT
        trap 'jobs_style_exit_status=143; jobs_terminal_style_cleanup 143 continue; jobs_style_changed=0; exit 143' TERM
        printf '%s\n' '已恢复原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    if [ "$jobs_style_targets_ok" != 1 ]; then
        jobs_terminal_style_cleanup 0 continue
        jobs_style_changed=0
        if [ "$jobs_style_cleanup_status" != 0 ]; then
            jobs_style_exit_status=1
            exit 1
        fi
        trap 'jobs_style_exit_status=129; jobs_terminal_style_cleanup 129 continue; jobs_style_changed=0; exit 129' HUP
        trap 'jobs_style_exit_status=130; jobs_terminal_style_cleanup 130 continue; jobs_style_changed=0; exit 130' INT
        trap 'jobs_style_exit_status=143; jobs_terminal_style_cleanup 143 continue; jobs_style_changed=0; exit 143' TERM
        printf '%s\n' '终端未接受本次配色，已恢复原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_applied_complete=1
    printf '%s\n' '本次终端已临时使用黑底白字。' >&2
    JOBS_TERMINAL_STYLE_TTY=$jobs_style_tty
    JOBS_TERMINAL_STYLE_OWNER=$$
    export JOBS_TERMINAL_STYLE_TTY JOBS_TERMINAL_STYLE_OWNER
    if "$@"; then
        jobs_style_exit_status=0
    else
        jobs_style_exit_status=$?
    fi
    exit "$jobs_style_exit_status"
}
# 仅监督直接执行的入口；被 source 时不切换配色、不重新执行业务。
jobs_terminal_style_bootstrap() {
    jobs_style_bootstrap_script=$1
    shift
    if [ -n "${ZSH_VERSION:-}" ]; then
        case ${ZSH_EVAL_CONTEXT:-} in
            *:file|*:file:*) return 0 ;;
        esac
    elif [ -n "${BASH_VERSION:-}" ] && [ "${BASH_SOURCE:-$jobs_style_bootstrap_script}" != "$jobs_style_bootstrap_script" ]; then
        return 0
    fi
    if [ "${JOBS_TERMINAL_STYLE_REEXEC:-}" = "$jobs_style_bootstrap_script" ]; then
        unset JOBS_TERMINAL_STYLE_REEXEC
        return 0
    fi
    if [ ! -t 0 ] || [ ! -t 1 ] || [ -z "${TERM:-}" ] ||
       [ "${TERM:-}" = dumb ] || [ "${NO_COLOR+x}" = x ] ||
       [ "${PLAIN_OUTPUT:-0}" = 1 ] || [ "${IS_SOURCETREE_RUNTIME:-0}" = 1 ] ||
       [ -n "${TMUX:-}${STY:-}" ] ||
       env | LC_ALL=C grep -qiE '^(SOURCETREE|SOURCE_TREE)'; then
        return 0
    fi
    # Apple 终端支持 ANSI 文字颜色，跳过可能失答并吞掉按键的调色板查询。
    [ "${TERM_PROGRAM:-}" = Apple_Terminal ] && return 0
    case ${JOBS_TERMINAL_STYLE_OWNER:-} in
        ''|*[!0-9]*) ;;
        *)
            if kill -0 "$JOBS_TERMINAL_STYLE_OWNER" 2>/dev/null &&
               [ "${JOBS_TERMINAL_STYLE_TTY:-}" = "$(tty 2>/dev/null)" ]; then
                return 0
            fi
            ;;
    esac
    JOBS_TERMINAL_STYLE_REEXEC=$jobs_style_bootstrap_script
    export JOBS_TERMINAL_STYLE_REEXEC
    jobs_terminal_style_run /bin/zsh "$jobs_style_bootstrap_script" "$@"
    jobs_style_bootstrap_result=$?
    exit "$jobs_style_bootstrap_result"
}
jobs_terminal_style_bootstrap "$0" "$@"
# <<< Jobs terminal style protection v1 <<<

# JOBS_INPUT_CHOICE_STYLE_BEGIN
# 只展示提示选项；不读取答案、不改变默认值、返回码或业务环境。
# URL仅供显示；纯文本日志传color=0。
jobs_url_format() {
  LC_ALL=en_US.UTF-8 /usr/bin/awk -v color="${1:-0}" -v lines="${2:-1}" '
    # URL 范围只在展示文本上识别；不会改写真实请求或输出数据。
    function urlInit() {
      urlPattern = "[A-Za-z][A-Za-z0-9+.-]*://[^[:space:]<>\"" sprintf("%c", 39) esc "]+"
      urlPunctuationCount = split("，|。|；|：|！|？|、|（|）|【|】|《|》|「|」|『|』|“|”|‘|’", urlPunctuation, "\\|")
    }
    function urlCount(value, token, total, idx) {
      total = 0
      for (idx = 1; idx <= length(value); idx++) if (substr(value, idx, 1) == token) total++
      return total
    }
    function urlTrim(value, idx, at, last) {
      for (idx = 1; idx <= urlPunctuationCount; idx++) {
        at = index(value, urlPunctuation[idx])
        if (at) value = substr(value, 1, at - 1)
      }
      while (length(value)) {
        last = substr(value, length(value), 1)
        if (index(".,;:!?", last) > 0 || (last == ")" && urlCount(value, ")") > urlCount(value, "(")) ||
            (last == "]" && urlCount(value, "]") > urlCount(value, "[")) || (last == "}" && urlCount(value, "}") > urlCount(value, "{"))) {
          value = substr(value, 1, length(value) - 1)
        } else break
      }
      return value
    }
    function urlClean(value, preserve, output, token, start, size) {
      gsub(esc "\\][^" esc sprintf("%c", 7) "]*(" sprintf("%c", 7) "|" esc "\\\\)", "", value)
      output = ""
      while (match(value, esc "\\[[0-?]*[ -/]*[@-~]")) {
        start = RSTART; size = RLENGTH; token = substr(value, start, size)
        output = output substr(value, 1, start - 1)
        if (preserve && token ~ /m$/) output = output token
        value = substr(value, start + size)
      }
      return output value
    }
    # 题干分段前临时遮蔽地址，地址里的 Enter、/、?、= 不参与选项识别。
    function urlProtect(value, output, at, size, token, marker, number, original) {
      urlProtectedCount = 0; output = ""; original = value; number = 0
      while (match(value, urlPattern)) {
        at = RSTART; size = RLENGTH; token = urlTrim(substr(value, at, size))
        do { marker = sprintf("%c", 2) "U" ++number sprintf("%c", 3) } while (index(original, marker))
        urlProtected[++urlProtectedCount] = token; urlMarkers[urlProtectedCount] = marker
        output = output substr(value, 1, at - 1) marker
        value = substr(value, at + length(token))
      }
      return output value
    }
    function urlRestore(value, idx, token, at) {
      for (idx = urlProtectedCount; idx > 0; idx--) {
        token = urlMarkers[idx]
        while ((at = index(value, token))) value = substr(value, 1, at - 1) urlProtected[idx] substr(value, at + length(token))
      }
      return value
    }
    # 保存原 SGR 的有效序列；RGB 中的零值不能误认为整体复位。
    function urlTrack(tokens, token, code, idx, total, reset, fields) {
      while (match(tokens, esc "\\[[0-9;:]*m")) {
        token = substr(tokens, RSTART, RLENGTH)
        tokens = substr(tokens, RSTART + RLENGTH)
        code = substr(token, 3, length(token) - 3); reset = (code == "")
        total = split(code, fields, ";")
        for (idx = 1; idx <= total; idx++) {
          if (fields[idx] == "0") reset = 1
          if ((fields[idx] == "38" || fields[idx] == "48" || fields[idx] == "58") && idx < total) {
            if (fields[idx + 1] == "2") idx += 4
            else if (fields[idx + 1] == "5") idx += 2
          }
        }
        if (reset) urlActive = ""
        urlActive = urlActive token
      }
    }
    # 用可见字符位置映射原 SGR，URL 内已有样式也会重新覆为绿下划线。
    function urlRender(value, output, visible, rest, key, at, size, token, idx, offset, url, inURL) {
      value = urlClean(value, color)
      if (!color) return value
      for (key in urlStyles) delete urlStyles[key]
      for (key in urlStarts) delete urlStarts[key]
      for (key in urlEnds) delete urlEnds[key]
      visible = ""; rest = value
      while (match(rest, esc "\\[[0-9;:]*m")) {
        at = RSTART; size = RLENGTH; token = substr(rest, at, size)
        visible = visible substr(rest, 1, at - 1)
        urlStyles[length(visible) + 1] = urlStyles[length(visible) + 1] token
        rest = substr(rest, at + size)
      }
      visible = visible rest; rest = visible; offset = 0
      while (match(rest, urlPattern)) {
        at = RSTART; size = RLENGTH; url = urlTrim(substr(rest, at, size))
        urlStarts[offset + at] = 1; urlEnds[offset + at + length(url) - 1] = 1
        offset += at + length(url) - 1; rest = substr(visible, offset + 1)
      }
      for (key in exitStarts) delete exitStarts[key]
      for (key in exitEnds) delete exitEnds[key]
      rest = visible; offset = 0
      while (match(rest, /(退出码|退出状态码|[Ee]xit [Cc]ode|命令返回)[[:space:]:=：为]*-?[0-9]+/)) {
        at = RSTART; size = RLENGTH; token = substr(rest, at, size)
        match(token, /-?[0-9]+$/); token = substr(token, RSTART)
        offset += at + size - 1
        exitStarts[offset - length(token) + 1] = (token + 0 == 0 ? "[1;32m" : "[1;31m")
        exitEnds[offset] = 1; rest = substr(visible, offset + 1)
      }
      output = ""; inURL = 0
      for (idx = 1; idx <= length(visible) + 1; idx++) {
        if (idx in urlStyles) {
          token = urlStyles[idx]; output = output token; urlTrack(token)
          if (inURL) output = output esc "[32;4m"
        }
        if (idx > length(visible)) break
        if (idx in urlStarts) { output = output esc "[32;4m"; inURL = 1 }
        if (!inURL && idx in exitStarts) output = output esc exitStarts[idx]
        output = output substr(visible, idx, 1)
        if (!inURL && idx in exitEnds) output = output esc "[0m" urlActive
        if (idx in urlEnds) { output = output esc "[0m" urlActive; inURL = 0 }
      }
      return output
    }
    BEGIN { esc = sprintf("%c", 27); first = 1; urlInit() }
    {
      if (lines == 2) {
        if (!first) printf "%s\n", urlRender(pending)
        pending = $0; first = 0
      } else {
        if (!lines && !first) printf "\n"
        printf "%s", urlRender($0)
        if (lines) printf "\n"
        first = 0
      }
    }
    END {
      if (lines == 2 && !first) {
        sub(sprintf("%c", 1) "$", "", pending)
        printf "%s", urlRender(pending)
      }
    }
  '
}
# URL仅供显示；纯文本日志传color=0。
jobs_url_stream() {
  local url_color=0
  if [ -t 1 ] && jobs_prompt_color_ready; then url_color=1; fi
  jobs_url_format "$url_color" "${1:-1}"
}
jobs_prompt_color_ready() {
  env | LC_ALL=C /usr/bin/grep -qiE '^(SOURCETREE|SOURCE_TREE)' && return 1
  [ -z "${NO_COLOR+x}" ] && [ -n "${TERM:-}" ] && [ "${TERM:-}" != dumb ] &&
    [ "${PLAIN_OUTPUT:-0}" != 1 ] && [ "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]
}
# 使用原生 awk 按实际输出类型显示提示与普通文本。
jobs_prompt_format() {
  # 中文字符类按UTF-8字符处理，仅约束此awk进程，保留调用者locale。
  LC_ALL=en_US.UTF-8 /usr/bin/awk -v color="${1:-0}" -v lines="${2:-0}" -v question="${3:-0}" '
    # URL 范围只在展示文本上识别；不会改写真实请求或输出数据。
    function urlInit() {
      urlPattern = "[A-Za-z][A-Za-z0-9+.-]*://[^[:space:]<>\"" sprintf("%c", 39) esc "]+"
      urlPunctuationCount = split("，|。|；|：|！|？|、|（|）|【|】|《|》|「|」|『|』|“|”|‘|’", urlPunctuation, "\\|")
    }
    function urlCount(value, token, total, idx) {
      total = 0
      for (idx = 1; idx <= length(value); idx++) if (substr(value, idx, 1) == token) total++
      return total
    }
    function urlTrim(value, idx, at, last) {
      for (idx = 1; idx <= urlPunctuationCount; idx++) {
        at = index(value, urlPunctuation[idx])
        if (at) value = substr(value, 1, at - 1)
      }
      while (length(value)) {
        last = substr(value, length(value), 1)
        if (index(".,;:!?", last) > 0 || (last == ")" && urlCount(value, ")") > urlCount(value, "(")) ||
            (last == "]" && urlCount(value, "]") > urlCount(value, "[")) || (last == "}" && urlCount(value, "}") > urlCount(value, "{"))) {
          value = substr(value, 1, length(value) - 1)
        } else break
      }
      return value
    }
    function urlClean(value, preserve, output, token, start, size) {
      gsub(esc "\\][^" esc sprintf("%c", 7) "]*(" sprintf("%c", 7) "|" esc "\\\\)", "", value)
      output = ""
      while (match(value, esc "\\[[0-?]*[ -/]*[@-~]")) {
        start = RSTART; size = RLENGTH; token = substr(value, start, size)
        output = output substr(value, 1, start - 1)
        if (preserve && token ~ /m$/) output = output token
        value = substr(value, start + size)
      }
      return output value
    }
    # 保存原 SGR 的有效序列；RGB 中的零值不能误认为整体复位。
    function urlTrack(tokens, token, code, idx, total, reset, fields) {
      while (match(tokens, esc "\\[[0-9;:]*m")) {
        token = substr(tokens, RSTART, RLENGTH)
        tokens = substr(tokens, RSTART + RLENGTH)
        code = substr(token, 3, length(token) - 3); reset = (code == "")
        total = split(code, fields, ";")
        for (idx = 1; idx <= total; idx++) {
          if (fields[idx] == "0") reset = 1
          if ((fields[idx] == "38" || fields[idx] == "48" || fields[idx] == "58") && idx < total) {
            if (fields[idx + 1] == "2") idx += 4
            else if (fields[idx + 1] == "5") idx += 2
          }
        }
        if (reset) urlActive = ""
        urlActive = urlActive token
      }
    }
    # 用可见字符位置映射原 SGR，URL 内已有样式也会重新覆为绿下划线。
    function urlRender(value, output, visible, rest, key, at, size, token, idx, offset, url, inURL) {
      value = urlClean(value, color)
      if (!color) return value
      for (key in urlStyles) delete urlStyles[key]
      for (key in urlStarts) delete urlStarts[key]
      for (key in urlEnds) delete urlEnds[key]
      visible = ""; rest = value
      while (match(rest, esc "\\[[0-9;:]*m")) {
        at = RSTART; size = RLENGTH; token = substr(rest, at, size)
        visible = visible substr(rest, 1, at - 1)
        urlStyles[length(visible) + 1] = urlStyles[length(visible) + 1] token
        rest = substr(rest, at + size)
      }
      visible = visible rest; rest = visible; offset = 0
      while (match(rest, urlPattern)) {
        at = RSTART; size = RLENGTH; url = urlTrim(substr(rest, at, size))
        urlStarts[offset + at] = 1; urlEnds[offset + at + length(url) - 1] = 1
        offset += at + length(url) - 1; rest = substr(visible, offset + 1)
      }
      for (key in exitStarts) delete exitStarts[key]
      for (key in exitEnds) delete exitEnds[key]
      rest = visible; offset = 0
      while (match(rest, /(退出码|退出状态码|[Ee]xit [Cc]ode|命令返回)[[:space:]:=：为]*-?[0-9]+/)) {
        at = RSTART; size = RLENGTH; token = substr(rest, at, size)
        match(token, /-?[0-9]+$/); token = substr(token, RSTART)
        offset += at + size - 1
        exitStarts[offset - length(token) + 1] = (token + 0 == 0 ? "[1;32m" : "[1;31m")
        exitEnds[offset] = 1; rest = substr(visible, offset + 1)
      }
      output = ""; inURL = 0
      for (idx = 1; idx <= length(visible) + 1; idx++) {
        if (idx in urlStyles) {
          token = urlStyles[idx]; output = output token; urlTrack(token)
          if (inURL) output = output esc "[32;4m"
        }
        if (idx > length(visible)) break
        if (idx in urlStarts) { output = output esc "[32;4m"; inURL = 1 }
        if (!inURL && idx in exitStarts) output = output esc exitStarts[idx]
        output = output substr(visible, idx, 1)
        if (!inURL && idx in exitEnds) output = output esc "[0m" urlActive
        if (idx in urlEnds) { output = output esc "[0m" urlActive; inURL = 0 }
      }
      return output
    }
    # 明确等待输入的提示覆盖原样式，普通输出保留原样式和 URL 高亮。
    function render(value) {
      if (!question) return urlRender(value)
      value = urlClean(value, 0)
      return color && value != "" ? esc "[1;31m" value esc "[0m" : value
    }
    BEGIN { esc = sprintf("%c", 27); first = 1; urlInit() }
    {
      if (lines == 2) {
        if (!first) printf "%s\n", render(pending)
        pending = $0
        first = 0
        next
      }
      if (!lines && !first) printf "\n"
      printf "%s", render($0)
      if (lines) printf "\n"
      first = 0
    }
    END {
      if (lines == 2 && !first) {
        sub(sprintf("%c", 1) "$", "", pending)
        printf "%s", render(pending)
      }
    }
  '
}
# read 的命令替换会使 stdout 成为管道，按输入与提示所在 stderr 判断终端。
jobs_prompt_render() {
  local jobs_prompt_color=0
  if [ -t 0 ] && [ -t 2 ] && jobs_prompt_color_ready; then jobs_prompt_color=1; fi
  printf "%s" "$1" | jobs_prompt_format "$jobs_prompt_color" 0 1
}
# 仅放在显示链末端；tee 在此函数之前接收纯文本，不把 ANSI 写入日志。
jobs_prompt_stream() {
  local jobs_prompt_color=0
  if [ -t 1 ] && jobs_prompt_color_ready; then jobs_prompt_color=1; fi
  jobs_prompt_format "$jobs_prompt_color" 1
}
# 显示管道保留原末尾换行；只删除本轮追加的最后一个结束标记。
jobs_prompt_filter() {
  local jobs_prompt_color=0 jobs_prompt_question=0
  case "${1:-0}" in 1|2|--question) jobs_prompt_question=1 ;; esac
  if [ "${1:-0}" != 2 ] && [ -t 1 ] && jobs_prompt_color_ready; then jobs_prompt_color=1; fi
  { /bin/cat; printf '\001'; } | jobs_prompt_format "$jobs_prompt_color" 2 "$jobs_prompt_question"
}
# 仅包装原 printf/echo/print 展示，原参数、尾换行与显示命令退出码保持不变。
jobs_prompt_output() {
  local jobs_prompt_status=0 jobs_prompt_stderr=0 jobs_prompt_arg="" jobs_prompt_previous="" jobs_prompt_question=0
  if [ "${1:-}" = --question ]; then
    jobs_prompt_question=1
    if [ ! -t 0 ]; then jobs_prompt_question=2; fi
    shift
  fi
  if [ "${1:-}" = print ]; then
    for jobs_prompt_arg in "$@"; do
      case "$jobs_prompt_arg" in -?*u2*|-u2) jobs_prompt_stderr=1 ;; esac
      if [ "$jobs_prompt_previous" = -u ] && [ "$jobs_prompt_arg" = 2 ]; then jobs_prompt_stderr=1; fi
      jobs_prompt_previous="$jobs_prompt_arg"
      [ "$jobs_prompt_arg" != -- ] || break
    done
  fi
  if [ -n "${ZSH_VERSION:-}" ]; then
    if [ "$jobs_prompt_stderr" = 1 ]; then
      "$@" 2>&1 | jobs_prompt_filter "$jobs_prompt_question" >&2
      jobs_prompt_status=$(( ${pipestatus[1]} != 0 ? ${pipestatus[1]} : ${pipestatus[2]} ))
    else
      "$@" | jobs_prompt_filter "$jobs_prompt_question"
      jobs_prompt_status=$(( ${pipestatus[1]} != 0 ? ${pipestatus[1]} : ${pipestatus[2]} ))
    fi
  elif [ -n "${BASH_VERSION:-}" ]; then
    "$@" | jobs_prompt_filter "$jobs_prompt_question"
    jobs_prompt_status=$(( ${PIPESTATUS[0]} != 0 ? ${PIPESTATUS[0]} : ${PIPESTATUS[1]} ))
  else
    "$@" | jobs_prompt_filter "$jobs_prompt_question"
    jobs_prompt_status=$?
  fi
  return "$jobs_prompt_status"
}
# 仅替换日志 primitive 的 tee：磁盘同步追加纯文，终端保留非选项原色。
jobs_prompt_tee() {
  local jobs_prompt_log="$1" jobs_prompt_line="" jobs_prompt_newline=0
  while :; do
    jobs_prompt_line=""
    if IFS= read -r jobs_prompt_line; then jobs_prompt_newline=1; else jobs_prompt_newline=0; [ -n "$jobs_prompt_line" ] || break; fi
    if [ "$jobs_prompt_newline" = 1 ]; then
      { printf '%s\n' "$jobs_prompt_line"; printf '\001'; } | jobs_prompt_format 0 2 >> "$jobs_prompt_log" || return $?
      printf '%s\n' "$jobs_prompt_line" | jobs_prompt_filter || return $?
    else
      { printf '%s' "$jobs_prompt_line"; printf '\001'; } | jobs_prompt_format 0 2 >> "$jobs_prompt_log" || return $?
      printf '%s' "$jobs_prompt_line" | jobs_prompt_filter || return $?
    fi
  done
}
# JOBS_INPUT_CHOICE_STYLE_END

MANAGER_ACTION=""
MANAGER_STOP_REQUEST_FILE="${JOBS_FINDER_STOP_REQUEST_FILE:-}"
MANAGER_NON_INTERACTIVE=0
MANAGER_SKIP_RESTART=0
MANAGER_REQUESTED_FEATURES=""
MANAGER_ENTRY_DIR=""
MANAGER_GUI_SESSION=0
MANAGER_GUI_LEAF_FEATURES=""
# 功能标识不随外层中文目录名变化。
MANAGER_PACKAGE_ID="JobsFlutterTools"
MANAGER_UI_SCOPE="flutter-project-setup,flutter-run,flutter-pub-get,flutter-android-dependencies,flutter-pods-dependencies,flutter-spm-dependencies,flutter-ohos-dependencies,flutter-native-dependencies,flutter-flutter-precache,flutter-web-dependencies,flutter-upgrade-dependencies,flutter-upgrade-pub,flutter-upgrade-android,flutter-upgrade-ios,flutter-upgrade-macos,flutter-upgrade-harmony,flutter-upgrade-web,flutter-upgrade-linux,flutter-upgrade-windows,flutter-upgrade-native,flutter-export-all-dependencies,flutter-extract,flutter-export-private-dependencies,flutter-import-all-dependencies,flutter-import-dependencies,flutter-import-private-dependencies,flutter-export-gradle-dependencies,flutter-import-gradle-dependencies,flutter-export-pods-dependencies,flutter-import-pods-dependencies,flutter-export-spm-dependencies,flutter-import-spm-dependencies,flutter-export-ohos-dependencies,flutter-import-ohos-dependencies,flutter-export-native-dependencies,flutter-import-native-dependencies,flutter-export-precache-dependencies,flutter-import-precache-dependencies,flutter-export-web-dependencies,flutter-import-web-dependencies,flutter-sdk-version,flutter-sdk-manage,flutter-ohos-sdk-manage,flutter-java-manage,flutter-gradle-download,flutter-codegen,flutter-package-ios,flutter-package-android,flutter-package-ohos,flutter-native-doctor,flutter-harmony-doctor,flutter-android-doctor,flutter-ios-doctor,flutter-web-doctor,flutter-macos-doctor,flutter-windows-doctor,flutter-linux-doctor,flutter-repair-android,flutter-repair-imports,flutter-repair-namespace,flutter-repair-package-imports,flutter-clean-build-artifacts,flutter-maintenance"
# 支持上级面板在完成确认后调用；显式参数不会改变本目录的功能边界。
manager_parse_options() {
  local install_location="${JOBS_FINDER_INSTALL_LOCATION:-}" cleanup_build_products="${JOBS_FINDER_CLEANUP_BUILD_PRODUCTS:-}"
  MANAGER_ENTRY_DIR="$(jobs_layout_directory "$ZSH_ARGZERO" 1)"
  while (( $# > 0 )); do
    case "$1" in
      --action) (( $# >= 2 )) || return 2; MANAGER_ACTION="$2"; shift ;;
      --action=*) MANAGER_ACTION="${1#--action=}" ;;
      --install-location) (( $# >= 2 )) || return 2; install_location="$2"; shift ;;
      --install-location=*) install_location="${1#--install-location=}" ;;
      --cleanup-build-products) cleanup_build_products=1 ;;
      --stop-request-file) (( $# >= 2 )) && [[ "$2" == /* ]] || return 2; MANAGER_STOP_REQUEST_FILE="$2"; shift ;;
      --stop-request-file=*) MANAGER_STOP_REQUEST_FILE="${1#--stop-request-file=}"; [[ "$MANAGER_STOP_REQUEST_FILE" == /* ]] || return 2 ;;
      --non-interactive) MANAGER_NON_INTERACTIVE=1 ;;
      --gui-session) MANAGER_GUI_SESSION=1 ;;
      --skip-finder-restart) MANAGER_SKIP_RESTART=1 ;;
      --scope|--features) (( $# >= 2 )) || return 2; MANAGER_REQUESTED_FEATURES="$2"; shift ;;
      --features=*) MANAGER_REQUESTED_FEATURES="${1#--features=}" ;;
      --help|-h) print '用法：双击管理，或 --action install|uninstall|cleanup --non-interactive [--features 功能ID,...] [--skip-finder-restart] [--install-location build|applications] [--cleanup-build-products] [--stop-request-file PATH]'; return 10 ;;
      *) print -u2 -r -- "✖ 未知参数：$1"; return 2 ;;
    esac
    shift
  done
  # 仅面板首开默认勾选；后台请求及显式环境选择保持原值。
  if (( ! MANAGER_NON_INTERACTIVE )); then
    [[ -n "$install_location" ]] || install_location=applications
    if [[ -z "$cleanup_build_products" && "$install_location" == applications && "${MANAGER_ACTION:-install}" == install ]]; then
      cleanup_build_products=1
    fi
  fi
  install_location="${install_location:-build}"
  cleanup_build_products="${cleanup_build_products:-0}"
  [[ "$install_location" == build || "$install_location" == applications ]] || { print -u2 "✖ 安装位置必须是 build 或 applications。"; return 2; }
  [[ "$cleanup_build_products" == 0 || "$cleanup_build_products" == 1 ]] || { print -u2 '✖ 构建产物清理开关必须是 0 或 1。'; return 2; }
  if [[ "$cleanup_build_products" == 1 && ( "$install_location" != applications || "${MANAGER_ACTION:-install}" != install ) ]]; then
    print -u2 '✖ 仅安装到应用程序目录时允许清除此轮构建产物。'
    return 2
  fi
  [[ "$MANAGER_ACTION" != cleanup || "$install_location" == applications ]] || { print -u2 '✖ 独立清理仅允许应用程序目录模式。'; return 2; }
  [[ -z "$MANAGER_STOP_REQUEST_FILE" || "$MANAGER_STOP_REQUEST_FILE" == /* ]] || { print -u2 '✖ 停止请求文件必须使用绝对路径。'; return 2; }
  export JOBS_FINDER_STOP_REQUEST_FILE="$MANAGER_STOP_REQUEST_FILE"
  export JOBS_FINDER_CLEANUP_BUILD_PRODUCTS="$cleanup_build_products"
  export JOBS_FINDER_INSTALL_LOCATION="$install_location"
  manager_prepare_gui_features || return $?
  [[ -z "$MANAGER_ACTION" || "$MANAGER_ACTION" == install || "$MANAGER_ACTION" == uninstall || "$MANAGER_ACTION" == cleanup ]] || return 2
  if [[ -n "$MANAGER_REQUESTED_FEATURES" ]]; then
    local feature="" allowed=(project-setup run pub-get android-dependencies pods-dependencies spm-dependencies ohos-dependencies native-dependencies flutter-precache web-dependencies upgrade-dependencies upgrade-pub upgrade-android upgrade-ios upgrade-macos upgrade-harmony upgrade-web upgrade-linux upgrade-windows upgrade-native export-all-dependencies extract export-private-dependencies import-all-dependencies import-dependencies import-private-dependencies export-gradle-dependencies import-gradle-dependencies export-pods-dependencies import-pods-dependencies export-spm-dependencies import-spm-dependencies export-ohos-dependencies import-ohos-dependencies export-native-dependencies import-native-dependencies export-precache-dependencies import-precache-dependencies export-web-dependencies import-web-dependencies sdk-version sdk-manage ohos-sdk-manage java-manage gradle-download package-ios package-android package-ohos codegen native-doctor harmony-doctor android-doctor ios-doctor web-doctor macos-doctor windows-doctor linux-doctor repair-android repair-imports repair-namespace repair-package-imports clean-build-artifacts maintenance) requested=("${(@s:,:)MANAGER_REQUESTED_FEATURES}")
    for feature in "${requested[@]}"; do
      (( ${allowed[(Ie)$feature]} )) || { print -u2 -r -- "✖ 未知功能动作：$feature"; return 2; }
    done
  fi
  (( ! MANAGER_NON_INTERACTIVE )) || [[ -n "$MANAGER_ACTION" ]] || { print -u2 '✖ 非交互调用必须明确 --action。'; return 2; }
}
# 不支持颜色时保留纯文本自述，确认前不创建日志或修改系统。
manager_intro_line() {
  local role="$1" message="$2" code='0;32'
  [[ "$role" != title ]] || code='1;32'
  if [[ -t 1 && -n "${TERM:-}" && "$TERM" != dumb && -z "${NO_COLOR+x}" &&
        "${PLAIN_OUTPUT:-0}" != 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]]; then
    /usr/bin/printf '\033[%sm%s\033[0m\n' "$code" "$message"
  else
    print -r -- "$message"
  fi
}
# 上级批量操作只刷新一次 Finder。
manager_restart_finder() {
  (( MANAGER_SKIP_RESTART )) && return 0
  /usr/bin/killall Finder "$@"
}
# 按原有功能白名单把 GUI 叶标识转换为包内动作，事件仍使用原 GUI 标识。
manager_prepare_gui_features() {
  local feature="" mapped="" prepared=() allowed=("${(@s:,:)MANAGER_UI_SCOPE}")
  MANAGER_GUI_LEAF_FEATURES="$MANAGER_REQUESTED_FEATURES"
  [[ -n "$MANAGER_REQUESTED_FEATURES" ]] || { MANAGER_GUI_LEAF_FEATURES="$MANAGER_UI_SCOPE"; return 0; }
  [[ "$MANAGER_REQUESTED_FEATURES" != ,* && "$MANAGER_REQUESTED_FEATURES" != *, && "$MANAGER_REQUESTED_FEATURES" != *,,* ]] || return 2
  for feature in ${(s:,:)MANAGER_REQUESTED_FEATURES}; do
    mapped="$feature"
    case "$MANAGER_PACKAGE_ID" in
      JobsFlutter*)
        if (( ${allowed[(Ie)$feature]} )); then
          mapped="${feature#flutter-}"
        fi
        ;;
      JobsTerminalOpener)
        case "$feature" in
          terminal_open) mapped=open ;;
          file_content) mapped=file-content ;;
          file_merge) mapped=file-merge ;;
          file_split) mapped=file-split ;;
          clean_build_artifacts) mapped=clean-build-artifacts ;;
          codegraph_bootstrap) mapped=codegraph-bootstrap ;;
        esac
        ;;
      JobsIOSTools) [[ "$feature" != pod_install ]] || mapped=ios-pod-install ;;
    esac
    if [[ "$MANAGER_ACTION" == cleanup ]]; then
      local cleanup_identifier="$(manager_gui_identifier "$mapped")"
      (( ${allowed[(Ie)$cleanup_identifier]} )) || { print -u2 -r -- "✖ 功能不属于本入口：$feature"; return 2; }
    fi
    prepared+=("$mapped")
  done
  MANAGER_REQUESTED_FEATURES="${(j:,:)prepared}"
}
# 兼容命令行包内动作，同时把 GUI 范围和状态统一为选择器叶 ID。
manager_gui_identifier() {
  local identifier="$1"
  case "$MANAGER_PACKAGE_ID" in
    JobsFlutter*)
      local gui_allowed=("${(@s:,:)MANAGER_UI_SCOPE}")
      (( ${gui_allowed[(Ie)$identifier]} )) || identifier="flutter-$identifier"
      ;;
    JobsTerminalOpener)
      case "$identifier" in
        open) identifier=terminal_open ;;
        file-content) identifier=file_content ;;
        file-merge) identifier=file_merge ;;
        file-split) identifier=file_split ;;
        clean-build-artifacts) identifier=clean_build_artifacts ;;
        codegraph-bootstrap) identifier=codegraph_bootstrap ;;
      esac
      ;;
    JobsIOSTools)
      [[ "$identifier" != ios-pod-install ]] || identifier=pod_install
      [[ "$identifier" != ios-clean-cache ]] || identifier=ios-clean-build-artifacts
      ;;
  esac
  print -nr -- "$identifier"
}
# 完整仓转交总管理器的受限范围，独立包使用随包源码且仍能整体复制。
manager_open_gui() {
  local -x JOBS_FINDER_STOP_REQUEST_FILE=""
  local entry="$(jobs_layout_file "${MANAGER_ENTRY_DIR:h}/Scripts/ManageFinderExtensions.zsh")" helper="$(jobs_layout_file "$MANAGER_ENTRY_DIR/Scripts/FinderManagerGUI.zsh")"
  local scope="$MANAGER_UI_SCOPE" identifier="" feature="" selected=() allowed=("${(@s:,:)MANAGER_UI_SCOPE}")
  if [[ -n "$MANAGER_REQUESTED_FEATURES" ]]; then
    for feature in ${(s:,:)MANAGER_REQUESTED_FEATURES}; do
      identifier="$(manager_gui_identifier "$feature")"
      (( ${allowed[(Ie)$identifier]} )) || { print -u2 -r -- "✖ 功能不属于本入口：$feature"; return 2; }
      selected+=("$identifier")
    done
    scope="${(j:,:)selected}"
  fi
  if [[ -f "$entry" ]]; then
    local arguments=(--scope "$scope" --action "${MANAGER_ACTION:-install}" --install-location "$JOBS_FINDER_INSTALL_LOCATION")
    [[ "${JOBS_FINDER_CLEANUP_BUILD_PRODUCTS:-0}" != 1 ]] || arguments+=(--cleanup-build-products)
    (( ! MANAGER_GUI_SESSION )) || arguments+=(--gui-session)
    exec /bin/zsh "$entry" "${arguments[@]}"
  fi
  if [[ ! -f "$helper" ]]; then
    /usr/bin/osascript -e 'display alert "缺少管理面板" message "请保留包含统一功能包的完整 MacOS@Extension 目录。" as critical'
    return 1
  fi
  source "$helper" || return 1
  jobs_launch_finder_manager_gui "${ZSH_ARGZERO:A}" "$scope" "${MANAGER_ACTION:-install}" "$MANAGER_GUI_SESSION"
}
# 后台操作的用途和副作用进入面板日志，不再读取终端输入。
manager_choose_action() {
  manager_intro_line title "━━━━━━━━━━ ${ZSH_ARGZERO:t} ━━━━━━━━━━"
  manager_intro_line body "来源：${MANAGER_ENTRY_DIR}；仅管理当前范围内的 Finder 功能。"
  manager_intro_line body '安装构建并启用菜单；卸载保留未选菜单；清理只删除已安装 App 对应构建产物。'
  return 0
}
# 逐叶回传真实运行状态；不使用无法核实的百分比。
manager_emit_progress() {
  local state="$1" feature="" message="" identifier="" event_state="" event_message=""
  case "$state" in
    running)
      case "$MANAGER_ACTION" in
        uninstall) message='正在卸载' ;;
        cleanup) message='正在清理构建产物' ;;
        *) message='正在安装 / 更新' ;;
      esac
      ;;
    succeeded) message='成功' ;;
    failed) message='失败，请查看下方日志' ;;
  esac
  for feature in ${(s:,:)MANAGER_GUI_LEAF_FEATURES}; do
    identifier="$(manager_gui_identifier "$feature")"
    event_state="$state"
    event_message="$message"
    if [[ "$MANAGER_ACTION" == uninstall && "$state" != running ]] && (( ${MANAGER_UNINSTALL_ABSENT_IDS[(Ie)$identifier]} )); then
      event_state=not-installed
      event_message='未安装，无需卸载'
    fi
    /usr/bin/printf '\nJOBS_MANAGER_EVENT\t%s\t%s\t%s\n' "$identifier" "$event_state" "$event_message"
  done
}
# 完整独立包也按叶区分无需卸载；只读预检不改变原业务事务。
manager_native_uninstall_identifier() {
  local identifier="$1"
  case "$MANAGER_PACKAGE_ID" in
    JobsFlutterTools)
      local gui_allowed=("${(@s:,:)MANAGER_UI_SCOPE}")
      (( ! ${gui_allowed[(Ie)$identifier]} )) || identifier="${identifier#flutter-}"
      ;;
    JobsTerminalOpener)
      case "$identifier" in
        terminal_open) identifier=open ;;
        file_content) identifier=file-content ;;
        file_merge) identifier=file-merge ;;
        file_split) identifier=file-split ;;
        clean_build_artifacts) identifier=clean-build-artifacts ;;
        codegraph_bootstrap) identifier=codegraph-bootstrap ;;
      esac
      ;;
    JobsIOSTools)
      [[ "$identifier" != pod_install ]] || identifier=ios-pod-install
      [[ "$identifier" != ios-clean-cache ]] || identifier=ios-clean-build-artifacts
      ;;
  esac
  print -nr -- "$identifier"
}
manager_load_uninstall_deployment() {
  source "$MANAGER_ENTRY_DIR/Scripts/【MacOS】AppDeployment.zsh/【MacOS】AppDeployment.zsh"
}
manager_prepare_uninstall_results() {
  MANAGER_UNINSTALL_ABSENT_IDS=()
  MANAGER_SKIP_UNINSTALL=0
  [[ "$MANAGER_ACTION" == uninstall ]] || return 0
  local package="$MANAGER_PACKAGE_ID" config="" app_id="" extension_name="" extension_id="" built_app="" app="" configured="" feature="" identifier="" native="" other_result=0
  local allowed=() requested=() identifiers=() enabled=() active=() seen=()
  case "$package" in
    JobsProjectTools) config="$HOME/Library/Application Support/JobsProjectTools/EnabledFeatures.txt"; app_id=com.jobs.JobsProjectTools; extension_name=JobsProjectToolsFinderSync.appex; extension_id=com.jobs.JobsProjectTools.FinderSyncExtension ;;
    JobsDesktopTools) config="$HOME/Library/Application Support/JobsDesktopTools/EnabledFeatures.txt"; app_id=com.jobs.desktoptools; extension_name=JobsDesktopToolsFinderSync.appex; extension_id=com.jobs.desktoptools.findersync ;;
    JobsFlutterTools) config="$HOME/Library/Application Support/JobsFinderExtensions/flutter-tools-features.conf"; app_id=com.jobs.JobsFlutterTools; extension_name=JobsFlutterToolsFinderSync.appex; extension_id=com.jobs.JobsFlutterTools.FinderSyncExtension ;;
    JobsTerminalOpener) config="$HOME/Library/Application Support/JobsTerminalOpener/EnabledFinderMenuFeatures.txt"; app_id=com.jobs.JobsTerminalOpener; extension_name=JobsTerminalFinderSync.appex; extension_id=com.jobs.JobsTerminalOpener.FinderSyncExtension ;;
    JobsIOSTools) config="$HOME/Library/Application Support/JobsIOSTools/EnabledFeatures.txt"; app_id=com.jobs.JobsIOSTools; extension_name=JobsIOSToolsFinderSync.appex; extension_id=com.jobs.JobsIOSTools.FinderSyncExtension ;;
    *) return 1 ;;
  esac
  for feature in ${(s:,:)MANAGER_UI_SCOPE}; do
    allowed+=("$(manager_native_uninstall_identifier "$feature")")
  done
  [[ "$package" != JobsProjectTools ]] || allowed+=(git-sourcetree)
  [[ "$package" != JobsTerminalOpener ]] || allowed+=(pod-install flutter-pub-get git-empty-commit-push)
  for feature in ${(s:,:)MANAGER_GUI_LEAF_FEATURES}; do
    native="$(manager_native_uninstall_identifier "$feature")"
    (( ${allowed[(Ie)$native]} )) || { print -u2 -r -- "✖ 功能不属于本入口：$feature"; return 2; }
    requested+=("$native")
    identifiers+=("$(manager_gui_identifier "$native")")
  done
  manager_load_uninstall_deployment || return $?
  built_app="${JOBS_FINDER_BUILT_APP_PATH:-$MANAGER_ENTRY_DIR/work/DerivedData/Build/Products/Debug/$package.app}"
  [[ "$built_app" == /* && "${built_app:t}" == "$package.app" ]] || return 2
  app="$(jobs_deployment_app_path "$built_app")" || return $?
  if [[ ! -e "$app" && ! -L "$app" ]]; then
    MANAGER_UNINSTALL_ABSENT_IDS=("${identifiers[@]}")
    MANAGER_SKIP_UNINSTALL=1
    return 0
  fi
  jobs_deployment_validate_app "$app" "$app_id" "$extension_name" "$extension_id" || return $?
  jobs_deployment_has_other_enabled "$app" "$extension_id" || other_result=$?
  (( other_result != 0 )) || return 0
  (( other_result == 1 )) || return "$other_result"
  [[ -e "$config" || -L "$config" ]] || return 0
  [[ -f "$config" && -r "$config" && ! -L "$config" && ! -L "${config:h}" ]] || return 1
  (( $(/usr/bin/wc -c < "$config") <= 8192 )) || return 1
  configured="$(/bin/cat "$config")" || return 1
  [[ -z "$configured" || ( "$configured" != ,* && "$configured" != *, && "$configured" != *,,* ) ]] || return 1
  for feature in ${(s:,:)configured}; do
    native="$feature"
    [[ "$package" != JobsIOSTools || "$native" != ios-clean-cache ]] || native=ios-clean-build-artifacts
    (( ${allowed[(Ie)$native]} && ! ${seen[(Ie)$native]} )) || { print -u2 -r -- "✖ 已有功能配置损坏，停止：$config"; return 1; }
    seen+=("$native")
    enabled+=("$native")
  done
  local index=0
  for native in "${requested[@]}"; do
    (( index += 1 ))
    if (( ${enabled[(Ie)$native]} )); then
      active+=("$native")
    else
      MANAGER_UNINSTALL_ABSENT_IDS+=("${identifiers[$index]}")
    fi
  done
  MANAGER_REQUESTED_FEATURES="${(j:,:)active}"
  (( ${#active} > 0 )) || MANAGER_SKIP_UNINSTALL=1
  return 0
}

# 操作选择即最终确认，分支直接执行对应业务。
manager_main() {
  local manager_status=0
  setopt NO_NOMATCH
  manager_parse_options "$@" || { manager_status=$?; (( manager_status == 10 )) && return 0; return "$manager_status"; }
  if (( ! MANAGER_NON_INTERACTIVE )); then
    manager_open_gui
    return $?
  fi
  manager_choose_action || return $?
  manager_prepare_uninstall_results || { manager_status=$?; manager_emit_progress failed; return "$manager_status"; }
  manager_emit_progress running
  if (( MANAGER_SKIP_UNINSTALL )); then
    manager_status=0
  else
    manager_execute_operation
    manager_status=$?
  fi
  if (( manager_status == 0 )); then
    manager_emit_progress succeeded
  else
    manager_emit_progress failed
  fi
  return "$manager_status"
}
# 校验与业务复用原分支；任何失败保留真实退出码。
manager_execute_operation() {
  if [[ "$MANAGER_ACTION" == cleanup ]]; then
    run_cleanup_operation
    return $?
  fi
  manager_validate_existing_configuration || return $?
  if [[ "$MANAGER_ACTION" == install ]]; then
    run_install_operation
  else
    run_uninstall_operation
  fi
}

# 损坏的已有配置不能被安装覆盖或被卸载解释成空选择。
manager_validate_existing_configuration() {
  local config="${HOME}/Library/Application Support/JobsFinderExtensions/flutter-tools-features.conf" configured="" feature="" allowed=(project-setup run pub-get android-dependencies pods-dependencies spm-dependencies ohos-dependencies native-dependencies flutter-precache web-dependencies upgrade-dependencies upgrade-pub upgrade-android upgrade-ios upgrade-macos upgrade-harmony upgrade-web upgrade-linux upgrade-windows upgrade-native export-all-dependencies extract export-private-dependencies import-all-dependencies import-dependencies import-private-dependencies export-gradle-dependencies import-gradle-dependencies export-pods-dependencies import-pods-dependencies export-spm-dependencies import-spm-dependencies export-ohos-dependencies import-ohos-dependencies export-native-dependencies import-native-dependencies export-precache-dependencies import-precache-dependencies export-web-dependencies import-web-dependencies sdk-version sdk-manage ohos-sdk-manage java-manage gradle-download package-ios package-android package-ohos codegen native-doctor harmony-doctor android-doctor ios-doctor web-doctor macos-doctor windows-doctor linux-doctor repair-android repair-imports repair-namespace repair-package-imports clean-build-artifacts maintenance)
  [[ -e "$config" || -L "$config" ]] || return 0
  [[ -f "$config" && -r "$config" && ! -L "$config" && ! -L "${config:h}" ]] || { print -u2 '✖ 已有功能配置类型或权限异常，停止。'; return 1; }
  configured="$(<"$config")" || return 1
  [[ -z "$configured" || ( "$configured" != ,* && "$configured" != *, && "$configured" != *,,* ) ]] || { print -u2 '✖ 已有功能配置CSV损坏，停止。'; return 1; }
  for feature in ${(s:,:)configured}; do
    (( ${allowed[(Ie)$feature]} )) || { print -u2 '✖ 已有功能配置包含未知动作，停止。'; return 1; }
  done
}

# 仅旧配置继承原生体检的六个平台；标记随同 CSV 一起原子发布。
jobs_flutter_doctor_selection() {
  local config="$1" value="$2" feature="" platform_actions=(android-doctor ios-doctor web-doctor macos-doctor windows-doctor linux-doctor)
  if [[ ",$value," == *,native-doctor,* ]] && ! /usr/bin/xattr -p com.jobs.flutter.platform-doctors "$config" >/dev/null 2>&1; then
    for feature in "${platform_actions[@]}"; do
      [[ ",$value," != *",$feature,"* ]] || { print -nr -- "$value"; return 0; }
    done
    value+=",${(j:,:)platform_actions}"
  fi
  print -nr -- "$value"
}
# 共享宿主只减去指定动作；仍有其它动作时保留完整 App 和配置。
manager_plan_shared_removal() {
  MANAGER_PARTIAL_REMOVAL=0
  [[ -n "$MANAGER_REQUESTED_FEATURES" ]] || return 0
  local config="${HOME}/Library/Application Support/JobsFinderExtensions/flutter-tools-features.conf" feature="" configured="" temporary=""
  local allowed=(project-setup run pub-get android-dependencies pods-dependencies spm-dependencies ohos-dependencies native-dependencies flutter-precache web-dependencies upgrade-dependencies upgrade-pub upgrade-android upgrade-ios upgrade-macos upgrade-harmony upgrade-web upgrade-linux upgrade-windows upgrade-native export-all-dependencies extract export-private-dependencies import-all-dependencies import-dependencies import-private-dependencies export-gradle-dependencies import-gradle-dependencies export-pods-dependencies import-pods-dependencies export-spm-dependencies import-spm-dependencies export-ohos-dependencies import-ohos-dependencies export-native-dependencies import-native-dependencies export-precache-dependencies import-precache-dependencies export-web-dependencies import-web-dependencies sdk-version sdk-manage ohos-sdk-manage java-manage gradle-download package-ios package-android package-ohos codegen native-doctor harmony-doctor android-doctor ios-doctor web-doctor macos-doctor windows-doctor linux-doctor repair-android repair-imports repair-namespace repair-package-imports clean-build-artifacts maintenance) requested=("${(@s:,:)MANAGER_REQUESTED_FEATURES}") enabled=() remaining=()
  for feature in "${requested[@]}"; do
    (( ${allowed[(Ie)$feature]} )) || { print -u2 -r -- "✖ 未知动作：$feature"; return 2; }
  done
  if [[ -f "$config" ]]; then
    configured="$(jobs_flutter_doctor_selection "$config" "$(<"$config")")" || return 1
    enabled=(${(s:,:)configured})
  else
    local metadata=""
    metadata="$(/usr/bin/pluginkit -m -i "$EXTENSION_ID" -A -D -vv 2>/dev/null)"
    if print -r -- "$metadata" | /usr/bin/grep -q '^+'; then
      enabled=("${allowed[@]}")
    else
      enabled=()
    fi
  fi
  for feature in "${enabled[@]}"; do
    (( ${allowed[(Ie)$feature]} )) || { print -u2 '✖ 已有功能配置无法解析，停止卸载。'; return 1; }
    (( ${requested[(Ie)$feature]} )) || remaining+=("$feature")
  done
  (( ${#remaining} > 0 )) || return 0
  [[ ! -L "$config" && ! -L "${config:h}" ]] || { print -u2 '✖ 配置路径是符号链接，停止。'; return 1; }
  /bin/mkdir -p "${config:h}" || return 1
  temporary="$(/usr/bin/mktemp "${config}.XXXXXX")" || return 1
  if ! print -nr -- "${(j:,:)remaining}" > "$temporary" || ! /bin/chmod 600 "$temporary" ||
     ! /usr/bin/xattr -w com.jobs.flutter.platform-doctors 1 "$temporary" || ! /bin/mv -f "$temporary" "$config"; then
    /bin/rm -f -- "$temporary"
    return 1
  fi
  print -r -- "✔ 仅关闭所选动作，保留：${(j:,:)remaining}"
  manager_restart_finder 2>/dev/null || true
  MANAGER_PARTIAL_REMOVAL=1
}
# 旧单项入口安装时合并该动作；不指定范围的独立包入口启用全部动作。
manager_persist_flutter_selection() {
  manager_validate_install_configuration_snapshot || return $?
  local config="${HOME}/Library/Application Support/JobsFinderExtensions/flutter-tools-features.conf" feature="" temporary="" existing=""
  local allowed=(project-setup run pub-get android-dependencies pods-dependencies spm-dependencies ohos-dependencies native-dependencies flutter-precache web-dependencies upgrade-dependencies upgrade-pub upgrade-android upgrade-ios upgrade-macos upgrade-harmony upgrade-web upgrade-linux upgrade-windows upgrade-native export-all-dependencies extract export-private-dependencies import-all-dependencies import-dependencies import-private-dependencies export-gradle-dependencies import-gradle-dependencies export-pods-dependencies import-pods-dependencies export-spm-dependencies import-spm-dependencies export-ohos-dependencies import-ohos-dependencies export-native-dependencies import-native-dependencies export-precache-dependencies import-precache-dependencies export-web-dependencies import-web-dependencies sdk-version sdk-manage ohos-sdk-manage java-manage gradle-download package-ios package-android package-ohos codegen native-doctor harmony-doctor android-doctor ios-doctor web-doctor macos-doctor windows-doctor linux-doctor repair-android repair-imports repair-namespace repair-package-imports clean-build-artifacts maintenance) requested=() result=()
  typeset -U result
  if [[ -n "$MANAGER_REQUESTED_FEATURES" ]]; then
    requested=("${(@s:,:)MANAGER_REQUESTED_FEATURES}")
    if [[ -f "$config" ]]; then
      existing="$(jobs_flutter_doctor_selection "$config" "$(<"$config")")" || return 1
    fi
    result=(${(s:,:)existing})
  else
    requested=("${allowed[@]}")
  fi
  for feature in "${requested[@]}"; do
    (( ${allowed[(Ie)$feature]} )) || { log "✖ 未知 Flutter 动作：$feature"; return 2; }
    result+=("$feature")
  done
  /bin/mkdir -p "${config:h}" || return 1
  temporary="$(/usr/bin/mktemp "${config}.XXXXXX")" || return 1
  if ! print -nr -- "${(j:,:)result}" > "$temporary" || ! /bin/chmod 600 "$temporary" ||
     ! /usr/bin/xattr -w com.jobs.flutter.platform-doctors 1 "$temporary" || ! /bin/mv -f "$temporary" "$config"; then
    /bin/rm -f -- "$temporary"
    return 1
  fi
  manager_record_install_configuration
}

# 从本包加载部署函数；独立复制不依赖上级仓库。
manager_load_deployment() {
  local package_root="${MANAGER_ENTRY_DIR:-$(jobs_layout_directory "$ZSH_ARGZERO" 1)}"
  source "$package_root/Scripts/【MacOS】AppDeployment.zsh/【MacOS】AppDeployment.zsh"
}
# 只清理当前宿主的历史构建根，保留已安装 App、功能配置和登记。
manager_cleanup_existing_build_products() {
  manager_load_deployment || return $?
  local built_app=""
  built_app="$(manager_built_application_path)" || return $?
  jobs_deployment_cleanup_existing_build_products "$built_app" "${built_app:h:h:h:h}" com.jobs.JobsFlutterTools JobsFlutterToolsFinderSync.appex com.jobs.JobsFlutterTools.FinderSyncExtension
}
# 清理入口不进入共享叶配置校验、安装或卸载分支。
run_cleanup_operation() {
  manager_cleanup_existing_build_products
}
# 总面板可传入它自己的构建产物，但不能改变本包 App 名与身份。
manager_built_application_path() {
  local package_root="${MANAGER_ENTRY_DIR:-$(jobs_layout_directory "$ZSH_ARGZERO" 1)}" built_app=""
  built_app="${JOBS_FINDER_BUILT_APP_PATH:-$package_root/work/DerivedData/Build/Products/Debug/JobsFlutterTools.app}"
  [[ "$built_app" == /* && "${built_app:t}" == JobsFlutterTools.app ]] || return 2
  print -r -- "$built_app"
}
# App 事务开始前保存共享功能配置，登记失败时恢复原字节和权限。
manager_capture_install_configuration() {
  local temporary_root="${TMPDIR:-/tmp}"
  MANAGER_DEPLOYMENT_CONFIG="${HOME}/Library/Application Support/JobsFinderExtensions/flutter-tools-features.conf"
  MANAGER_DEPLOYMENT_CONFIG_BACKUP="$(/usr/bin/mktemp -d "${temporary_root%/}/JobsFinderConfiguration.XXXXXXXX")" || return 1
  [[ ! -L "$MANAGER_DEPLOYMENT_CONFIG" && ! -L "${MANAGER_DEPLOYMENT_CONFIG:h}" ]] || return 1
  if [[ -e "$MANAGER_DEPLOYMENT_CONFIG" ]]; then
    [[ -f "$MANAGER_DEPLOYMENT_CONFIG" ]] || return 1
    /bin/cp -p "$MANAGER_DEPLOYMENT_CONFIG" "$MANAGER_DEPLOYMENT_CONFIG_BACKUP/original" || return 1
  fi
}
# 读取原配置后不覆盖外部编辑，缺失与空配置分别保留。
manager_validate_install_configuration_snapshot() {
  [[ -n "${MANAGER_DEPLOYMENT_CONFIG_BACKUP:-}" ]] || return 0
  if [[ -f "$MANAGER_DEPLOYMENT_CONFIG_BACKUP/original" ]]; then
    /usr/bin/cmp -s "$MANAGER_DEPLOYMENT_CONFIG" "$MANAGER_DEPLOYMENT_CONFIG_BACKUP/original"
  else
    [[ ! -e "$MANAGER_DEPLOYMENT_CONFIG" && ! -L "$MANAGER_DEPLOYMENT_CONFIG" ]]
  fi
}
# 发布完成后记录本次写入，退出时不覆盖其它进程的后续修改。
manager_record_install_configuration() {
  [[ -n "${MANAGER_DEPLOYMENT_CONFIG_BACKUP:-}" ]] || return 0
  /bin/cp -p "$MANAGER_DEPLOYMENT_CONFIG" "$MANAGER_DEPLOYMENT_CONFIG_BACKUP/published"
}
# 清理本次私有配置快照；失败恢复未完成时保留以便核对。
manager_release_install_configuration() {
  [[ -n "${MANAGER_DEPLOYMENT_CONFIG_BACKUP:-}" ]] || return 0
  [[ -d "$MANAGER_DEPLOYMENT_CONFIG_BACKUP" && ! -L "$MANAGER_DEPLOYMENT_CONFIG_BACKUP" && "${MANAGER_DEPLOYMENT_CONFIG_BACKUP:t}" == JobsFinderConfiguration.* ]] || return 1
  /bin/rm -r -- "$MANAGER_DEPLOYMENT_CONFIG_BACKUP" || return 1
  MANAGER_DEPLOYMENT_CONFIG_BACKUP=""
}
# 部署未提交时，App 和已发布配置一起撤回；失败保留备份与真实错误。
manager_rollback_install_deployment() {
  local original_result="${1:-$?}" temporary="" recovery_failed=0
  if [[ -n "${MANAGER_DEPLOYMENT_CONFIG_BACKUP:-}" && -f "$MANAGER_DEPLOYMENT_CONFIG_BACKUP/published" ]]; then
    if /usr/bin/cmp -s "$MANAGER_DEPLOYMENT_CONFIG" "$MANAGER_DEPLOYMENT_CONFIG_BACKUP/published"; then
      if [[ -f "$MANAGER_DEPLOYMENT_CONFIG_BACKUP/original" ]]; then
        temporary="$(/usr/bin/mktemp "${MANAGER_DEPLOYMENT_CONFIG}.restore.XXXXXXXX")" || recovery_failed=1
        if (( ! recovery_failed )); then
          /bin/cp -p "$MANAGER_DEPLOYMENT_CONFIG_BACKUP/original" "$temporary" && /bin/mv -f "$temporary" "$MANAGER_DEPLOYMENT_CONFIG" || recovery_failed=1
        fi
      else
        /bin/rm -f -- "$MANAGER_DEPLOYMENT_CONFIG" || recovery_failed=1
      fi
    else
      print -u2 -r -- "⚠ 配置已被外部修改，未覆盖；保留备份：$MANAGER_DEPLOYMENT_CONFIG_BACKUP"
      recovery_failed=1
    fi
  fi
  if (( $+functions[jobs_deployment_rollback] )); then
    jobs_deployment_rollback || recovery_failed=1
  fi
  if (( ! recovery_failed )); then
    manager_release_install_configuration || true
  fi
  return "$original_result"
}
# 只读取进程的真实可执行路径，不能按模糊名称结束面板或其它应用。
manager_host_process_records() {
  /bin/ps -ww -U "$(/usr/bin/id -u)" -o pid=,comm=
}
# 上层已核验精确 Bundle 路径，仅向该宿主实例请求正常退出。
manager_signal_host_termination() {
  local current_path=""
  current_path="$(/bin/ps -ww -p "$1" -o comm= 2>/dev/null)" || return 0
  [[ "$current_path" == "$2" ]] || { print -u2 '✖ 宿主进程路径已变化，未结束该进程。'; return 1; }
  /bin/kill -TERM "$1"
}
# 等待旧宿主退出，避免随后 open 复用仍在原构建位置运行的实例。
manager_wait_host_termination() {
  local attempt=0
  for attempt in {1..30}; do
    /bin/kill -0 "$1" 2>/dev/null || return 0
    /bin/sleep 0.1
  done
  print -u2 -r -- "✖ 旧宿主尚未退出，请退出该宿主后重新安装：$1"
  return 1
}
# 安装切换仅停止已核验 App 的宿主；保留其它应用、面板及未知同名进程。
manager_stop_previous_hosts() {
  local candidate="" expected="" process_id="" executable_path="" applications_root="" records=""
  local candidates=("$MANAGER_DEPLOYMENT_BUILT_APP_PATH" "$APP_PATH" "${JOBS_DEPLOYMENT_PREVIOUS_APPS[@]}") executables=()
  typeset -U candidates executables
  applications_root="$(jobs_deployment_applications_root)" || return $?
  candidates+=("$applications_root/JobsFlutterTools.app")
  for candidate in "${candidates[@]}"; do
    [[ -n "$candidate" ]] || continue
    jobs_deployment_validate_app "$candidate" com.jobs.JobsFlutterTools JobsFlutterToolsFinderSync.appex com.jobs.JobsFlutterTools.FinderSyncExtension >/dev/null 2>&1 || continue
    executables+=("$candidate/Contents/MacOS/JobsFlutterTools")
  done
  records="$(manager_host_process_records)" || return $?
  while read -r process_id executable_path; do
    [[ "$process_id" == <-> && "$process_id" != "$$" && "$process_id" != "$PPID" ]] || continue
    (( ${executables[(Ie)$executable_path]} )) || continue
    print -r -- "ℹ 退出旧宿主实例：$executable_path（PID $process_id）"
    manager_signal_host_termination "$process_id" "$executable_path" || return $?
    manager_wait_host_termination "$process_id" || return $?
  done <<< "$records"
}
# 构建完成后部署完整 App，再让原登记逻辑使用选中位置。
manager_deploy_built_application() {
  manager_load_deployment || exit $?
  local built_app="$APP_PATH"
  MANAGER_DEPLOYMENT_BUILT_APP_PATH="$built_app"
  manager_capture_install_configuration || exit $?
  jobs_deployment_install "$built_app" com.jobs.JobsFlutterTools JobsFlutterToolsFinderSync.appex com.jobs.JobsFlutterTools.FinderSyncExtension || exit $?
  APP_PATH="$(jobs_deployment_app_path "$built_app")" || exit $?
  EXTENSION_PATH="$APP_PATH/Contents/PlugIns/JobsFlutterToolsFinderSync.appex"
  jobs_deployment_retire_other_copies "$APP_PATH" com.jobs.JobsFlutterTools JobsFlutterToolsFinderSync.appex com.jobs.JobsFlutterTools.FinderSyncExtension || exit $?
  manager_stop_previous_hosts || exit $?
}
# 仅在部署提交后清理本包此次 DerivedData；失败只提示，不撤回已安装的 App。
manager_cleanup_build_products() {
  [[ "${JOBS_FINDER_CLEANUP_BUILD_PRODUCTS:-0}" == 1 ]] || return 0
  local package_root="${MANAGER_ENTRY_DIR:-$(jobs_layout_directory "$ZSH_ARGZERO" 1)}"
  if ! jobs_deployment_cleanup_build_products "$MANAGER_DEPLOYMENT_BUILT_APP_PATH" "$package_root/work/DerivedData" com.jobs.JobsFlutterTools JobsFlutterToolsFinderSync.appex com.jobs.JobsFlutterTools.FinderSyncExtension; then
    print -u2 -r -- '⚠ App 已安装成功，但清除此轮构建产物失败；已保留应用程序目录中的 App，请查看日志。'
  fi
  return 0
}
# 登记和配置均成功才释放旧 App 备份；退出失败由部署事务恢复。
manager_commit_deployment() {
  jobs_deployment_commit || exit $?
  manager_release_install_configuration || exit $?
  manager_cleanup_build_products
}
# 精确删除所选位置；不枚举或全局禁用同 ID 的其它副本。
manager_remove_selected_application() {
  if [[ "${JOBS_FINDER_INSTALL_LOCATION:-build}" == applications ]]; then
    jobs_deployment_uninstall "$1" com.jobs.JobsFlutterTools JobsFlutterToolsFinderSync.appex com.jobs.JobsFlutterTools.FinderSyncExtension
  else
    jobs_deployment_validate_app "$1" com.jobs.JobsFlutterTools JobsFlutterToolsFinderSync.appex com.jobs.JobsFlutterTools.FinderSyncExtension || return $?
    jobs_deployment_unregister_app "$1" JobsFlutterToolsFinderSync.appex || return $?
    /bin/rm -r -- "$1"
  fi
}
# 共享叶移除先保留其它配置，最后一叶才删除本次选中位置的 App。
manager_uninstall_selected_application() {
  manager_load_deployment || return $?
  local built_app="" selected_app="" other_enabled=0 config="" configured="" entry="" normalized="" temporary=""
  local allowed=() requested=() remaining=() values=()
  built_app="$(manager_built_application_path)" || return $?
  selected_app="$(jobs_deployment_app_path "$built_app")" || return $?
  if [[ ! -e "$selected_app" && ! -L "$selected_app" ]]; then
    print -r -- "ℹ 所选位置未安装，无需卸载：$selected_app"
    return 0
  fi
  jobs_deployment_validate_app "$selected_app" com.jobs.JobsFlutterTools JobsFlutterToolsFinderSync.appex com.jobs.JobsFlutterTools.FinderSyncExtension || return $?
  jobs_deployment_has_other_enabled "$selected_app" com.jobs.JobsFlutterTools.FinderSyncExtension || other_enabled=$?
  (( other_enabled <= 1 )) || return "$other_enabled"
  if (( other_enabled == 0 )); then
    print -r -- 'ℹ 另一位置的副本正在使用；只移除所选副本，保留公共配置。'
    manager_remove_selected_application "$selected_app"
    return $?
  fi
  config="${HOME}/Library/Application Support/JobsFinderExtensions/flutter-tools-features.conf"
  for entry in ${(s:,:)MANAGER_UI_SCOPE}; do
    normalized="$entry"
    case JobsFlutterTools in
      JobsFlutterTools) normalized="${entry#flutter-}" ;;
      JobsTerminalOpener)
        case "$entry" in
          terminal_open) normalized=open ;;
          file_content) normalized=file-content ;;
          file_merge) normalized=file-merge ;;
          file_split) normalized=file-split ;;
          clean_build_artifacts) normalized=clean-build-artifacts ;;
          codegraph_bootstrap) normalized=codegraph-bootstrap ;;
        esac ;;
      JobsIOSTools) [[ "$entry" != pod_install ]] || normalized=ios-pod-install ;;
    esac
    allowed+=("$normalized")
  done
  requested=("${allowed[@]}")
  [[ -z "$MANAGER_REQUESTED_FEATURES" ]] || requested=("${(@s:,:)MANAGER_REQUESTED_FEATURES}")
  configured="${(j:,:)allowed}"
  if [[ -e "$config" || -L "$config" ]]; then
    [[ -f "$config" && ! -L "$config" && -r "$config" && ! -L "${config:h}" ]] || return 1
    configured="$(jobs_flutter_doctor_selection "$config" "$(<"$config")")" || return 1
  fi
  for entry in ${(s:,:)configured}; do
    [[ "$entry" != ios-clean-cache ]] || entry=ios-clean-build-artifacts
    (( ${allowed[(Ie)$entry]} )) || return 1
    (( ${requested[(Ie)$entry]} )) || remaining+=("$entry")
  done
  if (( ${#remaining} > 0 )); then
    [[ ! -L "$config" && ! -L "${config:h}" ]] || return 1
    /bin/mkdir -p "${config:h}" || return 1
    temporary="$(/usr/bin/mktemp "${config}.XXXXXXXX")" || return 1
    if ! print -nr -- "${(j:,:)remaining}" > "$temporary" || ! /bin/chmod 600 "$temporary" ||
     ! /usr/bin/xattr -w com.jobs.flutter.platform-doctors 1 "$temporary" || ! /bin/mv -f "$temporary" "$config"; then
      /bin/rm -f -- "$temporary"
      return 1
    fi
    print -r -- "✔ 仅关闭所选动作，保留：${(j:,:)remaining}；位置：$selected_app"
    manager_restart_finder 2>/dev/null || true
    return 0
  fi
  manager_remove_selected_application "$selected_app" || return $?
  [[ ! -e "$config" ]] || /bin/rm -f -- "$config" || return $?
  manager_restart_finder 2>/dev/null || true
}

# 原install实现只在所选分支加载，保留可独立复制运行的能力。
run_install_operation() {
(
# EXIT 属于整个安装子 Shell，不能在部署辅助函数返回时提前回滚。
TRAPEXIT() {
  local original_result=$?
  if (( $+functions[manager_rollback_install_deployment] )); then
    manager_rollback_install_deployment "$original_result"
  fi
  return "$original_result"
}
# 脚本自述：
# - 脚本名称：ManageExtension.zsh（App 内部后台管理器）
# - 核心用途：独立构建、注册并启用 Flutter 开发辅助工具 Finder 扩展。
# - 影响范围：构建本工程、启用全部 Flutter 子动作并重启 Finder；不安装 SDK 或执行项目业务。
# - 运行提示：按空回车继续安装，Ctrl+C 取消。

SCRIPT_DIR=""
PROJECT_ROOT=""
LOG_FILE=""
APP_PATH=""
EXTENSION_PATH=""
EXTENSION_ID="com.jobs.JobsFlutterTools.FinderSyncExtension"
# 只计算展示位置，不修改目录与系统注册；脚本位于工程根，源码就是本目录。
prepare_display_context() {
  SCRIPT_DIR="$(jobs_layout_directory "${MANAGER_SCRIPT_SOURCE:-$ZSH_ARGZERO}" 1)"
  PROJECT_ROOT="${SCRIPT_DIR}"
  LOG_FILE="${TMPDIR:-/tmp/}JobsFlutterToolsInstall.log"
  APP_PATH="${PROJECT_ROOT}/work/DerivedData/Build/Products/Debug/JobsFlutterTools.app"
  EXTENSION_PATH="${APP_PATH}/Contents/PlugIns/JobsFlutterToolsFinderSync.appex"
}
# 自述标题和正文均为绿色，非交互输出使用纯文本。
intro_line() {
  local role="$1" message="$2"
  if [[ -t 1 && -n "${TERM:-}" && "${TERM}" != dumb && -z "${NO_COLOR+x}" &&
        "${PLAIN_OUTPUT:-0}" != 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]]; then
    if [[ "$role" == title ]]; then
      /usr/bin/printf '\033[1;32m%s\033[0m\n' "$message"
    else
      /usr/bin/printf '\033[0;32m%s\033[0m\n' "$message"
    fi
  else
    print -r -- "$message"
  fi
}
# 展示安装范围，回车后执行构建与注册，非空输入跳过。
show_script_intro_and_wait() {
  prepare_display_context
  intro_line title '━━━━━━━━━━ 安装 Flutter 开发辅助工具 Finder 扩展 ━━━━━━━━━━'
  intro_line body "1、源码：${PROJECT_ROOT}；构建并注册本工程，不下载第三方依赖。"
  intro_line body "2、产物：${APP_PATH}；请保留该路径供系统启动扩展。"
  intro_line body '3、影响：启用全部 Flutter 子动作、停用旧 Flutter 菜单并重启 Finder；需要逐项选择请运行上级总安装器。'
  intro_line body "4、日志：${LOG_FILE}；Ctrl+C 取消。"
  [[ -t 0 ]] || { print -u2 -r -- '错误：请在可交互终端运行。'; exit 1; }
  local jobs_intro_answer=""
  while true; do
    IFS= read -r "jobs_intro_answer?$(jobs_prompt_render '按回车继续，Ctrl+C 取消：')" || exit 130
    [[ -z "$jobs_intro_answer" ]] && break
  done
}
# 确认后初始化当前脚本与独立日志。
initialize_runtime() {
  setopt NO_NOMATCH PIPE_FAIL
  : > "$LOG_FILE"
}
# 同步显示并保存安装诊断。
log() {
  print -r -- "$*" | jobs_prompt_tee "$LOG_FILE"
}
# 检查完整 Xcode 与本工程文件，不自动改 xcode-select。
check_environment() {
  [[ "$(/usr/bin/uname -s)" == Darwin ]] || { log '✖ 仅支持 macOS。'; exit 1; }
  [[ -d "${PROJECT_ROOT}/JobsFlutterTools.xcodeproj" ]] || { log '✖ 缺少本工程。'; exit 1; }
  local command_path=""
  for command_path in /usr/bin/xcodebuild /usr/bin/xcrun /usr/bin/pluginkit /usr/bin/open /usr/bin/killall; do
    [[ -x "$command_path" ]] || { log "✖ 缺少系统命令：$command_path"; exit 1; }
  done
  /usr/bin/xcodebuild -version 2>&1 | /usr/bin/tee -a "$LOG_FILE" || { log '✖ 请选择完整 Xcode 并完成首次启动。'; exit 1; }
  /usr/bin/xcrun --sdk macosx --show-sdk-path 2>&1 | /usr/bin/tee -a "$LOG_FILE" || { log '✖ macOS SDK 不可用。'; exit 1; }
}
# 构建时禁止 Build Phase 注册，成功后由本入口统一处理。
build_extension() {
  log "来源：本地源码 ${PROJECT_ROOT}"
  log "目标：${APP_PATH}"
  JOBS_SKIP_FINDER_EXTENSION_BUILD_PHASE=1 /usr/bin/xcodebuild \
    -project "${PROJECT_ROOT}/JobsFlutterTools.xcodeproj" \
    -scheme JobsFlutterTools -configuration Debug \
    -destination "platform=macOS,arch=$(/usr/bin/uname -m)" \
    -derivedDataPath "${PROJECT_ROOT}/work/DerivedData" build 2>&1 | /usr/bin/tee -a "$LOG_FILE"
  local build_result=${pipestatus[1]}
  (( build_result == 0 )) || { log "✖ 构建失败，退出码 ${build_result}。"; exit "$build_result"; }
  [[ -d "$EXTENSION_PATH" ]] || { log '✖ 构建成功但缺少 Finder 扩展产物。'; exit 1; }
}
# 独立安装明确启用全部子动作；总安装器负责按本次勾选写入精确清单。
persist_all_flutter_features() {
  local config_dir="${HOME}/Library/Application Support/JobsFinderExtensions"
  local config_path="${config_dir}/flutter-tools-features.conf"
  local temporary_path=""
  /bin/mkdir -p "$config_dir" || return 1
  temporary_path="$(/usr/bin/mktemp "${config_path}.XXXXXX")" || return 1
  if ! print -nr -- 'project-setup,run,pub-get,android-dependencies,pods-dependencies,spm-dependencies,ohos-dependencies,native-dependencies,flutter-precache,web-dependencies,upgrade-dependencies,upgrade-pub,upgrade-android,upgrade-ios,upgrade-macos,upgrade-harmony,upgrade-web,upgrade-linux,upgrade-windows,upgrade-native,export-all-dependencies,extract,export-private-dependencies,import-all-dependencies,import-dependencies,import-private-dependencies,export-gradle-dependencies,import-gradle-dependencies,export-pods-dependencies,import-pods-dependencies,export-spm-dependencies,import-spm-dependencies,export-ohos-dependencies,import-ohos-dependencies,export-native-dependencies,import-native-dependencies,export-precache-dependencies,import-precache-dependencies,export-web-dependencies,import-web-dependencies,sdk-version,sdk-manage,ohos-sdk-manage,java-manage,gradle-download,package-ios,package-android,package-ohos,codegen,native-doctor,harmony-doctor,android-doctor,ios-doctor,web-doctor,macos-doctor,windows-doctor,linux-doctor,repair-android,repair-imports,repair-namespace,repair-package-imports,clean-build-artifacts,maintenance' > "$temporary_path" ||
     ! /bin/chmod 600 "$temporary_path" || ! /usr/bin/xattr -w com.jobs.flutter.platform-doctors 1 "$temporary_path" ||
     ! /bin/mv -f "$temporary_path" "$config_path"; then
    /bin/rm -f -- "$temporary_path"
    log '✖ 无法保存 Flutter 子功能选择。'
    return 1
  fi
  log "✔ 全部 Flutter 子功能已启用：${config_path}"
}
# 仅注册固定扩展，在 App 开启后允许系统弹出自动化与扩展权限请求。
register_extension() {
  /usr/bin/pluginkit -a "$EXTENSION_PATH" 2>&1 | /usr/bin/tee -a "$LOG_FILE" || exit 1
  /usr/bin/pluginkit -e use -i "$EXTENSION_ID" 2>&1 | /usr/bin/tee -a "$LOG_FILE" || exit 1
  persist_all_flutter_features || exit 1
  /bin/zsh "$(jobs_layout_file "$PROJECT_ROOT/Scripts/Tools/RetireLegacyFlutterMenus.zsh")" || exit 1
  /usr/bin/open "$APP_PATH" || { log '✖ 无法打开宿主 App。'; exit 1; }
  manager_restart_finder 2>&1 | /usr/bin/tee -a "$LOG_FILE" || log 'ℹ Finder 当前未运行。'
  log "✔ 已提交扩展启用请求；如菜单未出现，请在宿主中打开扩展设置。日志：${LOG_FILE}"
}
# 编排独立安装流程，确认前不产生业务副作用。
main() {
  show_script_intro_and_wait # 先展示范围，等待空回车后安装。
  initialize_runtime # 确认后准备脚本选项和日志。
  check_environment # 核验完整 Xcode、macOS SDK 与工程。
  build_extension # 只构建本工程并阻止重复注册。
  manager_deploy_built_application # 把完整 App 部署至本次选择的位置，失败保留原安装。
  register_extension # 注册固定扩展、打开宿主并刷新 Finder。
  manager_commit_deployment # 登记成功后提交部署事务。
}


# 外层统一负责交互；这里仅准备原分支的展示路径与经过验证的功能参数。
show_script_intro_and_wait() {
  (( $+functions[prepare_display_context] )) && prepare_display_context
  return 0
}
persist_all_flutter_features() {
  manager_persist_flutter_selection
}
main "$@"
)
}

# 原uninstall实现只在所选分支加载，保留可独立复制运行的能力。
run_uninstall_operation() {
(
# 脚本自述：
# - 脚本名称：ManageExtension.zsh（App 内部后台管理器）
# - 核心用途：禁用并注销 JobsFlutterTools 的 Finder 扩展，移除已登记的本应用构建产物。
# - 影响范围：仅处理固定 Bundle ID，保留项目源码与 Flutter SDK、FVM 本身；确认后重启 Finder。
# - 运行提示：先阅读内置自述并按回车，再核对路径并输入 YES；其它输入取消。

SCRIPT_DIR=""
SCRIPT_PATH=""
SCRIPT_BASENAME=""
LOG_FILE=""
EXTENSION_ID="com.jobs.JobsFlutterTools.FinderSyncExtension"
APP_ID="com.jobs.JobsFlutterTools"
EXTENSION_PATHS=()
APP_PATHS=()
# 准备显示路径，不写日志或修改扩展状态。
prepare_display_context() {
  SCRIPT_DIR="$(jobs_layout_directory "${MANAGER_SCRIPT_SOURCE:-$ZSH_ARGZERO}" 1)"
  SCRIPT_PATH="${ZSH_ARGZERO:A}"
  SCRIPT_BASENAME="【MacOS】管理Flutter开发辅助工具Finder扩展"
  LOG_FILE="${TMPDIR:-/tmp/}${SCRIPT_BASENAME}.log"
}
# 为交互终端显示红色标题和蓝色正文，其它输出保持纯文本。
intro_line() {
  local role="$1"
  local message="$2"
  if [[ -t 1 && -n "${TERM:-}" && "${TERM}" != dumb && -z "${NO_COLOR+x}" &&
        "${PLAIN_OUTPUT:-0}" != 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]]; then
    if [[ "${role}" == title ]]; then
      /usr/bin/printf '\033[1;32m%s\033[0m\n' "${message}"
    else
      /usr/bin/printf '\033[0;32m%s\033[0m\n' "${message}"
    fi
  else
    print -r -- "${message}"
  fi
}
# 先展示固定自述，再等待用户确认阅读，避免误触卸载。
show_script_intro_and_wait() {
  prepare_display_context
  intro_line title "================ Scripts/ManageExtension.zsh ================"
  intro_line body "1、核心用途：禁用、注销‘Flutter 开发辅助工具’右键菜单。"
  intro_line body "2、影响范围：只删除 Bundle ID 为 ${APP_ID} 的已登记 App；保留源码与 Flutter SDK、FVM 本身。"
  intro_line body "3、执行策略：回车后先显示待处理路径；输入 YES 才卸载并重启 Finder，其它输入取消。"
  intro_line body "4、取消方式：按 Ctrl+C；非交互输入会退出。"
  intro_line body "5、日志位置：${LOG_FILE}"
  if [[ ! -t 0 ]]; then
    intro_line body "错误：没有可交互输入，请在终端中执行。"
    exit 1
  fi
  local jobs_intro_answer=""
  while true; do
    IFS= read -r "jobs_intro_answer?$(jobs_prompt_render '按回车继续，Ctrl+C 取消：')" || exit 130
    [[ -z "$jobs_intro_answer" ]] && break
  done
}
# 用户确认阅读后初始化日志及 zsh 选项。
initialize_runtime() {
  setopt NO_NOMATCH
  setopt PIPE_FAIL
  : > "${LOG_FILE}"
}
# 同步输出到终端和本次运行日志。
log() {
  print -r -- "$1" | jobs_prompt_tee "${LOG_FILE}"
}
# 检查本次卸载需要的系统工具。
check_environment() {
  local executable=""
  [[ "$(/usr/bin/uname -s)" == Darwin ]] || { log '错误：仅支持 macOS。'; exit 1; }
  for executable in /usr/bin/pluginkit /usr/libexec/PlistBuddy /usr/bin/awk /usr/bin/pkill /usr/bin/killall /bin/rm; do
    [[ -x "${executable}" ]] || { log "错误：缺少 ${executable}"; exit 1; }
  done
}
# 精确核对 App 名称、真实目录和 Bundle ID，避免删除其它应用。
is_owned_app() {
  local candidate="$1"
  [[ "${candidate}" == /* && "${candidate:t}" == 'JobsFlutterTools.app' && -d "${candidate}" && ! -L "${candidate}" ]] || return 1
  [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "${candidate}/Contents/Info.plist" 2>/dev/null)" == "${APP_ID}" ]]
}
# 从固定扩展的系统注册信息收集路径，展示给用户核对。
collect_registered_paths() {
  local extension_path=""
  local app_path=""
  while IFS= read -r extension_path; do
    [[ "${extension_path}" == /*'/JobsFlutterTools.app/Contents/PlugIns/JobsFlutterToolsFinderSync.appex' ]] || continue
    EXTENSION_PATHS+=("${extension_path}")
    app_path="${extension_path%/Contents/PlugIns/JobsFlutterToolsFinderSync.appex}"
    if is_owned_app "${app_path}" && (( ! ${APP_PATHS[(Ie)${app_path}]} )); then
      APP_PATHS+=("${app_path}")
    fi
  done < <(/usr/bin/pluginkit -m -i "${EXTENSION_ID}" -A -D -vv 2>/dev/null | /usr/bin/awk '/Path = / { sub(/^.*Path = /, ""); print }')
  log "扩展 ID：${EXTENSION_ID}"
  for extension_path in "${EXTENSION_PATHS[@]}"; do
    log "注销路径：${extension_path}"
  done
  for app_path in "${APP_PATHS[@]}"; do
    log "删除已核验 App：${app_path}"
  done
  if (( ${#EXTENSION_PATHS[@]} == 0 )); then
    log '没有发现已登记副本；仅清除扩展启用状态并刷新 Finder。'
  fi
}
# 删除 App 和重启 Finder 之前要求明确输入 YES。
confirm_uninstall() {
  local answer=""
  read -r "?$(jobs_prompt_render '输入 YES 卸载上述固定扩展并重启 Finder，其它输入取消：')" answer
  if [[ "${answer}" != YES ]]; then
    log '已取消，没有修改应用或扩展注册。'
    exit 0
  fi
}
# 停用并注销指定扩展，只移除二次核验通过的自有 App。
uninstall_extension() {
  local extension_path=""
  local app_path=""
  /usr/bin/pluginkit -e ignore -i "${EXTENSION_ID}" 2>&1 | /usr/bin/tee -a "${LOG_FILE}" || log '提示：扩展可能已经停用或未安装。'
  /usr/bin/pkill -x 'JobsFlutterTools' 2>/dev/null || true
  /usr/bin/pkill -x 'JobsFlutterToolsFinderSync' 2>/dev/null || true
  for extension_path in "${EXTENSION_PATHS[@]}"; do
    /usr/bin/pluginkit -r "${extension_path}" 2>&1 | /usr/bin/tee -a "${LOG_FILE}" || { log "错误：注销失败 ${extension_path}"; exit 1; }
  done
  for app_path in "${APP_PATHS[@]}"; do
    is_owned_app "${app_path}" || { log "错误：App 核验发生变化，停止删除 ${app_path}"; exit 1; }
    /bin/rm -rf -- "${app_path}" || { log "错误：删除失败 ${app_path}"; exit 1; }
  done
  /bin/rm -f -- '/tmp/JobsFlutterToolsNeedsFinderRestart'
  /bin/rm -f -- "${HOME}/Library/Application Support/JobsFinderExtensions/flutter-tools-features.conf" || { log '错误：无法删除 Flutter 子功能选择。'; exit 1; }
  log '固定 Finder 扩展已停用；项目源码与 Flutter SDK、FVM 保留。'
}
# 刷新 Finder 使已卸载菜单退出显示。
refresh_finder() {
  manager_restart_finder 2>&1 | /usr/bin/tee -a "${LOG_FILE}" || log '提示：Finder 当前没有运行，无需重启。'
  log "卸载完成，日志：${LOG_FILE}"
}
# 编排自述、核验、明确确认和卸载。
main() {
  show_script_intro_and_wait # 先展示内置自述并等待阅读确认。
  initialize_runtime # 确认阅读后初始化选项和日志。
  check_environment # 检查系统和卸载命令。
  collect_registered_paths # 收集并显示固定扩展的真实注册路径。
  confirm_uninstall # 删除 App 及重启 Finder 前要求输入 YES。
  uninstall_extension # 精确注销扩展并清理核验通过的 App。
  refresh_finder # 刷新 Finder 并显示日志位置。
}


# 外层统一负责交互；卸载只进入所选位置实现，旧全副本枚举不参与本次管理。
manager_uninstall_selected_application
)
}

manager_main "$@"
