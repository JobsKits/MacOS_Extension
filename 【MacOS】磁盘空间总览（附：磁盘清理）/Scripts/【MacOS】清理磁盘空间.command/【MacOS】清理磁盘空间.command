#!/bin/zsh
# shell: zsh
# 右键独立实现；与终端 clean.command 对称维护，运行时不引用其它脚本。
# 脚本自述：
# - 脚本名称：【MacOS】清理磁盘空间.command
# - 核心用途：可选清理 Xcode 六组、Android 模拟器缓存、鸿蒙模拟器日志，以及开发构建产物、依赖缓存及常规清理项。
# - 影响范围：会删除用户缓存、将开发构建 App 移入废纸篓、备份并注销实体缺失的模拟器、清空终端历史，并短暂重启 Spotlight 与 Dock。
# - 运行提示：先阅读内置自述，按回车继续。Xcode 和 iOS 模拟器可以保持打开。分组选择后按回车确认执行，左方向键返回重选，非空输入跳过。
# - Dart 保护：保留工程 .dart_tool。开发扫描处只在明确输入大写 PUB 时单独列出公共包与哈希。
# - 管理员权限：识别 npm 清理残留。已选开发项含当前用户无法写入的非空 root 目录时，列出范围并另行确认 sudo。
# - 失败诊断：具体系统错误同步打印到终端并写入日志，保留原失败与取消状态。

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

# >>> Jobs list parent confirmation >>>
# 只读确认键；返回码20仅交给实际启动本功能的list父菜单。
jobs_list_confirm_start() {
  emulate -L zsh
  local jobs_list_key='' jobs_list_prefix='' jobs_list_direction=''
  [[ -t 0 ]] || return 130
  print -u2 -n -r -- "$(jobs_prompt_render '按回车继续；← 返回功能菜单；Esc / Ctrl+C 取消：')"
  while true; do
    IFS= read -rsk1 jobs_list_key || return 130
    case "$jobs_list_key" in
      $'\r'|$'\n') print -u2; return 0 ;;
      $'\e')
        jobs_list_prefix=''
        IFS= read -rsk1 -t 0.12 jobs_list_prefix || { print -u2; return 130; }
        case "$jobs_list_prefix" in
          '['|'O')
            jobs_list_direction=''
            IFS= read -rsk1 -t 0.12 jobs_list_direction || { print -u2; return 130; }
            [[ "$jobs_list_direction" != D ]] || { print -u2; return 20; }
            ;;
          *) print -u2; return 130 ;;
        esac
        ;;
      $'\003') print -u2; return 130 ;;
    esac
  done
}
# 独立启动保留原read参数；list来源的返回/取消立即结束子脚本而不执行业务。
jobs_list_intro_read() {
  if [[ "${JOBS_LIST_PARENT_MENU:-}" != list ]]; then
    builtin read "$@"
    return $?
  fi
  local jobs_list_confirm_status=0
  jobs_list_confirm_start || jobs_list_confirm_status=$?
  (( jobs_list_confirm_status == 0 )) || exit "$jobs_list_confirm_status"
}
# <<< Jobs list parent confirmation <<<



