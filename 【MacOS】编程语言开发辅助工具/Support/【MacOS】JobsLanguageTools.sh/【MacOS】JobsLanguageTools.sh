#!/bin/zsh
# 用途：在所选工程根目录执行一项已登记的语言工具命令。仅对可信工程按空回车。
# 范围：体检不发起安装。业务按需补齐工具并复检，原生工程命令可写文件或联网。
# 提示：清理另需大写 YES。Ctrl+C 取消，状态日志保存在系统临时目录。
# shell: zsh

typeset -r ENTRY_PATH="${0:A}"
typeset -r TASK="${1:-}" ROOT_ARG="${2:-}"
typeset -r KIND="${TASK%%-*}" OP="${TASK#*-}"
typeset -rA OPERATIONS=(
  rust 'doctor fetch check build release run test fmt clippy doc clean'
  java 'doctor deps build run test clean'
  go 'doctor deps build run test vet fmt tidy'
  cpp 'doctor configure build release run test clean'
  c 'doctor configure build release run test clean'
  ruby 'doctor deps check run test tasks'
  python 'doctor venv deps check run test build'
)
typeset LOG_FILE='' ROOT='' GREEN='' RED='' RESET='' CHOICE='' MANAGER=''
# 终端只负责展示颜色，日志保留纯文本。
set_colors() {
  GREEN='' RED='' RESET=''
  if [[ -t 1 && -n "$TERM" && "$TERM" != dumb && -z ${NO_COLOR+x} &&
        $PLAIN_OUTPUT != 1 && $IS_SOURCETREE_RUNTIME != 1 ]]; then
    GREEN=$'\033[1;32m'
    RED=$'\033[1;31m'
    RESET=$'\033[0m'
  fi
}

