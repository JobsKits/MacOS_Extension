#!/bin/zsh -f
# Git 操作。按 Finder 传入的动作引导配置远端、暂存、提交或推送。
# 默认仅 push。所有写操作限定在已核验的工作树内。
# shell: zsh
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
    # Terminal.app 直接支持 ANSI，避免迟到的调色板回复进入用户输入。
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
    jobs_terminal_style_run /bin/zsh -f "$jobs_style_bootstrap_script" "$@"
    jobs_style_bootstrap_result=$?
    exit "$jobs_style_bootstrap_result"
}
jobs_terminal_style_bootstrap "$0" "$@"
# <<< Jobs terminal style protection v1 <<<

SCRIPT_PATH="${0:A}"
SCRIPT_DIR="${SCRIPT_PATH:h}"
LOG_ROOT="${TMPDIR:-/tmp}"
LOG_FILE=""
REPLY=""
ACTION="${JOBS_GIT_ACTION:-git-push}"
BRANCH=""
DEST_BRANCH=""
COMMIT_ID=""
REMOTE_NAME="origin"
REMOTE_URL=""
PUSH_URL=""
typeset -a HEADS
GIT_ID=""
TARGET_ID=""
GREEN="" BODY="" RED="" YELLOW="" LINK="" RESET=""
# 只在终端渲染样式，日志仅记操作状态，不复制用户的输入和认证回显。
report() {
    printf '%s%s%s\n' "$1" "$2" "$RESET"
    if [[ -n "$LOG_FILE" ]]; then
        print -r -- "$2" >> "$LOG_FILE" || exit 1
    fi
}
# 保留已完成的本地步骤，不清除任何 Git 数据。
stop_task() {
    report "$RED" "✖ $1" >&2
    exit "${2:-1}"
}
# 只接受完整的一行，空回车和输入结束分开处理。
ask() {
    printf '%s%s%s' "$RED" "$1" "$RESET"
    IFS= read -r REPLY || stop_task '输入结束，已停止。' 130
}
# 确认右键目标和推送范围。
show_script_intro_and_wait() {
    if [[ -t 1 && -n "${TERM:-}" && "$TERM" != dumb && "${PLAIN_OUTPUT:-0}" != 1 &&
          "${IS_SOURCETREE_RUNTIME:-0}" != 1 && -z "${SOURCETREE:-}" &&
          ( -z "${NO_COLOR+x}" || ( -n "${JOBS_GIT_PUSH_MENU_TITLE:-}" && "$NO_COLOR" == 1 ) ) ]]; then
        GREEN=$'\033[1;32m'
        BODY=$'\033[0;32m'
        RED=$'\033[1;31m'
        YELLOW=$'\033[1;33m'
        LINK=$'\033[32;4m'
        RESET=$'\033[0m'
    fi
    local title=''
    case "$ACTION" in
        git-push) title='⏫ 仅push' ;;
        git-add) title='➕ 仅add' ;;
        git-add-commit) title='📝 add+commit' ;;
        git-add-commit-push) title='🚀 add+commit+push' ;;
        git_empty_commit_push) title='📤 commit+push' ;;
        git_remote) title='🌐 打开 Git 远程地址' ;;
        git_remote_copier) title='🔗 复制 Git 远程地址' ;;
        *) stop_task '无法识别 Git 操作。' 2 ;;
    esac
    report "$GREEN" "${JOBS_GIT_PUSH_MENU_TITLE:-$title}"
    report "$BODY" "目标文件夹　${(V)1:-未指定}"
    case "$ACTION" in
        git-push)
            report "$BODY" '1、查询 origin，有分支时用 fzf 单选，没有分支时输入分支名，默认 main。'
            report "$BODY" '2、确认即推送同名本地分支并设置上游。不新建提交、不切换分支。查询或推送未成功时按回车重试，成功后询问是否打开远端。' ;;
        git_remote|git_remote_copier)
            report "$BODY" '1、当前工作树没有远端。粘贴已有地址，或直接回车后确认创建 GitHub 公开空仓库。'
            report "$BODY" '2、写入 origin 后继续所选操作，不暂存、不提交、不推送。' ;;
        *)
            if [[ "$ACTION" == git_empty_commit_push ]]; then
                report "$BODY" '1、只提交当前暂存区，不自动 add。'
            else
                report "$BODY" '1、执行 git add -A，暂存整个工作树的新增、修改和删除，包含未被忽略的隐藏文件。'
            fi
            case "$ACTION" in
                git-add) report "$BODY" '2、只暂存，不提交、不推送。' ;;
                git-add-commit) report "$BODY" '2、输入提交说明，直接回车使用空说明。无改动也会创建提交，不推送。' ;;
                *) report "$BODY" '2、输入提交说明，直接回车使用空说明。无改动也会创建提交。确认后推送到上游，无上游用 origin 同名分支，失败按回车重试。' ;;
            esac ;;
    esac
    report "$BODY" "3、Ctrl+C 可停止，已完成的操作会保留。日志位于 ${LOG_ROOT%/}/JobsGitPusher.*"
    [[ -t 0 && -t 1 ]] || stop_task '请在交互终端运行。' 2
    [[ "$ACTION" != git_remote && "$ACTION" != git_remote_copier ]] || return 0
    while true; do
        ask '直接回车开始，Ctrl+C 取消。'
        [[ -z "$REPLY" ]] && break
    done
}
# 绑定到目标目录，避免从启动环境继承其它工作区或索引。
prepare_target() {
    setopt NO_NOMATCH PIPE_FAIL EXTENDED_GLOB
    trap 'exit 130' INT
    trap 'exit 143' TERM
    unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY \
          GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_NAMESPACE GIT_PREFIX GIT_SHALLOW_FILE \
          GIT_LITERAL_PATHSPECS GIT_GLOB_PATHSPECS GIT_NOGLOB_PATHSPECS GIT_ICASE_PATHSPECS
    [[ $# == 1 && "$1" == /* && -d "$1" && ! -L "$1" ]] || stop_task '需要一个真实文件夹的绝对路径。' 2
    builtin cd -P -- "$1" || stop_task '无法进入目标文件夹。'
    [[ "$PWD" != / && "${PWD:l}/" != */.git/* ]] || stop_task '不能在根目录或 Git 元数据目录中推送。'
    TARGET_ID="$(/usr/bin/stat -f '%d:%i' .)" || stop_task '无法读取文件夹身份。'
    [[ -z "${JOBS_GIT_PUSH_EXPECTED_ID:-}" || "$TARGET_ID" == "$JOBS_GIT_PUSH_EXPECTED_ID" ]] ||
        stop_task '目录已被替换，请重新右键。'
    command git --version >/dev/null || stop_task '无法运行 Git，请检查命令行工具。'
    LOG_FILE="$(/usr/bin/mktemp "${LOG_ROOT%/}/JobsGitPusher.XXXXXXXX")" || stop_task '无法创建日志。'
    report "$BODY" "日志　$LOG_FILE"
    report "$BODY" "工作目录　${(V)PWD}"
}
# 在新提示出现前消费排队的按键，返回时的多余回车不能授权推送。
drain_pending_input() {
    local pending='' remaining=64
    while (( remaining-- > 0 )) && IFS= read -sk 1 -t "$1" pending 2>/dev/null; do
        [[ "$pending" != $'\004' ]] || exit 130
    done
    (( remaining >= 0 )) || stop_task '连续输入过多，已停止读取。' 130
}
# 从分支输入返回首屏。
return_to_intro() {
    go_back=1
    BUFFER=''
    drain_pending_input 0.12
    zle accept-line
}
# 用 ZLE 区分左键、取消与空回车。
read_branch() {
    local KEYTIMEOUT=30 sequence='' answer='' go_back=0
    [[ -n "$RED" ]] || local TERM=dumb
    local prompt='远程分支名（直接回车推送 main，← 返回上一层）　'
    zle -N return_to_intro && bindkey -N git-push-branch emacs || stop_task '无法初始化终端按键。'
    for sequence in $'\e[D' $'\eOD' $'\e\e[D' $'\e\eOD' $'\e[1;'{2..8}D; do
        bindkey -M git-push-branch "$sequence" return_to_intro || stop_task '无法配置返回键。'
    done
    drain_pending_input 0.05
    [[ -z "$RED" ]] || prompt="%{$RED%}$prompt%{$RESET%}"
    vared -e -M git-push-branch -m git-push-branch -p "$prompt" answer ||
        stop_task '分支输入已取消。' 130
    bindkey -D git-push-branch
    zle -D return_to_intro
    (( go_back == 0 )) || return 1
    REPLY="$answer"
}
# 只将单一网络推送地址映射到网页。不把凭据、查询参数、SSH 端口或本地路径交给浏览器。
push_web_url() {
    local url="$1" scheme=https host='' port='' repo=''
    local hostname='([[:alnum:]]([[:alnum:].-]*[[:alnum:]])?|\[[0-9a-fA-F:]+\])'
    local http="^(https?)://([^/@]+@)?${hostname}(:([0-9]{1,5}))?/(.+)$"
    local ssh="^(ssh|git)://([^/@]+@)?${hostname}(:[0-9]{1,5})?/(.+)$"
    local scp="^[a-zA-Z0-9._-]+@${hostname}:(.+)$"
    [[ -n "$url" && "$url" != *[[:cntrl:][:space:]\\]* ]] || return 1
    url="${url%%[\?\#]*}"
    if [[ "$url" =~ $http ]]; then
        scheme="$match[1]"
        host="$match[3]$match[5]"
        port="$match[6]"
        repo="$match[7]"
    elif [[ "$url" =~ $ssh ]]; then
        host="$match[3]"
        repo="$match[6]"
    elif [[ "$url" =~ $scp ]]; then
        host="$match[1]"
        repo="$match[3]"
    else
        return 1
    fi
    [[ -z "$port" ]] || (( 10#$port > 0 && 10#$port <= 65535 )) || return 1
    repo="${repo%/}"
    repo="${repo%.git}"
    [[ -n "$repo" && "$host" != *..* && "/$repo/" != *//* &&
       "/$repo/" != */../* && "/$repo/" != */./* ]] || return 1
    print -r -- "$scheme://$host/$repo"
}

# 推送完成后再等一次独立输入，打开网页失败也不改变 Git 的成功结果。
offer_remote_page() {
    local page="$1"
    if [[ -z "$page" ]]; then
        report "$YELLOW" '无法确定唯一的远端网页，已跳过打开。'
        return 0
    fi
    report "$LINK" "$page"
    drain_pending_input 0.05
    ask '是否打开远端？直接回车打开，输入任意字符再回车跳过。'
    if [[ -z "$REPLY" ]]; then
        command open "$page" || report "$YELLOW" '⚠ 推送已成功，浏览器未能启动，请手动打开上面的地址。'
    fi
}

# 在当前活动行显示实际进度。纯文本输出只保留各阶段汇总。
git_push_status_line() {
    (( progress_tty )) || return 0
    local seconds=$(( EPOCHSECONDS - progress_start )) frame='|/-\'
    local message="$1"
    if (( COLUMNS > 0 && COLUMNS < 90 )); then
        message="${2:-$1}"
    fi
    printf '\r\033[2K%s%s  %ds %s%s' "$BODY" "$message" "$seconds" "${frame[$((seconds % 4 + 1))]}" "$RESET"
}
# 日志只收经过脱敏的诊断。认证提示由 Git 自行在控制终端读取。
git_push_diagnostic() {
    local message="${1//$'\033'\[[0-9\;]#[a-zA-Z]/}"
    message="${message//[[:cntrl:]]/}"
    message="${message//(#i)(https|http|ssh|git):\/\/[^[:space:]]##/[远端]}"
    if [[ "${message:l}" == *(authorization|password|passwd|token|credential|cookie|bearer|secret|private-key|ghp_|github_pat_|glpat-)* ]]; then
        message='Git 返回了涉及认证的诊断，已隐藏敏感内容，请检查凭据及仓库权限。'
    fi
    report "$YELLOW" "$message"
}
# 写入数据按 Git 的原始单位展示。只有采到了字节数才可估算写入阶段均速。
git_push_rate() {
    local size="$1" unit="$2" reported="$3"
    local -F elapsed=$(( EPOCHREALTIME - write_start )) bytes="$size"
    amount="$size $unit"
    case "$unit" in
        KiB) (( bytes *= 1024 )) ;;
        MiB) (( bytes *= 1048576 )) ;;
        GiB) (( bytes *= 1073741824 )) ;;
        TiB) (( bytes *= 1099511627776 )) ;;
    esac
    if [[ -n "$reported" ]]; then
        rate="$reported"
    elif (( elapsed >= 0.1 )); then
        printf -v rate '均 %.1f KiB/s' "$(( bytes / elapsed / 1024 ))"
    else
        rate='未采样'
    fi
}
# Git 写包按回车刷新，远端反馈按换行输出。保持前台管道，不另起抢占输入的任务。
git_push_receive() {
    local count="$1" buffer='' chunk='' line='' rc=0 empty_reply=0 newline=$'\n'
    local rate_label='Git 写入速率'
    local auth_prompt=0 phase='连接远端' amount='未采样' rate='未采样' objects='' percent=''
    local -F write_start=0
    local stage='^(Counting|Compressing) objects:[[:space:]]+([0-9]+)%'
    local lfs='^Uploading LFS objects:[[:space:]]+([0-9]+)%[[:space:]]+\(([0-9]+)/([0-9]+)\),[[:space:]]+([0-9.]+ [A-Za-z]+)([[:space:]]+\|[[:space:]]+([0-9.]+ [A-Za-z]+/s))?'
    local pattern='^Writing objects:[[:space:]]+([0-9]+)%[[:space:]]+\(([0-9]+)/([0-9]+)\)'
    local transfer=',[[:space:]]+([0-9]+([.][0-9]+)?)[[:space:]]+(bytes?|[KMGT]iB)([[:space:]]+\|[[:space:]]+([0-9]+([.][0-9]+)?[[:space:]]+(bytes?|[KMGT]iB)/s))?'
    while true; do
        rc=0
        sysread -s 8192 -t 0.25 chunk || rc=$?
        case "$rc" in
            0) buffer+="${chunk//$'\r'/$newline}" ;;
            4) ;;
            5) buffer+=$'\n' ;;
            *) return 1 ;;
        esac
        while [[ "$buffer" == *$'\n'* ]]; do
            line="${buffer%%$'\n'*}"
            buffer="${buffer#*$'\n'}"
            [[ -n "$line" ]] || continue
            auth_prompt=0
            if [[ "$line" =~ "$lfs" ]]; then
                rate_label='LFS 上传速率'
                phase="LFS $match[2]/$match[3] $match[1]%"
                amount="$match[4]"
                rate="${match[6]:-未采样}"
            elif [[ "$line" == 'Enumerating objects:'* || "$line" =~ "$stage" ]]; then
                rate_label='Git 写入速率'
                phase='枚举对象'
                if [[ "$line" =~ "$stage" ]]; then
                    [[ "$match[1]" == Counting ]] && phase="统计对象 $match[2]%" || phase="压缩对象 $match[2]%"
                fi
                objects='' amount='未采样' rate='未采样' write_start=0
            elif [[ "$line" =~ "$pattern" ]]; then
                if (( ! write_start )); then
                    rate_label='Git 写入速率'
                    amount='未采样' rate='未采样'
                    write_start="$EPOCHREALTIME"
                fi
                percent="$match[1]%"
                objects="$match[2]/$match[3]"
                phase="对象 $objects $percent"
                [[ "$percent" != '100%' ]] || phase+="（等待远端确认）"
                if [[ "$line" =~ "$transfer" ]]; then
                    git_push_rate "$match[1]" "$match[3]" "$match[5]"
                fi
            elif [[ "$line" == *'Empty reply from server'* ]]; then
                empty_reply=1
            elif [[ "$line" == (error:*|fatal:*|hint:*|warning:*|' ! '*|remote:*|ssh:*|*'Permission denied'*|*'Host key verification failed'*) ]]; then
                [[ "$line" != 'remote: Resolving deltas:'* ]] || continue
                (( ! progress_tty )) || printf '\r\033[2K'
                git_push_diagnostic "$line"
            fi
        done
        (( rc != 5 )) || break
        if [[ "$buffer" == (Username*|Password*|*'passphrase for key'*|*'verification code'*)': '* ]]; then
            (( ! progress_tty )) || printf '\r\033[2K'
            printf '%s请输入 Git 认证信息：%s' "$RED" "$RESET" >&2
            buffer=''
            auth_prompt=1
        elif (( ! auth_prompt )); then
            git_push_status_line "已核对文件 $count/$count  $phase  累计 $amount  $rate_label $rate" "已核对文件 $count/$count  $phase  $amount  $rate"
        fi
    done
    (( ! progress_tty )) || printf '\r\033[2K'
    [[ -n "$objects" || "$phase" == LFS* ]] || phase='Git 未报告写入对象'
    report "$BODY" "已核对文件 $count/$count  ${phase%（等待远端确认）}  累计 $amount  $rate_label $rate"
    if (( empty_reply )); then
        report "$YELLOW" '⚠ Empty reply from server：远端或链路未返回 HTTP 响应。请先核对远端分支是否已更新，检查网络及「Git操作 → 配置 Git 动态代理」。'
    fi
    return 0
}
# 确认前消费排队的按键，避免多按一次回车就重复推送。
confirm_retry() {
    case "$1" in
        130|143) exit "$1" ;;
    esac
    report "$RED" "✖ $2" >&2
    drain_pending_input 0.05
    ask "直接回车重试$3，输入任意字符再回车结束。"
    [[ -z "$REPLY" ]] || stop_task '已停止重试，保留已完成的操作。' 130
}
# 检查提交中每个文件条目，不把提交里的文件数当作 Git 实际传输对象数。
run_git_push() {
    emulate -L zsh
    setopt pipefail extendedglob
    zmodload zsh/system && zmodload zsh/datetime || stop_task '无法加载推送进度模块。'
    local ref="refs/heads/$1" snapshot='' record='' progress_tty=0 progress_start="$EPOCHSECONDS"
    local total=0 done_files=0 percent=0 last=-1
    local -a codes
    [[ -t 1 && -n "$BODY" && "${TERM:-dumb}" != dumb ]] && progress_tty=1
    snapshot="$(command git rev-parse --verify "$ref^{commit}")" || stop_task '无法读取待推送提交。'
    total="$(command git ls-tree -r --full-tree "$snapshot" | LC_ALL=C /usr/bin/awk '$2 == "blob" { n++ } END { print n+0 }')" || stop_task '无法统计提交文件。'
    report "$BODY" "检查提交快照　文件 0/$total"
    command git ls-tree -r -z --full-tree "$snapshot" | while IFS= read -r -d '' record; do
        [[ "${record%%$'\t'*}" == *' blob '* ]] || continue
        (( ++done_files ))
        percent=$(( 100 * done_files / (total > 0 ? total : 1) ))
        if (( percent != last )); then
            git_push_status_line "检查文件 $done_files/$total  $percent%"
            last="$percent"
        fi
    done
    codes=("${pipestatus[@]}")
    (( ! progress_tty )) || printf '\r\033[2K'
    (( ! codes[1] && ! codes[2] && done_files == total )) || stop_task '快照读取失败，已停止推送。'
    report "$BODY" "文件 $total/$total 已核对，准备推送。对象数、累计字节和写入速率以 Git 报告为准。"
    # 只重试传输，始终使用第一次确认的提交、分支和目的地。
    while true; do
        if [[ "$ACTION" == git-push ]]; then
            check_repository
            check_origin
        else
            verify_commit_target
            resolve_destination
        fi
        [[ "$(command git rev-parse --verify "$ref^{commit}")" == "$snapshot" ]] ||
            stop_task '待推送的分支或提交已变化，已停止推送。'
        progress_start="$EPOCHSECONDS"
        LC_ALL=C command git push -u --progress --no-follow-tags --recurse-submodules=no -- "$REMOTE_NAME" "${ref}:refs/heads/${DEST_BRANCH:-$1}" 2>&1 | git_push_receive "$total"
        codes=("${pipestatus[@]}")
        if (( ! codes[1] )); then
            (( ! codes[2] )) || report "$YELLOW" '⚠ Git 已推送成功，但进度输出不完整。'
            return 0
        fi
        confirm_retry "$codes[1]" "推送失败。保留提交 ${snapshot[1,12]} 和目标 $REMOTE_NAME/${DEST_BRANCH:-$BRANCH}。" '推送'
    done
}

# 只认目标目录自己的工作树，同时支持子模块和 worktree 的 gitdir 指针。
check_repository() {
    local root="" metadata="" common="" identity=""
    [[ ! -L .git && ( -d .git || -f .git ) && "$PWD" -ef . &&
       "$(/usr/bin/stat -f '%d:%i' "$PWD")" == "$TARGET_ID" ]] ||
        stop_task '请选择自身含 .git 的 Git 仓库根目录。'
    root="$(command git rev-parse --show-toplevel 2>/dev/null)" &&
        [[ "$root" -ef . ]] || stop_task '当前文件夹不是有效的 Git 工作树根目录。'
    metadata="$(command git rev-parse --absolute-git-dir)" &&
        common="$(command git rev-parse --git-common-dir)" &&
        identity="$(/usr/bin/stat -f '%d:%i' "$metadata")/$(/usr/bin/stat -f '%d:%i' "$common")" ||
        stop_task '无法核实 Git 元数据。'
    [[ -z "${JOBS_GIT_PUSH_REPOSITORY_ID:-}" || "$identity" == "$JOBS_GIT_PUSH_REPOSITORY_ID" ]] ||
        stop_task '选择后 Git 元数据已变化，请重新右键。'
    [[ -z "$GIT_ID" || "$GIT_ID" == "$identity" ]] || stop_task 'Git 仓库已被替换，已停止。'
    GIT_ID="$identity"
}
# 保留 Git 配置的实际推送目的地，展示时去掉 URL 凭据和查询参数。
check_origin() {
    local fetch="" push=""
    fetch="$(command git remote get-url -- "$REMOTE_NAME" 2>/dev/null)" &&
        push="$(command git remote get-url --push --all -- "$REMOTE_NAME" 2>/dev/null)" &&
        [[ -n "$fetch" && -n "$push" ]] || stop_task "未配置 $REMOTE_NAME，请先通过打开或复制 Git 远程地址添加远端。"
    [[ -z "$REMOTE_URL" || ( "$REMOTE_URL" == "$fetch" && "$PUSH_URL" == "$push" ) ]] ||
        stop_task "$REMOTE_NAME 的地址已改变，请重新选择。"
    REMOTE_URL="$fetch"
    PUSH_URL="$push"
}
# 远端鉴权失败或连接中断不能当作空仓库。
query_heads() {
    local listing="" row="" name="" dest=""
    local pattern='^([[:xdigit:]]{40}|[[:xdigit:]]{64})[[:space:]]refs/heads/(.+)$'
    HEADS=()
    if [[ "$REMOTE_URL" != "$PUSH_URL" ]]; then
        dest="${REMOTE_URL%%[\?\#]*}"
        dest="${dest/(#b)(*:\/\/)*@/${match[1]}}"
        report "$LINK" "origin 查询地址　${(V)dest}"
    fi
    for dest in "${(@f)PUSH_URL}"; do
        dest="${dest%%[\?\#]*}"
        dest="${dest/(#b)(*:\/\/)*@/${match[1]}}"
        report "$LINK" "origin 推送地址　${(V)dest}"
    done
    while true; do
        report "$BODY" '正在查询 origin 的远程分支…'
        listing="$(LC_ALL=C command git ls-remote --heads -- origin 2> >(while IFS= read -r row; do git_push_diagnostic "$row" >&2; done))" && break
        confirm_retry "$?" '查询 origin 失败，请检查网络、代理、地址和读取权限。未执行推送。' '查询'
        check_repository
        check_origin
    done
    [[ -n "$listing" ]] || return 0
    for row in "${(@f)listing}"; do
        [[ "$row" =~ "$pattern" ]] || stop_task '远程分支列表格式异常。'
        name="$match[2]"
        command git check-ref-format "refs/heads/$name" || stop_task '远端返回了无效分支名。'
        HEADS+=("$name")
    done
}
# 保证单选且必须由用户确认，禁用外部 fzf 配置中的自动选择和自定义按键。
pick_head() {
    local selector='' selection='' result=0 item=''
    local -a opts
    selector="$(whence -p fzf)" || selector=''
    [[ -x "$selector" ]] || selector=/opt/homebrew/bin/fzf
    [[ -x "$selector" ]] || selector=/usr/local/bin/fzf
    unset FZF_DEFAULT_COMMAND FZF_DEFAULT_OPTS FZF_DEFAULT_OPTS_FILE
    [[ -x "$selector" ]] && "$selector" --version >/dev/null ||
        stop_task '需要 fzf，请先运行 brew install fzf 或修复安装。'
    opts=(--no-multi --sync --layout=reverse --no-sort --expect=left
          --bind=up:up,down:down,esc:abort,ctrl-c:abort
          --prompt='origin/ ' --header='↑/↓ 选择、回车确认推送同名本地分支，← 返回上一层，Esc 取消')
    [[ -n "$BODY" ]] || opts+=(--no-color)
    print -rl -- probe | "$selector" "${opts[@]}" --filter=probe >/dev/null ||
        stop_task 'fzf 不支持分支选择所需选项，请更新 fzf。'
    report "$BODY" "共 ${#HEADS} 个远程分支，请在 fzf 选择推送目标。"
    drain_pending_input 0.05
    selection="$(print -rl -- "${HEADS[@]}" | "$selector" "${opts[@]}")" || result=$?
    if [[ "$selection" == left || "$selection" == left$'\n'* ]]; then
        drain_pending_input 0.12
        return 1
    fi
    case "$result" in
        0) ;;
        1|130) stop_task '已取消选择，未推送。' 130 ;;
        *) stop_task 'fzf 运行失败，未推送。' ;;
    esac
    BRANCH="${selection#$'\n'}"
    for item in "${HEADS[@]}"; do
        [[ "$BRANCH" != "$item" ]] || return 0
    done
    stop_task '未选择有效的远程分支，未推送。'
}
# 仅在查询成功且没有任何 heads 时接收新分支名，空回车使用 main。
name_head() {
    local checked=''
    report "$BODY" 'origin 还没有远程分支。'
    while true; do
        read_branch || return 1
        BRANCH="${REPLY:-main}"
        if checked="$(command git check-ref-format --branch "$BRANCH" 2>/dev/null)" &&
           [[ "$checked" == "$BRANCH" && "${BRANCH:u}" != HEAD ]]; then
            return 0
        fi
        report "$YELLOW" '⚠ 分支名无效，请重新输入。'
    done
}
# 返回首屏后重新查询，不复用先前的分支列表。
choose_branch() {
    while true; do
        check_repository
        check_origin
        query_heads
        if (( ${#HEADS} )); then
            pick_head && return 0
        else
            name_head && return 0
        fi
        show_script_intro_and_wait "$PWD"
    done
}
# 严格推送同名本地分支，绝不悄悄改用 HEAD 或强推。
push_branch() {
    check_repository
    check_origin
    command git show-ref --verify --quiet "refs/heads/$BRANCH" ||
        stop_task "找不到同名本地分支 $BRANCH，请检查分支名和本地提交。未推送。"
    report "$BODY" "推送 $BRANCH → origin/$BRANCH"
    run_git_push "$BRANCH"
    report "$GREEN" "✔ 已同步至 origin/$BRANCH 并设置上游。"
    offer_remote_page "$(push_web_url "$PUSH_URL")"
}
# 只在仓库仍无远端时操作，避免在终端等待期间覆盖其它工具刚写入的配置。
require_no_remote() {
    local remotes=''
    check_repository
    remotes="$(command git remote)" || stop_task '无法读取远端列表。'
    [[ -z "$remotes" ]] || stop_task '仓库已配置远端，未覆盖。请重新右键。'
}

# 使用已有 GitHub CLI 身份。显式指定 github.com，不从所选目录或上层 Git 仓库推断账号。
github_account() {
    GH_BIN="$(whence -p gh)" || GH_BIN=''
    [[ -x "$GH_BIN" ]] || GH_BIN=/opt/homebrew/bin/gh
    [[ -x "$GH_BIN" ]] || GH_BIN=/usr/local/bin/gh
    [[ -x "$GH_BIN" ]] || stop_task '需要 GitHub CLI，请先运行 brew install gh 和 gh auth login --hostname github.com。'
    export GH_PROMPT_DISABLED=1 GH_NO_UPDATE_NOTIFIER=1 GH_PAGER=cat
    unset GH_DEBUG
    local login_pattern='^[A-Za-z0-9][A-Za-z0-9_-]*$'
    ACCOUNT="$("$GH_BIN" api --hostname github.com user --jq .login 2>/dev/null)" &&
        [[ "$ACCOUNT" =~ "$login_pattern" ]] ||
        stop_task '无法确认 GitHub 账号，请检查网络和 gh auth status --hostname github.com，必要时先运行 gh auth login。'
    report "$BODY" "将在 GitHub 账号 $ACCOUNT 下创建公开空仓库。确认名称后立即创建，任何人都可查看。"
}
# 文件夹名和手填名称使用同一套规则，不改写非法字符。
valid_repository_name() {
    local LC_ALL=C valid='^[A-Za-z0-9._-]{1,100}$'
    [[ "$1" =~ "$valid" && "$1" != . && "$1" != .. && "${1:l}" != *.git ]]
}
read_name() {
    local default_name="${PWD:t}" prompt
    if valid_repository_name "$default_name"; then
        prompt="GitHub 仓库名（默认：$default_name，直接回车即创建）　"
    else
        default_name=''
        prompt='GitHub 仓库名（文件夹名不符合规则，请手动输入，回车即创建）　'
    fi
    while true; do
        drain_pending_input 0.05
        ask "$prompt"
        NAME="${REPLY:-$default_name}"
        if valid_repository_name "$NAME"; then
            return 0
        fi
        report "$YELLOW" '⚠ 请输入 1 至 100 个英文字母、数字、点、短横线或下划线。不能使用 .、.. 或以 .git 结尾。'
    done
}
# 只在明确的名称冲突或非法名称时重问。请求断开时可能已成功，不能自动重复创建。
create_remote() {
    local response='' expected=''
    while true; do
        read_name
        require_no_remote
        expected="https://github.com/$ACCOUNT/$NAME"
        if response="$("$GH_BIN" api --hostname github.com --method POST user/repos \
            --raw-field "name=$NAME" --field private=false --field auto_init=false \
            --jq 'select(.private == false and .visibility == "public") | .html_url' 2>&1)"; then
            [[ "$response" == "$expected" ]] ||
                stop_task "创建请求已返回，但无法核实仓库地址或可见性。请先核对 $expected，勿重复创建。"
            WEB_URL="$response"
            report "$GREEN" '✔ 已创建 GitHub 公开仓库。'
            report "$LINK" "$WEB_URL"
            return 0
        fi
        case "${response:l}" in
            *401*|*403*|*429*|*'rate limit'*|*abuse*)
                stop_task 'GitHub 拒绝了请求，请检查登录、建仓权限或 API 速率限制。' ;;
            *422*name*|*name*422*|*'name already exists'*)
                report "$YELLOW" '⚠ GitHub 未接受此名称，可能已被占用，请更换仓库名。' ;;
            *) stop_task "创建请求未获确认，请先核对 $expected 和网络状态，避免重复创建。" ;;
        esac
    done
}


# 接受常用的 Git 网络地址。HTTP 凭据、密码和查询参数均不得写入配置。
remote_page() {
    local address="$1" page='' authority='' port=''
    [[ "$address" != *[\?\#]* && "$address" != *[[:cntrl:][:space:]\\]* ]] || return 1
    case "$address" in
        https://*|http://*|ssh://*|git://*)
            authority="${address#*://}"
            authority="${authority%%/*}"
            if [[ "$address" == ssh://* ]]; then
                [[ "$authority" != *@* || "${authority%@*}" == [[:alnum:]_.-]## ]] || return 1
            else
                [[ "$authority" != *@* ]] || return 1
            fi
            if [[ "$authority" == *:[0-9]## ]]; then
                port="${authority##*:}"
                (( ${#port} <= 5 && 10#$port >= 1 && 10#$port <= 65535 )) || return 1
            fi ;;
        *@*:*) ;;
        *) return 1 ;;
    esac
    page="$(push_web_url "$address")" || return 1
    [[ "${page:l}" != *'%2e'* && "${page:l}" != *'%2f'* && "${page:l}" != *'%5c'* ]] || return 1
    print -r -- "$page"
}
configure_remote() {
    local address='' page='' stored=''
    require_no_remote
    while true; do
        drain_pending_input 0.05
        ask '请粘贴 Git 远程地址（直接回车进入 GitHub 建仓确认）　'
        address="$REPLY"
        if [[ -z "$address" ]]; then
            drain_pending_input 0.05
            ask '是否创建 GitHub 公开空仓库并写入 origin？直接回车同意，输入任意字符再回车取消。'
            [[ -z "$REPLY" ]] || stop_task '已取消，未创建或写入远端。' 130
            require_no_remote
            github_account
            create_remote
            page="$WEB_URL"
            address="$page.git"
            break
        fi
        page="$(remote_page "$address")" && break
        report "$YELLOW" '⚠ 请使用 HTTPS 或 SSH 仓库地址，不要包含密码、令牌、查询参数或片段。'
    done
    require_no_remote
    command git remote add origin "$address" || stop_task '无法添加 origin，请检查本仓配置。'
    stored="$(command git config --local --get-all remote.origin.url)" &&
        [[ "$stored" == "$address" ]] || stop_task 'origin 写入结果无法核实，请检查仓库配置。'
    report "$GREEN" '✔ 已写入 origin，未提交或推送。'
    if [[ "$ACTION" == git_remote_copier ]]; then
        print -rn -- "$address" | command pbcopy || stop_task '已配置远端，但复制失败。'
        report "$GREEN" '✔ 已复制 Git 远程地址。'
    else
        report "$LINK" "$page"
        command open "$page" || stop_task '已配置远端，但浏览器未能打开，请手动访问上面的地址。'
    fi
}

# 提交组合只推送当前分支。未配置上游时用 origin 同名分支，拒绝不明确的映射。
resolve_destination() {
    local remote='' merge=''
    remote="$(command git config --get-all "branch.$BRANCH.remote")" || remote=''
    merge="$(command git config --get-all "branch.$BRANCH.merge")" || merge=''
    if [[ -z "$remote" && -z "$merge" ]]; then
        remote=origin
        merge="refs/heads/$BRANCH"
    fi
    [[ -n "$remote" && "$remote" != (.|-*|*[[:space:][:cntrl:]]*) && "$merge" == refs/heads/* ]] &&
        command git check-ref-format "$merge" ||
        stop_task '当前分支的上游不明确，请先核对 Git 配置。'
    [[ -z "$DEST_BRANCH" || ( "$REMOTE_NAME" == "$remote" && "refs/heads/$DEST_BRANCH" == "$merge" ) ]] ||
        stop_task '当前分支的上游已改变，已停止推送。'
    REMOTE_NAME="$remote"
    DEST_BRANCH="${merge#refs/heads/}"
    check_origin
    [[ "$PUSH_URL" != *$'\n'* ]] || stop_task '推送地址不唯一，已停止推送。'
}
# 用户确认期间，不允许另一窗口切换分支、更新暂存区或替换待推送的提交。
verify_commit_target() {
    check_repository
    [[ "$(command git symbolic-ref -q HEAD)" == "refs/heads/$BRANCH" &&
       "$(command git rev-parse --verify -q HEAD)" == "$COMMIT_ID" ]] ||
        stop_task '当前分支或提交已变化，请重新执行。'
}
stage_and_commit() {
    local tree='' summary='' page='' marker='' location=''
    check_repository
    for marker in MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD rebase-merge rebase-apply sequencer; do
        location="$(command git rev-parse --git-path "$marker")" || stop_task '无法核实当前 Git 状态。'
        [[ ! -e "$location" ]] || stop_task '请先在终端完成或中止正在进行的合并、变基或拣选操作。'
    done
    [[ -z "$(command git ls-files -u)" ]] || stop_task '工作树存在未解决的冲突，已停止。'
    if [[ "$ACTION" != git-add ]]; then
        BRANCH="$(command git symbolic-ref -q HEAD)" || stop_task '当前 HEAD 未指向本地分支。'
        BRANCH="${BRANCH#refs/heads/}"
        COMMIT_ID="$(command git rev-parse --verify -q HEAD)" || COMMIT_ID=''
        verify_commit_target
        [[ "$ACTION" == git-add-commit ]] || resolve_destination
    fi
    if [[ "$ACTION" == git-add* ]]; then
        command git add -A -- . || stop_task '暂存失败，已停止。请检查暂存区。'
        report "$GREEN" '✔ 已暂存整个工作树的改动。'
    fi
    summary="$(command git diff --cached --shortstat)" || stop_task '无法读取暂存区。'
    report "$BODY" "暂存区　${summary:-无改动}"
    [[ "$ACTION" != git-add ]] || return 0
    tree="$(command git write-tree)" || stop_task '存在冲突或暂存区不可用，已停止。'
    drain_pending_input 0.05
    ask '请输入提交说明（直接回车使用空说明，无改动也会创建提交）　'
    verify_commit_target
    [[ "$ACTION" == git-add-commit ]] || resolve_destination
    [[ "$(command git write-tree)" == "$tree" ]] || stop_task '暂存区已变化，请重新核对后提交。'
    command git commit --allow-empty --allow-empty-message -m "$REPLY" || stop_task '提交失败，未推送。'
    COMMIT_ID="$(command git rev-parse --verify HEAD)" || stop_task '无法核实新提交。'
    report "$GREEN" "✔ 已提交 ${COMMIT_ID[1,12]}。"
    [[ "$ACTION" != git-add-commit ]] || return 0
    verify_commit_target
    resolve_destination
    page="$(push_web_url "$PUSH_URL")" || page=''
    [[ -z "$page" ]] || report "$LINK" "$page"
    drain_pending_input 0.05
    ask "是否推送 $BRANCH → $REMOTE_NAME/$DEST_BRANCH？直接回车推送，输入任意字符再回车仅保留本地提交。"
    [[ -z "$REPLY" ]] || return 0
    run_git_push "$BRANCH"
    report "$GREEN" "✔ 已同步至 $REMOTE_NAME/$DEST_BRANCH 并设置上游。"
    offer_remote_page "$page"
}

main() {
    show_script_intro_and_wait "$@" # 在执行前说明范围。
    prepare_target "$@" # 绑定右键目标。
    case "$ACTION" in
        git_remote|git_remote_copier) configure_remote ;;
        git-push)
            choose_branch
            push_branch ;;
        *) stage_and_commit ;;
    esac
}
main "$@"
