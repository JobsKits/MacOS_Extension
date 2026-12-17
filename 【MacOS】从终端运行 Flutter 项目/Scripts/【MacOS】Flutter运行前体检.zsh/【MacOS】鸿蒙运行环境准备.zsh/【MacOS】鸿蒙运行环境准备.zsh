#!/bin/zsh
# Created by Jobs on 2026年11月10日，星期二.
# 供当前运行器 source：原地承接鸿蒙 SDK、工具链、平台与依赖准备，不启动 App。
# 项目绑定与新增平台有备份；已有平台、业务源码与第三方插件不重写。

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

typeset -g JOBS_HARMONY_PREPARE_PACKAGE="${${(%):-%x}:A:h}"
typeset -g JOBS_HARMONY_PREPARE_RUN=""
typeset -g JOBS_HARMONY_PREPARE_OHPM="" JOBS_HARMONY_PREPARE_HVIGOR=""

jobs_hpr_command() {
    local name="$1" seconds="$2"
    shift 2
    RUN_BOUNDED_STREAM=1 run_bounded "$seconds" "$LOG_FILE.harmony-prepare.$name" "$@"
}

jobs_hpr_command_in_ohos() (
    cd -- "$PROJECT_PATH/ohos" || return 1
    jobs_hpr_command "$@"
)

jobs_hpr_command_in_project() (
    cd -- "$PROJECT_PATH" || return 1
    jobs_hpr_command "$@"
)

jobs_hpr_backup_project() {
    local item="" target=""
    JOBS_HARMONY_PREPARE_RUN="$(umask 077; /usr/bin/mktemp -d "${${TMPDIR:-/tmp}%/}/JobsHarmonyRun.XXXXXX")" || return 1
    /bin/mkdir "$JOBS_HARMONY_PREPARE_RUN/before" || return 1
    for item in pubspec.yaml pubspec.lock pubspec_overrides.yaml .metadata .fvmrc .fvm/fvm_config.json .dart_tool/package_config.json .flutter-plugins-dependencies; do
        [[ ! -L "$PROJECT_PATH/$item" ]] || { log "✖ 配置不是普通文件，保留并停止：$item"; return 1; }
        [[ -f "$PROJECT_PATH/$item" ]] || continue
        target="$JOBS_HARMONY_PREPARE_RUN/before/$item"
        /bin/mkdir -p "${target:h}" && /bin/cp -p "$PROJECT_PATH/$item" "$target" || return 1
    done
    log "➤ 原配置备份：$JOBS_HARMONY_PREPARE_RUN/before；SDK 绑定事务另由随包管理器保存并恢复。"
}

jobs_hpr_prepare_sdk() {
    local result=0 needs_prepare=0 manager="$(jobs_layout_file "$JOBS_HARMONY_PREPARE_PACKAGE/Resources/Tools/ManageHarmonyFlutterVersion.zsh")"
    [[ -s "$manager" && ! -L "$manager" ]] || { log '✖ 随包鸿蒙 SDK 管理器缺失，已停止当前准备。'; return 1; }
    if [[ "${JOBS_HARMONY_PREPARE_FORCE_PRIVATE:-0}" == 1 ]]; then
        # 后台准备先取得私有SDK，避免能力探测触碰当前运行使用的共享SDK缓存。
        needs_prepare=1
    else
        jobs_hpr_command sdk-capabilities 60 "$FLUTTER_BIN" build -h || result=$?
        if (( result != 0 )) || ! /usr/bin/grep -Eq '^[[:space:]]*hap[[:space:]]' "$LOG_FILE.harmony-prepare.sdk-capabilities"; then
            needs_prepare=1
        else
            result=0
            /bin/zsh "$manager" --project "$PROJECT_PATH" --verify-sdk "${FLUTTER_BIN:A:h:h}" || result=$?
            case "$result" in
                0) ;;
                65) needs_prepare=1 ;;
                *) log '✖ 当前 SDK 版本或工程约束无法可靠核验，保留原绑定，未猜测版本继续。'; return "$result" ;;
            esac
        fi
    fi
    if (( needs_prepare )); then
        if [[ "${PROJECT_SDK_PROFILE:-}" == ohos ]]; then
            log '✖ 工程指定的鸿蒙 SDK 未通过 HAP 或版本约束核验，保留本轮绑定，已停止。'
            return 1
        fi
        if (( ${+functions[sf_harmony_resolve_setup_sdk]} )) && [[ "${SF_HARMONY_SETUP_RECOVERY:-}" == 1 ]]; then
            sf_harmony_resolve_setup_sdk "$manager" "$result" || return $?
        else
            log '▶ 当前 SDK 不满足 HAP 或项目版本约束，直接在本轮运行中准备正式鸿蒙 SDK 与项目级绑定。'
            /bin/zsh "$manager" --project "$PROJECT_PATH" --prepare-for-run || return $?
            [[ -x "$PROJECT_PATH/.fvm/flutter_sdk/bin/flutter" ]] || { log '✖ 鸿蒙 SDK 准备后项目绑定仍不可用。'; return 1; }
            FLUTTER_BIN="${PROJECT_PATH}/.fvm/flutter_sdk/bin/flutter"
            FLUTTER_BIN="${FLUTTER_BIN:A}"
        fi
        jobs_hpr_command sdk-capabilities 60 "$FLUTTER_BIN" build -h || return $?
        /usr/bin/grep -Eq '^[[:space:]]*hap[[:space:]]' "$LOG_FILE.harmony-prepare.sdk-capabilities" || { log '✖ 准备后的 SDK 仍不提供 HAP 构建能力。'; return 1; }
    fi
}

