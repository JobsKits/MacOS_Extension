#!/bin/zsh
# shell: zsh
# 脚本自述：
# - 脚本名称：ManageFinderExtensions.zsh（App 内部后台管理器）
# - 核心用途：按面板已确认的范围安装、更新、卸载 Finder 功能或清除构建产物。
# - 影响范围：安装构建并登记所选扩展；卸载只关闭所选叶子，最后一项移除后卸载该扩展。独立清理只核验并移除未占用的构建产物。
# - 运行提示：直接打开原生管理面板，后台执行；同名 .app 入口不启动 Terminal。

# JOBS_SOURCE_LAYOUT_V1：源码同名包装与发布旧平铺目录分别解析，不改变运行时资源名。
# 保留实际文件路径；只有源码同名包装才向上还原原资源目录。
jobs_layout_directory() {
  local file="${1:A}" directory="${1:A:h}" levels="${2:-0}"
  [[ "${directory:t}" != "${file:t}" ]] || directory="${directory:h}"
  while (( levels > 0 )); do
    directory="${directory:h}"
    levels=$((levels - 1))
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

# ━━━━━━━━━━ 维护索引：面板 → 叶 ID → 安装单元 → 菜单 → 宿主业务 ━━━━━━━━━━
# 1、面板来源：管理面板/SelectFinderExtensionFeatures.swift 的 FeatureOption.all 与 FeatureGroup.all。
# 2、下方 SELECTABLE_FUNCTION_TITLE/PROJECT_KEY 将面板 leaf ID 映射到唯一安装单元；
#    parse_feature_selection 保留逐叶选择并去重工程，install_feature 负责分发。
# 3、IDE/Git：project-tools → 【MacOS】IDE 项目工具 ／ Git操作/Shared/ProjectMenuAction.swift →
#    JobsProjectToolsFinderSync/FinderSync.swift → AppDelegate.swift；配置在真实账户 Home
#    的 Library/Application Support/JobsProjectTools/EnabledFeatures.txt。
#    git-sourcetree 已移除；旧 ID 只保留卸载兼容，不在管理面板或右键菜单显示。
# 4、桌面：desktop-tools → 【MacOS】桌面模拟器与文件显示工具/Shared/DesktopMenuAction/DesktopMenuAction.swift。
#    固定顺序：ios-simulator-create → android-simulator-create → harmony-simulator-create →
#    android-simulator-repair → harmony-simulator-repair → hidden-files-toggle。
#    JobsDesktopToolsFinderSync/FinderSync.swift 一次生成同一 NSMenu，前三项因此始终相邻；
#    普通目录背景仅保留隐藏开关，不显示模拟器；不控制本仓以外的菜单插入位置。
#    【MacOS】桌面模拟器与文件显示工具/AppDelegate.swift → DesktopActionExecutor → Core 中的原功能启动器，
#    Resource/ 的五份完整脚本逐字节来源见 SourceManifest.json；隐藏开关使用本包 CFPreferences。
#    六个旧 leaf ID 和独立安装/卸载入口保持兼容，统一转交 Scripts/ManageDesktopTools.zsh。
#    配置：真实账户 Home/Library/Application Support/JobsDesktopTools/EnabledFeatures.txt；
#    首次迁移仅带入 PlugInKit 明确启用的旧叶，安装取并集、卸载只去掉指定项。
#    产物：【MacOS】桌面模拟器与文件显示工具/work/DerivedData/Build/Products/Debug/JobsDesktopTools.app，
#    内嵌 JobsDesktopToolsFinderSync.appex；每次仅构建注册一次，失败恢复配置和旧状态。
# 5、Flutter：flutter-tools → JobsFlutterToolsFinderSync/FinderSync.swift，按共享动作表分发；
#    精确选择写 JobsFinderExtensions/flutter-tools-features.conf，不依赖原脚本仓运行。
# 6、iOS：ios-tools → JobsIOSToolsFinderSync/FinderSync.swift → AppDelegate/IOSToolsLauncher；
#    脚本位于 【MacOS】iOS 开发辅助工具/Scripts/Tools；Terminal 仍由 terminal_opener 单元承接通用动作。
#    file_content → file-content → JobsTerminalOpener 的 FinderSync / TerminalOpener →
#    file_merge/file_split → file-merge/file-split → 同一宿主 Scripts/FileVolumes.zsh；
#    多选完整组才合并，单个普通文件才拆分；两动作各自开关且保留兄弟配置。
#    Scripts/ViewFileContent.zsh；只读普通单文件，终端内按阈值确认，不和打开所在目录混用。
# 7、其它单元：FEATURE_PROJECT_DIR/SCHEME/APP/EXTENSION 各表决定工程与身份；
#    command-shortcut-create → JobsCommandShortcutCreator；对 .command 目录右键生成同级相对路径转发脚本；
#    Shared/CommandShortcutContext/Request → CommandShortcutController/Service；命名确认、排他创建、不执行源脚本。
#    file-create → JobsFileCreator，FinderSync 仅接收桌面/普通目录背景，点击时复核目录；
#    Shared/FileCreationRequest → 宿主 AppDelegate/FileCreationController → FileCreationService；
#    原生输入文件名，排他创建空文件后 Finder 定位，不覆盖已有文件；无额外持久配置。
#    产物：【MacOS】新建文件/work/DerivedData/Build/Products/Debug/JobsFileCreator.app，
#    宿主 com.jobs.filecreator，扩展 com.jobs.filecreator.findersync；独立管理器仅处理该项。
#    同项目 FinderSync 是菜单文字/资格/置灰入口，宿主 Model/Launcher 与 Scripts 是执行入口。
#    图标改菜单显示标题，不改 leaf ID/URL/资源名；增加功能同时核对选择器、安装、卸载和测试。
#    标题未命中时先追 leaf ID/旧别名，再查 PlugInKit 实际登记路径与 Bundle ID，
#    最后对照 Git 历史；不能仅凭当前文字搜索排除旧安装产物。
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

# 仅渲染自述：标题和正文使用绿色；非彩色终端输出纯文本。
jobs_intro_style() {
  local intro_color=0
  if [ -t 1 ] && [ -n "${TERM:-}" ] && [ "${TERM:-}" != dumb ] &&
     [ -z "${NO_COLOR+x}" ] && [ "${PLAIN_OUTPUT:-0}" != 1 ] &&
     [ "${IS_SOURCETREE_RUNTIME:-0}" != 1 ] &&
     ! /usr/bin/env | LC_ALL=C /usr/bin/grep -iE '^(SOURCETREE|SOURCE_TREE)' >/dev/null; then
    intro_color=1
  fi
  /usr/bin/awk -v color="$intro_color" -v role="${1:-body}" '
    BEGIN { esc = sprintf("%c", 27) }
    {
      gsub(esc "\\[[0-9;]*m", "")
      gsub(/\\(033|e|x1[bB])\[[0-9;]*m/, "")
      if (!color || $0 ~ /^[[:space:]]*$/) { print; next }
      numbered = ($0 ~ /^[[:space:]➤ℹ🔹✔⚠]*([0-9]+[、.)）]|[0-9]+️⃣|[-•])/)
      heading = ($0 ~ /^[[:space:]]*#{1,6}[[:space:]]/ || $0 ~ /[：:][[:space:]]*$/ || $0 ~ /^[[:space:]]*[=━─-]{3}/)
      title = (!numbered && (role == "title" || heading))
      if (role == "auto" && !seen && !numbered) title = 1
      if ($0 !~ /^[[:space:]]*[=━─-]+[[:space:]]*$/) seen = 1
      printf "%s%s%s\n", esc (title ? "[1;32m" : "[0;32m"), $0, esc "[0m"
    }
  '
}
SCRIPT_PATH="${${${funcsourcetrace[1]:-}%:*}:-$0}"
SCRIPT_DIR="$(jobs_layout_directory "$SCRIPT_PATH")"
SCRIPT_PATH="${SCRIPT_PATH:A}"
WORKSPACE_DIR="${SCRIPT_DIR:h}"
SCRIPT_BASENAME="【MacOS】🧩管理Finder扩展"
LOG_FILE=""
BUILD_CONFIGURATION="Debug"
FEATURE_SELECTOR_SOURCE_PATH="${WORKSPACE_DIR}/管理面板/SelectFinderExtensionFeatures.swift"
# 联合 App 的管理快照沿用平铺文件名。
[[ -f "$FEATURE_SELECTOR_SOURCE_PATH" ]] || FEATURE_SELECTOR_SOURCE_PATH="${WORKSPACE_DIR}/Scripts/SelectFinderExtensionFeatures.swift"
FEATURE_SELECTOR_BINARY_PATH="${WORKSPACE_DIR}/work/SelectFinderExtensionFeatures"
TERMINAL_FEATURE_CONFIG_DIR=""
TERMINAL_FEATURE_CONFIG_PATH=""
IOS_FEATURE_CONFIG_DIR=""
FRONTEND_FEATURE_CONFIG_PATH=""
LANGUAGE_FEATURE_CONFIG_PATH=""
IOS_FEATURE_CONFIG_PATH=""
FLUTTER_FEATURE_CONFIG_DIR=""
FLUTTER_FEATURE_CONFIG_PATH=""
PROJECT_FEATURE_CONFIG_PATH=""
DESKTOP_FEATURE_CONFIG_PATH=""
FINAL_EXIT_STATUS=0
SELECTED_KEYS=()
SELECTED_FUNCTION_IDS=()
SUCCEEDED_FEATURES=()
FAILED_FEATURES=()
PENDING_REGISTRATION_KEYS=()
typeset -A PENDING_REGISTRATION_IDENTITIES=()
INSTALL_CANCELLED_CODE=0
NOT_INSTALLED_FEATURES=()
UNINSTALL_SUCCEEDED_KEYS=()
UNINSTALL_FAILED_KEYS=()
UNINSTALL_NOT_INSTALLED_KEYS=()
UNINSTALL_SKIPPED_KEYS=()
UNINSTALL_SKIPPED_FEATURES=()
UNINSTALL_OUTCOME=""
UNINSTALL_ABSENT_FUNCTION_IDS=()
REGISTERED_PATHS=()
TERMINAL_OPENER_ENABLED_FEATURES=""
IOS_TOOLS_ENABLED_FEATURES=""
IOS_EXISTING_DEFAULT_FEATURES=""
FLUTTER_TOOLS_ENABLED_FEATURES=""
FRONTEND_TOOLS_ENABLED_FEATURES=""

LANGUAGE_TOOLS_ENABLED_FEATURES=""
FRONTEND_FEATURES_REPLACEMENT=""
MANAGEMENT_ACTION="install"
FEATURE_SCOPE=""
CLI_FEATURES=""
MANAGER_NON_INTERACTIVE=0
MANAGER_GUI_SESSION=0
REMAINING_CONFIG_FEATURES=""
JOBS_FINDER_INSTALL_LOCATION="${JOBS_FINDER_INSTALL_LOCATION:-}"
JOBS_FINDER_CLEANUP_BUILD_PRODUCTS="${JOBS_FINDER_CLEANUP_BUILD_PRODUCTS:-}"
ROOT_DEPLOYMENT_ACTIVE=0
ORDERED_MENU_APP_NAME="JobsOrderedFinderMenu.app"
ORDERED_MENU_APP_ID="com.jobs.finderextensions.orderedmenu"
ORDERED_MENU_EXTENSION_NAME="JobsOrderedFinderMenuFinderSync.appex"
ORDERED_MENU_EXTENSION_ID="com.jobs.finderextensions.orderedmenu.findersync"
ORDERED_MENU_STAGE=""
ORDERED_MENU_STAGE_IDENTITY=""
ORDERED_MENU_PENDING=0
ORDERED_MENU_REMOVED=0
JOBS_FINDER_STOP_REQUEST_FILE=""
JOBS_FINDER_BLOCKED_FILE=""
MANAGER_CONTROL_DIRECTORY=""

FEATURE_KEYS=(project-tools git-init github-create github-init-push git-filter path_copier command-shortcut-create file-create file-hash mermaid-export open-readme project-website file-visibility permanent-delete send-to disk-space-info environment-update run-authorize run-revoke ipa-resign desktop-tools flutter-tools frontend-tools language-tools terminal_opener ios-tools)
typeset -A FEATURE_TITLE
typeset -A FEATURE_PROJECT_DIR
typeset -A FEATURE_SCHEME
typeset -A FEATURE_APP_NAME
typeset -A FEATURE_APP_ID
typeset -A FEATURE_EXTENSION_NAME
typeset -A FEATURE_EXTENSION_ID
typeset -A SELECTABLE_FUNCTION_TITLE
typeset -A SELECTABLE_FUNCTION_PROJECT_KEY
typeset -A SELECTABLE_FUNCTION_TERMINAL_ACTION
typeset -A SELECTABLE_FUNCTION_FLUTTER_ACTION

# 桌面六个可选叶共用一个扩展，以单菜单生成固定顺序；旧工程映射保留用于兼容诊断。
FEATURE_TITLE[desktop-tools]="桌面模拟器与文件显示工具"
FEATURE_PROJECT_DIR[desktop-tools]="JobsDesktopTools"
FEATURE_SCHEME[desktop-tools]="JobsDesktopTools"
FEATURE_APP_NAME[desktop-tools]="JobsDesktopTools"
FEATURE_APP_ID[desktop-tools]="com.jobs.desktoptools"
FEATURE_EXTENSION_NAME[desktop-tools]="JobsDesktopToolsFinderSync.appex"
FEATURE_EXTENSION_ID[desktop-tools]="com.jobs.desktoptools.findersync"

FEATURE_TITLE[git-init]="新建Git本地仓并同步"
FEATURE_PROJECT_DIR[git-init]="JobsGitInitializer"
FEATURE_SCHEME[git-init]="JobsGitInitializer"
FEATURE_APP_NAME[git-init]="JobsGitInitializer"
FEATURE_APP_ID[git-init]="com.jobs.gitinitializer"
FEATURE_EXTENSION_NAME[git-init]="JobsGitInitializerFinderSync.appex"
FEATURE_EXTENSION_ID[git-init]="com.jobs.gitinitializer.findersync"

FEATURE_TITLE[github-create]="仅创建GitHub远程仓库"
FEATURE_PROJECT_DIR[github-create]="JobsGitHubCreator"
FEATURE_SCHEME[github-create]="JobsGitHubCreator"
FEATURE_APP_NAME[github-create]="JobsGitHubCreator"
FEATURE_APP_ID[github-create]="com.jobs.githubcreator"
FEATURE_EXTENSION_NAME[github-create]="JobsGitHubCreatorFinderSync.appex"
FEATURE_EXTENSION_ID[github-create]="com.jobs.githubcreator.findersync"

FEATURE_TITLE[github-init-push]="创建GitHub仓库并同步"
FEATURE_PROJECT_DIR[github-init-push]="JobsGitHubSync"
FEATURE_SCHEME[github-init-push]="JobsGitHubSync"
FEATURE_APP_NAME[github-init-push]="JobsGitHubSync"
FEATURE_APP_ID[github-init-push]="com.jobs.githubsync"
FEATURE_EXTENSION_NAME[github-init-push]="JobsGitHubSyncFinderSync.appex"
FEATURE_EXTENSION_ID[github-init-push]="com.jobs.githubsync.findersync"

FEATURE_TITLE[git-filter]="配置 Git 过滤器"
FEATURE_PROJECT_DIR[git-filter]="JobsGitFilter"
FEATURE_SCHEME[git-filter]="JobsGitFilter"
FEATURE_APP_NAME[git-filter]="JobsGitFilter"
FEATURE_APP_ID[git-filter]="com.jobs.gitfilter"
FEATURE_EXTENSION_NAME[git-filter]="JobsGitFilterFinderSync.appex"
FEATURE_EXTENSION_ID[git-filter]="com.jobs.gitfilter.findersync"

FEATURE_TITLE[project-tools]="IDE 项目工具 / Git操作"
FEATURE_PROJECT_DIR[project-tools]="JobsProjectTools"
FEATURE_SCHEME[project-tools]="JobsProjectTools"
FEATURE_APP_NAME[project-tools]="JobsProjectTools"
FEATURE_EXTENSION_NAME[project-tools]="JobsProjectToolsFinderSync.appex"
FEATURE_EXTENSION_ID[project-tools]="com.jobs.JobsProjectTools.FinderSyncExtension"

FEATURE_TITLE[git_remote]="打开 Git 远程地址"
FEATURE_PROJECT_DIR[git_remote]="JobsGitRemoteOpener"
FEATURE_SCHEME[git_remote]="JobsGitRemoteOpener"
FEATURE_APP_NAME[git_remote]="JobsGitRemoteOpener"
FEATURE_EXTENSION_NAME[git_remote]="JobsGitRemoteFinderSync.appex"
FEATURE_EXTENSION_ID[git_remote]="com.jobs.JobsGitRemoteOpener.FinderSyncExtension"

FEATURE_TITLE[git_remote_copier]="复制 Git 远程地址"
FEATURE_PROJECT_DIR[git_remote_copier]="JobsGitRemoteCopier"
FEATURE_SCHEME[git_remote_copier]="JobsGitRemoteCopier"
FEATURE_APP_NAME[git_remote_copier]="JobsGitRemoteCopier"
FEATURE_EXTENSION_NAME[git_remote_copier]="JobsGitRemoteCopyFinderSync.appex"
FEATURE_EXTENSION_ID[git_remote_copier]="com.jobs.JobsGitRemoteCopier.FinderSyncExtension"

FEATURE_TITLE[path_copier]="复制绝对路径"
FEATURE_PROJECT_DIR[path_copier]="JobsPathCopier"
FEATURE_SCHEME[path_copier]="JobsPathCopier"
FEATURE_APP_NAME[path_copier]="JobsPathCopier"
FEATURE_EXTENSION_NAME[path_copier]="JobsPathCopyFinderSync.appex"
FEATURE_EXTENSION_ID[path_copier]="com.jobs.JobsPathCopier.FinderSyncExtension"

FEATURE_TITLE[command-shortcut-create]="创建脚本快捷入口"
FEATURE_PROJECT_DIR[command-shortcut-create]="JobsCommandShortcutCreator"
FEATURE_SCHEME[command-shortcut-create]="JobsCommandShortcutCreator"
FEATURE_APP_NAME[command-shortcut-create]="JobsCommandShortcutCreator"
FEATURE_APP_ID[command-shortcut-create]="com.jobs.commandshortcutcreator"
FEATURE_EXTENSION_NAME[command-shortcut-create]="JobsCommandShortcutCreatorFinderSync.appex"
FEATURE_EXTENSION_ID[command-shortcut-create]="com.jobs.commandshortcutcreator.findersync"

FEATURE_TITLE[file-create]="新建文件"
FEATURE_PROJECT_DIR[file-create]="JobsFileCreator"
FEATURE_SCHEME[file-create]="JobsFileCreator"
FEATURE_APP_NAME[file-create]="JobsFileCreator"
FEATURE_APP_ID[file-create]="com.jobs.filecreator"
FEATURE_EXTENSION_NAME[file-create]="JobsFileCreatorFinderSync.appex"
FEATURE_EXTENSION_ID[file-create]="com.jobs.filecreator.findersync"

FEATURE_TITLE[environment-update]="更新开发环境（update）"
FEATURE_PROJECT_DIR[environment-update]="JobsEnvironmentUpdater"
FEATURE_SCHEME[environment-update]="JobsEnvironmentUpdater"
FEATURE_APP_NAME[environment-update]="JobsEnvironmentUpdater"
FEATURE_APP_ID[environment-update]="com.jobs.environmentupdater"
FEATURE_EXTENSION_NAME[environment-update]="JobsEnvironmentUpdaterFinderSync.appex"
FEATURE_EXTENSION_ID[environment-update]="com.jobs.environmentupdater.findersync"

FEATURE_TITLE[disk-space-info]="磁盘空间总览（附：磁盘清理）"
FEATURE_PROJECT_DIR[disk-space-info]="JobsDiskSpaceInfo"
FEATURE_SCHEME[disk-space-info]="JobsDiskSpaceInfo"
FEATURE_APP_NAME[disk-space-info]="JobsDiskSpaceInfo"
FEATURE_APP_ID[disk-space-info]="com.jobs.diskspaceinfo"
FEATURE_EXTENSION_NAME[disk-space-info]="JobsDiskSpaceInfoFinderSync.appex"
FEATURE_EXTENSION_ID[disk-space-info]="com.jobs.diskspaceinfo.findersync"

FEATURE_TITLE[file-hash]="查看文件指纹 Hash（SHA-256）"
FEATURE_TITLE[mermaid-export]="导出 Mermaid 图"
FEATURE_PROJECT_DIR[file-hash]="JobsFileHasher"
FEATURE_PROJECT_DIR[mermaid-export]="JobsMermaidExporter"
FEATURE_SCHEME[file-hash]="JobsFileHasher"
FEATURE_SCHEME[mermaid-export]="JobsMermaidExporter"
FEATURE_APP_NAME[file-hash]="JobsFileHasher"
FEATURE_APP_NAME[mermaid-export]="JobsMermaidExporter"
FEATURE_APP_ID[file-hash]="com.jobs.filehasher"
FEATURE_APP_ID[mermaid-export]="com.jobs.mermaidexporter"
FEATURE_EXTENSION_NAME[file-hash]="JobsFileHasherFinderSync.appex"
FEATURE_EXTENSION_NAME[mermaid-export]="JobsMermaidExporterFinderSync.appex"
FEATURE_EXTENSION_ID[file-hash]="com.jobs.filehasher.findersync"
FEATURE_EXTENSION_ID[mermaid-export]="com.jobs.mermaidexporter.findersync"

FEATURE_TITLE[open-readme]="打开 README.md"
FEATURE_PROJECT_DIR[open-readme]="JobsReadmeOpener"
FEATURE_SCHEME[open-readme]="JobsReadmeOpener"
FEATURE_APP_NAME[open-readme]="JobsReadmeOpener"
FEATURE_APP_ID[open-readme]="com.jobs.readmeopener"
FEATURE_EXTENSION_NAME[open-readme]="JobsReadmeOpenerFinderSync.appex"
FEATURE_EXTENSION_ID[open-readme]="com.jobs.readmeopener.findersync"

FEATURE_TITLE[project-website]="打开项目官网"
FEATURE_PROJECT_DIR[project-website]="JobsProjectWebsite"
FEATURE_SCHEME[project-website]="JobsProjectWebsite"
FEATURE_APP_NAME[project-website]="JobsProjectWebsite"
FEATURE_APP_ID[project-website]="com.jobs.projectwebsite"
FEATURE_EXTENSION_NAME[project-website]="JobsProjectWebsiteFinderSync.appex"
FEATURE_EXTENSION_ID[project-website]="com.jobs.projectwebsite.findersync"

FEATURE_TITLE[file-visibility]="隐藏 / 显示所选项目"
FEATURE_PROJECT_DIR[file-visibility]="JobsFileVisibility"
FEATURE_SCHEME[file-visibility]="JobsFileVisibility"
FEATURE_APP_NAME[file-visibility]="JobsFileVisibility"
FEATURE_APP_ID[file-visibility]="com.jobs.filevisibility"
FEATURE_EXTENSION_NAME[file-visibility]="JobsFileVisibilityFinderSync.appex"
FEATURE_EXTENSION_ID[file-visibility]="com.jobs.filevisibility.findersync"

FEATURE_TITLE[permanent-delete]="永久删除所选项目"
FEATURE_PROJECT_DIR[permanent-delete]="JobsPermanentDeleter"
FEATURE_SCHEME[permanent-delete]="JobsPermanentDeleter"
FEATURE_APP_NAME[permanent-delete]="JobsPermanentDeleter"
FEATURE_APP_ID[permanent-delete]="com.jobs.permanentdeleter"
FEATURE_EXTENSION_NAME[permanent-delete]="JobsPermanentDeleterFinderSync.appex"
FEATURE_EXTENSION_ID[permanent-delete]="com.jobs.permanentdeleter.findersync"

FEATURE_TITLE[send-to]="发送到外部磁盘或网络卷"
FEATURE_PROJECT_DIR[send-to]="JobsSendTo"
FEATURE_SCHEME[send-to]="JobsSendTo"
FEATURE_APP_NAME[send-to]="JobsSendTo"
FEATURE_APP_ID[send-to]="com.jobs.sendto"
FEATURE_EXTENSION_NAME[send-to]="JobsSendToFinderSync.appex"
FEATURE_EXTENSION_ID[send-to]="com.jobs.sendto.findersync"

FEATURE_TITLE[run-authorize]="授予执行权限（chmod +x）"
FEATURE_PROJECT_DIR[run-authorize]="JobsRunAuthorizer"
FEATURE_SCHEME[run-authorize]="JobsRunAuthorizer"
FEATURE_APP_NAME[run-authorize]="JobsRunAuthorizer"
FEATURE_APP_ID[run-authorize]="com.jobs.JobsRunAuthorizer"
FEATURE_EXTENSION_NAME[run-authorize]="JobsRunAuthorizerFinderSync.appex"
FEATURE_EXTENSION_ID[run-authorize]="com.jobs.JobsRunAuthorizer.FinderSyncExtension"

FEATURE_TITLE[run-revoke]="移除执行权限（chmod -x）"
FEATURE_PROJECT_DIR[run-revoke]="JobsRunAuthorizationRevoker"
FEATURE_SCHEME[run-revoke]="JobsRunAuthorizationRevoker"
FEATURE_APP_NAME[run-revoke]="JobsRunAuthorizationRevoker"
FEATURE_APP_ID[run-revoke]="com.jobs.JobsRunAuthorizationRevoker"
FEATURE_EXTENSION_NAME[run-revoke]="JobsRunAuthorizationRevokerFinderSync.appex"
FEATURE_EXTENSION_ID[run-revoke]="com.jobs.JobsRunAuthorizationRevoker.FinderSyncExtension"

FEATURE_TITLE[ipa-resign]="IPA 免编译重签"
FEATURE_PROJECT_DIR[ipa-resign]="JobsIPAResigner"
FEATURE_SCHEME[ipa-resign]="JobsIPAResigner"
FEATURE_APP_NAME[ipa-resign]="JobsIPAResigner"
FEATURE_APP_ID[ipa-resign]="com.jobs.JobsIPAResigner"
FEATURE_EXTENSION_NAME[ipa-resign]="JobsIPAResignerFinderSync.appex"
FEATURE_EXTENSION_ID[ipa-resign]="com.jobs.JobsIPAResigner.FinderSyncExtension"

FEATURE_TITLE[xcode_opener]="用 Xcode 打开项目"
FEATURE_PROJECT_DIR[xcode_opener]="JobsXcodeOpener"
FEATURE_SCHEME[xcode_opener]="JobsXcodeOpener"
FEATURE_APP_NAME[xcode_opener]="JobsXcodeOpener"
FEATURE_EXTENSION_NAME[xcode_opener]="JobsXcodeFinderSync.appex"
FEATURE_EXTENSION_ID[xcode_opener]="com.jobs.JobsXcodeOpener.FinderSyncExtension"

FEATURE_TITLE[vscode_opener]="用 VSCode 打开项目"
FEATURE_PROJECT_DIR[vscode_opener]="JobsVSCodeOpener"
FEATURE_SCHEME[vscode_opener]="JobsVSCodeOpener"
FEATURE_APP_NAME[vscode_opener]="JobsVSCodeOpener"
FEATURE_EXTENSION_NAME[vscode_opener]="JobsVSCodeFinderSync.appex"
FEATURE_EXTENSION_ID[vscode_opener]="com.jobs.JobsVSCodeOpener.FinderSyncExtension"

FEATURE_TITLE[android_studio_opener]="用 Android Studio 打开项目"
FEATURE_PROJECT_DIR[android_studio_opener]="JobsAndroidStudioOpener"
FEATURE_SCHEME[android_studio_opener]="JobsAndroidStudioOpener"
FEATURE_APP_NAME[android_studio_opener]="JobsAndroidStudioOpener"
FEATURE_EXTENSION_NAME[android_studio_opener]="JobsAndroidStudioFinderSync.appex"
FEATURE_EXTENSION_ID[android_studio_opener]="com.jobs.JobsAndroidStudioOpener.FinderSyncExtension"

FEATURE_TITLE[flutter_version_manager]="安装/切换Flutter SDK"
FEATURE_PROJECT_DIR[flutter_version_manager]="JobsFlutterVersionMgr"
FEATURE_SCHEME[flutter_version_manager]="JobsFlutterVersionMgr"
FEATURE_APP_NAME[flutter_version_manager]="JobsFlutterVersionMgr"
FEATURE_EXTENSION_NAME[flutter_version_manager]="JobsFlutterVersionFinderSync.appex"
FEATURE_EXTENSION_ID[flutter_version_manager]="com.jobs.JobsFlutterVersionMgr.FinderSyncExtension"

FEATURE_TITLE[flutter_sdk_version]="查看当前Flutter项目工程的SDK版本"
FEATURE_PROJECT_DIR[flutter_sdk_version]="JobsFlutterSdkInspector"
FEATURE_SCHEME[flutter_sdk_version]="JobsFlutterSdkInspector"
FEATURE_APP_NAME[flutter_sdk_version]="JobsFlutterSdkInspector"
FEATURE_EXTENSION_NAME[flutter_sdk_version]="JobsFlutterSdkInspectorFinderSync.appex"
FEATURE_EXTENSION_ID[flutter_sdk_version]="com.jobs.JobsFlutterSdkInspector.FinderSyncExtension"

FEATURE_TITLE[git-pull]="拉取 Git 到最新"
FEATURE_PROJECT_DIR[git-pull]="JobsGitPuller"
FEATURE_SCHEME[git-pull]="JobsGitPuller"
FEATURE_APP_NAME[git-pull]="JobsGitPuller"
FEATURE_EXTENSION_NAME[git-pull]="JobsGitPullFinderSync.appex"
FEATURE_EXTENSION_ID[git-pull]="com.jobs.JobsGitPuller.FinderSyncExtension"

FEATURE_TITLE[flutter-dependency-extract]="提取 Flutter Pub 依赖"
FEATURE_PROJECT_DIR[flutter-dependency-extract]="JobsFlutterDependencyExtractor"
FEATURE_SCHEME[flutter-dependency-extract]="JobsFlutterDependencyExtractor"
FEATURE_APP_NAME[flutter-dependency-extract]="JobsFlutterDependencyExtractor"
FEATURE_EXTENSION_NAME[flutter-dependency-extract]="JobsFlutterDependencyFinderSync.appex"
FEATURE_EXTENSION_ID[flutter-dependency-extract]="com.jobs.JobsFlutterDependencyExtractor.FinderSync"

FEATURE_TITLE[flutter-run]="从终端运行 Flutter 项目"
FEATURE_PROJECT_DIR[flutter-run]="JobsFlutterRunner"
FEATURE_SCHEME[flutter-run]="JobsFlutterRunner"
FEATURE_APP_NAME[flutter-run]="JobsFlutterRunner"
FEATURE_EXTENSION_NAME[flutter-run]="JobsFlutterRunFinderSync.appex"
FEATURE_EXTENSION_ID[flutter-run]="com.jobs.JobsFlutterRunner.FinderSyncExtension"

FEATURE_TITLE[flutter-package]="Flutter打包"
FEATURE_PROJECT_DIR[flutter-package]="JobsFlutterPackager"
FEATURE_SCHEME[flutter-package]="JobsFlutterPackager"
FEATURE_APP_NAME[flutter-package]="JobsFlutterPackager"
FEATURE_EXTENSION_NAME[flutter-package]="JobsFlutterPackagerFinderSync.appex"
FEATURE_EXTENSION_ID[flutter-package]="com.jobs.JobsFlutterPackager.findersync"

FEATURE_TITLE[flutter-doctor]="Flutter 项目体检"
FEATURE_PROJECT_DIR[flutter-doctor]="JobsFlutterDoctor"
FEATURE_SCHEME[flutter-doctor]="JobsFlutterDoctor"
FEATURE_APP_NAME[flutter-doctor]="JobsFlutterDoctor"
FEATURE_EXTENSION_NAME[flutter-doctor]="JobsFlutterDoctorFinderSync.appex"
FEATURE_EXTENSION_ID[flutter-doctor]="com.jobs.JobsFlutterDoctor.FinderSyncExtension"

FEATURE_TITLE[flutter-codegen]="Flutter 自动化生产代码"
FEATURE_PROJECT_DIR[flutter-codegen]="JobsFlutterCodegen"
FEATURE_SCHEME[flutter-codegen]="JobsFlutterCodegen"
FEATURE_APP_NAME[flutter-codegen]="JobsFlutterCodegen"
FEATURE_EXTENSION_NAME[flutter-codegen]="JobsFlutterCodegenFinderSync.appex"
FEATURE_EXTENSION_ID[flutter-codegen]="com.jobs.JobsFlutterCodegen.FinderSyncExtension"

FEATURE_TITLE[ios-simulator-create]="新建 iOS 模拟器"
FEATURE_PROJECT_DIR[ios-simulator-create]="JobsIOSSimulatorCreator"
FEATURE_SCHEME[ios-simulator-create]="JobsIOSSimulatorCreator"
FEATURE_APP_NAME[ios-simulator-create]="JobsIOSSimulatorCreator"
FEATURE_APP_ID[ios-simulator-create]="com.jobs.iossimulatorcreator"
FEATURE_EXTENSION_NAME[ios-simulator-create]="JobsIOSSimulatorFinderSync.appex"
FEATURE_EXTENSION_ID[ios-simulator-create]="com.jobs.iossimulatorcreator.findersync"

FEATURE_TITLE[android-simulator-create]="新建 Android 模拟器"
FEATURE_PROJECT_DIR[android-simulator-create]="JobsAndroidSimulatorCreator"
FEATURE_SCHEME[android-simulator-create]="JobsAndroidSimulatorCreator"
FEATURE_APP_NAME[android-simulator-create]="JobsAndroidSimulatorCreator"
FEATURE_APP_ID[android-simulator-create]="com.jobs.androidsimulatorcreator"
FEATURE_EXTENSION_NAME[android-simulator-create]="JobsAndroidSimulatorFinderSync.appex"
FEATURE_EXTENSION_ID[android-simulator-create]="com.jobs.androidsimulatorcreator.findersync"

FEATURE_TITLE[android-simulator-repair]="Android 模拟器检测与修复"
FEATURE_PROJECT_DIR[android-simulator-repair]="JobsAndroidSimulatorRepairer"
FEATURE_SCHEME[android-simulator-repair]="JobsAndroidSimulatorRepairer"
FEATURE_APP_NAME[android-simulator-repair]="JobsAndroidSimulatorRepairer"
FEATURE_APP_ID[android-simulator-repair]="com.jobs.androidsimulatorrepairer"
FEATURE_EXTENSION_NAME[android-simulator-repair]="JobsAndroidSimulatorRepairFinderSync.appex"
FEATURE_EXTENSION_ID[android-simulator-repair]="com.jobs.androidsimulatorrepairer.findersync"

FEATURE_TITLE[harmony-simulator-create]="新建 Harmony 模拟器"
FEATURE_PROJECT_DIR[harmony-simulator-create]="JobsHarmonySimulatorCreator"
FEATURE_SCHEME[harmony-simulator-create]="JobsHarmonySimulatorCreator"
FEATURE_APP_NAME[harmony-simulator-create]="JobsHarmonySimulatorCreator"
FEATURE_APP_ID[harmony-simulator-create]="com.jobs.harmonysimulatorcreator"
FEATURE_EXTENSION_NAME[harmony-simulator-create]="JobsHarmonySimulatorFinderSync.appex"
FEATURE_EXTENSION_ID[harmony-simulator-create]="com.jobs.harmonysimulatorcreator.findersync"

FEATURE_TITLE[harmony-simulator-repair]="Harmony 模拟器检测与修复"
FEATURE_PROJECT_DIR[harmony-simulator-repair]="JobsHarmonySimulatorRepairer"
FEATURE_SCHEME[harmony-simulator-repair]="JobsHarmonySimulatorRepairer"
FEATURE_APP_NAME[harmony-simulator-repair]="JobsHarmonySimulatorRepairer"
FEATURE_APP_ID[harmony-simulator-repair]="com.jobs.harmonysimulatorrepairer"
FEATURE_EXTENSION_NAME[harmony-simulator-repair]="JobsHarmonySimulatorRepairFinderSync.appex"
FEATURE_EXTENSION_ID[harmony-simulator-repair]="com.jobs.harmonysimulatorrepairer.findersync"

FEATURE_TITLE[git-proxy-configure]="配置 Git 动态代理"
FEATURE_PROJECT_DIR[git-proxy-configure]="JobsGitProxyConfigurator"
FEATURE_SCHEME[git-proxy-configure]="JobsGitProxyConfigurator"
FEATURE_APP_NAME[git-proxy-configure]="JobsGitProxyConfigurator"
FEATURE_APP_ID[git-proxy-configure]="com.jobs.gitproxyconfigurator"
FEATURE_EXTENSION_NAME[git-proxy-configure]="JobsGitProxyFinderSync.appex"
FEATURE_EXTENSION_ID[git-proxy-configure]="com.jobs.gitproxyconfigurator.findersync"

FEATURE_TITLE[hidden-files-toggle]="显示 / 隐藏文件"
FEATURE_PROJECT_DIR[hidden-files-toggle]="JobsHiddenFilesToggler"
FEATURE_SCHEME[hidden-files-toggle]="JobsHiddenFilesToggler"
FEATURE_APP_NAME[hidden-files-toggle]="JobsHiddenFilesToggler"
FEATURE_APP_ID[hidden-files-toggle]="com.jobs.hiddenfilestoggler"
FEATURE_EXTENSION_NAME[hidden-files-toggle]="JobsHiddenFilesFinderSync.appex"
FEATURE_EXTENSION_ID[hidden-files-toggle]="com.jobs.hiddenfilestoggler.findersync"

FEATURE_TITLE[flutter-tools]="Flutter 工具"
FEATURE_PROJECT_DIR[flutter-tools]="JobsFlutterTools"
FEATURE_SCHEME[flutter-tools]="JobsFlutterTools"
FEATURE_APP_NAME[flutter-tools]="JobsFlutterTools"
FEATURE_APP_ID[flutter-tools]="com.jobs.JobsFlutterTools"
FEATURE_EXTENSION_NAME[flutter-tools]="JobsFlutterToolsFinderSync.appex"
FEATURE_EXTENSION_ID[flutter-tools]="com.jobs.JobsFlutterTools.FinderSyncExtension"
SELECTABLE_FUNCTION_TITLE[flutter-tools]="Flutter开发相关辅助工具 / Flutter项目修复"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-tools]="flutter-tools"

FEATURE_TITLE[frontend-tools]="前端开发相关辅助工具"
FEATURE_PROJECT_DIR[frontend-tools]="JobsFrontendTools"
FEATURE_SCHEME[frontend-tools]="JobsFrontendTools"
FEATURE_APP_NAME[frontend-tools]="JobsFrontendTools"
FEATURE_APP_ID[frontend-tools]="com.jobs.JobsFrontendTools"
FEATURE_EXTENSION_NAME[frontend-tools]="JobsFrontendToolsFinderSync.appex"
FEATURE_EXTENSION_ID[frontend-tools]="com.jobs.JobsFrontendTools.FinderSyncExtension"
FEATURE_TITLE[language-tools]="编程语言开发辅助工具"
FEATURE_PROJECT_DIR[language-tools]="JobsLanguageTools"
FEATURE_SCHEME[language-tools]="JobsLanguageTools"
FEATURE_APP_NAME[language-tools]="JobsLanguageTools"
FEATURE_APP_ID[language-tools]="com.jobs.JobsLanguageTools"
FEATURE_EXTENSION_NAME[language-tools]="JobsLanguageToolsFinderSync.appex"
FEATURE_EXTENSION_ID[language-tools]="com.jobs.JobsLanguageTools.FinderSyncExtension"
FRONTEND_PROJECT_IDS=(frontend-rn frontend-android frontend-harmony frontend-web frontend-uniapp)
FRONTEND_ACTION_IDS=(configure run build pull export import upgrade automation doctor clean)
FRONTEND_FUNCTION_IDS=()
for frontend_project_id in "${FRONTEND_PROJECT_IDS[@]}"; do
  for frontend_action_id in "${FRONTEND_ACTION_IDS[@]}"; do
    FRONTEND_FUNCTION_IDS+=("$frontend_project_id-$frontend_action_id")
  done
  if [[ "$frontend_project_id" == frontend-harmony ]]; then
    FRONTEND_FUNCTION_IDS+=(frontend-harmony-open-deveco)
  fi
done
unset frontend_project_id frontend_action_id
LANGUAGE_PROJECT_IDS=(language-rust language-java language-go language-cpp language-c language-ruby language-python)
LANGUAGE_FUNCTION_IDS=(
  language-rust-doctor language-rust-fetch language-rust-check language-rust-build language-rust-release language-rust-run language-rust-test language-rust-fmt language-rust-clippy language-rust-doc language-rust-clean
  language-java-doctor language-java-deps language-java-build language-java-run language-java-test language-java-clean
  language-go-doctor language-go-deps language-go-build language-go-run language-go-test language-go-vet language-go-fmt language-go-tidy
  language-cpp-doctor language-cpp-configure language-cpp-build language-cpp-release language-cpp-run language-cpp-test language-cpp-clean
  language-c-doctor language-c-configure language-c-build language-c-release language-c-run language-c-test language-c-clean
  language-ruby-doctor language-ruby-deps language-ruby-check language-ruby-run language-ruby-test language-ruby-tasks
  language-python-doctor language-python-venv language-python-deps language-python-check language-python-run language-python-test language-python-build
)

FEATURE_TITLE[terminal_opener]="用终端打开"
FEATURE_PROJECT_DIR[terminal_opener]="JobsTerminalOpener"
FEATURE_SCHEME[terminal_opener]="JobsTerminalOpener"
FEATURE_APP_NAME[terminal_opener]="JobsTerminalOpener"
FEATURE_EXTENSION_NAME[terminal_opener]="JobsTerminalFinderSync.appex"
FEATURE_EXTENSION_ID[terminal_opener]="com.jobs.JobsTerminalOpener.FinderSyncExtension"

FEATURE_TITLE[ios-tools]="iOS 开发辅助工具"
FEATURE_PROJECT_DIR[ios-tools]="JobsIOSTools"
FEATURE_SCHEME[ios-tools]="JobsIOSTools"
FEATURE_APP_NAME[ios-tools]="JobsIOSTools"
FEATURE_APP_ID[ios-tools]="com.jobs.JobsIOSTools"
FEATURE_EXTENSION_NAME[ios-tools]="JobsIOSToolsFinderSync.appex"
FEATURE_EXTENSION_ID[ios-tools]="com.jobs.JobsIOSTools.FinderSyncExtension"

IOS_FUNCTION_IDS=(ios-disable-sandbox ios-install-cocoapods ios-pods-source-github ios-extract-pods ios-pod-install ios-pod-update ios-xcode-dependencies ios-pod-repo-update ios-pod-build-check ios-code-snippets ios-clean-build-artifacts ios-create-simulator ios-run-project ios-package-project ios-pif-unlock)
SELECTABLE_FUNCTION_IDS=(android_studio_opener vscode_opener xcode_opener git-init github-create github-init-push git-filter git-pull git-add git-add-commit git-add-commit-push git-push git-add-to-parent git-rollback git_remote git_remote_copier path_copier command-shortcut-create file-create file-hash mermaid-export open-readme project-website file-visibility permanent-delete send-to disk-space-info environment-update run-authorize run-revoke ipa-resign hidden-files-toggle ios-simulator-create android-simulator-create harmony-simulator-create android-simulator-repair harmony-simulator-repair git-proxy-configure terminal_open file_content file_merge file_split pod_install clean_build_artifacts codegraph_bootstrap git_empty_commit_push ios-disable-sandbox ios-install-cocoapods ios-pods-source-github ios-extract-pods ios-pod-update ios-xcode-dependencies ios-pod-repo-update ios-pod-build-check ios-code-snippets ios-clean-build-artifacts ios-create-simulator ios-run-project ios-package-project ios-pif-unlock flutter-project-setup flutter-run flutter-pub-get flutter-android-dependencies flutter-pods-dependencies flutter-spm-dependencies flutter-ohos-dependencies flutter-native-dependencies flutter-flutter-precache flutter-web-dependencies flutter-upgrade-dependencies flutter-upgrade-pub flutter-upgrade-android flutter-upgrade-ios flutter-upgrade-macos flutter-upgrade-harmony flutter-upgrade-web flutter-upgrade-linux flutter-upgrade-windows flutter-upgrade-native flutter-export-all-dependencies flutter-extract flutter-export-private-dependencies flutter-import-all-dependencies flutter-import-dependencies flutter-import-private-dependencies flutter-export-gradle-dependencies flutter-import-gradle-dependencies flutter-export-pods-dependencies flutter-import-pods-dependencies flutter-export-spm-dependencies flutter-import-spm-dependencies flutter-export-ohos-dependencies flutter-import-ohos-dependencies flutter-export-native-dependencies flutter-import-native-dependencies flutter-export-precache-dependencies flutter-import-precache-dependencies flutter-export-web-dependencies flutter-import-web-dependencies flutter-sdk-version flutter-sdk-manage flutter-ohos-sdk-manage flutter-java-manage flutter-gradle-download flutter-codegen flutter-package-ios flutter-package-android flutter-package-ohos flutter-native-doctor flutter-harmony-doctor flutter-android-doctor flutter-ios-doctor flutter-web-doctor flutter-macos-doctor flutter-windows-doctor flutter-linux-doctor flutter-repair-android flutter-repair-imports flutter-repair-namespace flutter-repair-package-imports flutter-clean-build-artifacts flutter-maintenance "${FRONTEND_FUNCTION_IDS[@]}" "${LANGUAGE_FUNCTION_IDS[@]}")
SELECTABLE_FUNCTION_TITLE[git_remote]="打开 Git 远程地址"
SELECTABLE_FUNCTION_PROJECT_KEY[git_remote]="project-tools"
SELECTABLE_FUNCTION_TITLE[git_remote_copier]="复制 Git 远程地址"
SELECTABLE_FUNCTION_PROJECT_KEY[git_remote_copier]="project-tools"
SELECTABLE_FUNCTION_TITLE[path_copier]="复制绝对路径"
SELECTABLE_FUNCTION_PROJECT_KEY[path_copier]="path_copier"
SELECTABLE_FUNCTION_TITLE[command-shortcut-create]="创建脚本快捷入口"
SELECTABLE_FUNCTION_PROJECT_KEY[command-shortcut-create]="command-shortcut-create"
SELECTABLE_FUNCTION_TITLE[file-create]="新建文件"
SELECTABLE_FUNCTION_PROJECT_KEY[file-create]="file-create"
SELECTABLE_FUNCTION_TITLE[environment-update]="更新开发环境（update）"
SELECTABLE_FUNCTION_PROJECT_KEY[environment-update]="environment-update"
SELECTABLE_FUNCTION_TITLE[disk-space-info]="磁盘空间总览（附：磁盘清理）"
SELECTABLE_FUNCTION_PROJECT_KEY[disk-space-info]="disk-space-info"
SELECTABLE_FUNCTION_TITLE[file-hash]="查看文件指纹 Hash（SHA-256）"
SELECTABLE_FUNCTION_TITLE[mermaid-export]="导出 Mermaid 图"
SELECTABLE_FUNCTION_PROJECT_KEY[file-hash]="file-hash"
SELECTABLE_FUNCTION_PROJECT_KEY[mermaid-export]="mermaid-export"
SELECTABLE_FUNCTION_TITLE[open-readme]="打开 README.md"
SELECTABLE_FUNCTION_PROJECT_KEY[open-readme]="open-readme"
SELECTABLE_FUNCTION_TITLE[project-website]="打开项目官网"
SELECTABLE_FUNCTION_PROJECT_KEY[project-website]="project-website"
SELECTABLE_FUNCTION_TITLE[file-visibility]="隐藏 / 显示所选项目"
SELECTABLE_FUNCTION_PROJECT_KEY[file-visibility]="file-visibility"
SELECTABLE_FUNCTION_TITLE[permanent-delete]="永久删除所选项目"
SELECTABLE_FUNCTION_PROJECT_KEY[permanent-delete]="permanent-delete"
SELECTABLE_FUNCTION_TITLE[send-to]="发送到外部磁盘或网络卷"
SELECTABLE_FUNCTION_PROJECT_KEY[send-to]="send-to"
SELECTABLE_FUNCTION_TITLE[run-authorize]="授予执行权限（chmod +x）"
SELECTABLE_FUNCTION_PROJECT_KEY[run-authorize]="run-authorize"
SELECTABLE_FUNCTION_TITLE[run-revoke]="移除执行权限（chmod -x）"
SELECTABLE_FUNCTION_PROJECT_KEY[run-revoke]="run-revoke"
SELECTABLE_FUNCTION_TITLE[ipa-resign]="IPA 免编译重签"
SELECTABLE_FUNCTION_PROJECT_KEY[ipa-resign]="ipa-resign"
SELECTABLE_FUNCTION_TITLE[hidden-files-toggle]="显示 / 隐藏文件"
SELECTABLE_FUNCTION_PROJECT_KEY[hidden-files-toggle]="desktop-tools"
SELECTABLE_FUNCTION_TITLE[xcode_opener]="用 Xcode 打开项目"
SELECTABLE_FUNCTION_PROJECT_KEY[xcode_opener]="project-tools"
SELECTABLE_FUNCTION_TITLE[vscode_opener]="用 VSCode 打开项目"
SELECTABLE_FUNCTION_PROJECT_KEY[vscode_opener]="project-tools"
SELECTABLE_FUNCTION_TITLE[android_studio_opener]="用 Android Studio 打开项目"
SELECTABLE_FUNCTION_PROJECT_KEY[android_studio_opener]="project-tools"
SELECTABLE_FUNCTION_TITLE[flutter_version_manager]="安装/切换 Flutter SDK（FVM）"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter_version_manager]="flutter-tools"
SELECTABLE_FUNCTION_TITLE[flutter_sdk_version]="查看当前 Flutter SDK 版本"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter_sdk_version]="flutter-tools"
SELECTABLE_FUNCTION_TITLE[git-init]="新建Git本地仓并同步"
SELECTABLE_FUNCTION_PROJECT_KEY[git-init]="git-init"
SELECTABLE_FUNCTION_TITLE[github-create]="仅创建GitHub远程仓库"
SELECTABLE_FUNCTION_PROJECT_KEY[github-create]="github-create"
SELECTABLE_FUNCTION_TITLE[github-init-push]="创建GitHub仓库并同步"
SELECTABLE_FUNCTION_PROJECT_KEY[github-init-push]="github-init-push"
SELECTABLE_FUNCTION_TITLE[git-filter]="配置 Git 过滤器"
SELECTABLE_FUNCTION_PROJECT_KEY[git-filter]="git-filter"
SELECTABLE_FUNCTION_TITLE[git-pull]="拉取 Git 到最新"
SELECTABLE_FUNCTION_PROJECT_KEY[git-pull]="project-tools"
SELECTABLE_FUNCTION_TITLE[git-add]="仅add"
SELECTABLE_FUNCTION_PROJECT_KEY[git-add]="project-tools"
SELECTABLE_FUNCTION_TITLE[git-add-commit]="add+commit"
SELECTABLE_FUNCTION_PROJECT_KEY[git-add-commit]="project-tools"
SELECTABLE_FUNCTION_TITLE[git-add-commit-push]="add+commit+push"
SELECTABLE_FUNCTION_PROJECT_KEY[git-add-commit-push]="project-tools"
SELECTABLE_FUNCTION_TITLE[git-push]="仅push"
SELECTABLE_FUNCTION_PROJECT_KEY[git-push]="project-tools"
SELECTABLE_FUNCTION_TITLE[git-add-to-parent]="加入父仓库"
SELECTABLE_FUNCTION_PROJECT_KEY[git-add-to-parent]="project-tools"
SELECTABLE_FUNCTION_TITLE[git-rollback]="Git 提交回退"
SELECTABLE_FUNCTION_PROJECT_KEY[git-rollback]="project-tools"
SELECTABLE_FUNCTION_TITLE[git-sourcetree]="用 Sourcetree 打开"
SELECTABLE_FUNCTION_PROJECT_KEY[git-sourcetree]="project-tools"
SELECTABLE_FUNCTION_TITLE[flutter-dependency-extract]="提取 Flutter 第三方依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-dependency-extract]="flutter-tools"
SELECTABLE_FUNCTION_TITLE[flutter-run]="从终端运行 Flutter 项目"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-run]="flutter-tools"
SELECTABLE_FUNCTION_TITLE[flutter-package]="Flutter打包"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-package]="flutter-tools"
SELECTABLE_FUNCTION_TITLE[flutter-doctor]="Flutter 项目体检"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-doctor]="flutter-tools"
SELECTABLE_FUNCTION_TITLE[flutter-codegen]="Flutter 自动化生产代码"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-codegen]="flutter-tools"
SELECTABLE_FUNCTION_TITLE[ios-simulator-create]="新建 iOS 模拟器"
SELECTABLE_FUNCTION_PROJECT_KEY[ios-simulator-create]="desktop-tools"
SELECTABLE_FUNCTION_TITLE[android-simulator-create]="新建 Android 模拟器"
SELECTABLE_FUNCTION_PROJECT_KEY[android-simulator-create]="desktop-tools"
SELECTABLE_FUNCTION_TITLE[android-simulator-repair]="Android 模拟器检测与修复"
SELECTABLE_FUNCTION_PROJECT_KEY[android-simulator-repair]="desktop-tools"
SELECTABLE_FUNCTION_TITLE[harmony-simulator-create]="新建 Harmony 模拟器"
SELECTABLE_FUNCTION_PROJECT_KEY[harmony-simulator-create]="desktop-tools"
SELECTABLE_FUNCTION_TITLE[harmony-simulator-repair]="Harmony 模拟器检测与修复"
SELECTABLE_FUNCTION_PROJECT_KEY[harmony-simulator-repair]="desktop-tools"
SELECTABLE_FUNCTION_TITLE[git-proxy-configure]="配置 Git 动态代理"
SELECTABLE_FUNCTION_PROJECT_KEY[git-proxy-configure]="project-tools"
SELECTABLE_FUNCTION_TITLE[terminal_open]="用终端打开"
SELECTABLE_FUNCTION_PROJECT_KEY[terminal_open]="terminal_opener"
SELECTABLE_FUNCTION_TERMINAL_ACTION[terminal_open]="open"
SELECTABLE_FUNCTION_TITLE[file_content]="用终端查看文件内容"
SELECTABLE_FUNCTION_PROJECT_KEY[file_content]="terminal_opener"
SELECTABLE_FUNCTION_TERMINAL_ACTION[file_content]="file-content"
SELECTABLE_FUNCTION_TITLE[file_merge]="合并分卷"
SELECTABLE_FUNCTION_PROJECT_KEY[file_merge]="terminal_opener"
SELECTABLE_FUNCTION_TERMINAL_ACTION[file_merge]="file-merge"
SELECTABLE_FUNCTION_TITLE[file_split]="拆分文件"
SELECTABLE_FUNCTION_PROJECT_KEY[file_split]="terminal_opener"
SELECTABLE_FUNCTION_TERMINAL_ACTION[file_split]="file-split"
SELECTABLE_FUNCTION_TITLE[pod_install]="Pod Install"
SELECTABLE_FUNCTION_PROJECT_KEY[pod_install]="ios-tools"
SELECTABLE_FUNCTION_TERMINAL_ACTION[pod_install]="pod-install"
SELECTABLE_FUNCTION_TITLE[flutter_pub_get]="在终端执行 flutter pub get"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter_pub_get]="flutter-tools"
SELECTABLE_FUNCTION_TERMINAL_ACTION[flutter_pub_get]="flutter-pub-get"
SELECTABLE_FUNCTION_TITLE[clean_build_artifacts]="清理 Android / OpenHarmony 构建产物"
SELECTABLE_FUNCTION_PROJECT_KEY[clean_build_artifacts]="terminal_opener"
SELECTABLE_FUNCTION_TERMINAL_ACTION[clean_build_artifacts]="clean-build-artifacts"
SELECTABLE_FUNCTION_TITLE[codegraph_bootstrap]="更新代码地图（.codegraph）"
SELECTABLE_FUNCTION_PROJECT_KEY[codegraph_bootstrap]="terminal_opener"
SELECTABLE_FUNCTION_TERMINAL_ACTION[codegraph_bootstrap]="codegraph-bootstrap"
SELECTABLE_FUNCTION_TITLE[git_empty_commit_push]="commit+push"
SELECTABLE_FUNCTION_PROJECT_KEY[git_empty_commit_push]="project-tools"
SELECTABLE_FUNCTION_TERMINAL_ACTION[git_empty_commit_push]="git-empty-commit-push"
SELECTABLE_FUNCTION_TITLE[ios-disable-sandbox]="禁用 CocoaPods 构建沙盒"
SELECTABLE_FUNCTION_PROJECT_KEY[ios-disable-sandbox]="ios-tools"
SELECTABLE_FUNCTION_TITLE[ios-install-cocoapods]="安装 CocoaPods"
SELECTABLE_FUNCTION_PROJECT_KEY[ios-install-cocoapods]="ios-tools"
SELECTABLE_FUNCTION_TITLE[ios-pods-source-github]="CocoaPods 源从 CDN 切换到 GitHub"
SELECTABLE_FUNCTION_PROJECT_KEY[ios-pods-source-github]="ios-tools"
SELECTABLE_FUNCTION_TITLE[ios-extract-pods]="提取项目全部 Pod 相关文件"
SELECTABLE_FUNCTION_PROJECT_KEY[ios-extract-pods]="ios-tools"
SELECTABLE_FUNCTION_TITLE[ios-pod-update]="Pod Update"
SELECTABLE_FUNCTION_PROJECT_KEY[ios-pod-update]="ios-tools"
SELECTABLE_FUNCTION_TITLE[ios-xcode-dependencies]="查询 Xcode 工程依赖关系"
SELECTABLE_FUNCTION_PROJECT_KEY[ios-xcode-dependencies]="ios-tools"
SELECTABLE_FUNCTION_TITLE[ios-pod-repo-update]="更新 CocoaPods 本地仓库"
SELECTABLE_FUNCTION_PROJECT_KEY[ios-pod-repo-update]="ios-tools"
SELECTABLE_FUNCTION_TITLE[ios-pod-build-check]="自检当前本地 Pod 编译"
SELECTABLE_FUNCTION_PROJECT_KEY[ios-pod-build-check]="ios-tools"
SELECTABLE_FUNCTION_TITLE[ios-code-snippets]="安装 / 升级 JobsCodeSnippets"
SELECTABLE_FUNCTION_PROJECT_KEY[ios-code-snippets]="ios-tools"
SELECTABLE_FUNCTION_TITLE[ios-clean-build-artifacts]="清理 iOS/Xcode 构建产物"
SELECTABLE_FUNCTION_PROJECT_KEY[ios-clean-build-artifacts]="ios-tools"
SELECTABLE_FUNCTION_TITLE[ios-create-simulator]="新建 iOS 模拟器"
SELECTABLE_FUNCTION_PROJECT_KEY[ios-create-simulator]="ios-tools"
SELECTABLE_FUNCTION_TITLE[ios-run-project]="从终端运行 iOS 项目"
SELECTABLE_FUNCTION_PROJECT_KEY[ios-run-project]="ios-tools"
SELECTABLE_FUNCTION_TITLE[ios-package-project]="打包 iOS 项目"
SELECTABLE_FUNCTION_PROJECT_KEY[ios-package-project]="ios-tools"
SELECTABLE_FUNCTION_TITLE[ios-pif-unlock]="PIF解锁"
SELECTABLE_FUNCTION_PROJECT_KEY[ios-pif-unlock]="ios-tools"

