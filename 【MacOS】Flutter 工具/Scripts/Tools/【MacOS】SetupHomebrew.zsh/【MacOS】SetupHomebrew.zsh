#!/bin/zsh
# 脚本自述：
# - 配置流程与平台体检复用：复用 CocoaPods 独立脚本的 Homebrew 检测、系统/用户安装及复检流程。
# - 缺失时由本人选择安装路径：精确YES为系统目录，其它输入为用户目录；不写任何Shell启动文件。
# - CLT或Apple许可由本人处理；安装失败不自动改用另一位置，不继续下游。

# JOBS_INPUT_CHOICE_STYLE_BEGIN
# 只展示提示选项；不读取答案、不改变默认值、返回码或业务环境。
# JOBS_SOURCE_LAYOUT_V1：源码同名包装与发布旧平铺目录分别解析，不改变运行时资源名。
# 保留实际文件路径；只有源码同名包装才向上还原原资源目录。
# >>> Jobs Homebrew regional downloads >>>
# 仅在已决定下载时查出口。响应只取地区码，不记录 IP。
jobs_brew_region() {
  local region="" trace=""
  trace="$(/usr/bin/curl -q -fsS --proto '=https' --connect-timeout 2 --max-time 3 --max-filesize 4096 \
    https://www.cloudflare.com/cdn-cgi/trace 2>/dev/null)" || trace=""
  region="$(printf '%s\n' "$trace" | LC_ALL=C /usr/bin/awk '/^loc=/{n++; if ($0 ~ /^loc=[A-Z][A-Z]$/) code=substr($0,5)} END{if (n==1) print code}')"
  case "$region" in XX|T1|'') printf '%s\n' unknown ;; *) printf '%s\n' "$region" ;; esac
}

# 保留用户环境和 brew.env 中的源、认证、代理与空值，不转发凭据。
jobs_brew_pinned() {
  local prefix="$1" cfg base="${XDG_CONFIG_HOME:-${HOMEBREW_XDG_CONFIG_HOME:-}}"
  local keys='HOMEBREW_(API_DOMAIN|BOTTLE_DOMAIN|ARTIFACT_DOMAIN(_NO_FALLBACK)?|BREW_GIT_REMOTE|CORE_GIT_REMOTE|NO_INSTALL_FROM_API|CURLRC|CURL_PATH|CURL_SPEED_(TIME|LIMIT)|DOCKER_REGISTRY_(BASIC_AUTH_)?TOKEN|GITHUB_PACKAGES_AUTH)'
  [ -z "${HOMEBREW_API_DOMAIN+x}\
${HOMEBREW_BOTTLE_DOMAIN+x}\
${HOMEBREW_ARTIFACT_DOMAIN+x}\
${HOMEBREW_ARTIFACT_DOMAIN_NO_FALLBACK+x}\
${HOMEBREW_CURLRC+x}\
${HOMEBREW_CURL_PATH+x}\
${HOMEBREW_DOCKER_REGISTRY_TOKEN+x}\
${HOMEBREW_DOCKER_REGISTRY_BASIC_AUTH_TOKEN+x}\
${HOMEBREW_GITHUB_PACKAGES_AUTH+x}\
${HOMEBREW_BREW_GIT_REMOTE+x}\
${HOMEBREW_CORE_GIT_REMOTE+x}\
${HOMEBREW_NO_INSTALL_FROM_API+x}\
${HOMEBREW_CURL_SPEED_TIME+x}\
${HOMEBREW_CURL_SPEED_LIMIT+x}" ] || return 0
  if [ -n "$base" ]; then base="$base/homebrew"; else base="$HOME/.homebrew"; fi
  for cfg in /etc/homebrew/brew.env "$prefix/etc/homebrew/brew.env" "$base/brew.env"; do
    [ -e "$cfg" ] || continue
    [ -r "$cfg" ] || return 0
    /usr/bin/grep -Eiq "^[[:space:]]*(export[[:space:]]+)?($keys|(http|https|all|no)_proxy)[[:space:]]*(=|$)" "$cfg" && return 0
  done
  return 1
}