# 在私有暂存工程生成，仅原子发布全新的 ohos/，不让 create 改写已有工程文件。
jobs_hpr_prepare_platform() {
    local file="" name="" stage="$JOBS_HARMONY_PREPARE_RUN/platform" result=0
    if [[ -e "$PROJECT_PATH/ohos" || -L "$PROJECT_PATH/ohos" ]]; then
        [[ -d "$PROJECT_PATH/ohos" && ! -L "$PROJECT_PATH/ohos" ]] || { log '✖ 已有 ohos 不是普通目录，保留并停止。'; return 1; }
        for file in build-profile.json5 oh-package.json5 AppScope/app.json5; do
            [[ -f "$PROJECT_PATH/ohos/$file" && ! -L "$PROJECT_PATH/ohos/$file" ]] || { log "✖ 已有 ohos/ 缺少 $file，保留原文件，不重新生成覆盖。"; return 1; }
        done
        return 0
    fi
    name="$(/usr/bin/awk '/^name:[[:space:]]*/ { sub(/^name:[[:space:]]*/, ""); sub(/[[:space:]]+#.*/, ""); print; exit }' "$PROJECT_PATH/pubspec.yaml")"
    name="${(Q)name}"
    [[ "$name" =~ '^[a-z][a-z0-9_]*$' ]] || { log '✖ 无法可靠读取工程包名，未生成鸿蒙平台。'; return 1; }
    /bin/mkdir "$stage" && /bin/cp -p "$PROJECT_PATH/pubspec.yaml" "$stage/pubspec.yaml" || return 1
    log "▶ 缺少 ohos/，在备份旁的私有工程生成鸿蒙平台：$stage；只发布新增目录，不改写现有 lib、Pub 配置或其它平台。"
    (
        cd -- "$stage" || return 1
        jobs_hpr_command create-platform 300 "$FLUTTER_BIN" create --platforms ohos --no-pub --project-name "$name" .
    ) || return $?
    for file in build-profile.json5 oh-package.json5 AppScope/app.json5; do
        [[ -f "$stage/ohos/$file" && ! -L "$stage/ohos/$file" ]] || { log '✖ 生成结果缺少鸿蒙工程清单，未发布目录。'; return 1; }
    done
    /usr/bin/osascript -l JavaScript - "$stage/ohos" "$PROJECT_PATH/ohos" <<'JXA' || return $?
ObjC.import('Foundation');
function run(a) {
    if (!$.NSFileManager.defaultManager.moveItemAtPathToPathError(a[0], a[1], null)) {
        throw Error('ohos 目标已出现或无法原子发布，保留原工程与生成现场。');
    }
}
JXA
    log '✓ 已发布新的 ohos/；现有源码与配置保持原样，签名和业务插件继续按实际能力复核。'
}

jobs_hpr_java17_ok() {
    local directory="$1"
    [[ -x "$directory/bin/java" && -x "$directory/bin/javac" ]] || return 1
    jobs_hpr_command java-version 30 "$directory/bin/java" -version &&
        jobs_hpr_command javac-version 30 "$directory/bin/javac" -version || return $?
    /usr/bin/grep -Eq 'version "17([.\"]|$)' "$LOG_FILE.harmony-prepare.java-version" &&
        /usr/bin/grep -Eq '^javac 17([.[:space:]]|$)' "$LOG_FILE.harmony-prepare.javac-version"
}