FLUTTER_ACTION_IDS=(project-setup run pub-get android-dependencies pods-dependencies spm-dependencies ohos-dependencies native-dependencies flutter-precache web-dependencies upgrade-dependencies upgrade-pub upgrade-android upgrade-ios upgrade-macos upgrade-harmony upgrade-web upgrade-linux upgrade-windows upgrade-native export-all-dependencies extract export-private-dependencies import-all-dependencies import-dependencies import-private-dependencies export-gradle-dependencies import-gradle-dependencies export-pods-dependencies import-pods-dependencies export-spm-dependencies import-spm-dependencies export-ohos-dependencies import-ohos-dependencies export-native-dependencies import-native-dependencies export-precache-dependencies import-precache-dependencies export-web-dependencies import-web-dependencies sdk-version sdk-manage ohos-sdk-manage java-manage gradle-download codegen package-ios package-android package-ohos native-doctor harmony-doctor android-doctor ios-doctor web-doctor macos-doctor windows-doctor linux-doctor repair-android repair-imports repair-namespace repair-package-imports clean-build-artifacts maintenance)
SELECTABLE_FUNCTION_TITLE[flutter-project-setup]="一键配置 Flutter 项目"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-project-setup]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-project-setup]="project-setup"
SELECTABLE_FUNCTION_TITLE[flutter-gradle-download]="下载Gradled分发与构建插件"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-gradle-download]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-gradle-download]="gradle-download"
SELECTABLE_FUNCTION_TITLE[flutter-run]="从终端运行 Flutter 项目"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-run]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-run]="run"
SELECTABLE_FUNCTION_TITLE[flutter-pub-get]="拉取 Flutter Pub 依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-pub-get]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-pub-get]="pub-get"
SELECTABLE_FUNCTION_TITLE[flutter-android-dependencies]="拉取 Android 原生依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-android-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-android-dependencies]="android-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-pods-dependencies]="拉取 CocoaPods 依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-pods-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-pods-dependencies]="pods-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-spm-dependencies]="拉取 Swift Package 依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-spm-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-spm-dependencies]="spm-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-ohos-dependencies]="拉取 OpenHarmony 依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-ohos-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-ohos-dependencies]="ohos-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-native-dependencies]="准备原生库与构建依赖（组合操作）"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-native-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-native-dependencies]="native-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-flutter-precache]="下载Flutter平台资源"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-flutter-precache]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-flutter-precache]="flutter-precache"
SELECTABLE_FUNCTION_TITLE[flutter-web-dependencies]="拉取 Web 工程依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-web-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-web-dependencies]="web-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-upgrade-dependencies]="🔄 升级全部适用依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-upgrade-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-upgrade-dependencies]="upgrade-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-upgrade-pub]="📦 升级 Flutter Pub 依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-upgrade-pub]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-upgrade-pub]="upgrade-pub"
SELECTABLE_FUNCTION_TITLE[flutter-upgrade-android]="🤖 升级 Android 依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-upgrade-android]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-upgrade-android]="upgrade-android"
SELECTABLE_FUNCTION_TITLE[flutter-upgrade-ios]="🍏 升级 iOS 依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-upgrade-ios]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-upgrade-ios]="upgrade-ios"
SELECTABLE_FUNCTION_TITLE[flutter-upgrade-macos]="🍎 升级 macOS 依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-upgrade-macos]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-upgrade-macos]="upgrade-macos"
SELECTABLE_FUNCTION_TITLE[flutter-upgrade-harmony]="🕊️ 升级 OpenHarmony 依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-upgrade-harmony]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-upgrade-harmony]="upgrade-harmony"
SELECTABLE_FUNCTION_TITLE[flutter-upgrade-web]="🌐 升级 Web / JavaScript 依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-upgrade-web]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-upgrade-web]="upgrade-web"
SELECTABLE_FUNCTION_TITLE[flutter-upgrade-linux]="🐧 升级 Linux 依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-upgrade-linux]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-upgrade-linux]="upgrade-linux"
SELECTABLE_FUNCTION_TITLE[flutter-upgrade-windows]="🪟 升级 Windows 依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-upgrade-windows]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-upgrade-windows]="upgrade-windows"
SELECTABLE_FUNCTION_TITLE[flutter-upgrade-native]="🧱 升级原生清单依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-upgrade-native]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-upgrade-native]="upgrade-native"
SELECTABLE_FUNCTION_TITLE[flutter-export-all-dependencies]="🧳 一键提取 Flutter 依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-export-all-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-export-all-dependencies]="export-all-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-import-all-dependencies]="📥 一键导入 Flutter 依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-import-all-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-import-all-dependencies]="import-all-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-export-private-dependencies]="🔐 提取Flutter项目工程私库依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-export-private-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-export-private-dependencies]="export-private-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-import-private-dependencies]="📥 导入Flutter项目工程私库依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-import-private-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-import-private-dependencies]="import-private-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-extract]="提取 Flutter Pub 依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-extract]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-extract]="extract"
SELECTABLE_FUNCTION_TITLE[flutter-import-dependencies]="导入 Flutter Pub 依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-import-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-import-dependencies]="import-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-export-gradle-dependencies]="提取 Gradle 分发与依赖缓存"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-export-gradle-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-export-gradle-dependencies]="export-gradle-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-import-gradle-dependencies]="导入 Gradle 分发与依赖缓存"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-import-gradle-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-import-gradle-dependencies]="import-gradle-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-export-pods-dependencies]="提取 CocoaPods 依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-export-pods-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-export-pods-dependencies]="export-pods-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-import-pods-dependencies]="导入 CocoaPods 依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-import-pods-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-import-pods-dependencies]="import-pods-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-export-spm-dependencies]="提取 Swift Package 依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-export-spm-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-export-spm-dependencies]="export-spm-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-import-spm-dependencies]="导入 Swift Package 依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-import-spm-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-import-spm-dependencies]="import-spm-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-export-ohos-dependencies]="提取 OpenHarmony 依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-export-ohos-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-export-ohos-dependencies]="export-ohos-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-import-ohos-dependencies]="导入 OpenHarmony 依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-import-ohos-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-import-ohos-dependencies]="import-ohos-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-export-native-dependencies]="提取 原生构建缓存"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-export-native-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-export-native-dependencies]="export-native-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-import-native-dependencies]="导入 原生构建缓存"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-import-native-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-import-native-dependencies]="import-native-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-export-precache-dependencies]="提取 Flutter 平台资源"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-export-precache-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-export-precache-dependencies]="export-precache-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-import-precache-dependencies]="导入 Flutter 平台资源"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-import-precache-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-import-precache-dependencies]="import-precache-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-export-web-dependencies]="提取 Web 依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-export-web-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-export-web-dependencies]="export-web-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-import-web-dependencies]="导入 Web 依赖"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-import-web-dependencies]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-import-web-dependencies]="import-web-dependencies"
SELECTABLE_FUNCTION_TITLE[flutter-sdk-version]="查看当前Flutter项目工程的SDK版本"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-sdk-version]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-sdk-version]="sdk-version"
SELECTABLE_FUNCTION_TITLE[flutter-sdk-manage]="安装/切换Flutter SDK"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-sdk-manage]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-sdk-manage]="sdk-manage"
SELECTABLE_FUNCTION_TITLE[flutter-ohos-sdk-manage]="安装/切换Flutter@OpenHarmony SDK"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-ohos-sdk-manage]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-ohos-sdk-manage]="ohos-sdk-manage"
SELECTABLE_FUNCTION_TITLE[flutter-java-manage]="安装/切换Java SDK"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-java-manage]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-java-manage]="java-manage"
SELECTABLE_FUNCTION_TITLE[flutter-codegen]="Flutter 自动化生产代码"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-codegen]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-codegen]="codegen"
SELECTABLE_FUNCTION_TITLE[flutter-package-ios]="打包 iOS"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-package-ios]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-package-ios]="package-ios"
SELECTABLE_FUNCTION_TITLE[flutter-package-android]="打包 Android"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-package-android]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-package-android]="package-android"
SELECTABLE_FUNCTION_TITLE[flutter-package-ohos]="打包鸿蒙（HAP + APP）"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-package-ohos]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-package-ohos]="package-ohos"
SELECTABLE_FUNCTION_TITLE[flutter-native-doctor]="原生 Flutter 项目体检"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-native-doctor]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-native-doctor]="native-doctor"
SELECTABLE_FUNCTION_TITLE[flutter-harmony-doctor]="OpenHarmony Flutter 环境体检"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-harmony-doctor]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-harmony-doctor]="harmony-doctor"
SELECTABLE_FUNCTION_TITLE[flutter-android-doctor]="Android Flutter 环境体检"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-android-doctor]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-android-doctor]="android-doctor"
SELECTABLE_FUNCTION_TITLE[flutter-ios-doctor]="iOS Flutter 环境体检"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-ios-doctor]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-ios-doctor]="ios-doctor"
SELECTABLE_FUNCTION_TITLE[flutter-web-doctor]="Web Flutter 环境体检"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-web-doctor]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-web-doctor]="web-doctor"
SELECTABLE_FUNCTION_TITLE[flutter-macos-doctor]="macOS Flutter 环境体检"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-macos-doctor]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-macos-doctor]="macos-doctor"
SELECTABLE_FUNCTION_TITLE[flutter-windows-doctor]="Windows Flutter 环境体检"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-windows-doctor]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-windows-doctor]="windows-doctor"
SELECTABLE_FUNCTION_TITLE[flutter-linux-doctor]="Linux Flutter 环境体检"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-linux-doctor]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-linux-doctor]="linux-doctor"
SELECTABLE_FUNCTION_TITLE[flutter-repair-android]="修复 Android SDK / platforms 缺失"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-repair-android]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-repair-android]="repair-android"
SELECTABLE_FUNCTION_TITLE[flutter-repair-imports]="修复 Flutter 项目中文路径"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-repair-imports]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-repair-imports]="repair-imports"
SELECTABLE_FUNCTION_TITLE[flutter-repair-namespace]="修复 Flutter 插件 namespace"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-repair-namespace]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-repair-namespace]="repair-namespace"
SELECTABLE_FUNCTION_TITLE[flutter-repair-package-imports]="修复 Dart 相对 import 为 package 引用"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-repair-package-imports]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-repair-package-imports]="repair-package-imports"
SELECTABLE_FUNCTION_TITLE[flutter-clean-build-artifacts]="清理当前 Flutter 项目构建产物"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-clean-build-artifacts]="flutter-tools"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-clean-build-artifacts]="clean-build-artifacts"
SELECTABLE_FUNCTION_TITLE[flutter-maintenance]="依赖与缓存维护"
SELECTABLE_FUNCTION_PROJECT_KEY[flutter-maintenance]="flutter-tools"
typeset -A FRONTEND_PROJECT_TITLES FRONTEND_ACTION_TITLES
FRONTEND_PROJECT_TITLES=(frontend-rn RN frontend-android Android frontend-harmony 鸿蒙 frontend-web Web frontend-uniapp uni-app)
FRONTEND_ACTION_TITLES=(configure 配置开发环境 run 从终端运行项目 build 构建与打包 pull 拉取项目依赖
  export 提取依赖快照 import 导入依赖快照 upgrade 升级项目依赖 automation 自动化工具 doctor 项目体检
  clean 清理构建产物 open-deveco '用 DevEco-Studio 打开')
