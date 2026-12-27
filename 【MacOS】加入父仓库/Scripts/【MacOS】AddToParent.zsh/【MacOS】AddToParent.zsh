#!/bin/zsh -f
# shell: zsh
# 🪆 加入父仓库。只登记选中的 Git 根目录，保留子仓历史及父仓其它暂存。
# 不联网、提交或推送。没有父仓时，只有明确同意才初始化直属上级。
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

LOG_FILE='' GREEN='' BODY='' RED='' RESET='' LINK=''
CHILD='' PARENT='' RELATIVE='' CHILD_HEAD='' CHILD_ID='' PARENT_ID=''
CHILD_GIT='' PARENT_GIT='' PARENT_COMMON='' NEW_PARENT=0
REMOTE_URL='' MODULE_URL='' MODULES='' ABSORB=0
INDEX_LOCK='' MODULE_LOCK='' BACKUP='' LOCK_ID='' MODULE_LOCK_ID='' PROBE='' PROBE_ID=''

report() {
    printf '%s%s%s\n' "$1" "$2" "$RESET"
    [[ -z "$LOG_FILE" ]] || print -r -- "$2" >> "$LOG_FILE"
}

stop_task() {
    report "$RED" "✖ $1" >&2
    exit "${2:-1}"
}

ask() {
    printf '%s%s%s' "$RED" "$1" "$RESET"
    IFS= read -r REPLY || stop_task '输入结束，已取消。' 130
}

show_intro() {
    local title="${JOBS_GIT_PUSH_MENU_TITLE:-🪆 加入父仓库}"
    if [[ -t 0 && -t 1 && -n "$TERM" && "$TERM" != dumb && -z "${NO_COLOR+x}" &&
          "${PLAIN_OUTPUT:-0}" != 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]]; then
        GREEN=$'\033[1;32m' BODY=$'\033[0;32m' RED=$'\033[1;31m' RESET=$'\033[0m' LINK=$'\033[32;4m'
    fi
    [[ "$title" != *[[:cntrl:]]* ]] || title='🪆 加入父仓库'
    report "$GREEN" "$title"
    report "$BODY" '1、把所选仓库作为子模块加入最近的父仓库，只暂存 .gitmodules 和当前提交指针。'
    report "$BODY" '2、保留子仓历史和未提交改动。可安全迁移时，将子仓 .git 元数据归入父仓 modules 目录。'
    report "$BODY" '3、不联网、不提交、不推送。确认前按 Ctrl+C 取消，执行中断会保留已完成的步骤。'
    report "$BODY" '4、日志保存在系统临时目录 JobsGitParent.*，不会记录输入的地址。'
    [[ -t 0 && -t 1 ]] || stop_task '请从右键菜单或交互终端运行。' 2
}