jobs_hpr_system_java17() {
    /usr/libexec/java_home -v 17 2>/dev/null
}

jobs_hpr_prepare_java17() {
    local root="$1" candidate="" brew="" prefix=""
    for candidate in "${JAVA_HOME:-}" "$root/jbr/Contents/Home" "$root/jbr" "$root/jre/Contents/Home" "$(jobs_hpr_system_java17)"; do
        [[ -n "$candidate" ]] || continue
        jobs_hpr_java17_ok "$candidate" || continue
        export JAVA_HOME="$candidate" PATH="$candidate/bin:$PATH"
        return 0
    done
    for candidate in "${commands[brew]:-}" /opt/homebrew/bin/brew /usr/local/bin/brew; do
        [[ -x "$candidate" ]] || continue
        brew="$candidate"
        break
    done
    [[ -n "$brew" ]] || { log '✖ 未找到本机 Homebrew，当前流程无法获取所需 JDK 17；保留准备现场，未继续构建。'; return 1; }
    if jobs_hpr_command java-prefix 30 "$brew" --prefix openjdk@17; then
        prefix="$(/bin/cat "$LOG_FILE.harmony-prepare.java-prefix")"
        candidate="$prefix/libexec/openjdk.jdk/Contents/Home"
        if jobs_hpr_java17_ok "$candidate"; then
            export JAVA_HOME="$candidate" PATH="$candidate/bin:$PATH"
            return 0
        fi
    fi
    log '📥 鸿蒙运行需要健康 JDK 17；来源：https://formulae.brew.sh/formula/openjdk@17；目标：当前 Homebrew 的 openjdk@17，不修改全局 Java。'
    if (( ${+functions[jobs_sdk_retry]} )); then
        JOBS_SDK_LOG_REPLACED=1 jobs_sdk_retry '鸿蒙运行 JDK 17' "$LOG_FILE.harmony-prepare.java-install" jobs_brew_retry_route jobs_hpr_command java-install 1800 /usr/bin/env HOMEBREW_NO_AUTO_UPDATE=1 "$brew" install openjdk@17 || return $?
    else
        jobs_brew_via_route jobs_hpr_command java-install 1800 /usr/bin/env HOMEBREW_NO_AUTO_UPDATE=1 "$brew" install openjdk@17 || return $?
    fi
    jobs_hpr_command java-prefix 30 "$brew" --prefix openjdk@17 || return $?
    prefix="$(/bin/cat "$LOG_FILE.harmony-prepare.java-prefix")"
    candidate="$prefix/libexec/openjdk.jdk/Contents/Home"
    jobs_hpr_java17_ok "$candidate" || { log '✖ JDK 安装后编译器或运行时仍未通过 17 版本复检。'; return 1; }
    export JAVA_HOME="$candidate" PATH="$candidate/bin:$PATH"
}