for frontend_feature_id in "${FRONTEND_FUNCTION_IDS[@]}"; do
  frontend_action_id="${${frontend_feature_id#frontend-}#*-}"
  frontend_project_id="${frontend_feature_id%-$frontend_action_id}"
  SELECTABLE_FUNCTION_TITLE[$frontend_feature_id]="${FRONTEND_PROJECT_TITLES[$frontend_project_id]} · ${FRONTEND_ACTION_TITLES[$frontend_action_id]}"
  SELECTABLE_FUNCTION_PROJECT_KEY[$frontend_feature_id]="frontend-tools"
done
unset frontend_feature_id frontend_project_id frontend_action_id
typeset -A LANGUAGE_PROJECT_TITLES LANGUAGE_ACTION_TITLES
LANGUAGE_PROJECT_TITLES=(rust Rust java Java go Go cpp C++ c C ruby Ruby python Python)
LANGUAGE_ACTION_TITLES=(
  doctor 工具链体检 fetch 拉取依赖 check 检查代码 build 调试构建 release 发布构建 run 运行项目
  test 运行测试 fmt 检查格式 clippy 代码检查 doc 生成文档 clean 清理构建产物 deps 安装依赖
  vet 检查代码 tidy 整理依赖 configure 配置构建 tasks 列出任务 venv 创建虚拟环境
  java-deps 解析依赖 java-build 构建项目 go-deps 下载依赖 go-build 构建项目
  ruby-check 检查依赖 python-check 检查依赖 python-build 构建分发包
)
for language_feature_id in "${LANGUAGE_FUNCTION_IDS[@]}"; do
  language_action="${language_feature_id#language-}"
  language_name="${language_action%%-*}"
  language_title="${LANGUAGE_ACTION_TITLES[$language_action]:-${LANGUAGE_ACTION_TITLES[${language_action#*-}]}}"
  SELECTABLE_FUNCTION_TITLE[$language_feature_id]="${LANGUAGE_PROJECT_TITLES[$language_name]} · ${language_title}"
  SELECTABLE_FUNCTION_PROJECT_KEY[$language_feature_id]="language-tools"