# 验证动作后只放行空回车，计划模式无需授权业务。
show_script_intro_and_wait() {
  local answer title="${JOBS_CONTEXT_MENU_TITLE:-编程语言开发辅助工具}"
  unset JOBS_CONTEXT_MENU_TITLE
  set_colors
  print -r -- "$GREEN$title$RESET"
  print -r -- "${GREEN}操作 $TASK   工程 $ROOT_ARG$RESET"
  if [[ "$OP" == doctor ]]; then
    print -r -- "${GREEN}检查本地命令和版本，不主动安装、不构建、不运行工程。$RESET"
  else
    print -r -- "${GREEN}仅用于可信项目。可能通过 Homebrew、版本管理器或包管理器补齐工具，执行项目脚本、更新依赖或写入产物。$RESET"
    [[ $OP != clean ]] || print -r -- "${GREEN}清理会删除构建产物，执行前还需确认。$RESET"
    [[ $TASK != go-tidy ]] || print -r -- "${GREEN}整理依赖会更新 go.mod 和 go.sum。$RESET"
  fi
  print -r -- "${GREEN}状态日志写入系统临时目录。原生命令在当前终端输出，Ctrl+C 停止。$RESET"
  if [[ $TASK == --help || $TASK == -h ]]; then
    print -r -- "用法  ${ENTRY_PATH:t} <语言-动作> <项目根目录> [--plan]"
    local key
    for key in rust java go cpp c ruby python; do print -r -- "$key  $OPERATIONS[$key]"; done
    exit 0
  fi
  [[ $# == 2 || ( $# == 3 && $3 == --plan ) ]] || return 64
  [[ "$TASK" =~ '^[a-z]+-[a-z]+$' && " ${OPERATIONS[$KIND]} " == *" $OP "* ]] || return 64
  [[ ${3:-} != --plan ]] || return 0
  while true; do
    print -nr -- "${RED}按空回车继续，Ctrl+C 取消。$RESET"
    IFS= read -r answer || return 130
    [[ -z "$answer" ]] && break
  done
}

# 原始版本信息可能携带 ANSI，避免写进状态日志。
message() {
  local text="$1" color="$2"
  if [[ "$text" == *$'\033'* ]]; then
    text="$(print -r -- "$text" | /usr/bin/perl -pe 's/\e\[[0-?]*[ -\/]*[@-~]//g')"
  fi
  print -r -- "$color$text${color:+$RESET}"
  [[ -z "$LOG_FILE" ]] || print -r -- "$text" >> "$LOG_FILE"
}

# 阻断本次动作并保留原因。
stop_task() {
  message "✖ $1" "$RED" >&2
  return 1
}

# 标志文件不跟随符号链接。
regular() {
  [[ -f "$1" && ! -L "$1" ]]
}

# 按 Finder 的插件声明和源码条件再核对一次。
matches_gradle() {
  local marker script='' found=0
  regular src/main/AndroidManifest.xml && return 1
  for marker in build.gradle build.gradle.kts; do
    regular "$marker" || continue
    found=1
    script+=$'\n'$(/usr/bin/head -c 131072 "$marker")
  done
  (( found )) || return 1
  print -r -- "$script" | /usr/bin/perl -0777 -e '
    $_ = <STDIN>;
    my $quoted = qr/"(?:\\.|[^"\\])*"|\x27(?:\\.|[^\x27\\])*\x27/;
    s!($quoted)|/\*.*?(?:\*/|\z)|//[^\n]*!$1 !gs;
    exit 1 if /\b(com\.android\.|libs\.plugins\.android\.)/;
    s!(["\x27](?:java(?:-library)?|application)["\x27])|$quoted!$1 !g;
    exit 0 if (-d "src/main/java" && !-l "src/main/java") || /(?:\bid\s*\(?\s*|\bapply\s+plugin\s*:\s*)["\x27](?:java(?:-library)?|application)["\x27]|(?:^|[;{])\s*(?:java|\x60java-library\x60|application)\s*(?:$|[;}])/m;
    exit 1;'
}

# 忽略注释中的源码名和语言声明。
matches_cmake() {
  regular CMakeLists.txt || return 1
  local suffix='c' token='C' file
  if [[ $KIND == cpp ]]; then suffix='(cpp|cc|cxx)'; token=CXX; fi
  /usr/bin/head -c 131072 CMakeLists.txt | /usr/bin/perl -0777 -e '
    my ($token, $suffix) = @ARGV;
    $_ = <STDIN>;
    my $quoted = qr/"(?:\\.|[^"\\])*"/;
    s/($quoted)|#\[(=*)\[.*?(?:\]\2\]|\z)|#[^\n]*/$1 /gs;
    exit 0 if /\.$suffix(?=[\s";)]|$)/i;
    s/$quoted/_/g;
    s/\b(?:DESCRIPTION|HOMEPAGE_URL|VERSION)\s+[^\s)]+/_/ig;
    exit 0 if /\b(?:project\s*\(\s*[^\s)]+\s+|enable_language\s*\(\s*)(?:[^)]*?\s)?$token(?=\s|\))/i;
    exit 1;' "$token" "$suffix" && return 0
  local folder
  for folder in . src; do
    [[ -d $folder && ! -L $folder ]] || continue
    for file in "$folder"/*(ND.); do
      [[ "${file:l}" =~ "\\.$suffix$" ]] && return 0
    done
  done
  return 1
}

# 只进入选中的工程根目录。
validate_root() {
  [[ -d "$ROOT_ARG" && ! -L "$ROOT_ARG" ]] || { stop_task '需要一个真实的项目根目录。'; return 66; }
  builtin cd -P -- "$ROOT_ARG" || return 66
  ROOT="$PWD"
  case "$KIND" in
    rust) regular Cargo.toml ;;
    java)
      if regular pom.xml; then
        MANAGER=mvn
      elif matches_gradle; then
        MANAGER=gradle
      else
        stop_task '请选择 Maven 或 Java Gradle 根目录。'
        return 66
      fi ;;
    go) regular go.mod ;;
    c|cpp) matches_cmake ;;
    ruby) regular Gemfile || regular Rakefile ;;
    python) regular pyproject.toml || regular requirements.txt || regular setup.py || regular Pipfile ;;
  esac || { stop_task '目录与所选语言不匹配，或工程标志已失效。'; return 66; }
  if [[ ${3:-} == --plan ]]; then
    print -r -- "已识别 $TASK $MANAGER $ROOT"
    exit 0
  fi
}

# 取当前运行环境，隔离本次操作日志。
initialize_runtime() {
  setopt NO_NOMATCH PIPE_FAIL
  set_colors
  trap 'exit 130' INT
  trap 'exit 143' TERM
  # 仅添加存在的绝对路径，保持现有版本管理器优先级。
  local dir
  typeset -gUa path
  path=(${(M)path:#/*})
  for dir in "${CARGO_HOME:-$HOME/.cargo}/bin" /opt/homebrew/bin /usr/local/bin /usr/local/go/bin /opt/homebrew/opt/ruby/bin /usr/bin /bin; do
    [[ -d $dir && $dir == /* ]] && path+=("$dir")
  done
  LOG_FILE="$(umask 077; /usr/bin/mktemp "${TMPDIR:-/tmp}/JobsLanguageTools.XXXXXXXX")" || return 1
  message "执行脚本 $ENTRY_PATH"
  message "状态日志 $LOG_FILE"
  message "操作 $TASK  工程 $ROOT"
  if [[ $OP == clean ]]; then
    local answer
    message "即将清理 $ROOT 的 $KIND 构建产物，实际范围由构建配置决定。"
    [[ -t 0 && -t 1 ]] || return 130
    print -nr -- "${RED}输入全大写 YES 确认，直接回车或其它输入均取消。$RESET"
    IFS= read -r answer && [[ "$answer" == YES ]] || return 130
  fi
}

# 对子进程保留标准输入和终端，避免破坏交互式项目或泄露原始输出。
execute() {
  message "→ ${(j: :)${(q)@}}"
  "$@"
}

# 仅重试明确的下载故障。权限、许可、配置及真正的业务失败原样返回。
acquire() {
  local delay=2 result attempt=0 trace
  trace="$(umask 077; /usr/bin/mktemp "${TMPDIR:-/tmp}/JobsToolFetch.XXXXXXXX")" || return 1
  {
    while true; do
      (( ++attempt ))
      message "准备工具 · 第 $attempt 次  $1"
      "$@" 2>&1 | /usr/bin/tee "$trace"
      local -a codes=( "${pipestatus[@]}" )
      result=$codes[1]
      (( codes[2] == 0 )) || return 1
      (( result != 0 && result != 130 && result != 143 )) || return "$result"
      /usr/bin/grep -Eiq 'permission denied|no space left|access denied|unauthorized|forbidden|authenticat|licen[cs]e|checksum|not supported' "$trace" && return "$result"
      /usr/bin/grep -Eiq 'time(d)? ?out|ECONNRESET|EAI_AGAIN|could not resolve|connection (failed|refused|reset)|unable to connect|temporary failure|SSL_ERROR_SYSCALL|HTTP[^0-9]*(429|50[234])|network is unreachable|broken pipe|failed to download' "$trace" || return "$result"
      message "下载中断，$delay 秒后重试。按 Ctrl+C 停止。"
      /bin/sleep "$delay" || return 130
      (( delay = delay < 30 ? delay * 2 : 60 ))
    done
  } always {
    /bin/rm -f -- "$trace"
  }
}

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
# 下载配置仅在这次调用有效。原执行器留在当前 Shell，保留停止标记和安装归属。
jobs_brew_via_route() {
  local jobs_routes="" jobs_family="" jobs_source="" jobs_bps="" jobs_rc="" jobs_result=0
  local jobs_round="${JOBS_BREW_RETRY_ROUND:-1}" jobs_limit=32768 jobs_seconds=25
  local -a jobs_invocation
  jobs_invocation=("$@")
  while [ "$#" -gt 0 ]; do
    case "${1##*/}" in brew) break ;; esac
    shift
  done
  case "${2:-}" in
    update|upgrade|install|fetch|reinstall)
      jobs_routes="$(jobs_brew_routes "$@")" || {
        jobs_result=$?
        case "$jobs_result" in 129|130|143) return "$jobs_result" ;; esac
        printf '%s\n' 'Homebrew 未取得有效样本，沿用原下载配置。' >&2
      }
      ;;
  esac
  if [ -z "$jobs_routes" ] || [ "$jobs_routes" = pinned ]; then
    "${jobs_invocation[@]}"
    return $?
  fi
  case "$jobs_round" in ''|*[!0-9]*) jobs_round=1 ;; esac
  if [ "$jobs_round" -ge 3 ] && [ "$((jobs_round%3))" -eq 0 ]; then
    printf '%s\n' 'Homebrew 本轮使用原下载路径和默认速度限制。' >&2
    "${jobs_invocation[@]}"
    return $?
  fi
  if [ "$jobs_round" -gt 1 ]; then
    jobs_limit=8192
    jobs_seconds=45
    case "$jobs_routes" in *$'\n'*) jobs_routes="${jobs_routes#*$'\n'}" ;; esac
  fi
  IFS=' ' read -r jobs_bps jobs_source jobs_family <<< "${jobs_routes%%$'\n'*}"
  case "$jobs_source" in
    https://mirrors.*)
      local -x HOMEBREW_API_DOMAIN="$jobs_source/api"
      case " $* " in *' --cask '*|*' update '*) ;; *) local -x HOMEBREW_BOTTLE_DOMAIN="$jobs_source" ;; esac
      ;;
  esac
  printf 'Homebrew %s → %s (%s, %s KiB/s)\n' "$2" "$jobs_source" "$jobs_family" "$((jobs_bps/1024))" >&2
  jobs_rc="$(/usr/bin/mktemp "${TMPDIR:-/tmp}/jobs-brew-curl.XXXXXXXX")" || return 1
  if ! printf '%s\n' "--$jobs_family" '--connect-timeout 10' "--speed-time $jobs_seconds" "--speed-limit $jobs_limit" > "$jobs_rc"; then
    /bin/rm -f -- "$jobs_rc"
    return 1
  fi
  local -x HOMEBREW_CURLRC="$jobs_rc"
  "${jobs_invocation[@]}" || jobs_result=$?
  /bin/rm -f -- "$jobs_rc"
  return "$jobs_result"
}
# 只在原调用方允许重试的单次获取内重新探测。
jobs_brew_retry_route() {
  JOBS_BREW_RETRY_ROUND="${attempt:-1}" jobs_brew_via_route "$@"
}
# <<< Jobs Homebrew regional downloads <<<