jobs_hpr_prepare_tools() {
    local creator="$(jobs_layout_file "$JOBS_HARMONY_PREPARE_PACKAGE/Resources/Tools/CreateHarmonySimulator.zsh")"
    local receipt="$JOBS_HARMONY_PREPARE_RUN/toolchain-root" root="" directory="" tool="" candidate="" node="" java=""
    [[ -s "$creator" && ! -L "$creator" ]] || { log '✖ 随包鸿蒙工具获取器缺失。'; return 1; }
    : > "$receipt" || return 1
    JOBS_HARMONY_RUN_PREPARE=1 JOBS_HARMONY_TOOLS_RECEIPT="$receipt" /bin/zsh "$creator" --tools-only || return $?
    IFS= read -r root < "$receipt" || return 1
    [[ "$root" == /* && "$root" != *[[:cntrl:]]* && -d "$root" && ! -L "$root" ]] || { log '✖ 工具获取器没有返回可用的本机目录，已停止。'; return 1; }
    export DEVECO_STUDIO_HOME="$root" TOOL_HOME="$root"
    export DEVECO_SDK_HOME="${DEVECO_SDK_HOME:-$root/sdk}"
    export OHOS_SDK_HOME="${OHOS_SDK_HOME:-$DEVECO_SDK_HOME/default/openharmony}"
    if [[ "${PROJECT_SDK_PROFILE:-}" == ohos ]]; then
        [[ ! -d "$root/tools/node" ]] || export DEVECO_NODE_HOME="$root/tools/node"
        [[ ! -d "$root/tools/hvigor" ]] || export DEVECO_HVIGOR_HOME="$root/tools/hvigor"
    fi
    for directory in ets native toolchains; do
        [[ -d "$OHOS_SDK_HOME/$directory" ]] || { log "✖ 配套 SDK 缺少 $directory：$OHOS_SDK_HOME"; return 1; }
    done
    for directory in "$root/node/bin" "$root/node" "$root/tools/node/bin" "$root/tools/node" "$root/tool/node/bin" \
        "$root/ohpm/bin" "$root/tools/ohpm/bin" "$root/hvigor/bin" "$root/tools/hvigor/bin" "$OHOS_SDK_HOME/toolchains"; do
        [[ ! -d "$directory" || ":$PATH:" == *":$directory:"* ]] || export PATH="$directory:$PATH"
    done
    jobs_hpr_prepare_java17 "$root" || return $?
    rehash
    node="${commands[node]:-}"
    java="${JAVA_HOME:+$JAVA_HOME/bin/java}"
    [[ -n "$java" ]] || java="${commands[java]:-}"
    JOBS_HARMONY_PREPARE_OHPM="${commands[ohpm]:-}"
    JOBS_HARMONY_PREPARE_HVIGOR="$PROJECT_PATH/ohos/hvigorw"
    [[ -f "$JOBS_HARMONY_PREPARE_HVIGOR" && ! -L "$JOBS_HARMONY_PREPARE_HVIGOR" ]] || JOBS_HARMONY_PREPARE_HVIGOR="${commands[hvigorw]:-}"
    [[ -x "$node" && -x "$java" && -x "$JOBS_HARMONY_PREPARE_OHPM" && -f "$JOBS_HARMONY_PREPARE_HVIGOR" && -x "$OHOS_SDK_HOME/toolchains/hdc" ]] || { log '✖ 工具包缺少 Node、Java、OHPM、Hvigor 或 HDC，保留现场。'; return 1; }
    jobs_hpr_command node-version 30 "$node" --version &&
        jobs_hpr_command java-version 30 "$java" -version &&
        jobs_hpr_command ohpm-version 30 "$JOBS_HARMONY_PREPARE_OHPM" --version &&
        jobs_hpr_command hdc-version 30 "$OHOS_SDK_HOME/toolchains/hdc" -v
}

jobs_hpr_prepare_dependencies() {
    local verifier="$(jobs_layout_file "$JOBS_HARMONY_PREPARE_PACKAGE/Resources/Flutter运行前体检.jxa")" result=0
    jobs_hpr_command_in_project pub-get 900 "$FLUTTER_BIN" pub get || return $?
    [[ -s "$verifier" && ! -L "$verifier" ]] || { log '✖ 随包鸿蒙插件核验器缺失。'; return 1; }
    jobs_hpr_command plugins 30 /usr/bin/osascript -l JavaScript "$verifier" ohos "$PROJECT_PATH" "${FLUTTER_BIN:A:h:h}" || result=$?
    if (( result != 0 )); then
        log '✖ 工具与工程已准备；现有原生插件的鸿蒙支持未通过，保留供应商源码，不跳过能力继续运行。'
        return "$result"
    fi
    jobs_hpr_command_in_ohos ohpm-install 1800 "$JOBS_HARMONY_PREPARE_OHPM" install &&
        jobs_hpr_command_in_ohos hvigor-sync 1800 /bin/sh "$JOBS_HARMONY_PREPARE_HVIGOR" --sync
}

jobs_flutter_prepare_harmony_for_run() {
    local diagnostic_key="${1:-}"
    [[ -n "$diagnostic_key" && "$diagnostic_key" != *[[:cntrl:]]* ]] || return 2
    [[ -d "$PROJECT_PATH" && ! -L "$PROJECT_PATH" && -f "$PROJECT_PATH/pubspec.yaml" && ! -L "$PROJECT_PATH/pubspec.yaml" ]] || { log '✖ 当前项目身份无效，未准备环境。'; return 1; }
    log '▶ 当前鸿蒙运行：直接准备缺失 SDK、工具、平台与依赖，完成后由本轮运行器复检并继续；Ctrl+C 取消。'
    jobs_hpr_backup_project || return $?
    jobs_hpr_prepare_sdk || return $?
    jobs_hpr_prepare_platform || return $?
    jobs_hpr_prepare_tools || return $?
    jobs_hpr_prepare_dependencies || return $?
    REPLY="$diagnostic_key"
    log '✓ 本轮鸿蒙环境准备完成，继续复检工具链、设备授权与运行条件。'
}