done
unset language_feature_id language_action language_name language_title
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-maintenance]="maintenance"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter_version_manager]="sdk-manage"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter_sdk_version]="sdk-version"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter_pub_get]="pub-get"
SELECTABLE_FUNCTION_FLUTTER_ACTION[flutter-dependency-extract]="extract"

# 仅支持样式的终端允许 ANSI；空值 NO_COLOR 也表示禁用。
supports_color() {
  [[ -t 1 && -n "${TERM:-}" && "$TERM" != dumb && -z "${NO_COLOR+x}" &&
     "${PLAIN_OUTPUT:-0}" != 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]] &&
    ! /usr/bin/env | LC_ALL=C /usr/bin/grep -iE '^(SOURCETREE|SOURCE_TREE)' >/dev/null
}
# 日志只保存纯文本，交互终端可继续显示子进程的样式。
jobs_manager_log_stream() {
  local color=0
  supports_color && color=1
  JOBS_MANAGER_STREAM_LOG="${LOG_FILE:-/dev/null}" LC_ALL=C /usr/bin/awk -v color="$color" '
    BEGIN {
      esc = sprintf("%c", 27); bel = sprintf("%c", 7)
      logFile = ENVIRON["JOBS_MANAGER_STREAM_LOG"]
    }
    {
      plain = $0
      gsub(esc "\\][^" esc bel "]*(" bel "|" esc "\\\\)", "", plain)
      gsub(esc "\\[[0-?]*[ -/]*[@-~]", "", plain)
      print plain >> logFile
      fflush(logFile)
      print (color ? $0 : plain)
      fflush()
    }
  '
}
# 输出文本并同步追加到日志文件。
log() {
  print -r -- "$1" | jobs_manager_log_stream
}
# 按需给日志文本套色，非 TTY 环境自动降级为纯文本。
color_log() {
  local code="$1"
  local message="$2"

  if supports_color; then
    log "$(printf '\033[%sm%s\033[0m' "$code" "$message")"
  else
    log "$message"
  fi
}
# 输出成功提示。
success_echo() {
  color_log "1;32" "✔ $1"
}
# 输出警告提示。
warn_echo() {
  color_log "1;33" "⚠ $1"
}
# 输出说明提示。
note_echo() {
  color_log "1;35" "➤ $1"
}
# 输出错误提示。
error_echo() {
  color_log "1;31" "✖ $1"
}
# 输出高亮提示。
highlight_echo() {
  color_log "1;36" "🔹 $1"
}
# 输出次要说明。
gray_echo() {
  color_log "0;90" "$1"
}
# GUI 直接展示用途，worker 在面板日志中输出相同的操作范围。
show_script_intro_and_wait() {
  parse_management_options "$@" || exit $?
  (( MANAGER_NON_INTERACTIVE )) || return 0
  # 同一用户可并行提交不同任务，独立目录避免互相截断日志。
  local log_dir
  log_dir="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/JobsFinderLog.XXXXXXXX")" || exit 1
  LOG_FILE="$log_dir/$SCRIPT_BASENAME.log"
  (umask 077; : > "$LOG_FILE") || exit 1
  highlight_echo "============================== 脚本自述 ==============================" | jobs_intro_style title
  note_echo "当前脚本：${SCRIPT_PATH}，日志：$LOG_FILE" | jobs_intro_style body
  if [[ "$MANAGEMENT_ACTION" == cleanup ]]; then
    note_echo '核心用途：清除所选安装单元的构建产物，不安装、卸载或重启 Finder。' | jobs_intro_style body
    warn_echo '影响范围：同一安装单元的菜单共用构建目录。登记、签名或占用状态无法确认时保留产物。' | jobs_intro_style body
  else
    note_echo "本次操作：$MANAGEMENT_ACTION，位置：$JOBS_FINDER_INSTALL_LOCATION。applications 使用应用程序文件夹，build 使用本地构建目录。" | jobs_intro_style body
    if [[ "$MANAGEMENT_ACTION" == install ]]; then
      warn_echo "安装或更新所选扩展并刷新 Finder。安装成功后清理本轮产物：$JOBS_FINDER_CLEANUP_BUILD_PRODUCTS。" | jobs_intro_style body
    else
      warn_echo '仅卸载所选菜单并刷新 Finder。共享 App 保留到最后一项移除，源码、SDK 和业务文件保留。' | jobs_intro_style body
    fi
  fi
  gray_echo '执行方式：面板操作按钮即最终确认；日志与各项状态实时回传面板。' | jobs_intro_style body
  return 0
}
# 初始化用户配置与本次管理任务的私有控制目录。
init_runtime() {
  setopt NO_NOMATCH
  if [[ -z "${HOME:-}" || ! -d "$HOME" ]]; then
    error_echo "无法确定当前用户目录，不能安全保存 Terminal 功能选择。"
    exit 1
  fi
  TERMINAL_FEATURE_CONFIG_DIR="${HOME}/Library/Application Support/JobsTerminalOpener"
  TERMINAL_FEATURE_CONFIG_PATH="${TERMINAL_FEATURE_CONFIG_DIR}/EnabledFinderMenuFeatures.txt"
  IOS_FEATURE_CONFIG_DIR="${HOME}/Library/Application Support/JobsIOSTools"
  IOS_FEATURE_CONFIG_PATH="${IOS_FEATURE_CONFIG_DIR}/EnabledFeatures.txt"
  FLUTTER_FEATURE_CONFIG_DIR="${HOME}/Library/Application Support/JobsFinderExtensions"
  FLUTTER_FEATURE_CONFIG_PATH="${FLUTTER_FEATURE_CONFIG_DIR}/flutter-tools-features.conf"
  FRONTEND_FEATURE_CONFIG_PATH="${HOME}/Library/Application Support/JobsFinderExtensions/frontend-tools-features.conf"
  LANGUAGE_FEATURE_CONFIG_PATH="${HOME}/Library/Application Support/JobsFinderExtensions/language-tools-features.conf"
  PROJECT_FEATURE_CONFIG_PATH="${HOME}/Library/Application Support/JobsProjectTools/EnabledFeatures.txt"
  DESKTOP_FEATURE_CONFIG_PATH="${HOME}/Library/Application Support/JobsDesktopTools/EnabledFeatures.txt"
  MANAGER_CONTROL_DIRECTORY="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/JobsFinderControl.XXXXXXXX")" || exit 1
  MANAGER_CONTROL_DIRECTORY="${MANAGER_CONTROL_DIRECTORY:A}"
  /bin/chmod 700 "$MANAGER_CONTROL_DIRECTORY" || exit 1
  JOBS_FINDER_BLOCKED_FILE="$MANAGER_CONTROL_DIRECTORY/app-management.blocked"
  : > "$JOBS_FINDER_BLOCKED_FILE"
  /bin/chmod 600 "$JOBS_FINDER_BLOCKED_FILE" || exit 1
  export JOBS_FINDER_BLOCKED_FILE
}
# 获取当前 Mac CPU 架构，用于收敛 xcodebuild 目标。
get_cpu_arch() {
  [[ "$(uname -m)" == "arm64" ]] && print -r -- "arm64" || print -r -- "x86_64"
}
# 返回 LaunchServices 注册工具路径。
lsregister_path() {
  local tool_path="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

  [[ -x "$tool_path" ]] && print -r -- "$tool_path"
}
# 源码使用面板中文名，路径中的斜线写作全角；联合 App 按固定工程名寻址。
feature_package_directory() {
  local package="$1"
  local manager_marker="$WORKSPACE_DIR/.jobs-combined-manager"
  if [[ -f "$manager_marker" && ! -L "$manager_marker" &&
        "$(<"$manager_marker")" == com.jobs.finderextensions.manager ]]; then
    print -r -- "$WORKSPACE_DIR/$package"
  else
    local key="${(k)FEATURE_PROJECT_DIR[(re)$package]}" title=""
    [[ -n "$key" ]] || return 1
    title="${FEATURE_TITLE[$key]}"
    print -r -- "$WORKSPACE_DIR/【MacOS】${title//\//／}"
  fi
}
# 返回指定 Finder 扩展功能对应的 Xcode 工程路径。
project_file_for_key() {
  local key="$1"

  print -r -- "$(feature_package_directory "${FEATURE_PROJECT_DIR[$key]}")/${FEATURE_PROJECT_DIR[$key]}.xcodeproj"
}
# 诊断和执行共用同一份工程清单，缺少多个工程时一次报全。
check_feature_projects() {
  local report="$1" key project_file missing=0
  shift
  local keys=("$@")
  (( ${#keys} )) || keys=("${SELECTED_KEYS[@]}")
  (( ${#keys} )) || keys=("${FEATURE_KEYS[@]}")
  for key in "${keys[@]}"; do
    project_file="$(project_file_for_key "$key")/project.pbxproj"
    [[ -f "$project_file" ]] && continue
    (( report )) || return 1
    (( missing )) || error_echo "Finder 扩展工程源码不完整；${#FEATURE_KEYS[@]} 个工程均随当前仓库统一管理。"
    gray_echo "- ${FEATURE_TITLE[$key]}：$project_file"
    missing=1
  done
  (( missing )) || return 0
  error_echo '请重新取得包含全部工程源码的完整 MacOS@Extension 仓库，或补齐上述缺失安装单元后重试。'
  warn_echo '仅跳过缺少源码的安装单元；其它已选安装单元继续处理。'
  return 1
}
feature_projects_ready() {
  check_feature_projects 0 "$@"
}
ensure_feature_projects_exist() {
  check_feature_projects 1 "$@"
}
# 检查所有所选安装单元共用的系统命令与 MacOS 环境。
check_environment() {
  local missing_commands=()
  local command_name=""

  if [[ "$(uname -s)" != "Darwin" ]]; then
    error_echo "当前系统不是 MacOS，无法安装 Finder 扩展。"
    exit 1
  fi

  local required=(pluginkit grep head awk find mkdir tee sed)
  [[ "$MANAGEMENT_ACTION" == cleanup ]] || required+=(killall pkill)
  for command_name in "${required[@]}"; do
    if ! command -v "$command_name" >/dev/null 2>&1; then
      missing_commands+=("$command_name")
    fi
  done

  if (( ${#missing_commands[@]} > 0 )); then
    error_echo "缺少必要命令：${(j:, :)missing_commands}"
    exit 1
  fi

  if [[ "$MANAGEMENT_ACTION" != install ]]; then
    return 0
  fi

  if ! /usr/bin/xcode-select -p >/dev/null 2>&1; then
    error_echo "未检测到 Xcode 命令行工具，请先安装或选择 Xcode。"
    gray_echo "可执行：xcode-select --install"
    exit 1
  fi

  if [[ -z "$(lsregister_path)" ]]; then
    error_echo "未找到 LaunchServices 注册工具 lsregister。"
    exit 1
  fi

  if [[ ! -f "$FEATURE_SELECTOR_SOURCE_PATH" ]]; then
    error_echo "未找到 Finder 功能选择 UI 源码：${FEATURE_SELECTOR_SOURCE_PATH}"
    exit 1
  fi
}
# 去重追加一个待安装功能。
append_selected_key_if_needed() {
  local key="$1"
  local existed_key=""

  for existed_key in "${SELECTED_KEYS[@]}"; do
    [[ "$existed_key" == "$key" ]] && return 0
  done
  SELECTED_KEYS+=("$key")
}
# 去重追加一个用户勾选的右键菜单功能。
append_selected_function_id_if_needed() {
  local function_id="$1"
  local existed_function_id=""

  for existed_function_id in "${SELECTED_FUNCTION_IDS[@]}"; do
    [[ "$existed_function_id" == "$function_id" ]] && return 1
  done
  SELECTED_FUNCTION_IDS+=("$function_id")
  return 0
}
# 选择范围也接受语言组。旧前端配置才兼容组标识，运行时一律使用动作。
expand_frontend_feature_tokens() {
  local input="$1" mode="$2" token="" identifier=""
  local -a expanded=() items=()
  [[ "$input" != ,* && "$input" != *, && "$input" != *,,* ]] || return 1
  for token in ${(s:,:)input}; do
    items=("$token")
    if (( ${FRONTEND_PROJECT_IDS[(Ie)$token]} )); then
      items=("${(@M)FRONTEND_FUNCTION_IDS:#${token}-*}")
    elif [[ "$mode" == selection ]] && (( ${LANGUAGE_PROJECT_IDS[(Ie)$token]} )); then
      items=("${(@M)LANGUAGE_FUNCTION_IDS:#${token}-*}")
    fi
    for identifier in "${items[@]}"; do
      if [[ "$mode" == configuration ]]; then
        (( ${FRONTEND_FUNCTION_IDS[(Ie)$identifier]} && ! ${expanded[(Ie)$identifier]} )) || return 1
      fi
      (( ${expanded[(Ie)$identifier]} )) || expanded+=("$identifier")
    done
  done
  print -nr -- "${(j:,:)expanded}"
}
# 把原生 UI 返回的功能标识解析成工程和子功能。
parse_feature_selection() {
  local selection_output=""
  selection_output="$(expand_frontend_feature_tokens "$1" selection)" || return 1
  local selected_function_id=""
  local project_key=""
  local terminal_action=""
  local terminal_actions=()
  local ios_actions=()
  local flutter_actions=()
  local frontend_actions=()
  local language_actions=()
  typeset -U flutter_actions
  typeset -U ios_actions

  SELECTED_KEYS=()
  SELECTED_FUNCTION_IDS=()
  TERMINAL_OPENER_ENABLED_FEATURES=""
  IOS_TOOLS_ENABLED_FEATURES=""
  FLUTTER_TOOLS_ENABLED_FEATURES=""
  FRONTEND_TOOLS_ENABLED_FEATURES=""
  LANGUAGE_TOOLS_ENABLED_FEATURES=""
  for selected_function_id in ${(s:,:)selection_output}; do
    [[ "$selected_function_id" == ios-clean-cache ]] && selected_function_id=ios-clean-build-artifacts
    project_key="${SELECTABLE_FUNCTION_PROJECT_KEY[$selected_function_id]}"
    if [[ -z "$project_key" ]]; then
      error_echo "功能选择 UI 返回了未知标识：${selected_function_id}"
      return 1
    fi

    append_selected_function_id_if_needed "$selected_function_id" || continue
    append_selected_key_if_needed "$project_key"
    if [[ "$project_key" == "terminal_opener" ]]; then
      terminal_action="${SELECTABLE_FUNCTION_TERMINAL_ACTION[$selected_function_id]}"
      [[ -n "$terminal_action" ]] && terminal_actions+=("$terminal_action")
    elif [[ "$project_key" == "frontend-tools" ]]; then
      frontend_actions+=("$selected_function_id")
    elif [[ "$project_key" == "language-tools" ]]; then
      language_actions+=("$selected_function_id")
    elif [[ "$project_key" == "flutter-tools" ]]; then
      if [[ "$selected_function_id" == flutter-tools ]]; then
        flutter_actions+=("${FLUTTER_ACTION_IDS[@]}")
      elif [[ "$selected_function_id" == flutter-package ]]; then
        flutter_actions+=(package-ios package-android package-ohos)
      elif [[ "$selected_function_id" == flutter-doctor ]]; then
        flutter_actions+=(native-doctor harmony-doctor android-doctor ios-doctor web-doctor macos-doctor windows-doctor linux-doctor)
      else
        flutter_actions+=("${SELECTABLE_FUNCTION_FLUTTER_ACTION[$selected_function_id]}")
      fi
    elif [[ "$project_key" == "ios-tools" ]]; then
      if [[ "$selected_function_id" == pod_install ]]; then
        ios_actions+=(ios-pod-install)
      else
        ios_actions+=("$selected_function_id")
      fi
    fi
  done
  TERMINAL_OPENER_ENABLED_FEATURES="${(j:,:)terminal_actions}"
  IOS_TOOLS_ENABLED_FEATURES="${(j:,:)ios_actions}"
  FLUTTER_TOOLS_ENABLED_FEATURES="${(j:,:)flutter_actions}"
  FRONTEND_TOOLS_ENABLED_FEATURES="${(j:,:)frontend_actions}"
  LANGUAGE_TOOLS_ENABLED_FEATURES="${(j:,:)language_actions}"
}
# 兼容旧的同步选择器，沿用公开入口的源文件与二进制双重校验。
build_feature_selector_if_needed() {
  source "$(jobs_layout_file "$WORKSPACE_DIR/Scripts/FinderManagerGUI.zsh")" || return 1
  jobs_manager_prepare_panel_binary "$FEATURE_SELECTOR_SOURCE_PATH" "$FEATURE_SELECTOR_BINARY_PATH"
}

# 使用原生 macOS 复选框 UI 选择本次需要安装的右键菜单功能。
select_features_with_ui() {
  local selection_output=""
  local selector_status=0

  build_feature_selector_if_needed || exit 1
  local selector_arguments=(--action "$MANAGEMENT_ACTION")
  [[ -z "$FEATURE_SCOPE" ]] || selector_arguments+=(--scope "$FEATURE_SCOPE")
  selection_output="$("$FEATURE_SELECTOR_BINARY_PATH" "${selector_arguments[@]}")"
  selector_status=$?

  if (( selector_status != 0 )); then
    error_echo "Finder 功能选择 UI 运行失败，退出码：${selector_status}"
    exit "$selector_status"
  fi

  if [[ "$selection_output" == "__CANCELLED__" ]]; then
    warn_echo "已取消功能选择，未修改功能。"
    exit 0
  fi
  if [[ "$selection_output" == "__NONE__" || -z "$selection_output" ]]; then
    warn_echo "没有选择任何功能，未修改功能。"
    exit 0
  fi

  case "$selection_output" in
    install\|*|uninstall\|*)
      MANAGEMENT_ACTION="${selection_output%%|*}"
      selection_output="${selection_output#*|}"
      ;;
    *) error_echo '功能面板返回了无效操作，已停止。'; exit 1 ;;
  esac
  validate_feature_scope "$selection_output" || exit 1
  parse_feature_selection "$selection_output" || exit 1
  if (( ${#SELECTED_KEYS[@]} == 0 || ${#SELECTED_FUNCTION_IDS[@]} == 0 )); then
    warn_echo "没有解析到有效功能，未执行安装。"
    exit 0
  fi
}
# 输出用户已经选择的功能，便于日志排查。
print_selected_features() {
  local selected_function_id=""

  note_echo "本次操作：${MANAGEMENT_ACTION}；已选择功能："
  for selected_function_id in "${SELECTED_FUNCTION_IDS[@]}"; do
    gray_echo "- ${SELECTABLE_FUNCTION_TITLE[$selected_function_id]}"
  done
}
# 返回指定功能的本地 DerivedData 目录。
derived_data_dir_for_key() {
  local key="$1"

  if [[ "$key" == project-tools || "$key" == desktop-tools ]]; then
    print -r -- "$(feature_package_directory "${FEATURE_PROJECT_DIR[$key]}")/work/DerivedData"
    return 0
  fi
  print -r -- "${WORKSPACE_DIR}/work/${FEATURE_PROJECT_DIR[$key]}DerivedData"
}
# 返回构建器的原始产物；安装到应用程序时也不能把构建输出改到系统目录。
built_app_path_for_key() {
  local key="$1"
  local derived_data_dir=""

  derived_data_dir="$(derived_data_dir_for_key "$key")"
  print -r -- "${derived_data_dir}/Build/Products/${BUILD_CONFIGURATION}/${FEATURE_APP_NAME[$key]}.app"
}
# 按本次面板选择确定登记与卸载位置，默认保持现有构建目录。
app_path_for_key() {
  local key="$1" applications_dir="${JOBS_FINDER_APPLICATIONS_DIR:-/Applications}"
  if [[ "${JOBS_FINDER_INSTALL_LOCATION:-build}" == applications ]]; then
    print -r -- "${applications_dir%/}/Jobs自定义右键菜单.app/Contents/Applications/${FEATURE_APP_NAME[$key]}.app"
  else
    built_app_path_for_key "$key"
  fi
}
# 仅安装到应用程序时载入随包部署库，不让普通构建模式依赖额外工具。
load_deployment_support() {
  (( $+functions[jobs_deployment_install] )) && return 0
  local library="$WORKSPACE_DIR/Scripts/【MacOS】AppDeployment.zsh/【MacOS】AppDeployment.zsh"
  [[ -f "$library" && -r "$library" ]] || { error_echo "缺少 App 部署支持库：$library"; return 1; }
  source "$library"
}
# 应用程序路线复制完整 App，切回构建目录时也保留恢复旧登记的事务。
deploy_feature_to_applications() {
  local key="$1"
  ROOT_DEPLOYMENT_ACTIVE=0
  if [[ "$JOBS_FINDER_INSTALL_LOCATION" == build && ! -e "${JOBS_FINDER_APPLICATIONS_DIR:-/Applications}/Jobs自定义右键菜单.app/Contents/Applications/${FEATURE_APP_NAME[$key]}.app" && ! -e "${JOBS_FINDER_APPLICATIONS_DIR:-/Applications}/${FEATURE_APP_NAME[$key]}.app" ]]; then
    return 0
  fi
  load_deployment_support || return 1
  jobs_deployment_install "$(built_app_path_for_key "$key")" "$(app_bundle_id_for_key "$key")" "${FEATURE_EXTENSION_NAME[$key]}" "${FEATURE_EXTENSION_ID[$key]}" || return $?
  ROOT_DEPLOYMENT_ACTIVE=1
}
# 检查本次卸载所选位置，避免不存在的副本改动另一位置正在使用的共享配置。
selected_location_has_app() {
  local key="$1" app_path="$(app_path_for_key "$1")"
  if [[ -L "$app_path" ]]; then
    error_echo "拒绝操作链接形式的 App：$app_path"
    return 2
  fi
  if [[ -e "$app_path" && ! -d "$app_path" ]]; then
    error_echo "所选 App 路径被非目录对象占用，未修改其它位置：$app_path"
    return 2
  fi
  if [[ -d "$app_path" ]]; then
    load_deployment_support || return 2
    app_path="$(jobs_deployment_app_path "$(built_app_path_for_key "$key")")" || return 2
    jobs_deployment_validate_app "$app_path" "$(app_bundle_id_for_key "$key")" "${FEATURE_EXTENSION_NAME[$key]}" "${FEATURE_EXTENSION_ID[$key]}" || {
      error_echo "所选 App 身份不匹配，未修改配置或其它位置：$app_path"
      return 2
    }
    return 0
  fi
  note_echo "所选位置没有安装 ${FEATURE_TITLE[$key]}，保留其它位置和功能配置：$app_path"
  return 1
}
# 另一路线仍启用时，只移除当前不活跃的副本，公共菜单配置留给正在运行的版本。
another_location_is_active() {
  local key="$1" metadata="" registered="" selected="$(extension_path_for_key "$1")"
  metadata="$(/usr/bin/pluginkit -m -i "${FEATURE_EXTENSION_ID[$key]}" -A -D -vv 2>/dev/null)" || return 2
  while IFS= read -r registered; do
    [[ -z "$registered" || "$registered" == "$selected" ]] || return 0
  done < <(print -r -- "$metadata" | /usr/bin/awk '/^[+!-]/ {enabled=($1=="+")} /Path = / && enabled {sub(/^.*Path = /, ""); print}')
  return 1
}
# 返回指定功能构建后的 Finder Sync appex 路径。
extension_path_for_key() {
  local key="$1"
  local app_path=""

  app_path="$(app_path_for_key "$key")"
  print -r -- "${app_path}/Contents/PlugIns/${FEATURE_EXTENSION_NAME[$key]}"
}
# 返回指定功能构建目录下的散落 appex 路径。
standalone_extension_path_for_key() {
  local key="$1"
  local derived_data_dir=""

  derived_data_dir="$(derived_data_dir_for_key "$key")"
  print -r -- "${derived_data_dir}/Build/Products/${BUILD_CONFIGURATION}/${FEATURE_EXTENSION_NAME[$key]}"
}
# 运行 xcodebuild 构建指定功能的宿主 App 和 Finder Sync Extension。
build_feature() {
  local key="$1"
  local project_file="$(project_file_for_key "$key")"
  local derived_data_dir=""
  local destination=""
  local build_status=0
  local extra_build_settings=()

  derived_data_dir="$(derived_data_dir_for_key "$key")"
  destination="platform=macOS,arch=$(get_cpu_arch)"
  /bin/mkdir -p "${WORKSPACE_DIR}/work"

  note_echo "开始构建：${FEATURE_TITLE[$key]}"
  gray_echo "工程路径：${project_file}"
  gray_echo "构建缓存：${derived_data_dir}"
  gray_echo "注册策略：构建阶段跳过自动注册，构建完成后由当前安装脚本统一处理。"
  if [[ "$key" == "terminal_opener" ]]; then
    extra_build_settings+=("JOBS_TERMINAL_ENABLED_FEATURES=${TERMINAL_OPENER_ENABLED_FEATURES}")
    gray_echo "Terminal 右键功能：${TERMINAL_OPENER_ENABLED_FEATURES}"
  fi

  JOBS_SKIP_FINDER_EXTENSION_BUILD_PHASE=1 /usr/bin/xcodebuild \
    -project "$project_file" \
    -scheme "${FEATURE_SCHEME[$key]}" \
    -configuration "$BUILD_CONFIGURATION" \
    -destination "$destination" \
    -derivedDataPath "$derived_data_dir" \
    "${extra_build_settings[@]}" \
    build 2>&1 | jobs_manager_log_stream
  build_status=${pipestatus[1]}

  if (( build_status != 0 )); then
    error_echo "构建失败：${FEATURE_TITLE[$key]}"
    return "$build_status"
  fi

  success_echo "构建完成：${FEATURE_TITLE[$key]}"
  return 0
}
# 只查询当前产物的注册状态，旧路径已启用不能代替本次安装成功。
status_line_for_extension() {
  local extension_id="$1"
  local extension_path="$2"
  local lines=""
  local current_line=""

  lines="$(/usr/bin/pluginkit -m -p com.apple.FinderSync -A -v 2>/dev/null)" || return $?
  while IFS= read -r current_line; do
    if [[ "$current_line" == *"$extension_id"* && "$current_line" == *[[:space:]]"$extension_path" ]]; then
      print -r -- "$current_line"
      return 0
    fi
  done <<< "$lines"

  return 1
}
# 等待 pluginkit 完成异步登记并进入启用状态。
wait_until_extension_enabled() {
  local extension_id="$1"
  local extension_path="$2"
  local attempt=""
  local line=""
  local query_code=0

  for attempt in {1..90}; do
    query_code=0
    line="$(status_line_for_extension "$extension_id" "$extension_path")" || query_code=$?
    case "$query_code" in 129|130|143) return "$query_code" ;; esac
    gray_echo "轮询 ${attempt}/90：${line:-未登记}"
    if [[ "$line" == +* ]]; then
      return 0
    fi
    if [[ -n "$line" ]]; then
      /usr/bin/pluginkit -e use -i "$extension_id" 2>&1 | jobs_manager_log_stream
      query_code=${pipestatus[1]}
      case "$query_code" in 129|130|143) return "$query_code" ;; esac
    fi
    /bin/sleep 0.5 || return $?
  done

  return 1
}
# 去重收集一个路径。
append_unique_path_if_needed() {
  local candidate_path="$1"
  local existed_path=""

  [[ -z "$candidate_path" ]] && return 0
  for existed_path in "${REGISTERED_PATHS[@]}"; do
    [[ "$existed_path" == "$candidate_path" ]] && return 0
  done
  REGISTERED_PATHS+=("$candidate_path")
}
# 返回宿主 Bundle ID，保留旧功能按产品名推导的兼容规则。
app_bundle_id_for_key() {
  local key="$1"

  print -r -- "${FEATURE_APP_ID[$key]:-com.jobs.${FEATURE_APP_NAME[$key]}}"
}
# 从 LaunchServices / PlugInKit 里收集当前功能可能残留的注册路径。
collect_registered_paths_for_feature() {
  local key="$1"
  local app_id="$(app_bundle_id_for_key "$key")"
  local extension_id="${FEATURE_EXTENSION_ID[$key]}"
  local extension_name="${FEATURE_EXTENSION_NAME[$key]}"
  local lsregister=""
  local registered_path=""

  REGISTERED_PATHS=()
  lsregister="$(lsregister_path)"

  while IFS= read -r registered_path; do
    append_unique_path_if_needed "$registered_path"
  done < <(
    /usr/bin/pluginkit -m -i "$extension_id" -A -D -vv 2>/dev/null \
      | /usr/bin/awk -F '= ' '/Path = / {print $2}'
  )

  while IFS= read -r registered_path; do
    append_unique_path_if_needed "$registered_path"
  done < <(
    "$lsregister" -dump 2>/dev/null | /usr/bin/awk -v app_id="$app_id" -v extension_id="$extension_id" '
      function flush_record() {
        if ((bundle_id == app_id || bundle_id == extension_id) && bundle_path != "") {
          print bundle_path
        }
        bundle_id = ""
        bundle_path = ""
      }
      /^--------------------------------------------------------------------------------$/ {
        flush_record()
        next
      }
      /^path:[[:space:]]+/ {
        bundle_path = $0
        sub(/^path:[[:space:]]+/, "", bundle_path)
        sub(/[[:space:]]+[(]0x[0-9a-fA-F]+[)].*$/, "", bundle_path)
      }
      /^identifier:[[:space:]]+/ {
        bundle_id = $0
        sub(/^identifier:[[:space:]]+/, "", bundle_id)
      }
      END {
        flush_record()
      }
    '
  )

  append_unique_path_if_needed "$(standalone_extension_path_for_key "$key")"
  while IFS= read -r registered_path; do
    append_unique_path_if_needed "$registered_path"
  done < <(
    /usr/bin/find "${HOME}/Library/Developer/Xcode/DerivedData" \
      \( -path "*/Build/Products/${BUILD_CONFIGURATION}/${extension_name}" -o -path "*/Index.noindex/Build/Products/${BUILD_CONFIGURATION}/${extension_name}" \) \
      -type d \
      -print 2>/dev/null
  )
}
# 清理同 Bundle ID 的旧注册记录，避免 Finder 发现阶段跳过当前扩展。
cleanup_stale_registration_records() {
  local key="$1"
  local app_path="$2"
  local extension_path="$3"
  local extension_id="${FEATURE_EXTENSION_ID[$key]}"
  local lsregister=""
  local registered_path=""

  lsregister="$(lsregister_path)"
  collect_registered_paths_for_feature "$key"

  note_echo "清理旧扩展注册记录：${extension_id}"
  for registered_path in "${REGISTERED_PATHS[@]}"; do
    [[ -z "$registered_path" ]] && continue
    if [[ "$registered_path" == "$app_path" || "$registered_path" == "$extension_path" ]]; then
      continue
    fi

    gray_echo "移除旧 LaunchServices 记录：${registered_path}"
    "$lsregister" -u "$registered_path" 2>&1 | jobs_manager_log_stream || true

    if [[ -e "$registered_path" ]]; then
      /usr/bin/pluginkit -r "$registered_path" 2>&1 | jobs_manager_log_stream || true
    fi
  done
}
# 先停止旧扩展进程，避免 Finder 持有旧构建产物。
stop_feature_processes() {
  local key="$1"
  local app_name="${FEATURE_APP_NAME[$key]}"
  local extension_process_name="${FEATURE_EXTENSION_NAME[$key]%.appex}"

  /usr/bin/pkill -x "$app_name" 2>/dev/null || true
  /usr/bin/pkill -f "${extension_process_name}.appex/Contents/MacOS/${extension_process_name}" 2>/dev/null || true
}
# 注册宿主 App 到 LaunchServices。
register_app_with_launchservices() {
  local app_path="$1"
  local lsregister=""
  local register_status=0

  lsregister="$(lsregister_path)"
  note_echo "注册宿主 App 到 LaunchServices：${app_path}"
  "$lsregister" -f "$app_path" 2>&1 | jobs_manager_log_stream
  register_status=${pipestatus[1]}
  if (( register_status != 0 )); then
    error_echo "LaunchServices 注册失败：${app_path}"
    return "$register_status"
  fi

  return 0
}
# 后台初始化扩展；单文件授权、模拟器与代理配置宿主使用显式初始化参数。
open_host_for_extension_registration() {
  local key="$1"
  local app_path="$2"
  local open_arguments=(-gj "$app_path")

  if [[ "$key" == command-shortcut-create || "$key" == file-create || "$key" == file-hash || "$key" == mermaid-export || "$key" == open-readme || "$key" == project-website || "$key" == git-init || "$key" == github-create || "$key" == github-init-push || "$key" == git-filter || "$key" == file-visibility || "$key" == permanent-delete || "$key" == send-to || "$key" == disk-space-info || "$key" == environment-update ]]; then
    open_arguments+=(--args --initialize-finder-extension)
  fi
  if [[ "$key" == "run-authorize" || "$key" == "run-revoke" || "$key" == "ipa-resign" || "$key" == "hidden-files-toggle" || "$key" == "ios-tools" || "$key" == "ios-simulator-create" || "$key" == "android-simulator-create" || "$key" == "android-simulator-repair" || "$key" == "harmony-simulator-create" || "$key" == "harmony-simulator-repair" || "$key" == "git-proxy-configure" ]]; then
    open_arguments+=(--args --initialize-finder-extension)
  fi
  /usr/bin/open "${open_arguments[@]}"
}
# 注册并启用构建产物中的 Finder Sync Extension。
register_and_enable_feature() {
  local key="$1"
  local app_path=""
  local extension_path=""
  local extension_id="${FEATURE_EXTENSION_ID[$key]}"
  local registration_status=0 wait_status=0

  app_path="$(app_path_for_key "$key")"
  extension_path="$(extension_path_for_key "$key")"

  if [[ ! -d "$app_path" ]]; then
    error_echo "未找到构建后的 App：${app_path}"
    return 1
  fi

  if [[ ! -d "$extension_path" ]]; then
    error_echo "未找到构建后的 Finder Sync Extension：${extension_path}"
    return 1
  fi

  stop_feature_processes "$key" || registration_status=$?
  case "$registration_status" in 129|130|143) return "$registration_status" ;; esac
  registration_status=0
  cleanup_stale_registration_records "$key" "$app_path" "$extension_path" || registration_status=$?
  case "$registration_status" in 129|130|143) return "$registration_status" ;; esac
  register_app_with_launchservices "$app_path" || return $?

  note_echo "清除当前扩展旧登记：${extension_path}"
  /usr/bin/pluginkit -r "$extension_path" 2>&1 | jobs_manager_log_stream
  registration_status=${pipestatus[1]}
  case "$registration_status" in 129|130|143) return "$registration_status" ;; esac

  note_echo "注册扩展：${extension_id}"
  /usr/bin/pluginkit -a "$extension_path" 2>&1 | jobs_manager_log_stream
  registration_status=${pipestatus[1]}
  if (( registration_status != 0 )); then
    error_echo "pluginkit 注册失败：${extension_path}"
    return "$registration_status"
  fi

  note_echo "启用扩展：${extension_id}"
  /usr/bin/pluginkit -e use -i "$extension_id" 2>&1 | jobs_manager_log_stream
  registration_status=${pipestatus[1]}
  if (( registration_status != 0 )); then
    error_echo "pluginkit 启用失败：${extension_id}"
    return "$registration_status"
  fi

  wait_status=0
  wait_until_extension_enabled "$extension_id" "$extension_path" || wait_status=$?
  case "$wait_status" in 129|130|143) return "$wait_status" ;; esac
  if (( wait_status == 0 )); then
    if [[ "$key" == flutter-tools ]]; then
      /bin/zsh "$(jobs_layout_file "$(feature_package_directory JobsFlutterTools)/Scripts/Tools/RetireLegacyFlutterMenus.zsh")" || return $?
    fi
    success_echo "扩展已启用：${FEATURE_TITLE[$key]}"
    return 0
  fi

  warn_echo "扩展尚未进入启用状态，尝试后台启动宿主 App 完成自注册。"
  open_host_for_extension_registration "$key" "$app_path" 2>&1 | jobs_manager_log_stream
  registration_status=${pipestatus[1]}
  case "$registration_status" in 129|130|143) return "$registration_status" ;; esac
  /bin/sleep 2 || return $?
  if [[ "$key" == file-create ]]; then
    # 首次发现可能未落入 PlugInKit；仅重发启用不会补回缺失的登记。
    note_echo "重新登记新建文件扩展，再核验当前精确路径：${extension_path}"
    /usr/bin/pluginkit -a "$extension_path" 2>&1 | jobs_manager_log_stream
    registration_status=${pipestatus[1]}
    if (( registration_status != 0 )); then
      error_echo '新建文件扩展重新登记失败，已停止。'
      return "$registration_status"
    fi
  fi
  /usr/bin/pluginkit -e use -i "$extension_id" 2>&1 | jobs_manager_log_stream
  registration_status=${pipestatus[1]}
  case "$registration_status" in 129|130|143) return "$registration_status" ;; esac

  wait_status=0
  wait_until_extension_enabled "$extension_id" "$extension_path" || wait_status=$?
  case "$wait_status" in 129|130|143) return "$wait_status" ;; esac
  if (( wait_status == 0 )); then
    if [[ "$key" == flutter-tools ]]; then
      /bin/zsh "$(jobs_layout_file "$(feature_package_directory JobsFlutterTools)/Scripts/Tools/RetireLegacyFlutterMenus.zsh")" || return $?
    fi
    success_echo "扩展已启用：${FEATURE_TITLE[$key]}"
    return 0
  fi

  error_echo "扩展启用超时：${FEATURE_TITLE[$key]}"
  return 1
}
# 解析管理参数；非交互只接受明确的操作和非空功能清单。
parse_management_options() {
  local explicit_action=0
  local install_location="$JOBS_FINDER_INSTALL_LOCATION" cleanup_build_products="$JOBS_FINDER_CLEANUP_BUILD_PRODUCTS"
  while (( $# > 0 )); do
    case "$1" in
      --action|--scope|--features|--install-location|--stop-request-file)
        (( $# >= 2 )) && [[ -n "$2" ]] || { print -u2 -- "参数缺少非空值：$1"; return 2; }
        case "$1" in
          --action) MANAGEMENT_ACTION="$2"; explicit_action=1 ;;
          --scope) FEATURE_SCOPE="$2" ;;
          --features) CLI_FEATURES="$2" ;;
          --install-location) install_location="$2" ;;
          --stop-request-file) JOBS_FINDER_STOP_REQUEST_FILE="$2" ;;
        esac
        shift 2
        ;;
      --non-interactive) MANAGER_NON_INTERACTIVE=1; shift ;;
      --cleanup-build-products) cleanup_build_products=1; shift ;;
      --gui-session) MANAGER_GUI_SESSION=1; shift ;;
      *) print -u2 -- "未知参数：$1"; return 2 ;;
    esac
  done
  # 仅面板首开默认勾选；后台请求及显式环境选择保持原值。
  if (( ! MANAGER_NON_INTERACTIVE )); then
    [[ -n "$install_location" ]] || install_location=applications
    if [[ -z "$cleanup_build_products" && "$install_location" == applications && "$MANAGEMENT_ACTION" == install ]]; then
      cleanup_build_products=1
    fi
  fi
  JOBS_FINDER_INSTALL_LOCATION="${install_location:-build}"
  JOBS_FINDER_CLEANUP_BUILD_PRODUCTS="${cleanup_build_products:-0}"
  [[ "$MANAGEMENT_ACTION" == install || "$MANAGEMENT_ACTION" == uninstall || "$MANAGEMENT_ACTION" == cleanup ]] || return 2
  [[ "$JOBS_FINDER_INSTALL_LOCATION" == build || "$JOBS_FINDER_INSTALL_LOCATION" == applications ]] || { print -u2 '安装位置只能是 build 或 applications。'; return 2; }
  [[ "$JOBS_FINDER_CLEANUP_BUILD_PRODUCTS" == 0 || "$JOBS_FINDER_CLEANUP_BUILD_PRODUCTS" == 1 ]] || { print -u2 '构建产物清理开关必须是 0 或 1。'; return 2; }
  [[ "$MANAGEMENT_ACTION" != cleanup || "$JOBS_FINDER_INSTALL_LOCATION" == applications ]] || { print -u2 '构建目录模式不能独立清理正在使用的产物。'; return 2; }
  if [[ -n "$JOBS_FINDER_STOP_REQUEST_FILE" ]]; then
    [[ "$MANAGEMENT_ACTION" == install && "$JOBS_FINDER_STOP_REQUEST_FILE" == /* && ! -L "$JOBS_FINDER_STOP_REQUEST_FILE" ]] || return 2
  fi
  if (( JOBS_FINDER_CLEANUP_BUILD_PRODUCTS )) && [[ "$MANAGEMENT_ACTION" != install || "$JOBS_FINDER_INSTALL_LOCATION" != applications ]]; then
    print -u2 '仅安装到应用程序时，才可选择安装成功后清理构建产物。'
    return 2
  fi
  export JOBS_FINDER_INSTALL_LOCATION JOBS_FINDER_CLEANUP_BUILD_PRODUCTS JOBS_FINDER_STOP_REQUEST_FILE
  if (( MANAGER_NON_INTERACTIVE )); then
    (( explicit_action )) && [[ -n "$CLI_FEATURES" ]] || { print -u2 '非交互管理必须指定 --action 和 --features。'; return 2; }
  elif [[ -n "$CLI_FEATURES" ]]; then
    print -u2 '交互模式请用 --scope 限定面板；--features 仅用于明确授权的非交互编排。'
    return 2
  fi
  local identifier=""
  FEATURE_SCOPE="$(expand_frontend_feature_tokens "$FEATURE_SCOPE" selection)" || { print -u2 '选择范围格式无效。'; return 2; }
  for identifier in ${(s:,:)FEATURE_SCOPE}; do
    (( ${SELECTABLE_FUNCTION_IDS[(Ie)$identifier]} )) || { print -u2 -- "未知范围：$identifier"; return 2; }
  done
  [[ -z "$CLI_FEATURES" ]] || validate_feature_scope "$CLI_FEATURES"
}
# 严格限制面板返回值；不能从单功能入口越过其声明范围。
validate_feature_scope() {
  local identifier="" normalized="" scope_ids=(${(s:,:)FEATURE_SCOPE})
  [[ -n "$1" ]] || return 1
  normalized="$(expand_frontend_feature_tokens "$1" selection)" || return 1
  for identifier in ${(s:,:)normalized}; do
    (( ${SELECTABLE_FUNCTION_IDS[(Ie)$identifier]} )) || { print -u2 -- "未知功能：$identifier"; return 1; }
    if [[ -n "$FEATURE_SCOPE" ]] && (( ! ${scope_ids[(Ie)$identifier]} )); then
      print -u2 -- "功能超出当前管理范围：$identifier"
      return 1
    fi
  done
}
# 返回分组配置路径；所有写入都只作用于当前分组。
configuration_path_for_key() {
  case "$1" in
    flutter-tools) print -r -- "$FLUTTER_FEATURE_CONFIG_PATH" ;;
    frontend-tools) print -r -- "$FRONTEND_FEATURE_CONFIG_PATH" ;;
    language-tools) print -r -- "$LANGUAGE_FEATURE_CONFIG_PATH" ;;
    terminal_opener) print -r -- "$TERMINAL_FEATURE_CONFIG_PATH" ;;
    project-tools) print -r -- "$PROJECT_FEATURE_CONFIG_PATH" ;;
    desktop-tools) print -r -- "$DESKTOP_FEATURE_CONFIG_PATH" ;;
    ios-tools) print -r -- "$IOS_FEATURE_CONFIG_PATH" ;;
  esac
}
# 损坏的配置不能作为全选或旧默认值处理，防止意外重新启用其它菜单。
validate_group_configuration() {
  local key="$1" value="$2" identifier="" allowed=() seen=()
  [[ -n "$value" ]] || return 0
  [[ "$value" != ,* && "$value" != *, && "$value" != *,,* ]] || return 1
  case "$key" in
    language-tools) allowed=("${LANGUAGE_FUNCTION_IDS[@]}") ;;
    flutter-tools) allowed=("${FLUTTER_ACTION_IDS[@]}") ;;
    frontend-tools) expand_frontend_feature_tokens "$value" configuration >/dev/null; return $? ;;
    terminal_opener) allowed=(open file-content file-merge file-split pod-install flutter-pub-get clean-build-artifacts codegraph-bootstrap git-empty-commit-push) ;;
    ios-tools) allowed=("${IOS_FUNCTION_IDS[@]}") ;;
    project-tools|desktop-tools)
      for identifier in "${SELECTABLE_FUNCTION_IDS[@]}"; do
        [[ "${SELECTABLE_FUNCTION_PROJECT_KEY[$identifier]}" != "$key" ]] || allowed+=("$identifier")
      done
      [[ "$key" != project-tools ]] || allowed+=(git-sourcetree)
      ;;
    *) return 1 ;;
  esac
  for identifier in ${(s:,:)value}; do
    [[ "$key" != ios-tools || "$identifier" != ios-clean-cache ]] || identifier=ios-clean-build-artifacts
    (( ${allowed[(Ie)$identifier]} && ! ${seen[(Ie)$identifier]} )) || return 1
    seen+=("$identifier")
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
# 读取安装前的实际开关；Terminal 的旧安装从当前启用产物 Info 中恢复默认值。
read_group_configuration() {
  local key="$1" config_path="$(configuration_path_for_key "$1")"
  local registered_path="" value="" values=() metadata=""
  typeset -U values
  if [[ -e "$config_path" || -L "$config_path" ]]; then
    [[ -f "$config_path" && ! -L "$config_path" && ! -L "${config_path:h}" && -r "$config_path" ]] || return 1
    (( $(/usr/bin/wc -c < "$config_path") <= 8192 )) || return 1
    value="$(/bin/cat "$config_path")" || return 1
    if [[ "$key" == frontend-tools ]]; then
      expand_frontend_feature_tokens "$value" configuration || { print -u2 -- "功能配置损坏，已停止：$config_path"; return 1; }
      return 0
    fi
    validate_group_configuration "$key" "$value" || { print -u2 -- "功能配置损坏，已停止：$config_path"; return 1; }
    if [[ "$key" == flutter-tools ]]; then
      jobs_flutter_doctor_selection "$config_path" "$value"
      return $?
    fi
    print -nr -- "$value"
    return 0
  fi
  [[ "$key" != frontend-tools && "$key" != language-tools ]] || return 0
  metadata="$(/usr/bin/pluginkit -m -i "${FEATURE_EXTENSION_ID[$key]}" -A -D -vv 2>/dev/null)" || return 1
  if [[ "$key" == flutter-tools ]]; then
    if print -r -- "$metadata" | /usr/bin/awk '/^\+/ {found=1} END {exit !found}'; then
      print -nr -- "${(j:,:)FLUTTER_ACTION_IDS}"
    fi
    return 0
  fi
  while IFS= read -r registered_path; do
    [[ -n "$registered_path" ]] || continue
    registered_path="${registered_path%/Contents/PlugIns/${FEATURE_EXTENSION_NAME[$key]}}"
    [[ "${registered_path:t}" == JobsTerminalOpener.app && -d "$registered_path" && ! -L "$registered_path" ]] || return 1
    [[ -r "$registered_path/Contents/Info.plist" ]] || return 1
    /usr/libexec/PlistBuddy -c Print "$registered_path/Contents/Info.plist" >/dev/null 2>&1 || return 1
    value="$(/usr/libexec/PlistBuddy -c 'Print :JobsTerminalEnabledFeatures' "$registered_path/Contents/Info.plist" 2>/dev/null)" || value='open,pod-install,flutter-pub-get,clean-build-artifacts,codegraph-bootstrap,git-empty-commit-push'
    validate_group_configuration "$key" "$value" || return 1
    values+=(${(s:,:)value})
  done < <(print -r -- "$metadata" | /usr/bin/awk '/^[+!-]/ {enabled=($1=="+")} /Path = / && enabled {sub(/^.*Path = /, ""); print}')
  print -nr -- "${(j:,:)values}"
}
# 原子保存功能开关，失败时保留原文件，不删除或重写签名后的 App 资源。
write_group_configuration() {
  local config_path="$1" value="$2" temporary="" directory="${1:h}"
  [[ ! -L "$config_path" && ! -L "$directory" ]] || return 1
  /bin/mkdir -p "$directory" || return 1
  temporary="$(/usr/bin/mktemp "$directory/.features.XXXXXXXX")" || return 1
  if ! print -nr -- "$value" > "$temporary" || ! /bin/chmod 600 "$temporary" ||
     { [[ "$config_path" == "$FLUTTER_FEATURE_CONFIG_PATH" ]] && ! /usr/bin/xattr -w com.jobs.flutter.platform-doctors 1 "$temporary"; } ||
     ! /bin/mv -f "$temporary" "$config_path"; then
    /bin/rm -f "$temporary"
    return 1
  fi
}
# 只减去所选动作，保留未选动作和旧 Terminal 兼容项。
plan_group_feature_removal() {
  local key="$1" configured="" requested="" identifier="" remaining=() removed=()
  configured="$(read_group_configuration "$key")" || return 1
  case "$key" in
    flutter-tools) requested="$FLUTTER_TOOLS_ENABLED_FEATURES" ;;
    frontend-tools) requested="$FRONTEND_TOOLS_ENABLED_FEATURES" ;;
    language-tools) requested="$LANGUAGE_TOOLS_ENABLED_FEATURES" ;;
    terminal_opener) requested="$TERMINAL_OPENER_ENABLED_FEATURES" ;;
  esac
  removed=(${(s:,:)requested})
  if [[ "$key" == terminal_opener ]]; then
    (( ${SELECTED_FUNCTION_IDS[(Ie)pod_install]} == 0 )) || removed+=(pod-install)
    (( ${SELECTED_FUNCTION_IDS[(Ie)flutter-pub-get]} == 0 )) || removed+=(flutter-pub-get)
    (( ${SELECTED_FUNCTION_IDS[(Ie)git_empty_commit_push]} == 0 )) || removed+=(git-empty-commit-push)
  fi
  for identifier in ${(s:,:)configured}; do
    (( ${removed[(Ie)$identifier]} )) || remaining+=("$identifier")
  done
  REMAINING_CONFIG_FEATURES="${(j:,:)remaining}"
  note_echo "${FEATURE_TITLE[$key]} 保留动作：${REMAINING_CONFIG_FEATURES:-无}"
}
# 只有明确配置证明叶子已关闭时才判为无需卸载；缺失配置仍沿用旧版兼容流程。
plan_selected_uninstall_features() {
  local key="$1" config_path="$(configuration_path_for_key "$1")" configured="" identifier="" action="" entry="" active_count=0 other_result=0
  local enabled=()
  [[ -n "$config_path" && ( -e "$config_path" || -L "$config_path" ) ]] || return 0
  if [[ "$key" == project-tools || "$key" == desktop-tools ]]; then
    another_location_is_active "$key" || other_result=$?
    (( other_result != 0 )) || return 0
    (( other_result == 1 )) || return "$other_result"
  fi
  configured="$(read_group_configuration "$key")" || return 1
  for entry in ${(s:,:)configured}; do
    [[ "$key" != ios-tools || "$entry" != ios-clean-cache ]] || entry=ios-clean-build-artifacts
    enabled+=("$entry")
  done
  for identifier in "${SELECTED_FUNCTION_IDS[@]}"; do
    [[ "${SELECTABLE_FUNCTION_PROJECT_KEY[$identifier]}" == "$key" ]] || continue
    action="$identifier"
    case "$key" in
      flutter-tools) action="${SELECTABLE_FUNCTION_FLUTTER_ACTION[$identifier]}" ;;
      terminal_opener) action="${SELECTABLE_FUNCTION_TERMINAL_ACTION[$identifier]}" ;;
      ios-tools) [[ "$identifier" != pod_install ]] || action=ios-pod-install ;;
    esac
    [[ -n "$action" ]] || return 1
    if (( ${enabled[(Ie)$action]} )); then
      (( active_count += 1 ))
    else
      UNINSTALL_ABSENT_FUNCTION_IDS+=("$identifier")
    fi
  done
  if (( active_count == 0 )); then
    UNINSTALL_OUTCOME=not-installed
    return 3
  fi
  return 0
}
# 一个公开管理入口包含安装和卸载两分支，独立工程仍可整体拷走使用。
run_independent_uninstall() {
  local key="$1" name=ManageExtension.zsh
  [[ "$key" != frontend-tools ]] || name=ManageFrontendTools.zsh
  [[ "$key" != language-tools ]] || name=ManageLanguageTools.zsh
  local entries=("$(jobs_layout_file "$(feature_package_directory "${FEATURE_PROJECT_DIR[$key]}")/Scripts/$name")"(N))
  (( ${#entries} == 1 )) || { error_echo "无法确定唯一的功能管理入口：$key"; return 1; }
  local arguments=(--action uninstall --non-interactive --skip-finder-restart --install-location "$JOBS_FINDER_INSTALL_LOCATION")
  [[ "$key" != ios-tools ]] || arguments+=(--features "$IOS_TOOLS_ENABLED_FEATURES")
  JOBS_FINDER_BUILT_APP_PATH="$(built_app_path_for_key "$key")" JOBS_SKIP_FINDER_RESTART=1 /bin/zsh "${entries[1]}" "${arguments[@]}" 2>&1 | jobs_manager_log_stream
  return ${pipestatus[1]}
}
# 与安装共用叶 ID 和安装单元映射；共享扩展只关闭勾选动作。
uninstall_feature() {
  local key="$1" identifier="" features=()
  local location_result=0
  UNINSTALL_OUTCOME=""
  UNINSTALL_ABSENT_FUNCTION_IDS=()
  selected_location_has_app "$key" || location_result=$?
  if (( location_result == 1 )); then
    UNINSTALL_OUTCOME=not-installed
    return 3
  fi
  (( location_result == 0 )) || return "$location_result"
  # 聚合安装器自行保护其它位置；根层只统一识别当前位置是否存在。
  if [[ "$key" != project-tools && "$key" != desktop-tools ]]; then
    local active_result=0
    another_location_is_active "$key" || active_result=$?
    if (( active_result == 0 )); then
      if [[ "$key" == frontend-tools || "$key" == language-tools ]]; then
        UNINSTALL_OUTCOME=not-installed
        note_echo "${FEATURE_TITLE[$key]} 正在其它位置启用；本次未更改共享菜单。"
        return 3
      fi
      run_independent_uninstall "$key"
      return $?
    fi
    (( active_result == 1 )) || return "$active_result"
  fi
  plan_selected_uninstall_features "$key" || return $?
  if [[ "$key" == project-tools || "$key" == desktop-tools ]]; then
    for identifier in "${SELECTED_FUNCTION_IDS[@]}"; do
      [[ "${SELECTABLE_FUNCTION_PROJECT_KEY[$identifier]}" == "$key" ]] || continue
      (( ! ${UNINSTALL_ABSENT_FUNCTION_IDS[(Ie)$identifier]} )) || continue
      features+=("$identifier")
    done
    if [[ "$key" == project-tools ]]; then
      JOBS_SKIP_FINDER_RESTART=1 /bin/zsh "$(jobs_layout_file "$(feature_package_directory JobsProjectTools)/Scripts/ManageProjectTools.zsh")" uninstall "${features[@]}" --install-location "$JOBS_FINDER_INSTALL_LOCATION" 2>&1 | jobs_manager_log_stream
      return ${pipestatus[1]}
    else
      JOBS_SKIP_FINDER_RESTART=1 /bin/zsh "$(jobs_layout_file "$(feature_package_directory JobsDesktopTools)/Scripts/ManageDesktopTools.zsh")" uninstall "${features[@]}" --non-interactive --skip-finder-restart --install-location "$JOBS_FINDER_INSTALL_LOCATION" 2>&1 | jobs_manager_log_stream
      return ${pipestatus[1]}
    fi
  fi
  if [[ "$key" == flutter-tools || "$key" == terminal_opener || "$key" == frontend-tools || "$key" == language-tools ]]; then
    plan_group_feature_removal "$key" || return 1
    if [[ -n "$REMAINING_CONFIG_FEATURES" ]]; then
      if [[ "$key" == frontend-tools ]] && ! frontend_installed_provider_supports_leaves; then
        # 旧宿主无法读取准确动作 ID。先替换为兼容宿主，再发布变更。
        local FRONTEND_FEATURES_REPLACEMENT="$REMAINING_CONFIG_FEATURES"
        ensure_feature_projects_exist "$key" && install_feature "$key"
        return $?
      fi
      write_group_configuration "$(configuration_path_for_key "$key")" "$REMAINING_CONFIG_FEATURES"
      return $?
    fi
  fi
  run_independent_uninstall "$key" || return $?
  if [[ "$key" == terminal_opener ]]; then
    write_group_configuration "$TERMINAL_FEATURE_CONFIG_PATH" '' || return 1
  fi
  return 0
}
# 版本 2 可读取子项配置，并可在旧排序扩展旁独立提供菜单。
frontend_installed_provider_supports_leaves() {
  local info="$(extension_path_for_key frontend-tools)/Contents/Info.plist"
  [[ "$(/usr/bin/plutil -extract JobsOrderedFinderMenuVersion raw -expect integer "$info" 2>/dev/null)" == 2 ]]
}
# 独立包与总管理器共用子项状态，防止并行选区覆盖。
with_frontend_configuration_lock() {
  local task="$1" key="$2" descriptor="" library_lock_dir=""
  [[ "$key" == frontend-tools || "$key" == language-tools ]] || { "$task" "$key"; return $?; }
  local config_path="$(configuration_path_for_key "$key")"
  library_lock_dir="${config_path:h}"
  [[ -n "$config_path" && ! -L "$library_lock_dir" ]] || return 1
  /bin/mkdir -p "$library_lock_dir" || return $?
  local lock="$library_lock_dir/.${key}.lock"
  [[ ! -L "$lock" ]] || return 1
  (umask 077; : >> "$lock") || return $?
  zmodload zsh/system || return $?
  zsystem flock -t 0 -f descriptor "$lock" || { error_echo "${FEATURE_TITLE[$key]} 正在由另一个管理进程处理。"; return 1; }
  {
    if [[ "$key" == language-tools ]]; then
      JOBS_LANGUAGE_CONFIG_LOCK_HELD=1 "$task" "$key"
    else
      JOBS_FRONTEND_CONFIG_LOCK_HELD=1 "$task" "$key"
    fi
  } always {
    zsystem flock -u "$descriptor"
  }
}
# 汇总到实际菜单功能；某一安装单元失败时继续汇报其它已选功能的结果。
uninstall_selected_features() {
  local key="" operation_result=0 identifier="" selected_leaf_count=0 blocked=0
  FINAL_EXIT_STATUS=0
  NOT_INSTALLED_FEATURES=()
  UNINSTALL_SUCCEEDED_KEYS=()
  UNINSTALL_FAILED_KEYS=()
  UNINSTALL_NOT_INSTALLED_KEYS=()
  UNINSTALL_SKIPPED_KEYS=()
  UNINSTALL_SKIPPED_FEATURES=()
  for key in "${SELECTED_KEYS[@]}"; do
    if (( blocked )); then
      UNINSTALL_SKIPPED_KEYS+=("$key")
      for identifier in "${SELECTED_FUNCTION_IDS[@]}"; do
        [[ "${SELECTABLE_FUNCTION_PROJECT_KEY[$identifier]}" == "$key" ]] || continue
        UNINSTALL_SKIPPED_FEATURES+=("${SELECTABLE_FUNCTION_TITLE[$identifier]}")
      done
      emit_project_progress "$key" skipped
      continue
    fi
    selected_leaf_count=0
    for identifier in "${SELECTED_FUNCTION_IDS[@]}"; do
      [[ "${SELECTABLE_FUNCTION_PROJECT_KEY[$identifier]}" != "$key" ]] || (( selected_leaf_count += 1 ))
    done
    note_echo "卸载安装单元：${FEATURE_TITLE[$key]}；本次包含 ${selected_leaf_count} 项菜单；目标：$(app_path_for_key "$key")"
    emit_project_progress "$key" running
    operation_result=0
    UNINSTALL_OUTCOME=""
    UNINSTALL_ABSENT_FUNCTION_IDS=()
    with_frontend_configuration_lock uninstall_feature "$key" || operation_result=$?
    if (( operation_result == 77 )) || [[ -n "$JOBS_FINDER_BLOCKED_FILE" && -s "$JOBS_FINDER_BLOCKED_FILE" ]]; then
      operation_result=77
      blocked=1
    fi
    if (( operation_result == 0 )); then
      UNINSTALL_SUCCEEDED_KEYS+=("$key")
      record_project_install_result "$key" 1
    elif (( operation_result == 3 )) && [[ "$UNINSTALL_OUTCOME" == not-installed ]]; then
      UNINSTALL_NOT_INSTALLED_KEYS+=("$key")
      for identifier in "${SELECTED_FUNCTION_IDS[@]}"; do
        [[ "${SELECTABLE_FUNCTION_PROJECT_KEY[$identifier]}" == "$key" ]] || continue
        NOT_INSTALLED_FEATURES+=("${SELECTABLE_FUNCTION_TITLE[$identifier]}")
        emit_feature_progress "$identifier" not-installed
      done
    else
      UNINSTALL_FAILED_KEYS+=("$key")
      selected_leaf_count=$(( selected_leaf_count - ${#UNINSTALL_ABSENT_FUNCTION_IDS} ))
      error_echo "安装单元卸载失败：${FEATURE_TITLE[$key]}（退出码 ${operation_result}）；关联的 ${selected_leaf_count} 项菜单共同标记失败，请查看此前同一单元的原始错误。"
      record_project_install_result "$key" 0
      FINAL_EXIT_STATUS=1
    fi
    if (( blocked )); then
      FINAL_EXIT_STATUS=77
      print -r -- $'JOBS_MANAGER_BLOCKED\tapp-management\t77'
      warn_echo '需要检查 App 管理授权或所选目录权限；保留已完成和无需卸载的结果，不再卸载后续安装单元。'
    fi
  done
}
# 保存 JobsTerminalOpener 的右键功能选择，供宿主 App 和 Finder 扩展共同读取。
persist_terminal_feature_selection() {
  local key="$1"

  [[ "$key" != "terminal_opener" ]] && return 0
  if ! /bin/mkdir -p "$TERMINAL_FEATURE_CONFIG_DIR"; then
    error_echo "无法创建 Terminal 功能配置目录：${TERMINAL_FEATURE_CONFIG_DIR}"
    return 1
  fi
  if ! print -nr -- "$TERMINAL_OPENER_ENABLED_FEATURES" > "$TERMINAL_FEATURE_CONFIG_PATH"; then
    error_echo "无法保存 Terminal 功能选择：${TERMINAL_FEATURE_CONFIG_PATH}"
    return 1
  fi

  success_echo "Terminal 功能选择已保存，之后可在 JobsTerminalOpener App 内修改。"
  return 0
}
# 已有 iOS 配置损坏时停止，不能把无法识别的旧选择解释为全部关闭。
validate_ios_configuration() {
  [[ -e "$IOS_FEATURE_CONFIG_PATH" || -L "$IOS_FEATURE_CONFIG_PATH" ]] || return 0
  [[ -f "$IOS_FEATURE_CONFIG_PATH" && ! -L "$IOS_FEATURE_CONFIG_PATH" && -r "$IOS_FEATURE_CONFIG_PATH" ]] || return 1
  local value="" identifier=""
  value="$(/bin/cat "$IOS_FEATURE_CONFIG_PATH")" || return 1
  [[ -n "$value" ]] || return 0
  [[ "$value" != ,* && "$value" != *, && "$value" != *,,* ]] || return 1
  for identifier in ${(s:,:)value}; do
    [[ "$identifier" != ios-clean-cache ]] || identifier=ios-clean-build-artifacts
    (( ${IOS_FUNCTION_IDS[(Ie)$identifier]} )) || { error_echo 'iOS 功能配置损坏，已停止。'; return 1; }
  done
}
# 合并已经安装的 iOS 子功能，原子写入用户配置；不改签名后的 App 资源。
persist_ios_feature_selection() {
  local key="$1"
  local existing_value="$IOS_EXISTING_DEFAULT_FEATURES"
  local feature_id=""
  local selected_id=""
  local enabled_features=()
  local temporary_path=""
  typeset -A enabled

  [[ "$key" != "ios-tools" ]] && return 0
  validate_ios_configuration || return 1
  if [[ -f "$IOS_FEATURE_CONFIG_PATH" ]]; then
    existing_value="$(<"$IOS_FEATURE_CONFIG_PATH")"
  fi
  for selected_id in ${(s:,:)existing_value} ${(s:,:)IOS_TOOLS_ENABLED_FEATURES}; do
    [[ "$selected_id" == ios-clean-cache ]] && selected_id=ios-clean-build-artifacts
    (( ${IOS_FUNCTION_IDS[(Ie)$selected_id]} )) && enabled[$selected_id]=1
  done
  for feature_id in "${IOS_FUNCTION_IDS[@]}"; do
    [[ "${enabled[$feature_id]:-0}" == 1 ]] && enabled_features+=("$feature_id")
  done
  if ! /bin/mkdir -p "$IOS_FEATURE_CONFIG_DIR"; then
    error_echo "无法创建 iOS 功能配置目录：${IOS_FEATURE_CONFIG_DIR}"
    return 1
  fi
  temporary_path="$(/usr/bin/mktemp "${IOS_FEATURE_CONFIG_DIR}/.features.XXXXXX")" || return 1
  if ! print -nr -- "${(j:,:)enabled_features}" > "$temporary_path" ||
     ! /bin/mv -f "$temporary_path" "$IOS_FEATURE_CONFIG_PATH"; then
    /bin/rm -f "$temporary_path"
    error_echo "无法保存 iOS 功能选择：${IOS_FEATURE_CONFIG_PATH}"
    return 1
  fi
  success_echo "iOS 辅助功能选择已合并保存：${(j:,:)enabled_features}"
  return 0
}
# 按本次勾选原子替换 Flutter 子菜单开关，取消的旧动作不会被合并回来。
persist_flutter_feature_selection() {
  local key="$1"
  local temporary_path=""

  [[ "$key" != flutter-tools ]] && return 0
  if ! /bin/mkdir -p "$FLUTTER_FEATURE_CONFIG_DIR"; then
    error_echo "无法创建 Flutter 功能配置目录：${FLUTTER_FEATURE_CONFIG_DIR}"
    return 1
  fi
  temporary_path="$(/usr/bin/mktemp "${FLUTTER_FEATURE_CONFIG_DIR}/.flutter-features.XXXXXX")" || return 1
  if ! print -nr -- "$FLUTTER_TOOLS_ENABLED_FEATURES" > "$temporary_path" ||
     ! /usr/bin/xattr -w com.jobs.flutter.platform-doctors 1 "$temporary_path" ||
     ! /bin/mv -f "$temporary_path" "$FLUTTER_FEATURE_CONFIG_PATH"; then
    /bin/rm -f "$temporary_path"
    error_echo "无法保存 Flutter 功能选择：${FLUTTER_FEATURE_CONFIG_PATH}"
    return 1
  fi
  success_echo "Flutter 子菜单选择已保存：${FLUTTER_TOOLS_ENABLED_FEATURES}"
}
# 记录共享配置的原始字节；登记失败时不能把新功能选择留给旧版本。
begin_feature_configuration_transaction() {
  local key="$1"
  FEATURE_CONFIGURATION_PATH=""
  FEATURE_CONFIGURATION_TRANSACTION=""
  case "$key" in
    ios-tools) FEATURE_CONFIGURATION_PATH="$IOS_FEATURE_CONFIG_PATH" ;;
    flutter-tools) FEATURE_CONFIGURATION_PATH="$FLUTTER_FEATURE_CONFIG_PATH" ;;
    frontend-tools) FEATURE_CONFIGURATION_PATH="$FRONTEND_FEATURE_CONFIG_PATH" ;;
    language-tools) FEATURE_CONFIGURATION_PATH="$LANGUAGE_FEATURE_CONFIG_PATH" ;;
    terminal_opener) FEATURE_CONFIGURATION_PATH="$TERMINAL_FEATURE_CONFIG_PATH" ;;
  esac
  [[ -n "$FEATURE_CONFIGURATION_PATH" ]] || return 0
  [[ ! -L "$FEATURE_CONFIGURATION_PATH" && ! -L "${FEATURE_CONFIGURATION_PATH:h}" ]] || return 1
  FEATURE_CONFIGURATION_TRANSACTION="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/JobsFinderConfiguration.XXXXXXXX")" || return 1
  if [[ -e "$FEATURE_CONFIGURATION_PATH" ]]; then
    [[ -f "$FEATURE_CONFIGURATION_PATH" && -r "$FEATURE_CONFIGURATION_PATH" ]] || return 1
    /bin/cp -p "$FEATURE_CONFIGURATION_PATH" "$FEATURE_CONFIGURATION_TRANSACTION/original" || return 1
  fi
}
# 保存本次写入的版本，回滚前比对它以保留其它进程后续产生的配置。
record_feature_configuration_publication() {
  [[ -n "$FEATURE_CONFIGURATION_TRANSACTION" ]] || return 0
  [[ ! -L "$FEATURE_CONFIGURATION_PATH" ]] || return 1
  if [[ -f "$FEATURE_CONFIGURATION_PATH" ]]; then
    /bin/cp -p "$FEATURE_CONFIGURATION_PATH" "$FEATURE_CONFIGURATION_TRANSACTION/published"
  fi
}
# 只恢复仍属于本次安装的配置，快照留在临时目录以便失败诊断。
rollback_feature_configuration() {
  [[ -n "$FEATURE_CONFIGURATION_TRANSACTION" && -f "$FEATURE_CONFIGURATION_TRANSACTION/published" ]] || return 0
  if [[ -L "$FEATURE_CONFIGURATION_PATH" ]] || ! /usr/bin/cmp -s "$FEATURE_CONFIGURATION_PATH" "$FEATURE_CONFIGURATION_TRANSACTION/published"; then
    warn_echo "配置已由其它操作更新，保留当前内容与事务快照：$FEATURE_CONFIGURATION_TRANSACTION"
    return 1
  fi
  if [[ -f "$FEATURE_CONFIGURATION_TRANSACTION/original" ]]; then
    local restored="$(/usr/bin/mktemp "${FEATURE_CONFIGURATION_PATH:h}/.restore-features.XXXXXXXX")" || return 1
    /bin/cp -p "$FEATURE_CONFIGURATION_TRANSACTION/original" "$restored" && /bin/mv -f "$restored" "$FEATURE_CONFIGURATION_PATH"
  else
    /bin/rm -f "$FEATURE_CONFIGURATION_PATH"
  fi
}
# 安装单个 Finder 扩展功能。
install_feature() {
  local key="$1"

  if [[ "$key" == desktop-tools ]]; then
    local selected_id="" desktop_features=()
    for selected_id in "${SELECTED_FUNCTION_IDS[@]}"; do
      [[ "${SELECTABLE_FUNCTION_PROJECT_KEY[$selected_id]}" == desktop-tools ]] && desktop_features+=("$selected_id")
    done
    JOBS_SKIP_FINDER_RESTART=1 /bin/zsh "$(jobs_layout_file "$(feature_package_directory JobsDesktopTools)/Scripts/ManageDesktopTools.zsh")" install "${desktop_features[@]}" --non-interactive --skip-finder-restart --install-location "$JOBS_FINDER_INSTALL_LOCATION" 2>&1 | jobs_manager_log_stream
    return ${pipestatus[1]}
  fi

  if [[ "$key" == project-tools ]]; then
    local selected_id="" project_features=()
    for selected_id in "${SELECTED_FUNCTION_IDS[@]}"; do
      [[ "${SELECTABLE_FUNCTION_PROJECT_KEY[$selected_id]}" == project-tools ]] && project_features+=("$selected_id")
    done
    JOBS_SKIP_FINDER_RESTART=1 /bin/zsh "$(jobs_layout_file "$(feature_package_directory JobsProjectTools)/Scripts/ManageProjectTools.zsh")" install "${project_features[@]}" --install-location "$JOBS_FINDER_INSTALL_LOCATION" 2>&1 | jobs_manager_log_stream
    return ${pipestatus[1]}
  fi

  highlight_echo "============================== ${FEATURE_TITLE[$key]} =============================="
  if [[ "$key" == ios-tools ]]; then
    validate_ios_configuration || return 1
    IOS_EXISTING_DEFAULT_FEATURES=""
    if [[ -n "$IOS_FEATURE_CONFIG_PATH" && ! -e "$IOS_FEATURE_CONFIG_PATH" ]]; then
      local existing_registration=""
      existing_registration="$(/usr/bin/pluginkit -m -i "${FEATURE_EXTENSION_ID[$key]}" -A -D -vv 2>/dev/null)" || return 1
      if print -r -- "$existing_registration" | /usr/bin/awk '/^\+/ {found=1} END {exit !found}'; then
        IOS_EXISTING_DEFAULT_FEATURES="${(j:,:)IOS_FUNCTION_IDS}"
      fi
    fi
  fi
  local previous_features="" added_features=()
  typeset -U added_features
  if [[ "$key" == flutter-tools || "$key" == terminal_opener || "$key" == frontend-tools || "$key" == language-tools ]]; then
    previous_features="$(read_group_configuration "$key")" || return 1
    if [[ "$key" == flutter-tools ]]; then
      added_features=(${(s:,:)previous_features} ${(s:,:)FLUTTER_TOOLS_ENABLED_FEATURES})
      FLUTTER_TOOLS_ENABLED_FEATURES="${(j:,:)added_features}"
    elif [[ "$key" == language-tools ]]; then
      added_features=(${(s:,:)previous_features} ${(s:,:)LANGUAGE_TOOLS_ENABLED_FEATURES})
      LANGUAGE_TOOLS_ENABLED_FEATURES="${(j:,:)added_features}"
    elif [[ "$key" == frontend-tools ]]; then
      if [[ -n "$FRONTEND_FEATURES_REPLACEMENT" ]]; then
        FRONTEND_TOOLS_ENABLED_FEATURES="$FRONTEND_FEATURES_REPLACEMENT"
      else
        added_features=(${(s:,:)previous_features} ${(s:,:)FRONTEND_TOOLS_ENABLED_FEATURES})
        FRONTEND_TOOLS_ENABLED_FEATURES="${(j:,:)added_features}"
      fi
    else
      added_features=(${(s:,:)previous_features} ${(s:,:)TERMINAL_OPENER_ENABLED_FEATURES})
      TERMINAL_OPENER_ENABLED_FEATURES="${(j:,:)added_features}"
    fi
  fi
  build_feature "$key" || return $?
  local FEATURE_CONFIGURATION_PATH="" FEATURE_CONFIGURATION_TRANSACTION=""
  begin_feature_configuration_transaction "$key" || return $?
  deploy_feature_to_applications "$key" || return $?
  local install_result=0
  persist_ios_feature_selection "$key" || install_result=$?
  if [[ "$key" == ios-tools ]]; then
    record_feature_configuration_publication || install_result=1
  fi
  if (( install_result == 0 )); then
    register_and_enable_feature "$key" || install_result=$?
  fi
  if (( install_result == 0 )); then
    persist_flutter_feature_selection "$key" || install_result=$?
    if [[ "$key" == flutter-tools ]]; then
      record_feature_configuration_publication || install_result=1
    fi
  fi
  if (( install_result == 0 )) && [[ "$key" == frontend-tools ]]; then
    if write_group_configuration "$FRONTEND_FEATURE_CONFIG_PATH" "$FRONTEND_TOOLS_ENABLED_FEATURES"; then
      record_feature_configuration_publication || install_result=1
    else
      install_result=$?
    fi
  fi
  if (( install_result == 0 )) && [[ "$key" == language-tools ]]; then
    if write_group_configuration "$LANGUAGE_FEATURE_CONFIG_PATH" "$LANGUAGE_TOOLS_ENABLED_FEATURES"; then
      record_feature_configuration_publication || install_result=1
    else
      install_result=$?
    fi
  fi
  if (( install_result == 0 )); then
    persist_terminal_feature_selection "$key" || install_result=$?
    if [[ "$key" == terminal_opener ]]; then
      record_feature_configuration_publication || install_result=1
    fi
  fi
  if (( install_result != 0 )); then
    rollback_feature_configuration || warn_echo "功能配置恢复未完成：$FEATURE_CONFIGURATION_TRANSACTION"
    (( ! ROOT_DEPLOYMENT_ACTIVE )) || jobs_deployment_rollback
    ROOT_DEPLOYMENT_ACTIVE=0
    return "$install_result"
  fi
  if (( ROOT_DEPLOYMENT_ACTIVE )); then
    jobs_deployment_commit || install_result=$?
    if (( install_result != 0 )); then
      rollback_feature_configuration || warn_echo "功能配置恢复未完成：$FEATURE_CONFIGURATION_TRANSACTION"
      jobs_deployment_rollback
      ROOT_DEPLOYMENT_ACTIVE=0
      return "$install_result"
    fi
  fi
  ROOT_DEPLOYMENT_ACTIVE=0
  if (( JOBS_FINDER_CLEANUP_BUILD_PRODUCTS )); then
    local cleanup_result=0
    jobs_deployment_cleanup_build_products "$(built_app_path_for_key "$key")" "$(derived_data_dir_for_key "$key")" "$(app_bundle_id_for_key "$key")" "${FEATURE_EXTENSION_NAME[$key]}" "${FEATURE_EXTENSION_ID[$key]}" || cleanup_result=$?
    case "$cleanup_result" in 129|130|143) return "$cleanup_result" ;; esac
    if (( cleanup_result != 0 )); then
      warn_echo "${FEATURE_TITLE[$key]} 已安装，但本轮构建产物清理失败；保留已安装 App，请查看清理日志。"
    fi
  fi
  return 0
}
# 用机器可读行同步状态，不把估算时间当成真实百分比。
emit_feature_progress() {
  local identifier="$1" state="$2" message=""
  case "$state" in
    running)
      case "$MANAGEMENT_ACTION" in
        cleanup) message='正在清理构建产物' ;;
        uninstall) message='正在卸载' ;;
        *) message='正在安装 / 更新' ;;
      esac
      ;;
    succeeded) message='成功' ;;
    failed) message='失败，请查看下方日志' ;;
    not-installed) message='所选位置未安装，无需卸载' ;;
    skipped) message='未执行，已停止后续任务' ;;
  esac
  /usr/bin/printf '\nJOBS_MANAGER_EVENT\t%s\t%s\t%s\n' "$identifier" "$state" "$message"
}
# 同一工程的所选叶子共享构建与登记过程，逐叶报告当前单元状态。
emit_project_progress() {
  local key="$1" state="$2" identifier=""
  for identifier in "${SELECTED_FUNCTION_IDS[@]}"; do
    [[ "${SELECTABLE_FUNCTION_PROJECT_KEY[$identifier]}" == "$key" ]] || continue
    emit_feature_progress "$identifier" "$state"
  done
}
# 把一个工程的安装结果展开为用户勾选的右键菜单功能。
record_project_install_result() {
  local key="$1"
  local did_succeed="$2"
  local selected_function_id=""

  for selected_function_id in "${SELECTED_FUNCTION_IDS[@]}"; do
    [[ "${SELECTABLE_FUNCTION_PROJECT_KEY[$selected_function_id]}" != "$key" ]] && continue
    if [[ "$MANAGEMENT_ACTION" == uninstall ]] && (( ${UNINSTALL_ABSENT_FUNCTION_IDS[(Ie)$selected_function_id]} )); then
      NOT_INSTALLED_FEATURES+=("${SELECTABLE_FUNCTION_TITLE[$selected_function_id]}")
      emit_feature_progress "$selected_function_id" not-installed
      continue
    fi
    if [[ "$did_succeed" == "1" ]]; then
      SUCCEEDED_FEATURES+=("${SELECTABLE_FUNCTION_TITLE[$selected_function_id]}")
      emit_feature_progress "$selected_function_id" succeeded
    else
      FAILED_FEATURES+=("${SELECTABLE_FUNCTION_TITLE[$selected_function_id]}")
      emit_feature_progress "$selected_function_id" failed
    fi
  done
}
# 逐个安装用户选择的 Finder 扩展功能。
install_selected_features() {
  local key="" operation_result=0 stopped=0 blocked=0

  FINAL_EXIT_STATUS=0
  PENDING_REGISTRATION_KEYS=()
  PENDING_REGISTRATION_IDENTITIES=()
  INSTALL_CANCELLED_CODE=0
  for key in "${SELECTED_KEYS[@]}"; do
    if (( blocked || stopped )) || manager_stop_requested; then
      if (( ! blocked && ! stopped )); then
        print -r -- $'JOBS_MANAGER_STOPPED\t当前安装单元已完成，停止后续安装。'
        stopped=1
      fi
      emit_project_progress "$key" skipped
      continue
    fi
    emit_project_progress "$key" running
    operation_result=0
    ensure_feature_projects_exist "$key" && with_frontend_configuration_lock install_feature "$key" || operation_result=$?
    case "$operation_result" in
      129|130|143)
        INSTALL_CANCELLED_CODE="$operation_result"
        FINAL_EXIT_STATUS="$operation_result"
        record_project_install_result "$key" 0
        return "$operation_result"
        ;;
    esac
    if (( operation_result == 0 )); then
      queue_project_registration_check "$key" || operation_result=$?
      if (( operation_result != 0 )); then
        record_project_install_result "$key" "0"
        case "$operation_result" in
          129|130|143)
            INSTALL_CANCELLED_CODE="$operation_result"
            FINAL_EXIT_STATUS="$operation_result"
            return "$operation_result"
            ;;
          *) FINAL_EXIT_STATUS=1 ;;
        esac
      fi
    else
      record_project_install_result "$key" "0"
      FINAL_EXIT_STATUS=1
    fi
    if (( operation_result == 77 )) || [[ -n "$JOBS_FINDER_BLOCKED_FILE" && -s "$JOBS_FINDER_BLOCKED_FILE" ]]; then
      blocked=1
      FINAL_EXIT_STATUS=77
      print -r -- $'JOBS_MANAGER_BLOCKED\tapp-management\t77'
      warn_echo '需要 App 管理授权；保留当前结果，不再构建后续安装单元。'
    fi
  done
}
# 文件部署完成后冻结本轮节点，最终刷新和稳定核验前不报告成功。
queue_project_registration_check() {
  local key="$1" selected_app="" identity=""
  selected_app="$(app_path_for_key "$key")" || return $?
  [[ -d "$selected_app" && ! -L "$selected_app" ]] || { error_echo "安装后宿主不存在或为链接：$selected_app"; return 1; }
  identity="$(/usr/bin/stat -f '%d:%i' "$selected_app")" || return $?
  PENDING_REGISTRATION_KEYS+=("$key")
  PENDING_REGISTRATION_IDENTITIES[$key]="$identity"
  note_echo "文件已部署，等待安装后登记核验：${FEATURE_TITLE[$key]}"
}
# 只有联合 App 内已安装的已知模块均采用同一协议时，才启用统一排序。
ordered_menu_providers_ready() {
  local applications="$1" key="" provider="" info="" version="" marker="" enabled="" found=0 legacy=() inactive=()
  for key in "${FEATURE_KEYS[@]}"; do
    provider="$applications/${FEATURE_APP_NAME[$key]}.app"
    [[ -e "$provider" || -L "$provider" ]] || continue
    marker="$(jobs_deployment_ordered_menu_route_marker "${FEATURE_EXTENSION_ID[$key]}")" || return 2
    if [[ -f "$marker" && "$marker" == "${marker:A}" ]]; then
      continue
    fi
    found=1
    info="$provider/Contents/PlugIns/${FEATURE_EXTENSION_NAME[$key]}/Contents/Info.plist"
    version=""
    if [[ "$info" == "${info:A}" && -f "$info" ]]; then
      version="$(/usr/bin/plutil -extract JobsOrderedFinderMenuVersion raw -expect integer "$info" 2>/dev/null)"
    fi
    if [[ "$version" != 1 && ( "$key" != frontend-tools || "$version" != 2 ) ]]; then
      legacy+=("${FEATURE_TITLE[$key]}")
      continue
    fi
    jobs_deployment_validate_app "$provider" "$(app_bundle_id_for_key "$key")" "${FEATURE_EXTENSION_NAME[$key]}" "${FEATURE_EXTENSION_ID[$key]}" || return 2
    enabled="$(jobs_deployment_enabled_extension_paths "${FEATURE_EXTENSION_ID[$key]}")" || return 2
    if [[ "$enabled" != "$provider/Contents/PlugIns/${FEATURE_EXTENSION_NAME[$key]}" ]]; then
      inactive+=("${FEATURE_TITLE[$key]}")
    fi
  done
  if (( ${#legacy} )); then
    warn_echo "固定菜单顺序等待更新已安装模块：${(j:、:)legacy}。"
    return 1
  fi
  if (( ${#inactive} )); then
    warn_echo "固定菜单顺序等待联合 App 的精确登记：${(j:、:)inactive}。"
    return 1
  fi
  (( found ))
}
# 只清理由本轮控制目录创建的暂存目录。
cleanup_ordered_menu_stage() {
  [[ -n "$ORDERED_MENU_STAGE" ]] || return 0
  if [[ "${ORDERED_MENU_STAGE:h}" != "$MANAGER_CONTROL_DIRECTORY" ||
        "${ORDERED_MENU_STAGE:t}" != OrderedMenu.* ||
        ! -d "$ORDERED_MENU_STAGE" || "$ORDERED_MENU_STAGE" != "${ORDERED_MENU_STAGE:A}" ||
        "$(/usr/bin/stat -f '%d:%i' "$ORDERED_MENU_STAGE" 2>/dev/null)" != "$ORDERED_MENU_STAGE_IDENTITY" ]]; then
    error_echo "固定菜单暂存目录已变化，保留现状：$ORDERED_MENU_STAGE"
    return 1
  fi
  /bin/rm -r -- "$ORDERED_MENU_STAGE" || return $?
  ORDERED_MENU_STAGE=""
  ORDERED_MENU_STAGE_IDENTITY=""
}
# 排序扩展与所选功能共用最终登记观察窗口，失败只恢复排序扩展的文件与登记。
finish_ordered_menu_install() {
  local result="$1" selected_app="$JOBS_DEPLOYMENT_TRANSACTION_TARGET" identity="$JOBS_DEPLOYMENT_TARGET_IDENTITY" enabled_paths=""
  if (( ORDERED_MENU_PENDING )); then
    if (( result == 0 )); then
      jobs_deployment_commit || result=$?
      if (( result == 0 )); then
        enabled_paths="$(jobs_deployment_enabled_extension_paths "$ORDERED_MENU_EXTENSION_ID")" || result=$?
        if (( result == 0 )) && [[ "$enabled_paths" != "$selected_app/Contents/PlugIns/$ORDERED_MENU_EXTENSION_NAME" ]]; then
          jobs_deployment_verify_registrations 60 150 2 "$selected_app" "$ORDERED_MENU_APP_ID" "$ORDERED_MENU_EXTENSION_NAME" "$ORDERED_MENU_EXTENSION_ID" "$identity" || result=$?
        fi
      fi
    fi
    if (( result != 0 )); then
      jobs_deployment_rollback || error_echo '固定菜单排序扩展恢复未完成，请检查部署事务日志。'
    else
      success_echo '固定菜单排序扩展的精确路径已登记并通过稳定核验。'
    fi
    ORDERED_MENU_PENDING=0
  fi
  cleanup_ordered_menu_stage || { (( result )) || result=1; }
  return "$result"
}
# 只在源码总管理器安装到联合 App 时构建排序扩展。
prepare_ordered_menu_install() {
  [[ "$JOBS_FINDER_INSTALL_LOCATION" == applications && -z "$FEATURE_SCOPE" ]] || return 0
  (( FINAL_EXIT_STATUS == 0 && ${#PENDING_REGISTRATION_KEYS} > 0 )) || return 0
  manager_stop_requested && return 0
  local package="$(jobs_layout_file "$WORKSPACE_DIR/Scripts/OrderedFinderMenu/PackageOrderedFinderMenu.zsh")" container="" selected_app="" result=0
  if [[ ! -f "$package" || -L "$package" ]]; then
    warn_echo '当前管理入口未附带固定菜单源码，保留现有扩展。'
    return 0
  fi
  load_deployment_support || return $?
  container="$(jobs_deployment_container_path)" || return $?
  ordered_menu_providers_ready "$container/Contents/Applications" || result=$?
  (( result == 0 )) || { (( result == 1 )) && return 0; return "$result"; }
  selected_app="$container/Contents/Applications/$ORDERED_MENU_APP_NAME"
  if jobs_deployment_has_other_enabled "$selected_app" "$ORDERED_MENU_EXTENSION_ID"; then
    error_echo '固定菜单排序扩展已在其它位置启用，保留现有登记。'
    return 1
  else
    result=$?
    (( result == 1 )) || return "$result"
  fi
  note_echo '构建并登记联合 App 的固定菜单排序扩展。'
  ORDERED_MENU_STAGE="$(/usr/bin/mktemp -d "$MANAGER_CONTROL_DIRECTORY/OrderedMenu.XXXXXXXX")" || return $?
  ORDERED_MENU_STAGE_IDENTITY="$(/usr/bin/stat -f '%d:%i' "$ORDERED_MENU_STAGE")" || return $?
  /bin/zsh "$package" "$ORDERED_MENU_STAGE" 2>&1 | jobs_manager_log_stream
  result=${pipestatus[1]}
  if (( result == 0 )); then
    jobs_deployment_install "$ORDERED_MENU_STAGE/$ORDERED_MENU_APP_NAME" "$ORDERED_MENU_APP_ID" "$ORDERED_MENU_EXTENSION_NAME" "$ORDERED_MENU_EXTENSION_ID" || result=$?
  fi
  if (( result == 0 )); then
    ORDERED_MENU_PENDING=1
    # 部署库已取联合 App 锁。重新验证先前检查的模块集合，确保构建期间没有装入旧模块。
    ordered_menu_providers_ready "$container/Contents/Applications" || result=$?
  fi
  if (( result == 0 )); then
    jobs_deployment_retire_transaction_previous_app || result=$?
  fi
  if (( result == 0 )); then
    jobs_deployment_repair_registration "$selected_app" "$ORDERED_MENU_APP_ID" "$ORDERED_MENU_EXTENSION_NAME" "$ORDERED_MENU_EXTENSION_ID" "$JOBS_DEPLOYMENT_TARGET_IDENTITY" || result=$?
  fi
  (( result == 0 )) || finish_ordered_menu_install "$result"
}
# 最后一个正常宿主卸载后才清理排序扩展，其它目录项保全。
remove_unused_ordered_menu() {
  [[ "$JOBS_FINDER_INSTALL_LOCATION" == applications ]] || return 0
  (( FINAL_EXIT_STATUS == 0 )) || return 0
  load_deployment_support || return $?
  local container="" applications="" selected_app="" entry=""
  container="$(jobs_deployment_container_path)" || return $?
  applications="$container/Contents/Applications"
  selected_app="$applications/$ORDERED_MENU_APP_NAME"
  [[ -e "$selected_app" || -L "$selected_app" ]] || return 0
  for entry in "$applications"/*(DN); do
    [[ "$entry" == "$selected_app" ]] || return 0
  done
  jobs_deployment_uninstall "$selected_app" "$ORDERED_MENU_APP_ID" "$ORDERED_MENU_EXTENSION_NAME" "$ORDERED_MENU_EXTENSION_ID" || return $?
  ORDERED_MENU_REMOVED=1
}
# 所有本轮单元共享观察窗口，后验通过后才给面板发送最终成功状态。
finalize_pending_registration_checks() {
  (( ${#PENDING_REGISTRATION_KEYS} )) || return 0
  local key="" selected_app="" code=0
  local -a verification_plan=()
  load_deployment_support || code=$?
  if (( code == 0 )); then
    for key in "${PENDING_REGISTRATION_KEYS[@]}"; do
      selected_app="$(app_path_for_key "$key")" || { code=$?; break; }
      verification_plan+=("$selected_app" "$(app_bundle_id_for_key "$key")" "${FEATURE_EXTENSION_NAME[$key]}" "${FEATURE_EXTENSION_ID[$key]}" "${PENDING_REGISTRATION_IDENTITIES[$key]}")
    done
  fi
  if (( code == 0 )); then
    if (( ORDERED_MENU_PENDING )); then
      verification_plan+=("$JOBS_DEPLOYMENT_TRANSACTION_TARGET" "$ORDERED_MENU_APP_ID" "$ORDERED_MENU_EXTENSION_NAME" "$ORDERED_MENU_EXTENSION_ID" "$JOBS_DEPLOYMENT_TARGET_IDENTITY")
    fi
    jobs_deployment_verify_registrations 60 150 2 "${verification_plan[@]}" || code=$?
  fi
  if (( ORDERED_MENU_PENDING )); then
    finish_ordered_menu_install "$code" || code=$?
  fi
  for key in "${PENDING_REGISTRATION_KEYS[@]}"; do
    if (( code == 0 )); then
      record_project_install_result "$key" 1
    else
      record_project_install_result "$key" 0
    fi
  done
  PENDING_REGISTRATION_KEYS=()
  PENDING_REGISTRATION_IDENTITIES=()
  if (( code != 0 )); then
    case "$code" in
      129|130|143) FINAL_EXIT_STATUS="$code" ;;
      *) (( FINAL_EXIT_STATUS == 77 )) || FINAL_EXIT_STATUS=1 ;;
    esac
  fi
  return "$code"
}
# 停止请求只在安装单元之间读取，不向正在构建或登记的进程发送信号。
manager_stop_requested() {
  [[ -n "$JOBS_FINDER_STOP_REQUEST_FILE" && -f "$JOBS_FINDER_STOP_REQUEST_FILE" && ! -L "$JOBS_FINDER_STOP_REQUEST_FILE" ]]
}
# 独立清理采用原安装单元的准确来源路径，不重新构建或更改功能配置。
cleanup_feature_build_products() {
  local key="$1" built_app="" derived_root=""
  # 取得容器锁以后才报告清理中，卸载尚未结束时保留等待状态。
  emit_project_progress "$key" running
  load_deployment_support || return 1
  if [[ "$key" == project-tools || "$key" == desktop-tools ]]; then
    derived_root="$(feature_package_directory "${FEATURE_PROJECT_DIR[$key]}")/work/DerivedData"
    built_app="$derived_root/Build/Products/$BUILD_CONFIGURATION/${FEATURE_APP_NAME[$key]}.app"
  else
    derived_root="$(derived_data_dir_for_key "$key")"
    built_app="$(built_app_path_for_key "$key")"
  fi
  jobs_deployment_cleanup_existing_build_products "$built_app" "$derived_root" "$(app_bundle_id_for_key "$key")" "${FEATURE_EXTENSION_NAME[$key]}" "${FEATURE_EXTENSION_ID[$key]}"
}
# 清理逐个核验联合 App 签名。卸载会重签同一个容器、刷新登记，须等本单元退出核验。
with_cleanup_gate() {
  local gate="${JOBS_FINDER_CLEANUP_GATE:-}" descriptor=""
  [[ -n "$gate" ]] || { "$@"; return $?; }
  [[ "$gate" == /* && "${gate:t}" == cleanup.lock && "${gate:h:t}" == JobsFinderManager-* &&
     -d "${gate:h}" && -O "${gate:h}" && ! -L "${gate:h}" && -f "$gate" && -O "$gate" && ! -L "$gate" ]] || {
    error_echo '清理与卸载的会话锁无效，保留现有文件。'
    return 1
  }
  zmodload zsh/system || return $?
  if ! zsystem flock -t 0 -f descriptor "$gate"; then
    note_echo '等待当前安装单元完成清理或卸载，随后继续。'
    zsystem flock -f descriptor "$gate" || return $?
  fi
  {
    local -x JOBS_FINDER_CLEANUP_GATE=""
    "$@"
  } always {
    zsystem flock -u "$descriptor"
  }
}
# 按勾选项去重清理，每个结果仍回传叶子状态，失败不更改已安装 App。
cleanup_selected_features() {
  local key=""
  FINAL_EXIT_STATUS=0
  for key in "${SELECTED_KEYS[@]}"; do
    if with_cleanup_gate cleanup_feature_build_products "$key"; then
      record_project_install_result "$key" 1
    else
      record_project_install_result "$key" 0
      FINAL_EXIT_STATUS=1
    fi
  done
}
# 安装成功后统一重启 Finder，刷新右键菜单缓存。
restart_finder_after_install() {
  [[ "$MANAGEMENT_ACTION" != cleanup ]] || return 0
  if (( INSTALL_CANCELLED_CODE )); then
    local cancelled_key=""
    for cancelled_key in "${PENDING_REGISTRATION_KEYS[@]}"; do
      emit_project_progress "$cancelled_key" skipped
    done
    PENDING_REGISTRATION_KEYS=()
    PENDING_REGISTRATION_IDENTITIES=()
    return "$INSTALL_CANCELLED_CODE"
  fi
  if (( ${#SUCCEEDED_FEATURES[@]} == 0 && ${#PENDING_REGISTRATION_KEYS[@]} == 0 && ! ORDERED_MENU_REMOVED )); then
    warn_echo "没有成功处理的功能，跳过 Finder 重启。"
    return 0
  fi

  note_echo "重启 Finder，刷新 Finder Sync 右键菜单缓存。"
  note_echo "重启 PlugInKit Daemon，刷新扩展发现索引。"
  local refresh_result=0
  /usr/bin/pkill -x pkd 2>/dev/null || refresh_result=$?
  case "$refresh_result" in
    129|130|143)
      INSTALL_CANCELLED_CODE="$refresh_result"
      FINAL_EXIT_STATUS="$refresh_result"
      return "$refresh_result"
      ;;
  esac
  /usr/bin/killall Finder 2>&1 | jobs_manager_log_stream
  refresh_result=${pipestatus[1]}
  case "$refresh_result" in
    129|130|143)
      INSTALL_CANCELLED_CODE="$refresh_result"
      FINAL_EXIT_STATUS="$refresh_result"
      return "$refresh_result"
      ;;
  esac
  if [[ "$MANAGEMENT_ACTION" == install ]]; then
    finalize_pending_registration_checks || return $?
  fi
}
# 输出安装结果、日志路径和后续排查提示。
print_done_tips() {
  local feature_name="" key=""

  echo ""
  if [[ "$MANAGEMENT_ACTION" == uninstall ]]; then
    note_echo "卸载按安装单元汇总：成功 ${#UNINSTALL_SUCCEEDED_KEYS}，所选位置未安装 ${#UNINSTALL_NOT_INSTALLED_KEYS}，失败 ${#UNINSTALL_FAILED_KEYS}，未执行 ${#UNINSTALL_SKIPPED_KEYS}；菜单项：成功 ${#SUCCEEDED_FEATURES}，无需卸载 ${#NOT_INSTALLED_FEATURES}，失败 ${#FAILED_FEATURES}，未执行 ${#UNINSTALL_SKIPPED_FEATURES}。"
    for key in "${UNINSTALL_FAILED_KEYS[@]}"; do
      error_echo "失败安装单元：${FEATURE_TITLE[$key]}；目标：$(app_path_for_key "$key")"
    done
    if (( ${#NOT_INSTALLED_FEATURES} > 0 )); then
      note_echo '所选位置未安装，无需卸载（未删除其它位置副本）：'
      for feature_name in "${NOT_INSTALLED_FEATURES[@]}"; do
        gray_echo "- ${feature_name}"
      done
    fi
  fi
  if (( ${#SUCCEEDED_FEATURES[@]} > 0 )); then
    success_echo "${MANAGEMENT_ACTION} 成功："
    for feature_name in "${SUCCEEDED_FEATURES[@]}"; do
      gray_echo "- ${feature_name}"
    done
  fi

  if (( ${#FAILED_FEATURES[@]} > 0 )); then
    error_echo "${MANAGEMENT_ACTION} 失败："
    for feature_name in "${FAILED_FEATURES[@]}"; do
      gray_echo "- ${feature_name}"
    done
    gray_echo "请查看失败安装单元之前的原始错误、退出码及 lsregister / pluginkit 输出；共享单元失败会关联其所选菜单。"
  fi

  gray_echo "日志位置：${LOG_FILE}"
  [[ "$MANAGEMENT_ACTION" != install ]] || gray_echo "如果 Finder 右键菜单仍未出现，请到 系统设置 -> 隐私与安全性 -> 扩展 -> Finder 扩展 中确认开关。"
  return "$FINAL_EXIT_STATUS"
}
# 复用同一面板和解析器；内部编排以明确功能清单代替重复打开窗口。
select_management_features() {
  if (( MANAGER_NON_INTERACTIVE )); then
    parse_feature_selection "$CLI_FEATURES" || return 1
  else
    select_features_with_ui
  fi
}
# 清理本次私有控制文件，不碰用户提交的停止请求或其它会话。
cleanup_manager_control_directory() {
  [[ -n "$MANAGER_CONTROL_DIRECTORY" && -d "$MANAGER_CONTROL_DIRECTORY" && ! -L "$MANAGER_CONTROL_DIRECTORY" ]] || return 0
  [[ "${MANAGER_CONTROL_DIRECTORY:t}" == JobsFinderControl.* && "$JOBS_FINDER_BLOCKED_FILE" == "$MANAGER_CONTROL_DIRECTORY/app-management.blocked" && ! -L "$JOBS_FINDER_BLOCKED_FILE" ]] || return 1
  /bin/rm -f "$JOBS_FINDER_BLOCKED_FILE" || return 1
  /bin/rmdir "$MANAGER_CONTROL_DIRECTORY" 2>/dev/null || true
}
# 仅 worker 执行真实操作，界面进程不再等待选择器返回计划。
run_management_worker() {
  parse_feature_selection "$CLI_FEATURES" || return $?
  print_selected_features
  check_environment || return $?
  init_runtime || return $?
  local ordered_result=0 refresh_result=0
  if [[ "$MANAGEMENT_ACTION" == cleanup ]]; then
    cleanup_selected_features
  elif [[ "$MANAGEMENT_ACTION" == uninstall ]]; then
    uninstall_selected_features
    remove_unused_ordered_menu || ordered_result=$?
  else
    install_selected_features
    prepare_ordered_menu_install || ordered_result=$?
  fi
  if (( ordered_result )); then
    error_echo "固定菜单排序扩展未完成本轮操作（退出码 $ordered_result）。"
    case "$ordered_result" in
      129|130|143) INSTALL_CANCELLED_CODE="$ordered_result"; FINAL_EXIT_STATUS="$ordered_result" ;;
      77) FINAL_EXIT_STATUS=77; print -r -- $'JOBS_MANAGER_BLOCKED\tapp-management\t77' ;;
      *) (( FINAL_EXIT_STATUS == 77 )) || FINAL_EXIT_STATUS=1 ;;
    esac
  fi
  restart_finder_after_install || refresh_result=$?
  if (( ORDERED_MENU_PENDING )); then
    (( refresh_result )) || refresh_result=1
    finish_ordered_menu_install "$refresh_result"
  fi
  local management_result=0
  print_done_tips || management_result=$?
  cleanup_manager_control_directory || true
  return "$management_result"
}
# 公开脚本只启动 App；App 会话持续显示 GUI，后台 worker 才接触扩展。
dispatch_management_mode() {
  if (( MANAGER_NON_INTERACTIVE )); then
    if [[ "$MANAGEMENT_ACTION" == uninstall ]]; then
      with_cleanup_gate run_management_worker
    else
      run_management_worker
    fi
  else
    source "$(jobs_layout_file "$WORKSPACE_DIR/Scripts/FinderManagerGUI.zsh")" || return 1
    jobs_launch_finder_manager_gui "$SCRIPT_PATH" "$FEATURE_SCOPE" "$MANAGEMENT_ACTION" "$MANAGER_GUI_SESSION"
  fi
}
# 编排用途、模式校验与 GUI / worker 分流。
main() {
  show_script_intro_and_wait "$@" # GUI 以面板按钮确认，worker 展示已确认操作的范围。
  dispatch_management_mode # 普通入口打开 App，显式后台调用才执行安装或卸载。
}

main "$@"