# 独立体检不进入修复路径，业务只检查它真正要用的工具。
probe() {
  local tool="$1" output
  shift
  output="$("$tool" "$@" 2>&1)" || return 1
  [[ -n "$output" ]] || return 1
  local line
  for line in "${(@f)output}"; do
    if [[ "$line" == *[[:alnum:]]* ]]; then
      message "✔ $tool  $line" "$GREEN"
      return 0
    fi
  done
  return 1
}

# 已安装但损坏的工具不自动覆盖。
require_tool() {
  local tool=$1 formula=$2 brew prefix
  shift 2
  probe "$tool" "$@" && return 0
  if [[ $OP == doctor || -z "$formula" ]]; then
    stop_task "未通过体检  $tool。请核对安装、PATH 和工程指定的工具版本。"
    return 1
  fi
  if (( $+commands[$tool] )) && [[ "$commands[$tool]" != /usr/bin/java && "$commands[$tool]" != /usr/bin/javac ]]; then
    stop_task "已有 $commands[$tool] 无法正常执行，请检查工程锁定的版本和工具安装。"
    return 1
  fi
  brew="$(whence -p brew)" && "$brew" --version >/dev/null || { stop_task "需要 $tool，请先准备 Homebrew 或自行安装 $formula。"; return 1; }
  prefix="$("$brew" --prefix)" || return 1
  if [[ ! -x "$prefix/opt/$formula/bin/$tool" ]]; then
    message "缺少 $tool，使用 Homebrew 准备 $formula。"
    HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 HOMEBREW_NO_INSTALL_UPGRADE=1 acquire jobs_brew_retry_route "$brew" install "$formula" || return
  fi
  path=("$prefix/opt/$formula/bin" "$prefix/bin" $path)
  [[ $formula != openjdk ]] || export JAVA_HOME="$prefix/opt/openjdk/libexec/openjdk.jdk/Contents/Home"
  rehash
  probe "$tool" "$@" || { stop_task "安装后仍不能运行 $tool，已停止。"; return 1; }
}

