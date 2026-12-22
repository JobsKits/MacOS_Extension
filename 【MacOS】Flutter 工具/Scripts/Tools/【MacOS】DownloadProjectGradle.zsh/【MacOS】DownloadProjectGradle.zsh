#!/bin/zsh
# 脚本自述：
# - 脚本名称：DownloadProjectGradle.zsh。
# - 核心用途：按项目固定 Wrapper 版本及所选 Java 校验、下载 Gradle 并预热构建插件。
# - 影响范围：用户 Gradle 缓存、普通构建配置缓存与项目脚本执行；不改 Wrapper、AGP 或系统代理。
# - 运行提示：自述回车后 fzf 选自动 / 官方 / 镜像，Ctrl+C / Esc 取消；--check 只读不联网；source 只定义函数。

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

# JOBS_SDK_RETRY_BEGIN
# 只处理本轮子树，避免超时或取消后残留下载进程占用 SDK 锁。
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

jobs_sdk_stop_tree() {
    local root="$1" child=""
    for child in $(/usr/bin/pgrep -P "$root" 2>/dev/null); do
        jobs_sdk_stop_tree "$child"
    done
    /bin/kill -TERM "$root" 2>/dev/null || true
    /bin/kill -KILL "$root" 2>/dev/null || true
}
# 状态写标准错误，机器可读的标准输出不混入重试提示。
jobs_sdk_retry_note() {
    print -r -- "$2" | jobs_url_stream >&2
    [[ -z "$1" ]] || print -r -- "$2" >> "$1"
}
# 本地确定错误应明确失败；下载超时、断流和未知获取失败则继续，无次数/总时长上限。
jobs_sdk_retry() {
    setopt LOCAL_OPTIONS LOCAL_TRAPS
    local title="$1" acquisition_log="$2" attempt=1 result=0 delay="${JOBS_SDK_RETRY_DELAY:-2}" maximum="${JOBS_SDK_RETRY_MAX_DELAY:-30}"
    local task_pid="" offset=0 failure="" interrupted=0 history="${2}.attempts.log"
    shift 2
    [[ "$delay" == <-> && "$maximum" == <-> && "$maximum" -gt 0 && "$delay" -le "$maximum" ]] || return 2
    trap 'interrupted=130; [[ -z "$task_pid" ]] || jobs_sdk_stop_tree "$task_pid"' INT
    trap 'interrupted=143; [[ -z "$task_pid" ]] || jobs_sdk_stop_tree "$task_pid"' TERM
    trap 'interrupted=129; [[ -z "$task_pid" ]] || jobs_sdk_stop_tree "$task_pid"' HUP
    while true; do
        jobs_sdk_retry_note "$acquisition_log" "▶ SDK 获取：$title；第 $attempt 次（失败自动重试，Ctrl+C 结束）"
        offset=0
        [[ ! -f "$acquisition_log" ]] || offset="$(/usr/bin/wc -c < "$acquisition_log")"
        [[ "${JOBS_SDK_LOG_REPLACED:-0}" != 1 ]] || offset=0
        # 显式继承 stdin；后台调用仍能进行工具自身的许可/认证交互。
        "$@" <&0 &
        task_pid=$!
        result=0
        wait "$task_pid" || result=$?
        task_pid=""
        (( interrupted == 0 )) || return "$interrupted"
        if [[ -f "$acquisition_log" ]]; then
            (( $(/usr/bin/wc -c < "$acquisition_log") >= offset )) || offset=0
            print -r -- "━━ $title：第 $attempt 次，退出码 $result ━━" >> "$history"
            /usr/bin/tail -c +$((offset + 1)) "$acquisition_log" >> "$history"
        fi
        failure=""
        if [[ -f "$acquisition_log" ]]; then
            failure="$(/usr/bin/tail -c +$((offset + 1)) "$acquisition_log" | /usr/bin/tail -c 65536)"
        fi
        # 部分获取器下载失败仍返回0，明确失败详情不能冒充SDK就绪。
        if (( result == 0 )) && print -r -- "$failure" | /usr/bin/grep -Eqi 'Failed to download|Error downloading|Unable to download|Could not download|Download failed'; then
            result=1
        fi
        (( result != 0 )) || return 0
        # 超时的调用方应返回124；外部中断状态不能被重试循环吞掉。
        case "$result" in 129|130|131|137|143) return "$result" ;; 126|127) return "$result" ;; esac
        failure=""
        if [[ -f "$acquisition_log" ]]; then
            # 兼容调用方每次重建机器输出文件：缩短后从文件开头读取。
            (( $(/usr/bin/wc -c < "$acquisition_log") >= offset )) || offset=0
            failure="$(/usr/bin/tail -c +$((offset + 1)) "$acquisition_log" | /usr/bin/tail -c 65536)"
        fi
        if print -r -- "$failure" | /usr/bin/grep -Eqi 'No available formula|No formulae found|Failed to find package|File exists|Permission denied|Operation not permitted|No space left on device|Read-only file system|Bad CPU type|Exec format error|unknown option|unrecognized option|invalid argument|version .* (does not exist|not found)|license[^[:cntrl:]]*(not accepted|rejected)|licenses?[^[:cntrl:]]*not accepted|HTTP[^[:cntrl:]]*(401|403|404)|returned error: (401|403|404)|Authentication failed|could not read Username'; then
            jobs_sdk_retry_note "$acquisition_log" "✖ $title 遇到权限、许可、版本或本地环境错误（$result），已停止；请按原始日志处理。"
            return "$result"
        fi
        jobs_sdk_retry_note "$acquisition_log" "⚠ $title 获取未完成（退出码 $result）；${delay} 秒后自动重试，保留已有缓存。"
        /bin/sleep "$delay" &
        task_pid=$!
        wait "$task_pid" || { (( interrupted == 0 )) || return "$interrupted"; return 130; }
        task_pid=""
        (( interrupted == 0 )) || return "$interrupted"
        (( attempt++ ))
        (( delay < maximum )) && delay=$(( delay * 2 ))
        (( delay <= maximum )) || delay="$maximum"
    done
}
# JOBS_SDK_RETRY_END

