"""Integration fixtures only: no user's project, SDK, cache, or menu registration is changed."""
# JOBS_TERMINAL_STYLE_GUARD_V1_BEGIN
# 保存与恢复由监督进程负责；导入本模块时不接管终端。
def _jobs_terminal_style_bootstrap_v1():
    import os as _os
    import base64 as _base64
    import json as _json
    import shutil as _shutil
    import subprocess as _subprocess
    import sys as _sys
    import tempfile as _tempfile

    _entry = _os.path.abspath(__file__)
    if _os.environ.get("JOBS_TERMINAL_STYLE_REEXEC") == _entry:
        _os.environ.pop("JOBS_TERMINAL_STYLE_REEXEC", None)
        return
    if (getattr(_sys, "frozen", False) or not _sys.stdin or not _sys.stdout
            or not _sys.stdin.isatty() or not _sys.stdout.isatty()
            or "NO_COLOR" in _os.environ
            or _os.environ.get("PLAIN_OUTPUT") == "1"
            or _os.environ.get("IS_SOURCETREE_RUNTIME") == "1"
            or any(_key.upper().startswith(("SOURCETREE", "SOURCE_TREE"))
                   for _key in _os.environ)):
        return
    if _os.name != "nt" and (_os.environ.get("TERM", "") in ("", "dumb")
                             or _os.environ.get("TMUX") or _os.environ.get("STY")):
        return
    _original = getattr(_sys, "orig_argv", None)
    _module_start = False
    for _argument in list(_original[1:]) if _original else []:
        if _argument == "--" or _os.path.abspath(_argument) == _entry:
            break
        if _argument in ("-c", "-m"):
            _module_start = True
            break
    if _module_start:
        _os.environ.update(NO_COLOR="1", PLAIN_OUTPUT="1", FORCE_COLOR="0", CLICOLOR="0")
        return
    _command = [_sys.executable] + (list(_original[1:]) if _original else list(_sys.argv))
    _environment = _os.environ.copy()
    _environment["JOBS_TERMINAL_STYLE_REEXEC"] = _entry
    _shell_core = r"""# 临时保护当前终端配色，业务进程自行管理原有退出清理。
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
    jobs_style_applied_rows=''
    jobs_style_changed=0
    jobs_style_applied_complete=0
    jobs_style_query_active=0
    jobs_style_recovery=''
    jobs_style_exit_status=0
    jobs_style_esc=$(printf '\033')
    jobs_style_bel=$(printf '\007')
    # 只接受本次请求对应的 RGB 响应；非协议输入使本次探测失败。
    jobs_terminal_style_query() {
        jobs_style_query_key=$1
        printf '\033]%s;?\007' "$jobs_style_query_key" > /dev/tty || return 1
        jobs_style_reply=''
        for jobs_style_attempt in 1 2 3; do
            jobs_style_piece=$(dd bs=256 count=1 2>/dev/null < /dev/tty)
            jobs_style_reply=$jobs_style_reply$jobs_style_piece
            case $jobs_style_reply in
                *"$jobs_style_bel"|*"$jobs_style_esc\\") break ;;
                '') ;;
                "$jobs_style_esc"*) ;;
                *) break ;;
            esac
        done
        case $jobs_style_reply in
            "$jobs_style_esc]$jobs_style_query_key;rgb:"*"$jobs_style_bel")
                jobs_style_rgb=${jobs_style_reply#"$jobs_style_esc]$jobs_style_query_key;rgb:"}
                jobs_style_rgb=${jobs_style_rgb%"$jobs_style_bel"}
                ;;
            "$jobs_style_esc]$jobs_style_query_key;rgb:"*"$jobs_style_esc\\")
                jobs_style_rgb=${jobs_style_reply#"$jobs_style_esc]$jobs_style_query_key;rgb:"}
                jobs_style_rgb=${jobs_style_rgb%"$jobs_style_esc\\"}
                ;;
            *) return 1 ;;
        esac
        jobs_style_normalized=$(printf '%s\n' "$jobs_style_rgb" | LC_ALL=C awk -F/ '
            NF != 3 { exit 1 }
            {
                for (i = 1; i <= 3; i++) {
                    h = tolower($i)
                    if (length(h) < 1 || length(h) > 4 || h ~ /[^0-9a-f]/) exit 1
                    n = 0
                    for (j = 1; j <= length(h); j++) n = n * 16 + index("0123456789abcdef", substr(h, j, 1)) - 1
                    value[i] = int(n * 65535 / (16 ^ length(h) - 1) + 0.5)
                }
                printf "%d/%d/%d", value[1], value[2], value[3]
            }
        ') || return 1
        [ -n "$jobs_style_normalized" ]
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
    # 检测到后续改色时只恢复仍由本次保护持有的项，保留独立恢复入口。
    jobs_terminal_style_cleanup() {
        jobs_style_result=$1
        trap '' HUP INT TERM
        if [ "$jobs_style_query_active" = 1 ]; then
            stty "$jobs_style_stty" 2>/dev/null < /dev/tty || :
            jobs_style_query_active=0
        fi
        if [ "$jobs_style_changed" = 1 ]; then
            jobs_style_cleanup_ok=0
            jobs_style_conflicts=''
            jobs_style_restore_safe=''
            if [ "$jobs_style_applied_complete" = 1 ]; then
                jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || jobs_style_stty=''
                if [ -n "$jobs_style_stty" ] && stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty; then
                    jobs_style_query_active=1
                    jobs_style_cleanup_ok=1
                    while IFS='|' read -r jobs_style_key jobs_style_expected jobs_style_original; do
                        [ -n "$jobs_style_key" ] || continue
                        if ! jobs_terminal_style_query "$jobs_style_key"; then
                            jobs_style_cleanup_ok=0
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
                    stty "$jobs_style_stty" 2>/dev/null < /dev/tty || jobs_style_cleanup_ok=0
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
                printf '终端配色未能安全自动恢复；确认覆盖当前配色后可运行：sh "%s"\n' "$jobs_style_recovery" >&2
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
    trap 'jobs_style_exit_status=129; exit 129' HUP
    trap 'jobs_style_exit_status=130; exit 130' INT
    trap 'jobs_style_exit_status=143; exit 143' TERM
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
    while IFS='|' read -r jobs_style_key jobs_style_original; do
        [ -n "$jobs_style_key" ] || continue
        if ! jobs_terminal_style_query "$jobs_style_key"; then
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
        printf '%s\n' '无法核实本次临时配色，已停止启动业务。' >&2
        jobs_style_exit_status=1
        exit 1
    fi
    jobs_style_applied_complete=1
    if [ "$jobs_style_targets_ok" != 1 ]; then
        jobs_terminal_style_cleanup 0 continue
        jobs_style_changed=0
        if [ "$jobs_style_cleanup_status" != 0 ]; then
            jobs_style_exit_status=1
            exit 1
        fi
        trap 'jobs_style_exit_status=129; exit 129' HUP
        trap 'jobs_style_exit_status=130; exit 130' INT
        trap 'jobs_style_exit_status=143; exit 143' TERM
        printf '%s\n' '终端未接受本次配色，已恢复原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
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
"""
    _powershell_core = r"""$__jobsTerminalCommand = @($args)
# BEGIN JOBS_TERMINAL_STYLE_V1 - session-only colors; no profile or registry changes.
function New-JobsTerminalStyleState {
    if ($PSVersionTable.PSVersion.Major -lt 5) { return @{ JobsTerminalPlainFallback = $true; Before = @{} } }
    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT -or $Host.Name -ne 'ConsoleHost') { return $null }
    if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected -or [Console]::IsErrorRedirected) { return $null }
    if ((Test-Path Env:NO_COLOR) -or $env:TERM -ieq 'dumb' -or $env:PLAIN_OUTPUT -eq '1') { return $null }
    foreach ($key in [Environment]::GetEnvironmentVariables().Keys) {
        if ([string]$key -match '^(?i:SOURCE_?TREE)') { return $null }
    }
    if (-not ('Jobs.TerminalStyleV1.Native' -as [type])) {
        try {
        Add-Type -ErrorAction Stop -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
namespace Jobs.TerminalStyleV1 {
    public static class Native {
        [StructLayout(LayoutKind.Explicit, Size=20, CharSet=CharSet.Unicode)]
        public struct InputRecord {
            [FieldOffset(0)] public ushort Kind;
            [FieldOffset(4)] public int Down;
            [FieldOffset(8)] public ushort Repeat;
            [FieldOffset(10)] public ushort Key;
            [FieldOffset(12)] public ushort Scan;
            [FieldOffset(14)] public char Character;
            [FieldOffset(16)] public uint Modifiers;
        }
        [DllImport("kernel32.dll")] static extern IntPtr GetStdHandle(int n);
        [DllImport("kernel32.dll")] static extern IntPtr GetConsoleWindow();
        [DllImport("kernel32.dll")] static extern bool GetConsoleMode(IntPtr h, out uint mode);
        [DllImport("kernel32.dll")] static extern bool SetConsoleMode(IntPtr h, uint mode);
        [DllImport("kernel32.dll")] static extern uint WaitForSingleObject(IntPtr h, uint milliseconds);
        [DllImport("kernel32.dll")] static extern bool GetNumberOfConsoleInputEvents(IntPtr h, out uint count);
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode, ExactSpelling=true)] static extern bool ReadConsoleInputW(IntPtr h, [Out] InputRecord[] records, uint count, out uint read);
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode, ExactSpelling=true)] static extern bool WriteConsoleInputW(IntPtr h, InputRecord[] records, uint count, out uint written);
        const string OwnerName = "JOBS_TERMINAL_STYLE_WINDOWS_OWNER";
        static readonly string[] Keys = { "10", "11", "4;0", "4;1", "4;2", "4;3", "4;4", "4;5", "4;6", "4;7", "4;8", "4;9", "4;10", "4;11", "4;12", "4;13", "4;14", "4;15" };
        static readonly string[] Hex = { "000000", "ff5f56", "5fd787", "ffd75f", "5fafff", "d787ff", "5fd7ff", "eeeeee", "9e9e9e", "ff8787", "87ffaf", "ffff87", "87bfff", "ffafff", "afffff", "ffffff" };
        static readonly Regex Reply = new Regex("\\x1b\\](?<key>10|11|4;[0-9]{1,2});(?<rgb>rgb:[0-9a-f]{1,4}/[0-9a-f]{1,4}/[0-9a-f]{1,4})(?:\\x07|\\x1b\\\\)", RegexOptions.IgnoreCase);
        public sealed class State {
            public IntPtr Input, Output;
            public uint OutputMode;
            public ConsoleColor Foreground, Background;
            public Dictionary<string,string> Original, Applied;
            public string Owner, PreviousOwner, Recovery;
            public bool Active, ModeChanged, Fallback;
            public Dictionary<string,string> EnvironmentBefore = new Dictionary<string,string>();
        }
        static string Escape(string key, string value) { return "\x1b]" + key + ";" + value + "\x07"; }
        static string Rgb(string hex) { return "rgb:" + hex.Substring(0,2) + "/" + hex.Substring(2,2) + "/" + hex.Substring(4,2); }
        static string Normal(string rgb) {
            string[] parts = rgb.Substring(4).Split('/');
            for (int n=0; n<3; n++) {
                int maximum = (1 << (4 * parts[n].Length)) - 1;
                int value = Convert.ToInt32(parts[n],16);
                parts[n] = ((value * 65535L + maximum/2) / maximum).ToString("x4");
            }
            return String.Join("/",parts);
        }
        // Preserve unrelated key/window records instead of consuming user input during color queries.
        static Dictionary<string,string> Query(State state) {
            uint pending;
            if (!GetNumberOfConsoleInputEvents(state.Input,out pending) || pending != 0) { return null; }
            StringBuilder commands = new StringBuilder();
            foreach (string key in Keys) { commands.Append(Escape(key,"?")); }
            Console.Write(commands.ToString());
            List<InputRecord> records = new List<InputRecord>();
            List<int> characterIndices = new List<int>();
            StringBuilder text = new StringBuilder();
            Dictionary<string,string> result = new Dictionary<string,string>();
            Stopwatch timer = Stopwatch.StartNew();
            try {
                while (timer.ElapsedMilliseconds < 600) {
                    if (result.Count == Keys.Length && GetNumberOfConsoleInputEvents(state.Input,out pending) && pending == 0) { break; }
                    if (WaitForSingleObject(state.Input,20) != 0) { continue; }
                    InputRecord[] item = new InputRecord[1]; uint read;
                    if (!ReadConsoleInputW(state.Input,item,1,out read) || read != 1) { break; }
                    int index = -1;
                    if (item[0].Kind == 1 && item[0].Character != '\0') {
                        if (item[0].Down != 0) { index = text.Length; text.Append(item[0].Character); }
                        else if (text.Length != 0 && text[text.Length-1] == item[0].Character) { index = text.Length-1; }
                    }
                    records.Add(item[0]); characterIndices.Add(index);
                    foreach (Match match in Reply.Matches(text.ToString())) {
                        string key = match.Groups["key"].Value;
                        if (Array.IndexOf(Keys,key) >= 0) { result[key] = match.Groups["rgb"].Value; }
                    }
                }
            } finally {
                bool[] used = new bool[text.Length];
                foreach (Match match in Reply.Matches(text.ToString())) {
                    for (int n=match.Index; n<match.Index+match.Length; n++) { used[n] = true; }
                }
                List<InputRecord> replay = new List<InputRecord>();
                for (int n=0; n<records.Count; n++) {
                    int index = characterIndices[n];
                    if (index < 0 || !used[index]) { replay.Add(records[n]); }
                }
                if (replay.Count != 0) {
                    uint written;
                    if (!WriteConsoleInputW(state.Input,replay.ToArray(),(uint)replay.Count,out written) || written != replay.Count) {
                        Console.Error.WriteLine("[Jobs] Could not replay terminal input; color protection is unavailable.");
                        result.Clear();
                    }
                }
            }
            return result.Count == Keys.Length ? result : null;
        }
        static void Plain(State state) {
            foreach (string key in new string[] { "NO_COLOR", "PLAIN_OUTPUT", "FORCE_COLOR", "CLICOLOR", "ANSI_COLORS_DISABLED" }) {
                state.EnvironmentBefore[key] = Environment.GetEnvironmentVariable(key);
                Environment.SetEnvironmentVariable(key, key == "FORCE_COLOR" || key == "CLICOLOR" ? "0" : "1");
            }
            state.Fallback = true;
        }
        public static void Enter(State state) {
            try {
                state.Input = GetStdHandle(-10); state.Output = GetStdHandle(-11);
                uint inputMode;
                if (!GetConsoleMode(state.Input,out inputMode) || !GetConsoleMode(state.Output,out state.OutputMode)) { Plain(state); return; }
                IntPtr window = GetConsoleWindow();
                if (window == IntPtr.Zero) { Plain(state); return; }
                string identity = window.ToInt64().ToString("x");
                state.PreviousOwner = Environment.GetEnvironmentVariable(OwnerName);
                if (!String.IsNullOrEmpty(state.PreviousOwner)) {
                    string[] owner = state.PreviousOwner.Split(':');
                    int pid; long started;
                    if (owner.Length == 3 && owner[0] == identity && Int32.TryParse(owner[1],out pid) && Int64.TryParse(owner[2],out started)) {
                        try { if (Process.GetProcessById(pid).StartTime.ToUniversalTime().Ticks == started) { return; } } catch {}
                    }
                }
                state.Foreground = Console.ForegroundColor; state.Background = Console.BackgroundColor;
                if ((state.OutputMode & 4) == 0) {
                    if (!SetConsoleMode(state.Output,state.OutputMode | 4)) { Plain(state); return; }
                    state.ModeChanged = true;
                }
                state.Original = Query(state);
                if (state.Original == null) { Restore(state); Plain(state); return; }
                state.Applied = new Dictionary<string,string>();
                state.Applied["10"] = "rgb:ff/ff/ff"; state.Applied["11"] = "rgb:00/00/00";
                for (int n=0; n<16; n++) { state.Applied["4;"+n] = Rgb(Hex[n]); }
                StringBuilder restore = new StringBuilder();
                foreach (string key in Keys) { restore.Append(Escape(key,state.Original[key])); }
                string encoded = Convert.ToBase64String(Encoding.UTF8.GetBytes(restore.ToString()));
                state.Recovery = Path.Combine(Path.GetTempPath(),"JobsTerminalStyle-"+Process.GetCurrentProcess().Id+"-"+Guid.NewGuid().ToString("N")+".ps1");
                string manual = "# Restore only the session colors saved by this Jobs script.\r\n"+
                    "if ([Console]::IsOutputRedirected) { throw 'Run in the original console.' }\r\n"+
                    "Add-Type -Namespace Jobs -Name RecoveryConsole -MemberDefinition '[System.Runtime.InteropServices.DllImport(\"kernel32.dll\")] public static extern System.IntPtr GetStdHandle(int n); [System.Runtime.InteropServices.DllImport(\"kernel32.dll\")] public static extern bool GetConsoleMode(System.IntPtr h, out uint m); [System.Runtime.InteropServices.DllImport(\"kernel32.dll\")] public static extern bool SetConsoleMode(System.IntPtr h, uint m);'\r\n"+
                    "$h = [Jobs.RecoveryConsole]::GetStdHandle(-11); [uint32]$m = 0\r\n"+
                    "if (-not [Jobs.RecoveryConsole]::GetConsoleMode($h, [ref]$m)) { throw 'Run in the original console.' }\r\n"+
                    "try {\r\nif (-not [Jobs.RecoveryConsole]::SetConsoleMode($h, ($m -bor 4))) { throw 'Cannot enable terminal recovery.' }\r\n"+
                    "[Console]::Write([Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('"+encoded+"')))\r\n"+
                    "[Console]::ForegroundColor = [ConsoleColor]"+((int)state.Foreground)+"\r\n"+
                    "[Console]::BackgroundColor = [ConsoleColor]"+((int)state.Background)+"\r\n"+
                    "[Console]::Write([string][char]27 + '[39;49m')\r\n"+
                    "} finally { [void][Jobs.RecoveryConsole]::SetConsoleMode($h, $m) }\r\n";
                File.WriteAllText(state.Recovery,manual,new UTF8Encoding(false));
                state.Owner = identity+":"+Process.GetCurrentProcess().Id+":"+Process.GetCurrentProcess().StartTime.ToUniversalTime().Ticks;
                Environment.SetEnvironmentVariable(OwnerName,state.Owner);
                state.Active = true;
                foreach (string key in Keys) { Console.Write(Escape(key,state.Applied[key])); }
                Console.ForegroundColor = ConsoleColor.White; Console.BackgroundColor = ConsoleColor.Black;
                Dictionary<string,string> check = Query(state);
                foreach (string key in Keys) {
                    if (check == null || Normal(check[key]) != Normal(state.Applied[key])) { Restore(state); Plain(state); return; }
                }
            } catch (Exception error) {
                Restore(state); Plain(state);
                Console.Error.WriteLine("[Jobs] Terminal style unavailable: " + error.Message);
            }
        }
        public static void Restore(State state) {
            if (state == null) { return; }
            try {
                if (state.Active) {
                    Dictionary<string,string> current = Query(state);
                    bool complete = current != null;
                    if (current != null) {
                        bool restoreForeground = Console.ForegroundColor == ConsoleColor.White && Normal(current["10"]) == Normal(state.Applied["10"]) && Normal(current["4;15"]) == Normal(state.Applied["4;15"]);
                        bool restoreBackground = Console.BackgroundColor == ConsoleColor.Black && Normal(current["11"]) == Normal(state.Applied["11"]) && Normal(current["4;0"]) == Normal(state.Applied["4;0"]);
                        foreach (string key in Keys) {
                            if (Normal(current[key]) == Normal(state.Applied[key])) { Console.Write(Escape(key,state.Original[key])); }
                            else if (Normal(current[key]) != Normal(state.Original[key])) {
                                complete = false; Console.Error.WriteLine("[Jobs] Kept a concurrent color change: " + key);
                            }
                        }
                        if (restoreForeground) { Console.ForegroundColor = state.Foreground; Console.Write("\x1b[39m"); }
                        if (restoreBackground) { Console.BackgroundColor = state.Background; Console.Write("\x1b[49m"); }
                    }
                    if (complete) {
                        Dictionary<string,string> check = Query(state);
                        foreach (string key in Keys) { if (check == null || Normal(check[key]) != Normal(state.Original[key])) { complete = false; } }
                    }
                    if (complete) { File.Delete(state.Recovery); }
                    else { Console.Error.WriteLine("[Jobs] Color restore needs review. Manual recovery: powershell -NoProfile -File \""+state.Recovery+"\""); }
                }
            } catch (Exception error) {
                Console.Error.WriteLine("[Jobs] Color restore failed: "+error.Message+"; recovery: "+state.Recovery);
            } finally {
                if (state.Owner != null && Environment.GetEnvironmentVariable(OwnerName) == state.Owner) { Environment.SetEnvironmentVariable(OwnerName,state.PreviousOwner); }
                state.Active = false;
                uint currentMode;
                if (state.ModeChanged && GetConsoleMode(state.Output,out currentMode) && currentMode == (state.OutputMode | 4)) { SetConsoleMode(state.Output,state.OutputMode); }
                state.ModeChanged = false;
                if (state.Fallback) {
                    foreach (KeyValuePair<string,string> pair in state.EnvironmentBefore) {
                        string applied = pair.Key == "FORCE_COLOR" || pair.Key == "CLICOLOR" ? "0" : "1";
                        if (Environment.GetEnvironmentVariable(pair.Key) == applied) { Environment.SetEnvironmentVariable(pair.Key,pair.Value); }
                    }
                    state.Fallback = false;
                }
            }
        }
    }
}
'@
        } catch {
            [Console]::Error.WriteLine('[Jobs] Terminal style setup failed; using plain output: ' + $_.Exception.Message)
            return @{ JobsTerminalPlainFallback = $true; Before = @{} }
        }
    }
    return New-Object Jobs.TerminalStyleV1.Native+State
}
# Guard setup is optional; failure keeps business behavior and the user's original terminal settings.
function Start-JobsTerminalStyle {
    param($State)
    if ($State -is [Collections.IDictionary] -and $State.Contains('JobsTerminalPlainFallback')) {
        foreach ($key in @('NO_COLOR', 'PLAIN_OUTPUT', 'FORCE_COLOR', 'CLICOLOR', 'ANSI_COLORS_DISABLED')) {
            $State.Before[$key] = [Environment]::GetEnvironmentVariable($key)
            [Environment]::SetEnvironmentVariable($key, $(if (@('FORCE_COLOR', 'CLICOLOR') -contains $key) { '0' } else { '1' }))
        }
        return
    }
    if ($null -ne $State) { [Jobs.TerminalStyleV1.Native]::Enter($State) }
}
# A finally block also runs for script exit and Ctrl+C; direct .NET calls avoid stopped pipelines.
function Stop-JobsTerminalStyle {
    param($State)
    if ($State -is [Collections.IDictionary] -and $State.Contains('JobsTerminalPlainFallback')) {
        foreach ($key in $State.Before.Keys) {
            $applied = if (@('FORCE_COLOR', 'CLICOLOR') -contains $key) { '0' } else { '1' }
            if ([Environment]::GetEnvironmentVariable($key) -ceq $applied) { [Environment]::SetEnvironmentVariable($key, $State.Before[$key]) }
        }
        return
    }
    if ($null -ne $State) { [Jobs.TerminalStyleV1.Native]::Restore($State) }
}
# END JOBS_TERMINAL_STYLE_V1

$__jobsTerminalStyleState = $null
$__jobsTerminalExitCode = 0
try {
    $__jobsTerminalStyleState = New-JobsTerminalStyleState
    Start-JobsTerminalStyle $__jobsTerminalStyleState
    if ($null -eq $__jobsTerminalCommand -or $__jobsTerminalCommand.Count -eq 0) { throw 'A program is required.' }
    $__jobsTerminalProgram = $__jobsTerminalCommand[0]
    $__jobsTerminalArguments = @()
    if ($__jobsTerminalCommand.Count -gt 1) { $__jobsTerminalArguments = @($__jobsTerminalCommand[1..($__jobsTerminalCommand.Count-1)]) }
    $LASTEXITCODE = 0
    & $__jobsTerminalProgram @__jobsTerminalArguments
    $__jobsTerminalCommandSucceeded = $?
    $__jobsTerminalExitCode = $LASTEXITCODE
    if (-not $__jobsTerminalCommandSucceeded -and $__jobsTerminalExitCode -eq 0) { $__jobsTerminalExitCode = 1 }
} finally {
    Stop-JobsTerminalStyle $__jobsTerminalStyleState
}
exit $__jobsTerminalExitCode
"""
    _interrupted = False
    # 等监督进程完成恢复后再退出，避免 Ctrl+C 提前关闭控制终端。
    def _wait(_arguments):
        nonlocal _interrupted
        _process = _subprocess.Popen(_arguments, env=_environment)
        while True:
            try:
                return _process.wait()
            except KeyboardInterrupt:
                _interrupted = True
                continue
    try:
        if _os.name == "nt":
            _powershell = _shutil.which("powershell.exe") or _shutil.which("pwsh.exe")
            if not _powershell:
                _os.environ.update(NO_COLOR="1", PLAIN_OUTPUT="1", FORCE_COLOR="0", CLICOLOR="0")
                return
            with _tempfile.TemporaryDirectory(prefix="jobs-terminal-style-") as _directory:
                _wrapper = _os.path.join(_directory, "guard.ps1")
                with open(_wrapper, "w", encoding="utf-8-sig", newline="\n") as _file:
                    _file.write(_powershell_core)
                # 原参数经 JSON 交给原生 Python 数组，避开旧 Windows PowerShell 的参数重解析。
                _environment["JOBS_TERMINAL_STYLE_PYTHON_COMMAND"] = _json.dumps(_command, ensure_ascii=False)
                _receipt = _os.path.join(_directory, "started")
                _environment["JOBS_TERMINAL_STYLE_PYTHON_RECEIPT"] = _receipt
                _bridge_source = """import json, os, subprocess, sys
command = json.loads(os.environ.pop('JOBS_TERMINAL_STYLE_PYTHON_COMMAND'))
with open(os.environ.pop('JOBS_TERMINAL_STYLE_PYTHON_RECEIPT'), 'wb') as receipt:
    receipt.write(b'started')
process = subprocess.Popen(command)
while True:
    try:
        result = process.wait()
        break
    except KeyboardInterrupt:
        continue
sys.exit(result if result >= 0 else 128 - result)
"""
                _bridge = "exec(__import__('base64').b64decode('" + _base64.b64encode(_bridge_source.encode()).decode() + "'))"
                _result = _wait([_powershell, "-NoProfile", "-ExecutionPolicy", "Bypass",
                                 "-File", _wrapper, _sys.executable, "-c", _bridge])
                if not _os.path.exists(_receipt) and not _interrupted and _result not in (129, 130, 143, -1073741510, 0xC000013A):
                    _os.environ.update(NO_COLOR="1", PLAIN_OUTPUT="1", FORCE_COLOR="0", CLICOLOR="0")
                    print("终端配色保护未能启动，保持原配色并使用纯文本。", file=_sys.stderr)
                    return
        else:
            _result = _wait(["/bin/sh", "-c", _shell_core + '\njobs_terminal_style_run "$@"\n',
                             "jobs-terminal-style", *_command])
    except KeyboardInterrupt:
        raise SystemExit(130) from None
    except OSError:
        _os.environ.update(NO_COLOR="1", PLAIN_OUTPUT="1", FORCE_COLOR="0", CLICOLOR="0")
        print("终端配色保护未能启动，保持原配色并使用纯文本。", file=_sys.stderr)
        return
    if _result in (-1073741510, 0xC000013A):
        raise SystemExit(130)
    raise SystemExit(_result if _result >= 0 else 128 - _result)