# 多个业务入口只允许选择本次枚举的单个候选项。
select_target() {
  local label="$1" item
  shift
  (( $# > 0 )) || { stop_task "未发现可用的$label。"; return 1; }
  if (( $# == 1 )); then
    CHOICE="$1"
    return 0
  fi
  require_tool fzf fzf --version || return
  CHOICE="$(printf '%s\n' "$@" | FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null fzf --no-multi --height=50% --layout=reverse --prompt="$label > ")" || return 130
  for item in "$@"; do
    [[ "$item" != "$CHOICE" ]] || return 0
  done
  return 130
}

# 独立体检不补装组件。
rust_component() {
  local command=$1 component=$2
  probe cargo "$command" --version && return 0
  if [[ $OP == doctor ]] || ! whence -p rustup >/dev/null; then
    stop_task "缺少 $component，请使用当前工具链补齐该组件。"
    return 1
  fi
  acquire rustup component add "$component" || return
  probe cargo "$command" --version
}

# 只检查当前 Cargo 动作需要的工具。
rust_action() {
  local failures=0
  if [[ $OP == doctor ]]; then
    export RUSTUP_AUTO_INSTALL=0
  elif whence -p rustup >/dev/null && ! RUSTUP_AUTO_INSTALL=0 rustc -V >/dev/null 2>&1; then
    # 在工程内让 rustup 解析工具链文件，保留固定通道。
    acquire rustup toolchain install || return
  fi
  require_tool cargo rust --version || return
  require_tool rustc rust --version || return
  case "$OP" in
    build|release|run|test) require_tool cc '' --version || return ;;
  esac
  case "$OP" in
    doctor)
      rust_component fmt rustfmt || failures=1
      rust_component clippy clippy || failures=1
      probe cc --version || { stop_task '需准备 Xcode 命令行工具。'; failures=1; }
      return "$failures" ;;
    fmt) rust_component fmt rustfmt && execute cargo fmt --all -- --check ;;
    clippy) rust_component clippy clippy && execute cargo clippy --all-targets ;;
    release) execute cargo build --release ;;
    doc) execute cargo doc --no-deps ;;
    fetch|check|build|run|test|clean) execute cargo "$OP" ;;
  esac
}

