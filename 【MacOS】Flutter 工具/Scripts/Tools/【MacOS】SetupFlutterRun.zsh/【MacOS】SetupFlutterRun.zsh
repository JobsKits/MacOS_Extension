#!/bin/zsh
# 脚本自述：
# - 配置流程只复用 SDK 与平台工具准备。独立体检通过指定参数准备已记录的鸿蒙环境。
# - 使用父流程已选择的SDK；不自动同意许可、不绕过签名、不执行配置中的Shell任务。

# JOBS_INPUT_CHOICE_STYLE_BEGIN
# 只展示提示选项；不读取答案、不改变默认值、返回码或业务环境。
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

typeset -g SR_TARGET="" SR_POD="" SR_DEVICE="" SR_CONFIG="" SR_XCODE="" SR_GEMFILE="" SR_STARTED=0 SR_POD_VERSION="" SR_BUNDLER_VERSION=""
typeset -g SR_ACTIVE_EVENT="" SR_ACTIVE_PARENT="" SR_ACTIVE_TITLE=""
typeset -g SR_RUBY="" SR_GEM="" SR_RUBY_REQUIREMENT="" SR_BUNDLER_MIN_RUBY=2.6
typeset -ga SR_POD_COMMAND=() SR_ARGS=() SR_BUNDLE_COMMAND=()
# 向GUI显示平台子步骤，终端仍打印完整原生命令日志。
sr_event() {
    if [[ "$4" == running ]]; then
        SR_ACTIVE_EVENT="$1" SR_ACTIVE_PARENT="$2" SR_ACTIVE_TITLE="$3"
    elif [[ "$1" == "$SR_ACTIVE_EVENT" && ( "$4" == succeeded || "$4" == failed || "$4" == attention ) ]]; then
        SR_ACTIVE_EVENT="" SR_ACTIVE_PARENT="" SR_ACTIVE_TITLE=""
    fi
    pe_event "$1" "$2" "$3" "$4" "${5:-}" "${6:-}"
}
# 父阶段退出时同时结束尚在运行的叶子，不把失败留成永久转圈。
sr_note_failure() {
    local result="$1" state=failed
    [[ -n "$SR_ACTIVE_EVENT" ]] || return 0
    (( result != 3 && result != 10 && result != 130 )) || state=attention
    pe_event "$SR_ACTIVE_EVENT" "$SR_ACTIVE_PARENT" "$SR_ACTIVE_TITLE" "$state" "退出码$result；请查看原始日志"
    SR_ACTIVE_EVENT="" SR_ACTIVE_PARENT="" SR_ACTIVE_TITLE=""
}
# 从当前项目已有平台选择目标，不自动生成平台源码。
sr_choose_target() {
    local target="" rows="" result=0
    for target in android ios macos web ohos windows; do
        [[ -d "$SF_PROJECT/$target" && ! -L "$SF_PROJECT/$target" ]] || continue
        [[ -z "$rows" ]] || rows+=$'\n'
        rows+="${target}"$'\t'"配置 $target"
    done
    [[ -n "$rows" ]] || { pe_log '✖ 项目没有可在macOS配置的android、ios、macos、web、ohos或windows平台目录。'; return 1; }
    pe_select '目标平台' "$rows" || return $?
    SR_TARGET="$PE_SELECTION"
    sr_event platforms '' '平台工具链' pending "目标平台：$SR_TARGET"
}
# 完整Xcode由本人安装与接受许可；选择开发目录只作用当前进程。
# 仅在已决定下载时查出口。响应只取地区码，不记录 IP。
jobs_brew_region() {
  local region="" trace=""
  trace="$(/usr/bin/curl -q -fsS --proto '=https' --connect-timeout 2 --max-time 3 --max-filesize 4096 \
    https://www.cloudflare.com/cdn-cgi/trace 2>/dev/null)" || trace=""
  region="$(printf '%s\n' "$trace" | LC_ALL=C /usr/bin/awk '/^loc=/{n++; if ($0 ~ /^loc=[A-Z][A-Z]$/) code=substr($0,5)} END{if (n==1) print code}')"
  case "$region" in XX|T1|'') printf '%s\n' unknown ;; *) printf '%s\n' "$region" ;; esac
}

# >>> Jobs RubyGems regional downloads >>>
# 只对默认公共源做有限采样，定制源、凭证和显式空值交还原工具。
jobs_gem_source() (
  local gem_command="$1" region="" sources="" cfg="" url="" stats="" rate=0 best=0 selected="" sample=""
  local upstream=https://rubygems.org/ mirror=https://mirrors.tuna.tsinghua.edu.cn/rubygems/
  [ -z "${RUBYGEMS_HOST+x}${GEMRC+x}${GEM_HOST_API_KEY+x}${BUNDLE_GEMFILE+x}" ] || return 0
  for cfg in /etc/gemrc "$HOME/.gemrc" "${XDG_CONFIG_HOME:-$HOME/.config}/gem/gemrc"; do
    [ ! -e "$cfg" ] || return 0
  done
  sources="$("$gem_command" sources --list 2>/dev/null)" || return 0
  [ "$(printf '%s\n' "$sources" | /usr/bin/awk '/:\/\//{print $1}')" = "$upstream" ] || return 0
  sample="$(/usr/bin/mktemp "${TMPDIR:-/tmp}/jobs-gem.XXXXXXXX")" || return 1
  trap '/bin/rm -f -- "$sample"' EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  region="${JOBS_DOWNLOAD_REGION:-$(jobs_brew_region)}"
  case "$region" in CN|cn) set -- "$mirror" "$upstream" ;; *) set -- "$upstream" ;; esac
  for url in "$@"; do
    stats="$(/usr/bin/curl -q -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 2 --max-time 4 \
      --range 0-32767 --max-filesize 32768 -o "$sample" -w '%{http_code} %{size_download} %{speed_download}' \
      "${url}specs.4.8.gz" 2>/dev/null)" || {
        rate=$?
        case "$rate" in 129|130|143) return "$rate" ;; esac
        continue
      }
    case "$stats" in '206 32768 '*) ;; *) continue ;; esac
    [ "$(/usr/bin/od -An -tx1 -N2 "$sample" | /usr/bin/tr -d '[:space:]')" = 1f8b ] || continue
    rate="${stats##* }"; rate="${rate%%.*}"
    case "$rate" in ''|*[!0-9]*) continue ;; esac
    if [ "$rate" -gt "$best" ]; then best="$rate"; selected="$url"; fi
    [ "$best" -lt 131072 ] || break
  done
  if [ -n "$selected" ]; then
    printf 'RubyGems %s → %s（%s KiB/s）\n' "$region" "$selected" "$((best/1024))" >&2
    printf '%s\n' "$selected"
  fi
)
# <<< Jobs RubyGems regional downloads <<<