# 只采信完整的首段与文件类型。探测样本不写入 Homebrew 缓存。
jobs_brew_sample() {
  local url="$1" family="$2" sample="$3" stats magic
  shift 3
  case "$url" in
    https://ghcr.io/v2/homebrew/core/*) set -- -H 'Authorization: Bearer QQ==' ;;
    *) set -- ;;
  esac
  stats="$(/usr/bin/curl -q -fsSL --proto '=https' --proto-redir '=https' "--$family" "$@" \
    --connect-timeout 2 --max-time 4 --range 0-65535 --max-filesize 65536 \
    -D "$sample.headers" -o "$sample" -w '%{http_code} %{size_download} %{speed_download}' "$url" 2>/dev/null)" || return 1
  case "$stats" in '206 65536 '*) ;; *) return 1 ;; esac
  LC_ALL=C /usr/bin/grep -Eiq '^content-range:[[:space:]]*bytes 0-65535/[0-9]+[[:space:]]*$' "$sample.headers" || return 1
  magic="$(/usr/bin/od -An -tx1 -N2 "$sample" | /usr/bin/tr -d '[:space:]')"
  case "$url/$magic" in *.json/7b*|*.json/5b*|*.tar.gz/1f8b|*/blobs/sha256:*/1f8b) ;; *) return 1 ;; esac
  stats="${stats##* }"
  printf '%s\n' "${stats%%.*}"
}

# 从当前 brew 解析的实际包名和摘要构造等价探测。未识别时仅验证 API。
jobs_brew_object() {
  local binary="$1" action="$2" item="" filename="" tag="" blob="" cached
  local cache="${HOMEBREW_CACHE:-$HOME/Library/Caches/Homebrew}"
  shift 2
  for cached in "$cache"/api/internal/packages.*.jws.json; do
    [ -f "$cached" ] || continue
    cached="${cached##*/}"
    case "$cached" in *[!a-zA-Z0-9._-]*) continue ;; esac
    mirror_path="api/internal/$cached"
    direct="https://formulae.brew.sh/$mirror_path"
    break
  done
  case "$action" in install|upgrade|reinstall|fetch) ;; *) return 0 ;; esac
  for item in "$@"; do
    case "$item" in --cask|--build-from-source|-s) return 0 ;; -*) item=""; continue ;; *) break ;; esac
  done
  if [ -z "$item" ] && [ "$action" = upgrade ]; then
    item="$("$binary" outdated --formula --quiet 2>/dev/null | /usr/bin/sed -n '1p')" || return 0
  fi
  item="${item#homebrew/core/}"
  case "$item" in ''|-*|*[!a-zA-Z0-9_.@-]*) return 0 ;; esac
  filename="$("$binary" --cache --formula "$item" 2>/dev/null)" || return 0
  filename="${filename##*/}"
  case "$filename" in *[!a-zA-Z0-9_.@-]*) return 0 ;; *--"$item"--*.bottle*.tar.gz) ;; *) return 0 ;; esac
  filename="${filename#*--}"
  tag="${filename%.bottle*}"
  tag="${tag##*.}"
  [ -x /usr/bin/jq ] || return 0
  blob="$("$binary" info --formula --json=v2 "$item" 2>/dev/null | /usr/bin/jq -er --arg tag "$tag" --arg name "$item" '
    .formulae[0] | select(.tap=="homebrew/core" and .name==$name) | .bottle.stable.files[$tag] |
    select(.sha256 | test("^[a-f0-9]{64}$")) | select(.url==("https://ghcr.io/v2/homebrew/core/"+($name | gsub("@";"/"))+"/blobs/sha256:"+ .sha256)) | .url' 2>/dev/null)" || return 0
  direct="$blob"
  mirror_path="${item//@/%40}-${filename#*--}"
}