# 优先使用工程声明的构建工具和版本。
java_action() {
  local wrapper formula
  local -a JVM_COMMAND
  require_tool java openjdk -version || return
  require_tool javac openjdk -version || return
  if [[ $MANAGER == mvn ]]; then
    wrapper=mvnw
    formula=maven
  else
    wrapper=gradlew
    formula=gradle
  fi
  if regular "$wrapper"; then
    [[ -s "$wrapper" ]] || { stop_task "$wrapper 为空。"; return 1; }
    JVM_COMMAND=(/bin/sh "./$wrapper")
    /bin/sh -n "./$wrapper" || return
    if [[ $OP == doctor ]]; then
      message "发现 $wrapper，已检查脚本语法。实际版本在业务执行前核验，体检不运行项目脚本。"
      return 0
    fi
    acquire "${JVM_COMMAND[@]}" --version || return
  else
    require_tool "$MANAGER" "$formula" --version || return
    JVM_COMMAND=("$MANAGER")
  fi
  case "$MANAGER-$OP" in
    *-doctor) return 0 ;;
    mvn-deps) execute "${JVM_COMMAND[@]}" dependency:resolve ;;
    mvn-build) execute "${JVM_COMMAND[@]}" package ;;
    mvn-run) execute "${JVM_COMMAND[@]}" compile exec:java ;;
    gradle-deps) execute "${JVM_COMMAND[@]}" dependencies ;;
    *) execute "${JVM_COMMAND[@]}" "$OP" ;;
  esac
}

# 独立体检限定本地工具链，不触发版本下载。
go_action() {
  if [[ $OP == doctor ]]; then
    GOTOOLCHAIN=local require_tool go '' version || return
    whence -p gofmt >/dev/null || { stop_task '缺少 gofmt。'; return 1; }
    local sample
    sample="$(print -r -- 'package health' | gofmt)" && [[ "$sample" == 'package health' ]] ||
      { stop_task 'gofmt 未通过格式化自检。'; return 1; }
    message '✔ gofmt' "$GREEN"
    return
  fi
  if whence -p go >/dev/null; then
    acquire go version || return
  else
    require_tool go go version || return
  fi
  case "$OP" in
    deps) execute go mod download ;;
    build|test|vet) execute go "$OP" ./... ;;
    run) execute go run . ;;
    fmt)
      whence -p gofmt >/dev/null || { stop_task '请修复 Go 工具链，缺少 gofmt。'; return 1; }
      execute gofmt -l . ;;
    tidy) execute go mod tidy ;;
  esac
}