# 每次只读取传入工作树，禁用继承的索引、路径选择以及缺失对象的自动获取。
prepare_target() {
    setopt NO_NOMATCH PIPE_FAIL EXTENDED_GLOB
    trap 'exit 130' INT
    trap 'exit 143' TERM HUP
    unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE GIT_OBJECT_DIRECTORY \
          GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_NAMESPACE GIT_PREFIX GIT_SHALLOW_FILE \
          GIT_LITERAL_PATHSPECS GIT_GLOB_PATHSPECS GIT_NOGLOB_PATHSPECS GIT_ICASE_PATHSPECS \
          GIT_CONFIG GIT_CONFIG_COUNT GIT_CONFIG_PARAMETERS GIT_CEILING_DIRECTORIES
    export GIT_TERMINAL_PROMPT=0 GIT_OPTIONAL_LOCKS=0 GIT_NO_LAZY_FETCH=1 GIT_ALLOW_PROTOCOL=''
    [[ $# == 1 && "$1" == /* && -d "$1" && ! -L "$1" ]] || stop_task '请选择单个真实仓库根目录。'
    CHILD="${1:A}"
    [[ "$CHILD" != / && "${CHILD:l}/" != */.git/* && "$CHILD" != *[[:cntrl:]\\]* ]] ||
        stop_task '不支持根目录、Git 元数据目录或含特殊控制字符的路径。'
    command git --version >/dev/null || stop_task '请先安装 Git 命令行工具。'
    LOG_FILE="$(/usr/bin/mktemp "${TMPDIR:-/tmp}/JobsGitParent.XXXXXXXX")" || stop_task '不能创建临时日志。'
    report '' "日志　$LOG_FILE"
    report '' "子仓　$CHILD"
}

file_id() {
    /usr/bin/stat -f '%d:%i' "$1" 2>/dev/null
}

# 工作树、gitdir、commondir 分别核对，gitfile 不允许借用外层仓的身份。
repository_identity() {
    local dir="$1" root metadata common
    [[ -d "$dir" && ! -L "$dir" && ! -L "$dir/.git" && ( -d "$dir/.git" || -f "$dir/.git" ) ]] || return 1
    root="$(command git -C "$dir" rev-parse --show-toplevel 2>/dev/null)" && [[ "$root" -ef "$dir" ]] || return 1
    metadata="$(command git -C "$dir" rev-parse --absolute-git-dir)" || return 1
    common="$(command git -C "$dir" rev-parse --git-common-dir)" || return 1
    [[ "$common" == /* ]] || common="$dir/$common"
    [[ -d "$metadata" && -d "$common" ]] || return 1
    REPO_GIT="${metadata:A}"
    REPO_COMMON="${common:A}"
    REPO_ID="$(file_id "$dir")/$(file_id "$REPO_GIT")/$(file_id "$REPO_COMMON")"
    [[ "$REPO_ID" == <->:<->/<->:<->/<->:<-> ]]
}

# 从直属上级开始逐层检查。损坏的标记、裸仓不能被跳过，也不能当作可初始化的目录。
inspect_layout() {
    local candidate="${CHILD:h}"
    repository_identity "$CHILD" || stop_task '所选目录本层没有有效 Git 工作树。'
    CHILD_GIT="$REPO_GIT"
    CHILD_ID="$REPO_ID"
    [[ -z "$JOBS_GIT_PUSH_EXPECTED_ID" || "$JOBS_GIT_PUSH_EXPECTED_ID" == "${CHILD_ID%%/*}" ]] &&
    [[ -z "$JOBS_GIT_PUSH_REPOSITORY_ID" || "$JOBS_GIT_PUSH_REPOSITORY_ID" == "${CHILD_ID#*/}" ]] ||
        stop_task '点击后子仓或元数据已被替换，请重新右键。'
    CHILD_HEAD="$(command git -C "$CHILD" rev-parse --verify -q 'HEAD^{commit}')" || CHILD_HEAD=''
    NEW_PARENT=1
    PARENT="$candidate"
    PARENT_ID="$(file_id "$PARENT")" || stop_task '无法核实上一级目录。'
    while true; do
        [[ -x "$candidate" ]] || stop_task "无法检查上层目录　$candidate"
        if [[ -e "$candidate/.git" || -L "$candidate/.git" ]]; then
            repository_identity "$candidate" || stop_task "上层 .git 无效，已停止　$candidate"
            [[ "$REPO_COMMON" != "$CHILD_GIT" && "${REPO_ID##*/}" != "${CHILD_ID##*/}" ]] ||
                stop_task '不能把同一仓库的工作树登记为自己的子模块。'
            NEW_PARENT=0
            PARENT="$candidate"
            PARENT_ID="$REPO_ID"
            PARENT_GIT="$REPO_GIT"
            PARENT_COMMON="$REPO_COMMON"
            break
        fi
        if [[ -f "$candidate/HEAD" && -d "$candidate/objects" && -d "$candidate/refs" ]]; then
            stop_task "不能在裸仓或 Git 元数据目录中操作　$candidate"
        fi
        [[ "$candidate" != / ]] || break
        candidate="${candidate:h}"
    done
    [[ "$PARENT" != / && ( "$NEW_PARENT" == 0 || ! "$PARENT" -ef "$HOME" ) ]] ||
        stop_task '不能把磁盘根目录或用户主目录初始化为父仓库。'
    RELATIVE="${CHILD#"$PARENT"/}"
    MODULES="$PARENT/.gitmodules"
    [[ "$RELATIVE" != [-:]* && "$RELATIVE" != .gitmodules && "$RELATIVE" != /* ]] ||
        stop_task '此目录名不能安全用于子模块路径。'
}

# 不扩展 insteadOf，也不把含认证信息、查询串或远端助手指令的地址带入共享清单。
valid_url() {
    local value="$1"
    [[ -n "$value" && "$value" != -* && "$value" != *[[:cntrl:]\\]* && "$value" != *'::'* ]] || return 1
    [[ "$value" != *[\?\#]* && "$value" != *[[:space:]] ]] || return 1
    [[ "$value" != /* ]] || return 0
    [[ "$value" != *[[:space:]]* && "/$value/" != */../* && "/$value/" != */./* ]] || return 1
    local host='[[:alnum:]][[:alnum:]._-]*' login='([[:alnum:]_.-]+@)?'
    [[ "$value" =~ "^(https?|git)://$host(:[0-9]+)?/[^/].*$" ||
       "$value" =~ "^ssh://$login$host(:[0-9]+)?/[^/].*$" ||
       "$value" =~ "^[[:alnum:]_.-]+@$host:[^/].*$" ]]
}

# 只在两边恰好各有一条、且同协议同站点同命名空间的托管线路时使用相对地址。
select_url() {
    local remotes name value parent_urls child_urls
    REMOTE_URL=''
    remotes="$(command git -C "$CHILD" remote)" || stop_task '读取子仓远端失败。'
    if [[ "$remotes" != *$'\n'* ]]; then
        name="$remotes"
    else
        name=origin
    fi
    if [[ -n "$name" ]]; then
        value="$(command git -C "$CHILD" config --local --get-all "remote.$name.url")" || value=''
        valid_url "$value" && REMOTE_URL="$value"
    fi
    MODULE_URL="$REMOTE_URL"
    [[ "$NEW_PARENT" == 0 && -n "$REMOTE_URL" && "$REMOTE_URL" != /* ]] || return 0
    parent_urls="$(command git -C "$PARENT" config --local --get-regexp '^remote\..*\.url$')" || return 0
    child_urls="$(command git -C "$CHILD" config --local --get-regexp '^remote\..*\.url$')" || return 0
    [[ "$parent_urls" != *$'\n'* && "$child_urls" != *$'\n'* ]] || return 0
    local branch upstream=origin parent_url="${parent_urls#* }" source="${REMOTE_URL%/}"
    branch="$(command git -C "$PARENT" symbolic-ref --short -q HEAD)" || branch=''
    if [[ -n "$branch" ]]; then
        upstream="$(command git -C "$PARENT" config --get "branch.$branch.remote")" || upstream=origin
    fi
    # 不让缺失的上游或本地分支跟踪把相对地址解析到本机目录。
    [[ "${parent_urls%% *}" == "remote.$upstream.url" ]] || return 0
    local base="${source%/*}" repo="${source##*/}"
    parent_url="${parent_url%/}"
    valid_url "$parent_url" || return 0
    [[ "${parent_url%/*}" == "$base" && "$source" != "$parent_url" && "$repo" != [-.]* &&
       ( "${base#*://}" == */* || "$base" == *@*:* && "$base" != *://* ) ]] || return 0
    MODULE_URL="../$repo"
}

# 通配符属于文件名，不能误中相邻项目。
parent_git() {
    command git -c core.hooksPath=/dev/null -c core.fsmonitor=false -c submodule.recurse=false \
        --literal-pathspecs -C "$PARENT" "$@"
}

check_repository_state() {
    local root="$1" metadata="$2" marker unresolved
    for marker in index.lock MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD rebase-merge rebase-apply sequencer; do
        [[ ! -e "$metadata/$marker" && ! -L "$metadata/$marker" ]] || stop_task "请先处理 $root 的 $marker。"
    done
    unresolved="$(command git -C "$root" ls-files -u)" && [[ -z "$unresolved" ]] ||
        stop_task "请先处理仓库索引冲突　$root"
}

# 已登记时保留原有 section 和指针，即使子仓的 HEAD 已经向前移动。
check_registration() {
    local entry record key section value matched='' occupied=0 list
    local -a records
    [[ ! -L "$MODULES" && ( ! -e "$MODULES" || -f "$MODULES" ) ]] || stop_task '父仓 .gitmodules 类型异常。'
    entry="$(parent_git ls-files --stage -- "$RELATIVE")" || stop_task '无法读取父仓索引。'
    if [[ -f "$MODULES" ]]; then
        list="$(command git config --no-includes --file "$MODULES" --null --list)" || stop_task '.gitmodules 无法解析。'
        records=("${(@0)list}")
        for record in "${records[@]}"; do
            key="${record%%$'\n'*}"
            [[ "$key" == submodule.*.* ]] || continue
            section="${key#submodule.}"
            section="${section%.*}"
            value="${record#*$'\n'}"
            [[ "$section" != "$RELATIVE" ]] || occupied=1
            if [[ "$key" == *.path && "${value%/}" == "$RELATIVE" ]]; then
                [[ -z "$matched" ]] || stop_task '同一路径已有多份登记，请先核对 .gitmodules。'
                matched="$section"
            fi
        done
    fi
    if [[ "$entry" == 160000\ *' 0'$'\t'* && "$entry" != *$'\n'* && -n "$matched" &&
          -n "$(parent_git config --file "$MODULES" --get "submodule.$matched.url")" ]]; then
        report "$GREEN" '✔ 已加入该父仓库，保留现有登记与提交指针。'
        exit 0
    fi
    [[ -z "$entry" ]] || stop_task '父仓已跟踪此路径的文件或存在不完整的子模块指针，请先核对。'
    [[ -z "$matched" && "$occupied" == 0 ]] || stop_task '子模块路径或名称已被占用，请先核对 .gitmodules。'
    if parent_git rev-parse -q --verify HEAD >/dev/null; then
        entry="$(parent_git ls-tree HEAD -- "$RELATIVE")" && [[ -z "$entry" ]] ||
            stop_task '此路径已在父仓暂存删除，保留原有选择。'
    fi
}

# check-ignore 不接受 --literal-pathspecs。用 ./ 避免将路径首字符解析为选项。
check_ignored() {
    local item code
    for item in "$RELATIVE" .gitmodules; do
        command git -C "$PARENT" "$@" check-ignore -q -- "./$item"
        code=$?
        (( code == 1 )) || stop_task "父仓忽略或无法可靠检查 $item，未强行登记。"
    done
}

check_parent_files() {
    local destination="$PARENT_COMMON/modules/$RELATIVE" entry flags raw
    check_registration
    [[ ! -e "$PARENT_COMMON/config.lock" && ! -L "$PARENT_COMMON/config.lock" &&
       ! -L "$PARENT_GIT/index" ]] || stop_task '父仓清单、配置或索引已锁定或类型异常。'
    [[ ! -e "$destination" && ! -L "$destination" && "${destination:A}" == "$destination" ]] ||
        stop_task '父仓 modules 中存在同名元数据或链接，已保留原状。'
    if parent_git config --local --get "submodule.$RELATIVE.url" >/dev/null; then
        stop_task '父仓本地配置已有同名子模块，未覆盖。'
    fi
    entry="$(parent_git ls-files --stage -- .gitmodules)" || stop_task '无法读取 .gitmodules 索引。'
    if [[ -f "$MODULES" ]]; then
        [[ "$entry" == 100644\ *' 0'$'\t.gitmodules' ]] || stop_task '请先处理未跟踪或异常的 .gitmodules。'
        flags="$(parent_git ls-files -v -- .gitmodules)"
        raw="$(parent_git hash-object --path=.gitmodules -- "$MODULES")" &&
            [[ "$flags" == 'H .gitmodules' && "$entry" == "100644 $raw 0"$'\t.gitmodules' ]] ||
            stop_task '请先处理 .gitmodules 未暂存的修改或特殊索引标志。'
    else
        [[ -z "$entry" ]] && parent_git diff --cached --quiet -- .gitmodules ||
            stop_task '请先处理 .gitmodules 的删除。'
    fi
    check_ignored
}

check_parent() {
    check_repository_state "$PARENT" "$PARENT_GIT"
    [[ ! -e "$MODULES.lock" && ! -L "$MODULES.lock" ]] || stop_task '父仓子模块清单已锁定。'
    check_parent_files
}

confirm_plan() {
    [[ -z "$CHILD_HEAD" ]] || report '' "子仓提交　$CHILD_HEAD"
    if [[ -n "$MODULE_URL" ]]; then
        printf '登记地址　%s%s%s\n' "$LINK" "$MODULE_URL" "$RESET"
    fi
    if (( NEW_PARENT )); then
        report '' "未找到父仓库。上一级目录　$PARENT"
        ask '是否将上一级初始化为 Git 父仓库并加入当前仓库？[y/N] 默认否，输入 y、yes 或 是 确认。'
        case "${(L)REPLY}" in
            y|yes|是) ;;
            *) report '' '已取消，未创建父仓库。'; exit 130 ;;
        esac
    else
        report '' "父仓　$PARENT"
        report '' "登记路径　$RELATIVE"
        check_parent
        while true; do
            ask '直接回车加入以上父仓库，Ctrl+C 取消。'
            [[ -z "$REPLY" ]] && break
        done
    fi
    [[ -n "$CHILD_HEAD" ]] || stop_task '子仓尚无可用的 HEAD 提交，请先完成首次提交。'
    while [[ -z "$MODULE_URL" ]]; do
        ask '没有唯一且可共享的远端。请输入不含凭据的子仓克隆地址（仅写入父仓，回车取消）。'
        [[ -n "$REPLY" ]] || stop_task '已取消，未登记。' 130
        if valid_url "$REPLY"; then
            MODULE_URL="$REPLY"
        else
            report "$RED" '地址无效，请去掉凭据、查询参数和片段后重试。'
        fi
    done
}

# 确认期间目录、父子关系、提交或远端变化都必须重新点选。
recheck_plan() {
    local child_before="$CHILD_ID" parent_before="$PARENT_ID" location="$PARENT" new="$NEW_PARENT"
    local oid="$CHILD_HEAD" remote="$REMOTE_URL" url="$MODULE_URL"
    inspect_layout
    select_url
    [[ "$child_before" == "$CHILD_ID" && "$parent_before" == "$PARENT_ID" && "$location" == "$PARENT" &&
       "$new" == "$NEW_PARENT" && "$oid" == "$CHILD_HEAD" && "$remote" == "$REMOTE_URL" &&
       ( -z "$remote" || "$url" == "$MODULE_URL" ) ]] || stop_task '确认期间仓库、提交或地址发生变化，请重新右键。'
    MODULE_URL="$url"
    check_repository_state "$CHILD" "$CHILD_GIT"
    [[ ! -e "$CHILD_GIT/config.lock" ]] || stop_task '子仓配置已锁定。'
    if [[ -d "$CHILD/.git" && ! -e "$CHILD_GIT/worktrees" && ! -e "$CHILD/.gitmodules" &&
          ! -e "$CHILD_GIT/objects/info/alternates" && "$PARENT_GIT" == "$PARENT_COMMON" &&
          -z "$(command git -C "$CHILD" ls-files --stage -- .gitmodules)" ]]; then
        ABSORB=1
    fi
}

# 先在私有目录预检忽略规则，再排他创建 .git。上级目录的其他文件不会被暂存。
initialize_parent() {
    local format before="$CHILD_ID" old_head="$CHILD_HEAD" upper="$PARENT_ID"
    [[ ! -e "$MODULES" && ! -L "$MODULES" && ! -e "$MODULES.lock" && ! -L "$MODULES.lock" ]] ||
        stop_task '上级已有 .gitmodules 或锁文件，未创建父仓库。'
    format="$(command git -C "$CHILD" rev-parse --show-object-format)" || stop_task '无法确定对象格式。'
    PROBE="$(/usr/bin/mktemp -d "${LOG_FILE}.init.XXXXXXXX")" || stop_task '无法预检新仓库。'
    PROBE_ID="$(file_id "$PROBE")" || stop_task '临时目录不可用。'
    command git init -q --template= --object-format="$format" "$PROBE" || stop_task '初始化预检失败。'
    check_ignored --git-dir="$PROBE/.git" --work-tree="$PARENT"
    inspect_layout
    [[ "$NEW_PARENT" == 1 && "$PARENT_ID" == "$upper" && "$CHILD_ID" == "$before" &&
       "$CHILD_HEAD" == "$old_head" ]] || stop_task '上层目录或子仓已变化，请重新右键。'
    /bin/mkdir "$PARENT/.git" || stop_task '上级目录发生变化或无权建仓。'
    command git -C "$PARENT" init -q --template= --object-format="$format" ||
        stop_task '初始化失败，已保留新建的 .git，请检查上级目录。'
    report "$GREEN" "✔ 已初始化父仓库　$PARENT"
    inspect_layout
    [[ "$PARENT" == "${CHILD:h}" && "$NEW_PARENT" == 0 ]] || stop_task '新父仓核验失败。'
}

# 清理只属于本次操作且未替换的锁。用户原有的锁或并发写入一律不动。
TRAPEXIT() {
    local result=$?
    if [[ -n "$PROBE_ID" && "$PROBE_ID" == "$(file_id "$PROBE")" && "$PROBE" == "$LOG_FILE".init.* ]]; then
        /bin/rm -r -- "$PROBE"
    fi
    if [[ -n "$LOCK_ID" && "$LOCK_ID" == "$(file_id "$INDEX_LOCK")" ]]; then
        /bin/rm -f -- "$INDEX_LOCK"
    fi
    if [[ -n "$MODULE_LOCK_ID" && "$MODULE_LOCK_ID" == "$(file_id "$MODULE_LOCK")" ]]; then
        /bin/rm -f -- "$MODULE_LOCK"
    fi
    return "$result"
}

# 持有 Git 标准锁，在原索引副本上一次加入两个条目，避免中途失败只暂存了一半。
stage_registration() {
    local index="$PARENT_GIT/index" blob format
    format="$(parent_git rev-parse --show-object-format)"
    [[ -n "$format" && "$format" == "$(command git -C "$CHILD" rev-parse --show-object-format)" ]] ||
        stop_task '父子仓的对象格式不一致，无法登记。'
    BACKUP="$(/usr/bin/mktemp -d "$PARENT_GIT/JobsGitParent.XXXXXXXX")" || stop_task '无法保存登记前的清单与索引。'
    report '' "登记前备份　$BACKUP"
    INDEX_LOCK="$index.lock"
    MODULE_LOCK="$MODULES.lock"
    ( setopt NO_CLOBBER; : > "$INDEX_LOCK" ) || stop_task '父仓索引忙，请稍后重试。'
    LOCK_ID="$(file_id "$INDEX_LOCK")" || stop_task '索引锁异常。'
    ( setopt NO_CLOBBER; : > "$MODULE_LOCK" ) || stop_task '清单正在编辑，请稍后重试。'
    MODULE_LOCK_ID="$(file_id "$MODULE_LOCK")" || stop_task '清单锁异常。'
    check_parent_files
    if [[ -e "$index" ]]; then
        /bin/cp -p "$index" "$BACKUP/index" && /bin/cp -p "$index" "$BACKUP/next" ||
            stop_task '不能备份父仓索引。'
    fi
    if [[ -f "$MODULES" ]]; then
        /bin/cp -p "$MODULES" "$BACKUP/.gitmodules" && /bin/cp -p "$MODULES" "$BACKUP/plan" ||
            stop_task '不能备份原清单。'
    fi
    command git config --file "$BACKUP/plan" "submodule.$RELATIVE.path" "$RELATIVE" &&
    command git config --file "$BACKUP/plan" "submodule.$RELATIVE.url" "$MODULE_URL" &&
    /bin/cat "$BACKUP/plan" > "$MODULE_LOCK" || stop_task '生成 .gitmodules 失败。'
    blob="$(parent_git hash-object -w --path=.gitmodules -- "$MODULE_LOCK")" &&
    GIT_INDEX_FILE="$BACKUP/next" parent_git update-index --add \
        --cacheinfo "100644,$blob,.gitmodules" --cacheinfo "160000,$CHILD_HEAD,$RELATIVE" ||
        stop_task '暂存预检失败，原清单和索引未替换。'
    if [[ -f "$BACKUP/.gitmodules" ]]; then
        /usr/bin/cmp -s "$MODULES" "$BACKUP/.gitmodules" || stop_task '清单已变化，停止登记。'
    else
        [[ ! -e "$MODULES" && ! -L "$MODULES" ]] || stop_task '清单已变化，停止登记。'
    fi
    if [[ -f "$BACKUP/index" ]]; then
        /usr/bin/cmp -s "$index" "$BACKUP/index" || stop_task '索引已变化，停止登记。'
    else
        [[ ! -e "$index" && ! -L "$index" ]] || stop_task '索引已变化，停止登记。'
    fi
    repository_identity "$CHILD" && [[ "$REPO_ID" == "$CHILD_ID" ]] &&
        [[ "$(command git -C "$CHILD" rev-parse --verify HEAD)" == "$CHILD_HEAD" ]] &&
        repository_identity "$PARENT" && [[ "$REPO_ID" == "$PARENT_ID" ]] ||
        stop_task '工作树或子仓提交发生变化，停止登记。'
    [[ "$LOCK_ID" == "$(file_id "$INDEX_LOCK")" && "$MODULE_LOCK_ID" == "$(file_id "$MODULE_LOCK")" ]] &&
        /bin/cat "$BACKUP/next" > "$INDEX_LOCK" || stop_task '无法写入父仓索引锁。'
    /bin/mv -f "$MODULE_LOCK" "$MODULES" || stop_task '写入清单失败。'
    /bin/mv -f "$INDEX_LOCK" "$index" || stop_task '清单已更新但索引写入失败，请根据备份核对。'
    /bin/rm -f "$BACKUP/next" "$BACKUP/plan"
    report "$GREEN" '✔ 已暂存 .gitmodules 和所选仓库的提交指针。'
}

finish_registration() {
    local super entry actual registered
    parent_git submodule init -- "$RELATIVE" >/dev/null 2>&1 ||
        stop_task '已暂存关联，但本地子模块初始化失败，请核对父仓配置。'
    registered="$(parent_git config --local --get "submodule.$RELATIVE.url")"
    [[ -n "$registered" && ( "$MODULE_URL" != ../* || "${registered%/}" == "${REMOTE_URL%/}" ) ]] ||
        stop_task '子模块已暂存，但父仓本地地址与计划不一致，未移动子仓元数据。'
    if (( ABSORB )); then
        parent_git submodule absorbgitdirs -- "$RELATIVE" >/dev/null 2>&1 ||
            stop_task '关联已登记，但 .git 元数据归集失败，请检查父仓 modules 目录。'
        repository_identity "$CHILD" && [[ -f "$CHILD/.git" && "$REPO_GIT" -ef "$PARENT_GIT/modules/$RELATIVE" ]] ||
            stop_task '未能核实子仓元数据归集结果。'
    else
        report '' '子仓已有独立元数据指针、关联工作树或嵌套依赖，保留原元数据位置。'
    fi
    actual="$(command git -C "$CHILD" rev-parse --verify HEAD)" &&
    super="$(command git -C "$CHILD" rev-parse --show-superproject-working-tree)" &&
    entry="$(parent_git ls-files --stage -- "$RELATIVE")" &&
    [[ "$actual" == "$CHILD_HEAD" && "$super" -ef "$PARENT" && "$entry" == "160000 $CHILD_HEAD 0"$'\t'* &&
       "$(parent_git config --file "$MODULES" --get "submodule.$RELATIVE.path")" == "$RELATIVE" &&
       "$(parent_git config --file "$MODULES" --get "submodule.$RELATIVE.url")" == "$MODULE_URL" ]] ||
        stop_task '登记后核验未通过，请检查父仓清单、索引与子仓工作树。'
    report "$GREEN" "✔ 已加入父仓库　$PARENT　子仓提交 ${CHILD_HEAD[1,12]}。未提交、未推送。"
}

main() {
    show_intro # 说明操作范围和退出方式。
    prepare_target "$@" # 隔离 Git 环境，读取 Finder 目标。
    inspect_layout # 核实子仓根和最近的外层工作树。
    select_url # 只读取本地的可共享地址。
    confirm_plan # 没有父仓时默认否。
    recheck_plan # 不复用等待输入前可能已经失效的目标。
    if (( NEW_PARENT )); then
        initialize_parent # 只在明确同意后初始化直属上级。
    fi
    check_parent # 复查忽略规则、索引、已有登记和元数据位置。
    stage_registration # 只暂存清单和目标 gitlink。
    finish_registration # 初始化本地关联，归集并核验。
}

main "$@"