# 同一组 IPv4/IPv6 并行试取。仅明确大陆出口时探测境内镜像，重试也遵守地区限制。
jobs_brew_routes() (
  [ -z "${ZSH_VERSION:-}" ] || setopt LOCAL_OPTIONS NO_NOMATCH
  local IFS=" " url=""
  local binary="$1" prefix region group groups root family work speed best=0 pid pids="" n=0
  local mirror_path=api/formula.jws.json direct=https://formulae.brew.sh/api/formula.jws.json
  local tuna=https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles ustc=https://mirrors.ustc.edu.cn/homebrew-bottles
  export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ANALYTICS=1 HOMEBREW_API_AUTO_UPDATE_SECS=86400
  prefix="$("$binary" --prefix 2>/dev/null)" || return 1
  case "$prefix" in /*) ;; *) return 1 ;; esac
  if jobs_brew_pinned "$prefix"; then printf '%s\n' pinned; return 0; fi
  for url in "$@"; do
    case "$url" in
      "$binary"|homebrew/core/*|homebrew/cask/*) ;;
      */*|--dry-run|--help) printf '%s\n' pinned; return 0 ;;
    esac
  done
  region="${JOBS_DOWNLOAD_REGION:-$(jobs_brew_region)}"
  groups=direct
  case "$region" in
    CN|cn)
      groups="mirror direct"
      [ -z "${JOBS_BREW_AVOID:-}" ] && [ "${JOBS_BREW_RETRY_ROUND:-1}" = 1 ] || groups=all ;;
  esac
  jobs_brew_object "$@" || return 1
  work="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/jobs-brew-probe.XXXXXXXX")" || return 1
  trap '/bin/rm -f -- "$work"/probe*; /bin/rmdir "$work" 2>/dev/null || :' EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  printf 'Homebrew 出口 %s，探测 %s\n' "$region" "$mirror_path" >&2
  : > "$work/probe0.ok" || return 1
  for group in $(printf '%s\n' "$groups"); do
    pids=""
    for root in official "$tuna" "$ustc"; do
      case "$group/$root" in direct/https:*|mirror/official) continue ;; esac
      [ "$groups" = direct ] || [ "$root" != "${JOBS_BREW_AVOID:-}" ] || continue
      url="$root/$mirror_path"
      [ "$root" != official ] || url="$direct"
      for family in ipv4 ipv6; do
        n=$((n+1))
        (
          speed="$(jobs_brew_sample "$url" "$family" "$work/probe$n")" || exit 0
          case "$speed" in ''|*[!0-9]*|0) exit 0 ;; esac
          printf '%s %s %s\n' "$speed" "$root" "$family" > "$work/probe$n.ok"
        ) &
        pids="$pids $!"
      done
    done
    for pid in $(printf '%s\n' "$pids"); do wait "$pid" || :; done
    best="$(/usr/bin/awk '($1>m){m=$1} END{printf "%.0f",m+0}' "$work"/probe*.ok 2>/dev/null)" || best=0
    [ "$best" -lt 131072 ] || break
    [ "$group" != mirror ] || printf 'Homebrew 首选线路不可用或低于 128 KiB/s，检测备用源。\n' >&2
  done
  [ "$best" -gt 0 ] || return 1
  LC_ALL=C /usr/bin/sort -nr "$work"/probe*.ok
)
# <<< Jobs Homebrew regional downloads <<<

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
      output = ""; inURL = 0
      for (idx = 1; idx <= length(visible) + 1; idx++) {
        if (idx in urlStyles) {
          token = urlStyles[idx]; output = output token; urlTrack(token)
          if (inURL) output = output esc "[32;4m"
        }
        if (idx > length(visible)) break
        if (idx in urlStarts) { output = output esc "[32;4m"; inURL = 1 }
        output = output substr(visible, idx, 1)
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
      output = ""; inURL = 0
      for (idx = 1; idx <= length(visible) + 1; idx++) {
        if (idx in urlStyles) {
          token = urlStyles[idx]; output = output token; urlTrack(token)
          if (inURL) output = output esc "[32;4m"
        }
        if (idx > length(visible)) break
        if (idx in urlStarts) { output = output esc "[32;4m"; inURL = 1 }
        output = output substr(visible, idx, 1)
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

typeset -g HB_SETUP_BREW="" HB_SETUP_PREFIX="" HB_SETUP_MODE=""
# 与 brew 本身保持相同的系统、前缀与用户配置读取路径，显式空值也保留。
hb_custom_download_sources() {
    local prefix="$1" variable="" config="" user_dir="$HOME/.homebrew"
    if [[ -n "${XDG_CONFIG_HOME:-}" ]]; then
        user_dir="$XDG_CONFIG_HOME/homebrew"
    elif [[ -n "${HOMEBREW_XDG_CONFIG_HOME:-}" ]]; then
        user_dir="$HOMEBREW_XDG_CONFIG_HOME/homebrew"
    fi
    for variable in HOMEBREW_API_DOMAIN HOMEBREW_BOTTLE_DOMAIN HOMEBREW_ARTIFACT_DOMAIN HOMEBREW_BREW_GIT_REMOTE HOMEBREW_CORE_GIT_REMOTE HOMEBREW_NO_INSTALL_FROM_API HOMEBREW_CURLRC; do
        (( ${+parameters[$variable]} )) && return 0
    done
    for config in /etc/homebrew/brew.env "$prefix/etc/homebrew/brew.env" "$user_dir/brew.env"; do
        if [[ -r "$config" ]] && /usr/bin/grep -Eq '^[[:space:]]*(export[[:space:]]+)?HOMEBREW_(API_DOMAIN|BOTTLE_DOMAIN|ARTIFACT_DOMAIN|BREW_GIT_REMOTE|CORE_GIT_REMOTE|NO_INSTALL_FROM_API|CURLRC)[[:space:]]*=' "$config"; then return 0; fi
    done
    return 1
}

# 只在包获取阶段换源。成功下载由 Homebrew 验证签名与摘要，安装阶段只执行一次。
hb_package_install() (
    setopt localoptions pipefail
    local brew="$1" kind="$2" package="$3" action="${4:-install}" route="" result=0
    [[ "$action" == install || "$action" == reinstall ]] || return 2
    local file="" prefix=""
    local -a fetch_flags routes=(official)
    local route_rc=""
    [[ "$brew" == /* && -x "$brew" ]] || return 2
    case "$kind" in
        --formula) fetch_flags=(--deps --formula) ;;
        --cask) fetch_flags=(--cask) ;;
        *) return 2 ;;
    esac
    [[ -n "$package" && "$package" != -* ]] || return 2
    export HOMEBREW_NO_AUTO_UPDATE=1
    # 私有 tap、显式源和 brew.env 均由 brew 自行解释，空的显式值同样保留。
    prefix="$("$brew" --prefix 2>/dev/null)" || return $?
    if [[ "$package" =~ '^[A-Za-z0-9+_.@-]+$' ]] && ! hb_custom_download_sources "$prefix"; then
        local samples="" sample="" bps="" family=""
        samples="$(jobs_brew_routes "$brew" fetch "$kind" "$package")" || {
            result=$?
            case "$result" in 129|130|143) return "$result" ;; esac
            samples=""
        }
        if [[ -n "$samples" && "$samples" != pinned ]]; then
            routes=()
            for sample in "${(@f)samples}"; do
                IFS=' ' read -r bps route family <<< "$sample"
                (( ${routes[(Ie)$route]} )) || routes+=("$route")
            done
            (( ${routes[(Ie)official]} )) || routes+=(official)
        fi
    fi
    file="$(umask 077; /usr/bin/mktemp "${TMPDIR:-/tmp}/JobsBrewFetch.XXXXXX")" || return 1
    trap '/bin/rm -f -- "$file" "${file}.curlrc"' EXIT
    if (( ${#routes} > 1 )); then
        route_rc="${file}.curlrc"
        (umask 077; setopt noclobber; print -rl -- '--connect-timeout 10' '--speed-limit 32768' '--speed-time 25' > "$route_rc") || return 1
    fi
    for route in "${routes[@]}"; do
        if [[ "$route" != official ]]; then
            export HOMEBREW_API_DOMAIN="$route/api" HOMEBREW_BOTTLE_DOMAIN="$route" HOMEBREW_CURLRC="$route_rc"
            print -u2 -r -- "➤ Homebrew 本次获取使用镜像 $route"
        elif (( ${#routes} > 1 )); then
            unset HOMEBREW_API_DOMAIN HOMEBREW_BOTTLE_DOMAIN HOMEBREW_CURLRC
        fi
        "$brew" fetch "${fetch_flags[@]}" "$package" 2>&1 | /usr/bin/tee "$file"
        result=${pipestatus[1]}
        (( result )) || break
        case "$result" in 10|20|126|127|129|130|131|137|143) return "$result" ;; esac
        # 磁盘/权限、配方、签名或校验错误不是网络故障。
        /usr/bin/grep -Eiq 'checksum|signature|sha-?256 mismatch|permission denied|no space left|operation not permitted|no available formula|is unavailable' "$file" && return "$result"
        /usr/bin/grep -Eiq 'failed to download|download failed|curl: \((5|6|7|18|22|28|35|52|55|56|92)\)|could not resolve|couldn.t connect|connection (reset|refused)|timed out|HTTP[^[:alnum:]]+(403|404|408|429|5[0-9]{2})' "$file" || return "$result"
    done
    (( result == 0 )) || return "$result"
    "$brew" "$action" "$kind" "$package"
)

# 检查真实可执行性及安装前缀，存在坏shim按不可用处理。
hb_setup_probe() {
    local candidate="$1" prefix=""
    [[ -n "$candidate" && -x "$candidate" ]] || return 1
    HOMEBREW_NO_AUTO_UPDATE=1 "$candidate" --version >/dev/null 2>&1 || return 1
    prefix="$(HOMEBREW_NO_AUTO_UPDATE=1 "$candidate" --prefix 2>/dev/null)" || return 1
    [[ "$prefix" == /* && -d "$prefix" ]] || return 1
    HB_SETUP_BREW="${candidate:A}" HB_SETUP_PREFIX="$prefix"
}
# 复用已经安装的健康前缀，兼容独立脚本的用户目录安装方式。
hb_setup_find() {
    local candidate=""
    for candidate in "${JOBS_HOMEBREW_BIN:-}" "${PJ_BREW:-}" "$(command -v brew 2>/dev/null)" /opt/homebrew/bin/brew /usr/local/bin/brew "${JOBS_HOMEBREW_INSTALL_PREFIX:-$HOME/.local/homebrew}/bin/brew" "$HOME/.homebrew/bin/brew"; do
        hb_setup_probe "$candidate" && return 0
    done
    return 1
}
# 新安装前核对CLT/Git，系统异步安装不伪报已经完成。
hb_setup_prerequisites() {
    local developer="" answer=""
    [[ -x /bin/bash && -x /usr/bin/curl && -x /usr/bin/git ]] || return 1
    developer="$(/usr/bin/xcode-select -p 2>/dev/null)"
    if [[ -n "$developer" && -d "$developer" ]] && /usr/bin/git --version >/dev/null 2>&1 && /usr/bin/xcrun clang --version >/dev/null 2>&1; then return 0; fi
    pe_event flutter.bootstrap.clt flutter.bootstrap 'Command Line Tools' attention '需要本人完成Apple工具安装/许可'
    pe_log '⚠ Homebrew需要Apple CLT，自动打开官方安装界面；许可由本人处理，完成后自动复检继续，Ctrl+C结束等待。'
    /usr/bin/xcode-select --install || pe_log '➤ 系统未启动新安装，请检查已有安装窗口或完整Xcode首次配置；继续等待工具就绪。'
    pe_log 'ℹ 下载由Apple系统安装器管理，网络失败需在该窗口重试；脚本不代签许可、不改softwareupdate设置或升级系统。'
    while true; do
        developer="$(/usr/bin/xcode-select -p 2>/dev/null)"
        if [[ -n "$developer" && -d "$developer" ]] && /usr/bin/git --version >/dev/null 2>&1 && /usr/bin/xcrun clang --version >/dev/null 2>&1; then return 0; fi
        pe_log '➤ Apple CLT尚未就绪，10秒后自动复检；无需重开本脚本。'
        /bin/sleep 10 || return 130
    done
}
# 精确YES选择系统目录，其他输入保留用户目录默认，不探测管理员密码。
hb_setup_choose_mode() {
    local answer="" system_prefix=/usr/local
    [[ "$(/usr/bin/uname -m)" != arm64 ]] || system_prefix=/opt/homebrew
    pe_log "⚠ Homebrew缺失。精确输入YES安装到系统标准目录$system_prefix，官方安装器可能要求管理员授权。"
    jobs_prompt_output pe_log "➤ 其它输入或直接回车安装到用户目录${JOBS_HOMEBREW_INSTALL_PREFIX:-$HOME/.local/homebrew}；失败不切换位置。Ctrl+C取消。"
    IFS= pe_await_input read -r "answer?$(jobs_prompt_render 'Homebrew安装位置：')" || return 130
    if [[ "$answer" == YES ]]; then HB_SETUP_MODE=system; else HB_SETUP_MODE=user; fi
}
hb_network_git() {
    GIT_TERMINAL_PROMPT=0 /usr/bin/git -c http.lowSpeedLimit=32768 -c http.lowSpeedTime=25 "$@"
}

# 国内动态脚本另与已核实的官方摘要或独立的 Homebrew/install Git 镜像交叉确认。
hb_setup_installer() {
    local target="$1" url="" rc=0 got="" reference="$PE_RUN_DIR/homebrew-installer-source"
    local -a headers
    local -a installers
    installers=(https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh \
        'https://api.github.com/repos/Homebrew/install/contents/install.sh?ref=HEAD')
    if [[ "${JOBS_DOWNLOAD_REGION:-$(jobs_brew_region)}" == (CN|cn) ]]; then
        installers=(https://mirrors.ustc.edu.cn/misc/brew-install.sh "${installers[@]}")
    fi
    for url in "${installers[@]}"; do
        headers=()
        [[ "$url" != https://api.github.com/* ]] || headers=(-H 'Accept: application/vnd.github.raw+json')
        rc=0
        pe_run_logged /usr/bin/curl -q -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 5 --max-time 30 --speed-limit 8192 --speed-time 6 "${headers[@]}" "$url" -o "$target" || rc=$?
        case "$rc" in 0) ;; 5|6|7|18|22|28|35|52|55|56|92) continue ;; *) return "$rc" ;; esac
        [[ -s "$target" && "$(/usr/bin/head -n1 "$target")" == '#!/bin/bash' ]] && /bin/bash -n "$target" || { pe_log '✖ Homebrew 安装脚本内容无效。'; return 1; }
        if [[ "$url" == https://mirrors.ustc.edu.cn/* ]]; then
            got="$(/usr/bin/shasum -a 256 "$target")" || return 1
            if [[ "${got%% *}" != 1a3e980f037257256f665a6dd3a67091d6f760e62459ea73c1bbd2e454c6530b ]]; then
                /usr/bin/git init -q "$reference" && pe_run_logged hb_network_git -C "$reference" fetch --depth 1 https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/install.git HEAD || return $?
                /usr/bin/git -C "$reference" show FETCH_HEAD:install.sh > "$reference/verified-install.sh" &&
                    /usr/bin/cmp -s "$reference/verified-install.sh" "$target" || { pe_log '✖ 镜像安装器与独立来源不一致。'; return 1; }
            fi
        fi
        pe_log "✔ Homebrew 安装器来源：$url"
        return 0
    done
    return "$rc"
}

# 在安装前获取完整 Git 对象；临时 Git 重写仅用于安装进程，origin 由原安装器按原地址保存。
hb_setup_run_installer() (
    local installer="$1" url="" rc=0 pinned="" expected="" local_repo=""
    local official=https://github.com/Homebrew/brew
    if hb_custom_download_sources "${2:-/usr/local}" || (( ${+GIT_CONFIG_PARAMETERS} || ${+GIT_CONFIG_COUNT} )) ||
       /usr/bin/git config --get-regexp '^url\..*\.insteadof$' >/dev/null 2>&1; then
        pe_run_logged /bin/bash "$installer"
        return $?
    fi
    local_repo="$(/usr/bin/mktemp -d "$PE_RUN_DIR/homebrew-git.XXXXXX")" || return 1
    /usr/bin/git init --bare --quiet "$local_repo" || return $?
    local -a origins=("$official")
    if [[ "${JOBS_DOWNLOAD_REGION:-$(jobs_brew_region)}" == (CN|cn) ]]; then
        origins=(https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/brew.git https://mirrors.ustc.edu.cn/brew.git "$official")
    fi
    for url in "${origins[@]}"; do
        pe_log "➤ 正在获取 Homebrew Git 对象：$url"
        rc=0
        expected="$(hb_network_git ls-remote --exit-code "$url" HEAD)" || rc=$?
        case "$rc" in 129|130|131|137|143) return "$rc" ;; esac
        (( rc == 0 )) || continue
        expected="${expected%%[[:space:]]*}"
        [[ "$expected" =~ '^[0-9a-f]{40}$' ]] || { rc=1; continue; }
        [[ -n "$pinned" ]] || pinned="$expected"
        pe_run_logged hb_network_git -C "$local_repo" fetch --force --tags "$url" '+refs/heads/*:refs/heads/*' || rc=$?
        case "$rc" in 129|130|131|137|143) return "$rc" ;; esac
        (( rc == 0 )) || continue
        /usr/bin/git -C "$local_repo" cat-file -e "$pinned^{commit}" || { rc=1; continue; }
        local main_branch=""
        main_branch="$(/usr/bin/git -C "$local_repo" for-each-ref --format='%(refname)' --points-at "$expected" refs/heads | /usr/bin/awk '$0=="refs/heads/main" || $0=="refs/heads/master" {print;exit}')" || return 1
        [[ -n "$main_branch" ]] || { rc=1; continue; }
        /usr/bin/git -C "$local_repo" symbolic-ref HEAD "$main_branch" && /usr/bin/git -C "$local_repo" fsck --connectivity-only --no-dangling || return $?
        if [[ "$url" != "$official" ]] && (( ! ${+HOMEBREW_API_DOMAIN} && ! ${+HOMEBREW_BOTTLE_DOMAIN} && ! ${+HOMEBREW_ARTIFACT_DOMAIN} )); then
            local bottle=https://mirrors.ustc.edu.cn/homebrew-bottles
            [[ "$url" != *tuna.tsinghua.edu.cn* ]] || bottle=https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles
            export HOMEBREW_API_DOMAIN="$bottle/api" HOMEBREW_BOTTLE_DOMAIN="$bottle"
        fi
        export GIT_CONFIG_COUNT=2
        export GIT_CONFIG_KEY_0="url.$local_repo.insteadOf" GIT_CONFIG_VALUE_0="$official"
        export GIT_CONFIG_KEY_1="url.$local_repo.insteadOf" GIT_CONFIG_VALUE_1="$official.git"
        pe_run_logged /bin/bash "$installer"
        return $?
    done
    return "$rc"
)

# 系统路线仅执行Homebrew官方安装器，由官方处理权限和交互。
hb_setup_install_system() {
    local installer="$PE_RUN_DIR/homebrew-install.sh" prefix=/usr/local
    [[ "$(/usr/bin/uname -m)" != arm64 ]] || prefix=/opt/homebrew
    pe_log "📥 来源：https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh；目标：$prefix。"
    hb_setup_installer "$installer" && hb_setup_run_installer "$installer" "$prefix" || return $?
    hb_setup_probe "$prefix/bin/brew"
}
# 用户路线固定官方稳定tag，先完整下载再发布，不覆盖已有非空安装。
# 先确认稳定标签与提交；抓取中断时可在同一暂存仓库从下一镜像继续。
hb_setup_fetch_stable() {
    local stage="$1" tag="" pinned="" candidate="" origin=https://github.com/Homebrew/brew.git
    local list="$stage/brew-tags" row="" declared="" result=1 code=0 actual=""
    local -a repositories=("$origin")
    if (( ${+HOMEBREW_BREW_GIT_REMOTE} )); then
        origin="${HOMEBREW_BREW_GIT_REMOTE:-$origin}"
        repositories=("$origin")
    else
        if [[ "${JOBS_DOWNLOAD_REGION:-$(jobs_brew_region)}" == (CN|cn) ]]; then
            repositories=(https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/brew.git https://mirrors.ustc.edu.cn/brew.git "$origin")
        fi
        # release API 的 tag 是首选；API 不通时从受信仓库的正式标签读取。
        if pe_run_logged /usr/bin/curl --fail --location --proto '=https' --proto-redir '=https' --connect-timeout 5 --max-time 15 https://api.github.com/repos/Homebrew/brew/releases/latest --output "$stage/release.json"; then
            declared="$(/usr/bin/plutil -extract tag_name raw -o - "$stage/release.json" 2>/dev/null)" || return 1
            [[ "$declared" =~ '^[0-9]+\.[0-9]+\.[0-9]+$' ]] || { pe_log '✖ 官方稳定版本元数据无效。'; return 1; }
        else
            code=$?
            case "$code" in 5|6|7|18|22|28|35|52|55|56|92) ;; *) return "$code" ;; esac
        fi
    fi
    pe_run_logged /usr/bin/git init -q "$stage/brew" || return $?
    for candidate in "${repositories[@]}"; do
        result=0
        hb_network_git ls-remote --tags --sort=-version:refname "$candidate" "refs/tags/${declared:-[0-9]*}" "refs/tags/${declared:-[0-9]*}^{}" > "$list" || result=$?
        case "$result" in 129|130|131|137|143) return "$result" ;; esac
        (( result == 0 )) || continue
        if [[ -z "$tag" ]]; then
            tag="${declared:-$(/usr/bin/awk '$2 ~ /^refs\/tags\/[0-9]+\.[0-9]+\.[0-9]+$/ {sub(/^refs\/tags\//,"",$2);print $2;exit}' "$list")}"
        fi
        [[ "$tag" =~ '^[0-9]+\.[0-9]+\.[0-9]+$' ]] || { result=1; continue; }
        row="$(/usr/bin/awk -v ref="refs/tags/$tag" '$2==ref {tag=$1} $2==ref "^{}" {peeled=$1} END {print (peeled ? peeled : tag)}' "$list")"
        [[ "$row" =~ '^[a-fA-F0-9]{40}$' ]] || { result=1; continue; }
        [[ -z "$pinned" ]] && pinned="$row"
        [[ "$row" == "$pinned" ]] || { pe_log "⚠ 镜像上标签 $tag 的提交与已确认的版本不同。"; result=1; continue; }
        pe_log "➤ 获取 Homebrew 稳定标签 $tag · ${pinned[1,12]}。"
        pe_run_logged hb_network_git -C "$stage/brew" fetch --depth 1 --no-tags "$candidate" "refs/tags/$tag" || result=$?
        case "$result" in 129|130|131|137|143) return "$result" ;; esac
        (( result == 0 )) || continue
        actual="$(/usr/bin/git -C "$stage/brew" rev-parse --verify 'FETCH_HEAD^{commit}')" || return 1
        [[ "$actual" == "$pinned" ]] || { pe_log '✖ 下载内容与确认提交不一致。'; return 1; }
        /usr/bin/git -C "$stage/brew" checkout --detach "$actual" && /usr/bin/git -C "$stage/brew" remote add origin "$origin" || return $?
        return 0
    done
    return "$result"
}

hb_setup_install_user() {
    local prefix="${JOBS_HOMEBREW_INSTALL_PREFIX:-$HOME/.local/homebrew}" stage="" tag="" result=0
    [[ "$prefix" == /* && "$prefix" != / && "$prefix" != *[[:space:]:]* && ! -L "$prefix" ]] || { pe_log '✖ 用户Homebrew前缀须为不含空白/冒号的普通绝对目录。'; return 1; }
    if [[ -e "$prefix" && ( ! -d "$prefix" || -n "$(/bin/ls -A "$prefix" 2>/dev/null)" ) ]]; then pe_log '✖ 用户Homebrew目标已有内容，未覆盖。'; return 1; fi
    [[ ! -L "${prefix:h}" ]] || return 1
    /bin/mkdir -p "${prefix:h}" || return 1
    stage="$(/usr/bin/mktemp -d "${prefix:h}/.jobs-homebrew.XXXXXX")" || return 1
    pe_log "📥 来源：https://api.github.com/repos/Homebrew/brew/releases/latest → https://github.com/Homebrew/brew.git；目标：$prefix。"
    hb_setup_fetch_stable "$stage" || return $?
    pe_run_logged /usr/bin/git -C "$stage/brew" checkout -b stable || return $?
    pe_run_logged /usr/bin/git -C "$stage/brew" config remote.origin.fetch '+refs/heads/*:refs/remotes/origin/*' || return $?
    /bin/mkdir -p "$stage/brew/Cellar" "$stage/brew/Caskroom" "$stage/brew/etc" "$stage/brew/var" || return 1
    [[ ! -e "$prefix" ]] || /bin/rmdir "$prefix" || return 1
    /bin/mv -n "$stage/brew" "$prefix" || return 1
    /bin/rmdir "$stage" 2>/dev/null || true
    export HOMEBREW_NO_SUDO=1
    if [[ -z "${HOMEBREW_CASK_OPTS:-}" ]]; then export HOMEBREW_CASK_OPTS="--appdir=$HOME/Applications"; fi
    hb_setup_probe "$prefix/bin/brew"
}
# 只把健康安装注入当前进程，不eval配置、不写.zprofile或系统PATH。
hb_setup_activate() {
    hb_setup_probe "$HB_SETUP_BREW" || return 1
    export PATH="$HB_SETUP_PREFIX/bin:$HB_SETUP_PREFIX/sbin:$PATH"
    rehash
    HOMEBREW_NO_AUTO_UPDATE=1 "$HB_SETUP_BREW" config >/dev/null 2>&1 || { pe_log '✖ Homebrew命令层复检失败。'; return 1; }
    typeset -g PJ_BREW="$HB_SETUP_BREW" PJ_BREW_PREFIX="$HB_SETUP_PREFIX"
    export JOBS_HOMEBREW_BIN="$HB_SETUP_BREW"
    pe_log "✔ Homebrew已就绪：$PJ_BREW；仅本流程PATH生效。"
}
# 新电脑依赖链入口：健康复用，缺失只修复一次并二次验证。
pe_prepare_homebrew() {
    local result=0 actual_version=""
    pe_event flutter.bootstrap flutter 'Homebrew基础工具' running '检测现有健康安装'
    if ! hb_setup_find; then
        [[ -t 0 && -t 1 && -n "$PE_RUN_DIR" ]] || { pe_log '✖ 缺少Homebrew，需要在交互终端选择安装位置。'; return 1; }
        hb_setup_prerequisites && hb_setup_choose_mode || return $?
        if [[ "$HB_SETUP_MODE" == system ]]; then hb_setup_install_system || result=$?;
        else hb_setup_install_user || result=$?; fi
        if (( result != 0 )); then pe_event flutter.bootstrap flutter 'Homebrew基础工具' failed "安装失败（$result），未改走其他位置"; return "$result"; fi
    fi
    hb_setup_activate || return $?
    actual_version="$(HOMEBREW_NO_AUTO_UPDATE=1 "$PJ_BREW" --version 2>/dev/null | /usr/bin/head -1)"
    pe_event flutter.bootstrap flutter 'Homebrew基础工具' succeeded "$PJ_BREW" "${actual_version:-版本未读取}"
}

# 体检完成后，只安装确认清单内的组件，并沿用已有 Homebrew 安装位置选择。
if [[ "$ZSH_EVAL_CONTEXT" == toplevel && "${1:-}" == --doctor-install ]]; then
    [[ $# == 3 && ( "$3" == cocoapods || "$3" == google-chrome ) ]] || exit 2
    doctor_tools="$(jobs_layout_directory "${(%):-%x}")"
    source "$(jobs_layout_file "$doctor_tools/ProjectEnvironment.zsh")" || exit $?
    pe_validate_project "$2" && pe_initialize_runtime && pe_prepare_homebrew || exit $?
    doctor_kind=--formula
    [[ "$3" != google-chrome ]] || doctor_kind=--cask
    pe_run_logged hb_package_install "$PJ_BREW" "$doctor_kind" "$3"
fi