# 只运行本次 Debug 构建中 CMake 明确声明的可执行目标，不扫描猜测二进制。
run_cmake_target() {
  local dir="$1" reply_dir="$1/.cmake/api/v1/reply" index model target artifact candidate
  local -a programs indexes
  require_tool jq jq --version || return
  indexes=("$reply_dir"/index-*.json(N.om))
  index="$indexes[1]"
  [[ -n "$index" ]] || { stop_task '未收到 CMake File API 的索引。'; return 1; }
  model="$(jq -er '.reply["codemodel-v2"].jsonFile' "$index")" || return 1
  [[ "$model" == codemodel-*.json && "$model" != */* ]] || return 1
  while IFS= read -r target; do
    [[ $target == target-*.json && $target != */* ]] || continue
    artifact="$(jq -er 'select(.type=="EXECUTABLE") | .artifacts[0].path // empty' "$reply_dir/$target")" || continue
    candidate="$dir/$artifact"
    [[ "${candidate:A}" == "$ROOT/$dir/"* && -f "$candidate" && -x "$candidate" ]] && programs+=("$candidate")
  done < <(jq -r '.configurations[] | select(.name=="Debug" or .name=="") | .targets[].jsonFile' "$reply_dir/$model")
  select_target '可执行目标' "${programs[@]}" || return
  execute "./$CHOICE"
}

# 两种语言共用构建目录，清理前核对源目录。
cmake_action() {
  local config=Debug compiler="${CC:-cc}" current query
  [[ $OP != release ]] || config=Release
  [[ $KIND != cpp ]] || compiler="${CXX:-c++}"
  local dir="build/jobs-${config:l}"
  require_tool cmake cmake --version || return
  if [[ $OP != clean ]]; then
    require_tool "$compiler" '' --version || { message '请检查 Xcode 命令行工具和 CC / CXX。'; return 1; }
  fi
  if [[ $OP == test || $OP == doctor ]]; then require_tool ctest cmake --version || return; fi
  [[ $OP != doctor ]] || return 0
  for current in build "$dir" "$dir/CMakeCache.txt" "$dir/.cmake" "$dir/.cmake/api" "$dir/.cmake/api/v1" "$dir/.cmake/api/v1/query" "$dir/.cmake/api/v1/query/codemodel-v2"; do
    [[ ! -L "$current" ]] || { stop_task "拒绝使用符号链接 $current"; return 1; }
  done
  if [[ $OP == clean ]]; then
    for current in build/jobs-debug build/jobs-release; do
      [[ ! -L "$current" ]] && regular "$current/CMakeCache.txt" && /usr/bin/grep -Fqx "CMAKE_HOME_DIRECTORY:INTERNAL=$ROOT" "$current/CMakeCache.txt" || continue
      config=Debug
      [[ $current != *-release ]] || config=Release
      execute cmake --build "$current" --config "$config" --target clean || return
    done
    return 0
  fi
  if [[ $OP == run ]]; then
    query="$dir/.cmake/api/v1/query"
    /bin/mkdir -p "$query" || return
    [[ -e "$query/codemodel-v2" ]] || : > "$query/codemodel-v2" || return
  fi
  execute cmake -S . -B "$dir" "-DCMAKE_BUILD_TYPE=$config" || return
  [[ $OP != configure ]] || return 0
  execute cmake --build "$dir" --config "$config" || return
  case "$OP" in
    test) execute ctest --test-dir "$dir" -C Debug --output-on-failure --no-tests=error ;;
    run) run_cmake_target "$dir" ;;
  esac
}

# 有 Gemfile 时遵循项目的 Bundler 环境。
ruby_action() {
  local -a prefix entries
  require_tool ruby ruby --version || return
  if regular Gemfile; then
    require_tool bundle ruby --version || return
    export BUNDLE_GEMFILE="$ROOT/Gemfile"
    prefix=(bundle exec)
  elif [[ $OP == deps || $OP == check ]]; then
    stop_task '该工程没有 Gemfile，不能使用 Bundler 管理依赖。'
    return 1
  fi
  case "$OP" in
    doctor)
      if regular Rakefile; then require_tool rake ruby --version || return; fi
      return 0 ;;
    deps) execute bundle install ;;
    check) execute bundle check ;;
    run)
      local file
      for file in main.rb app.rb; do
        regular "$file" && entries+=("$file")
      done
      if (( ! $#entries )); then entries=(bin/*(N.) ./*.rb(N.)); fi
      select_target 'Ruby 入口' "${entries[@]}" || return
      execute "${prefix[@]}" ruby -- "$CHOICE" ;;
    tasks|test)
      if regular Rakefile; then
        if [[ $OP == tasks ]]; then execute "${prefix[@]}" rake -T; else execute "${prefix[@]}" rake test; fi
      elif [[ $OP == test && -d spec ]]; then
        execute "${prefix[@]}" rspec
      else
        stop_task '请提供 Rakefile 或使用含 spec/ 的测试工程。'
      fi ;;
  esac
}