# ---------- 基础路径 ----------
# 仅渲染自述：标题和正文使用绿色；非彩色终端输出纯文本。
# 输出当前脚本内的 Homebrew 健康诊断。
# JOBS_INPUT_CHOICE_STYLE_BEGIN
# 等待输入的提示整段红色加粗，保留原读取方式。
jobs_prompt_color_ready() {
  env | LC_ALL=C /usr/bin/grep -iE '^(SOURCETREE|SOURCE_TREE)' >/dev/null && return 1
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

jobs_brew_note() {
  print -u2 -r -- "ℹ $*"
}
# 验证 Homebrew 命令和真实前缀均可用。
jobs_brew_candidate_ok() {
  local candidate="$1" prefix
  [[ -n "$candidate" && -x "$candidate" ]] || return 1
  HOMEBREW_NO_AUTO_UPDATE=1 "$candidate" --version >/dev/null 2>&1 || return 1
  prefix="$("$candidate" --prefix 2>/dev/null)" || return 1
  [[ "$prefix" == /* && -d "$prefix" ]]
}
# 在当前脚本内发现健康 Homebrew，不触发安装或升级。
jobs_brew_find() {
  local candidate
  local -a candidates
  candidates=("${JOBS_HOMEBREW_BIN:-}" "$(command -v brew 2>/dev/null)" /opt/homebrew/bin/brew /usr/local/bin/brew
    "${JOBS_HOMEBREW_INSTALL_PREFIX:-$HOME/.local/homebrew}/bin/brew" "$HOME/.homebrew/bin/brew")
  for candidate in "${candidates[@]}"; do
    if jobs_brew_candidate_ok "$candidate"; then
      print -r -- "$candidate"
      return 0
    fi
  done
  return 1
}
jobs_intro_style() {
  local intro_color=0
  if [ -t 1 ] && jobs_prompt_color_ready; then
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
SCRIPT_DIR=""
SCRIPT_PATH=""
LOG_FILE=""
LAUNCH_SERVICES_REGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
JOBS_CLEAN_APPLICATION_INDEX_CHANGED=0
JOBS_CLEAN_CONFIRMED=0
JOBS_CLEAN_MOVED_BUILD_PRODUCTS=0
JOBS_DISK_CLEAN_LOCK=""
JOBS_DISK_CLEAN_LOCK_ID=""
JOBS_DISK_CLEAN_HOME_ID=""
# ---------- 彩色日志 ----------
# 在当前 Shell 执行命令，诊断同时显示并落盘；不让管道丢失状态或原退出码。
jobs_clean_run_with_diagnostics() {
  emulate -L zsh
  setopt PIPE_FAIL
  local jobs_clean_output_mode="$1"
  shift
  local jobs_clean_output_file="" jobs_clean_command_code=0 jobs_clean_output_code=0
  jobs_clean_output_file="$(/usr/bin/mktemp "${TMPDIR:-/tmp}/JobsCleanCommand.XXXXXXXX")" || return 1
  if [[ "$jobs_clean_output_mode" == stderr ]]; then
    "$@" 2> "$jobs_clean_output_file" || jobs_clean_command_code=$?
    if [[ /dev/fd/2 -ef "$LOG_FILE" ]]; then
      { /bin/cat "$jobs_clean_output_file" && printf '\001'; } | jobs_prompt_format 0 2 >&2 || jobs_clean_output_code=$?
    else
      /bin/cat "$jobs_clean_output_file" | jobs_prompt_tee "$LOG_FILE" >&2 || jobs_clean_output_code=$?
    fi
  else
    "$@" > "$jobs_clean_output_file" 2>&1 || jobs_clean_command_code=$?
    if [[ /dev/fd/1 -ef "$LOG_FILE" ]]; then
      { /bin/cat "$jobs_clean_output_file" && printf '\001'; } | jobs_prompt_format 0 2 || jobs_clean_output_code=$?
    else
      /bin/cat "$jobs_clean_output_file" | jobs_prompt_tee "$LOG_FILE" || jobs_clean_output_code=$?
    fi
  fi
  /bin/rm -f -- "$jobs_clean_output_file"
  (( jobs_clean_command_code == 0 )) || return "$jobs_clean_command_code"
  return "$jobs_clean_output_code"
}
# 普通命令的输出与错误均进入终端和日志。
jobs_clean_run_logged() {
  jobs_clean_run_with_diagnostics all "$@"
}
# 机器输出保持原样，仅将错误显示到 stderr 并写日志。
jobs_clean_run_stderr_logged() {
  jobs_clean_run_with_diagnostics stderr "$@"
}

# 同步记录终端输出和脚本日志。
log() {
  if [[ /dev/fd/1 -ef "$LOG_FILE" ]]; then
    # Xcode 动作已重定向到同一日志，避免追加后又经 stdout 重复写入。
    { echo -e "$1"; printf '\001'; } | jobs_prompt_format 0 2
  else
    echo -e "$1" | jobs_prompt_tee "$LOG_FILE"
  fi
}
# 按当前输出级别记录终端信息，并同步写入脚本日志。
color_echo()     { log "[1;32m$1[0m"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
info_echo()      { log "[1;34mℹ $1[0m"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
success_echo()   { log "[1;32m✔ $1[0m"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
warn_echo()      { log "[1;33m⚠ $1[0m"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
warm_echo()      { log "[1;33m$1[0m"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
note_echo()      { log "[1;35m➤ $1[0m"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
error_echo()     { log "[1;31m✖ $1[0m"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
err_echo()       { log "[1;31m$1[0m"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
debug_echo()     { log "[1;35m🐞 $1[0m"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
highlight_echo() { log "[1;36m🔹 $1[0m"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
gray_echo()      { log "[0;90m$1[0m"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
bold_echo()      { log "[1m$1[0m"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
underline_echo() { log "[4m$1[0m"; }
# ---------- 内置自述 ----------
# 展示 Finder 清理入口的范围和确认方式。
jobs_clean_show_intro() {
  local menu_title="${JOBS_CONTEXT_MENU_TITLE:-}"
  unset JOBS_CONTEXT_MENU_TITLE
  [[ "$menu_title" != *[[:cntrl:]]* ]] || menu_title=""
  cat <<EOFREADME | jobs_intro_style auto
${menu_title:-${${(%):-%x}:t}｜磁盘空间清理}
可选清理  Xcode 设备支持、模拟器、预览、DerivedData、归档和缓存。
          已关机的 Android 模拟器默认临时缓存与鸿蒙模拟器独立日志。
开发工程  构建产物、可重建依赖缓存和 npm 清理残留（回车扫描）。
Dart 保护  保留 .dart_tool。开发扫描时输入大写 PUB 才单独进入公共包及哈希深度清理。
常规清理  清空 zsh 历史和会话历史，执行 brew cleanup（如已安装 Homebrew），删除所选用户缓存。
          将不兼容的构建 App 移入废纸篓，清理失效的 App 和模拟器登记，按需刷新 Spotlight 和 Dock。
分阶段确认范围。缓存直接删除，归档移入废纸篓。需要 sudo 的项目另输大写 YES 才清理。
常规清理日志  ${LOG_FILE:-确认后写入系统临时目录}
EOFREADME
}
# 启动确认只负责进入选择流程，不授权清理。
jobs_clean_confirm_start() {
  emulate -L zsh
  jobs_clean_show_intro
  [[ -t 0 && -t 1 ]] || { print -u2 '需要交互终端，已取消；未扫描或清理。'; return 130; }
  local answer=""
  while true; do
    IFS= builtin read -r "?$(jobs_prompt_render '阅读自述后按回车继续，Ctrl+C 取消：')" answer || return 130
    [[ -z "$answer" ]] && return 0
  done
}
# 长步骤期间键入的内容不能用作下一步的授权或跳过。只处理当前输入终端。
jobs_clean_discard_pending_input() (
  emulate -L zsh
  [[ -t 0 ]] || return 0
  local terminal_mode="" pending="" read_code=0 discarded=0
  terminal_mode="$(/bin/stty -g <&0)" || return 1
  zmodload zsh/system || return 1
  trap '/bin/stty "$terminal_mode" <&0' EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  trap 'exit 129' HUP
  /bin/stty -icanon -echo min 0 time 0 <&0 || return 1
  while (( read_code == 0 )); do
    if sysread -i 0 -t 0 pending; then
      discarded=1
    else
      read_code=$?
    fi
  done
  /bin/stty "$terminal_mode" <&0 || return 1
  trap - EXIT
  (( read_code == 4 || read_code == 5 )) || return 1
  if (( discarded )); then
    print -u2 -r -- $'\n已忽略上一阶段留下的键入内容，请按当前提示作答。'
  fi
  return 0
)
# 先准备提示，再清掉候答前的输入；显示提示后等用户重新作答。
jobs_clean_prepare_line_prompt() {
  local prompt="$1" code=0
  REPLY="$(jobs_prompt_render "$prompt")"
  jobs_clean_discard_pending_input || code=$?
  case "$code" in
    0) return 0 ;;
    129|130|143) return "$code" ;;
  esac
  print -u2 -r -- '无法准备终端输入，已停止清理。'
  return 130
}
# 提醒常规清理范围，并在独立确认后授权常规阶段。
show_script_intro_and_wait() {
  emulate -L zsh
  print -r -- '常规清理涵盖 zsh 历史、所选用户缓存、Homebrew 缓存及失效开发 App 的实体、登记和索引刷新。' | jobs_intro_style body
  print -r -- '常规清理按回车确认；任意非空输入、EOF 或 Ctrl+C 均取消。' | jobs_intro_style body
  [[ -t 0 && -t 1 ]] || { print -u2 '无交互终端，已取消；未执行常规清理。'; return 130; }
  local answer="" REPLY=""
  jobs_clean_prepare_line_prompt '⚠️ 确认执行上述常规清理？[回车确认 / 任意字符后回车取消]：' || return $?
  IFS= builtin read -r "?$REPLY" answer || return 130
  [[ -z "$answer" ]] || { print -r -- '已取消；未执行常规清理。'; return 130; }
  JOBS_CLEAN_CONFIRMED=1
}
# ---------- 命令实现 ----------
# 初始化清理流程需要的 zsh 选项和日志文件。
jobs_clean_prepare_runtime() {
  (( JOBS_CLEAN_CONFIRMED == 1 )) || return 1
  setopt NO_NOMATCH PIPE_FAIL
  [[ -n "${HOME:-}" && "$HOME" == /* && -d "$HOME" && ! -L "$HOME" && "${HOME:A}" != / ]] || { print -u2 '用户目录不可靠，停止清理。'; return 1; }
  JOBS_DISK_CLEAN_HOME_ID="$(/usr/bin/stat -f '%d:%i' "$HOME")" || return 1
  if ! LOG_FILE="$(umask 077; /usr/bin/mktemp "${TMPDIR:-/tmp}/JobsDiskSpaceCleanup.XXXXXXXX")"; then
    LOG_FILE=""
    print -u2 -r -- "无法在临时目录创建本轮日志，未执行常规清理：${TMPDIR:-/tmp}"
    return 1
  fi
  JOBS_DISK_CLEAN_LOCK="${TMPDIR:-/tmp}/JobsDiskSpaceCleanup-${UID}.lock"
  /bin/mkdir -m 700 "$JOBS_DISK_CLEAN_LOCK" 2>/dev/null || { print -u2 '已有清理任务或遗留锁，未执行清理。确认旧任务已结束后再处理日志所示锁。'; print -u2 -r -- "$JOBS_DISK_CLEAN_LOCK"; JOBS_DISK_CLEAN_LOCK=""; return 1; }
  JOBS_DISK_CLEAN_LOCK_ID="$(/usr/bin/stat -f '%d:%i' "$JOBS_DISK_CLEAN_LOCK")" || return 1
  print -r -- "$$" > "$JOBS_DISK_CLEAN_LOCK/pid" || return 1
  print -r -- "日志：$LOG_FILE"
}
# 只回收当前进程创建且身份未变化的锁，不接管或删除其它任务。
jobs_disk_clean_release_lock() {
  [[ -n "$JOBS_DISK_CLEAN_LOCK" && -d "$JOBS_DISK_CLEAN_LOCK" && ! -L "$JOBS_DISK_CLEAN_LOCK" &&
     "$(/usr/bin/stat -f '%d:%i' "$JOBS_DISK_CLEAN_LOCK" 2>/dev/null)" == "$JOBS_DISK_CLEAN_LOCK_ID" &&
     -f "$JOBS_DISK_CLEAN_LOCK/pid" && "$(<"$JOBS_DISK_CLEAN_LOCK/pid")" == "$$" ]] || return 0
  /bin/rm -f -- "$JOBS_DISK_CLEAN_LOCK/pid"
  /bin/rmdir -- "$JOBS_DISK_CLEAN_LOCK"
}
# 所有写入候选必须位于原用户目录，逐层拒绝链接；HOME 被并发替换时停止。
jobs_disk_clean_reliable_path() {
  emulate -L zsh
  local target="$1" current="$HOME" part="" relative="${1#$HOME/}"
  [[ -n "$HOME" && "$HOME" == /* && "${HOME:A}" == "$HOME" && "$target" == "$HOME/"* && ! -L "$HOME" ]] || return 1
  [[ -z "$JOBS_DISK_CLEAN_HOME_ID" || "$(/usr/bin/stat -f '%d:%i' "$HOME" 2>/dev/null)" == "$JOBS_DISK_CLEAN_HOME_ID" ]] || return 1
  for part in "${(@s:/:)relative}"; do
    [[ -n "$part" && "$part" != . && "$part" != .. ]] || return 1
    current+="/$part"
    [[ -e "$current" && ! -L "$current" ]] || return 1
  done
  [[ -O "$target" ]]
}
# 历史仅限当前用户的标准文件；不信任外部 HISTFILE 或符号链接。
# 交给诊断包装器执行重定向，让历史文件写入错误也能同时显示和落盘。
jobs_clean_truncate_history() {
  : >| "$1"
}
jobs_disk_clean_history() {
  emulate -L zsh
  (( JOBS_CLEAN_CONFIRMED == 1 )) || return 1
  local item="" result=0 sessions_id="" id=""
  local -a files=("$HOME/.zsh_history")
  typeset -A identities=()
  if jobs_disk_clean_reliable_path "$HOME/.zsh_sessions" && [[ -d "$HOME/.zsh_sessions" ]]; then
    sessions_id="$(/usr/bin/stat -f '%d:%i' "$HOME/.zsh_sessions")" || return 1
    files+=("$HOME/.zsh_sessions"/*.history(N) "$HOME/.zsh_sessions"/*.historynew(N))
  elif [[ -e "$HOME/.zsh_sessions" || -L "$HOME/.zsh_sessions" ]]; then
    warn_echo '会话历史入口不可靠，已保留。'
    result=1
  fi
  for item in "${files[@]}"; do
    if jobs_disk_clean_reliable_path "$item" && [[ -f "$item" ]]; then
      identities[$item]="$(/usr/bin/stat -f '%d:%i' "$item")"
    fi
  done
  for item in "${files[@]}"; do
    [[ -e "$item" || -L "$item" ]] || continue
    if [[ -n "${identities[$item]:-}" ]] && jobs_disk_clean_reliable_path "$item" &&
       [[ -f "$item" && "$(/usr/bin/stat -f '%d:%i' "$item")" == "${identities[$item]}" ]] &&
       { [[ "${item:h}" != "$HOME/.zsh_sessions" ]] || [[ "$(/usr/bin/stat -f '%d:%i' "$HOME/.zsh_sessions")" == "$sessions_id" ]]; }; then
      jobs_clean_run_logged jobs_clean_truncate_history "$item" || { warn_echo "历史清理失败：$item"; result=1; }
    else
      warn_echo "历史路径已变化或不可靠，已保留：$item"
      result=1
    fi
  done
  return "$result"
}
# 清空当前用户缓存内容，保留目录本身且不跟随缓存入口的符号链接。
# 以有界流式遍历核对整棵候选树；不完整检查不能成为删除授权。
jobs_clean_cache_snapshot() (
  emulate -L zsh
  setopt NO_NOMATCH PIPE_FAIL
  local target="$1" expected_device="$2" output="$3" work="" scan_pid="" scan_fd="" entry="" metadata="" relative=""
  local -a fields=()
  local -A link_counts=()
  local -i count=0 deadline=$((SECONDS + 5)) scan_code=0 read_code=0
  if jobs_emulator_cache_contains_root "$target"; then
    print -u2 -r -- "识别到 Android 模拟器存储，仅在专用阶段处理：${(q)target}"
    return 2
  fi
  work="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/JobsCacheScan.XXXXXXXX")" || return 1
  # 只管理本次find；收尾轮询有界，系统I/O本身不承诺硬超时。
  jobs_clean_cache_scan_cleanup() {
    local -i rounds=0
    [[ -z "$scan_fd" ]] || exec {scan_fd}<&-
    if [[ -n "$scan_pid" ]]; then
      /bin/kill -TERM "$scan_pid" 2>/dev/null
      zmodload zsh/zselect
      while /bin/kill -0 "$scan_pid" 2>/dev/null && (( rounds < 10 )); do
        zselect -t 5
        (( rounds += 1 ))
      done
      /bin/kill -0 "$scan_pid" 2>/dev/null && /bin/kill -KILL "$scan_pid" 2>/dev/null
      /bin/kill -0 "$scan_pid" 2>/dev/null || wait "$scan_pid" 2>/dev/null
    fi
    /bin/rm -f -- "$work/items" "$work/error"
    /bin/rmdir "$work" 2>/dev/null
  }
  trap 'jobs_clean_cache_scan_cleanup' EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  trap 'exit 129' HUP
  /usr/bin/mkfifo "$work/items" || return 1
  : > "$output" || return 1
  /usr/bin/find -P -x "$target" -print0 > "$work/items" 2> "$work/error" &
  scan_pid=$!
  exec {scan_fd}< "$work/items" || return 1
  while :; do
    (( SECONDS < deadline && count < 10000 )) || { print -u2 -r -- '检查超过5秒或10000项预算，整项保留。'; return 2; }
    entry=""
    read_code=0
    IFS= read -r -d '' -t 1 entry <&$scan_fd || read_code=$?
    if (( read_code != 0 )); then
      if /bin/kill -0 "$scan_pid" 2>/dev/null; then
        print -u2 -r -- '候选枚举未能及时完整返回，整项保留。'
        return 2
      fi
      [[ -z "$entry" ]] || { print -u2 -r -- '候选枚举返回不完整路径，整项保留。'; return 2; }
      break
    fi
    (( count += 1 ))
    [[ "$entry" == "$target" || "$entry" == "$target/"* ]] || return 2
    relative="${entry#$target}"
    (( ${#${(s:/:)relative}} <= 64 )) || { print -u2 -r -- '候选超过64层检查深度，整项保留。'; return 2; }
    [[ ! -L "$entry" ]] || { print -u2 -r -- "包含符号链接，整项保留：${(q)entry}"; return 2; }
    [[ -O "$entry" && -r "$entry" && -w "$entry" ]] || { print -u2 -r -- "存在非本人所有或不可读写内容，整项保留：${(q)entry}"; return 2; }
    if [[ -d "$entry" ]]; then
      [[ -x "$entry" ]] || { print -u2 -r -- "目录不可遍历，整项保留：${(q)entry}"; return 2; }
    elif [[ ! -f "$entry" ]]; then
      print -u2 -r -- "存在特殊文件，整项保留：${(q)entry}"
      return 2
    fi
    case "${entry:t:l}" in
      .dart_tool|.pub-cache)
        print -u2 -r -- "发现 Dart 依赖目录，整项保留：${(q)entry}"
        return 2
        ;;
      *.avd|*.hvd|.android|.huawei|harmonyemulator|harmonyosemulator|userdata-qemu.img*|cache.img.qcow2)
        print -u2 -r -- "识别到模拟器存储，仅在专用阶段处理：${(q)entry}"
        return 2
        ;;
      config.ini)
        if [[ -f "$entry" ]] && /usr/bin/grep -Eq '^(harmonyos\.sdk\.path|sdkPath)=' "$entry" &&
           /usr/bin/grep -q '^name=' "$entry"; then
          print -u2 -r -- "识别到模拟器配置，整项保留：${(q)entry}"
          return 2
        fi
        ;;
    esac
    case "${entry:t}" in
      .git|.hg|.svn|go.mod|go.sum|Cargo.toml|Cargo.lock|package.json|package-lock.json|pnpm-lock.yaml|yarn.lock|pyvenv.cfg|.venv|venv|conda-meta|pyproject.toml|requirements.txt|Pipfile|SDKSettings.plist|go.work|Go.work|site-packages|node_modules|Podfile|Package.swift|pubspec.yaml|package.xml|source.properties|CMakeLists.txt)
        print -u2 -r -- "识别到源码、依赖或SDK标记，交由所属工具管理：${(q)entry}"
        return 2
        ;;
    esac
    metadata="$(/usr/bin/stat -f '%d|%i|%Lp|%u|%f|%HT|%z|%Fm|%Fc|%l' "$entry" 2>/dev/null)" || { print -u2 -r -- "元数据无法完整读取，整项保留：${(q)entry}"; return 2; }
    fields=("${(@s:|:)metadata}")
    [[ ${#fields} == 10 && "${fields[10]}" == <1-> && "${fields[1]}" == "$expected_device" && "${fields[5]}" == <-> ]] || { print -u2 -r -- "存在异盘或带文件系统保护标记的内容，整项保留：${(q)entry}"; return 2; }
    # 只排除不可变或仅追加标记；hidden/nodump/compressed 不等于禁止删除。
    (( (fields[5] & 0x60006) == 0 )) || { print -u2 -r -- "存在不可变或仅追加保护，整项保留：${(q)entry}"; return 2; }
    # 部分删除会改变父目录时间；目录只冻结身份，文件同时冻结大小和修改时间。
    if [[ -d "$entry" ]]; then
      metadata="${(j:|:)fields[1,6]}"
    elif (( fields[10] > 1 )); then
      (( link_counts[$metadata] += 1 ))
    fi
    printf '%s\0%s\0' "$entry" "$metadata" >> "$output" || return 1
  done
  wait "$scan_pid" || scan_code=$?
  scan_pid=""
  if (( scan_code != 0 )); then
    /bin/cat "$work/error" >&2
    print -u2 -r -- '候选无法完整枚举，整项保留。'
    return 2
  fi
  (( count > 0 )) || return 2
  # 同一文件的所有名称都须属于当前候选，跨候选或扫描期间变化的硬链接整项保留。
  for metadata in "${(@k)link_counts}"; do
    if [[ "${link_counts[$metadata]}" != "${metadata##*|}" ]]; then
      print -u2 -r -- "硬链接超出当前候选或链接数已变化，整项保留：${(q)target}"
      return 2
    fi
  done
  return 0
)
# 全选只展开本轮冻结候选，清理前仍需核对范围。
jobs_clean_cache_select_candidates() {
  emulate -L zsh
  local rows="$1" picker="" picked="" line="" key="" code=0 all_selected=0 skip_selected=0
  local -a selected=()
  [[ -t 0 && -t 2 ]] || { print -u2 -r -- '用户缓存选择需要交互终端，未删除。'; return 130; }
  picker="$(command -v fzf 2>/dev/null)" || { print -u2 -r -- '缺少健康的fzf，用户缓存未删除。'; return 1; }
  "$picker" --version >/dev/null 2>&1 || return 1
  picked="$(jobs_clean_pick_rows "$picker" --bind='esc:abort,left:abort' \
    --header='用户缓存：↑↓/Tab 移动；全选按回车或空格；单项回车勾选，空格确认；Esc/← 取消' \
    --prompt='用户缓存 > ' < "$rows")" || code=$?
  (( code == 0 )) || return "$code"
  [[ -n "$picked" && "$picked" != __EMPTY__ && "$picked" != __EMPTY__$'\n'* ]] || return 0
  while IFS= read -r line; do
    key="${line%%$'\t'*}"
    case "$key" in
      ALL) all_selected=1 ;;
      SKIP) skip_selected=1 ;;
      <->) selected+=("$key") ;;
      *) return 1 ;;
    esac
  done <<< "$picked"
  (( skip_selected == 0 )) || return 0
  if (( all_selected )); then
    while IFS=$'\t' read -r key line; do
      [[ "$key" == <-> ]] && print -r -- "$key"
    done < "$rows"
  elif (( ${#selected} )); then
    print -rl -- "${selected[@]}"
  fi
  return 0
}
# 只在最终范围上读取方向键；返回20用于重选，2仍表示跳过本阶段。
jobs_clean_read_selection_review() (
  emulate -L zsh
  local key="" prefix="" direction="" terminal_mode="" REPLY=""
  local -i has_text=0
  jobs_clean_prepare_line_prompt "$1" || return $?
  local interrupted='确认已取消：终端输入已结束。'
  if [[ -t 0 ]]; then
    terminal_mode="$(/bin/stty -g <&0)" || { print -u2 -r -- '确认已取消：无法读取终端设置。'; return 130; }
    trap '/bin/stty "$terminal_mode" <&0' EXIT
    trap 'print -u2 -r -- "确认已取消：收到 Ctrl+C。"; exit 130' INT
    trap 'exit 143' TERM
    trap 'exit 129' HUP
    /bin/stty -icanon -echo -isig min 1 time 0 <&0 || { print -u2 -r -- '确认已取消：无法切换终端输入模式。'; return 130; }
  fi
  print -u2 -n -r -- "$REPLY"
  while IFS= builtin read -rsk1 -u 0 key; do
    case "$key" in
      $'\r'|$'\n') print -u2; return "$(( has_text ? 2 : 0 ))" ;;
      $'\e')
        if IFS= builtin read -rsk1 -u 0 -t 0.12 prefix &&
           [[ "$prefix" == '[' || "$prefix" == 'O' ]] &&
           IFS= builtin read -rsk1 -u 0 -t 0.12 direction; then
          case "$direction" in
            D) print -u2; return 20 ;;
            A|B|C) continue ;;
          esac
        fi
        interrupted='确认已取消：收到 Esc 或未识别的转义按键。'
        break
        ;;
      $'\003') interrupted='确认已取消：收到 Ctrl+C。'; break ;;
      $'\004') interrupted='确认已取消：收到 Ctrl+D。'; break ;;
      *) has_text=1 ;;
    esac
  done
  print -u2
  print -u2 -r -- "$interrupted"
  return 130
)
# 明确列出通过检查的准确范围；可返回重选，跳过与中止分别传播。
jobs_clean_cache_confirm_selected() {
  [[ -t 0 ]] || return 130
  jobs_clean_read_selection_review '确认仅删除以上已选用户缓存？[回车确认 / ← 返回重选 / 任意字符后回车跳过 / Esc 或 Ctrl+C 取消]：'
}
# 检查当前树是首次授权树的子集，重试不能接纳新建或被替换的成员。
jobs_clean_cache_matches_original() {
  local snapshot="$1" entry="" metadata=""
  while IFS= read -r -d '' entry && IFS= read -r -d '' metadata; do
    [[ -n "${JOBS_CLEAN_CACHE_ORIGINAL[$entry]:-}" && "${JOBS_CLEAN_CACHE_ORIGINAL[$entry]}" == "$metadata" ]] || return 1
  done < "$snapshot"
  return 0
}
# 倒序删除时用最后才会删除的同 inode 名称，核对本次 unlink 只改变了链接数与 ctime。
jobs_clean_cache_unlink_shared() {
  local entry="$1" before="$2" peer="$3" after=""
  [[ -n "$peer" && "$peer" != "$entry" ]] && jobs_disk_clean_reliable_path "$peer" &&
    [[ "$peer" -ef "$entry" ]] || return 75
  /bin/rm -- "$entry" || return $?
  after="$(/usr/bin/stat -f '%d|%i|%Lp|%u|%f|%HT|%z|%Fm|%Fc|%l' "$peer")" || return 75
  [[ "${after%|*|*}" == "${before%|*|*}" && "${after##*|}" == "$(( ${before##*|} - 1 ))" ]] || return 75
  REPLY="$after"
}
# 仅删除授权快照中的原成员；目录仅rmdir，新生成内容不会被递归删除。
jobs_clean_cache_remove_snapshot() {
  emulate -L zsh
  local target="$1" snapshot="$2" entry="" expected="" metadata="" REPLY=""
  local -A link_state=() link_peer=()
  local -a entries=() identities=() fields=()
  local -i position=0 result=0 code=0
  while IFS= read -r -d '' entry && IFS= read -r -d '' expected; do
    entries+=("$entry")
    identities+=("$expected")
    fields=("${(@s:|:)expected}")
    if (( ${#fields} == 10 && fields[10] > 1 )) && [[ -z "${link_peer[$expected]:-}" ]]; then
      link_peer[$expected]="$entry"
    fi
  done < "$snapshot"
  for (( position=${#entries}; position >= 1; position-- )); do
    entry="${entries[$position]}"
    [[ "$entry" == "$target" || "$entry" == "$target/"* ]] || return 1
    [[ -e "$entry" || -L "$entry" ]] || continue
    if ! jobs_disk_clean_reliable_path "$entry" ||
       [[ "$(/usr/bin/stat -f '%d:%i' "$target" 2>/dev/null)" != "${JOBS_CLEAN_CACHE_PENDING[$target]}" ]]; then
      print -u2 -r -- "删除前路径身份变化，保留未完成成员：${(q)entry}"
      return 75
    fi
    metadata="$(/usr/bin/stat -f '%d|%i|%Lp|%u|%f|%HT|%z|%Fm|%Fc|%l' "$entry" 2>/dev/null)" || return 1
    fields=("${(@s:|:)metadata}")
    [[ ! -d "$entry" ]] || metadata="${(j:|:)fields[1,6]}"
    expected="${identities[$position]}"
    [[ "$metadata" == "${link_state[$expected]:-$expected}" ]] || {
      print -u2 -r -- "删除前成员已被替换或修改，保留：${(q)entry}"
      return 75
    }
    code=0
    if [[ -d "$entry" ]]; then
      /bin/rmdir -- "$entry" || code=$?
    elif [[ -f "$entry" && ! -L "$entry" ]]; then
      if (( fields[10] > 1 )); then
        jobs_clean_cache_unlink_shared "$entry" "$metadata" "${link_peer[$expected]:-}" || code=$?
        if (( code == 75 )); then
          print -u2 -r -- "硬链接状态异常，保留剩余成员：${(q)entry}"
          return 75
        fi
        case "$code" in
          0) link_state[$expected]="$REPLY" ;;
          129|130|143) return "$code" ;;
          *) result=1; break ;;
        esac
      else
        /bin/rm -f -- "$entry" || code=$?
      fi
    else
      print -u2 -r -- "删除前成员类型变化，保留：${(q)entry}"
      return 75
    fi
    case "$code" in
      129|130|143) return "$code" ;;
      0) ;;
      *) result=1 ;;
    esac
  done
  # 实际删除失败时只更新已核实过的硬链接状态，重试仍逐个核对原路径。
  if (( result && ${#link_state} )); then
    for entry in "${entries[@]}"; do
      expected="${JOBS_CLEAN_CACHE_ORIGINAL[$entry]}"
      [[ -z "${link_state[$expected]:-}" ]] || JOBS_CLEAN_CACHE_ORIGINAL[$entry]="${link_state[$expected]}"
    done
  fi
  return "$result"
}
# 已确认项复检不通过时退出本次重试队列，保留未完成状态。
jobs_clean_cache_retain_for_reselection() {
  local item="$1"
  JOBS_CLEAN_CACHE_RESELECT_REQUIRED[$item]=1
  unset "JOBS_CLEAN_CACHE_PENDING[$item]"
}
# 按 NUL 读取本用户打开的路径，只记录缓存根下的顶层候选，不把进程文件表写入日志。
jobs_clean_cache_open_items() {
  emulate -L zsh
  setopt PIPE_FAIL
  local root="$1" field="" relative=""
  open_caches=()
  /usr/sbin/lsof -nP -w -a -u "$EUID" -F0n |
    while IFS= read -r -d '' field; do
      [[ "$field" == "n$root/"* ]] || continue
      relative="${field#"n$root/"}"
      open_caches[$root/${relative%%/*}]=1
    done
}
# 先选择再检查并确认缓存；只重试已授权树中尚未完成的原候选。
jobs_clean_user_caches() {
  emulate -L zsh
  setopt PIPE_FAIL
  (( JOBS_CLEAN_CONFIRMED == 1 )) || return 1
  local cache_dir="$HOME/Library/Caches" item="" plan="" cache_id="" work="" selected="" index="" entry="" metadata=""
  local -i removed=0 failed=0 protected=0 absent=0 count=0 code=0 first_plan=0
  local -A candidates=() candidate_ids=() open_caches=()
  if (( ! ${+JOBS_CLEAN_CACHE_PLAN_READY} )); then
    local -i JOBS_CLEAN_CACHE_PLAN_READY=0
    local JOBS_CLEAN_CACHE_ROOT_ID=""
    local -A JOBS_CLEAN_CACHE_PENDING=() JOBS_CLEAN_CACHE_ORIGINAL=() JOBS_CLEAN_CACHE_RESELECT_REQUIRED=()
  fi
  (( JOBS_CLEAN_CACHE_PLAN_READY >= 0 )) || { warn_echo '首次缓存计划未完成，未扩大候选；请排障后重新运行 clean。'; return 1; }
  [[ -e "$cache_dir" || -L "$cache_dir" ]] || { info_echo '用户缓存目录不存在，跳过。'; return 0; }
  jobs_disk_clean_reliable_path "$cache_dir" && [[ -d "$cache_dir" ]] || { warn_echo '用户缓存入口不可靠，保留。'; return 1; }
  cache_id="$(/usr/bin/stat -f '%d:%i' "$cache_dir")" || return 1
  work="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/JobsDiskSpaceCachePlan.XXXXXXXX")" || return 1
  {
    if (( JOBS_CLEAN_CACHE_PLAN_READY == 0 )); then
      first_plan=1
      JOBS_CLEAN_CACHE_PLAN_READY=-1
      plan="$work/items"
      if ! jobs_clean_run_stderr_logged /usr/bin/find "$cache_dir" -mindepth 1 -maxdepth 1 -print0 > "$plan"; then
        error_echo '缓存完整枚举失败，未删除缓存。'
        return 1
      fi
      printf 'ALL\t全选用户缓存（选择后检查）\nSKIP\t跳过用户缓存清理\n' > "$work/rows" || return 1
      while IFS= read -r -d '' item; do
        if jobs_xcode_managed_path "$item" || jobs_developer_managed_cache "$item"; then
          continue
        fi
        (( count += 1 ))
        candidates[$count]="$item"
        candidate_ids[$count]="$(/usr/bin/stat -f '%d:%i' "$item" 2>/dev/null)"
        print -r -- "$count"$'\t'"${(q)${item:t}}（选择后检查）" >> "$work/rows" || return 1
      done < "$plan"
      JOBS_CLEAN_CACHE_ROOT_ID="$cache_id"
      JOBS_CLEAN_CACHE_PLAN_READY=1
      (( count )) || { info_echo '用户缓存无候选，已跳过。'; return 0; }
    fi
    while true; do
      if (( first_plan )); then
        JOBS_CLEAN_CACHE_PENDING=()
        JOBS_CLEAN_CACHE_ORIGINAL=()
        failed=0
        protected=0
        code=0
        jobs_clean_cache_select_candidates "$work/rows" > "$work/selected" || code=$?
        if (( code != 0 )); then
          JOBS_CLEAN_CACHE_PLAN_READY=-1
          return "$code"
        fi
        while IFS= read -r index; do
          if [[ "$index" != <-> || -z "${candidates[$index]:-}" ]]; then
            JOBS_CLEAN_CACHE_PENDING=()
            JOBS_CLEAN_CACHE_PLAN_READY=-1
            return 1
          fi
          JOBS_CLEAN_CACHE_PENDING[${candidates[$index]}]="${candidate_ids[$index]}"
        done < "$work/selected"
        (( ${#JOBS_CLEAN_CACHE_PENDING} )) || { info_echo '用户缓存未勾选或已跳过，未删除。'; return 0; }
      fi
      [[ "$cache_id" == "$JOBS_CLEAN_CACHE_ROOT_ID" ]] || { warn_echo '缓存根目录已变化，保留原失败清单，不采纳新目录。'; return 1; }
      for item in "${(@k)JOBS_CLEAN_CACHE_PENDING}"; do
        if ! jobs_disk_clean_reliable_path "$cache_dir" || [[ ! -r "$cache_dir" || ! -x "$cache_dir" ]] ||
           [[ "$(/usr/bin/stat -f '%d:%i' "$cache_dir" 2>/dev/null)" != "$JOBS_CLEAN_CACHE_ROOT_ID" || "${item:h}" != "$cache_dir" ]]; then
          warn_echo "缓存入口或候选已变化，停止当前缓存清理：$item"
          ((failed += 1))
          break
        fi
        if [[ ! -e "$item" && ! -L "$item" ]]; then
          ((absent += 1))
          unset "JOBS_CLEAN_CACHE_PENDING[$item]"
          continue
        fi
        if [[ -z "${JOBS_CLEAN_CACHE_PENDING[$item]:-}" ||
              "$(/usr/bin/stat -f '%d:%i' "$item" 2>/dev/null)" != "${JOBS_CLEAN_CACHE_PENDING[$item]}" ]]; then
          warn_echo "缓存候选身份已变化，保留：${(q)item}"
          if (( first_plan )); then
            unset "JOBS_CLEAN_CACHE_PENDING[$item]"
          else
            jobs_clean_cache_retain_for_reselection "$item"
          fi
          ((protected += 1))
          continue
        fi
        code=0
        jobs_clean_run_logged jobs_clean_cache_snapshot "$item" "${cache_id%%:*}" "$work/snapshot" || code=$?
        case "$code" in
          129|130|143) return "$code" ;;
          0) ;;
          *)
            if (( first_plan )); then
              warn_echo "缓存候选预检未通过，保留：${(q)item}"
              unset "JOBS_CLEAN_CACHE_PENDING[$item]"
            else
              warn_echo "重试前复检未通过，保留剩余内容：${(q)item}"
              jobs_clean_cache_retain_for_reselection "$item"
            fi
            ((protected += 1))
            continue
            ;;
        esac
        if (( first_plan )); then
          while IFS= read -r -d '' entry && IFS= read -r -d '' metadata; do
            JOBS_CLEAN_CACHE_ORIGINAL[$entry]="$metadata"
          done < "$work/snapshot"
        elif ! jobs_clean_cache_matches_original "$work/snapshot"; then
          warn_echo "重试时发现确认后的新增、替换或修改，保留剩余内容：${(q)item}"
          jobs_clean_cache_retain_for_reselection "$item"
          ((protected += 1))
        fi
      done
      if (( first_plan && ${#JOBS_CLEAN_CACHE_PENDING} )); then
        jobs_clean_cache_open_items "$cache_dir" || {
          code=$?
          JOBS_CLEAN_CACHE_PLAN_READY=-1
          error_echo '无法核验缓存占用情况，未授权删除，请重新运行。'
          return "$code"
        }
        for item in "${(@k)JOBS_CLEAN_CACHE_PENDING}"; do
          [[ -n "${open_caches[$item]:-}" ]] || continue
          warn_echo "缓存正在使用，已从待确认清单排除：${(q)item}"
          unset "JOBS_CLEAN_CACHE_PENDING[$item]"
          ((protected += 1))
        done
      fi
      if (( first_plan && ${#JOBS_CLEAN_CACHE_PENDING} )); then
        note_echo '以下是本次已选且通过检查的准确范围；删除后不可从废纸篓恢复：'
        for item in "${(@ok)JOBS_CLEAN_CACHE_PENDING}"; do
          note_echo "${(q)item}"
        done
        code=0
        jobs_clean_cache_confirm_selected || code=$?
        (( code != 20 )) || continue
        if (( code != 0 )); then
          JOBS_CLEAN_CACHE_PENDING=()
          case "$code" in
            129|130|143) return "$code" ;;
            2) info_echo '已跳过用户缓存清理，未删除。'; return 0 ;;
            *) JOBS_CLEAN_CACHE_PLAN_READY=-1; return "$code" ;;
          esac
        fi
      fi
      break
    done
    if (( ${#JOBS_CLEAN_CACHE_PENDING} )); then
      jobs_clean_cache_open_items "$cache_dir" || {
        code=$?
        error_echo '无法复核缓存占用情况，保留本轮待清理内容。'
        return "$code"
      }
    fi
    for item in "${(@k)JOBS_CLEAN_CACHE_PENDING}"; do
      if [[ -n "${open_caches[$item]:-}" ]]; then
        warn_echo "确认后缓存正在使用，保留剩余内容：${(q)item}"
        jobs_clean_cache_retain_for_reselection "$item"
        ((protected += 1))
        continue
      fi
      code=0
      jobs_clean_run_logged jobs_clean_cache_snapshot "$item" "${cache_id%%:*}" "$work/snapshot" || code=$?
      case "$code" in
        129|130|143) return "$code" ;;
        0) ;;
        *)
          if [[ ! -e "$item" && ! -L "$item" && -r "$cache_dir" && -x "$cache_dir" ]] &&
             jobs_disk_clean_reliable_path "$cache_dir" &&
             [[ "$(/usr/bin/stat -f '%d:%i' "$cache_dir" 2>/dev/null)" == "$JOBS_CLEAN_CACHE_ROOT_ID" ]]; then
            unset "JOBS_CLEAN_CACHE_PENDING[$item]"
            ((absent += 1))
          else
            warn_echo "删除前复检未通过，保留剩余内容：${(q)item}"
            jobs_clean_cache_retain_for_reselection "$item"
            ((protected += 1))
          fi
          continue
          ;;
      esac
      if ! jobs_disk_clean_reliable_path "$cache_dir" ||
         [[ "$(/usr/bin/stat -f '%d:%i' "$cache_dir" 2>/dev/null)" != "$JOBS_CLEAN_CACHE_ROOT_ID" ||
            "$(/usr/bin/stat -f '%d:%i' "$item" 2>/dev/null)" != "${JOBS_CLEAN_CACHE_PENDING[$item]}" ]] ||
         ! jobs_clean_cache_matches_original "$work/snapshot"; then
        warn_echo "确认后候选已变化，保留剩余内容：${(q)item}"
        jobs_clean_cache_retain_for_reselection "$item"
        ((protected += 1))
        continue
      fi
      code=0
      jobs_clean_run_logged jobs_clean_cache_remove_snapshot "$item" "$work/snapshot" || code=$?
      case "$code" in
        129|130|143) return "$code" ;;
        0) ((removed += 1)); unset "JOBS_CLEAN_CACHE_PENDING[$item]" ;;
        75)
          warn_echo "删除期间缓存已变化，保留剩余内容，需重新选择：${(q)item}"
          jobs_clean_cache_retain_for_reselection "$item"
          ((protected += 1))
          ;;
        *) warn_echo "缓存删除失败，继续其它项目：$item"; ((failed += 1)) ;;
      esac
    done
    info_echo "用户缓存清理：本轮删除 $removed 项，已不存在 $absent 项，保护保留 $protected 项，可重试失败 $failed 项。"
    (( failed == 0 && ${#JOBS_CLEAN_CACHE_RESELECT_REQUIRED} == 0 ))
  } always {
    /bin/rm -f -- "$work/items" "$work/rows" "$work/selected" "$work/snapshot"
    /bin/rmdir -- "$work" 2>/dev/null
  }
}
# 限时调用当前 Xcode 的 simctl，固定设备集，取消或超时只结束本次客户端。
jobs_clean_simctl() (
  local devices_dir="$1" simctl_bin="" task_pid="" result=0 deadline=$((SECONDS + 30))
  shift
  simctl_bin="$(/usr/bin/xcrun --find simctl 2>/dev/null)" || return 127
  trap '[[ -z "$task_pid" ]] || /bin/kill -KILL "$task_pid" 2>/dev/null' EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  trap 'exit 129' HUP
  "$simctl_bin" --set "$devices_dir" "$@" &
  task_pid=$!
  while /bin/kill -0 "$task_pid" 2>/dev/null; do
    if (( SECONDS >= deadline )); then
      /bin/kill -KILL "$task_pid" 2>/dev/null || true
      wait "$task_pid" 2>/dev/null || true
      task_pid=""
      print -u2 -r -- 'simctl 操作超过 30 秒，已停止本次客户端。'
      return 124
    fi
    /bin/sleep 0.1
  done
  wait "$task_pid" || result=$?
  task_pid=""
  return "$result"
)
# 完整校验 JSON 后才输出 iOS UUID 与状态，避免错误输出或外部路径成为删除参数。
jobs_clean_simulator_rows() {
  /usr/bin/osascript -l JavaScript - "$1" "$2" <<'JOBS_SIMULATOR_JSON'
ObjC.import('Foundation');
function run(argv) {
  const raw = $.NSString.stringWithContentsOfFileEncodingError(argv[0], $.NSUTF8StringEncoding, null);
  const payload = JSON.parse(ObjC.unwrap(raw));
  if (!payload || !payload.devices || typeof payload.devices !== 'object' || Array.isArray(payload.devices)) {
    throw new Error('缺少 devices 对象');
  }
  const rows = [], seen = {};
  Object.keys(payload.devices).forEach(function(runtime) {
    if (!Array.isArray(payload.devices[runtime])) throw new Error('设备清单不是数组');
    if (!/^com\.apple\.CoreSimulator\.SimRuntime\.iOS-/.test(runtime)) return;
    payload.devices[runtime].forEach(function(device) {
      if (!device || typeof device.udid !== 'string' ||
          !/^[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}$/i.test(device.udid) ||
          typeof device.state !== 'string' || !device.state || /[\x00-\x1f\x7f]/.test(device.state) ||
          device.dataPath !== argv[1] + '/' + device.udid + '/data' || seen[device.udid.toUpperCase()]) {
        throw new Error('设备 UUID、状态或 dataPath 不可靠');
      }
      seen[device.udid.toUpperCase()] = true;
      rows.push(device.udid + '\t' + device.state);
    });
  });
  return rows.join('\n');
}
JOBS_SIMULATOR_JSON
}
# 0 表示目录或定义确实缺失；1 保留现有定义；2 表示权限、链接或路径不可靠。
jobs_clean_simulator_missing() {
  emulate -L zsh
  local devices_dir="$1" uuid="$2" current="${HOME:A}" component="" entry=""
  [[ -n "$HOME" && "$HOME" == /* && "$current" != / && -d "$current" && -r "$current" && -x "$current" ]] || return 2
  [[ "$devices_dir" == "$current/Library/Developer/CoreSimulator/Devices" ]] || return 2
  [[ "$uuid" =~ '^[[:xdigit:]]{8}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{12}$' ]] || return 2
  for component in Library Developer CoreSimulator Devices "$uuid"; do
    current+="/$component"
    [[ ! -L "$current" ]] || return 2
    [[ -e "$current" ]] || return 0
    [[ -d "$current" && -r "$current" && -x "$current" ]] || return 2
  done
  for entry in "$current/device.plist" "$current/data"; do
    [[ ! -L "$entry" ]] || return 2
  done
  if [[ -e "$current/device.plist" ]]; then
    [[ -f "$current/device.plist" && -r "$current/device.plist" ]] || return 2
    # 保留仍有定义的设备，data 可由系统初始化或重新生成。
    [[ ! -e "$current/data" || ( -d "$current/data" && -r "$current/data" && -x "$current/data" ) ]] || return 2
    return 1
  fi
  [[ ! -e "$current/data" || ( -d "$current/data" && -r "$current/data" && -x "$current/data" ) ]] || return 2
  return 0
}
# 写操作前重新查询同一 UUID；恢复、状态变化或已消失均保留，不沿用旧快照。
jobs_clean_simulator_recheck() {
  local devices_dir="$1" uuid="$2" expected_state="$3" snapshot="$4" check_result=0
  jobs_clean_run_stderr_logged jobs_clean_simctl "$devices_dir" list devices --json > "$snapshot" || { local query_code=$?; case "$query_code" in 129|130|143) return "$query_code" ;; esac; return 2; }
  jobs_clean_run_stderr_logged jobs_clean_simulator_rows "$snapshot" "$devices_dir" > "$snapshot.rows" || return 2
  jobs_clean_simulator_missing "$devices_dir" "$uuid" || check_result=$?
  (( check_result == 0 )) || return "$check_result"
  # 整台目录已不存在时没有可备份的活数据，允许系统直接注销关闭卡住的同一设备。
  if [[ "$expected_state" == missing-directory ]]; then
    [[ ! -e "$devices_dir/$uuid" && ! -L "$devices_dir/$uuid" ]] || return 1
    /usr/bin/grep -Fxq -- "$uuid"$'\tShutdown' "$snapshot.rows" && return 0
    /usr/bin/grep -Fxq -- "$uuid"$'\tBooted' "$snapshot.rows" && return 0
    /usr/bin/grep -Fxq -- "$uuid"$'\tShutting Down' "$snapshot.rows" && return 0
    /usr/bin/grep -q -- "^$uuid"$'\t' "$snapshot.rows" && return 2
    return 1
  fi
  /usr/bin/grep -Fxq -- "$uuid"$'\t'"$expected_state" "$snapshot.rows" && return 0
  # 关闭命令假成功时不能把仍在运行的损坏设备当作清理完成。
  if [[ "$expected_state" == Shutdown ]]; then
    /usr/bin/grep -Fxq -- "$uuid"$'\tBooted' "$snapshot.rows" && return 2
    /usr/bin/grep -Fxq -- "$uuid"$'\tShutting Down' "$snapshot.rows" && return 2
  fi
  return 1
}
# 仅注销定义或目录已丢失的 iOS 设备；残留数据备份验证成功后才交给 simctl 删除。
jobs_clean_orphaned_simulators() {
  emulate -L zsh
  (( JOBS_CLEAN_CONFIRMED == 1 )) || return 1
  local devices_dir="${HOME:A}/Library/Developer/CoreSimulator/Devices" scan_dir="" backup_dir=""
  local uuid="" device_state="" recheck_state="" entry="" result=0 query_result=0 shutdown_result=0
  local -i candidates=0 removed=0 failed=0 skipped=0
  if jobs_xcode_managed_path "$devices_dir" &&
     { [[ ! "${JOBS_XCODE_ORPHAN_UUID:-}" =~ '^[[:xdigit:]]{8}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{12}$' ]] || (( ${+functions[jobs_xcode_legacy_device_rows]} != 1 )); }; then
    info_echo '失效模拟器登记请在先行 Simulators 组选择；旧清理保留未选设备。'
    return 0
  fi
  scan_dir="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/JobsClean-SimulatorScan.XXXXXXXX")" || return 1
  jobs_clean_run_stderr_logged jobs_clean_simctl "$devices_dir" list devices --json > "$scan_dir/before.json" || query_result=$?
  case "$query_result" in 129|130|143) return "$query_result" ;; esac
  if (( query_result == 127 )); then
    info_echo '未安装可用的 Xcode simctl，跳过模拟器登记清理。'
    return 0
  fi
  if (( query_result != 0 )) || ! jobs_clean_run_stderr_logged jobs_clean_simulator_rows "$scan_dir/before.json" "$devices_dir" > "$scan_dir/before.rows"; then
    warn_echo "模拟器清单读取失败，未注销设备；诊断：$scan_dir"
    return 1
  fi
  info_echo '正在检查 CoreSimulator 中实体已缺失的 iOS 模拟器登记…'
  while IFS=$'\t' read -r uuid device_state; do
    [[ -n "$uuid" ]] || continue
    result=0
    jobs_clean_simulator_missing "$devices_dir" "$uuid" || result=$?
    (( result != 1 )) || continue
    if (( result == 2 )) || [[ "$device_state" != Shutdown && "$device_state" != Booted && "$device_state" != 'Shutting Down' ]]; then
      ((skipped += 1))
      (( result != 2 )) || ((failed += 1))
      warn_echo "设备路径不可靠或正在转换状态，保留：$uuid ($device_state)"
      continue
    fi
    entry="$devices_dir/$uuid"
    recheck_state="$device_state"
    if [[ ! -e "$entry" && ! -L "$entry" ]]; then
      recheck_state=missing-directory
    elif [[ "$device_state" == 'Shutting Down' ]]; then
      ((skipped += 1))
      ((failed += 1))
      warn_echo "设备仍在关闭且有残留目录，保留数据；关闭完成后可重试：$uuid"
      continue
    fi
    ((candidates += 1))
    result=0
    jobs_clean_simulator_recheck "$devices_dir" "$uuid" "$recheck_state" "$scan_dir/$uuid.precheck.json" || result=$?
    case "$result" in 129|130|143) return "$result" ;; esac
    if (( result != 0 )); then
      ((skipped += 1))
      (( result != 2 )) || ((failed += 1))
      warn_echo "设备已变化或无法复检，保留：$uuid"
      continue
    fi
    if [[ -z "$backup_dir" ]]; then
      if [[ -L "$HOME/.Trash" || ! -d "$HOME/.Trash" || ! -w "$HOME/.Trash" ]] ||
         ! backup_dir="$(/usr/bin/mktemp -d "$HOME/.Trash/JobsClean-SimulatorOrphans-XXXXXXXX")" ||
         ! /bin/cp "$scan_dir/before.json" "$backup_dir/inventory-before.json"; then
        error_echo '模拟器清理备份不可用，已停止注销。'
        return 1
      fi
      note_echo "模拟器清理备份：$backup_dir"
    fi
    if [[ "$device_state" == Booted ]]; then
      shutdown_result=0
      jobs_clean_run_logged jobs_clean_simctl "$devices_dir" shutdown "$uuid" || shutdown_result=$?
      case "$shutdown_result" in
        129|130|143) return "$shutdown_result" ;;
      esac
      if (( shutdown_result != 0 )) && [[ "$recheck_state" != missing-directory ]]; then
        ((failed += 1))
        warn_echo "损坏设备关闭失败，保留：$uuid"
        continue
      fi
      if (( shutdown_result != 0 )); then
        warn_echo "设备关闭未完成（退出码 $shutdown_result）；复检实体目录仍缺失后尝试精确注销：$uuid"
      fi
      [[ "$recheck_state" == missing-directory ]] || recheck_state=Shutdown
    fi
    result=0
    jobs_clean_simulator_recheck "$devices_dir" "$uuid" "$recheck_state" "$scan_dir/$uuid.shutdown.json" || result=$?
    case "$result" in 129|130|143) return "$result" ;; esac
    if (( result != 0 )); then
      ((skipped += 1))
      (( result != 2 )) || ((failed += 1))
      warn_echo "关闭后设备已变化或无法复检，保留：$uuid"
      continue
    fi
    if [[ -d "$entry" ]]; then
      if ! jobs_clean_run_logged /usr/bin/ditto "$entry" "$backup_dir/$uuid" ||
         ! jobs_clean_run_logged /usr/bin/diff -qr "$entry" "$backup_dir/$uuid"; then
        ((failed += 1))
        warn_echo "残留数据备份校验失败，保留：$uuid"
        continue
      fi
    fi
    result=0
    jobs_clean_simulator_recheck "$devices_dir" "$uuid" "$recheck_state" "$scan_dir/$uuid.delete.json" || result=$?
    case "$result" in 129|130|143) return "$result" ;; esac
    if (( result != 0 )) || { [[ -d "$entry" ]] && ! jobs_clean_run_logged /usr/bin/diff -qr "$entry" "$backup_dir/$uuid"; }; then
      ((skipped += 1))
      (( result != 2 )) || ((failed += 1))
      warn_echo "删除前设备或数据已变化，保留：$uuid"
      continue
    fi
result=0
jobs_clean_run_logged jobs_clean_simctl "$devices_dir" delete "$uuid" || result=$?
case "$result" in 129|130|143) return "$result" ;; esac
if (( result == 0 )); then
  jobs_clean_run_stderr_logged jobs_clean_simctl "$devices_dir" list devices --json > "$scan_dir/$uuid.after.json" || result=$?
  case "$result" in 129|130|143) return "$result" ;; esac
fi
if (( result != 0 )) || ! jobs_clean_run_stderr_logged jobs_clean_simulator_rows "$scan_dir/$uuid.after.json" "$devices_dir" > "$scan_dir/$uuid.after.rows" || /usr/bin/grep -q -- "^$uuid"$'\t' "$scan_dir/$uuid.after.rows"; then
  ((failed += 1))
  warn_echo "设备注销失败或登记仍存在：$uuid；详情：$scan_dir"
  continue
fi
    ((removed += 1))
    gray_echo "已注销实体缺失的模拟器：$uuid"
  done < "$scan_dir/before.rows"
  info_echo "模拟器登记检查：候选 $candidates，已注销 $removed，保留 $skipped，失败 $failed；诊断：$scan_dir"
  (( failed == 0 ))
}
# 顺手清理 Homebrew 旧版本包和缓存；Homebrew 不存在或清理失败都不阻断 clean。
jobs_clean_homebrew_cleanup() {
  emulate -L zsh
  setopt PIPE_FAIL

  local brew_bin=""
  brew_bin="$(jobs_brew_find)" || return 0

  (( JOBS_CLEAN_CONFIRMED == 1 )) || return 1

  print -P "%F{blue}ℹ 正在执行 brew cleanup...%f"
if HOMEBREW_NO_AUTO_UPDATE=1 "$brew_bin" cleanup 2>&1 | jobs_prompt_tee "$LOG_FILE"; then
  success_echo 'Homebrew 缓存清理完成。'
else
  warn_echo 'Homebrew cleanup 失败；保留失败状态，继续其它清理。'
  return 1
fi
}
# 判断路径是否属于可重新生成的非 macOS Apple 平台构建 App。
jobs_clean_is_non_macos_build_product_app_path() {
  emulate -L zsh

  local app_path="$1"
  case "$app_path" in
    */[Bb]uild/Products/*-iphone*/*.app|*/[Bb]uild/Products/*-appletv*/*.app|*/[Bb]uild/Products/*-watch*/*.app|*/[Bb]uild/Products/*-xr*/*.app)
      return 0
      ;;
    */[Bb]uild/*-iphone*/*.app|*/[Bb]uild/*-appletv*/*.app|*/[Bb]uild/*-watch*/*.app|*/[Bb]uild/*-xr*/*.app)
      return 0
      ;;
  esac
  return 1
}
# 判断 LaunchServices 路径是否属于无法在 macOS 直接打开的 Apple 开发 App。
jobs_clean_is_non_macos_development_app_path() {
  emulate -L zsh

  local app_path="$1"
  case "$app_path" in
    "$HOME/Library/Developer/CoreSimulator/Devices/"*/data/Containers/Bundle/Application/*/*.app)
      return 0
      ;;
  esac
  jobs_clean_is_non_macos_build_product_app_path "$app_path"
}
# 将 Spotlight 直接收录的非 macOS 构建 App 移入废纸篓，从文件源头清除图标。
jobs_clean_move_indexed_build_apps_to_trash() {
  emulate -L zsh
  local -a jobs_managed_project_roots=("${(@f)$(jobs_developer_roots)}")
  setopt NO_NOMATCH

  command -v mdfind >/dev/null 2>&1 || {
    warn_echo "Spotlight 查询工具不可用，已跳过构建 App 废纸篓清理。"
    return 0
  }
  [[ -d "$HOME/.Trash" ]] || {
    warn_echo "废纸篓目录不可用，已跳过构建 App 文件清理：$HOME/.Trash"
    return 0
  }

  local app_path="" app_id="" spotlight_snapshot=""
  local relative_path=""
  local destination=""
  local destination_parent=""
  local trash_root=""
  local -i candidate_count=0
  local -i moved_count=0
  local -i failed_count=0
  local -i skipped_count=0
  typeset -A seen_paths=()

  (( JOBS_CLEAN_CONFIRMED == 1 )) || return 1
  spotlight_snapshot="$(/usr/bin/mktemp "${TMPDIR:-/tmp}/JobsDiskSpaceSpotlight.XXXXXXXX")" || return 1
  jobs_clean_run_stderr_logged mdfind -0 -onlyin "$HOME" 'kMDItemContentType == "com.apple.application-bundle"' > "$spotlight_snapshot" || { /bin/rm -f -- "$spotlight_snapshot"; return 1; }
  info_echo "正在检查 Spotlight 直接收录的非 macOS 构建 App..."
  while IFS= read -r -d '' app_path; do
    jobs_clean_is_non_macos_build_product_app_path "$app_path" || continue
    if jobs_xcode_managed_path "$app_path" || jobs_developer_managed_product "$app_path"; then
      continue
    fi
    [[ "$app_path" == "$HOME/"* ]] || {
      ((skipped_count++))
      warn_echo "已跳过用户目录以外的构建 App：$app_path"
      continue
    }
    [[ "$app_path" != "$HOME/.Trash/"* ]] || continue
    jobs_disk_clean_reliable_path "$app_path" && [[ -d "$app_path" ]] || { warn_echo "构建 App 路径不可靠，保留：$app_path"; continue; }
    app_id="$(/usr/bin/stat -f '%d:%i' "$app_path")" || continue
    [[ -z "${seen_paths[$app_path]:-}" ]] || continue
    seen_paths[$app_path]=1
    ((candidate_count++))

    if [[ -z "$trash_root" ]]; then
      jobs_disk_clean_reliable_path "$HOME/.Trash" || return 1
      if ! trash_root="$(/usr/bin/mktemp -d "$HOME/.Trash/JobsDiskSpaceCleanup-DevelopmentApps.XXXXXXXX")"; then
        error_echo "无法创建可恢复清理目录：$trash_root"
        return 1
      fi
    fi

    relative_path="${app_path#/}"
    destination="$trash_root/$relative_path"
    destination_parent="${destination:h}"
    if ! jobs_clean_run_logged mkdir -p "$destination_parent"; then
      ((failed_count++))
      warn_echo "无法创建废纸篓目标目录：$destination_parent"
      continue
    fi
    if [[ -x "$LAUNCH_SERVICES_REGISTER" ]]; then
      jobs_clean_run_logged "$LAUNCH_SERVICES_REGISTER" -u "$app_path" || true
    fi
    jobs_disk_clean_reliable_path "$app_path" && [[ "$(/usr/bin/stat -f '%d:%i' "$app_path")" == "$app_id" && ! -e "$destination" && ! -L "$destination" ]] || { failed_count+=1; continue; }
    if jobs_clean_run_logged /bin/mv -n "$app_path" "$destination" && [[ ! -e "$app_path" && -d "$destination" ]]; then
      ((moved_count++))
      JOBS_CLEAN_MOVED_BUILD_PRODUCTS=1
      JOBS_CLEAN_APPLICATION_INDEX_CHANGED=1
      gray_echo "已移入废纸篓：$app_path"
    else
      ((failed_count++))
      warn_echo "移入废纸篓失败：$app_path"
    fi
  done < "$spotlight_snapshot"
  /bin/rm -f -- "$spotlight_snapshot"

  if (( candidate_count == 0 )); then
    info_echo "Spotlight 中未发现需要移走的非 macOS 构建 App。"
    return 0
  fi
  success_echo "Spotlight 构建 App 清理完成：发现 ${candidate_count} 项，已移入废纸篓 ${moved_count} 项。"
  [[ -z "$trash_root" ]] || note_echo "可恢复目录：$trash_root"
  (( skipped_count == 0 )) || warn_echo "为保护外部路径，已跳过 ${skipped_count} 项。"
  (( failed_count == 0 )) || { warn_echo "其中 ${failed_count} 项移动失败，详情见：$LOG_FILE"; return 1; }
}
# 定向注销非 macOS 构建产物与模拟器 App；模拟器容器中的实体文件保持不动。
jobs_clean_unregister_non_macos_development_apps() {
  emulate -L zsh
  local -a jobs_managed_project_roots=("${(@f)$(jobs_developer_roots)}")
  setopt NO_NOMATCH

  [[ -x "$LAUNCH_SERVICES_REGISTER" ]] || {
    warn_echo "LaunchServices 注册工具不可用，已跳过失效 App 图标清理：$LAUNCH_SERVICES_REGISTER"
    return 0
  }

  local line="" registry_snapshot=""
  local app_path=""
  local -i candidate_count=0
  local -i unregistered_count=0
  local -i stale_count=0
  local -i failed_count=0
  typeset -A seen_paths=()

  (( JOBS_CLEAN_CONFIRMED == 1 )) || return 1
  registry_snapshot="$(/usr/bin/mktemp "${TMPDIR:-/tmp}/JobsDiskSpaceRegistry.XXXXXXXX")" || return 1
  jobs_clean_run_stderr_logged "$LAUNCH_SERVICES_REGISTER" -dump > "$registry_snapshot" || { /bin/rm -f -- "$registry_snapshot"; return 1; }
  info_echo "正在检查 LaunchServices 中的非 macOS 构建产物与模拟器 App..."
  while IFS= read -r line; do
    [[ "$line" =~ '^path:[[:space:]]+(.+)[[:space:]]+\(0x[[:xdigit:]]+\)$' ]] || continue
    app_path="${match[1]}"
    jobs_clean_is_non_macos_development_app_path "$app_path" || continue
    if jobs_xcode_managed_path "$app_path" || jobs_developer_managed_product "$app_path"; then
      continue
    fi
    [[ "$app_path" == "$HOME/"* ]] || continue
    if [[ -e "$app_path" || -L "$app_path" ]]; then jobs_disk_clean_reliable_path "$app_path" || { failed_count+=1; continue; }; fi
    [[ -z "${seen_paths[$app_path]:-}" ]] || continue
    seen_paths[$app_path]=1
    ((candidate_count++))

    if [[ ! -e "$app_path" && ! -L "$app_path" ]]; then
      ((stale_count++))
      continue
    fi
    if jobs_clean_run_logged "$LAUNCH_SERVICES_REGISTER" -u "$app_path"; then
      ((unregistered_count++))
      gray_echo "已注销：$app_path"
    else
      ((failed_count++))
      warn_echo "注销失败：$app_path"
    fi
  done < "$registry_snapshot"
  /bin/rm -f -- "$registry_snapshot"

  if jobs_clean_run_logged "$LAUNCH_SERVICES_REGISTER" -gc; then
    JOBS_CLEAN_APPLICATION_INDEX_CHANGED=1
  else
    warn_echo "LaunchServices 垃圾回收执行失败，已继续后续清理。"
    failed_count+=1
  fi

  if (( candidate_count == 0 )); then
    info_echo "未发现需要注销的非 macOS 开发 App 记录。"
    return 0
  fi
  success_echo "LaunchServices 清理完成：发现 ${candidate_count} 项，已注销 ${unregistered_count} 项，已回收 ${stale_count} 项失效路径。"
  (( failed_count == 0 )) || { warn_echo "其中 ${failed_count} 项注销失败，详情见：$LOG_FILE"; return 1; }
}
# 重启应用列表相关的用户级进程，让失效图标立即从 Spotlight 消失。
jobs_clean_refresh_application_lists() {
  emulate -L zsh

  (( JOBS_CLEAN_APPLICATION_INDEX_CHANGED == 1 )) || return 0
  killall Spotlight >/dev/null 2>&1 || true
  killall corespotlightd >/dev/null 2>&1 || true
  killall sharedfilelistd >/dev/null 2>&1 || true
  killall Dock >/dev/null 2>&1 || true
  JOBS_CLEAN_APPLICATION_INDEX_CHANGED=0
  success_echo "已刷新 Spotlight 和 Dock 应用列表"
}
# 用可读名称展示失败队列，保留函数名供日志定位。
jobs_clean_step_label() {
  case "$1" in
    jobs_disk_clean_history) print -r -- '终端历史／会话' ;;
    jobs_clean_move_indexed_build_apps_to_trash) print -r -- '开发构建 App 移入废纸篓' ;;
    jobs_clean_orphaned_simulators) print -r -- '失效模拟器登记' ;;
    jobs_clean_unregister_non_macos_development_apps) print -r -- '开发 App 登记注销' ;;
    jobs_clean_refresh_application_lists) print -r -- 'Spotlight／Dock 应用列表刷新' ;;
    jobs_clean_homebrew_cleanup) print -r -- 'Homebrew 缓存' ;;
    jobs_clean_user_caches) print -r -- '用户缓存' ;;
    *) print -r -- "$1" ;;
  esac
}
# 只把实际读到的空行视为继续；EOF、无终端和非空输入均保留失败状态。
jobs_clean_confirm_retry() {
  emulate -L zsh
  local answer=""
  [[ -t 0 && -t 1 ]] || { warn_echo '当前无交互终端，未重试失败步骤。'; return 130; }
  IFS= builtin read -r "?$(jobs_prompt_render '是否重试上面列出的可重试步骤？[回车重试 / 任意非空输入后回车结束]：')" answer || { warn_echo '输入结束，未重试失败步骤。'; return 130; }
  [[ -z "$answer" ]] || { note_echo '已结束，保留失败步骤与日志。'; return 1; }
}
# 六类功能逐项执行；每轮只保留失败步骤，重试不重跑已成功步骤或前置 Xcode 阶段。
clean() {
  emulate -L zsh
  setopt NO_NOMATCH NULL_GLOB PIPE_FAIL
  (( JOBS_CLEAN_CONFIRMED == 1 )) || return 1
  local result=0 step="" code=0 label=""
  local -i attempt=1
  local -a pending_steps=(jobs_disk_clean_history jobs_clean_move_indexed_build_apps_to_trash jobs_clean_orphaned_simulators jobs_clean_unregister_non_macos_development_apps jobs_clean_refresh_application_lists jobs_clean_homebrew_cleanup jobs_clean_user_caches)
  local -a failed_steps=()
  local -i JOBS_CLEAN_CACHE_PLAN_READY=0
  local JOBS_CLEAN_CACHE_ROOT_ID=""
  local -A JOBS_CLEAN_CACHE_PENDING=() JOBS_CLEAN_CACHE_ORIGINAL=() JOBS_CLEAN_CACHE_RESELECT_REQUIRED=()
  while (( ${#pending_steps} )); do
    failed_steps=()
    info_echo "第 ${attempt} 轮常规清理：${#pending_steps} 个步骤。"
    for step in "${pending_steps[@]}"; do
      code=0
      "$step" || code=$?
      case "$code" in
        129|130|143) return "$code" ;;
        0) ;;
        *)
          label="$(jobs_clean_step_label "$step")"
          warn_echo "步骤未全部完成：$label（$step，退出码 $code）"
          if [[ "$step" == jobs_clean_user_caches ]] &&
             (( ${#JOBS_CLEAN_CACHE_RESELECT_REQUIRED} && ! ${#JOBS_CLEAN_CACHE_PENDING} )); then
            continue
          fi
          failed_steps+=("$step")
          ;;
      esac
    done
    # 重试移动／注销开发 App 后仍需更新展示结果，不重复已成功的清理步骤。
    if (( JOBS_CLEAN_APPLICATION_INDEX_CHANGED == 1 && ${pending_steps[(Ie)jobs_clean_refresh_application_lists]} == 0 )); then
      code=0
      jobs_clean_refresh_application_lists || code=$?
      case "$code" in
        129|130|143) return "$code" ;;
        0) ;;
        *) failed_steps+=(jobs_clean_refresh_application_lists); warn_echo "应用列表刷新失败（退出码 $code）" ;;
      esac
    fi
    (( ${#failed_steps} )) || break
    warn_echo "清理未全部完成，详情：$LOG_FILE"
    for step in "${failed_steps[@]}"; do
      note_echo "可重试：$(jobs_clean_step_label "$step")"
    done
    code=0
    jobs_clean_confirm_retry || code=$?
    case "$code" in
      129|130|143) return "$code" ;;
      0) ;;
      *) result=1; break ;;
    esac
    pending_steps=("${failed_steps[@]}")
    (( attempt += 1 ))
    note_echo '开始重试所列步骤，日志追加到同一文件。'
  done
  if (( ${#JOBS_CLEAN_CACHE_RESELECT_REQUIRED} )); then
    warn_echo "仍有 ${#JOBS_CLEAN_CACHE_RESELECT_REQUIRED} 项已确认的用户缓存因复检未通过而保留。若需再次尝试，请重新运行清理、选择并确认当前范围。"
    result=1
  fi
  note_echo "常规清理结束。退出码：$result；日志：$LOG_FILE"
  return "$result"
}
# BEGIN JOBS_XCODE_CLEANUP_PHASE
# 仅回放本次失败操作追加的诊断，不重复写入日志或显示历史错误。
jobs_xcode_show_log_delta() {
  emulate -L zsh
  setopt PIPE_FAIL
  local jobs_xcode_delta_file="$1" jobs_xcode_delta_start="$2" jobs_xcode_delta_end=""
  [[ -f "$jobs_xcode_delta_file" && "$jobs_xcode_delta_start" == <-> ]] || return 1
  jobs_xcode_delta_end="$(/usr/bin/stat -f '%z' "$jobs_xcode_delta_file")" || return 1
  (( jobs_xcode_delta_end >= jobs_xcode_delta_start )) || return 1
  (( jobs_xcode_delta_end > jobs_xcode_delta_start )) || return 0
  if (( ${+functions[jobs_prompt_filter]} )); then
    /usr/bin/tail -c "+$((jobs_xcode_delta_start + 1))" "$jobs_xcode_delta_file" | jobs_prompt_filter >&2
  else
    /usr/bin/tail -c "+$((jobs_xcode_delta_start + 1))" "$jobs_xcode_delta_file" >&2
  fi
}
# 六组路径按 Cleaner for Xcode 的公开功能核对；此实现独立编写，不依赖该应用。
jobs_xcode_interactive() {
  [[ -t 0 && -t 1 ]]
}
# 内核锁文件保留同一 inode；兼容链接使旧版 mkdir 锁在新版运行时同样生效。
jobs_xcode_acquire_lock() {
  local compatibility_lock="$1" guard="$1.flock" identity="" fd=""
  if [[ ! -e "$guard" && ! -L "$guard" ]]; then
    (umask 077; setopt NO_CLOBBER; : > "$guard") 2>/dev/null || true
  fi
  if [[ ! -f "$guard" || -L "$guard" || ! -O "$guard" ||
        "$(/usr/bin/stat -f '%Lp' "$guard" 2>/dev/null)" != 600 ]]; then
    print -u2 -r -- "无法使用 Xcode 清理锁文件：$guard"
    return 1
  fi
  identity="$(/usr/bin/stat -f '%d:%i' "$guard")" || return 1
  zmodload zsh/system || return 1
  if ! zsystem flock -t 0 -f fd "$guard"; then
    print -u2 -r -- "无法取得 Xcode 清理锁，请检查是否已有清理任务：$guard"
    return 1
  fi
  [[ ! -L "$guard" && "$(/usr/bin/stat -f '%d:%i' "$guard" 2>/dev/null)" == "$identity" ]] || return 1
  if ! /bin/link "$guard" "$compatibility_lock" 2>/dev/null; then
    if [[ ! -f "$compatibility_lock" || -L "$compatibility_lock" ||
          "$(/usr/bin/stat -f '%d:%i' "$compatibility_lock" 2>/dev/null)" != "$identity" ]]; then
      print -u2 -r -- "发现旧版 Xcode 清理锁或路径异常，已保留并停止扫描：$compatibility_lock"
      return 1
    fi
  fi
  lock_identity="$identity"
}
jobs_xcode_release_lock() {
  local compatibility_lock="$1" identity="$2"
  if [[ ! -L "$compatibility_lock" &&
        "$(/usr/bin/stat -f '%d:%i' "$compatibility_lock" 2>/dev/null)" == "$identity" ]]; then
    /bin/unlink "$compatibility_lock" 2>/dev/null
  fi
}
# 开发清理中的行式提示只接收显示后的输入。
jobs_xcode_read() {
  jobs_clean_prepare_line_prompt "$1" || return $?
  IFS= builtin read -r "?$REPLY" REPLY
}
# 只接受当前用户目录内的真实路径；逐层拒绝符号链接，不能用规范化掩盖越界。
jobs_xcode_safe_path() {
  emulate -L zsh
  local candidate="$1" current="${HOME:A}" part=""
  [[ -n "$HOME" && "$HOME" == /* && -d "$HOME" && ! -L "$HOME" && "$current" != / && "$candidate" == "$current/"* && "$candidate" != *[[:cntrl:]]* ]] || return 1
  local relative="${candidate#"$current/"}"
  for part in "${(@s:/:)relative}"; do
    [[ -n "$part" && "$part" != . && "$part" != .. ]] || return 1
    current+="/$part"
    [[ ! -L "$current" && -e "$current" ]] || return 1
  done
  [[ "${candidate:A}" == "$candidate" ]] || return 1
  [[ -O "$candidate" ]] && return 0
  # 仅允许从可控父目录隔离开发目录，不放宽归档、模拟器、工程根或废纸篓的所有权。
  [[ "${2:-}" == directory && -d "$candidate" && -O "${candidate:h}" && -w "${candidate:h}" &&
     "$(/usr/bin/stat -f '%u' "$candidate")" == 0 ]]
}
# 单独列出 Xcode 服务缓存与模拟器日志，避免常规全选绕过开发阶段选择。
jobs_xcode_auxiliary_cache_paths() {
  local library="${HOME:A}/Library"
  reply=("$library/Caches/com.apple.dt.Xcode"
         "$library/Caches/com.apple.dt.Xcode.ITunesSoftwareService" "$library/Logs/CoreSimulator")
}
# 这些目录只由前置六组的显式选择管理，后续宽范围开发 App 清理不能越过选择。
jobs_xcode_managed_path() {
  local candidate="$1" developer="${HOME:A}/Library/Developer" root=""
  local -a reply=()
  jobs_xcode_auxiliary_cache_paths
  for root in "$developer/Xcode/"{iOS,watchOS,tvOS,macOS,visionOS,xrOS}' DeviceSupport' \
      "$developer/CoreSimulator/Devices" "$developer/Xcode/UserData/Previews/Simulator Devices" \
      "$developer/Xcode/DerivedData" "$developer/Xcode/Archives" "$developer/CoreSimulator/Caches/dyld" \
      "${reply[@]}"; do
    [[ "$candidate" == "$root" || "$candidate" == "$root/"* ]] && return 0
  done
  return 1
}
jobs_xcode_identity() {
  /usr/bin/stat -f '%d:%i:%m:%c:%z' "$1"
}
# 元数据清单使用纳秒时间与 inode；不跟随子树链接，异盘挂载与读取失败均保留。
jobs_xcode_manifest() {
  local target="$1" output="$2" device="" raw="$2.raw"
  device="$(/usr/bin/stat -f '%d' "$target")" || return 1
  (builtin cd -P -- "$target" && /usr/bin/find -P . -xdev -exec /usr/bin/stat -f '%d:%i:%.9Fm:%.9Fc:%z:%p:%u:%g:%N' {} +) > "$raw" || return 1
  # 原位改名只改变根目录时间；子树的纳秒时间、大小、权限、属主和 inode 必须不变。
  /usr/bin/awk -F ':' -v OFS=':' -v device="$device" '$1 != device { bad=1 } $NF == "." {$3=0; $4=0} {print} END { exit bad }' "$raw" | LC_ALL=C /usr/bin/sort > "$output" || return 1
  /bin/rm -f -- "$raw"
}
# 防止用户缓存、其它工具的缓存及构建目录从上层覆盖默认或自定义 Pub 根。
jobs_clean_dart_protected_path() {
  local candidate="${1:A:l}" root=""
  [[ "$candidate/" == */.dart_tool/* || "$candidate/" == */.pub-cache/* ]] && return 0
  for root in "${HOME:A}/.pub-cache" "${PUB_CACHE:-}"; do
    [[ -n "$root" ]] || continue
    root="${root:A:l}"
    [[ "$candidate/" == "$root/"* || "$root/" == "$candidate/"* ]] && return 0
  done
  return 1
}
jobs_xcode_add() {
  local group="$1" kind="$2" target="$3" reference="${4:-}" label="${5:-}" identity="" size=""
  jobs_xcode_safe_path "$target" "$kind" || { print -u2 -r -- "保留链接、越界或不可读路径：$target"; return 0; }
  [[ -d "$target" && -r "$target" && -x "$target" ]] || return 0
  [[ "${target:t}" != .JobsXcodeClean.* || "$reference" == npm-residue ]] || return 0
  if [[ "$reference" != dart-pub ]] && jobs_clean_dart_protected_path "$target"; then
    return 0
  fi
  identity="$(jobs_xcode_identity "$target")" || return 1
  print -r -- "正在扫描 $group：${target#"${HOME:A}/"}"
  size="$(/usr/bin/du -skx "$target" 2>> "$xwork/scan.log")" || { print -u2 -r -- "无法完整统计，保留：$target"; return 0; }
  size="${size%%$'\t'*}"
  [[ "$size" == <-> ]] || return 1
  (( xcounter += 1 ))
  xpaths[$xcounter]="$target"
  xids[$xcounter]="$identity"
  xgroups[$xcounter]="$group"
  xkinds[$xcounter]="$kind"
  xrefs[$xcounter]="$reference"
  xsizes[$xcounter]="$size"
  xlabels[$xcounter]="${label:-${target#"${HOME:A}/"}}"
}
# 首轮仅预览占用量。选中后建立清单，进入确认前仍要求目录身份一致。
jobs_xcode_snapshot() {
  local index="$1" target="${xpaths[$1]}" identity="${xids[$1]}"
  if [[ "$identity" == missing ]]; then
    jobs_xcode_safe_path "${target:h}" && [[ ! -e "$target" && ! -L "$target" ]]
    return $?
  fi
  jobs_xcode_safe_path "$target" "${xkinds[$index]}" && [[ "$(jobs_xcode_identity "$target")" == "$identity" ]] || return 1
  if [[ "${xrefs[$index]}" == npm-residue ]]; then
    jobs_developer_npm_residue "$target" || return 1
  fi
  print -r -- "正在复核所选项目：${xlabels[$index]}"
  jobs_xcode_manifest "$target" "$xwork/manifest-$index" || return 1
  # 共享缓存也可能包含工程。Pub 包内自带的测试夹具只随显式深度清理处理。
  if [[ "${xrefs[$index]}" != dart-pub && "${xkinds[$index]}" == directory ]]; then
    local match=0
    LC_ALL=C /usr/bin/grep -Ei '/\.(dart_tool|pub-cache)(/|$)' "$xwork/manifest-$index" >/dev/null || match=$?
    if (( match != 1 )); then
      print -u2 -r -- "发现 Dart 依赖目录或无法核验清单，整项保留：$target"
      return 1
    fi
  fi
  if [[ "${xkinds[$index]}" == directory ]]; then
    xroot[$index]=user
    local root_dir=""
    root_dir="$(jobs_xcode_root_directory "$target")" || return 1
    if [[ -n "$root_dir" ]]; then
      jobs_xcode_check_root_tree "$target" || return 1
      xroot[$index]=pending
    fi
  fi
  jobs_xcode_safe_path "$target" "${xkinds[$index]}" && [[ "$(jobs_xcode_identity "$target")" == "$identity" ]]
}
# 删除需要父目录写权限，单个 root 文件或普通删除错误不触发 sudo。
jobs_xcode_root_directory() {
  /usr/bin/find -P -x "$1" -type d -uid 0 ! -empty ! -exec /bin/test -w {} \; -print -quit
}
# 管理员删除仅处理本用户与 root 的普通目录和独占文件，不接受链接、设备或混入的其他用户。
jobs_xcode_check_root_tree() {
  local target="$1" unsafe=""
  [[ -O "${target:h}" && -w "${target:h}" ]] || return 1
  unsafe="$(/usr/bin/find -P -x "$target" \( ! -type d ! -type f -o -type f -links +1 \
    -o ! -uid "$EUID" ! -uid 0 -o -name '*[[:cntrl:]]*' \) -print -quit)" || return 1
  [[ -z "$unsafe" ]] || { print -u2 -r -- "不对链接、特殊文件或未知属主使用 sudo，已保留：${(V)unsafe}"; return 1; }
}
# 整组只在最终选择之后申请一次，口令由 sudo 直接在终端读取，认证后仍需复检。
jobs_xcode_confirm_root_items() {
  local index="" REPLY="" decision=skip
  local -a pending=()
  for index in "$@"; do
    [[ "${xroot[$index]:-}" == pending ]] && pending+=("$index")
  done
  (( ${#pending} )) || return 0
  print -r -- '以下项目中有 root 拥有的目录，当前账号无法写入。使用 sudo 将永久删除所列项目，无法撤销。'
  for index in "${pending[@]}"; do
    print -r -- "  ${xpaths[$index]}"
  done | /usr/bin/tee "$xwork/sudo-selected.txt" || return 1
  jobs_xcode_interactive || return 130
  jobs_xcode_read '允许 sudo 清理以上项目？[输入大写 YES 确认 / 回车或其他输入保留]：' || return 130
  if [[ "$REPLY" == YES ]]; then
    if ! /usr/bin/sudo -v; then
      print -r -- 'sudo 认证失败，尚未移动或删除上述目录。' | /usr/bin/tee -a "$xwork/action.log" >&2
      return 1
    fi
    decision=authorized
  fi
  for index in "${pending[@]}"; do
    xroot[$index]="$decision"
  done
  return 0
}
# 只把本次复核成功的项目送到最终确认页。
jobs_xcode_prepare_selection() {
  local index="" code=0 result=0
  for index in ${(on)${(k)xselected}}; do
    code=0
    jobs_xcode_snapshot "$index" || code=$?
    case "$code" in
      0) ;;
      129|130|143) return "$code" ;;
      *)
        unset "xselected[$index]"
        print -u2 -r -- "所选项目已变化或无法完整复核，保留：${xpaths[$index]}"
        result=1
        ;;
    esac
  done
  return "$result"
}
# simctl 每次只操作显式设备集与精确 UUID；不执行 delete all / unavailable / runtime。
jobs_xcode_simctl() (
  local set_path="$1" pid="" result=0 deadline=$((SECONDS + 30))
  shift
  [[ -n "$xsimctl" && -x "$xsimctl" ]] || return 127
  trap '[[ -z "$pid" ]] || /bin/kill -KILL "$pid" 2>/dev/null' EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  trap 'exit 129' HUP
  "$xsimctl" --set "$set_path" "$@" &
  pid=$!
  while /bin/kill -0 "$pid" 2>/dev/null; do
    if (( SECONDS >= deadline )); then
      /bin/kill -KILL "$pid" 2>/dev/null || true
      wait "$pid" 2>/dev/null || true
      pid=""
      return 124
    fi
    /bin/sleep 0.1
  done
  wait "$pid" || result=$?
  pid=""
  return "$result"
)
jobs_xcode_device_rows() {
  /usr/bin/osascript -l JavaScript - "$1" "$2" <<'JOBS_XCODE_JSON'
ObjC.import('Foundation');
function run(argv) {
  const source = $.NSString.stringWithContentsOfFileEncodingError(argv[0], $.NSUTF8StringEncoding, null);
  const payload = JSON.parse(ObjC.unwrap(source));
  if (!payload || !payload.devices || Array.isArray(payload.devices) || typeof payload.devices !== 'object') throw new Error('设备清单无效');
  const rows = [], seen = {};
  Object.keys(payload.devices).forEach(function(runtime) {
    if (!Array.isArray(payload.devices[runtime])) throw new Error('设备分组无效');
    payload.devices[runtime].forEach(function(device) {
      if (!device || typeof device.udid !== 'string' || !/^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(device.udid) || seen[device.udid] ||
          typeof device.name !== 'string' || /[\x00-\x1f\x7f]/.test(device.name) ||
          typeof device.state !== 'string' || /[\x00-\x1f\x7f]/.test(device.state) || !device.state ||
          (device.dataPath !== undefined && device.dataPath !== argv[1] + '/' + device.udid + '/data')) throw new Error('设备身份或路径不可靠');
      seen[device.udid] = true;
      rows.push([device.udid, device.state, device.name].join('\t'));
    });
  });
  return rows.join('\n');
}
JOBS_XCODE_JSON
}
jobs_xcode_add_missing_device() {
  local group="$1" set_path="$2" uuid="$3" label="$4" target="$2/$3"
  jobs_xcode_safe_path "$set_path" || return 1
  [[ ! -e "$target" && ! -L "$target" ]] || return 1
  (( xcounter += 1 ))
  xpaths[$xcounter]="$target"
  xids[$xcounter]=missing
  xgroups[$xcounter]="$group"
  xkinds[$xcounter]=orphan
  xrefs[$xcounter]="$uuid"
  xsizes[$xcounter]=0
  xlabels[$xcounter]="$label / $uuid [实体缺失的残留登记]"
}
jobs_xcode_scan_devices() {
  local group="$1" set_path="$2" uuid="" state="" name="" code=0 predicate=0 kind=""
  [[ -d "$set_path" ]] || return 0
  jobs_xcode_safe_path "$set_path" || return 1
  [[ -n "$xsimctl" ]] || { print -r -- "$group：simctl 不可用，保留此组。"; return 0; }
  jobs_xcode_simctl "$set_path" list devices --json > "$xwork/devices.json" 2>> "$xwork/scan.log" || code=$?
  (( code == 0 )) || return "$code"
  jobs_xcode_device_rows "$xwork/devices.json" "$set_path" > "$xwork/devices.rows" || return 1
  while IFS=$'\t' read -r uuid state name; do
    [[ -n "$uuid" ]] || continue
    if [[ "$state" != Shutdown ]]; then
      (( xprotected += 1 ))
      print -r -- "保留正在运行或状态未稳定的设备：$name / $uuid [$state] · $group" |
        /usr/bin/tee -a "$xwork/scan.log" || return 1
      continue
    fi
    kind=simulator
    if [[ "$group" == Simulators ]]; then
      predicate=0
      jobs_clean_simulator_missing "$set_path" "$uuid" || predicate=$?
      case "$predicate" in
        0)
          if [[ ! -e "$set_path/$uuid" && ! -L "$set_path/$uuid" ]]; then
            jobs_xcode_add_missing_device "$group" "$set_path" "$uuid" "$name" || return $?
            continue
          fi
          kind=orphan
          name+=" [缺少 device.plist 的残留登记]"
          ;;
        1) ;;
        *) print -u2 -r -- "设备路径不可靠，保留：$uuid"; continue ;;
      esac
    fi
    jobs_xcode_add "$group" "$kind" "$set_path/$uuid" "$uuid" "$name / $uuid [$state]" || return $?
  done < "$xwork/devices.rows"
}
jobs_xcode_scan() {
  local developer="${HOME:A}/Library/Developer" root="" child="" date_dir="" parent=""
  local group="" code=0 result=0
  local -a reply=()
  for root in "$developer/Xcode/"{iOS,watchOS,tvOS,macOS,visionOS,xrOS}' DeviceSupport'; do
    [[ -e "$root" ]] || continue
    jobs_xcode_safe_path "$root" || return 1
    for child in "$root"/*(ND); do
      jobs_xcode_add 'Device Support' directory "$child" || return $?
    done
  done
  root="$developer/Xcode/DerivedData"
  if [[ -e "$root" ]]; then
    jobs_xcode_safe_path "$root" || return 1
    for child in "$root"/*(ND); do
      jobs_xcode_add DerivedData directory "$child" || return $?
    done
  fi
  root="$developer/Xcode/Archives"
  if [[ -e "$root" ]]; then
    jobs_xcode_safe_path "$root" || return 1
    for date_dir in "$root"/*(N/); do
      jobs_xcode_safe_path "$date_dir" || return 1
      for child in "$date_dir"/*.xcarchive(N/); do
        jobs_xcode_add Archives archive "$child" || return $?
      done
    done
  fi
  root="$developer/CoreSimulator/Caches/dyld"
  if [[ -e "$root" ]]; then
    jobs_xcode_safe_path "$root" || return 1
    for parent in "$root"/*(N/); do
      jobs_xcode_safe_path "$parent" || return 1
      for child in "$parent"/*(N/); do
        jobs_xcode_add Caches directory "$child" || return $?
      done
    done
  fi
  jobs_xcode_auxiliary_cache_paths
  for root in "${reply[@]}"; do
    if [[ "$root" == */Logs/CoreSimulator ]]; then
      [[ -d "$root" ]] || continue
      jobs_xcode_add Caches directory "$root" || return $?
    else
      # 保留 Xcode 和下载服务可能正在使用的 URL 缓存数据库。
      for child in "$root/fsCachedData" "$root/TestReport"; do
        [[ -d "$child" ]] || continue
        jobs_xcode_add Caches directory "$child" || return $?
      done
    fi
  done
  for group in Simulators 'SwiftUI Previews'; do
    case "$group" in
      Simulators) root="$developer/CoreSimulator/Devices" ;;
      *) root="$developer/Xcode/UserData/Previews/Simulator Devices" ;;
    esac
    [[ -d "$root" ]] || continue
    print -r -- "正在查询 $group 设备登记…"
    code=0
    jobs_xcode_scan_devices "$group" "$root" || code=$?
    case "$code" in
      0) ;;
      129|130|143) return "$code" ;;
      *) jobs_prompt_output print -u2 -r -- "$group 查询未完成（退出码 $code），其它组仍可选择。诊断：$xwork/scan.log"; result=1 ;;
    esac
  done
  return "$result"
}
# 用隐藏的 ALL 标识判断操作行，搜索后排在首位的普通项仍只切换勾选。
jobs_clean_pick_rows() {
  local picker="$1"
  shift
  FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE='' FZF_DEFAULT_COMMAND='' "$picker" \
    --multi --no-sort --reverse --delimiter=$'\t' --with-nth=2.. --with-shell='/bin/sh -c' \
    --bind='load:pos(1),up:up,down:down,tab:down,shift-tab:up' \
    --bind='enter:transform:if [ x{1} = xALL ]; then echo clear-multi+accept-non-empty; else echo toggle; fi' \
    --bind='space:transform:if [ x{1} = xALL ]; then echo clear-multi+accept-non-empty; else echo accept-non-empty; fi' \
    --footer='全选行按回车或空格直接提交；单项回车勾选/取消，空格提交已选，未勾选则取当前行' "$@"
}
# 将本组全选或单项编号映射到本轮扫描清单。
jobs_xcode_pick_group() {
  local group="$1" index="" picked="" line="" key="" found=0
  local -a indices=()
  for index in ${(on)${(k)xpaths}}; do
    [[ "${xgroups[$index]}" == "$group" ]] && indices+=("$index")
  done
  (( ${#indices} )) || { print -r -- "$group：无符合清理条件的候选，已跳过。"; return 0; }
  {
    print -r -- $'ALL\t全选当前组（ALL）'
    for index in "${indices[@]}"; do
      print -r -- "$index"$'\t'"${xsizes[$index]} KiB"$'\t'"${xlabels[$index]}"
    done
    print -r -- $'SKIP\t跳过当前组'
  } > "$xwork/picker.rows" || return 1
  picked="$(jobs_clean_pick_rows "$xfzf" --bind='esc:abort,left:abort' \
    --header="$group：↑↓/Tab 移动；全选按回车或空格；单项回车勾选，空格确认；Esc/← 取消整个阶段" \
    --prompt="$group > " < "$xwork/picker.rows")" || return 130
  [[ -n "$picked" ]] || return 130
  [[ "$picked" != SKIP$'\t'* && "$picked" != *$'\n'SKIP$'\t'* ]] || return 0
  while IFS= read -r line; do
    key="${line%%$'\t'*}"
    if [[ "$key" == ALL ]]; then
      for index in "${indices[@]}"; do xselected[$index]=1; done
      return 0
    fi
    [[ "$key" == <-> && -n "${xpaths[$key]:-}" && "${xgroups[$key]}" == "$group" ]] || return 1
    xselected[$key]=1
  done <<< "$picked"
}
# 固定工作目录后再复检。管理员命令只接收当前私有隔离目录内的固定名称，不解析外层路径。
jobs_xcode_remove_payload() (
  local index="$1" staging="$2" staging_id="$3" tree=./payload payload_id=""
  jobs_xcode_safe_path "$staging" && builtin cd -P -- "$staging" || return 1
  [[ -O . && "$(/usr/bin/stat -f '%d:%i:%Lp' .)" == "${staging_id}:700" &&
     -d ./payload && ! -L ./payload ]] || return 1
  payload_id="$(/usr/bin/stat -f '%d:%i' ./payload)" || return 1
  [[ "${xrefs[$index]}" != npm-residue ]] || tree=.
  if [[ "${xroot[$index]:-}" == authorized || "$tree" == . ]]; then
    jobs_xcode_manifest "$tree" "$xwork/pinned-$index" &&
      /usr/bin/cmp -s "$xwork/manifest-$index" "$xwork/pinned-$index" || return 1
  fi
  if [[ "${xroot[$index]:-}" == authorized ]]; then
    jobs_xcode_check_root_tree "$tree" || return 1
    print -r -- "已授权 sudo，清理已复核的隔离内容：$staging/payload"
    # sudo 策略可能另设工作目录，提权后只接受刚刚核验过的两个设备号与 inode。
    /usr/bin/sudo -n /bin/sh -p -c '
      [ -d ./payload ] && [ ! -L ./payload ] &&
        [ "$(/usr/bin/stat -f %d:%i .)" = "$1" ] &&
        [ "$(/usr/bin/stat -f %d:%i ./payload)" = "$2" ] ||
        { echo "隔离目录或 payload 身份变化，取消管理员删除。" >&2; exit 1; }
      exec /bin/rm -rx -- ./payload
    ' jobs-clean "$staging_id" "$payload_id" </dev/null || return $?
  else
    /bin/rm -rfx -- ./payload || return $?
  fi
  [[ ! -e ./payload && ! -L ./payload ]]
)
# 普通目录先原位改名隔离，再复检身份；归档保留在私有废纸篓，其它项明确不可逆。
jobs_xcode_execute_path() {
  local index="$1" target="${xpaths[$1]}" identity="" staged="" staging="" parent="" trash="" comparison=0
  local staging_id="" code=0
  if [[ "${xrefs[$index]}" != dart-pub ]] && jobs_clean_dart_protected_path "$target"; then
    print -u2 -r -- "已保留 Dart 依赖目录：$target"
    return 1
  fi
  [[ "${xroot[$index]:-user}" == (user|authorized) ]] || return 1
  jobs_xcode_safe_path "$target" "${xkinds[$index]}" || return 1
  identity="$(jobs_xcode_identity "$target")" || return 1
  if [[ "$identity" != "${xids[$index]}" ]]; then
    if [[ "${xgroups[$index]}" == DerivedData && "${identity%:*:*:*}" == "${xids[$index]%:*:*:*}" ]]; then
      print -u2 -r -- "目录元数据已变化，暂缓清理：$target"
      return 75
    fi
    print -u2 -r -- "候选已变化，保留：$target"
    return 1
  fi
  jobs_xcode_manifest "$target" "$xwork/recheck-$index" || return 1
  /usr/bin/cmp -s "$xwork/manifest-$index" "$xwork/recheck-$index" || comparison=$?
  if (( comparison == 1 )); then
    print -u2 -r -- "内容或元数据已变化，保留：$target"
    [[ "${xgroups[$index]}" != DerivedData ]] || return 75
    return 1
  fi
  (( comparison == 0 )) || { print -u2 -r -- "无法比较复检清单，保留：$target"; return 1; }
  if [[ "${xrefs[$index]}" == npm-residue ]]; then
    # 旧目录本身就是隔离区，失败时保留原名，避免再嵌套一层。
    jobs_developer_npm_residue "$target" || return 1
    staging_id="${identity%:*:*:*}"
    jobs_xcode_remove_payload "$index" "$target" "$staging_id" || return $?
    [[ "$(/usr/bin/stat -f '%d:%i' "$target")" == "$staging_id" ]] && /bin/rmdir -- "$target" || return 1
    print -r -- "已删除 npm 清理残留：$target"
    return 0
  fi
  parent="${target:h}"
  staging="$(/usr/bin/mktemp -d "$parent/.JobsXcodeClean.XXXXXXXX")" || return 1
  staging_id="$(/usr/bin/stat -f '%d:%i' "$staging")" || return 1
  staged="$staging/payload"
  jobs_xcode_safe_path "$target" "${xkinds[$index]}" && [[ "$(jobs_xcode_identity "$target")" == "$identity" ]] || { /bin/rmdir "$staging"; return 1; }
  /bin/mv -n -- "$target" "$staged" || { /bin/rmdir "$staging"; return 1; }
  [[ ! -e "$target" && ! -L "$target" && -d "$staged" && ! -L "$staged" && "$(/usr/bin/stat -f '%d:%i' "$staged")" == "${identity%%:*}:${${identity#*:}%%:*}" ]] || { print -u2 -r -- "隔离后身份异常，保留：$staging"; return 1; }
  if ! jobs_xcode_manifest "$staged" "$xwork/staged-$index" || ! /usr/bin/cmp -s "$xwork/manifest-$index" "$xwork/staged-$index"; then
    [[ -e "$target" || -L "$target" ]] || /bin/mv -n -- "$staged" "$target"
    /bin/rmdir -- "$staging" 2>/dev/null || true
    print -u2 -r -- "隔离后内容已变化，已保留原路径或隔离目录：$staging"
    return 1
  fi
  if [[ "${xkinds[$index]}" == archive ]]; then
    trash="${HOME:A}/.Trash"
    if ! jobs_xcode_safe_path "$trash" || [[ ! -d "$trash" || ! -w "$trash" ]]; then
      [[ -e "$target" || -L "$target" ]] || /bin/mv -n -- "$staged" "$target"
      /bin/rmdir "$staging" 2>/dev/null || true
      return 1
    fi
    [[ -n "$xrecovery" ]] || xrecovery="$(/usr/bin/mktemp -d "$trash/JobsXcodeClean-Archives.XXXXXXXX")" || return 1
    jobs_xcode_safe_path "$xrecovery" || return 1
    /bin/mv -n -- "$staged" "$xrecovery/$index-${target:t}" || return 1
    print -r -- "归档可恢复（尚未释放容量）：$xrecovery/$index-${target:t}"
  else
    jobs_xcode_remove_payload "$index" "$staging" "$staging_id" || code=$?
    if (( code )); then
      if [[ ! -e "$target" && ! -L "$target" && ! -L "$staged" &&
            "$(/usr/bin/stat -f '%d:%i' "$staging")" == "$staging_id" &&
            "$(/usr/bin/stat -f '%d:%i' "$staged")" == "${identity%:*:*:*}" ]] &&
         /bin/mv -n -- "$staged" "$target" && /bin/rmdir -- "$staging"; then
        print -u2 -r -- "清理未完成，剩余内容已移回：$target"
      else
        print -u2 -r -- "清理未完成，请检查隔离目录：$staging"
      fi
      return "$code"
    fi
    print -r -- "已删除：$target"
  fi
  /bin/rmdir -- "$staging"
}
# 孤儿登记沿用本脚本原有完整保全流程；通用平台解析器先校验全部 JSON，再仅输出选中的 UUID。
jobs_xcode_execute_orphan() (
  emulate -L zsh
  setopt PIPE_FAIL
  local index="$1" target="${xpaths[$1]}" set_path="${xpaths[$1]:h}"
  local JOBS_XCODE_ORPHAN_UUID="${xrefs[$1]}" JOBS_XCODE_ORPHAN_CANCEL=0 JOBS_CLEAN_CONFIRMED=1 LOG_FILE="$xwork/action.log" result=0
  [[ "$JOBS_XCODE_ORPHAN_UUID" =~ '^[[:xdigit:]]{8}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{12}$' ]] || return 1
  if [[ "${xids[$index]}" == missing ]]; then
    jobs_xcode_safe_path "$set_path" || return 1
    [[ ! -e "$target" && ! -L "$target" ]] || return 1
  else
    jobs_xcode_safe_path "$target" || return 1
    [[ "$(jobs_xcode_identity "$target")" == "${xids[$index]}" ]] || return 1
    jobs_xcode_manifest "$target" "$xwork/orphan-check-$index" || return 1
    /usr/bin/cmp -s "$xwork/manifest-$index" "$xwork/orphan-check-$index" || return 1
  fi
  jobs_clean_simulator_missing "$set_path" "$JOBS_XCODE_ORPHAN_UUID" || return 1
  (( ${+functions[jobs_clean_simulator_rows]} && ${+functions[jobs_clean_simctl]} && ${+functions[jobs_clean_orphaned_simulators]} )) || return 1
  functions[jobs_xcode_legacy_device_rows]="${functions[jobs_xcode_device_rows]}"
  functions[jobs_xcode_legacy_simctl]="${functions[jobs_clean_simctl]}"
  jobs_clean_simulator_rows() {
    emulate -L zsh
    setopt PIPE_FAIL
    jobs_xcode_legacy_device_rows "$@" | /usr/bin/awk -F '\t' -v uuid="$JOBS_XCODE_ORPHAN_UUID" '$1 == uuid {if ($2 != "Shutdown") exit 1; print}'
  }
  jobs_clean_simctl() {
    local code=0
    [[ "${2:-}" != shutdown ]] || return 1
    jobs_xcode_legacy_simctl "$@" || code=$?
    case "$code" in 129|130|143) JOBS_XCODE_ORPHAN_CANCEL="$code" ;; esac
    return "$code"
  }
  jobs_clean_orphaned_simulators || result=$?
  (( JOBS_XCODE_ORPHAN_CANCEL == 0 )) || return "$JOBS_XCODE_ORPHAN_CANCEL"
  return "$result"
)
jobs_xcode_execute_simulator() {
  local index="$1" target="${xpaths[$1]}" uuid="${xrefs[$1]}" set_path="${xpaths[$1]:h}"
  jobs_xcode_safe_path "$target" || return 1
  [[ "$(jobs_xcode_identity "$target")" == "${xids[$index]}" ]] || return 1
  jobs_xcode_manifest "$target" "$xwork/recheck-$index" || return 1
  /usr/bin/cmp -s "$xwork/manifest-$index" "$xwork/recheck-$index" || return 1
  jobs_xcode_simctl "$set_path" list devices --json > "$xwork/check.json" 2>> "$xwork/action.log" || return $?
  jobs_xcode_device_rows "$xwork/check.json" "$set_path" > "$xwork/check.rows" || return 1
  if ! /usr/bin/grep -Fq -- "$uuid"$'\tShutdown\t' "$xwork/check.rows"; then
    print -u2 -r -- "设备已启动、状态未稳定或登记已变化，保留：$uuid"
    return 1
  fi
  jobs_xcode_safe_path "$target" || return 1
  [[ "$(jobs_xcode_identity "$target")" == "${xids[$index]}" ]] || return 1
  jobs_xcode_simctl "$set_path" delete "$uuid" >> "$xwork/action.log" 2>&1 || return $?
  jobs_xcode_simctl "$set_path" list devices --json > "$xwork/check.json" 2>> "$xwork/action.log" || return $?
  jobs_xcode_device_rows "$xwork/check.json" "$set_path" > "$xwork/check.rows" || return 1
  ! /usr/bin/grep -q -- "^$uuid"$'\t' "$xwork/check.rows" || return 1
  print -r -- "已注销设备（数据不可恢复）：$uuid"
}
# 执行单项并显示本次追加的诊断，保留真实操作状态。
jobs_xcode_execute_index() {
  local index="$1" code=0 action_log_start=0
  if [[ "${xroot[$index]:-}" == skip ]]; then
    print -r -- "未授权 sudo，已保留：${xpaths[$index]}" | /usr/bin/tee -a "$xwork/action.log"
    return 0
  fi
  print -r -- "正在核对并清理 ${xgroups[$index]}：${xlabels[$index]}"
  if [[ -f "$xwork/action.log" ]]; then
    action_log_start="$(/usr/bin/stat -f '%z' "$xwork/action.log")" || return 1
  fi
  if [[ "${xkinds[$index]}" == orphan ]]; then
    jobs_xcode_execute_orphan "$index" >> "$xwork/action.log" 2>&1 || code=$?
  elif [[ "${xkinds[$index]}" == simulator ]]; then
    jobs_xcode_execute_simulator "$index" >> "$xwork/action.log" 2>&1 || code=$?
  else
    jobs_xcode_execute_path "$index" >> "$xwork/action.log" 2>&1 || code=$?
  fi
  if (( code == 75 )) && [[ "${xgroups[$index]}" != DerivedData ]]; then
    code=1
  fi
  if (( code == 0 )); then
    print -r -- "✓ ${xgroups[$index]}：${xlabels[$index]}"
  else
    jobs_xcode_show_log_delta "$xwork/action.log" "$action_log_start" ||
      print -u2 -r -- "无法显示本次详细诊断，请查看：$xwork/action.log"
    case "$code" in
      75|129|130|143) ;;
      *) jobs_prompt_output print -u2 -r -- "✗ 保留或未完成：${xpaths[$index]}（退出码 $code）；详情：$xwork/action.log" ;;
    esac
  fi
  return "$code"
}
# 对同一目录重新采集清单，展示当前范围，重新确认后仅重试一次。
jobs_xcode_retry_changed_derived_data() {
  local index="" target="" identity="" old_identity="" before=0 code=0 result=0
  local -a retry_indices=()
  print -r -- '正在重新核对已选且发生变化的 DerivedData，核对完成后可确认继续清理。'
  for index in "$@"; do
    target="${xpaths[$index]}"
    old_identity="${xids[$index]}"
    before="$xcounter"
    if jobs_xcode_safe_path "$target" directory &&
       identity="$(jobs_xcode_identity "$target")" &&
       [[ "${identity%:*:*:*}" == "${old_identity%:*:*:*}" ]] &&
       jobs_xcode_add DerivedData directory "$target" &&
       (( xcounter > before )) && [[ "${xids[$xcounter]}" == "$identity" ]] &&
       jobs_xcode_snapshot "$xcounter"; then
      retry_indices+=("$xcounter")
    else
      print -u2 -r -- "目录身份变化或无法重新核验，保留：$target"
      result=1
    fi
  done
  (( ${#retry_indices} )) || return 1
  print -r -- '以下 DerivedData 已重新核对。请先结束相关构建、测试或调试。继续清理将永久删除所列目录，Xcode 可重新生成缓存。'
  for index in "${retry_indices[@]}"; do
    print -r -- "DerivedData | ${xsizes[$index]} KiB | ${xpaths[$index]}"
  done | /usr/bin/tee "$xwork/derived-data-retry.txt" || return 1
  jobs_clean_read_selection_review '继续清理以上 DerivedData？[回车继续清理 / 输入任意字符后回车保留 / Esc 或 Ctrl+C 取消]：' || code=$?
  case "$code" in
    0) ;;
    129|130|143) return "$code" ;;
    *) return 1 ;;
  esac
  jobs_xcode_confirm_root_items "${retry_indices[@]}" || return $?
  for index in "${retry_indices[@]}"; do
    code=0
    jobs_xcode_execute_index "$index" || code=$?
    case "$code" in
      129|130|143) return "$code" ;;
      75) print -u2 -r -- "再次复检时仍有变化，本轮保留：${xpaths[$index]}"; result=1 ;;
      0) ;;
      *) result=1 ;;
    esac
  done
  return "$result"
}
# 私有状态 3 表示成功结束且有扫描时受保护的设备，由阶段编排器转成提示。
jobs_xcode_stage_result() {
  local result="$1"
  (( result == 0 )) || return "$result"
  (( xprotected == 0 )) || return 3
  return 0
}
# 逐组选择、确认与执行，保留开发阶段的实际结果。
jobs_clean_xcode_stage() (
  emulate -L zsh
  setopt NO_NOMATCH PIPE_FAIL
  local REPLY="" xwork="" xsimctl="" xfzf="" index="" group="" code=0 result=0 xrecovery="" lock="" lock_identity=""
  local -i xcounter=0 xprotected=0 scan_started=0 total_kib=0
  local -a changed_derived_data=()
  local -A xroot=()
  local -A xpaths=() xids=() xgroups=() xkinds=() xrefs=() xsizes=() xlabels=() xselected=()
  print -r -- 'Xcode 六组清理：Device Support / Simulators / SwiftUI Previews / DerivedData / Archives / Caches。'
  print -r -- '回车进入扫描和选择。Xcode 和 iOS 模拟器可以保持打开，运行中的设备会保留。'
  print -r -- '输入任意字符后回车跳过本阶段。EOF / Ctrl+C 取消。'
  print -r -- '最终范围回车确认清理，左方向键返回重选，任意非空输入跳过本阶段；失败仍进入常规清理，最终汇总未完成状态。'
  jobs_xcode_interactive || { print -u2 '无交互终端，未扫描或清理。'; return 130; }
  jobs_xcode_read '是否进入 Xcode 清理？[回车继续 / 其它输入跳过]：' || return 130
  [[ -z "$REPLY" ]] || { print -r -- '已跳过 Xcode 阶段；未扫描。'; return 0; }
  [[ -n "$HOME" && "$HOME" == /* && -d "$HOME" && ! -L "$HOME" && "${HOME:A}" != / ]] || return 1
  xfzf="$(command -v fzf 2>/dev/null)" || { print -u2 '需要健康的 fzf，请先安装后重试；未扫描或删除。'; return 1; }
  "$xfzf" --version >/dev/null 2>&1 || return 1
  lock="${TMPDIR:-/tmp}/JobsXcodeCleanup-${UID}.lock"
  jobs_xcode_acquire_lock "$lock" || return 1
  trap 'jobs_xcode_release_lock "$lock" "$lock_identity" || true' EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  trap 'exit 129' HUP
  xwork="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/JobsXcodeCleanup.XXXXXXXX")" || return 1
  print -r -- "Xcode 本次日志／清单：$xwork"
  while true; do
    xpaths=() xids=() xgroups=() xkinds=() xrefs=() xsizes=() xlabels=()
    xcounter=0 xprotected=0 total_kib=0 result=0 code=0
    scan_started="$SECONDS"
    xsimctl=""
    if [[ -d "$HOME/Library/Developer/CoreSimulator/Devices" ||
          -d "$HOME/Library/Developer/Xcode/UserData/Previews/Simulator Devices" ]]; then
      xsimctl="$(/usr/bin/xcrun --find simctl 2>/dev/null)" || xsimctl=""
    fi
    jobs_xcode_scan || code=$?
    case "$code" in
      129|130|143) return "$code" ;;
      0) ;;
      *)
        print -u2 -r -- "部分 Xcode 范围未完成扫描，仍可选择已核验的候选。诊断：$xwork"
        result=1
        ;;
    esac
    for index in "${(@k)xpaths}"; do
      (( total_kib += xsizes[$index] ))
    done
    printf 'Xcode 预览完成：可清理 %d 项，约 %.2f GiB（磁盘占用估算），用时 %d 秒。选中后生成复检清单。\n' \
      "$xcounter" "$(( total_kib / 1048576.0 ))" "$(( SECONDS - scan_started ))"
    (( xprotected > 0 )) || break
    print -r -- "扫描时保留 $xprotected 个正在运行或状态未稳定的模拟器设备。需清理时，请先手动关机。"
    jobs_xcode_read '是否重新扫描 Xcode？[回车沿用当前清单 / R 后回车重新扫描]：' || return 130
    [[ "$REPLY" == [rR] ]] || break
  done
  while true; do
    xselected=()
    for group in 'Device Support' Simulators 'SwiftUI Previews' DerivedData Archives Caches; do
      jobs_xcode_pick_group "$group" || return $?
    done
    if (( ${#xselected} == 0 )); then
      print -r -- 'Xcode 本轮没有选中项目，未执行清理。'
      jobs_xcode_stage_result "$result"
      return $?
    fi
    code=0
    jobs_xcode_prepare_selection || code=$?
    case "$code" in
      129|130|143) return "$code" ;;
      0) ;;
      *) result=1 ;;
    esac
    if (( ${#xselected} == 0 )); then
      print -r -- 'Xcode 所选项目均未通过复检，未执行清理。'
      return "$result"
    fi
    print -r -- '最终范围如下；除 Archives 进入废纸篓可恢复外，所选目录与模拟器数据会永久删除。'
    print -r -- '删除 Device Support 后调试需重新准备；DerivedData/缓存需重建；模拟器已安装App与数据不可恢复，Runtime保留。'
    print -r -- '请先完成所选工程正在进行的构建、测试或调试。脚本会保留复检发现变化的项目。'
    for index in ${(on)${(k)xselected}}; do
      print -r -- "${xgroups[$index]} | ${xsizes[$index]} KiB | ${xpaths[$index]}"
    done | /usr/bin/tee "$xwork/selected.txt" || return 1
    code=0
    jobs_clean_read_selection_review '确认仅执行以上 Xcode 范围？[回车确认清理 / ← 返回重选 / 任意字符后回车跳过 / Esc 或 Ctrl+C 取消]：' || code=$?
    case "$code" in
      0) break ;;
      2)
        print -r -- '已取消本次 Xcode 清理，继续常规清理；未删除所选项目。'
        jobs_xcode_stage_result 0
        return $?
        ;;
      20) : > "$xwork/selected.txt" || return 1 ;;
      *) return "$code" ;;
    esac
  done
  jobs_xcode_confirm_root_items ${(on)${(k)xselected}} || return $?
  for index in ${(on)${(k)xselected}}; do
    code=0
    jobs_xcode_execute_index "$index" || code=$?
    case "$code" in
      129|130|143) return "$code" ;;
      75) changed_derived_data+=("$index") ;;
      0) ;;
      *) result=1 ;;
    esac
  done
  if (( ${#changed_derived_data} )); then
    code=0
    jobs_xcode_retry_changed_derived_data "${changed_derived_data[@]}" || code=$?
    case "$code" in
      129|130|143) return "$code" ;;
      0) ;;
      *) result=1 ;;
    esac
  fi
  jobs_prompt_output print -r -- "Xcode 阶段退出码：$result；日志：$xwork/action.log"
  [[ -z "$xrecovery" ]] || print -r -- "Archives 恢复目录：$xrecovery（未清空废纸篓，不算立即释放空间）"
  jobs_xcode_stage_result "$result"
)
# END JOBS_XCODE_CLEANUP_PHASE
# BEGIN JOBS_EMULATOR_CLEANUP_PHASE
# 模拟器只处理已登记的本地文件；保守校验父路径、文件类型和硬链接。
jobs_emulator_safe_path() {
  local target="$1"
  [[ "$target" == /* && "$target" != / && "$target" != *[[:cntrl:]]* &&
     -e "$target" && ! -L "$target" && -O "$target" && "${target:A}" == "$target" ]]
}

jobs_emulator_file_stamp() {
  local target="$1" details=""
  jobs_emulator_safe_path "$target" && [[ -f "$target" && -r "$target" ]] || return 1
  details="$(/usr/bin/stat -f '%l:%d:%i:%z:%.9Fm:%.9Fc:%f' "$target")" || return 1
  [[ "$details" == 1:* ]] || return 1
  print -r -- "$details"
}

jobs_emulator_ini_value() {
  local config="$1" key="$2"
  /usr/bin/awk -v key="$key" '
    { sub(/\r$/, ""); equal=index($0,"="); if(!equal) next;
      name=substr($0,1,equal-1); sub(/^[[:space:]]+/,"",name); sub(/[[:space:]]+$/,"",name);
      if(name==key) { value=substr($0,equal+1); sub(/^[[:space:]]+/,"",value); found++; } }
    END { if(found>1) exit 1; if(found==1) print value }
  ' "$config"
}

jobs_emulator_android_roots() {
  local -a roots=("${ANDROID_AVD_HOME:-}" "${ANDROID_USER_HOME:+$ANDROID_USER_HOME/avd}" "${ANDROID_EMULATOR_HOME:+$ANDROID_EMULATOR_HOME/avd}"
    "${ANDROID_SDK_HOME:+$ANDROID_SDK_HOME/.android/avd}" "$HOME/.android/avd")
  local root=""
  for root in "${(@u)roots}"; do
    [[ -n "$root" && -d "$root" ]] && print -r -- "$root"
  done
  return 0
}

# 通用缓存不能借祖先目录绕过 Android 组的选择。
jobs_emulator_cache_contains_root() {
  local target="$1" roots="" root=""
  roots="$(jobs_emulator_android_roots)" || return 1
  [[ -n "$roots" ]] || return 1
  for root in "${(@f)roots}"; do
    [[ "$root" == /* ]] || continue
    root="${root:A}"
    [[ "$target" == "$root" || "$target" == "$root/"* || "$root" == "$target/"* ]] && return 0
  done
  return 1
}

# 无法确认整台主机的 Android Emulator 已结束时，保留全部 Android 候选。
jobs_emulator_android_stopped() {
  local process_table=""
  process_table="$(LC_ALL=C /bin/ps -axww -o stat= -o comm=)" || return 1
  [[ -n "$process_table" ]] || return 1
  print -r -- "$process_table" | LC_ALL=C /usr/bin/awk '
    $1 !~ /^Z/ && ($0 ~ /(^|[\/[:space:]])qemu-system-[^\/[:space:]]+([[:space:]]|$)/ || $0 ~ /(^|[\/[:space:]])emulator([[:space:]]|$)/) { running=1 }
    END { exit running }
  '
}

jobs_emulator_android_no_snapshots() {
  local directory="$1" entry="" cache="" magic="" internal=""
  if [[ -e "$directory/snapshots" || -L "$directory/snapshots" ]]; then
    [[ -d "$directory/snapshots" && -r "$directory/snapshots" && -x "$directory/snapshots" ]] &&
      jobs_emulator_safe_path "$directory/snapshots" || return 1
    for entry in "$directory/snapshots"/*(DN); do
      return 1
    done
  fi
  for entry in "$directory"/snapshots.img*(DN) "$directory"/snapshot.pb(DN); do
    return 1
  done
  # x86 的快照状态可位于缓存映像内部。QCOW2 头中的快照数及表偏移必须均为零。
  for cache in "$directory/cache.img.qcow2" "$directory/cache.img"; do
    [[ -e "$cache" || -L "$cache" ]] || continue
    jobs_emulator_file_stamp "$cache" >/dev/null || return 1
    magic="$(/usr/bin/od -An -t x1 -N 4 "$cache" | /usr/bin/tr -d '[:space:]')" || return 1
    if [[ "$magic" == 514649fb ]]; then
      internal="$(/usr/bin/od -An -t x1 -j 60 -N 12 "$cache" | /usr/bin/tr -d '[:space:]')" || return 1
      [[ "$internal" == 000000000000000000000000 ]] || return 1
    elif [[ "$cache" == *.qcow2 ]]; then
      return 1
    fi
  done
  return 0
}

jobs_emulator_android_stamp() {
  local registration="$1" directory="$2" registered="" config="" configured="" config_stamp="" registration_stamp="" hardware_stamp="" device="" lock=""
  registration_stamp="$(jobs_emulator_file_stamp "$registration")" || return 1
  registered="$(jobs_emulator_ini_value "$registration" path)" || return 1
  [[ "$registered" == "$directory" && "${registration:r}.avd" == "$directory" && -d "$directory" ]] &&
    jobs_emulator_safe_path "$directory" || return 1
  device="$(/usr/bin/stat -f '%d:%i' "$directory")" || return 1
  for lock in "$directory"/*.lock(N) "$directory"/*.lock.*(N); do
    # multiinstance.lock 可长期存在；其它锁可能来自活动或未正常退出的 Emulator。
    [[ "${lock:t}" == multiinstance.lock && -f "$lock" && ! -L "$lock" ]] || return 1
  done
  jobs_emulator_android_no_snapshots "$directory" || return 1
  for config in "$directory/config.ini" "$directory/hardware-qemu.ini"; do
    if [[ "$config" == */hardware-qemu.ini && ! -e "$config" && ! -L "$config" ]]; then
      continue
    fi
    config_stamp="$(jobs_emulator_file_stamp "$config")" || return 1
    configured="$(jobs_emulator_ini_value "$config" disk.cachePartition.path)" || return 1
    [[ -z "$configured" || ( "$configured" == /* && "${configured:a}" == "$directory/cache.img" ) ]] || return 1
    /usr/bin/awk '
      { equal=index($0,"="); if(!equal) next; name=substr($0,1,equal-1); gsub(/[[:space:]]/,"",name);
        if(name!="disk.cachePartition.path" && substr($0,equal+1) ~ /cache[.]img([.]qcow2)?([[:space:]]|$)/) used=1; }
      END { exit used }
    ' "$config" || return 1
    hardware_stamp+="|$config_stamp"
  done
  print -r -- "$device|$registration_stamp$hardware_stamp"
}

# 只定位既有 DevEco CLI；同一解析路径只列一次。
jobs_emulator_harmony_bins() {
  local install="${DEVECO_STUDIO_HOME:-${TOOL_HOME:-}}" candidate=""
  local -a candidates=() valid=()
  if [[ -n "$install" ]]; then
    candidates=("$install/Contents/tools/emulator/Emulator" "$install/tools/emulator/Emulator" "$install/emulator/Emulator")
  else
    candidates=(/Applications/DevEco*.app/Contents/tools/emulator/Emulator(N)
      "$HOME"/Applications/DevEco*.app/Contents/tools/emulator/Emulator(N)
      "${jobs_private_emulators[@]}"
      "${commands[Emulator]:-}")
  fi
  for candidate in "${candidates[@]}"; do
    [[ "$candidate" == /* && -f "$candidate" && -x "$candidate" ]] || continue
    candidate="${candidate:A}"
    [[ "$candidate" != *[[:cntrl:]]* ]] && valid+=("$candidate")
  done
  (( ${#valid} )) || return 0
  print -rl -- "${(@u)valid}"
}

jobs_emulator_pick_harmony_bins() {
  local sources="$1" source="" picked="" index=""
  local -a paths=("${(@f)sources}")
  picked="$(
    {
      printf 'ALL\t全选 DevEco Emulator（默认焦点）\nSKIP\t跳过鸿蒙模拟器日志\n'
      for (( index=1; index <= ${#paths}; index++ )); do
        source="${paths[$index]}"
        [[ "$source" == /* && "$source" != *[[:cntrl:]]* ]] || return 1
        printf '%d\t%s\n' "$index" "$source"
      done
    } | jobs_emulator_select_rows 'DevEco Emulator' "${#paths}"
  )" || return $?
  for index in "${(@f)picked}"; do
    print -r -- "${paths[$index]}"
  done
}

jobs_emulator_harmony_rows() {
  local executable="$1" output=""
  [[ "$executable" == /* && "$executable" != *[[:cntrl:]]* && -f "$executable" && -x "$executable" ]] || return 1
  # Unix alarm 随 exec 保留，避免卡住的本地 CLI 让清理终端无限等待。
  output="$(/usr/bin/perl -e 'alarm 15; exec @ARGV or die $!' -- "$executable" -list -details < /dev/null)" || return 1
  [[ "$output" != '[Empty]' ]] || return 0
  (( ${#output} <= 100000 )) || return 1
  /usr/bin/osascript -l JavaScript - "$output" <<'JXA'
ObjC.import('Foundation');
function run(args) {
  var rows = JSON.parse(args[0]);
  function text(value) {
    return typeof value === 'string' && value && !/[\u0000-\u001f\u007f-\u009f]/.test(value);
  }
  if (rows && !Array.isArray(rows) && typeof rows.name === 'string') rows = [rows];
  if (!Array.isArray(rows)) throw Error('Invalid emulator list');
  var names = Object.create(null);
  var ids = Object.create(null);
  function path(value) {
    if (value == null || value === '') return '';
    if (!text(value) || value.charAt(0) !== '/') throw Error('Invalid emulator storage path');
    return ObjC.unwrap($(value).stringByStandardizingPath.stringByResolvingSymlinksInPath);
  }
  function nested(child, parent) {
    return child === parent || child.indexOf(parent === '/' ? '/' : parent + '/') === 0;
  }
  return rows.map(function(row) {
    if (!row || !text(row.name) || !text(row.uuid) || !text(row.instancePath) ||
        !/^(true|false)$/.test(String(row.isRunning)) || names[row.name.toLowerCase()] || ids[row.uuid.toLowerCase()]) {
      throw Error('Unknown or duplicate emulator identity');
    }
    names[row.name.toLowerCase()] = true;
    ids[row.uuid.toLowerCase()] = true;
    var log = row.logPath;
    if (log == null || log === '') log = '-';
    else {
      var logDir = path(log);
      var sdk = path(row.sdkPath);
      var image = path(row.imageRoot);
      var config = path(row.configPath);
      if (sdk && (nested(logDir, sdk) || nested(sdk, logDir)) ||
          image && (nested(logDir, image) || nested(image, logDir)) ||
          config && nested(config, logDir)) log = '-';
    }
    return [row.name, row.uuid, row.instancePath, log, row.isRunning].join('\t');
  }).join('\n');
}
JXA
}

# 官方 logPath 有时是 DevEco 共用目录。仅接收对应实例直接拥有的日志目录。
jobs_emulator_harmony_stamp() {
  local name="$1" directory="$2" log_dir="$3" config="$2/config.ini" config_stamp="" directories=""
  [[ "${directory:t}" == "$name" && "${3:h}" == "$directory" && "${3:t:l}" == (log|logs) &&
     -d "$directory" && -d "$log_dir" && -r "$log_dir" && -x "$log_dir" ]] &&
    jobs_emulator_safe_path "$directory" && jobs_emulator_safe_path "$log_dir" || return 1
  config_stamp="$(jobs_emulator_file_stamp "$config")" || return 1
  [[ "$(jobs_emulator_ini_value "$config" name)" == "$name" ]] || return 1
  directories="$(/usr/bin/stat -f '%d:%i' "$directory" "$log_dir")" || return 1
  print -r -- "$config_stamp|$directories"
}

jobs_emulator_harmony_log_name() {
  [[ "${1:t:l}" == (*.log|*.log.<->|*.log.gz|*.log.<->.gz) ]]
}

jobs_emulator_add_candidate() {
  local label="$1" stamp="$2" reference="$3" target="" metadata="" allocated=""
  local -i size=0
  shift 3
  local -a metadata_rows=()
  (( $# )) || return 0
  for target in "$@"; do
    metadata="$(jobs_emulator_file_stamp "$target")" || { print -u2 -r -- "保留不可靠文件：$target"; return 0; }
    [[ -w "$target" && -w "${target:h}" ]] || { print -u2 -r -- "保留不可写文件：$target"; return 0; }
    (( (${metadata##*:} & 0x60006) == 0 )) || { print -u2 -r -- "保留受保护文件：$target"; return 0; }
    allocated="$(/usr/bin/stat -f '%b' "$target")" || return 1
    [[ "$allocated" == <-> ]] || return 1
    (( size += allocated ))
    metadata_rows+=("$metadata")
  done
  (( emulator_count += 1 ))
  emulator_files[$emulator_count]="${(F)@}"
  emulator_stamps[$emulator_count]="${(F)metadata_rows}"
  emulator_group_stamps[$emulator_count]="$stamp"
  emulator_references[$emulator_count]="$reference"
  printf '%d\t%d KiB\t%s\n' "$emulator_count" "$(( (size + 1) / 2 ))" "$label" >> "$emulator_work/rows"
}

jobs_emulator_scan_android() {
  local roots="$1" root="" registration="" directory="" target="" stamp=""
  local -a targets=()
  jobs_emulator_android_stopped || { print -u2 'Android 模拟器仍在运行或状态无法确认。请退出后重新运行清理。'; return 1; }
  for root in "${(@f)roots}"; do
    jobs_emulator_safe_path "$root" || { print -u2 -r -- "保留不可靠的 AVD 根目录：$root"; continue; }
    for registration in "$root"/*.ini(N); do
      [[ "$registration" != *[[:cntrl:]]* ]] || continue
      directory="${registration:r}.avd"
      targets=()
      # 先处理覆盖层，再处理临时分区原像。其余镜像、快照与用户数据不在候选中。
      for target in "$directory/cache.img.qcow2" "$directory/cache.img"; do
        [[ -e "$target" || -L "$target" ]] && targets+=("$target")
      done
      (( ${#targets} )) || continue
      stamp="$(jobs_emulator_android_stamp "$registration" "$directory")" || { print -u2 -r -- "保留未能核验、存在快照／运行锁或使用自定义缓存的 AVD：$directory"; continue; }
      jobs_emulator_add_candidate "${directory:t:r} · $directory" "$stamp" "$registration" "${targets[@]}" || return $?
    done
  done
  return 0
}

jobs_emulator_scan_harmony() {
  local executable="$1" help="" rows="" row="" name="" uuid="" directory="" log_dir="" running="" stamp="" target=""
  [[ "$executable" == /* && "$executable" != *[[:cntrl:]]* && -f "$executable" && -x "$executable" ]] || {
    print -u2 'DevEco Emulator 不可执行，请检查安装位置或 HARMONY_EMULATOR_BIN。'
    return 1
  }
  print -r -- "DevEco Emulator：$executable"
  help="$(/usr/bin/perl -e 'alarm 15; exec @ARGV or die $!' -- "$executable" -help < /dev/null)" || return 1
  for target in list details; do
    print -r -- "$help" | /usr/bin/grep -Eiq -- "(^|[^[:alnum:]_-])-${target}([^[:alnum:]_-]|$)" || {
      print -u2 '当前工具未提供 DevEco Emulator 详细实例查询能力。'
      return 1
    }
  done
  rows="$(jobs_emulator_harmony_rows "$executable")" || { print -u2 '无法读取 DevEco 模拟器详细清单，保留日志。'; return 1; }
  [[ -n "$rows" ]] || return 0
  for row in "${(@f)rows}"; do
    IFS=$'\t' read -r name uuid directory log_dir running <<< "$row"
    if [[ -n "${emulator_harmony_instances[$directory]:-}" && "${emulator_harmony_instances[$directory]}" != "$row" ]]; then
      print -u2 -r -- "多个 DevEco 来源对同一实例的记录不一致，保护本组日志：$directory"
      return 1
    fi
    emulator_harmony_instances[$directory]="$row"
    [[ "$running" == false ]] || { print -r -- "鸿蒙模拟器仍在运行，保留日志：$name"; continue; }
    stamp="$(jobs_emulator_harmony_stamp "$name" "$directory" "$log_dir")" || { print -r -- "未找到可安全归属的独立模拟器日志目录：$name"; continue; }
    for target in "$log_dir"/*(N); do
      [[ -z "${emulator_harmony_files[$target]:-}" ]] && jobs_emulator_harmony_log_name "$target" || continue
      jobs_emulator_add_candidate "$name · $target" "$stamp" "$row" "$target" || return $?
      if [[ "${emulator_files[$emulator_count]:-}" == "$target" ]]; then
        emulator_harmony_files[$target]=1
        emulator_tools[$emulator_count]="$executable"
      fi
    done
  done
  return 0
}

jobs_emulator_recheck() {
  local platform="$1" index="$2" target="$3" executable="$4" reference="${emulator_references[$2]}"
  local rows="" name="" uuid="" directory="" log_dir="" running="" stamp=""
  if [[ "$platform" == android ]]; then
    jobs_emulator_android_stopped || return 1
    stamp="$(jobs_emulator_android_stamp "$reference" "${target:h}")" || return 1
  else
    rows="$(jobs_emulator_harmony_rows "$executable")" || return 1
    [[ $'\n'"$rows"$'\n' == *$'\n'"$reference"$'\n'* ]] || return 1
    IFS=$'\t' read -r name uuid directory log_dir running <<< "$reference"
    [[ "$running" == false && "${target:h}" == "$log_dir" ]] && jobs_emulator_harmony_log_name "$target" || return 1
    stamp="$(jobs_emulator_harmony_stamp "$name" "$directory" "$log_dir")" || return 1
  fi
  [[ "$stamp" == "${emulator_group_stamps[$index]}" ]]
}

jobs_emulator_renamed_stamp() {
  local stamp="$1" fields="${1%:*}"
  # 原位更名可能改变 ctime；仍核对设备、inode、大小、mtime、链接计数及保护标志。
  print -r -- "${fields%:*}:${stamp##*:}"
}

jobs_emulator_execute_candidate() {
  local platform="$1" index="$2" executable="$3" target="" stamp="" staging="" staged=""
  local -a targets=("${(@f)emulator_files[$2]}") stamps=("${(@f)emulator_stamps[$2]}") current=()
  local -i position=0
  # 先验证整个候选，禁止只删新旧不匹配的 Android 缓存对的一半。
  if [[ "$platform" == android ]]; then
    local directory="${targets[1]:h}"
    for target in "$directory/cache.img.qcow2" "$directory/cache.img"; do
      [[ -e "$target" || -L "$target" ]] && current+=("$target")
    done
    [[ "${(F)current}" == "${emulator_files[$index]}" ]] || return 1
  fi
  for target in "${targets[@]}"; do
    (( position += 1 ))
    [[ "$(jobs_emulator_file_stamp "$target")" == "${stamps[$position]}" ]] || return 1
  done
  jobs_emulator_recheck "$platform" "$index" "${targets[1]}" "$executable" || return 1
  staging="$(umask 077; /usr/bin/mktemp -d "${targets[1]:h}/.JobsEmulatorCleanup.XXXXXXXX")" || return 1
  {
    position=0
    for target in "${targets[@]}"; do
      (( position += 1 ))
      stamp="$(jobs_emulator_file_stamp "$target")" || return 1
      [[ "$stamp" == "${stamps[$position]}" ]] || return 1
      staged="$staging/${target:t}"
      /bin/mv -n -- "$target" "$staged" || return $?
      stamp="$(jobs_emulator_file_stamp "$staged")" || return 1
      [[ "$(jobs_emulator_renamed_stamp "$stamp")" == "$(jobs_emulator_renamed_stamp "${stamps[$position]}")" ]] || return 1
      stamps[$position]="$stamp"
    done
    position=0
    for target in "${targets[@]}"; do
      (( position += 1 ))
      [[ ! -e "$target" && ! -L "$target" ]] || return 1
      jobs_emulator_recheck "$platform" "$index" "$target" "$executable" || return 1
      staged="$staging/${target:t}"
      [[ "$(jobs_emulator_file_stamp "$staged")" == "${stamps[$position]}" ]] || return 1
      /bin/rm -- "$staged" || return $?
      print -r -- "已清理：$target"
    done
  } always {
    # 状态变化时仅尝试无覆盖归还；原路径被并发创建就保留隔离副本供检查。
    position=0
    for target in "${targets[@]}"; do
      (( position += 1 ))
      staged="$staging/${target:t}"
      [[ -e "$staged" || -L "$staged" ]] || continue
      stamp="$(jobs_emulator_file_stamp "$staged")"
      if [[ -n "$stamp" && ! -e "$target" && ! -L "$target" ]] &&
         jobs_emulator_safe_path "${target:h}" &&
         [[ "$(jobs_emulator_renamed_stamp "$stamp")" == "$(jobs_emulator_renamed_stamp "${stamps[$position]}")" ]] &&
         /bin/mv -n -- "$staged" "$target" &&
         [[ ! -e "$staged" && ! -L "$staged" ]]; then
        print -u2 -r -- "已归还：$target"
      else
        print -u2 -r -- "原路径变更，保留隔离文件：$staged"
      fi
    done
    /bin/rmdir -- "$staging" 2>/dev/null || true
  }
}

jobs_emulator_acquire_lock() {
  local lock_file="${TMPDIR:-/tmp}/JobsEmulatorCleanup-${UID}.flock" identity=""
  if [[ ! -e "$lock_file" && ! -L "$lock_file" ]]; then
    (umask 077; setopt NO_CLOBBER; : > "$lock_file") 2>/dev/null || true
  fi
  [[ -f "$lock_file" && ! -L "$lock_file" && -O "$lock_file" ]] || return 1
  identity="$(/usr/bin/stat -f '%d:%i:%Lp' "$lock_file")" || return 1
  [[ "$identity" == *:600 ]] || return 1
  zmodload zsh/system && zsystem flock -t 0 -f emulator_lock_fd "$lock_file" || return 1
  [[ ! -L "$lock_file" && "$(/usr/bin/stat -f '%d:%i:%Lp' "$lock_file")" == "$identity" ]]
}

jobs_emulator_select_rows() {
  local title="$1" count="$2" executable="" picked="" line="" key="" code=0 index=""
  local -i select_all=0
  local -a indices=()
  executable="$(command -v fzf 2>/dev/null)" && "$executable" --version >/dev/null 2>&1 || return 1
  picked="$(jobs_clean_pick_rows "$executable" \
    --expect=esc,left,shift-left,alt-left,ctrl-left,alt-shift-left,ctrl-shift-left,ctrl-alt-left,ctrl-alt-shift-left \
    --header='↑↓/Tab 移动；全选按回车或空格；单项回车勾选，空格确认；← 返回上一页；Esc 跳过；Ctrl+C 取消' \
    --prompt="$title > ")" || code=$?
  if [[ "$code" == 0 || "$code" == 1 ]]; then
    case "${picked%%$'\n'*}" in
      left|shift-left|alt-left|ctrl-left|alt-shift-left|ctrl-shift-left|ctrl-alt-left|ctrl-alt-shift-left)
        local queued_key=''
        # 退页后必须重新按键，避免将离开页排队的回车交给上一页。
        if [[ -t 0 || -t 2 ]]; then
          while IFS= read -sk 1 -t 0.15 queued_key 2>/dev/null; do :; done
        fi
        return 20 ;;
      esc) return 2 ;;
    esac
  fi
  case "$code" in
    0) ;;
    1) return 2 ;;
    *) return "$code" ;;
  esac
  [[ "$picked" == $'\n'* ]] || return 1
  picked="${picked#*$'\n'}"
  [[ -n "$picked" ]] || return 2
  for line in "${(@f)picked}"; do
    key="${line%%$'\t'*}"
    case "$key" in
      ALL) select_all=1 ;;
      SKIP) return 2 ;;
      <->)
        (( key >= 1 && key <= count )) || return 1
        indices+=("$key")
        ;;
      *) return 1 ;;
    esac
  done
  if (( select_all )); then
    for (( index=1; index <= count; index++ )); do
      print -r -- "$index"
    done
    return 0
  fi
  print -rl -- "${(@u)indices}"
}

jobs_emulator_pick() {
  jobs_emulator_select_rows "$1" "$emulator_count" < "$2"
}

jobs_emulator_review_candidates() {
  local title="$1" index="" code=0
  while true; do
    picked="$(jobs_emulator_pick "$title" "$emulator_work/rows")" || return $?
    print -r -- '将永久删除下列已选文件：'
    for index in "${(@f)picked}"; do
      print -r -- "${emulator_files[$index]}"
    done | /usr/bin/tee "$emulator_work/selected.txt" || return 1
    code=0
    jobs_clean_read_selection_review "确认仅清理以上${title}？[回车确认 / ← 返回重选 / 任意其它输入后回车跳过 / Esc 或 Ctrl+C 取消]：" || code=$?
    [[ "$code" == 20 ]] || return "$code"
  done
}

jobs_emulator_platform_stage() (
  emulate -L zsh
  setopt PIPE_FAIL
  local platform="$1" sources="$2" title="Android 模拟器缓存" REPLY="" emulator_work="" picked="" index="" code=0 result=0
  local emulator_lock_fd="" selected_sources="" source="" LOG_FILE=""
  local -i choose_sources=0
  local -i emulator_count=0
  local -A emulator_files=() emulator_stamps=() emulator_group_stamps=() emulator_references=()
  local -A emulator_tools=() emulator_harmony_files=() emulator_harmony_instances=()
  [[ "$platform" != harmony ]] || title='鸿蒙模拟器日志'
  if [[ "$platform" == harmony && "$sources" == *$'\n'* && -z "${HARMONY_EMULATOR_BIN:-}" ]]; then
    choose_sources=1
  fi
  while true; do
    jobs_xcode_read "是否扫描 ${title}？[回车扫描 / 任意字符后回车跳过]：" || return 130
    if [[ -n "$REPLY" ]]; then
      print -r -- "已跳过 ${title}。"
      return 0
    fi
    while true; do
      selected_sources="$sources"
      if (( choose_sources )); then
        code=0
        selected_sources="$(jobs_emulator_pick_harmony_bins "$sources")" || code=$?
        case "$code" in
          0) ;;
          2) return 0 ;;
          20) break ;;
          *) return "$code" ;;
        esac
      fi
      if [[ -z "$emulator_work" ]]; then
        jobs_emulator_acquire_lock || { print -u2 '模拟器清理已有任务或锁无法核实，本组未扫描。'; return 1; }
        emulator_work="$(umask 077; /usr/bin/mktemp -d "${TMPDIR:-/tmp}/JobsEmulatorCleanup.XXXXXXXX")" || return 1
        LOG_FILE="$emulator_work/action.log"
        : > "$LOG_FILE" || return 1
        print -r -- "本阶段日志：$LOG_FILE"
      fi
      emulator_count=0
      emulator_files=() emulator_stamps=() emulator_group_stamps=() emulator_references=()
      emulator_tools=() emulator_harmony_files=() emulator_harmony_instances=()
      printf 'ALL\t清理当前组全部（默认焦点）\nSKIP\t跳过本组\n' > "$emulator_work/rows" || return 1
      if [[ "$platform" == android ]]; then
        jobs_clean_run_logged jobs_emulator_scan_android "$sources" || return $?
      else
        for source in "${(@f)selected_sources}"; do
          jobs_clean_run_logged jobs_emulator_scan_harmony "$source" || return $?
        done
      fi
      (( emulator_count )) || { print -r -- "${title}：没有可清理项目。"; return 0; }
      code=0
      jobs_emulator_review_candidates "$title" || code=$?
      case "$code" in
        0) break 2 ;;
        2) return 0 ;;
        20) (( choose_sources )) && continue; break ;;
        *) print -u2 -r -- "${title}选择或确认未完成。"; return "$code" ;;
      esac
    done
  done
  for index in "${(@f)picked}"; do
    code=0
    jobs_clean_run_logged jobs_emulator_execute_candidate "$platform" "$index" "${emulator_tools[$index]:-$sources}" || code=$?
    case "$code" in
      0) ;;
      129|130|143) return "$code" ;;
      *) print -u2 -r -- "目标身份、运行状态或文件权限已变化，或清理失败；请检查未完成项目和日志：$LOG_FILE"; result=1 ;;
    esac
  done
  return "$result"
)

jobs_clean_emulator_stage() {
  local android_roots="" harmony_bins="" code=0 result=0
  android_roots="$(jobs_emulator_android_roots)" || return 1
  harmony_bins="${HARMONY_EMULATOR_BIN:-}"
  if [[ -z "$harmony_bins" ]]; then
    harmony_bins="$(jobs_emulator_harmony_bins)" || return 1
  fi
  [[ -n "$android_roots$harmony_bins" ]] || return 0
  jobs_xcode_interactive || return 130
  if [[ -n "$android_roots" ]]; then
    jobs_emulator_platform_stage android "$android_roots" || code=$?
    case "$code" in
      129|130|143) return "$code" ;;
      0) ;;
      *) result=1 ;;
    esac
  fi
  if [[ -n "$harmony_bins" ]]; then
    code=0
    jobs_emulator_platform_stage harmony "$harmony_bins" || code=$?
    case "$code" in
      129|130|143) return "$code" ;;
      0) ;;
      *) result=1 ;;
    esac
  fi
  return "$result"
}
# END JOBS_EMULATOR_CLEANUP_PHASE
# BEGIN JOBS_DEVELOPER_CLEANUP_PHASE
# 历史清理没有收据，仅接纳 npm 根下本用户的私有隔离目录，核对全部层级和散列文件名。
jobs_developer_npm_residue() (
  emulate -L zsh
  setopt PIPE_FAIL
  local target="$1" npm_home="${npm_config_cache:-${NPM_CONFIG_CACHE:-${HOME:A}/.npm}}"
  [[ "${target:h}" == "${HOME:A}/.npm" || "${target:h}" == "${npm_home%/}" ]] || return 1
  [[ "${target:t}" =~ '^\.JobsXcodeClean\.[A-Za-z0-9]{8}$' ]] || return 1
  jobs_xcode_safe_path "${target:h}" && jobs_xcode_safe_path "$target" && builtin cd -P -- "$target" || return 1
  [[ -O . && "$(/usr/bin/stat -f '%Lp' .)" == 700 && -d payload && ! -L payload ]] || return 1
  /usr/bin/find -P . -xdev -print0 | /usr/bin/perl -0 -e '
    use strict;
    my $device = (stat ".")[0];
    my $files = 0;
    while (<STDIN>) {
      chomp;
      my @s = lstat($_);
      exit 1 unless @s && $s[0] == $device && ($s[4] == $< || $s[4] == 0);
      if (-d _) {
        next if $_ eq "." || $_ eq "./payload" || $_ eq "./payload/content-v2";
        next if m{\A\./payload/(?:content-v2/sha512|index-v5)(?:/[a-f0-9]{2}){0,2}\z};
      } elsif (-f _ && $s[3] == 1) {
        if (m{\A\./payload/(?:content-v2/sha512/[a-f0-9]{2}/[a-f0-9]{2}/[a-f0-9]{124}|index-v5/[a-f0-9]{2}/[a-f0-9]{2}/[a-f0-9]{60})\z}) {
          ++$files;
          next;
        }
      }
      exit 1;
    }
    exit($files ? 0 : 1);
  '
)
# 即使 _cacache 已被移走或用户切换过 npm 缓存位置，仍可单独选择历史残留。
jobs_developer_scan_npm_residues() {
  local root="" target=""
  local -aU roots=("${HOME:A}/.npm" "${npm_config_cache:-${NPM_CONFIG_CACHE:-${HOME:A}/.npm}}")
  for root in "${roots[@]}"; do
    root="${root%/}"
    [[ -d "$root" ]] && jobs_xcode_safe_path "$root" || continue
    for target in "$root"/.JobsXcodeClean.????????(N/); do
      if jobs_developer_npm_residue "$target"; then
        jobs_developer_add 'npm 清理残留' "$target" npm-residue || return 1
      else
        print -u2 -r -- "无法核实为 npm 清理残留，已保留：${(V)target}"
      fi
    done
  done
  return 0
}
# 仅显式选择 PUB 后扫描原有公共源白名单，绝不枚举私有源。
jobs_developer_scan_pub() {
  local pub_home="${PUB_CACHE:-${HOME:A}/.pub-cache}" target="" result=0
  pub_home="${pub_home%/}"
  [[ "${pub_home:l}/" != */.dart_tool/* ]] || { print -u2 'Pub 缓存位于 .dart_tool 内，已保留。'; return 1; }
  for target in "$pub_home/hosted/pub.dev" "$pub_home/hosted-hashes/pub.dev" "$pub_home/hosted/pub.dartlang.org"; do
    jobs_developer_add 'Pub 深度清理' "$target" dart-pub || result=1
  done
  return "$result"
}
# 列出常规开发扫描可处理的共享缓存。
jobs_developer_cache_rows() {
  setopt localoptions NULL_GLOB EXTENDED_GLOB
  local user_home="${HOME:A}" gradle_home="" npm_home="" target="" metro_tmp=""
  gradle_home="${GRADLE_USER_HOME:-$user_home/.gradle}"
  npm_home="${npm_config_cache:-${NPM_CONFIG_CACHE:-$user_home/.npm}}"
  for target in "$gradle_home/caches/"{build-cache-*,jars-*,transforms-*,modules-*} "$gradle_home/caches/"<->*(/N); do
    [[ "${target:t}" == (build-cache|jars|transforms|modules)-<-> ||
       "${target:t}" == <->(.<->)##([-.][A-Za-z0-9]##)# ]] || continue
    printf '%s\t%s\n' 'Gradle 缓存' "$target"
  done
  printf '%s\t%s\n' 'npm 下载缓存' "$npm_home/_cacache" \
    'CocoaPods 下载缓存' "$user_home/Library/Caches/CocoaPods" \
    'SwiftPM 下载缓存' "$user_home/Library/Caches/org.swift.swiftpm/repositories" \
    'SwiftPM 制品缓存' "$user_home/Library/Caches/org.swift.swiftpm/artifacts"
  # 部分部署将临时目录设在 HOME 内；系统私有 /var 临时目录不进入此目录清理器。
  metro_tmp="${TMPDIR:-}"
  if [[ "$metro_tmp" == "$user_home/"* ]]; then
    for target in "${metro_tmp%/}"/{metro-*,haste-map-*}(/N); do
      printf '%s\t%s\n' 'Metro 缓存' "$target"
    done
  fi
}

# 缓存总入口按目录字符串预留此范围，包含候选的父目录也不得整项删除。
jobs_developer_managed_cache() {
  local candidate="$1" target="" configured="" user_home="${HOME:A}"
  jobs_clean_dart_protected_path "$candidate" && return 0
  [[ "${candidate:t}" == .JobsXcodeClean.* ]] && return 0
  for configured in "$user_home/Library/Caches/CocoaPods" \
      "${GRADLE_USER_HOME:-$user_home/.gradle}/caches" \
      "${npm_config_cache:-${NPM_CONFIG_CACHE:-$user_home/.npm}}/_cacache" \
      "$user_home/Library/Caches/org.swift.swiftpm/repositories" \
      "$user_home/Library/Caches/org.swift.swiftpm/artifacts"; do
    target="${configured:a}"
    [[ "$target" == "$user_home/"* ]] || continue
    [[ "$candidate" == "$target" || "$candidate" == "$target/"* || "$target" == "$candidate/"* ]] && return 0
  done
  return 1
}

jobs_developer_roots() {
  local user_home="${HOME:A}" root="" current="" covered=""
  local -a supplied=() accepted=()
  if [[ -n "${JOBS_CLEAN_PROJECT_ROOTS:-}" ]]; then
    supplied=("${(@f)JOBS_CLEAN_PROJECT_ROOTS}")
  else
    supplied=("${jobs_private_roots[@]}" "$user_home/Developer" "$user_home/Projects" "$user_home/Code" "$user_home/src" "$user_home/AndroidStudioProjects")
  fi
  for root in "${supplied[@]}"; do
    root="${root%/}"
    [[ -d "$root" && -r "$root" && -x "$root" ]] || continue
    jobs_xcode_safe_path "$root" || continue
    case "$root" in
      "$user_home"/(Library|Applications|Downloads|.Trash|.gradle|.pub-cache|.npm)|"$user_home"/(Library|Applications|Downloads|.Trash|.gradle|.pub-cache|.npm)/*) continue ;;
    esac
    covered=""
    for current in "${accepted[@]}"; do
      if [[ "${root:l}" == "${current:l}" || "${root:l}" == "${current:l}/"* ]]; then
        covered=1
        break
      fi
    done
    [[ -z "$covered" ]] || continue
    accepted+=("$root")
    print -r -- "$root"
  done
  return 0
}

# 约定工程域内的开发 App 只由开发阶段处理，常规 Spotlight 清理不补删。
jobs_developer_managed_product() {
  local candidate="$1" root=""
  jobs_clean_dart_protected_path "$candidate" && return 0
  for root in "${jobs_managed_project_roots[@]}"; do
    [[ -n "$root" && "${candidate:l}" == "${root:l}/"* ]] && return 0
  done
  return 1
}

jobs_developer_project_path() (
  local target="$1" parent="${1:h}" tracked=""
  local -x GIT_OPTIONAL_LOCKS=0
  unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_PREFIX
  # 含已跟踪文件的输出、强制加入的依赖和未忽略的目录均保留。
  jobs_xcode_safe_path "$target" directory || return 1
  /usr/bin/git -c core.fsmonitor=false -C "$parent" check-ignore -q -- "${target:t}" 2>/dev/null || return 1
  tracked="$(/usr/bin/git -c core.fsmonitor=false -C "$parent" ls-files -- "${target:t}" 2>/dev/null)" || return 1
  [[ -z "$tracked" ]]
)

jobs_developer_add() {
  local group="$1" target="$2" source="${3:-shared}" seen="" target_device="" parent_device="" code=0
  [[ -d "$target" && -z "${xseen[$target]:-}" ]] || return 0
  jobs_xcode_safe_path "$target" directory || return 0
  [[ "$source" != project ]] || jobs_developer_project_path "$target" || return 0
  for seen in "${(@k)xseen}"; do
    if [[ "$target" == "$seen/"* || "$seen" == "$target/"* ]]; then
      return 0
    fi
  done
  target_device="$(/usr/bin/stat -f '%d' "$target")" || return 1
  parent_device="$(/usr/bin/stat -f '%d' "${target:h}")" || return 1
  [[ "$target_device" == "$parent_device" ]] || return 0
  if [[ "$source" == project ]]; then
    jobs_developer_check_contents "$target" || code=$?
    case "$code" in
      0) ;;
      3) return 0 ;;
      *) return "$code" ;;
    esac
  fi
  xseen[$target]=1
  jobs_xcode_add "$group" directory "$target" "$source"
}

# 检查工程标记，避免只按通用目录名删除源码或手工依赖。
jobs_developer_scan_project() {
  setopt localoptions NULL_GLOB
  local project="$1" target="" flutter_build=""
  local -a flutter_outputs=()
  local -a xcode_projects=("$project"/*.xcodeproj(/N))
  if [[ -f "$project/pubspec.yaml" && -f "$project/.metadata" ]] &&
     LC_ALL=C /usr/bin/grep -Eq '^[[:space:]]*flutter:' "$project/pubspec.yaml"; then
    flutter_build="$project/build"
    if [[ -d "$flutter_build/ios/archive" || -d "$flutter_build/ios/ipa" ]]; then
      flutter_outputs=("$flutter_build/"{app,android,web,macos,linux,windows,test_cache,unit_test_assets,native_assets}
        "$flutter_build/ios/"{iphoneos,iphonesimulator,Debug-*,Profile-*,Release-*,XCBuildData,framework})
    else
      flutter_outputs=("$flutter_build")
    fi
    for target in "${flutter_outputs[@]}" "$project/ios/Flutter/ephemeral" \
        "$project/macos/Flutter/ephemeral" "$project/windows/flutter/ephemeral" "$project/linux/flutter/ephemeral"; do
      jobs_developer_add 'Flutter 构建' "$target" project || return $?
    done
  fi
  if [[ -f "$project/build.gradle" || -f "$project/build.gradle.kts" ||
        -f "$project/settings.gradle" || -f "$project/settings.gradle.kts" ]]; then
    for target in "$project/.gradle" "$project/build" "$project/.cxx" "$project/.externalNativeBuild"; do
      jobs_developer_add 'Android／Gradle 构建' "$target" project || return $?
    done
  fi
  if (( ${#xcode_projects} )) && [[ -d "$project/build" ]]; then
    jobs_developer_add 'Xcode 工程构建' "$project/build" project || return $?
  fi
  if [[ -f "$project/DerivedData/info.plist" && -d "$project/DerivedData/Build" ]]; then
    jobs_developer_add 'Xcode 工程构建' "$project/DerivedData" project || return $?
  fi
  if [[ -f "$project/Package.swift" ]]; then
    jobs_developer_add 'SwiftPM 工程构建' "$project/.build" project || return $?
  fi
  if [[ -f "$project/package.json" ]] &&
     [[ -f "$project/package-lock.json" || -f "$project/npm-shrinkwrap.json" || -f "$project/yarn.lock" ||
        -f "$project/pnpm-lock.yaml" || -f "$project/bun.lock" || -f "$project/bun.lockb" ]]; then
    jobs_developer_add 'RN／前端依赖' "$project/node_modules" project || return $?
  fi
  return 0
}

jobs_developer_scan() {
  local root="" marker="" project="" group="" target="" result=0 code=0
  local -A projects=()
  local -a roots=()
  roots=("${(@f)$(jobs_developer_roots)}")
  jobs_developer_scan_npm_residues || result=1
  while IFS=$'\t' read -r group target; do
    [[ -n "$group" && -n "$target" ]] || continue
    jobs_developer_add "$group" "$target" || result=1
  done < <(jobs_developer_cache_rows)
  for root in "${roots[@]}"; do
    [[ -n "$root" ]] || continue
    print -r -- "正在查找开发工程：$root（最多向下 7 层）"
    code=0
    /usr/bin/find -P -x "$root" -maxdepth 7 \
      \( -type d \( -name '.*' -o -iname 'Pods' -o -name 'node_modules' -o -name 'build' \
         -o -name 'DerivedData' -o -name '*DerivedData' -o -name 'vendor' -o -name '*.app' -o -name '*.xcarchive' \
         -o -name 'SDK' -o -name 'sdks' -o -name 'ManualBy*Pods@Pods' -o -name 'PodsManual' \) -prune \) -o \
      \( -type f \( -name pubspec.yaml -o -name build.gradle -o -name build.gradle.kts \
         -o -name settings.gradle -o -name settings.gradle.kts -o -name package.json -o -name Package.swift \
         -o -name project.pbxproj \) -print0 \) > "$xwork/project-markers" 2>> "$xwork/scan.log" || code=$?
    case "$code" in
      129|130|143) return "$code" ;;
      0) ;;
      *) result=1 ;;
    esac
    while IFS= read -r -d '' marker; do
      project="${marker:h}"
      [[ "${marker:t}" != project.pbxproj ]] || project="${project:h}"
      [[ -z "${projects[$project]:-}" ]] || continue
      projects[$project]=1
      jobs_developer_scan_project "$project" || result=1
    done < "$xwork/project-markers"
  done
  return "$result"
}

# 仅按名称识别受保护内容。扫描时返回 3 排除整项，检查出错仍报告失败。
jobs_developer_check_contents() {
  local target="$1" protected=""
  protected="$(/usr/bin/find -P -x "$target" \( -iname .git -o -iname .dart_tool -o -iname .pub-cache -o -iname '*.xcarchive' -o -iname '*.ipa' \
    -o -iname '*.keystore' -o -iname '*.jks' -o -iname '*.p12' -o -iname '*.mobileprovision' \) -print -quit)" || {
    print -r -- "无法完整检查工程目录，已保留：$target" | /usr/bin/tee -a "$xwork/scan.log" >&2
    return 1
  }
  [[ -n "$protected" ]] || return 0
  protected="${protected#"$target/"}"
  print -r -- "保护保留：$target（含 ${(V)protected}）" | /usr/bin/tee -a "$xwork/scan.log" >&2 || return 1
  return 3
}

# 扫描通过后再出现受保护内容，属于范围变化，不能当作预期跳过。
jobs_developer_recheck_project() {
  jobs_developer_project_path "$1" || {
    print -r -- "工程范围已变化或 Git 核验失败，已保留：$1" | /usr/bin/tee -a "$xwork/scan.log" >&2
    return 1
  }
  jobs_developer_check_contents "$1" || return 1
}

# 用一次本机进程文件表查询，保留正在使用的所选目录。
jobs_developer_open_paths() {
  local candidate_id=""
  for candidate_id in "${(@k)xselected}"; do
    print -r -- "${xpaths[$candidate_id]}"
  done > "$xwork/selected-paths" || return 1
  /usr/sbin/lsof -nP -w -a -u "$EUID" -F n 2>> "$xwork/action.log" |
    /usr/bin/awk 'NR == FNR { count++; path[count]=$0; next }
      /^n\// {
        current=substr($0, 2)
        for (i=1; i<=count; i++)
          if (current==path[i] || index(current,path[i] "/")==1) used[path[i]]=1
      }
      END { for (item in used) print item }' "$xwork/selected-paths" -
}

# 先排除被占用的目标。输入管理员口令后再次检查，避免清理刚刚打开的文件。
jobs_developer_exclude_open() {
  local open_paths="" used_path="" index=""
  local -A in_use=()
  open_paths="$(jobs_developer_open_paths)" || {
    print -u2 -r -- '无法核验正在使用的目录，保留所选开发缓存和构建产物。'
    return 1
  }
  for used_path in "${(@f)open_paths}"; do
    [[ -z "$used_path" ]] || in_use[$used_path]=1
  done
  for index in "${(@k)xselected}"; do
    [[ -n "${in_use[${xpaths[$index]}]:-}" ]] || continue
    print -u2 -r -- "有进程正在使用所选目录，已保留：${xpaths[$index]}"
    unset "xselected[$index]"
    result=1
  done
  return 0
}
# 输出本轮实际扫描到的候选。
jobs_developer_show_inventory() {
  local index="" total=0
  for index in ${(on)${(k)xpaths}}; do
    print -r -- "${xgroups[$index]} | ${xsizes[$index]} KiB | ${xpaths[$index]}"
    (( total += xsizes[$index] ))
  done
  printf '开发清理预览：%d 项，约 %.2f GiB（磁盘占用估算），用时 %d 秒。\n' \
    "$xcounter" "$(( total / 1048576.0 ))" "$(( SECONDS - developer_scan_started ))"
}

jobs_developer_inventory() (
  emulate -L zsh
  setopt PIPE_FAIL
  local xwork="" result=0
  local -i xcounter=0 developer_scan_started="$SECONDS"
  local -A xpaths=() xids=() xgroups=() xkinds=() xrefs=() xsizes=() xlabels=() xseen=()
  xwork="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/JobsDeveloperInventory.XXXXXXXX")" || return 1
  trap '/bin/rm -f -- "$xwork/project-markers" "$xwork/scan.log"; /bin/rmdir "$xwork"' EXIT
  jobs_developer_scan || result=$?
  case "$result" in 129|130|143) return "$result" ;; esac
  jobs_developer_show_inventory
  (( result == 0 )) || print -u2 -r -- '部分工程目录未完整枚举，仅列出已核验项。'
  return "$result"
)

jobs_clean_developer_stage() (
  emulate -L zsh
  setopt PIPE_FAIL
  local REPLY="" xwork="" xfzf="" xrecovery="" lock="" lock_identity="" group="" index="" code=0 result=0
  local -i xcounter=0 developer_scan_started=0
  local -A xpaths=() xids=() xgroups=() xkinds=() xrefs=() xsizes=() xlabels=() xselected=() xseen=()
  local -a groups=()
  local -A xroot=()
  jobs_xcode_interactive || return 130
  local mode=regular review='确认清理以上开发构建及依赖？'
  jobs_xcode_read '开发构建产物及可重建依赖 [大写 PUB 单独深度清理公共包及哈希 / 回车扫描 / 其它输入跳过]：' || return 130
  case "$REPLY" in
    PUB)
      mode=pub
      review='确认永久删除以上 Pub 缓存？'
      print -r -- '深度清理会影响共用这些包的所有工程，编辑器可能报错。需联网执行 flutter pub get 或 dart pub get 恢复依赖。'
      ;;
    '') ;;
    *) print -r -- '已跳过开发构建与依赖清理。'; return 0 ;;
  esac
  xfzf="$(command -v fzf 2>/dev/null)" || { print -u2 -r -- '需要健康的 fzf；未扫描或删除。'; return 1; }
  "$xfzf" --version >/dev/null 2>&1 || return 1
  lock="${TMPDIR:-/tmp}/JobsDeveloperCleanup-${UID}.lock"
  jobs_xcode_acquire_lock "$lock" || return 1
  trap 'jobs_xcode_release_lock "$lock" "$lock_identity" || true' EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  trap 'exit 129' HUP
  xwork="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/JobsDeveloperCleanup.XXXXXXXX")" || return 1
  print -r -- "开发构建与依赖清理日志／清单：$xwork"
  developer_scan_started="$SECONDS"
  if [[ "$mode" == pub ]]; then
    jobs_developer_scan_pub || result=$?
  else
    jobs_developer_scan || result=$?
  fi
  case "$result" in 129|130|143) return "$result" ;; esac
  (( result == 0 )) || print -u2 -r -- '部分工程目录未完整枚举，仅列出已核验项。'
  jobs_developer_show_inventory
  groups=("${(@u)xgroups}")
  while true; do
    xselected=()
    for group in "${(@o)groups}"; do
      jobs_xcode_pick_group "$group" || return $?
    done
    (( ${#xselected} )) || { print -r -- '未选择开发构建或依赖项目。'; return "$result"; }
    for index in "${(@k)xselected}"; do
      [[ "${xrefs[$index]}" == project ]] || continue
      if ! jobs_developer_recheck_project "${xpaths[$index]}"; then
        unset "xselected[$index]"
        result=1
      fi
    done
    code=0
    jobs_xcode_prepare_selection || code=$?
    case "$code" in
      129|130|143) return "$code" ;;
      0) ;;
      *) result=1 ;;
    esac
    (( ${#xselected} )) || return "$result"
    print -r -- '所列目录将永久删除。已打开的文件所在目录会保留。恢复依赖可能需要联网和原来的私有源权限。'
    for index in ${(on)${(k)xselected}}; do
      print -r -- "${xgroups[$index]} | ${xsizes[$index]} KiB | ${xpaths[$index]}"
    done | /usr/bin/tee "$xwork/selected.txt" || return 1
    code=0
    jobs_clean_read_selection_review "${review}[回车确认 / ← 返回重选 / 任意字符后回车跳过 / Esc 或 Ctrl+C 取消]：" || code=$?
    case "$code" in
      0) break ;;
      2) return "$result" ;;
      20) : > "$xwork/selected.txt" || return 1 ;;
      *) return "$code" ;;
    esac
  done
  jobs_developer_exclude_open || return 1
  (( ${#xselected} )) || return "$result"
  jobs_xcode_confirm_root_items ${(on)${(k)xselected}} || return $?
  if [[ -n "${xroot[(r)authorized]:-}" ]]; then
    jobs_developer_exclude_open || return 1
  fi
  for index in ${(on)${(k)xselected}}; do
    if [[ "${xrefs[$index]}" == project ]] && ! jobs_developer_recheck_project "${xpaths[$index]}"; then
      result=1
      continue
    fi
    code=0
    jobs_xcode_execute_index "$index" || code=$?
    case "$code" in
      129|130|143) return "$code" ;;
      0) ;;
      *) result=1 ;;
    esac
  done
  return "$result"
)
# END JOBS_DEVELOPER_CLEANUP_PHASE
# 区分开发阶段普通失败与用户中止，普通失败留待最终汇总。
jobs_clean_run_xcode_stage() {
  JOBS_CLEAN_XCODE_RESULT=0
  JOBS_CLEAN_XCODE_PROTECTED=0
  jobs_clean_xcode_stage || JOBS_CLEAN_XCODE_RESULT=$?
  case "$JOBS_CLEAN_XCODE_RESULT" in
    129|130|143) return "$JOBS_CLEAN_XCODE_RESULT" ;;
    3)
      JOBS_CLEAN_XCODE_PROTECTED=1
      JOBS_CLEAN_XCODE_RESULT=0
      ;;
    0) ;;
    *) jobs_prompt_output print -u2 -r -- "Xcode 阶段未全部完成（退出码 $JOBS_CLEAN_XCODE_RESULT），继续进入常规清理；最终保留失败状态。" ;;
  esac
  return 0
}
# 可选模拟器阶段的普通失败保留给最终汇总，取消信号直接中止本轮。
jobs_clean_run_emulator_stage() {
  jobs_clean_emulator_stage || JOBS_CLEAN_EMULATOR_RESULT=$?
  case "$JOBS_CLEAN_EMULATOR_RESULT" in
    129|130|143) return "$JOBS_CLEAN_EMULATOR_RESULT" ;;
    0) ;;
    *) jobs_prompt_output print -u2 -r -- "Android／鸿蒙模拟器阶段未全部完成（退出码 $JOBS_CLEAN_EMULATOR_RESULT），继续进入常规清理。" ;;
  esac
  return 0
}
# 单独记录项目构建和依赖缓存的结果。
jobs_clean_run_developer_stage() {
  jobs_clean_developer_stage || JOBS_CLEAN_DEVELOPER_RESULT=$?
  case "$JOBS_CLEAN_DEVELOPER_RESULT" in
    129|130|143) return "$JOBS_CLEAN_DEVELOPER_RESULT" ;;
    0) ;;
    *) jobs_prompt_output print -u2 -r -- "开发构建与依赖阶段未全部完成（退出码 $JOBS_CLEAN_DEVELOPER_RESULT）；常规清理可继续。" ;;
  esac
  return 0
}
# 执行常规清理并汇总各阶段结果。
jobs_clean_run_regular_stage() {
  local regular_code=0
  clean "$@" || regular_code=$?
  case "$regular_code" in 129|130|143) return "$regular_code" ;; esac
  if (( JOBS_CLEAN_XCODE_RESULT || JOBS_CLEAN_EMULATOR_RESULT || JOBS_CLEAN_DEVELOPER_RESULT || regular_code )); then
    warn_echo "清理阶段汇总：Xcode 退出码 $JOBS_CLEAN_XCODE_RESULT，Android／鸿蒙模拟器退出码 $JOBS_CLEAN_EMULATOR_RESULT，开发构建与依赖退出码 $JOBS_CLEAN_DEVELOPER_RESULT，常规清理退出码 $regular_code。"
  fi
  if (( JOBS_CLEAN_XCODE_PROTECTED )); then
    note_echo 'Xcode：本轮保留了扫描时正在运行或状态未稳定的设备。需要清理时，请在设备关机后重新扫描并选择。'
  fi
  (( regular_code == 0 )) || return "$regular_code"
  (( JOBS_CLEAN_XCODE_RESULT == 0 )) || return "$JOBS_CLEAN_XCODE_RESULT"
  (( JOBS_CLEAN_EMULATOR_RESULT == 0 )) || return "$JOBS_CLEAN_EMULATOR_RESULT"
  return "$JOBS_CLEAN_DEVELOPER_RESULT"
}
# 仅在当前用户目录内补充 Jobs 的可选位置。显式配置优先，不跟随符号链接。
jobs_clean_collect_private_paths() {
  local base="${HOME:A}" candidate="" projects="${HOME:A}/Documents/GitHub"
  local tools="$base/Library/Application Support/JobsHarmonySimulator"
  if [[ -z "${JOBS_CLEAN_PROJECT_ROOTS:-}" && -d "$projects" && -r "$projects" && -x "$projects" ]] &&
      jobs_xcode_safe_path "$projects"; then
    jobs_private_roots+=("$projects")
  fi
  [[ "${1:-}" != --scan-developer && -z "${DEVECO_STUDIO_HOME:-${TOOL_HOME:-}}" &&
     -d "$tools" && -r "$tools" && -x "$tools" ]] || return 0
  jobs_xcode_safe_path "$tools" || return 0
  for candidate in "$tools"/clt-*/emulator/Emulator(N); do
    [[ -f "$candidate" && -x "$candidate" ]] || continue
    jobs_xcode_safe_path "$candidate" || continue
    jobs_private_emulators+=("$candidate")
  done
  return 0
}
# 常规清理锁及信号处理留在此次调用的子进程内。
jobs_clean_run_stages() (
  local JOBS_CLEAN_XCODE_RESULT=0 JOBS_CLEAN_XCODE_PROTECTED=0 JOBS_CLEAN_EMULATOR_RESULT=0 JOBS_CLEAN_DEVELOPER_RESULT=0
  local JOBS_DISK_CLEAN_LOCK="" JOBS_DISK_CLEAN_LOCK_ID="" JOBS_DISK_CLEAN_HOME_ID=""
  JOBS_CLEAN_CONFIRMED=0
  local -a jobs_private_roots=() jobs_private_emulators=()
  [[ "${1:-}" == --scan-developer ]] || jobs_clean_confirm_start || return $?
  jobs_clean_collect_private_paths "$@" # 移植时可注释这一行，保留通用路径与显式配置。
  if [[ "${1:-}" == --scan-developer ]]; then
    jobs_developer_inventory
    return $?
  fi
  jobs_clean_run_xcode_stage || return $?
  jobs_clean_run_emulator_stage || return $?
  jobs_clean_run_developer_stage || return $?
  show_script_intro_and_wait || return $?
  trap 'jobs_disk_clean_release_lock' EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  trap 'exit 129' HUP
  jobs_clean_prepare_runtime || return $?
  jobs_clean_run_regular_stage "$@"
)
# 帮助和只读预览无需交互；实际清理只接受无参数的交互式运行。
jobs_disk_clean_dispatch() {
  case "$#:${1:-}" in
    0:) jobs_clean_run_stages ;;
    1:--scan-developer) jobs_clean_run_stages --scan-developer ;;
    1:--help|1:-h)
      print -r -- '磁盘清理：无参数进入 Xcode 六组、Android／鸿蒙模拟器、开发构建与依赖及常规清理。Xcode 和 iOS 模拟器可保持打开，运行中的设备保留。各阶段核对所选范围后才执行。--scan-developer 只读扫描开发构建与依赖，包含 npm 清理残留，排除 Pub 缓存及 .dart_tool。开发扫描提示输入大写 PUB 才单独选择公共包和哈希，确认后删除。含不可写的非空 root 目录时，确认范围后另输入大写 YES 才使用 sudo。--help 显示本说明。'
      ;;
    *) print -u2 '只接受 --help 或 --scan-developer；清理请交互运行。'; return 2 ;;
  esac
}
# 统一收口参数分派与完整清理流程。
main() {
  jobs_disk_clean_dispatch "$@" # 保留只读帮助与参数校验，再进入清理流程。
}
main "$@"