typeset -g DG_PROJECT="" DG_JAVA_HOME="" DG_CHECK=0 DG_DISTRIBUTION_ONLY=0 DG_MIRROR="${DG_MIRROR:-auto}"
typeset -g DG_VERSION="" DG_TYPE="" DG_URL="" DG_SHA="" DG_CURL="" DG_GRADLE="" DG_CACHE="" DG_LOCK=""
typeset -g DG_WRAPPER_STAMP="" DG_TIMEOUT=900 DG_DOWNLOAD_TIMEOUT=300 DG_JAVA_MAJOR=""
typeset -g DG_REGION="" DG_PLUGIN_INIT="" DG_PLUGIN_MIRROR=""
# 静态读取工程中直接声明的AGP版本，动态变量不猜测、不执行Gradle配置。
dg_detect_agp_version() {
    setopt localoptions NO_NOMATCH
    local file="" versions=""
    local -a files
    for file in "$DG_PROJECT"/android/{settings,build}.gradle{,.kts}(N); do
        [[ -f "$file" && ! -L "$file" && "$(/usr/bin/stat -f %z "$file")" -le 1048576 ]] && files+=("$file")
    done
    (( ${#files} )) || return 0
    /usr/bin/perl -0777 -ne 's{/\*.*?\*/}{}gs; s{^\s*//.*$}{}mg; while (/\bid\s*(?:\(\s*)?["\x27]com\.android\.(?:application|library)["\x27]\s*\)?\s*version\s*["\x27]([0-9]+(?:\.[0-9]+)+(?:[-+][0-9A-Za-z.-]+)?)["\x27]/g) { $seen{$1}=1; } while (/com\.android\.tools\.build:gradle:([0-9]+(?:\.[0-9]+)+(?:[-+][0-9A-Za-z.-]+)?)/g) { $seen{$1}=1; } END { print join(" / ",sort keys %seen); }' "${files[@]}"
}
# 将已校验的固定分发版本发送给可见节点，不把配置版本当作AGP检测结果。
dg_report_distribution_version() {
    pe_event gradle.distribution gradle '下载并验证Gradle分发' succeeded '已验证ZIP SHA256' "Gradle $DG_VERSION"
}
# 第一屏自述同时解释插件解析会执行项目构建脚本。
# 只渲染首屏，后续交互和业务日志沿用各自样式。
jobs_intro_text() {
  if [[ -t 1 && -n "${TERM:-}" && "$TERM" != dumb && -z "${NO_COLOR+x}" &&
        "${PLAIN_OUTPUT:-0}" != 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]]; then
    printf '\033[0;32m%s\033[0m\n' "$@"
  else
    print -rl -- "$@"
  fi
}
dg_intro_and_wait() {
    local title="${JOBS_CONTEXT_MENU_TITLE:-${${(%):-%x}:t}｜下载 Gradle 插件}"
    unset JOBS_CONTEXT_MENU_TITLE
    if [[ -t 1 && -n "${TERM:-}" && "$TERM" != dumb && -z "${NO_COLOR+x}" && "${PLAIN_OUTPUT:-0}" != 1 ]]; then
        printf '\033[1;32m%s\033[0m\n' "$title"
    else
        print -r -- "$title"
    fi
    jobs_intro_text '1、读取项目 Wrapper 固定版本与环境配置，按实际 Java 做兼容检查；不会自动升级 Gradle / AGP。'
    jobs_intro_text '2、下载包先校验 SHA256；默认按公网出口选源，持续低速时切换，分来源断点续传；不改私有源。'
    jobs_intro_text '3、在 android 执行 Gradle help 解析 AGP / Kotlin，会执行项目配置脚本并写缓存，不编译 App。公共仓库连接中断时自动退避重试，Ctrl+C 停止。'
    jobs_intro_text '4、日志与快照位于系统临时目录 JobsFlutterEnvironment.*；分发缓存位于用户 Library/Caches/JobsFlutterTools。'
    jobs_intro_text '5、--check 只读不联网；常规运行回车继续，Ctrl+C / Esc 取消，不修改系统代理或全局仓库。'
    dg_parse "$@" || { print -u2 '用法：DownloadProjectGradle.zsh --project <绝对路径> [--java-home <JDK>] [--check] [--distribution-only]'; exit 2; }
    (( DG_CHECK )) && return 0
    [[ -t 0 && -t 1 ]] || { print -u2 '✖ 需要可交互终端。'; exit 2; }
    local jobs_intro_answer=""
    while true; do
        IFS= read -r "jobs_intro_answer?$(jobs_prompt_render '按回车继续，Ctrl+C 取消：')" || exit 130
        [[ -z "$jobs_intro_answer" ]] && break
    done
}
# 参数严格限定为数据，不接受额外 Gradle 命令。
dg_parse() {
    DG_PROJECT="" DG_JAVA_HOME="" DG_CHECK=0 DG_DISTRIBUTION_ONLY=0
    while (( $# )); do
        case "$1" in
            --project) (( $# >= 2 )) && [[ -z "$DG_PROJECT" ]] || return 2; DG_PROJECT="$2"; shift 2 ;;
            --java-home) (( $# >= 2 )) && [[ -z "$DG_JAVA_HOME" ]] || return 2; DG_JAVA_HOME="$2"; shift 2 ;;
            --check) DG_CHECK=1; shift ;;
            --distribution-only) DG_DISTRIBUTION_ONLY=1; shift ;;
            *) return 2 ;;
        esac
    done
    [[ "$DG_PROJECT" == /* && -d "$DG_PROJECT" && ! -L "${DG_PROJECT%/}" ]]
}
# 加载无入口的共享定义，检查和 source 模式均不创建日志。
dg_initialize() {
    source "$(jobs_layout_file "$(jobs_layout_directory "${(%):-%x}")/ProjectEnvironment.zsh")" || return $?
    source "$(jobs_layout_file "$PE_TOOLS_DIR/ManageProjectJava.zsh")" || return $?
    source "$(jobs_layout_file "$PE_TOOLS_DIR/WrapperDistributionCache.zsh")" || return $?
    pe_validate_project "$DG_PROJECT" || { pe_log '✖ 请选择普通 Flutter 项目根目录。'; return 2; }
    DG_PROJECT="$PE_PROJECT"
    DG_TIMEOUT="${JOBS_GRADLE_TASK_TIMEOUT:-900}"
    DG_DOWNLOAD_TIMEOUT="${JOBS_GRADLE_DOWNLOAD_TIMEOUT:-300}"
    [[ "$DG_TIMEOUT" == <-> && "$DG_TIMEOUT" -ge 30 && "$DG_TIMEOUT" -le 7200 && "$DG_DOWNLOAD_TIMEOUT" == <-> && "$DG_DOWNLOAD_TIMEOUT" -ge 10 && "$DG_DOWNLOAD_TIMEOUT" -le 1800 ]] || { pe_log '✖ Gradle超时配置无效：任务30–7200秒，单次下载10–1800秒。'; return 2; }
}
# 只读解析标准固定发行版属性，拒绝未知格式、重复键和动态版本。
dg_read_wrapper() {
    local wrapper="$DG_PROJECT/android/gradle/wrapper/gradle-wrapper.properties" rows="" file_name=""
    [[ -d "$DG_PROJECT/android" && ! -L "$DG_PROJECT/android" && ! -L "$DG_PROJECT/android/gradle" && ! -L "$DG_PROJECT/android/gradle/wrapper" && -f "$wrapper" && ! -L "$wrapper" ]] || { pe_log '✖ 缺少普通 Android Gradle Wrapper 项目；不生成或升级平台文件。'; return 1; }
    [[ "$(/usr/bin/stat -f %z "$wrapper")" -le 65536 ]] || return 1
    rows="$(/usr/bin/perl -ne 's/\r?\n$//; next if /^\s*[#!]/; if (/^\s*(distributionUrl|distributionSha256Sum)\s*[=:]\s*(.*?)\s*$/) { $k=$1; $v=$2; die "duplicate key\n" if $seen{$k}++; $v =~ s/\\:/:/g; print "$k\t$v\n"; }' "$wrapper")" || return 1
    DG_URL="$(print -r -- "$rows" | /usr/bin/awk -F '\t' '$1=="distributionUrl" {print $2}')"
    DG_SHA="$(print -r -- "$rows" | /usr/bin/awk -F '\t' '$1=="distributionSha256Sum" {print tolower($2)}')"
    [[ "$DG_URL" =~ '^https://[A-Za-z0-9.-]+(:[0-9]+)?/[A-Za-z0-9._~/%+-]+$' ]] || { pe_log '✖ Wrapper URL须为无凭据/查询参数的HTTPS固定发行包。'; return 1; }
    file_name="${DG_URL:t}"
    [[ "$file_name" =~ '^gradle-([0-9]+\.[0-9]+(\.[0-9]+)?)-(bin|all)\.zip$' ]] || { pe_log '✖ 只支持固定正式 Gradle x.y[.z]-bin/all.zip；动态或预览版本请人工核实。'; return 1; }
    DG_VERSION="$match[1]" DG_TYPE="$match[3]"
    [[ -z "$DG_SHA" || "$DG_SHA" =~ '^[0-9a-f]{64}$' ]] || { pe_log '✖ distributionSha256Sum无效。'; return 1; }
    DG_WRAPPER_STAMP="$(/usr/bin/shasum -a 256 "$wrapper")" || return 1
}
# 项目环境配置优先，其次 .java-version，最后当前系统 JDK；显式参数优先于全部。
dg_resolve_java() {
    local candidate="" configured=""
    PJ_PROJECT="$DG_PROJECT"
    pj_check_gradle_criteria || return $?
    if [[ -z "$DG_JAVA_HOME" ]]; then
        pe_read_environment || return $?
        if [[ -n "$PE_CONFIG_JAVA" ]]; then
            DG_JAVA_HOME="$PE_CONFIG_JAVA"
        elif [[ -e "$DG_PROJECT/.java-version" || -L "$DG_PROJECT/.java-version" ]]; then
            pj_read_config && pj_discover_jdks && pj_resolve_config || { pe_log '✖ 项目Java声明不可用，请先安装/切换或一键配置。'; return 1; }
            DG_JAVA_HOME="$PJ_JAVA_HOME"
        else
            candidate="${JAVA_HOME:-}"
            [[ -n "$candidate" ]] || candidate="$(/usr/libexec/java_home 2>/dev/null)"
            DG_JAVA_HOME="$candidate"
        fi
    fi
    pj_probe_jdk "$DG_JAVA_HOME" || { pe_log '✖ 选定JDK失效，必须同时有可用java和javac；请重新配置。'; return 1; }
    DG_JAVA_HOME="$PJ_JAVA_HOME" DG_JAVA_MAJOR="$PJ_JAVA_MAJOR"
    [[ "$DG_JAVA_HOME" != *[\"\\\$\`]* ]] && ! print -rn -- "$DG_JAVA_HOME" | /usr/bin/grep -q '[[:cntrl:]]' || { pe_log '✖ JDK路径含Gradle启动器无法安全处理的字符，请使用常规安装路径。'; return 1; }
    pe_log "➤ 实际JDK：Java $DG_JAVA_MAJOR · $DG_JAVA_HOME；固定Gradle：$DG_VERSION"
}
# 比较纯数字版本，不依赖本机包管理器或执行项目脚本。
dg_version_at_least() {
    local -a actual required
    local index=0
    actual=("${(@s:.:)1}") required=("${(@s:.:)2}")
    for index in 1 2 3; do
        (( ${actual[index]:-0} > ${required[index]:-0} )) && return 0
        (( ${actual[index]:-0} < ${required[index]:-0} )) && return 1
    done
    return 0
}
# 依据Gradle官方Java Runtime矩阵校验，不以编译toolchain版本代替运行版本。
dg_check_java_compatibility() {
    local minimum=""
    case "$DG_JAVA_MAJOR" in
        8) minimum=2.0 ;; 9) minimum=4.3 ;; 10) minimum=4.7 ;; 11) minimum=5.0 ;;
        12) minimum=5.4 ;; 13) minimum=6.0 ;; 14) minimum=6.3 ;; 15) minimum=6.7 ;;
        16) minimum=7.0 ;; 17) minimum=7.3 ;; 18) minimum=7.5 ;; 19) minimum=7.6 ;;
        20) minimum=8.3 ;; 21) minimum=8.5 ;; 22) minimum=8.8 ;; 23) minimum=8.10 ;;
        24) minimum=8.14 ;; 25) minimum=9.1 ;; 26) minimum=9.4 ;; 27) minimum=9.8 ;;
        *) pe_log '✖ 此Java运行版本不在已核实兼容矩阵内，请人工核对。'; return 1 ;;
    esac
    if ! dg_version_at_least "$DG_VERSION" "$minimum" || { (( DG_JAVA_MAJOR < 17 )) && dg_version_at_least "$DG_VERSION" 9.0; }; then
        pe_log "✖ Java $DG_JAVA_MAJOR 与 Gradle $DG_VERSION 不兼容；该Java最低Gradle $minimum，Gradle9+须Java17+。请重新选择Java，脚本不升级工程。"
        return 1
    fi
}
# 下载单次有界，只有同一来源的临时片段可续传，失败保留供后次重试。
dg_curl_download_once() {
    local url="$1" target="$2" seconds="$3" result=0 attempt=0 rejected=""
    local speed="${4:-1024}" window="${5:-30}"
    local -a resume
    for attempt in 1 2; do
        resume=()
        [[ ! -s "$target" ]] || resume=(--continue-at -)
        pe_log "📥 来源：$url；目标：$target；尝试$attempt/2，连接10秒、单次${seconds}秒、连续${window}秒低于$(( speed / 1024 )) KiB/s 时停止。"
        result=0
        pe_run_logged "$DG_CURL" -q --fail --location --proto '=https' --proto-redir '=https' --connect-timeout 10 --max-time "$seconds" --speed-time "$window" --speed-limit "$speed" "${resume[@]}" --output "$target" "$url" || result=$?
        if (( result == 0 )); then
            if [[ -n "$DG_SHA" && "$url" == *.zip ]]; then
                if dg_verify_zip "$target"; then return 0; fi
                pe_log "⚠ 本次Gradle分发摘要不符，保留损坏片段并继续获取：$target"
                rejected="$(/usr/bin/mktemp "$target.rejected.XXXXXX")" || return 1
                /bin/mv -f -- "$target" "$rejected" || return 1
                [[ ! -e "$target" ]] || return 1
                result=65
            else
                return 0
            fi
        fi
        case "$result" in
            22|33)
                # HTTP 416 和不支持 Range 都可能来自残缺片段，仅隔离本轮来源的旧断点。
                (( ${#resume} )) || return "$result"
                [[ -s "$target" && "$attempt" == 1 ]] || return "$result"
                rejected="$(/usr/bin/mktemp "$target.range.XXXXXX")" || return 1
                /bin/mv -f -- "$target" "$rejected" || return 1 ;;
            *) return "$result" ;;
        esac
    done
    return "$result"
}
# 退避发生在遍历完全部可用来源之后。每个 ZIP 的断点只属于原 URL。
dg_download_round() {
    local primary="$1" target="$2" seconds="$3" url="" key="" partial="" result=1
    local speed=32768 window=20
    shift 3
    local -a urls=("$primary" "$@")
    if (( ${#urls} == 1 )); then speed=1024 window=30; fi
    for url in "${(@u)urls}"; do
        partial="$target"
        if [[ "$target" == *.zip ]]; then
            key="$(print -rn -- "$url" | /usr/bin/shasum -a 256)" || return 1
            partial="${target:h}/${key[1,16]}.part"
        else
            speed=1024 window=30
        fi
        [[ ! -L "$partial" && ( ! -e "$partial" || ( -f "$partial" && "$(/usr/bin/stat -f %l "$partial")" == 1 ) ) ]] || {
            pe_log '✖ Gradle 片段文件类型或链接数异常，拒绝写入。'
            return 126
        }
        if [[ "$target" == *.zip && -s "$partial" ]] && dg_verify_zip "$partial"; then
            /bin/mv -n -- "$partial" "$target" && dg_verify_zip "$target" || return 126
            pe_log "✔ 已验证并复用完整片段：$url"
            return 0
        fi
        if [[ "$target" == *.sha256 ]]; then
            /bin/rm -f -- "$partial" || return 126
        fi
        if dg_curl_download_once "$url" "$partial" "$seconds" "$speed" "$window"; then
            if [[ "$target" == *.sha256 ]]; then
                [[ "$(/usr/bin/tr -d '\r\n' < "$partial")" =~ '^[0-9a-fA-F]{64}$' ]] && return 0
                result=65
            elif [[ "$target" == *.zip ]]; then
                /bin/mv -n -- "$partial" "$target" && dg_verify_zip "$target" || return 126
                pe_log "✔ SHA256通过，最终分发来源：$url"
                return 0
            else
                return 0
            fi
        else
            result=$?
            case "$result" in
                129|130|131|137|143|126|127) return "$result" ;;
                23|26|60|77) pe_log "✖ Gradle 本地写入或证书校验失败，curl 返回 $result。"; return 126 ;;
            esac
        fi
        pe_log "⚠ 当前来源获取失败（$result），保留同源片段：$url"
        speed=1024 window=30
    done
    return "$result"
}

dg_curl_download() {
    jobs_sdk_retry 'Gradle分发 / 官方摘要' "$PE_LOG_FILE" dg_download_round "$@"
}

# 信任根只取 Wrapper 固定摘要或 Gradle 官方端点，绝不使用镜像自报的摘要。
dg_fetch_checksum() {
    local output="$PE_RUN_DIR/gradle.sha256" value="" name="gradle-$DG_VERSION-$DG_TYPE.zip.sha256"
    [[ -z "$DG_SHA" ]] || return 0
    dg_curl_download "https://services.gradle.org/distributions/$name" "$output" 30 \
        "https://downloads.gradle.org/distributions/$name" || return $?
    value="$(/usr/bin/tr -d '\r\n' < "$output")" || return 1
    [[ "$value" =~ '^[0-9a-fA-F]{64}$' ]] || { pe_log '✖ Gradle 官方摘要无效，未使用下载包。'; return 1; }
    DG_SHA="${value:l}"
}
# 对照SHA256验证普通ZIP，拒绝符号或硬链接缓存。
dg_verify_zip() {
    local archive="$1" value=""
    [[ -f "$archive" && ! -L "$archive" && "$(/usr/bin/stat -f %l "$archive")" == 1 ]] || return 1
    value="$(/usr/bin/shasum -a 256 "$archive")" || return 1
    [[ "${value%% *}" == "$DG_SHA" ]]
}
# 分发与插件共用出口判断。仅保留地区代码，无法确定时不注入镜像。
dg_resolve_region() {
    local trace="" result=0
    DG_REGION="${JOBS_DOWNLOAD_REGION:-}"
    [[ -z "$DG_REGION" ]] || return 0
    trace="$("${DG_CURL:-curl}" -q -fsS --proto '=https' --connect-timeout 2 --max-time 3 --max-filesize 4096 \
        https://www.cloudflare.com/cdn-cgi/trace 2>/dev/null)" || result=$?
    (( result < 128 )) || return "$result"
    if (( result == 0 )); then
        DG_REGION="$(print -r -- "$trace" | LC_ALL=C /usr/bin/awk '/^loc=/ {n++;if ($0 ~ /^loc=[A-Z][A-Z]$/) c=substr($0,5)} END{if (n==1) print c}')"
    fi
}
# 项目自定义分发源和用户手选线路不查询出口。
dg_distribution_urls() {
    local name="gradle-$DG_VERSION-$DG_TYPE.zip"
    local official="https://services.gradle.org/distributions/$name" direct="https://downloads.gradle.org/distributions/$name"
    local mirror="https://mirrors.cloud.tencent.com/gradle/$name"
    urls=("$DG_URL")
    [[ "$DG_URL" == "$official" || "$DG_URL" == "$direct" ]] || return 0
    case "$DG_MIRROR" in
        official) urls=("$DG_URL" "$direct" "$official") ;;
        aliyun) urls=("$mirror" "$DG_URL" "$direct" "$official") ;;
        auto)
            dg_resolve_region || return $?
            if [[ "${DG_REGION:u}" == CN ]]; then
                urls=("$mirror" "$DG_URL" "$direct" "$official")
                pe_log '➤ Gradle 公共分发包使用大陆镜像优先，低速时切换官方源。'
            else
                urls=("$DG_URL" "$direct" "$official")
                pe_log '➤ 境外或地区未知，Gradle 仅在两个官方分发地址之间切换。'
            fi ;;
        *) pe_log '✖ Gradle 来源模式无效。'; return 2 ;;
    esac
}
dg_download_distribution() {
    local archive=""
    local -a urls
    DG_CURL="$(command -v curl 2>/dev/null)"
    [[ -x "$DG_CURL" ]] && "$DG_CURL" --version >/dev/null 2>&1 || { pe_log '✖ 缺少可用curl。'; return 1; }
    # 已知项目摘要且缓存命中时不查询地区。缺少摘要时仅访问官方校验端点。
    if [[ -z "$DG_SHA" ]]; then
        dg_distribution_urls || return $?
        dg_fetch_checksum || return $?
    fi
    DG_CACHE="$HOME/Library/Caches/JobsFlutterTools/gradle/$DG_SHA"
    [[ ! -L "$HOME/Library/Caches/JobsFlutterTools" && ! -L "${DG_CACHE:h}" && ! -L "$DG_CACHE" ]] || { pe_log '✖ Gradle缓存目录是链接，请人工核实。'; return 1; }
    /bin/mkdir -p -- "$DG_CACHE" || return 1
    archive="$DG_CACHE/gradle-$DG_VERSION-$DG_TYPE.zip"
    if dg_verify_zip "$archive"; then pe_log "✔ 复用已校验分发包：$archive"; dg_report_distribution_version; return 0; fi
    [[ ! -e "$archive" && ! -L "$archive" ]] || { pe_log '✖ 已有缓存包摘要不匹配/身份异常，保留现场，请核实后移走再重试。'; return 1; }
    (( ${#urls} )) || dg_distribution_urls || return $?
    urls=("${(@u)urls}")
    dg_curl_download "$urls[1]" "$archive" "$DG_DOWNLOAD_TIMEOUT" "${urls[@]:1}" || return $?
    dg_verify_zip "$archive" || return 1
    dg_report_distribution_version
}
# 解压前检查归档目录和链接类型，每次运行只执行本次已校验ZIP解出的分发。
dg_extract_distribution() {
    local archive="$DG_CACHE/gradle-$DG_VERSION-$DG_TYPE.zip" entries="" item="" root="gradle-$DG_VERSION"
    entries="$(/usr/bin/unzip -Z1 "$archive")" || return 1
    [[ -n "$entries" ]] || return 1
    while IFS= read -r item; do
        [[ "$item" == "$root/"* && "$item" != *\\* && "$item" != *'/../'* && "$item" != *'/./'* ]] || { pe_log '✖ ZIP目录结构异常，未解压。'; return 1; }
    done <<< "$entries"
    /usr/bin/unzip -Z -l "$archive" | /usr/bin/awk '$1 ~ /^l/ {bad=1} END {exit bad}' || { pe_log '✖ ZIP含符号链接，未解压。'; return 1; }
    /bin/mkdir "$PE_RUN_DIR/distribution" || return 1
    /usr/bin/ditto -x -k "$archive" "$PE_RUN_DIR/distribution" || return 1
    DG_GRADLE="$PE_RUN_DIR/distribution/$root/bin/gradle"
    [[ -x "$DG_GRADLE" && ! -L "$DG_GRADLE" ]] || return 1
    wd_prepare_zip "$DG_PROJECT" "$DG_URL" "$DG_SHA" "$archive" "$DG_JAVA_HOME" || return $?
    dg_verify_wrapper
}
# 所选Java有界启动项目实际Wrapper，确认固定版本能从本地缓存启动。
dg_verify_wrapper() {
    local task_pid=0 timer_pid=0 result=0 actual=""
    local -a launch
    if [[ -f "$DG_PROJECT/android/gradlew" && ! -L "$DG_PROJECT/android/gradlew" ]]; then
        launch=(/bin/sh "$DG_PROJECT/android/gradlew")
    else
        launch=("$DG_JAVA_HOME/bin/java" -classpath "$DG_PROJECT/android/gradle/wrapper/gradle-wrapper.jar" org.gradle.wrapper.GradleWrapperMain)
    fi
    (
        cd -- "$DG_PROJECT/android" || exit 1
        JAVA_HOME="$DG_JAVA_HOME" PATH="$DG_JAVA_HOME/bin:$PATH" "${launch[@]}" "-Dorg.gradle.java.home=$DG_JAVA_HOME" --no-daemon --console plain --version 2>&1 | /usr/bin/tee "$PE_RUN_DIR/wrapper-version.log" >(pe_filter_log >> "$PE_LOG_FILE")
        exit ${pipestatus[1]}
    ) &
    task_pid=$!
    (
        trap 'exit 0' TERM INT HUP
        /bin/sleep 60 || exit 0
        print timeout > "$PE_RUN_DIR/wrapper-version.timeout"
        dg_stop_timed_out_tree "$task_pid"
    ) &
    timer_pid=$!
    trap 'dg_terminate_tree "$task_pid"; dg_terminate_tree "$timer_pid"; exit 130' INT TERM HUP
    wait "$task_pid" || result=$?
    dg_terminate_tree "$timer_pid"
    wait "$timer_pid" 2>/dev/null || true
    trap - INT TERM HUP
    [[ ! -f "$PE_RUN_DIR/wrapper-version.timeout" ]] || { pe_log '✖ 项目Wrapper启动超过60秒，缓存复用未验证。'; return 124; }
    (( result == 0 )) || { pe_log "✖ 项目Wrapper版本验证失败（$result），未进入Pub或插件预热。"; return "$result"; }
    if /usr/bin/grep -Eqi '^Downloading https?://' "$PE_RUN_DIR/wrapper-version.log"; then
        pe_log '✖ 项目Wrapper仍触发网络分发下载，缓存复用验证未通过，请检查Wrapper自定义实现或缓存参数。'
        return 1
    fi
    actual="$(/usr/bin/perl -ne 'if (/^Gradle ([0-9]+\.[0-9]+(?:\.[0-9]+)?)\s*$/) { print $1; exit }' "$PE_RUN_DIR/wrapper-version.log")"
    [[ "$actual" == "$DG_VERSION" ]] || { pe_log "✖ 实际Wrapper版本${actual:-未知}与固定${DG_VERSION}不同。"; return 1; }
    pe_log "✔ 项目Wrapper以所选Java从本地缓存启动Gradle $actual；未发生额外分发下载。"
    pe_event gradle.wrapper gradle '验证项目Wrapper缓存复用' succeeded '实际Wrapper已启动且无额外分发下载' "Gradle $actual"
    pe_event gradle '' 'Gradle分发' succeeded '' "Gradle $actual"
}
# 镜像只写临时init脚本，保留官方后备，不改工程或用户仓库配置。
dg_write_mirror_init() {
    dg_version_at_least "$DG_VERSION" 6.0 || { pe_log '✖ 此旧Gradle不能使用当前临时镜像钩子，请选官方模式。'; return 1; }
    [[ ! -L "$PE_RUN_DIR/repositories.init.gradle" ]] || return 2
    /bin/cat > "$PE_RUN_DIR/repositories.init.gradle" <<'GROOVY' || return 1
// 仅在真实声明的公共仓库前插入匿名镜像，保留私库顺序和凭据。
def sources = [
    'https://dl.google.com/dl/android/maven2': 'google',
    'https://maven.google.com': 'google',
    'https://repo.maven.apache.org/maven2': 'public',
    'https://repo1.maven.org/maven2': 'public',
    'https://plugins.gradle.org/m2': 'gradle-plugin'
]
def mirrorPublic = { repos ->
    def added = [] as Set
    repos.whenObjectAdded { repo ->
        if (!(repo instanceof MavenArtifactRepository)) return
        def source = sources[repo.url?.toString()?.replaceFirst('/+$', '')]
        if (!source || !added.add(source)) return
        def mirror = repos.maven {
            url = 'https://maven.aliyun.com/repository/' + source
            content {
                if (source == 'google') {
                    includeGroupByRegex 'com[.]android([.].*)?'
                    includeGroupByRegex 'androidx[.].*'
                    includeGroup 'com.google.testing.platform'
                } else if (source == 'public') {
                    includeGroupByRegex 'org[.]jetbrains([.].*)?'
                    includeGroupByRegex 'org[.]ow2[.]asm([.].*)?'
                    includeGroupByRegex 'com[.]google[.](guava|protobuf|code[.]gson|errorprone)([.].*)?'
                } else {
                    includeGroupByRegex 'org[.]gradle[.].*'
                    includeGroupByRegex 'org[.]jetbrains[.]kotlin([.].*)?'
                }
            }
        }
        repos.remove(mirror)
        repos.add(repos.indexOf(repo), mirror)
    }
}
gradle.beforeSettings { s ->
    def flutterTools = s.settingsDir.name == 'gradle' && s.settingsDir.parentFile?.name == 'flutter_tools'
    if (flutterTools || s.settingsDir.name == 'android') {
        mirrorPublic(s.pluginManagement.repositories)
    }
    // Flutter 的 included build 禁止项目级仓库。
    if (flutterTools && s.metaClass.hasProperty(s, 'dependencyResolutionManagement')) {
        mirrorPublic(s.dependencyResolutionManagement.repositories)
    }
}
gradle.beforeProject { p ->
    if (p.rootDir.name == 'android') mirrorPublic(p.buildscript.repositories)
}
GROOVY
    DG_PLUGIN_INIT="$PE_RUN_DIR/repositories.init.gradle"
}
# 有界等待任务，超时时递归终止本次子进程，不触碰其它Gradle或Java会话。
dg_terminate_tree() {
    local pid="$1" child=""
    for child in "${(@f)$(/usr/bin/pgrep -P "$pid" 2>/dev/null)}"; do
        [[ "$child" == <-> ]] || continue
        dg_terminate_tree "$child"
    done
    /bin/kill -TERM "$pid" 2>/dev/null || true
}
# 超时升级为KILL，先收集本次子树再发送信号，避免TERM无效导致永久等待。
dg_stop_timed_out_tree() {
    local root_pid="$1" item="" child="" index=1
    local -a targets
    targets=("$root_pid")
    while (( index <= ${#targets} )); do
        for child in "${(@f)$(/usr/bin/pgrep -P "${targets[index]}" 2>/dev/null)}"; do
            [[ "$child" == <-> ]] && targets+=("$child")
        done
        (( index++ ))
    done
    for item in "${targets[@]}"; do /bin/kill -TERM "$item" 2>/dev/null || true; done
    /bin/sleep 2
    for item in "${targets[@]}"; do /bin/kill -KILL "$item" 2>/dev/null || true; done
}
# 执行单次help并保留超时标记，标准日志在前台流式显示。
dg_run_help_once() {
    setopt LOCAL_OPTIONS LOCAL_TRAPS
    local task_pid=0 timer_pid=0 result=0
    local -a options
    [[ -d "$PE_RUN_DIR" && ! -L "$PE_RUN_DIR" ]] || return 2
    /bin/rm -f -- "$PE_RUN_DIR/gradle-timeout" "$PE_RUN_DIR/gradle-current.log" || return 1
    options=(--no-daemon --console plain "-Dorg.gradle.java.home=$DG_JAVA_HOME" -Dorg.gradle.internal.http.connectionTimeout=15000 -Dorg.gradle.internal.http.socketTimeout=30000)
    [[ -z "$DG_PLUGIN_INIT" ]] || options+=(--init-script "$DG_PLUGIN_INIT")
    (
        cd -- "$DG_PROJECT/android" || exit 1
        JAVA_HOME="$DG_JAVA_HOME" PATH="$DG_JAVA_HOME/bin:$PATH" "$DG_GRADLE" "${options[@]}" help 2>&1 | /usr/bin/tee "$PE_RUN_DIR/gradle-current.log" >(pe_filter_log >> "$PE_LOG_FILE")
        exit ${pipestatus[1]}
    ) &
    task_pid=$!
    (
        trap 'exit 0' TERM INT HUP
        /bin/sleep "$DG_TIMEOUT" || exit 0
        print -r -- timeout > "$PE_RUN_DIR/gradle-timeout"
        dg_stop_timed_out_tree "$task_pid"
    ) &
    timer_pid=$!
    trap 'dg_terminate_tree "$task_pid"; dg_terminate_tree "$timer_pid"; exit 130' INT TERM HUP
    wait "$task_pid" || result=$?
    dg_terminate_tree "$timer_pid"
    wait "$timer_pid" 2>/dev/null || true
    trap - INT TERM HUP
    [[ ! -f "$PE_RUN_DIR/gradle-timeout" ]] || { pe_log "✖ Gradle任务超过${DG_TIMEOUT}秒，已停止本次进程。"; return 124; }
    return "$result"
}
# 只认公共 Maven 请求和明确的短暂传输错误。证书、私库、版本或权限问题保留原始退出码。
dg_plugin_network_failure() {
    /usr/bin/perl -ne '
        exit 1 if /cancelled|canceled|Unauthorized|Forbidden|Authentication failed|credentials|PKIX|certificate|CertPath|trust anchor|hostname verification|handshake_failure|protocol_version|permission denied|No space left|Read-only file system|Could not find |incompatible (?:version|class|plugin|Java|Kotlin)|requires Java|Unsupported class file|Compilation failed/i;
        exit 1 if /(?:HTTP[\d.\/]*|status(?: code)?|response code)\s*[:=]?\s*4(?!08|29)\d\d\b|\b404 Not Found/i;
        if (m{Could not (?:GET|HEAD|get resource)\s+["\x27]?(https?://[^\s"\x27]+)}i) {
            exit 1 unless $1 =~ m{^https://(?:(?:repo\.maven\.apache\.org|repo1\.maven\.org)/maven2/|dl\.google\.com/(?:dl/)?android/maven2/|maven\.google\.com/|plugins\.gradle\.org/m2/|maven\.aliyun\.com/repository/(?:google|gradle-plugin|public)/)}i;
            $public = 1;
        }
        $network = 1 if /Remote host terminated the handshake|Connection (?:reset|refused|timed out)|(?:read|connect) timed? out|SocketTimeoutException|UnknownHostException|Could not resolve host|Temporary failure in name resolution|Network is unreachable|(?:status code|HTTP[\d.\/]*)\s+(?:408|429|50[0234])\b/i;
        END { $? = 1 unless $public && $network }
    ' "$1"
}
# 后台等待，让单独发给脚本的取消信号也能立即打断退避。
dg_wait_plugin_retry() {
    setopt LOCAL_OPTIONS LOCAL_TRAPS
    local sleeper=""
    trap '[[ -z "$sleeper" ]] || /bin/kill -TERM "$sleeper" 2>/dev/null; return 130' INT TERM HUP
    /bin/sleep "$1" &
    sleeper=$!
    wait "$sleeper" || return 130
}
# 仅重试插件预热，保留已下载的缓存和本轮成功线路，不重复 Pub 或平台任务。
dg_warm_plugins() {
    local result=0 attempt=1 current_stamp="" route="" delay="${JOBS_SDK_RETRY_DELAY:-2}" maximum="${JOBS_SDK_RETRY_MAX_DELAY:-30}"
    DG_PLUGIN_MIRROR=""
    [[ -d "$PE_RUN_DIR" && ! -L "$PE_RUN_DIR" ]] || return 2
    [[ "$delay" == <-> && "$maximum" == <-> && "$maximum" -gt 0 && "$delay" -le "$maximum" ]] || return 2
    while true; do
        current_stamp="$(/usr/bin/shasum -a 256 "$DG_PROJECT/android/gradle/wrapper/gradle-wrapper.properties")" || return 1
        [[ "$current_stamp" == "$DG_WRAPPER_STAMP" ]] || { pe_log '✖ Wrapper配置在下载期间变化，请重跑。'; return 1; }
        DG_PLUGIN_INIT=""
        route='工程原有仓库'
        if (( attempt % 2 )); then
            if [[ "$DG_MIRROR" == auto ]] && dg_version_at_least "$DG_VERSION" 6.0; then
                dg_resolve_region || return $?
                if [[ "${DG_REGION:u}" == CN ]]; then
                    dg_write_mirror_init || return $?
                fi
            elif [[ "$DG_MIRROR" == aliyun ]]; then
                dg_write_mirror_init || return $?
            fi
        fi
        [[ -z "$DG_PLUGIN_INIT" ]] || route='阿里云公共镜像优先（仅本次 Gradle 进程）'
        pe_log "➤ Gradle $DG_VERSION help · Java $DG_JAVA_MAJOR · 构建插件预热第 $attempt 次 · $route"
        result=0
        dg_run_help_once || result=$?
        if (( result == 0 )); then
            [[ -z "$DG_PLUGIN_INIT" ]] || DG_PLUGIN_MIRROR="$DG_MIRROR"
            pe_log '✔ Gradle help通过，AGP / Kotlin等当前配置阶段构建插件已解析；不代表所有App依赖或编译通过。'
            local agp_version="$(dg_detect_agp_version)"
            pe_event gradle.plugins gradle '解析AGP与构建插件' succeeded '动态声明的AGP版本不猜测' "Gradle $DG_VERSION${agp_version:+ · AGP $agp_version}"
            return 0
        fi
        (( result < 126 )) || return "$result"
        dg_plugin_network_failure "$PE_RUN_DIR/gradle-current.log" || break
        pe_log "⚠ 公共 Maven 仓库连接中断（$result），保留缓存，${delay} 秒后自动重试插件解析。按 Ctrl+C 停止。"
        dg_wait_plugin_retry "$delay" || return $?
        (( ++attempt ))
        delay=$(( delay * 2 < maximum ? delay * 2 : maximum ))
    done
    pe_log "✖ Gradle插件预热失败（$result）；检查SDK、local.properties、私有仓库权限、AGP兼容及网络。没有把下载分发包当成插件完成。"
    return "$result"
}
# 编排独立模式的只读检查、网络选择、分发包准备与插件预热。
dg_run_requested() {
    local result=0
    dg_initialize && dg_read_wrapper && dg_resolve_java && dg_check_java_compatibility || return $?
    (( ! DG_CHECK )) || { pe_log '✔ 只读配置与Java/Gradle运行版本检查通过；未联网、未解析AGP、未执行构建。'; return 0; }
    pe_initialize_runtime && pe_ensure_fzf || return $?
    pe_select '下载线路' $'auto\t自动（默认）· 大陆优先腾讯分发和阿里云插件镜像，境外和未知沿用官方及工程仓库\nofficial\t仅项目 / Gradle 官方来源\naliyun\t腾讯分发 + 阿里云公共插件镜像优先（本次进程）' || { result=$?; (( result == 10 )) && result=130; return "$result"; }
    DG_MIRROR="$PE_SELECTION"
    dg_download_distribution && dg_extract_distribution || return $?
    (( ! DG_DISTRIBUTION_ONLY )) || { pe_log '✔ 分发包准备完成；尚未解析构建插件。'; return 0; }
    dg_warm_plugins
}
# 入口按自述、实际业务两步收口，source不执行。
main() {
    dg_intro_and_wait "$@" # 说明用途、缓存和项目脚本执行影响后确认。
    dg_run_requested # 按模式验证配置、准备分发并预热构建插件。
}

if [[ "$ZSH_EVAL_CONTEXT" == toplevel ]]; then
    main "$@"
fi