if __name__ == "__main__":
    _jobs_terminal_style_bootstrap_v1()
# JOBS_TERMINAL_STYLE_GUARD_V1_END

import json, os, pathlib, pty, select, shutil, subprocess, tempfile, time, unittest
import runpy
import fcntl
import struct
import termios
_layout = runpy.run_path(str(pathlib.Path(__file__).resolve().parents[3] / "Tests/SourceLayoutHelper.py/SourceLayoutHelper.py"))
source_script = _layout["source_script"]
shell_library = _layout["shell_library"]

ROOT = pathlib.Path(__file__).resolve().parents[2]
DART = pathlib.Path(os.environ.get('JOBS_TEST_DART', str(ROOT/'.fvm/flutter_sdk/bin/cache/dart-sdk/bin/dart')))
ENGINE = source_script(ROOT/'Scripts/Tools/FlutterProjectTools.dart')

def write(p, text, executable=False):
    p.parent.mkdir(parents=True, exist_ok=True); p.write_text(text)
    if executable: p.chmod(0o755)

def terminal(argv, env, answer='\n', responses=()):
    master, slave = pty.openpty()
    fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack('HHHH', 50, 130, 0, 0))
    proc = subprocess.Popen(argv, stdin=slave, stdout=slave, stderr=slave, env=env, close_fds=True)
    os.close(slave); os.write(master, answer.encode()); data=b''; deadline=time.time()+25
    pending = list(responses)
    try:
        while time.time()<deadline:
            if select.select([master],[],[],0.1)[0]:
                try: chunk=os.read(master,65536)
                except OSError: break
                if not chunk:break
                data+=chunk
                if pending and pending[0][0].encode() in data:
                    _, reply = pending.pop(0)
                    os.write(master, reply.encode())
            if proc.poll() is not None:
                try:
                    while select.select([master],[],[],0)[0]:data+=os.read(master,65536)
                except OSError:pass
                break
        try: proc.wait(timeout=1)
        except subprocess.TimeoutExpired: proc.kill(); raise AssertionError('timeout: '+data.decode(errors='replace'))
        return proc.wait(),data.decode(errors='replace')
    finally:os.close(master)