sr_prepare_xcode() {
    local developer="${DEVELOPER_DIR:-}" app="" rows="" answer="" result=0
    sr_event "platforms.$SR_TARGET.xcode" "platforms.$SR_TARGET" 'Xcode与CLT' running
    [[ -n "$developer" ]] || developer="$(/usr/bin/xcode-select -p 2>/dev/null)"
    if [[ "$developer" != *.app/Contents/Developer || ! -d "$developer" ]]; then
        for app in /Applications/Xcode*.app(N) "$HOME"/Applications/Xcode*.app(N); do
            [[ -d "$app/Contents/Developer" ]] || continue
            [[ -z "$rows" ]] || rows+=$'\n'
            rows+="${app}/Contents/Developer"$'\t'"使用 ${app:t}（仅本次进程）"
        done
        [[ -z "$rows" ]] || rows+=$'\n'
        rows+=$'manual\t选择其它完整Xcode.app路径\nstore\t打开Mac App Store安装Xcode（本人操作后重试）'
        pe_select Xcode "$rows" || return $?
        case "$PE_SELECTION" in
            store) /usr/bin/open 'macappstore://itunes.apple.com/app/id497799835'; sr_event "platforms.$SR_TARGET.xcode" "platforms.$SR_TARGET" 'Xcode与CLT' attention '请本人完成Xcode安装后重新运行'; return 3 ;;
            manual)
                IFS= pe_await_input read -r "app?$(jobs_prompt_render '完整Xcode.app绝对路径（空输入取消）：')" || return 130
                [[ "$app" == /* && -d "$app/Contents/Developer" ]] || return 2
                developer="$app/Contents/Developer" ;;
            *) developer="$PE_SELECTION" ;;
        esac
    fi
    [[ -x "$developer/usr/bin/xcodebuild" && -x "$developer/usr/bin/xcrun" || -x /usr/bin/xcrun ]] || return 1
    export DEVELOPER_DIR="$developer"
    SR_XCODE="${developer%/Contents/Developer}"
    pe_log "➤ 本次Xcode：$SR_XCODE；仅DEVELOPER_DIR生效，不修改系统xcode-select。"
    sf_run_diagnostic xcode /usr/bin/xcodebuild -version || return $?
    while ! /usr/bin/xcodebuild -checkFirstLaunchStatus >/dev/null 2>&1; do
        sr_event "platforms.$SR_TARGET.xcode" "platforms.$SR_TARGET" 'Xcode与CLT' attention '首次组件/许可需本人在Xcode完成'
        pe_log '⚠ Xcode首次组件或许可尚未完成；请本人阅读同意许可并安装组件，脚本不会代签接受。'
        pe_select Xcode $'open\t打开所选Xcode完成首次配置\nretry\t已完成，重新检查' || return $?
        case "$PE_SELECTION" in open) /usr/bin/open -a "$SR_XCODE" ;; retry) ;; esac
    done
    sf_run_diagnostic clang /usr/bin/xcrun clang --version || return $?
    local xcode_version="$(/usr/bin/perl -ne 's/\r?\n$//; push @v,$_ if /^(?:Xcode|Build version)\s+/; END {print join(" · ",@v)}' "$PE_RUN_DIR/xcode.log")"
    sr_event "platforms.$SR_TARGET.xcode" "platforms.$SR_TARGET" 'Xcode与CLT' succeeded "$SR_XCODE" "$xcode_version"
}
# RubyGems 仅在公共端点出现传输错误时切换；当前命令中的凭证与镜像设置优先。
sr_public_gem_transport_failed() {
    local logfile="$1"
    [[ -f "$logfile" ]] || return 1
    /usr/bin/grep -Eiq 'certificate|checksum|authentication|unauthorized|forbidden|permission denied|no space left|extconf\.rb failed|Gem::Ext::BuildError|could not find compatible versions|HTTP[^0-9]*(401|403|404)' "$logfile" && return 1
    /usr/bin/grep -Ei '(^|[^[:alnum:]./-])((https?://)?((index\.|api\.)?rubygems\.org|mirrors\.tuna\.tsinghua\.edu\.cn/rubygems))([/ :]|$)' "$logfile" |
        /usr/bin/grep -Eiq 'timeout|timed out|retry|socketerror|connection (reset|refused|closed)|connect to|resolve host|getaddrinfo|name resolution|network (error|is unreachable)|HTTP[^0-9]*(408|429|5[0-9][0-9])'
}
sr_install_public_gem() {
    local label="$1" gem="$2" sources result=0 mirror='https://mirrors.tuna.tsinghua.edu.cn/rubygems/'
    shift 2
    sources="$("$gem" sources --list 2>/dev/null)" || { sf_run_diagnostic "$label" "$gem" "$@"; return $?; }
    if (( ${+RUBYGEMS_HOST} || ${+GEMRC} )) || { [[ -f "$HOME/.gemrc" ]] && /usr/bin/grep -Eq '^[[:space:]]*:?(sources:|gem:.*--(clear-sources|source)([[:space:]]|$))' "$HOME/.gemrc"; } || print -r -- "$sources" | /usr/bin/grep -Ei '^[a-z][a-z0-9+.-]*://' | /usr/bin/grep -Eivq '^https://rubygems\.org/?$'; then
        sf_run_diagnostic "$label" "$gem" "$@"
        return $?
    fi
    local first="" JOBS_DOWNLOAD_REGION="${JOBS_DOWNLOAD_REGION:-$(jobs_brew_region)}"
    first="$(jobs_gem_source "$gem")" || return $?
    if [[ -z "$first" ]]; then
        sf_run_diagnostic "$label" "$gem" "$@"
        return $?
    fi
    [[ "$first" != "$mirror" ]] || mirror=https://rubygems.org/
    sf_run_diagnostic "$label" "$gem" "$@" --clear-sources --source "$first" || result=$?
    (( result )) || return 0
    (( result != 129 && result != 130 && result != 143 )) && sr_public_gem_transport_failed "$PE_RUN_DIR/$label.log" || return "$result"
    [[ "$JOBS_DOWNLOAD_REGION" == (CN|cn) ]] || return "$result"
    pe_log "公共 RubyGems 传输失败，备用来源：$mirror"
    sf_run_diagnostic "$label" "$gem" "$@" --clear-sources --source "$mirror"
}
sr_bundle_public_source() {
    local configured="" key=""
    (( ! ${+RUBYGEMS_HOST} )) || return 1
    /usr/bin/env | /usr/bin/grep -Eiq '^BUNDLE_(MIRROR__(ALL|HTTPS://RUBYGEMS__ORG/?)(=|__)|RUBYGEMS__ORG=|HTTPS://RUBYGEMS__ORG/?=)' && return 1
    local manifest="${SR_GEMFILE:-${BUNDLE_GEMFILE:-}}"
    if [[ -n "$manifest" ]]; then
        local file=""
        for file in "$manifest" "$manifest.lock"; do
            [[ ! -f "$file" ]] || ! /usr/bin/grep -Eiq '@(api\.|index\.)?rubygems\.org' "$file" || return 1
        done
    fi
    for key in mirror.all mirror.https://rubygems.org/ https://rubygems.org/ rubygems.org; do
        configured="$("${SR_BUNDLE_COMMAND[@]}" config get "$key" --parseable 2>/dev/null)" || return 1
        [[ -z "$configured" ]] || return 1
    done
    return 0
}
sr_install_project_bundle() {
    local result=0 selected="" mirror='https://mirrors.tuna.tsinghua.edu.cn/rubygems/'
    local JOBS_DOWNLOAD_REGION="${JOBS_DOWNLOAD_REGION:-}"
    if sr_bundle_public_source; then
        [[ -n "$JOBS_DOWNLOAD_REGION" ]] || JOBS_DOWNLOAD_REGION="$(jobs_brew_region)"
        selected="$(jobs_gem_source "${SR_GEM:-gem}")" || return $?
    fi
    if [[ "$selected" == "$mirror" ]]; then
        sf_run_diagnostic bundle-install /usr/bin/env "BUNDLE_MIRROR__HTTPS://RUBYGEMS__ORG/=$mirror" "${SR_BUNDLE_COMMAND[@]}" install || result=$?
    else
        sf_run_diagnostic bundle-install "${SR_BUNDLE_COMMAND[@]}" install || result=$?
    fi
    (( result )) || return 0
    [[ "$JOBS_DOWNLOAD_REGION" == (CN|cn) && -n "$selected" ]] && (( result != 129 && result != 130 && result != 143 )) &&
        sr_public_gem_transport_failed "$PE_RUN_DIR/bundle-install.log" || return "$result"
    if [[ "$selected" == "$mirror" ]]; then
        sf_run_diagnostic bundle-install "${SR_BUNDLE_COMMAND[@]}" install
    else
        sf_run_diagnostic bundle-install /usr/bin/env "BUNDLE_MIRROR__HTTPS://RUBYGEMS__ORG/=$mirror" "${SR_BUNDLE_COMMAND[@]}" install
    fi
}
# CocoaPods安装复用既有脚本的brew优先、Brew Ruby gem兜底和安装后二次验证。
sr_install_brew_package() {
    if (( ! $+functions[hb_package_install] )); then
        source "$(jobs_layout_file "$(jobs_layout_directory "${(%):-%x}")/SetupHomebrew.zsh")" || return $?
    fi
    hb_package_install "$PJ_BREW" "$@"
}

sr_prepare_cocoapods() {
    local candidate="" prefix="" gem_home="" result=0 answer=""
    sr_event "platforms.$SR_TARGET.pods" "platforms.$SR_TARGET" 'CocoaPods环境' running
    for candidate in "$(command -v pod 2>/dev/null)" /opt/homebrew/bin/pod /usr/local/bin/pod; do
        if [[ -x "$candidate" ]] && SF_COMMAND_TIMEOUT=60 sf_run_diagnostic pod-version "$candidate" --version; then SR_POD="$candidate"; break; fi
    done
    if [[ -z "$SR_POD" ]]; then
        pj_find_brew || return $?
        pe_log '📥 来源：https://formulae.brew.sh/formula/cocoapods；缺少CocoaPods将安装到当前Homebrew前缀，健康工具不升级。'
        IFS= pe_await_input read -r "answer?$(jobs_prompt_render '回车安装CocoaPods；其它输入取消：')" || return 130
        [[ -z "$answer" ]] || return 130
        result=0
        SF_COMMAND_TIMEOUT=1800 sf_run_diagnostic cocoapods-install sr_install_brew_package --formula cocoapods || result=$?
        case "$result" in 10|20|126|127|129|130|131|137|143) return "$result" ;; esac
        if (( result )); then
            pe_log '⚠ Brew安装失败；改用Homebrew Ruby的用户级gem，不改全局gem源或Shell配置。'
            SF_COMMAND_TIMEOUT=1800 sf_run_diagnostic ruby-install sr_install_brew_package --formula ruby || return $?
            prefix="$(HOMEBREW_NO_AUTO_UPDATE=1 "$PJ_BREW" --prefix ruby)" || return 1
            [[ -x "$prefix/bin/ruby" && -x "$prefix/bin/gem" ]] || return 1
            export PATH="$prefix/bin:$PATH"
            SF_COMMAND_TIMEOUT=1800 sr_install_public_gem cocoapods-gem "$prefix/bin/gem" install cocoapods --no-document --user-install || return $?
            gem_home="$("$prefix/bin/ruby" -e 'puts Gem.user_dir')" || return 1
            [[ "$gem_home" == /* ]] || return 1
            export PATH="$gem_home/bin:$PATH"
            SR_POD="$gem_home/bin/pod"
        else
            SR_POD="$PJ_BREW_PREFIX/bin/pod"
        fi
        [[ -x "$SR_POD" ]] && SF_COMMAND_TIMEOUT=60 sf_run_diagnostic pod-version "$SR_POD" --version || { pe_log '✖ CocoaPods安装后复检失败。'; return 1; }
    fi
    SR_POD_COMMAND=("$SR_POD")
    for candidate in "$SF_PROJECT/$SR_TARGET/Gemfile" "$SF_PROJECT/Gemfile"; do
        if [[ -f "$candidate" && ! -L "$candidate" ]] && /usr/bin/grep -Eq "gem[[:space:]]+['\"]cocoapods['\"]" "$candidate"; then SR_GEMFILE="$candidate"; break; fi
    done
    if [[ -n "$SR_GEMFILE" ]]; then
        export BUNDLE_GEMFILE="$SR_GEMFILE"
        sr_ensure_bundler || return $?
        SF_COMMAND_TIMEOUT=1200 sr_install_project_bundle || return $?
        SR_POD_COMMAND=("${SR_BUNDLE_COMMAND[@]}" exec pod)
    fi
    SF_COMMAND_TIMEOUT=60 sf_run_diagnostic project-pod-version "${SR_POD_COMMAND[@]}" --version || return $?
    SR_POD_VERSION="$(pe_semantic_version "$PE_RUN_DIR/project-pod-version.log" pods)"
    sr_event "platforms.$SR_TARGET.pods" "platforms.$SR_TARGET" 'CocoaPods环境' succeeded '可用版本已验证；项目Gemfile存在时通过Bundler执行' "${SR_POD_VERSION:+CocoaPods $SR_POD_VERSION}"
}
# 依Gemfile.lock固定Bundler，缺失时通过健康Ruby用户级gem补齐并复检。
sr_ensure_bundler() {
    local version="" bundle="$(command -v bundle 2>/dev/null)" ruby="$(command -v ruby 2>/dev/null)" gem="$(command -v gem 2>/dev/null)" gem_home="" prefix=""
    local -a selector install_options
    if [[ -f "$SR_GEMFILE.lock" && ! -L "$SR_GEMFILE.lock" ]]; then
        version="$(/usr/bin/awk '/^BUNDLED WITH$/ {getline; gsub(/^[ \t]+|[ \t\r]+$/, ""); print; exit}' "$SR_GEMFILE.lock")"
        [[ -z "$version" || "$version" =~ '^[0-9]+\.[0-9]+\.[0-9]+$' ]] || { pe_log '✖ Gemfile.lock的BUNDLED WITH无效。'; return 1; }
    fi
    selector=()
    [[ -z "$version" ]] || selector=("_${version}_")
    if [[ -x "$bundle" ]] && SF_COMMAND_TIMEOUT=60 sf_run_diagnostic bundler-version "$bundle" "${selector[@]}" --version; then
        SR_BUNDLE_COMMAND=("$bundle" "${selector[@]}")
        SR_BUNDLER_VERSION="$(pe_semantic_version "$PE_RUN_DIR/bundler-version.log" bundler)"
        sr_event "platforms.$SR_TARGET.bundler" "platforms.$SR_TARGET" 'Ruby与固定Bundler' succeeded "$bundle" "${SR_BUNDLER_VERSION:+Bundler $SR_BUNDLER_VERSION}"
        return 0
    fi
    sr_event "platforms.$SR_TARGET.bundler" "platforms.$SR_TARGET" 'Ruby与固定Bundler' running "Gemfile.lock要求：${version:-未锁定}"
    sr_select_compatible_ruby "$version" || return $?
    ruby="$SR_RUBY" gem="$SR_GEM"
    export PATH="${ruby:h}:$PATH"
    install_options=(install bundler --user-install --no-document)
    [[ -z "$version" ]] || install_options+=(--version "$version")
    pe_log "📥 来源：https://rubygems.org/gems/bundler；版本：${version:-RubyGems兼容版本}；用户级安装，不改gem源或全局Shell。"
    SF_COMMAND_TIMEOUT=1200 sr_install_public_gem bundler-install "$gem" "${install_options[@]}" || return $?
    gem_home="$("$ruby" -e 'puts Gem.user_dir')" || return 1
    [[ "$gem_home" == /* ]] || return 1
    export PATH="$gem_home/bin:$PATH"
    bundle="$gem_home/bin/bundle"
    [[ -x "$bundle" ]] && SF_COMMAND_TIMEOUT=60 sf_run_diagnostic bundler-version "$bundle" "${selector[@]}" --version || { pe_log '✖ 固定Bundler安装后复检失败，请检查工程Ruby版本约束与上方日志。'; return 1; }
    SR_BUNDLE_COMMAND=("$bundle" "${selector[@]}")
    SR_BUNDLER_VERSION="$(pe_semantic_version "$PE_RUN_DIR/bundler-version.log" bundler)"
    sr_event "platforms.$SR_TARGET.bundler" "platforms.$SR_TARGET" 'Ruby与固定Bundler' succeeded "$bundle" "${SR_BUNDLER_VERSION:+Bundler $SR_BUNDLER_VERSION}"
}
# RubyGems已核实的Bundler运行下限，另保留工程Gemfile中的静态Ruby要求。
sr_ruby_compatible() {
    local ruby="$1" gem="$2"
    [[ -x "$ruby" && -x "$gem" ]] && "$gem" --version >/dev/null 2>&1 || return 1
    "$ruby" -rrubygems -e 'v=Gem::Version.new(RUBY_VERSION); exit 1 unless Gem::Requirement.new(">= " + ARGV[0]).satisfied_by?(v); r=ARGV[1]; exit 1 if !r.empty? && !Gem::Requirement.new(r).satisfied_by?(v)' "$SR_BUNDLER_MIN_RUBY" "$SR_RUBY_REQUIREMENT" >/dev/null 2>&1
}
# 复用兼容Ruby，系统Ruby过旧时改用已装Brew Ruby或精确主次版本公式，安装后再核对。
sr_select_compatible_ruby() {
    local bundler="$1" ruby="" gem="" prefix="" candidate="" formula=ruby requested=""
    local -a candidates
    SR_RUBY_REQUIREMENT="$(/usr/bin/perl -ne 'if (/^\s*ruby\s+["\x27]([^"\x27]+)["\x27]\s*(?:#.*)?$/) {print $1; exit}' "$SR_GEMFILE")" || return 1
    SR_BUNDLER_MIN_RUBY=2.6
    if [[ -z "$bundler" ]] || dg_version_at_least "$bundler" 4.0; then SR_BUNDLER_MIN_RUBY=3.2
    elif dg_version_at_least "$bundler" 2.6; then SR_BUNDLER_MIN_RUBY=3.1
    elif dg_version_at_least "$bundler" 2.5; then SR_BUNDLER_MIN_RUBY=3.0; fi
    candidates=("$(command -v ruby 2>/dev/null)" "${PJ_BREW_PREFIX:-$HOME/.local/homebrew}/opt/ruby/bin/ruby" /opt/homebrew/opt/ruby/bin/ruby /usr/local/opt/ruby/bin/ruby)
    for candidate in "${candidates[@]}"; do
        [[ -n "$candidate" ]] || continue
        gem="${candidate:h}/gem"
        if sr_ruby_compatible "$candidate" "$gem"; then SR_RUBY="$candidate" SR_GEM="$gem"; return 0; fi
    done
    pe_log "➤ 当前Ruby不满足Bundler ${bundler:-默认版本}（最低Ruby $SR_BUNDLER_MIN_RUBY）或Gemfile约束 ${SR_RUBY_REQUIREMENT:-无}；准备兼容Ruby。"
    if ! pj_find_brew; then
        source "$(jobs_layout_file "$PE_TOOLS_DIR/SetupHomebrew.zsh")" || return $?
        pe_prepare_homebrew || return $?
    fi
    # 静态主次版本要求可用Brew版本化公式；精确补丁不满足时停止，不篡改Gemfile。
    requested="$(print -r -- "$SR_RUBY_REQUIREMENT" | /usr/bin/perl -ne 'if (/(\d+)\.(\d+)/) {print "$1.$2"}')"
    [[ -z "$requested" ]] || formula="ruby@$requested"
    prefix="$(HOMEBREW_NO_AUTO_UPDATE=1 "$PJ_BREW" --prefix "$formula" 2>/dev/null)"
    if [[ "$prefix" == /* ]] && sr_ruby_compatible "$prefix/bin/ruby" "$prefix/bin/gem"; then SR_RUBY="$prefix/bin/ruby" SR_GEM="$prefix/bin/gem"; return 0; fi
    pe_log "📥 来源：https://formulae.brew.sh/formula/$formula；目标：当前Homebrew前缀；不改系统Ruby或Gemfile。"
    SF_COMMAND_TIMEOUT=1800 sf_run_diagnostic ruby-install sr_install_brew_package --formula "$formula" || return $?
    prefix="$(HOMEBREW_NO_AUTO_UPDATE=1 "$PJ_BREW" --prefix "$formula")" || return 1
    sr_ruby_compatible "$prefix/bin/ruby" "$prefix/bin/gem" || { pe_log '✖ 安装后的Ruby仍不满足工程/Bundler约束，保留已装工具，请按工程精确Ruby版本重试；不改锁文件。'; return 3; }
    SR_RUBY="$prefix/bin/ruby" SR_GEM="$prefix/bin/gem"
}
# Web目标需要真实可执行的Chromium浏览器，缺失时提供安装/指定路径并复检。
sr_prepare_web() {
    local candidate="" answer="" result=0
    sr_event platforms.web platforms 'Web工具链' running
    sr_event platforms.web.browser platforms.web 'Chrome或Edge浏览器' running
    for candidate in "${CHROME_EXECUTABLE:-}" '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome' "$HOME/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" '/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge'; do
        if [[ -n "$candidate" && -x "$candidate" ]] && SF_COMMAND_TIMEOUT=30 sf_run_diagnostic browser "$candidate" --version; then
            export CHROME_EXECUTABLE="${candidate:A}"
            sr_event platforms.web.browser platforms.web 'Chrome或Edge浏览器' succeeded "$CHROME_EXECUTABLE" "$(pe_semantic_version "$PE_RUN_DIR/browser.log" browser)"
            sr_event platforms.web platforms 'Web工具链' succeeded
            return 0
        fi
    done
    while true; do
        sr_event platforms.web.browser platforms.web 'Chrome或Edge浏览器' attention '未发现可用Chromium浏览器，可安装或选择本机路径'
        pe_select 浏览器 $'install\t通过Homebrew官方cask安装Google Chrome\nmanual\t选择已有Chrome/Edge可执行文件' || return $?
        case "$PE_SELECTION" in
            install)
                pj_find_brew || return $?
                pe_log '📥 来源：https://formulae.brew.sh/cask/google-chrome；安装到本机Homebrew应用目录。'
                IFS= pe_await_input read -r "answer?$(jobs_prompt_render '按回车安装Chrome；其它输入取消：')" || return 130
                [[ -z "$answer" ]] || return 130
                SF_COMMAND_TIMEOUT=1800 sf_run_diagnostic chrome-install sr_install_brew_package --cask google-chrome || return $?
                candidate='/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
                [[ -x "$candidate" ]] || candidate="$HOME/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" ;;
            manual) IFS= pe_await_input read -r "candidate?$(jobs_prompt_render '浏览器可执行文件绝对路径（空输入取消）：')" || return 130; [[ -n "$candidate" ]] || return 130 ;;
        esac
        if [[ "$candidate" == /* && -x "$candidate" ]] && SF_COMMAND_TIMEOUT=30 sf_run_diagnostic browser "$candidate" --version; then
            export CHROME_EXECUTABLE="${candidate:A}"
            sr_event platforms.web.browser platforms.web 'Chrome或Edge浏览器' succeeded "$CHROME_EXECUTABLE" "$(pe_semantic_version "$PE_RUN_DIR/browser.log" browser)"
            sr_event platforms.web platforms 'Web工具链' succeeded
            return 0
        fi
        pe_log '✖ 选定浏览器不可执行，请重选。'
    done
}
# Apple平台先准备完整Xcode，再补CocoaPods；SPM工程保持原项目选择。
sr_prepare_apple_platform() {
    sr_event "platforms.$SR_TARGET" platforms "${SR_TARGET}工具链" running
    sr_prepare_xcode || return $?
    if [[ -f "$SF_PROJECT/$SR_TARGET/Podfile" && ! -L "$SF_PROJECT/$SR_TARGET/Podfile" ]]; then
        sr_prepare_cocoapods || return $?
    elif [[ "${1:-}" != --config-only ]]; then
        sr_event "platforms.$SR_TARGET.pods" "platforms.$SR_TARGET" 'CocoaPods环境' succeeded '无Podfile，沿用工程SPM/无Pods配置'
    fi
    if [[ "${1:-}" != --config-only ]]; then
        sr_event "platforms.$SR_TARGET.signing" "platforms.$SR_TARGET" '签名与平台约束' attention '真机签名、Team、描述文件与供应商模拟器切片以实际启动结果为准，不自动改工程签名'
    fi
    sr_event "platforms.$SR_TARGET" platforms "${SR_TARGET}工具链" succeeded
}
# 平台依赖解析排在pub get之后，不自动执行pod update或接受签名条款。
sr_install_native_dependencies() {
    if [[ "$SR_TARGET" == ios || "$SR_TARGET" == macos ]] && [[ -f "$SF_PROJECT/$SR_TARGET/Podfile" ]]; then
        sr_event "platforms.$SR_TARGET.pod-install" "platforms.$SR_TARGET" '原生第三方依赖' running
        local pod_result=0 repair_result=0 runner=""
        while true; do
            pod_result=0
            SF_COMMAND_TIMEOUT=1800 sf_run_diagnostic pod-install /usr/bin/env COCOAPODS_DISABLE_STATS=true "LANG=${LANG:-en_US.UTF-8}" "${SR_POD_COMMAND[@]}" install "--project-directory=$SF_PROJECT/$SR_TARGET" || pod_result=$?
            (( pod_result )) || break
            (( pod_result != 130 && pod_result != 143 )) || return "$pod_result"
            runner="$(jobs_layout_file "$PE_TOOLS_DIR/RunFlutterProject.zsh")"
            [[ -f "$runner" ]] || return "$pod_result"
            repair_result=0
            /bin/zsh "$runner" --repair-public-pod-cdn "$PE_RUN_DIR/pod-install.log" "$SF_PROJECT/$SR_TARGET" || repair_result=$?
            (( repair_result != 130 && repair_result != 143 )) || return "$repair_result"
            (( repair_result == 0 )) || return "$pod_result"
        done
        sr_event "platforms.$SR_TARGET.pod-install" "platforms.$SR_TARGET" '原生第三方依赖' succeeded 'pod install完成，保留Podfile.lock版本策略'
    fi
}
# 平台预缓存使用选定Flutter，失败停止而非等到构建时重复隐式下载。
sr_precache_target() {
    [[ "$SR_TARGET" != ohos ]] || { pe_log '➤ 鸿蒙适配 SDK 的平台资源以该 SDK 的 precache --ohos 实际结果为准。'; }
    sr_event "platforms.$SR_TARGET.flutter-cache" "platforms.$SR_TARGET" 'Flutter平台资源' running
    SF_COMMAND_TIMEOUT=1800 JOBS_SDK_LOG_REPLACED=1 JOBS_FLUTTER_ROUTE_MODE=platform jobs_flutter_sdk_retry 'Flutter平台资源' "$PE_RUN_DIR/flutter-precache.log" "$SF_FLUTTER_ROOT" "" sf_run_diagnostic flutter-precache "$SF_FLUTTER" precache "--$SR_TARGET" || return $?
    sr_event "platforms.$SR_TARGET.flutter-cache" "platforms.$SR_TARGET" 'Flutter平台资源' succeeded '' "${SF_FLUTTER_VERSION:+Flutter $SF_FLUTTER_VERSION}${SF_DART_VERSION:+ · Dart $SF_DART_VERSION}"
}
# 设备发现只接受目标平台，空列表提供重载和现有完整模拟器入口。
sr_choose_device() {
    local rows="" result=0
    sr_event readiness.devices readiness '发现与选择设备' running
    while true; do
        result=0
        sf_run_diagnostic devices "$SF_FLUTTER" devices --machine --device-timeout 10 || result=$?
        rows=""
        if (( result == 0 )); then rows="$(/usr/bin/osascript -l JavaScript "$(jobs_layout_file "$PE_TOOLS_DIR/SetupFlutterRun.jxa")" devices "$PE_RUN_DIR/devices.log" "$SR_TARGET")" || rows=""; fi
        if [[ -z "$rows" ]]; then
            sr_event readiness.devices readiness '发现与选择设备' attention '暂无目标平台可运行设备；可重载或创建/启动模拟器'
            pe_log '⚠ 暂无目标平台可运行设备；连接并授权真机，或通过下面入口创建/启动模拟器后重新加载。'
        fi
        [[ -z "$rows" ]] || rows+=$'\n'
        rows+=$'refresh\t刷新设备'
        [[ "$SR_TARGET" != ios ]] || rows+=$'\ncreate\t新建并启动iOS模拟器（完整型号/Runtime选择）'
        [[ "$SR_TARGET" != android ]] || rows+=$'\ncreate\t启动已有/创建Android模拟器（完整工具入口）'
        result=0; pe_select 设备 "$rows" child || result=$?
        (( result != 10 )) || return 10
        (( result == 0 )) || return "$result"
        case "$PE_SELECTION" in
            refresh) continue ;;
            create)
                if [[ "$SR_TARGET" == ios ]]; then /bin/zsh "$(jobs_layout_file "$PE_TOOLS_DIR/SetupCreateIOSSimulator.zsh")" || return $?;
                else /bin/zsh "$(jobs_layout_file "$PE_TOOLS_DIR/SetupCreateAndroidSimulator.zsh")" || return $?; fi
                continue ;;
            *) SR_DEVICE="$PE_SELECTION"; sr_event readiness.devices readiness '发现与选择设备' succeeded "$SR_DEVICE"; return 0 ;;
        esac
    done
}
# 从已存在配置选择启动参数；配置解析只产出白名单数据，不运行preLaunchTask。
sr_choose_configuration() {
    local rows="" arguments="" result=0
    sr_event readiness.configuration readiness '启动配置' running
    SR_CONFIG="$PE_RUN_DIR/launch-configurations.json"
    /usr/bin/osascript -l JavaScript "$(jobs_layout_file "$PE_TOOLS_DIR/SetupFlutterRun.jxa")" configs "$SF_PROJECT" > "$SR_CONFIG" 2> "$PE_RUN_DIR/launch-configurations.err" || { /bin/cat "$PE_RUN_DIR/launch-configurations.err" | pe_filter_log; return 1; }
    [[ ! -s "$PE_RUN_DIR/launch-configurations.err" ]] || /bin/cat "$PE_RUN_DIR/launch-configurations.err" | pe_filter_log
    rows="$(/usr/bin/osascript -l JavaScript "$(jobs_layout_file "$PE_TOOLS_DIR/SetupFlutterRun.jxa")" config-rows "$SR_CONFIG")" || return 1
    rows+=$'\nmanual\t手动输入入口、flavor、模式与dart-define'
    pe_select '启动配置' "$rows" child || return $?
    if [[ "$PE_SELECTION" == manual ]]; then sr_manual_configuration || return $?;
    else
        arguments="$(/usr/bin/osascript -l JavaScript "$(jobs_layout_file "$PE_TOOLS_DIR/SetupFlutterRun.jxa")" args "$SR_CONFIG" "$PE_SELECTION")" || return 1
        SR_ARGS=("${(@f)arguments}")
    fi
    sr_validate_arguments || return $?
    sr_event readiness.configuration readiness '启动配置' succeeded '模式、flavor、入口和dart-define已选择；不执行配置任务'
}
# 自由文本全部作为单个参数加入数组，回车默认入口和debug，空define结束。
sr_manual_configuration() {
    local target="" flavor="" mode="" define=""
    IFS= pe_await_input read -r "target?$(jobs_prompt_render 'Dart入口（相对工程目录；回车lib/main.dart）：')" || return 130
    [[ -n "$target" ]] || target=lib/main.dart
    IFS= pe_await_input read -r "flavor?$(jobs_prompt_render 'flavor（回车不指定）：')" || return 130
    pe_select '运行模式' $'debug\tdebug（推荐）\nprofile\tprofile\nrelease\trelease' child || return $?
    mode="$PE_SELECTION"
    SR_ARGS=("--$mode" --target "$target")
    [[ -z "$flavor" ]] || SR_ARGS+=(--flavor "$flavor")
    while true; do
        IFS= pe_await_input read -r "define?$(jobs_prompt_render 'dart-define，格式KEY=VALUE（一行一个，回车结束；不会写入项目文件）：')" || return 130
        [[ -n "$define" ]] || break
        [[ "$define" =~ '^[A-Za-z_][A-Za-z0-9_]*=' ]] || { pe_log '✖ dart-define需要KEY=VALUE。'; return 2; }
        SR_ARGS+=(--dart-define "$define")
    done
}
# 入口和define文件必须为工程内普通文件，路径/参数都不经过Shell求值。
sr_validate_arguments() {
    local index=0 arg="" value="" target=lib/main.dart candidate="" kind=""
    for (( index=1; index<=${#SR_ARGS}; index++ )); do
        arg="${SR_ARGS[index]}" value="" kind=""
        if [[ "$arg" == --target || "$arg" == -t || "$arg" == --dart-define-from-file || "$arg" == --flavor ]]; then
            (( index++ )); value="${SR_ARGS[index]}"; kind="$arg"
        elif [[ "$arg" == --target=* || "$arg" == --dart-define-from-file=* || "$arg" == --flavor=* ]]; then
            value="${arg#*=}"; kind="${arg%%=*}"
        fi
        [[ "$kind" != --flavor ]] || { [[ "$value" =~ '^[A-Za-z0-9][A-Za-z0-9_.-]*$' ]] || return 2; }
        if [[ "$kind" == --target || "$kind" == -t || "$kind" == --dart-define-from-file ]]; then
            [[ -n "$value" && "$value" != /* ]] || { pe_log '✖ 入口/define文件须位于工程内并使用相对路径。'; return 2; }
            candidate="$SF_PROJECT/$value"
            [[ -f "$candidate" && ! -L "$candidate" && "${candidate:A}" == "$SF_PROJECT/"* ]] || { pe_log '✖ 入口或define文件缺失、越界或为链接。'; return 2; }
            [[ "$kind" != --target && "$kind" != -t ]] || target="$value"
        fi
    done
    candidate="$SF_PROJECT/$target"
    [[ -f "$candidate" && ! -L "$candidate" && "${candidate:A}" == "$SF_PROJECT/"* && "$candidate" == *.dart ]] || { pe_log '✖ 缺少合法Dart入口；请选择正确启动配置。'; return 1; }
}
# 原流旁路仅保留启动协议最小事件，普通超大日志行丢弃于旁路，完整raw日志不截断。
sr_machine_events() {
    /usr/bin/perl -MJSON::PP -e '
        $|=1; my $json=JSON::PP->new->utf8->canonical; my($buffer,$discard)=("",0);
        sub emit_line {
            my($line)=@_; return unless $line =~ /^\s*\[/;
            my $items=eval {$json->decode($line)}; return unless ref($items) eq "ARRAY";
            for my $event (@$items) {
                next unless ref($event) eq "HASH" && ($event->{event}//"") =~ /^app\.(?:start|started)$/;
                my $p=$event->{params}; next unless ref($p) eq "HASH" && defined($p->{appId}) && !ref($p->{appId}) && length($p->{appId}) && $p->{appId} !~ /[\x00-\x1f\x7f]/;
                my %params=(appId=>$p->{appId}); $params{deviceId}=$p->{deviceId} if defined($p->{deviceId}) && !ref($p->{deviceId});
                print $json->encode([{event=>$event->{event},params=>\%params}]),"\n";
            }
        }
        while (sysread(STDIN,my $chunk,65536)) {
            for my $part (split(/(\n)/,$chunk,-1)) {
                if ($part eq "\n") {emit_line($buffer) unless $discard; ($buffer,$discard)=("",0);}
                elsif (!$discard) {$buffer.=$part; if(length($buffer)>1048576) {($buffer,$discard)=("",1);}}
            }
        }
        emit_line($buffer) if length($buffer) && !$discard;
    '
}
# 本机的鸿蒙工具链按工程实际路径隔离；不把 SDK 绝对路径写入共享源码。
sr_harmony_record() {
    local key=""
    key="$(print -rn -- "${1:A}" | /usr/bin/shasum -a 256)" || return 1
    print -r -- "$HOME/Library/Application Support/JobsFlutterTools/HarmonyProjects/${key%% *}.json"
}

# 鸿蒙工具直接报告真实探测结果，项目运行日志只在当前会话保存。
sf_harmony_probe_event() {
    local key="$1" state="$2" detail="${3:-}" title="" help=""
    case "$key" in
        node) title=Node; help='在 DevEco Studio 或 CLT 的 Node 目录运行 node --version，核对所选工具目录。' ;;
        ohpm) title=OHPM; help='在所选 DevEco 工具目录运行 ohpm --version，检查 OHPM 安装。' ;;
        hvigor) title=Hvigor; help='在工程 ohos 目录使用当前 wrapper 执行 --version，核对工具链 JDK 和 Hvigor 配置。' ;;
        hdc) title=HDC; help='在 DevEco Studio 的 SDK Manager 检查 Toolchains，再运行所选 SDK 的 toolchains/hdc -v。' ;;
        *) return 0 ;;
    esac
    if [[ "$state" == attention ]]; then detail="$detail $help"; fi
    sr_event "flutter.harmony.$key" flutter "$title" "$state" "$detail" "${4:-}"
}

sf_harmony_run_diagnostic() {
    local seconds="$1" output="$2" name="${2:t}" result=0 key=""
    shift 2
    case "$name" in
        harmony.harmony-prepare.*-version) key="${${name#harmony.harmony-prepare.}%-version}" ;;
    esac
    sf_harmony_probe_event "$key" running
    SF_COMMAND_DIRECTORY="$PWD" SF_COMMAND_TIMEOUT="$seconds" sf_run_diagnostic "$name" "$@" || result=$?
    if [[ "$output" != "$PE_RUN_DIR/$name.log" && ( "$result" == 0 || -f "$PE_RUN_DIR/$name.log" ) ]]; then
        /bin/cp "$PE_RUN_DIR/$name.log" "$output" || {
            sf_harmony_probe_event "$key" attention "版本探测退出码 $result，无法保存诊断日志 $name.log。"
            return 1
        }
    fi
    if (( result == 0 )); then
        local version=""
        case "$key" in
            node|ohpm|hvigor|hdc)
                version="$(LC_ALL=C /usr/bin/perl -ne 'last if $. > 30; s/\e\[[0-9;]*m//g; if (/^\s*(?:(?:node|ohpm|hvigorw?|hdc)\s*)?(?:(?:version|ver)\s*[:=]?\s*)?v?(\d+(?:\.\d+){1,4}[a-z]?)(?:\s|$)/i) { print $1; last }' "$PE_RUN_DIR/$name.log")" ;;
        esac
        sf_harmony_probe_event "$key" succeeded "" "$version"
    else
        sf_harmony_probe_event "$key" attention "版本探测退出码 $result。日志：$name.log。"
    fi
    return "$result"
}

# 上游在调用版本命令之前也可能因缺少可执行文件而退出，此时不要伪造“进行中”。
sf_harmony_report_missing_tools() {
    local receipt="$JOBS_HARMONY_PREPARE_RUN/toolchain-root" selected="" wrapper=""
    [[ -s "$receipt" && ! -L "$receipt" ]] || return 0
    IFS= read -r selected < "$receipt" || return 0
    [[ -n "$selected" && "$selected" == "${TOOL_HOME:-}" && -n "${OHOS_SDK_HOME:-}" ]] || return 0
    [[ -x "$OHOS_SDK_HOME/toolchains/hdc" ]] || sf_harmony_probe_event hdc attention '所选 OpenHarmony SDK 的 toolchains/hdc 缺失或不可执行。'
    [[ -d "$OHOS_SDK_HOME/ets" && -d "$OHOS_SDK_HOME/native" && -d "$OHOS_SDK_HOME/toolchains" ]] || return 0
    [[ -x "${commands[node]:-}" ]] || sf_harmony_probe_event node attention '所选工具环境中缺少可执行的 node。'
    [[ -x "${commands[ohpm]:-}" ]] || sf_harmony_probe_event ohpm attention '所选工具环境中缺少可执行的 ohpm。'
    wrapper="$PROJECT_PATH/ohos/hvigorw"
    [[ -f "$wrapper" && ! -L "$wrapper" ]] || wrapper="${commands[hvigorw]:-}"
    [[ -f "$wrapper" ]] || sf_harmony_probe_event hvigor attention '工程和所选工具环境都缺少 hvigorw。'
}

# 在已有的 Dart 进程环境内用 Pub 自身的版本规则筛选；同一版本只求解一次。
fh_setup_satisfies() {
    local field="$1" version="$2" scratch="" code=0 key=""
    [[ "$field" != dart ]] || field=sdk
    key="$field:$version"
    if [[ -n "${FH_CHECKED[$key]:-}" ]]; then return "${FH_CHECKED[$key]}"; fi
    scratch="$(/usr/bin/mktemp -d "$FH_RUN/filter.XXXXXX")" || return 66
    fh_run_bounded 30 /usr/bin/ruby -E UTF-8:UTF-8 "$FH_RUN/check.rb" --match "$FH_SEED_DART" \
        "$FH_PROJECT/pubspec.yaml" "$scratch" "$field" "$version" >> "$FH_LOG" 2>&1 || code=$?
    case "$code" in 0|65) FH_CHECKED[$key]="$code" ;; 129|130|131|137|143) ;; *) code=66 ;; esac
    return "$code"
}

# 正式列表只接受发布版本和维护补丁。没有权威配套数据的版本不列入选择。
fh_setup_stable_tag() {
    [[ "$1" =~ '^v?[0-9]+\.[0-9]+\.[0-9]+[-+]ohos([-+][0-9]+\.[0-9]+\.[0-9]+(-[Ss][Pp][0-9]+)?)?$' ]]
}

fh_setup_stable_ceiling() {
    local base='' row='' output="$FH_RUN/official-releases.json"
    local JFS_REGION=unknown
    local -a JFS_MANIFEST_URLS
    (( ${+FLUTTER_STORAGE_BASE_URL} )) || jfs_route_region "$FH_LOG"
    jfs_route_manifest_urls
    for base in "${JFS_MANIFEST_URLS[@]}"; do
        jfs_route_fetch_json "$base" "$output" || continue
        row="$(jfs_route_data stable-git-release "$output" stable 2>>"$FH_LOG")" || continue
        print -r -- "${row%%$'\t'*}"
        return 0
    done
    return 69
}

# 原始端点及 JSON API 均读取同一个提交，禁止以可变分支内容替代发布记录。
fh_setup_gitcode_file() {
    local repository="$1" revision="$2" file="$3" output="$4" url='' i=0
    url="https://raw.gitcode.com/CPF-Flutter/$repository/raw/$revision/$file"
    for (( i=1; i<=${#JFS_PROXY_MODES}; i++ )); do
        if jfs_route_curl "$JFS_PROXY_MODES[i]" "$JFS_PROXY_URLS[i]" --max-filesize 262144 --output "$output" "$url" 2>>"$FH_LOG" &&
           [[ -s "$output" ]] && ! /usr/bin/grep -Eqi '^[[:space:]]*<(!doctype|html)' "$output"; then
            return 0
        fi
    done
    url="https://api.gitcode.com/api/v5/repos/CPF-Flutter/$repository/contents/$file?ref=$revision"
    jfs_route_fetch_json "$url" "$output.api" || return 69
    /usr/bin/ruby -rjson -rbase64 -e '
      j = JSON.parse(File.read(ARGV.fetch(0)))
      abort unless j["type"] == "file" && j["path"] == ARGV.fetch(1) && j["encoding"] == "base64"
      text = Base64.strict_decode64(j.fetch("content").delete("\r\n"))
      abort unless (1..262144).cover?(text.bytesize)
      STDOUT.write(text)
    ' "$output.api" "$file" > "$output" 2>>"$FH_LOG" || return 69
}

fh_setup_cache_dart() {
    local sdk="$1" revision="$2" tag="$3" head='' origin=''
    [[ -d "$sdk/.git" && -f "$sdk/bin/cache/flutter.version.json" ]] || return 1
    head="$("$FH_GIT" -C "$sdk" rev-parse HEAD 2>/dev/null)" || return 1
    origin="$("$FH_GIT" -C "$sdk" config --get remote.origin.url 2>/dev/null)" || return 1
    [[ "$head" == "$revision" && "$origin" == "$FH_REPO" ]] || return 1
    /usr/bin/ruby -rjson -e '
      path, sha, tag = ARGV
      record = JSON.parse(File.read(File.join(path,"bin/cache/flutter.version.json")))
      version = File.read(File.join(path,"bin/cache/dart-sdk/version")).strip
      abort unless record["frameworkRevision"] == sha && record["frameworkVersion"] == tag &&
        record["dartSdkVersion"].to_s.split.first == version && /\A\d+\.\d+\.\d+\z/.match?(version)
      puts version
    ' "$sdk" "$revision" "$tag" 2>/dev/null
}

fh_setup_release_dart() {
    local sha="$1" root='' tag="$2" version='' pin='' deps="$FH_RUN/deps.$1"
    for root in "$FH_CACHE" "$FH_GLOBAL_CACHE"; do
        version="$(fh_setup_cache_dart "$root/versions/custom_jobs_ohos_$sha" "$sha" "$tag")" || continue
        print -r -- "$version"
        return 0
    done
    if ! fh_setup_gitcode_file flutter_flutter "$sha" DEPS_ohos "$deps"; then
        # 旧版 framework 和 engine 分仓，Dart 固定提交记录在配套的鸿蒙引擎。
        local engine=''
        fh_setup_gitcode_file flutter_flutter "$sha" bin/internal/engine.ohos.version "$deps.engine" || return 69
        engine="$(<"$deps.engine")"
        [[ "$engine" =~ '^[a-f0-9]{40}$' ]] || return 69
        fh_setup_gitcode_file flutter_engine "$engine" DEPS_ohos "$deps" || return 69
    fi
    # 读取鸿蒙实际构建的 Dart fork 提交。DEPS 中还包含上游 dart_revision。
    pin="$(/usr/bin/ruby -e '
      matches = File.read(ARGV.first).scan(%r{^[ \t]*["\x27](?:engine/src/flutter|src)/third_party/dart["\x27]:[ \t\r\n]*Var\(["\x27]ohos_git["\x27]\)[ \t]*\+[ \t]*["\x27]/fluttertpc_dart_sdk(?:\.git)?["\x27][ \t]*\+[ \t]*["\x27]@["\x27][ \t]*\+[ \t]*["\x27]([a-f0-9]{40})["\x27]})
      abort unless matches.length == 1
      puts matches.first.first
    ' "$deps")" || return 69
    local metadata="$FH_RUN/dart.$pin"
    if [[ ! -s "$metadata.verified" ]]; then
        fh_setup_gitcode_file fluttertpc_dart_sdk "$pin" tools/VERSION "$metadata" || return 69
        /usr/bin/ruby -e '
          fields = File.read(ARGV.first).scan(/^(CHANNEL|MAJOR|MINOR|PATCH|PRERELEASE|PRERELEASE_PATCH)[ \t]+(\S+)[ \t]*$/)
          h = fields.to_h
          abort unless h.length == fields.length && h["CHANNEL"] == "stable"
          v = %w[MAJOR MINOR PATCH].map { |key| h.fetch(key) }
          abort unless v.all? { |n| /\A(?:0|[1-9]\d*)\z/.match?(n) }
          abort unless %w[PRERELEASE PRERELEASE_PATCH].all? { |k| h[k].nil? || h[k] == "0" }
          puts v.join(".")
        ' "$metadata" > "$metadata.verified" || return 69
    fi
    /bin/cat "$metadata.verified"
}

fh_setup_catalog() {
    local row='' tag='' sha='' rest='' base='' ceiling='' dart='' code=0
    local unknown=0 latest_sha=''
    local -a JFS_PROXY_MODES JFS_PROXY_URLS
    local JFS_MODE='source' JFS_CURL_CONFIG=0
    FH_COMPAT_ROWS=() FH_COMPAT_LABELS=()
    FH_NEWEST_TAG='' FH_NEWEST_DART='' FH_NEWEST_ROW=''
    jfs_route_candidates
    autoload -Uz is-at-least
    for row in "${FH_ROWS[@]}"; do
        tag="${row%%$'\t'*}"; rest="${row#*$'\t'}"; sha="${rest%%$'\t'*}"
        fh_setup_stable_tag "$tag" || continue
        [[ "$sha" =~ '^[0-9a-f]{40}$' ]] || { unknown=1; continue; }
        if [[ -z "$ceiling" ]]; then
            ceiling="$(fh_setup_stable_ceiling)" || { fh_error '无法核实 Flutter 官方 stable 版本，请稍后重查。'; return 69; }
            fh_log "Flutter 官方 stable 上限：$ceiling。"
        fi
        base="${tag#v}"; base="${base%%[-+]ohos*}"
        is-at-least "$base" "$ceiling" || continue
        # 远端 rows 已按版本降序排序；本机独有标签不能代表上游正式发布。
        if [[ -z "$FH_NEWEST_TAG" && "${rest#*$'\t'}" == remote ]]; then
            FH_NEWEST_TAG="$tag"
            FH_NEWEST_ROW="$row"
            latest_sha="$sha"
        fi
        code=0; fh_setup_satisfies flutter "${tag#v}" || code=$?
        (( code != 65 )) || continue
        (( code == 0 )) || return "$code"
        dart="$(fh_setup_release_dart "$sha" "${tag#v}")" || {
            code=$?
            case "$code" in 129|130|131|137|143) return "$code" ;; esac
            unknown=1
            fh_log "跳过 $tag：无法核实此提交配套的 Dart。"
            continue
        }
        [[ "$sha" != "$latest_sha" ]] || FH_NEWEST_DART="$dart"
        code=0; fh_setup_satisfies sdk "$dart" || code=$?
        (( code != 65 )) || continue
        (( code == 0 )) || return "$code"
        FH_COMPAT_ROWS+=("$row")
        FH_COMPAT_LABELS+=("$tag  ·  Dart $dart")
    done
    (( ${#FH_COMPAT_ROWS} )) && return 0
    (( ! unknown && ${FH_SETUP_REMOTE_OK:-0} )) || return 69
    if [[ -n "$latest_sha" && -z "$FH_NEWEST_DART" ]]; then
        # Flutter 已排除这项，查 Dart 只为解释差异，查不到就显示待核实。
        FH_NEWEST_DART="$(fh_setup_release_dart "$latest_sha" "${FH_NEWEST_TAG#v}")" || {
            code=$?
            case "$code" in 129|130|131|137|143) return "$code" ;; esac
            FH_NEWEST_DART=''
        }
    fi
    return 65
}

fh_setup_load_rows() {
    local listing='-' cache="" data="" row="" tag="" code=0
    local -A seen=()
    FH_ROWS=()
    FH_SETUP_REMOTE_OK=0
    fh_log '正在检测鸿蒙发布仓库的网络线路，然后查询版本标签。'
    if JOBS_FLUTTER_ROUTE_MODE=git JOBS_FLUTTER_ROUTE_SOURCE_URL="$FH_REPO" JOBS_FLUTTER_ROUTE_GIT_REF='refs/tags/*' \
        jobs_flutter_sdk_once '鸿蒙正式版本清单' "$FH_LOG" '' '' fh_remote_once; then
        listing="$FH_RUN/tags"
        FH_SETUP_REMOTE_OK=1
    else
        code=$?
        case "$code" in 129|130|131|137|143) return "$code" ;; esac
        fh_log '⚠ 上游标签暂时不可达，继续核对带来源记录的本机版本。'
    fi
    for cache in "$FH_CACHE" "$FH_GLOBAL_CACHE"; do
        data="$(fh_data rows "$listing" "$cache" "$FH_REPO")" || return 69
        for row in "${(@f)data}"; do
            tag="${row%%$'\t'*}"
            [[ -n "$tag" && -z "${seen[$tag]:-}" ]] || continue
            seen[$tag]=1
            FH_ROWS+=("$row")
        done
        listing='-'
    done
    if (( ${#FH_ROWS} == 0 )); then
        (( FH_SETUP_REMOTE_OK )) && return 65
        return 69
    fi
    return 0
}

# FVM 只在影子工程发布绑定。无 FVM 或绑定不可用时，以用户级版本目录保存同一提交。
fh_setup_install_attempt() (
    local root="$1" binding="$2" receipt="$3" tags="$FH_RUN/tags"
    local FH_CACHE="$root" FH_CACHE_LOCK='' FH_PROJECT_LOCK=''
    local FH_RUN="" FH_LOG="" FH_FVM=""
    fh_start || return 1
    trap 'fh_finish $?' EXIT
    trap 'exit 130' INT HUP TERM
    if [[ -s "$tags" ]]; then /bin/cp "$tags" "$FH_RUN/tags" || return 1; fi
    if [[ "$binding" == fvm ]]; then
        FH_FVM="$(whence -p fvm)" || return 1
        fh_run_bounded 25 fh_run "$FH_FVM" --version || return $?
        FH_INITIAL_CONFIG="$(fh_data fingerprint "$FH_PROJECT/.fvmrc")" || return 1
        FH_INITIAL_FVM="$(fh_data fingerprint "$FH_PROJECT/.fvm")" || return 1
        FH_BASELINE="$FH_INITIAL_CONFIG|$FH_INITIAL_FVM"
        fh_lock_project || return 1
    fi
    fh_log "▶ $binding · $FH_TAG · $root/versions/$FH_VERSION"
    # 每次安装尝试会重新选择制品或 Git 路线；保留可取消的 SDK 获取。
    local -x JOBS_FLUTTER_ROUTE_ONCE=1
    # 独立安装先登记 SDK 来源，再以实测版本复检工程，只有通过才可绑定。
    if [[ "${FH_RECOMMENDED:-0}" == 1 ]]; then
        local FH_PREPARE_FOR_RUN=0
    fi
    fh_sdk || return $?
    if [[ -n "$FH_EXPECTED_DART" || "${FH_RECOMMENDED:-0}" == 1 ]]; then
        local measured=""
        measured="$(fh_setup_cache_dart "$root/versions/$FH_VERSION" "$FH_COMMIT" "${FH_TAG#v}")" || return 66
        [[ -z "$FH_EXPECTED_DART" || "$measured" == "$FH_EXPECTED_DART" ]] || { fh_error "安装实测 Dart $measured 与选择清单 $FH_EXPECTED_DART 不一致。"; return 66; }
    fi
    if [[ "${FH_RECOMMENDED:-0}" == 1 ]]; then
        local check=0
        fh_log '➤ 正在用已安装的鸿蒙 SDK 复检工程要求。'
        fh_verify_project_constraints "$root/versions/$FH_VERSION" > "$FH_RUN/recheck.log" 2>&1 || check=$?
        if (( check != 0 && check != 65 )); then
            /bin/cat "$FH_RUN/recheck.log" >&2
        fi
        if (( check == 65 )); then
            ( setopt NO_CLOBBER; umask 077; print -r -- "$measured" > "$receipt.ready" ) || return 66
        fi
        (( check == 0 )) || return "$check"
    fi
    if [[ "$binding" == fvm ]]; then fh_bind || return $?; fi
    print -r -- "$root/versions/$FH_VERSION" > "$receipt"
)

fh_setup_install() {
    local row="$1" receipt="$2" code=0
    IFS=$'\t' read -r FH_TAG FH_COMMIT FH_MODE <<< "$row"
    FH_VERSION="custom_jobs_ohos_$FH_COMMIT"
    fh_setup_install_attempt "$FH_CACHE" fvm "$receipt" && return 0
    code=$?
    case "$code" in 65|66|129|130|131|137|143) return "$code" ;; esac
    fh_log '➤ FVM 路径不可用，改用当前用户的全局鸿蒙 SDK 目录。'
    fh_setup_install_attempt "$FH_GLOBAL_CACHE" global "$receipt"
}

sf_harmony_setup_manager() (
    # 在隔离子 shell 复用随包管理器的 Git 来源核对、镜像选路及事务发布。
    local manager="$1" previous="$2" receipt="$3" seed="$4"
    source "$manager" || return $?
    fh_parse --project "$PROJECT_PATH" --prepare-for-run || return $?
    fh_start || return $?
    fh_validate || return 1
    local FH_GLOBAL_CACHE="${JOBS_HARMONY_GLOBAL_CACHE:-$HOME/Library/Application Support/JobsFlutterTools/HarmonySDK}"
    local FH_EXPECTED_DART="" FH_SEED_DART="" row="" candidate="" id=flutter.harmony.compatibility detail="" code=0 index=0
    local -a FH_COMPAT_ROWS FH_COMPAT_LABELS
    local -A FH_CHECKED
    local FH_SETUP_REMOTE_OK=0
    FH_GIT="$(whence -p git)" || return 69
    [[ "$FH_CACHE" == /* && "$FH_GLOBAL_CACHE" == /* ]] || return 1
    detail='当前 Flutter SDK 缺少鸿蒙 HAP 构建能力。'
    if (( previous == 65 )); then
        detail='当前鸿蒙 SDK 不满足工程的 Flutter 或 Dart 约束。'
        if [[ -s "${JOBS_HARMONY_CONSTRAINT_REPORT:-}" ]]; then detail="$(<"$JOBS_HARMONY_CONSTRAINT_REPORT")"; fi
    fi
    sr_event "$id" flutter '选择兼容 SDK' attention "$detail"
    fh_log "✖ $detail"
    local query_prompt='按回车查询推荐的鸿蒙正式版；其它输入取消：'
    if [[ -t 0 && -t 2 ]] && jobs_prompt_color_ready; then
        query_prompt=$'\033[1;32m'"$query_prompt"$'\033[0m'
    fi
    if ! pe_await_input fh_read "$query_prompt" || [[ -n "$REPLY" ]]; then
        sr_event "$id" flutter '兼容版本查询' attention '已取消选择鸿蒙 SDK。'
        return 130
    fi
    for candidate in "${seed:A:h:h}/bin/cache/dart-sdk/bin/dart" \
        "$FH_CACHE"/versions/custom_jobs_ohos_*/bin/cache/dart-sdk/bin/dart(N) \
        "$FH_GLOBAL_CACHE"/versions/custom_jobs_ohos_*/bin/cache/dart-sdk/bin/dart(N) "${commands[dart]:-}"; do
        [[ -x "$candidate" && -f "$candidate" ]] || continue
        FH_SEED_DART="$candidate"
        break
    done
    fh_write_project_constraint_validator "$FH_RUN/check.rb" || return 66
    local requirements="" FH_NEWEST_TAG="" FH_NEWEST_DART="" FH_NEWEST_ROW=""
    local FH_RECOMMENDED=0 recommendation='' install_title='安装兼容 SDK'
    requirements="$(/usr/bin/ruby -E UTF-8:UTF-8 "$FH_RUN/check.rb" --requirements "$FH_PROJECT/pubspec.yaml")" || return 66
    requirements+=$'\n来源：工程根目录 pubspec.yaml，Flutter 取自 environment.flutter，Dart 取自 environment.sdk。'
    while true; do
        code=0
        FH_NEWEST_TAG='' FH_NEWEST_DART='' FH_NEWEST_ROW=''
        sr_event "$id" flutter '兼容版本查询' running
        fh_setup_load_rows && fh_setup_catalog || code=$?
        (( code == 65 )) || break
        detail="$requirements"$'\n'
        if [[ -n "$FH_NEWEST_TAG" ]]; then
            detail+="最新鸿蒙正式版：Flutter $FH_NEWEST_TAG · Dart ${FH_NEWEST_DART:-待核实}"
            detail+=$'\n'"暂无匹配的鸿蒙正式版。可单独安装 SDK 并复检，若版本仍不匹配，将保留主线绑定并跳过鸿蒙构建。"
        else
            detail+='官方 stable 上界内没有可核对的鸿蒙正式发布标签。'
        fi
        fh_log "$detail"
        [[ -t 0 && -t 2 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]] || break
        local JOBS_FZF_INITIAL_QUERY=''
        if [[ -z "$FH_NEWEST_ROW" ]]; then
            sr_event "$id" flutter '暂无兼容正式版' attention "$detail"
            pe_await_input jobs_fzf_pick '暂无正式标签' force-root '重新查询正式版' || { code=$?; break; }
            continue
        fi
        sr_event "$id" flutter '无匹配时的操作' attention "$detail"
        recommendation="推荐安装 · $FH_NEWEST_TAG · Dart ${FH_NEWEST_DART:-安装后核验}（仅安装 SDK 并复检，工程待适配）"
        pe_await_input jobs_fzf_pick '鸿蒙最高正式版' force-root "$recommendation" '重新查询正式版' || { code=$?; break; }
        case "$JOBS_FZF_SELECTED" in
            "$recommendation")
                FH_RECOMMENDED=1
                FH_EXPECTED_DART="$FH_NEWEST_DART"
                row="$FH_NEWEST_ROW"
                install_title='安装推荐 SDK'
                code=0
                break ;;
            '重新查询正式版') continue ;;
            *) code=1; break ;;
        esac
    done
    if (( code != 0 )); then
        local result_title='兼容版本查询'
        case "$code" in
            65) result_title='暂无兼容正式版' ;;
            69) detail='未能取得完整的鸿蒙标签或 Dart／Flutter 发布资料，暂时无法列全兼容版本。' ;;
            129|130|131|137|143) detail='已取消查询鸿蒙 SDK。' ;;
            *) detail='工程版本或正式 SDK 资料无法可靠核验，请查看日志。' ;;
        esac
        # 仅向本轮私有回执追加最新对照，保留对原候选的实际诊断。
        if (( code == 65 )) && [[ -n "${JOBS_HARMONY_CONSTRAINT_REPORT:-}" ]]; then
            /usr/bin/ruby -e '
                file = File.open(ARGV[0], File::RDWR | File::NOFOLLOW | File::NONBLOCK)
                stat = file.stat
                exit 1 unless stat.file? && stat.uid == Process.uid && stat.nlink == 1 && (stat.mode & 0777) == 0600
                previous = file.read
                if previous.empty? || (previous.start_with?("候选鸿蒙 SDK 不满足当前工程约束") && !previous.include?(ARGV[1]))
                    file.puts unless previous.empty? || previous.end_with?("\n")
                    file.puts(ARGV[1])
                end
                file.close
            ' "$JOBS_HARMONY_CONSTRAINT_REPORT" "$detail" || return 66
        fi
        (( code == 65 )) || fh_log "$detail"
        sr_event "$id" flutter "$result_title" attention "$detail"
        return "$code"
    fi
    if (( ! FH_RECOMMENDED )); then
        sr_event "$id" flutter '选择安装版本' attention '在终端选择兼容的鸿蒙正式版，按回车安装。'
        pe_await_input jobs_fzf_menu '选择兼容的鸿蒙 SDK（首项推荐，回车安装）' root "${FH_COMPAT_LABELS[@]}" || {
            code=$?
            sr_event "$id" flutter '兼容版本查询' attention '版本选择已结束，未安装 SDK。'
            return "$code"
        }
        index=${FH_COMPAT_LABELS[(Ie)$JOBS_FZF_SELECTED]}
        (( index > 0 && index <= ${#FH_COMPAT_ROWS} )) || return 66
        row="${FH_COMPAT_ROWS[index]}"
        FH_EXPECTED_DART="${JOBS_FZF_SELECTED##* }"
    fi
    sr_event "$id" flutter "$install_title" running "${row%%$'\t'*}"
    code=0
    [[ ! -e "$receipt.ready" && ! -L "$receipt.ready" ]] || return 66
    fh_setup_install "$row" "$receipt" || code=$?
    if (( FH_RECOMMENDED && code == 65 )) && [[ -f "$receipt.ready" && ! -L "$receipt.ready" && -s "$receipt.ready" ]]; then
        local verified_dart="$(<"$receipt.ready")"
        [[ "$verified_dart" =~ '^[0-9]+\.[0-9]+\.[0-9]+$' ]] || return 66
        detail="鸿蒙 SDK 已就绪 · Flutter $FH_NEWEST_TAG · Dart $verified_dart"$'\n'"$requirements"
        detail+=$'\n'"工程待适配。已保留主线绑定和版本要求，跳过鸿蒙构建。待发布兼容的鸿蒙正式版后，请重新配置 HarmonyOS。"
        fh_log "$detail"
        if [[ -n "${JOBS_HARMONY_CONSTRAINT_REPORT:-}" ]]; then
            ( setopt NO_CLOBBER; umask 077; print -r -- "$detail" > "$JOBS_HARMONY_CONSTRAINT_REPORT.ready" ) || return 66
        fi
        sr_event "$id" flutter '鸿蒙 SDK 已就绪' attention "$detail"
        return 65
    fi
    if (( code != 0 )); then
        detail="所选 SDK 安装或复验失败（退出码 $code），详见终端。"
        if (( code == 65 )) && [[ -s "${JOBS_HARMONY_CONSTRAINT_REPORT:-}" ]]; then detail="$(<"$JOBS_HARMONY_CONSTRAINT_REPORT")"; fi
        sr_event "$id" flutter "$install_title" failed "$detail"
        return "$code"
    fi
    sr_event "$id" flutter "$install_title" succeeded '所选版本已安装并通过工程约束检查，继续复检鸿蒙环境。'
)

sf_harmony_resolve_setup_sdk() {
    local receipt="$JOBS_HARMONY_PREPARE_RUN/selected-flutter-sdk" selected=""
    sf_harmony_setup_manager "$1" "$2" "$receipt" "$FLUTTER_BIN" || return $?
    [[ -f "$receipt" && ! -L "$receipt" ]] && IFS= read -r selected < "$receipt" || return 1
    [[ "$selected" == /* && -x "$selected/bin/flutter" ]] || return 1
    FLUTTER_BIN="$selected/bin/flutter"
}

# 在私有工程内执行已有的 SDK 约束核验及 FVM 绑定事务；只把新 ohos/ 发布到所选工程。
sf_prepare_harmony_tools() (
    local record="$1" module="$PE_TOOLS_DIR/【MacOS】Flutter运行前体检.zsh/【MacOS】鸿蒙运行环境准备.zsh/【MacOS】鸿蒙运行环境准备.zsh"
    local PROJECT_PATH="$SF_PROJECT" FLUTTER_BIN="$SF_FLUTTER" LOG_FILE="$PE_RUN_DIR/harmony"
    local previous="" selected="" next="" old_stamp=""
    [[ -s "$module" && ! -L "$module" && ! -L "$record" && ! -L "${record:h}" ]] || return 1
    old_stamp="$(sf_file_stamp "$record")" || return 1
    source "$module" || return $?
    log() { pe_log "$@"; }
    run_bounded() { sf_harmony_run_diagnostic "$@"; }
    if [[ -f "$record" ]]; then
        [[ "$(/usr/bin/plutil -extract Project raw -o - "$record")" == "$SF_PROJECT" ]] || return 1
        previous="$(/usr/bin/plutil -extract FlutterSdk raw -o - "$record")" || return 1
        [[ ! -x "$previous/bin/flutter" ]] || FLUTTER_BIN="$previous/bin/flutter"
        selected="$(/usr/bin/plutil -extract ToolHome raw -o - "$record")" || return 1
        if [[ "${2:-}" != --recorded-doctor && -z "${DEVECO_STUDIO_HOME:-}${TOOL_HOME:-}" && -d "$selected" ]]; then
            export TOOL_HOME="$selected"
        fi
    fi
    cd -- "$SF_PROJECT" || return 1
    jobs_hpr_backup_project || return $?
    PROJECT_PATH="$JOBS_HARMONY_PREPARE_RUN/sdk-project"
    /bin/mkdir -p "$PROJECT_PATH/lib" && /bin/cp "$SF_PROJECT/pubspec.yaml" "$PROJECT_PATH/pubspec.yaml" || return 1
    pe_log '➤ 鸿蒙 SDK 依据本项目 pubspec 约束单独准备。缺少 ohos/ 时只添加该平台目录，已有内容保留。'
    [[ -x "$FLUTTER_BIN" ]] || local JOBS_HARMONY_PREPARE_FORCE_PRIVATE=1
    local SF_HARMONY_SETUP_RECOVERY=1
    jobs_hpr_prepare_sdk || return $?
    PROJECT_PATH="$SF_PROJECT"
    export PATH="${FLUTTER_BIN:A:h}:$PATH"
    jobs_hpr_prepare_platform || return $?
    local tool_status=0
    jobs_hpr_prepare_tools || tool_status=$?
    if (( tool_status != 0 )); then
        case "$tool_status" in
            10|20|129|130|131|137|143) ;;
            *) sf_harmony_report_missing_tools ;;
        esac
        return "$tool_status"
    fi
    jobs_hpr_command_in_ohos hvigor-version 60 /bin/sh "$JOBS_HARMONY_PREPARE_HVIGOR" --version || return $?
    /bin/mkdir -p "${record:h}" || return 1
    next="$(/usr/bin/mktemp "${record:h}/.harmony.XXXXXX")" || return 1
    trap '[[ ! -f "$next" ]] || /bin/rm -f -- "$next"' EXIT
    /usr/bin/perl -MJSON::PP -e 'my @keys=qw(Project FlutterSdk ToolHome DevEcoSdkHome OhosSdkHome JavaHome); my %r; @r{@keys}=@ARGV; print JSON::PP->new->pretty->encode(\%r)' \
        "$SF_PROJECT" "${FLUTTER_BIN:A:h:h}" "$TOOL_HOME" "$DEVECO_SDK_HOME" "$OHOS_SDK_HOME" "$JAVA_HOME" > "$next" || return 1
    [[ "$(sf_file_stamp "$record")" == "$old_stamp" ]] || { pe_log '✖ 鸿蒙工具链记录已被另一流程更新，请重试。'; return 1; }
    /bin/mv -f -- "$next" "$record"
)

sf_prepare_harmony() {
    local record="" directory=""
    record="$(sr_harmony_record "$SF_PROJECT")" || return 1
    sf_prepare_harmony_tools "$record" || return $?
    SF_FLUTTER_ROOT="$(/usr/bin/plutil -extract FlutterSdk raw -o - "$record")" || return 1
    SF_FLUTTER="$SF_FLUTTER_ROOT/bin/flutter"
    TOOL_HOME="$(/usr/bin/plutil -extract ToolHome raw -o - "$record")" || return 1
    DEVECO_SDK_HOME="$(/usr/bin/plutil -extract DevEcoSdkHome raw -o - "$record")" || return 1
    OHOS_SDK_HOME="$(/usr/bin/plutil -extract OhosSdkHome raw -o - "$record")" || return 1
    SF_JAVA_HOME="$(/usr/bin/plutil -extract JavaHome raw -o - "$record")" || return 1
    export TOOL_HOME DEVECO_SDK_HOME OHOS_SDK_HOME DEVECO_STUDIO_HOME="$TOOL_HOME" JAVA_HOME="$SF_JAVA_HOME"
    for directory in "$TOOL_HOME/node/bin" "$TOOL_HOME/node" "$TOOL_HOME/tools/node/bin" "$TOOL_HOME/tools/node" \
            "$TOOL_HOME/tool/node/bin" "$TOOL_HOME/ohpm/bin" "$TOOL_HOME/tools/ohpm/bin" "$TOOL_HOME/hvigor/bin" \
            "$TOOL_HOME/tools/hvigor/bin" "$OHOS_SDK_HOME/toolchains"; do
        [[ ! -d "$directory" ]] || PATH="$directory:$PATH"
    done
    export JOBS_HARMONY_TOOLCHAIN_RECORD="$record" PATH="$SF_FLUTTER_ROOT/bin:$JAVA_HOME/bin:$PATH"
    sf_probe_flutter "$SF_FLUTTER" || return $?
    pe_log "✔ 鸿蒙 SDK、DevEco/CLT、JDK、Node、OHPM、Hvigor、HDC 和工具链回执已就绪：$record"
}

sf_verify_harmony_plugins() {
    local verifier="$(jobs_layout_file "$PE_TOOLS_DIR/【MacOS】Flutter运行前体检.zsh/Flutter运行前体检.jxa")"
    SF_COMMAND_TIMEOUT=60 sf_run_diagnostic harmony-plugins /usr/bin/osascript -l JavaScript "$verifier" ohos "$SF_PROJECT" "$SF_FLUTTER_ROOT" || {
        pe_log '✖ 鸿蒙工具链配置已保留。工程插件适配未通过，请查看上方插件和联邦实现清单。'
        return 1
    }
}

# 在子进程复用只读体检，避免覆盖配置流程原有的日志与诊断函数。
sr_run_preflight() (
    local module="$PE_TOOLS_DIR/【MacOS】Flutter运行前体检.zsh/【MacOS】Flutter运行前体检.zsh"
    [[ -f "$module" && ! -L "$module" ]] || { pe_log '✖ 缺少运行前环境体检模块，请更新完整工具包。'; return 1; }
    PROJECT_PATH="$SF_PROJECT"
    FLUTTER_BIN="$SF_FLUTTER"
    LOG_FILE="$PE_RUN_DIR/run"
    if [[ -n "$SF_JAVA_HOME" ]]; then
        export JAVA_HOME="$SF_JAVA_HOME" PATH="$SF_JAVA_HOME/bin:$PATH"
    fi
    log() {
        pe_log "$@"
    }
    run_bounded() {
        local seconds="$1" output="$2" name="run-preflight-${2:t}" result=0
        shift 2
        : > "$output" || return 1
        SF_COMMAND_TIMEOUT="$seconds" sf_run_diagnostic "$name" "$@" || result=$?
        if [[ -f "$PE_RUN_DIR/$name.log" ]]; then
            /bin/cp "$PE_RUN_DIR/$name.log" "$output" || return 1
        fi
        return "$result"
    }
    source "$module" || return $?
    (( ${+functions[jobs_flutter_preflight_overview]} && ${+functions[jobs_flutter_preflight_require]} )) || {
        pe_log '✖ 运行前环境体检模块不完整，已停止。'
        return 1
    }
    jobs_flutter_preflight_overview || return $?
    jobs_flutter_preflight_require "$SR_TARGET" "$SR_DEVICE"
)

# 真正运行Flutter并等待app.started，收到后发送detach使应用保留在设备上。
sr_verify_run() {
    local answer="" pid=0 timer=0 result=0 app="" seconds="${JOBS_FLUTTER_RUN_TIMEOUT:-1800}" fifo="$PE_RUN_DIR/flutter-run.fifo" tick=0
    [[ "$seconds" == <-> && "$seconds" -ge 30 && "$seconds" -le 7200 ]] || return 2
    pe_log "➤ 即将使用选定SDK在设备${SR_DEVICE}执行Flutter run；会构建、签名及安装到该设备，成功启动后detach保留App运行。"
    pe_log '➤ 真机安装可能覆盖相同包名已有App；不自动修改Team/Bundle ID，不绕过设备资格、描述文件或供应商架构限制。'
    IFS= pe_await_input read -r "answer?$(jobs_prompt_render '按回车开始实际启动验证；其它输入取消：')" || return 130
    [[ -z "$answer" ]] || return 130
    sr_validate_arguments || return $?
    pe_validate_project "$SF_PROJECT" || { pe_log '✖ 等待期间项目身份发生变化，未启动。'; return 1; }
    sr_event readiness.preflight readiness '运行前环境健康体检' running "目标：$SR_TARGET"
    sr_run_preflight || {
        result=$?
        sr_event readiness.preflight readiness '运行前环境健康体检' failed "环境检查未通过（$result），未构建或启动App"
        return "$result"
    }
    sr_event readiness.preflight readiness '运行前环境健康体检' succeeded "本次 $SR_TARGET 平台检查通过"
    sr_event readiness.run readiness '实际构建、安装与启动' running "设备：$SR_DEVICE"
    /usr/bin/mkfifo "$fifo" || return 1
    exec {SR_CONTROL_FD}<>"$fifo" || return 1
    (
        cd -- "$SF_PROJECT" || exit 1
        if [[ -n "$SF_JAVA_HOME" ]]; then
            export JAVA_HOME="$SF_JAVA_HOME" PATH="$SF_JAVA_HOME/bin:$PATH"
            export GRADLE_OPTS="${GRADLE_OPTS:+$GRADLE_OPTS }-Dorg.gradle.java.home=\"$SF_JAVA_HOME\""
        fi
        "$SF_FLUTTER" run --machine -d "$SR_DEVICE" "${SR_ARGS[@]}" < "$fifo" 2>&1 | /usr/bin/tee "$PE_RUN_DIR/flutter-run.log" >(pe_filter_log >> "$PE_LOG_FILE") >(sr_machine_events > "$PE_RUN_DIR/flutter-run.events.jsonl")
        exit ${pipestatus[1]}
    ) &
    pid=$!
    (
        trap 'exit 0' TERM INT HUP
        /bin/sleep "$seconds" || exit 0
        print timeout > "$PE_RUN_DIR/flutter-run.timeout"
        dg_stop_timed_out_tree "$pid"
    ) &
    timer=$!
    trap 'dg_stop_timed_out_tree "$pid"; dg_terminate_tree "$timer"; exec {SR_CONTROL_FD}>&-; exit 130' INT TERM HUP
    while /bin/kill -0 "$pid" 2>/dev/null; do
        if /usr/bin/grep -q 'app.started' "$PE_RUN_DIR/flutter-run.events.jsonl" 2>/dev/null; then
            app="$(/usr/bin/osascript -l JavaScript "$(jobs_layout_file "$PE_TOOLS_DIR/SetupFlutterRun.jxa")" started "$PE_RUN_DIR/flutter-run.events.jsonl" "$SR_DEVICE" 2>/dev/null)"
            if [[ -n "$app" ]]; then
                /usr/bin/osascript -l JavaScript "$(jobs_layout_file "$PE_TOOLS_DIR/SetupFlutterRun.jxa")" detach "$app" >&$SR_CONTROL_FD || break
                SR_STARTED=1
                break
            fi
        fi
        /bin/sleep 1
    done
    if (( SR_STARTED )); then
        for tick in {1..20}; do /bin/kill -0 "$pid" 2>/dev/null || break; /bin/sleep 0.25; done
        if /bin/kill -0 "$pid" 2>/dev/null; then pe_log '⚠ App已启动但Flutter控制进程未及时detach，停止本次控制子树。'; dg_stop_timed_out_tree "$pid"; fi
    fi
    wait "$pid" || result=$?
    dg_terminate_tree "$timer"
    wait "$timer" 2>/dev/null || true
    exec {SR_CONTROL_FD}>&-
    trap - INT TERM HUP
    [[ ! -f "$PE_RUN_DIR/flutter-run.timeout" ]] || { sr_event readiness.run readiness '实际构建、安装与启动' failed '运行验证超时，保留日志'; return 124; }
    if (( ! SR_STARTED || result != 0 )); then
        sr_event readiness.run readiness '实际构建、安装与启动' attention '构建/签名/安装/启动未全部通过，请按原始日志处理；不宣称可运行'
        pe_log "✖ 实际运行验证未通过（$result）；日志：$PE_RUN_DIR/flutter-run.log。请核对签名、设备授权、flavor、原生SDK切片和业务依赖。"
        (( result != 0 )) && return "$result"
        return 3
    fi
    sr_event readiness.run readiness '实际构建、安装与启动' succeeded '已收到Flutter app.started，并正常detach；设备App保留运行'
    if [[ "$SR_TARGET" == ios || "$SR_TARGET" == macos ]]; then sr_event "platforms.$SR_TARGET.signing" "platforms.$SR_TARGET" '签名与平台约束' succeeded '所选设备本次构建/安装已通过，未更改项目签名策略'; fi
    sr_event readiness '' '运行验证' succeeded '实际构建安装启动通过，业务功能需本人验收'
    pe_log "✔ 实际启动验证通过：设备$SR_DEVICE；已收到app.started并detach，App保留运行；业务功能仍需本人验收。"
}
# 运行验证为明确选择，准备完成不自动冒充启动通过。
sr_offer_run() {
    local result=0
    while true; do
        result=0
        pe_select '收尾方式' $'run\t选择设备，实际安装并启动验证（推荐）\nprepare\t仅保留依赖和构建准备结果，不安装/启动App' || result=$?
        (( result == 0 )) || return "$result"
        if [[ "$PE_SELECTION" == prepare ]]; then SR_PREPARED_ONLY=1; sr_event readiness.run readiness '实际构建、安装与启动' attention '用户选择仅准备，尚未实际运行'; sr_event readiness '' '运行验证' attention '仅准备环境，尚未实际运行'; return 3; fi
        result=0; sr_choose_device || result=$?
        if (( result == 10 )); then continue; fi
        (( result == 0 )) || return "$result"
        result=0
        if (( ${#SR_ARGS} )); then sr_validate_arguments || result=$?;
        else sr_choose_configuration || result=$?; fi
        if (( result == 10 )); then continue; fi
        (( result == 0 )) || return "$result"
        sr_verify_run
        return $?
    done
}

# 体检已取得修复授权。只在原工程的独立鸿蒙记录上复用准备流程。
sr_repair_recorded_harmony() {
    local project="$1" record="$2" tools expected selected sdk jdk
    tools="$(jobs_layout_directory "${(%):-%x}")"
    source "$(jobs_layout_file "$tools/ProjectEnvironment.zsh")" || return $?
    source "$(jobs_layout_file "$tools/SetupFlutterProject.zsh")" || return $?
    source "$(jobs_layout_file "$tools/DownloadProjectGradle.zsh")" || return $?
    pe_validate_project "$project" || return 2
    SF_PROJECT="$PE_PROJECT"
    expected="$(sr_harmony_record "$SF_PROJECT")" || return 1
    [[ "$record" == "$expected" && -f "$record" && ! -L "$record" && ! -L "${record:h}" ]] || {
        print -u2 -r -- '✖ 请使用此工程已保存的独立鸿蒙工具链记录。'
        return 2
    }
    [[ "$(/usr/bin/plutil -extract Project raw -o - "$record")" == "$SF_PROJECT" ]] || return 2
    sdk="$(/usr/bin/plutil -extract FlutterSdk raw -o - "$record")" || return 2
    selected="$(/usr/bin/plutil -extract ToolHome raw -o - "$record")" || return 2
    jdk="$(/usr/bin/plutil -extract JavaHome raw -o - "$record")" || return 2
    [[ "$sdk" == /* && "$selected" == /* && "$jdk" == /* ]] || return 2
    SF_FLUTTER="$sdk/bin/flutter"
    # 失效的旧工具目录交给获取器重选；不让启动终端中的其它工程配置覆盖本记录。
    unset TOOL_HOME DEVECO_STUDIO_HOME DEVECO_SDK_HOME OHOS_SDK_HOME JAVA_HOME
    local dev_sdk ohos_sdk
    dev_sdk="$(/usr/bin/plutil -extract DevEcoSdkHome raw -o - "$record")" || return 2
    ohos_sdk="$(/usr/bin/plutil -extract OhosSdkHome raw -o - "$record")" || return 2
    [[ "$dev_sdk" == /* && "$ohos_sdk" == /* ]] || return 2
    if [[ -d "$selected" && -d "$dev_sdk" && -d "$ohos_sdk/ets" &&
          -d "$ohos_sdk/native" && -x "$ohos_sdk/toolchains/hdc" ]]; then
        export TOOL_HOME="$selected" DEVECO_STUDIO_HOME="$selected"
        export DEVECO_SDK_HOME="$dev_sdk" OHOS_SDK_HOME="$ohos_sdk"
    fi
    [[ ! -x "$jdk/bin/java" ]] || export JAVA_HOME="$jdk"
    pe_initialize_runtime || return $?
    sf_prepare_harmony_tools "$record" --recorded-doctor
}

if [[ "$ZSH_EVAL_CONTEXT" == toplevel && "${1:-}" == --doctor-repair-recorded-harmony ]]; then
    [[ $# == 3 ]] || exit 2
    sr_repair_recorded_harmony "$2" "$3"
fi