# 使用隔离模式调用工具模块，避免错把工程里的 pip.py、build.py 当成工具。
require_python_module() {
  local py="$1" module="$2"
  probe "$py" -I -m "$module" --version && return 0
  if [[ $OP == doctor ]]; then
    stop_task "请检查 $py 的 $module 模块。"
    return 1
  elif [[ $module == pip ]]; then
    execute "$py" -I -m ensurepip || return
  else
    acquire "$py" -I -m pip install "$module" || return
  fi
  probe "$py" -I -m "$module" --version || stop_task "准备后仍不能运行 $module。"
}

# 体检与业务共用虚拟环境归属检查，仅业务允许创建目录。
python_action() {
  local py=.venv/bin/python file
  local -a entries
  [[ ! -L .venv && ! -L .venv/bin ]] || { stop_task '请使用工程自己的 .venv 目录。'; return 1; }
  if [[ ! -e .venv ]]; then
    require_tool python3 python --version || return
    if [[ $OP == doctor ]]; then
      require_python_module python3 pip
      return
    fi
    execute python3 -I -m venv .venv || return
  fi
  regular .venv/pyvenv.cfg && probe "$py" --version && "$py" -I -c 'import os,sys;sys.exit(sys.version_info.major!=3 or sys.prefix==sys.base_prefix or not os.path.samefile(sys.prefix,".venv"))' || { stop_task '请检查 .venv，已有目录不会被覆盖。'; return 1; }
  [[ $OP != venv ]] || return 0
  export VIRTUAL_ENV="$ROOT/.venv"
  path=("$VIRTUAL_ENV/bin" $path)
  if [[ $OP == doctor || $OP == deps || $OP == check || $OP == build ]]; then
    require_python_module "$py" pip || return
  fi
  case "$OP" in
    deps)
      if regular requirements.txt; then execute "$py" -I -m pip install -r requirements.txt
      elif regular pyproject.toml || regular setup.py; then execute "$py" -I -m pip install .
      else
        require_python_module "$py" pipenv || return
        PIPENV_PIPFILE="$ROOT/Pipfile" execute "$py" -I -m pipenv install
      fi ;;
    check) execute "$py" -I -m pip check ;;
    build)
      require_python_module "$py" build || return
      execute "$py" -I -m build ;;
    test)
      if "$py" -m pytest --version >/dev/null 2>&1; then
        execute "$py" -m pytest
      elif [[ -d tests ]]; then
        execute "$py" -m unittest discover -s tests
      else
        execute "$py" -m unittest discover
      fi ;;
    run)
      for file in main.py app.py __main__.py; do regular "$file" && entries+=("$file"); done
      if (( ! $#entries )); then entries=(./*.py(N.) src/main.py(N.) */__main__.py(N.)); fi
      entries=("${(@)entries:#./setup.py}")
      select_target 'Python 入口' "${entries[@]}" || return
      execute "$py" "$CHOICE" ;;
  esac
}

# 将白名单内的动作分发到唯一实现。
run_language_action() {
  case "$KIND" in
    rust) rust_action ;;
    java) java_action ;;
    go) go_action ;;
    c|cpp) cmake_action ;;
    ruby) ruby_action ;;
    python) python_action ;;
  esac
}

# 打印状态并透传原始退出码。
finish_action() {
  local result=$1 text
  if (( result == 0 )); then
    text="✔ $TASK 已完成"
    print -r -- "$GREEN$text$RESET"
  else
    text="✖ $TASK 停止，退出码 $result"
    print -r -- "$RED$text$RESET" >&2
  fi
  print -r -- "$text" >> "$LOG_FILE"
  return "$result"
}

# 确认与复核均通过后再执行业务。
main() {
  show_script_intro_and_wait "$@" || return $? # 只放行明确确认的动作或只读计划。
  validate_root "$@" || return $?             # 复核当前选择，禁止向上寻找工程。
  initialize_runtime || return $?             # 初始化路径和日志，复核清理范围。
  run_language_action                         # 只执行本次操作。
  finish_action "$?"                          # 回传真实退出码。
}

main "$@"