class ToolsTests(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory(prefix='jobs-flutter-fixture-');self.base=pathlib.Path(self.temp.name).resolve()
        self.project=self.base/"工程 space ' $(literal)"; self.sdk=self.base/'fvm/versions/3.22.0'
        write(self.project/'pubspec.yaml','name: fixture\ndependencies:\n  flutter:\n    sdk: flutter\n');(self.project/'lib').mkdir()
        write(self.project/'.fvmrc','{"flutter":"3.22.0"}')
        write(self.sdk/'bin/flutter', '''#!/bin/sh
printf '%s\\n' "$*" >> "$JOBS_TRACE"
case "$1" in
 --version) echo '{"frameworkVersion":"3.22.0","dartSdkVersion":"3.4.0"}' ;;
 doctor) if [ "$JOBS_BAD_BASE" = 1 ]; then echo '[!] Android toolchain'; echo 'Doctor found issues in 1 category.'; else echo 'No issues found!'; fi ;;
 build) echo '  hap    Build a Harmony application.' ;;
 *) exit 19 ;;
esac
''',True)
        dart=self.sdk/'bin/cache/dart-sdk/bin/dart';dart.parent.mkdir(parents=True);dart.symlink_to(DART)
        (self.project/'.fvm').mkdir();(self.project/'.fvm/flutter_sdk').symlink_to(self.sdk)
        write(self.base/'bin/fvm','#!/bin/sh\necho 4.0.0\n',True)
        self.env=dict(os.environ,HOME=str(self.base),PATH=str(self.base/'bin')+':/usr/bin:/bin',JOBS_TRACE=str(self.base/'trace'))
        write(self.sdk/'packages/flutter/pubspec.yaml','name: flutter\n')
        self.packages=[{'name':'flutter','rootUri':(self.sdk/'packages/flutter').as_uri()}]
    def tearDown(self):self.temp.cleanup()
    def action(self,action,answer='\n',preview=False):return terminal([str(DART),str(ENGINE),action,str(self.project)]+(['--dry-run'] if preview else []),self.env,answer)
    def plugin(self,name,kotlin=False,namespace=False):
        root=self.base/'shared-cache'/name
        write(root/'pubspec.yaml',f'name: {name}\nflutter:\n  plugin:\n    platforms:\n      android:\n        package: dev.{name}\n')
        write(root/'android/src/main/AndroidManifest.xml',f'<manifest package="dev.{name}"/>')
        path=root/('android/build.gradle.kts' if kotlin else 'android/build.gradle')
        write(path,'// namespace in comment is not a declaration\nandroid {\n'+('    namespace = "dev.existing"\n' if namespace else '')+'}\n')
        self.packages.append({'name':name,'rootUri':root.as_uri()})
        write(self.project/'.dart_tool/package_config.json',json.dumps({'configVersion':2,'packages':self.packages}))
        return path
    def test_missing_fvm_never_runs_global(self):
        (self.project/'.fvmrc').unlink();write(self.base/'bin/flutter','#!/bin/sh\ntouch "$HOME/global-called"\n',True)
        code,out=self.action('native-doctor','\nn\n');self.assertNotEqual(code,0);self.assertFalse((self.base/'global-called').exists());self.assertFalse((self.base/'trace').exists())
    def test_namespace_only_resolved_plugins_and_backup_collisions(self):
        a=self.plugin('one');b=self.plugin('two');c=self.plugin('kotlin',True);existing=self.plugin('existing',namespace=True)
        untouched=self.base/'shared-cache/unused/android/build.gradle';write(untouched,'android {}\n');before=[p.read_text() for p in [a,b,c,existing,untouched]]
        code,out=self.action('repair-namespace','REPAIR\n');self.assertEqual(code,0,out)
        self.assertIn("namespace 'dev.one'",a.read_text());self.assertIn("namespace 'dev.two'",b.read_text());self.assertIn('namespace = "dev.kotlin"',c.read_text())
        self.assertEqual(existing.read_text(),before[3]);self.assertEqual(untouched.read_text(),before[4])
        manifest=next((self.project/'.jobs_flutter_backups').glob('*/manifest.json'));records=json.loads(manifest.read_text());self.assertEqual(len(records),3)
        self.assertEqual(len({r['backup'] for r in records}),3)
        for r in records:self.assertIn((manifest.parent/r['backup']).read_text(),before[:3])
        code,out=self.action('repair-namespace',preview=True);self.assertEqual(code,0,out);self.assertIn('0 个文件',out)
    def test_namespace_cancel_and_preview_do_not_write(self):
        p=self.plugin('one');before=p.read_bytes()
        for preview,answer in [(True,'\n'),(False,'\n')]:
            code,out=self.action('repair-namespace',answer,preview);self.assertEqual(code,0,out);self.assertEqual(p.read_bytes(),before);self.assertFalse((self.project/'.jobs_flutter_backups').exists())
    def test_imports_only_real_directives_and_keep_encoded_delimiters(self):
        content="""/* outer /* nested */ import '%E4%B8%AD.dart'; */
// import '%E4%B8%AD.dart';
const text = "import '%E4%B8%AD.dart';";
import 'package:app/%E4%B8%AD.dart';
export '%E4%B8%AD%2Fsecret.dart';
"""
        a=self.project/'lib/a/same.dart';b=self.project/'lib/b/same.dart';write(a,content);write(b,content)
        ignored=self.project/'build/generated.dart';write(ignored,content)
        code,out=self.action('repair-imports','REPAIR\n');self.assertEqual(code,0,out)
        self.assertEqual(a.read_text(),content.replace("import 'package:app/%E4%B8%AD.dart'","import 'package:app/中.dart'"));self.assertEqual(a.read_text(),b.read_text());self.assertEqual(ignored.read_text(),content)
        records=json.loads(next((self.project/'.jobs_flutter_backups').glob('*/manifest.json')).read_text());self.assertEqual(len(records),2)
    def test_backup_symlink_refused(self):
        p=self.plugin('one');before=p.read_bytes();(self.base/'external').mkdir();(self.project/'.jobs_flutter_backups').symlink_to(self.base/'external')
        code,out=self.action('repair-namespace','REPAIR\n');self.assertNotEqual(code,0);self.assertEqual(p.read_bytes(),before);self.assertEqual(list((self.base/'external').iterdir()),[])
    def harmony(self):
        tool=self.base/'clt';self.env['TOOL_HOME']=str(tool)
        for d in ['ets','native','toolchains']:(tool/f'sdk/default/openharmony/{d}').mkdir(parents=True)
        for path in ['node/bin/node','ohpm/bin/ohpm','hvigor/bin/hvigorw','sdk/default/openharmony/toolchains/hdc','jbr/bin/java']:write(tool/path,'#!/bin/sh\necho fixture-tool-version\n',True)
        for path in ['ohos/build-profile.json5','ohos/oh-package.json5','ohos/AppScope/app.json5','ohos/hvigorfile.ts']:write(self.project/path,'{}')
        write(self.project/'.dart_tool/package_config.json',json.dumps({'configVersion':2,'packages':self.packages}))
    def test_harmony_machine_output_and_sdk_success_colors(self):
        self.harmony()
        self.env.update(TERM='xterm-256color', TMPDIR=str(self.base), JOBS_FLUTTER_ROUTE_ONCE='1')
        for key in list(self.env):
            if key in ('NO_COLOR', 'PLAIN_OUTPUT', 'IS_SOURCETREE_RUNTIME') or key.upper().startswith(('SOURCE_TREE', 'SOURCETREE')):
                del self.env[key]
        for stamp in ('bin/internal/engine.version', 'bin/cache/engine-dart-sdk.stamp'):
            write(self.sdk / stamp, 'c' * 40 + '\n')
        flutter = self.sdk / 'bin/flutter'
        flutter.write_text(flutter.read_text().replace('"frameworkVersion":', '"repositoryUrl":"https://example.test/flutter.git","frameworkVersion":'))
        success = 'SDK 初始化成功；共 1 次。'
        code, output = self.action('harmony-doctor')
        self.assertEqual(code, 0, output)
        self.assertEqual(output.count(f'\x1b[1;32m{success}\x1b[0m'), 2)
        self.assertIn('  \x1b[32m"frameworkVersion"\x1b[0m: "3.22.0"', output)
        self.assertIn('"\x1b[32;4mhttps://example.test/flutter.git\x1b[0m"', output)
        self.env['NO_COLOR'] = ''
        code, output = self.action('harmony-doctor')
        self.assertEqual(code, 0, output)
        self.assertEqual(output.count(success), 2)
        self.assertNotIn('\x1b[', output)
        logs = list(self.base.glob('JobsSdkAcquisition-*.log'))
        self.assertEqual(len(logs), 2)
        for log in logs:
            self.assertNotIn(b'\x1b[', log.read_bytes())

    def test_harmony_requires_base_and_adaptation_together(self):
        self.harmony();self.env['JOBS_BAD_BASE']='1';code,out=self.action('harmony-doctor','\nn\n');self.assertNotEqual(code,0,out);self.assertIn('基础环境存在问题',out);self.assertIn('当前 FVM SDK 的 Harmony 构建能力',out);self.assertNotIn('所有检查均通过',out)
        self.env.pop('JOBS_BAD_BASE');code,out=self.action('harmony-doctor');self.assertEqual(code,0,out);self.assertIn('基础 Flutter 与 Harmony 所有检查均通过',out)
        self.plugin('unsupported');code,out=self.action('harmony-doctor');self.assertNotEqual(code,0);self.assertIn('unsupported',out)
    def test_harmony_repairs_environment_and_keeps_plugin_failure(self):
        self.platform_doctor_fixture('harmony')
        self.harmony()
        self.plugin('unsupported')
        self.env['TOOL_HOME'] = str(self.base / 'missing-clt')
        (self.project / 'ohos/build-profile.json5').unlink()
        self.env['HEALTHY_CLT'] = str(self.base / 'clt')
        spec = self.base / 'shared-cache/unsupported/pubspec.yaml'
        original = spec.read_bytes()
        worker = self.doctor_tools / 'RunFlutterProject.zsh'
        write(worker, '#!/bin/zsh\n[[ "$1" == --doctor-repair-harmony && "$3" == tools,platform ]] || exit 91\n'
              'print -r -- "repair|$3" >> "$JOBS_TRACE"\n'
              'print -r -- "{}" > "$2/ohos/build-profile.json5"\n'
              '/usr/bin/perl -MJSON::PP -e \'print encode_json({TOOL_HOME=>$ENV{HEALTHY_CLT}})\' > "$4"\n', True)
        code, out = self.platform_action('harmony', repair_answer='\n')
        self.assertNotEqual(code, 0, out)
        self.assertEqual(out.count('回车立即补齐'), 1, out)
        self.assertIn('✔ DevEco / CLT 与 SDK 定位', out)
        self.assertIn('✔ 项目 ohos 平台结构', out)
        self.assertIn('需在项目中处理：第三方原生插件 Harmony 适配', out)
        self.assertEqual((self.base / 'trace').read_text().count('repair|'), 1)
        self.assertEqual(spec.read_bytes(), original)

    def test_recorded_harmony_repairs_then_rechecks_same_toolchain(self):
        self.platform_doctor_fixture('harmony')
        self.harmony()
        fork = self.base / 'isolated SDK'
        shutil.copytree(self.sdk, fork, symlinks=True)
        dart = fork / 'bin/cache/dart-sdk/bin/dart'
        dart.unlink()
        write(dart, '#!/bin/sh\necho "Dart SDK version: 3.4.0 (stable)"\n', True)
        resolved = self.base / 'resolved.json'
        write(resolved, json.dumps({'configVersion': 2, 'packages': [
            {'name': 'flutter', 'rootUri': (fork / 'packages/flutter').as_uri()}]}))
        self.env['FIXTURE_PACKAGES'] = str(resolved)
        flutter = fork / 'bin/flutter'
        flutter.write_text(flutter.read_text().replace(' *) exit 19', ' pub) cp "$FIXTURE_PACKAGES" .dart_tool/package_config.json ;;\n *) exit 19'))
        tools = self.base / 'clt'
        record = self.base / 'harmony.json'
        actual = dict(Project=str(self.project), FlutterSdk=str(fork), ToolHome=str(tools),
                      DevEcoSdkHome=str(tools / 'sdk'), OhosSdkHome=str(tools / 'sdk/default/openharmony'),
                      JavaHome=str(tools / 'jbr'))
        write(record, json.dumps(dict(actual, FlutterSdk=str(self.base / 'removed SDK'))))
        self.env['JOBS_HARMONY_TOOLCHAIN_RECORD'] = str(record)
        self.env['FIXTURE_VALID_RECORD'] = str(self.base / 'valid.json')
        write(self.base / 'valid.json', json.dumps(actual))
        write(self.doctor_tools / 'SetupFlutterRun.zsh',
              '#!/bin/zsh\n[[ "$1" == --doctor-repair-recorded-harmony && "$3" == "$JOBS_HARMONY_TOOLCHAIN_RECORD" ]] || exit 91\n'
              'cp "$FIXTURE_VALID_RECORD" "$3"\n', True)
        verifier = self.doctor_tools / '【MacOS】Flutter运行前体检.zsh/Flutter运行前体检.jxa'
        write(verifier, 'function run(argv) { return "fixture"; }\n')
        original = (self.project / '.fvmrc').read_bytes()
        link = os.readlink(self.project / '.fvm/flutter_sdk')
        code, out = self.platform_action('harmony', repair_answer='\n')
        self.assertEqual(code, 0, out)
        self.assertEqual(out.count('回车立即补齐'), 1, out)
        self.assertIn('✔ 所选鸿蒙 Flutter 版本', out)
        self.assertNotIn('✔ 基础 Flutter 与 FVM 版本声明', out)
        self.assertEqual((self.project / '.fvmrc').read_bytes(), original)
        self.assertEqual(os.readlink(self.project / '.fvm/flutter_sdk'), link)

    def platform_doctor_fixture(self, platform):
        # Only the CLI under test and deterministic fixture commands enter this directory.
        self.doctor_tools = self.base / 'doctor-tools'
        self.doctor_tools.mkdir()
        for source in ENGINE.parent.glob('*.dart'):
            shutil.copy2(source, self.doctor_tools / source.name)
        route_name = '【MacOS】FlutterSDK网络选路.zsh'
        write(self.doctor_tools / route_name / route_name,
              '#!/bin/zsh\ncase "$1" in\n'
              ' --cache-dir) print -r -- "$HOME" ;;\n'
              ' --run) shift 5; exec "$@" ;;\n'
              ' *) exit 93 ;;\nesac\n', True)
        self.env.update(NO_COLOR='1', TMPDIR=str(self.base), DART_SUPPRESS_ANALYTICS='true')
        self.engine_revision = 'c' * 40
        for stamp in ['bin/internal/engine.version', 'bin/cache/engine.stamp', 'bin/cache/engine-dart-sdk.stamp']:
            write(self.sdk / stamp, self.engine_revision + '\n')
        if platform == 'web':
            write(self.project / 'web/index.html', '<html></html>\n')
            write(self.sdk / 'bin/cache/flutter_web_sdk.stamp', self.engine_revision + '\n')
            write(self.sdk / 'bin/cache/flutter_web_sdk/libraries.json', '{}\n')
            browser = self.base / 'chrome'
            write(browser, '#!/bin/sh\necho "Chromium 120.0.0"\n', True)
            self.env['CHROME_EXECUTABLE'] = str(browser)
        elif platform == 'android':
            write(self.project / 'android/settings.gradle', '')
            write(self.sdk / 'bin/cache/android-sdk.stamp', self.engine_revision + '\n')
            write(self.sdk / 'bin/cache/artifacts/engine/android-arm64/flutter.jar', 'fixture')
            flutter = self.sdk / 'bin/flutter'
            flutter.write_text(flutter.read_text().replace("echo 'No issues found!'",
                """printf '%s\\n' '[✓] Flutter (Channel stable)' '[✓] Android toolchain - develop for Android devices' '    • sdk' '[!] Xcode' 'Doctor found issues in 1 category.'"""))

    def platform_action(self, platform, answer='\n', repair_answer=None):
        return terminal([str(DART), str(self.doctor_tools / ENGINE.name),
                         platform + '-doctor', str(self.project)], self.env, answer,
                        responses=[] if repair_answer is None else [('回车立即补齐', repair_answer)])

    def test_web_doctor_rechecks_even_when_repair_command_returns_zero(self):
        self.platform_doctor_fixture('web')
        asset = self.sdk / 'bin/cache/flutter_web_sdk/libraries.json'
        asset.unlink()
        flutter = self.sdk / 'bin/flutter'
        original = flutter.read_text()
        for repair_works in [False, True]:
            with self.subTest(repair_works=repair_works):
                (self.base / 'trace').write_text('')
                operation = 'printf "{}" > "$JOBS_WEB_ASSET"' if repair_works else ':'
                flutter.write_text(original.replace(' doctor)', ' precache) ' + operation + ' ;;\n doctor)'))
                self.env['JOBS_WEB_ASSET'] = str(asset)
                code, output = self.platform_action('web', repair_answer='\n')
                self.assertEqual(code == 0, repair_works, output)
                trace = (self.base / 'trace').read_text().splitlines()
                self.assertEqual(trace.count('precache --web'), 1, trace)
                self.assertGreaterEqual(trace.count('--version --machine'), 2, trace)
                self.assertEqual(asset.exists(), repair_works)

    def test_missing_app_platform_adds_only_that_template_on_confirmation(self):
        self.platform_doctor_fixture('web')
        shutil.rmtree(self.project / 'web')
        write(self.project / '.metadata', 'project_type: app\n')
        write(self.project / 'lib/main.dart', 'user code\n')
        flutter = self.sdk / 'bin/flutter'
        flutter.write_text(flutter.read_text().replace(' *) exit 19',
            ' create) for destination in "$@"; do :; done; mkdir -p "$destination/web" "$destination/lib"; '
            'echo "<html>" > "$destination/web/index.html"; echo template > "$destination/lib/main.dart" ;;\n *) exit 19'))
        code, out = self.platform_action('web', repair_answer='\n')
        self.assertEqual(code, 0, out)
        self.assertEqual((self.project / 'web/index.html').read_text().strip(), '<html>')
        self.assertEqual((self.project / 'lib/main.dart').read_text(), 'user code\n')
        self.assertFalse(list(self.project.glob('.jobs-flutter-platform-*')))

    def test_web_doctor_refusal_and_eof_keep_cache_and_project(self):
        self.platform_doctor_fixture('web')
        asset = self.sdk / 'bin/cache/flutter_web_sdk/libraries.json'
        asset.unlink()
        for reply in ['n\n', '\x04']:
            with self.subTest(reply=repr(reply)):
                (self.base / 'trace').write_text('')
                code, output = self.platform_action('web', repair_answer=reply)
                self.assertNotEqual(code, 0, output)
                self.assertIn('回车立即补齐', output)
                self.assertFalse(asset.exists())
                self.assertNotIn('precache', (self.base / 'trace').read_text())
        page = self.project / 'web/index.html'
        page.unlink()
        write(asset, '{}')
        code, output = self.platform_action('web')
        self.assertNotEqual(code, 0, output)
        self.assertNotIn('回车立即补齐', output)
        self.assertFalse(page.exists())

    def test_android_doctor_ignores_other_platform_warnings_and_checks_pinned_api(self):
        self.platform_doctor_fixture('android')
        gradle = self.project / 'android/app/build.gradle.kts'
        sdk = self.base / 'Android sdk'
        write(gradle, 'android {\n    compileSdk = 36\n}\n')
        write(self.project / 'android/local.properties', 'sdk.dir=' + str(sdk) + '\n')
        jar = sdk / 'platforms/android-36/android.jar'
        code, output = self.platform_action('android', repair_answer='n\n')
        self.assertNotEqual(code, 0, output)
        self.assertIn('platforms;android-36', output)
        self.assertFalse(jar.exists())
        write(jar, 'fixture')
        code, output = self.platform_action('android')
        self.assertEqual(code, 0, output)
        self.assertNotIn('回车立即补齐', output)

    def test_maintenance_blank_and_failed_clean_do_not_upgrade(self):
        lock=self.project/'pubspec.lock';write(lock,'keep')
        code,out=self.action('maintenance');self.assertEqual(code,0,out);self.assertFalse((self.base/'trace').exists())
        code,out=self.action('maintenance','2\n\n');self.assertNotEqual(code,0);self.assertEqual((self.base/'trace').read_text(),'clean\n');self.assertEqual(lock.read_text(),'keep')
    def test_cache_ancestor_link_is_rejected_before_deletion(self):
        external=self.base/'external';write(external/'caches/keep','keep');(self.base/'.gradle').symlink_to(external)
        code,out=self.action('maintenance','6\nCLEAN\n');self.assertNotEqual(code,0);self.assertTrue((external/'caches/keep').exists())
    def test_android_repair_honors_project_sdk_and_pinned_build_tools(self):
        tools=self.base/'tools';tools.mkdir();shutil.copy2(source_script(ROOT/'Scripts/Tools/RepairAndroidSdk.zsh'),tools/'RepairAndroidSdk.zsh')
        sdk=self.base/'Android SDK';write(self.project/'android/local.properties','sdk.dir='+str(sdk).replace(' ','\\ ')+'\nflutter.sdk=keep\n')
        write(self.project/'android/app/build.gradle','android { compileSdk = 36; buildToolsVersion "35.0.0" }')
        write(tools/'AndroidSdkSupport.zsh', '''android_prepare_context() { ANDROID_SIM_SDK_PROXY=(); }
android_initialize_runtime() { LOG_FILE="$HOME/mock-sdk.log"; }
android_configure_network() { :; }
android_detect_architecture() { :; }
android_ensure_sdk() { ANDROID_SIM_SDK="$ANDROID_HOME"; }
android_ensure_java() { :; }
android_ensure_command_tools() { ANDROID_SIM_SDKMANAGER=fixture; }
android_timed() { print 'platforms;android-38 | unused'; print 'build-tools;36.0.0 | unused'; }
# 网络重试协议在专门夹具验证；此处只调用已有清单替身。
jobs_sdk_retry() { shift 2; "$@"; }
android_remote_images_once() { android_timed; }
android_log() { print -r -- "$*"; }
android_install_package() {
  print -r -- "$1" >> "$HOME/packages"
  case "$1" in
    platform-tools) file="$ANDROID_SIM_SDK/platform-tools/adb" ;;
    platforms\\;android-*) file="$ANDROID_SIM_SDK/platforms/${1#platforms;}/android.jar" ;;
    build-tools\\;*) file="$ANDROID_SIM_SDK/build-tools/${1#build-tools;}/aapt2" ;;
    *) return 1 ;;
  esac
  /bin/mkdir -p "${file:h}"; /usr/bin/touch "$file"; /bin/chmod +x "$file"
}
''')
        code,out=terminal(['/bin/zsh',str(tools/'RepairAndroidSdk.zsh'),str(self.project)],self.env);self.assertEqual(code,0,out)
        self.assertEqual(set((self.base/'packages').read_text().splitlines()),{'platform-tools','platforms;android-36','build-tools;35.0.0'})
        self.assertIn('flutter.sdk=keep',(self.project/'android/local.properties').read_text());self.assertTrue((sdk/'platforms/android-36/android.jar').exists())

    def test_menu_migration_requires_enabled_group_and_preserves_other_choices(self):
        config=self.base/'Library/Application Support/JobsTerminalOpener/EnabledFinderMenuFeatures.txt'
        write(config,'pod-install,flutter-pub-get,open')
        kit=self.base/'fake-pluginkit'
        write(kit, '#!/bin/zsh\nif [[ "$1" == -m ]]; then print -r -- "$JOBS_REGISTRATION"; else print -r -- "$*" >> "$HOME/registrations"; fi\n',True)
        script=self.base/'migration.zsh'
        write(script,source_script(ROOT/'Scripts/Tools/RetireLegacyFlutterMenus.zsh').read_text().replace('/usr/bin/pluginkit',str(kit)))
        env=dict(self.env,JOBS_REGISTRATION='- com.jobs.JobsFlutterTools.FinderSyncExtension')
        result=subprocess.run(['/bin/zsh',str(script)],env=env,capture_output=True,text=True)
        self.assertNotEqual(result.returncode,0);self.assertEqual(config.read_text(),'pod-install,flutter-pub-get,open');self.assertFalse((self.base/'registrations').exists())
        env['JOBS_REGISTRATION']='+ com.jobs.JobsFlutterTools.FinderSyncExtension'
        result=subprocess.run(['/bin/zsh',str(script)],env=env,capture_output=True,text=True)
        self.assertEqual(result.returncode,0,result.stdout+result.stderr);self.assertEqual(config.read_text(),'pod-install,open\n')
        entries=(self.base/'registrations').read_text().splitlines();self.assertEqual(len(entries),7);self.assertTrue(all('-e ignore -i com.jobs.JobsFlutter' in e for e in entries))
        backups=list(config.parent.glob('FlutterMenuMigration.*'));self.assertEqual(len(backups),1);self.assertEqual((backups[0]/config.name).read_text(),'pod-install,flutter-pub-get,open')
        subprocess.run(['/bin/zsh',str(script)],env=env,check=True,capture_output=True)
        self.assertEqual(len(list(config.parent.glob('FlutterMenuMigration.*'))),1)

    def test_namespace_preserves_bom_and_exact_backup_bytes(self):
        path=self.plugin('bom');before=b'\xef\xbb\xbf'+path.read_bytes().replace(b'\n',b'\r\n');path.write_bytes(before)
        code,out=self.action('repair-namespace','REPAIR\n');self.assertEqual(code,0,out)
        self.assertTrue(path.read_bytes().startswith(b'\xef\xbb\xbf'));self.assertIn(b'\r\n',path.read_bytes())
        backup=next((self.project/'.jobs_flutter_backups').glob('*/0.original'));self.assertEqual(backup.read_bytes(),before)

if __name__=='__main__':unittest.main(verbosity=2)
