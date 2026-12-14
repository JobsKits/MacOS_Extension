#!/bin/zsh
# 用途：从 Finder 或终端运行 RN、Android、鸿蒙、Web、uni-app 项目操作。
# 范围：仅当前工程、已选择的工具链及明确选定的依赖快照。Ctrl+C 退出。

PROJECT=""
KIND=""
ACTION=""
TARGET=""
SNAPSHOT=""
LOG=""
JS_MANAGER=""
ANDROID_SDK=""
ADB=""
OHPM=""
HDC=""
HARMONY_SDK=""
HARMONY_TOOL_ROOT=""
WORKER_FILE=""
typeset -a EXPO GRADLE HVIGOR

fail() {
  print -u2 -r -- "$*"
  [[ -z "$LOG" ]] || print -r -- "失败 $*" >> "$LOG"
  return 1
}

# 自述首行使用本次右键动作的显示名称，独立运行以文件名标识。
usage() {
  local title="${JOBS_CONTEXT_MENU_TITLE:-}"
  unset JOBS_CONTEXT_MENU_TITLE
  if [[ -z "$title" || "$title" == *[[:cntrl:]]* ]]; then
    title="${${(%):-%x}:t}"
  fi
  local -a headings=("$title")
  if [[ "$ACTION" == run && -n "$PROJECT" && -d "$PROJECT" ]]; then
    headings+=("运行项目：${(V)PROJECT:t}")
  fi
  if [[ -t 1 && -n ${TERM:-} && $TERM != dumb && ! -v NO_COLOR && ${PLAIN_OUTPUT:-0} != 1 ]]; then
    printf '\033[1;31m%s\033[0m\n' "${headings[@]}"
  else
    print -rl -- "${headings[@]}"
  fi
  print -r -- 'Jobs 大前端开发辅助工具'
  print -r -- '用法 JobsFrontendTools.sh <rn|android|harmony|web|uniapp> <run|configure|build|pull|export|import|upgrade|automation|doctor|clean> <工程目录> [目标] [快照路径]'
  print -r -- '按回车继续，Ctrl+C 或输入结束取消。清理、导入及升级单独展示范围并确认。'
  print -r -- '运行、构建及依赖安装会执行当前工程的脚本。请只用于信任的工程。'
  if [[ "$KIND" == uniapp && ( "$ACTION" == run || "$ACTION" == build ) ]]; then
    print -r -- '选择目标后检查项目的 uni-app CLI，缺失时按项目清单补齐依赖。'
  fi
  print -r -- '将本轮操作状态记录到系统临时目录的私有日志。原生工具的交互输出保留在当前终端。'
}

terminal_colors_available() {
  [[ -n ${TERM:-} && $TERM != dumb && ! -v NO_COLOR &&
     ${PLAIN_OUTPUT:-0} != 1 && ${IS_SOURCETREE_RUNTIME:-0} != 1 ]] &&
    ! /usr/bin/env | LC_ALL=C /usr/bin/grep -qiE '^(SOURCETREE|SOURCE_TREE)'
}

prompt() {
  local answer
  if [[ -t 0 && -t 2 ]] && terminal_colors_available; then
    printf '\033[1;31m%s\033[0m ' "$1" >&2
  else
    printf '%s ' "$1" >&2
  fi
  IFS= read -r answer || return 130
  [[ "$answer" == "${2:-}" ]]
}

frontend_success() {
  local message="✔ $1"
  if [[ -t 1 ]] && terminal_colors_available; then
    printf '\033[1;32m%s\033[0m\n' "$message"
  else
    print -r -- "$message"
  fi
  print -r -- "$message" >> "$LOG"
}

step() {
  local tool="$1" result
  print -r -- "开始 ${tool:t}" >> "$LOG"
  "$@"
  result=$?
  print -r -- "结束 ${tool:t}，退出码 $result" >> "$LOG"
  return "$result"
}

has_file() {
  [[ -f "$1" && ! -L "$1" ]]
}

pjson() {
  /usr/bin/plutil -extract "$1" raw -expect string -o - "$PROJECT/package.json" 2>/dev/null
}

has_package_dependency() {
  local section
  for section in dependencies devDependencies peerDependencies optionalDependencies; do
    if pjson "$section.$1" >/dev/null; then return 0; fi
  done
  return 1
}

find_project_kind() {
  local file manifest tool suffix
  if has_file "$PROJECT/pubspec.yaml" && /usr/bin/grep -Eq '^[[:space:]]*(sdk[[:space:]]*:[[:space:]]*flutter([[:space:]#]|$)|uses-material-design[[:space:]]*:)|^flutter[[:space:]]*:[[:space:]]*(#.*)?$' "$PROJECT/pubspec.yaml"; then
    return 1
  fi
  if has_package_dependency '@dcloudio/uni-app' ||
     { has_file "$PROJECT/manifest.json" && has_file "$PROJECT/pages.json"; } ||
     { has_file "$PROJECT/src/manifest.json" && has_file "$PROJECT/src/pages.json"; }; then
    print uniapp
    return
  fi
  for file in react-native expo; do
    if has_package_dependency "$file"; then
      print rn
      return
    fi
  done
  if has_file "$PROJECT/oh-package.json5" && has_file "$PROJECT/build-profile.json5"; then
    print harmony
    return
  fi
  if [[ -f $PROJECT/settings.gradle || -f $PROJECT/settings.gradle.kts || -f $PROJECT/build.gradle || -f $PROJECT/build.gradle.kts ]]; then
    for manifest in "$PROJECT"/src/main/AndroidManifest.xml(N.) "$PROJECT"/*/src/main/AndroidManifest.xml(N.) "$PROJECT"/settings.gradle*(N.) "$PROJECT"/build.gradle*(N.); do
      if [[ ${manifest:t} == AndroidManifest.xml ]] ||
         /usr/bin/grep -Eq 'com\.android\.(application|library|dynamic-feature|test)|com\.android\.tools\.build:gradle' "$manifest"; then
        print android
        return
      fi
    done
  fi
  if has_file "$PROJECT/package.json"; then
    for file in vite vue react-dom next nuxt nuxt3 '@angular/core' svelte '@sveltejs/kit' astro '@remix-run/react' react-scripts '@vue/cli-service' solid-js preact '@builder.io/qwik' parcel '@vitejs/plugin-react' webpack-dev-server; do
      if has_package_dependency "$file"; then
        print web
        return
      fi
    done
  fi
  if has_file "$PROJECT/index.html" || has_file "$PROJECT/angular.json"; then
    print web
    return
  fi
  for tool in vite next nuxt svelte astro remix; do
    for suffix in js ts mjs mts cjs cts; do
      if has_file "$PROJECT/$tool.config.$suffix"; then
        print web
        return
      fi
    done
  done
  return 1
}

# 选择一个明确候选值，设备入口可要求单项也必须确认。
select_option() {
  local choose_single=0
  if [[ "$1" == --choose ]]; then
    choose_single=1
    shift
  fi
  local title="$1" candidate selection
  shift
  (( $# > 0 )) || { fail "没有可用选项（$title）。"; return 1; }
  if (( $# == 1 && ! choose_single )); then
    print -r -- "$1"
    return
  fi
  command -v fzf >/dev/null && command fzf --version >/dev/null ||
    { fail "“$title”需要 fzf。安装或修复 fzf 后重试，也可在终端明确传入目标。"; return 1; }
  selection="$(printf '%s\n' "$@" | FZF_DEFAULT_OPTS= FZF_DEFAULT_OPTS_FILE= fzf --no-multi --height=45% --layout=reverse --prompt="$title › " --bind='left:abort')" || return 130
  for candidate in "$@"; do
    if [[ "$selection" == "$candidate" ]]; then
      print -r -- "$selection"
      return
    fi
  done
  return 130
}

# 在同一个终端复用现有模拟器创建器，仅回传本轮创建的设备身份。
frontend_create_simulator() {
  local platform="$1" worker="$WORKER_FILE" creator script receipt row identity result=0
  local -a arguments=(--create)
  case "$platform" in
    IOS) arguments=() ;;
    Android|Harmony) ;;
    *) return 2 ;;
  esac
  script="Create${platform}Simulator.zsh"
  for creator in "${worker:h}/SimulatorCreators/$script" \
    "${worker:h:h:h:h:h}/JobsDesktopTools.app/Contents/Resources/$script" \
    "${worker:h:h:h}/【MacOS】Jobs${platform}SimulatorCreator/Scripts/【MacOS】$script/【MacOS】$script"; do
    [[ -s "$creator" && -f "$creator" && ! -L "$creator" ]] && break
  done
  [[ -s "$creator" && -f "$creator" && ! -L "$creator" ]] ||
    { fail "找不到 $platform 模拟器创建脚本，请更新完整的前端开发辅助工具。"; return 1; }
  receipt="$(/usr/bin/mktemp "${LOG}.created.XXXXXXXX")" || return
  print -u2 -r -- "正在新建 $platform 模拟器。"
  JOBS_FLUTTER_CREATE_AND_RUN=1 JOBS_FLUTTER_CREATED_DEVICE_FILE="$receipt" \
    step /bin/zsh "$creator" "${arguments[@]}" >&2 || result=$?
  if [[ -f "$receipt" && ! -L "$receipt" && -O "$receipt" ]]; then row="$(<"$receipt")"; fi
  /bin/rm -f -- "$receipt"
  (( result == 0 )) || return "$result"
  [[ -n "$row" ]] || return 130
  identity="${row#*$'\t'}"
  [[ "$row" == "${platform:l}"$'\t'* && -n "$identity" && "$identity" != *[[:cntrl:]]* ]] ||
    { fail '模拟器创建回执无效，无法继续运行到本轮设备。'; return 1; }
  print -r -- "$identity"
}

select_target() {
  local title="$1" candidate
  shift
  if [[ -n "$TARGET" ]]; then
    for candidate in "$@"; do
      if [[ "$TARGET" == "$candidate" ]]; then
        print -r -- "$candidate"
        return
      fi
    done
    fail "目标不适用于当前工程或操作（$TARGET）。"
    return 1
  fi
  select_option "$title" "$@"
}

find_brew() {
  local candidate
  for candidate in "$(command -v brew)" /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [[ -x "$candidate" ]] && "$candidate" --version >/dev/null 2>&1; then
      print -r -- "$candidate"
      return
    fi
  done
  return 1
}

retry_download() {
  local delay=4 result output
  output="$(mktemp "${TMPDIR:-/tmp}/jobs-frontend-download.XXXXXXXX")" || return 1
  while true; do
    "$@" 2>&1 | /usr/bin/tee "$output"
    local -a results=( "${pipestatus[@]}" )
    result=${results[1]}
    if (( result == 0 || result == 130 || result == 143 || results[2] != 0 )); then
      break
    fi
    if ! /usr/bin/grep -Eiq 'timed? out|ECONNRESET|EAI_AGAIN|could not resolve host|unable to connect|temporary failure|SSL_ERROR_SYSCALL|HTTP (502|503|504)' "$output"; then
      break
    fi
    print -r -- "下载连接失败，${delay} 秒后重试。Ctrl+C 取消。"
    sleep "$delay" || break
    (( delay = delay < 30 ? delay * 2 : 60 ))
  done
  /bin/rm -- "$output"
  return "$result"
}

prepare_node() {
  local brew
  if ! command -v node >/dev/null || ! node --version >/dev/null 2>&1; then
    brew="$(find_brew)" || { fail '缺少可用 Node.js。请先准备 Homebrew 或按工程声明安装 Node.js。'; return 1; }
    if [[ -f "$PROJECT/.nvmrc" || -f "$PROJECT/.node-version" || -f "$PROJECT/.tool-versions" ]]; then
      fail '工程固定了运行时版本。请先用工程的版本管理器切换 Node.js，再运行本工具。'
      return 1
    fi
    print -r -- '通过当前 Homebrew 准备 Node.js。'
    HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 retry_download "$brew" install node || return
    export PATH="${brew:h}:$PATH"
  fi
  print -r -- "Node.js $(node --version)"
}

prepare_js_manager() {
  local declared manager version npm_dir required semver
  prepare_node || return
  declared="$(pjson packageManager)"
  manager="${declared%%@*}"
  if [[ -z "$manager" ]]; then
    local -a detected=()
    [[ ! -f "$PROJECT/pnpm-lock.yaml" ]] || detected+=(pnpm)
    [[ ! -f "$PROJECT/yarn.lock" ]] || detected+=(yarn)
    [[ ! -f "$PROJECT/bun.lock" && ! -f "$PROJECT/bun.lockb" ]] || detected+=(bun)
    [[ ! -f "$PROJECT/package-lock.json" && ! -f "$PROJECT/npm-shrinkwrap.json" ]] || detected+=(npm)
    (( ${#detected} <= 1 )) || { fail '多个包管理器锁文件同时存在，请在 package.json 声明 packageManager。'; return 1; }
    manager="${detected[1]:-npm}"
  fi
  case "$manager" in
    npm|pnpm|yarn|bun) ;;
    *) fail "无法使用工程声明的包管理器（$manager）。"; return 1 ;;
  esac
  JS_MANAGER="$(command -v "$manager")"
  [[ -x "$JS_MANAGER" ]] || { fail "缺少 $manager，请按 packageManager 声明准备工具。"; return 1; }
  version="$("$JS_MANAGER" --version)" || return
  print -r -- "$manager $version"
  required="$(pjson engines.node)"
  if [[ -n "$required" ]]; then
    npm_dir="$(command -v npm)"
    if [[ -n "$npm_dir" ]]; then
      semver="${npm_dir:A:h:h}/node_modules/semver"
      if [[ -d "$semver" ]] && ! node -e 'process.exit(require(process.argv[1]).satisfies(process.version, process.argv[2]) ? 0 : 1)' "$semver" "$required"; then
        fail "工程要求 Node.js $required。请切换后重试。"
        return 1
      fi
    fi
  fi
  if [[ "$declared" == *@* ]]; then
    local pinned="${${declared#*@}%%+*}"
    if [[ "$pinned" == <->.<->.<-> && "$version" != "$pinned" ]]; then
      fail "工程固定 $manager $pinned，当前版本为 $version。请使用工程指定的版本。"
      return 1
    fi
  fi
}

# 将 npm 的缓存权限问题恢复到当前用户的备用缓存，只重试一次。
is_npm_cache_permission_error() {
  local output="$1" cache="$2"
  /usr/bin/grep -Fq -- "error path $cache/" "$output" || return 1
  if /usr/bin/grep -Eq 'error code (EACCES|EPERM)([[:space:]]|$)' "$output"; then return 0; fi
  # npm 有时把缓存重命名权限错误包成 EEXIST。
  /usr/bin/grep -Eq 'error code EEXIST([[:space:]]|$)' "$output" &&
    /usr/bin/grep -Fq -- "error dest $cache/" "$output" &&
    /usr/bin/grep -Eq 'error .*\b(EACCES|EPERM):.*\brename\b' "$output"
}

# 执行依赖命令，并在可确认的本地缓存权限故障时回退。
run_npm_dependency_command() {
  local cache output result fallback="$HOME/Library/Caches/JobsFrontendTools/npm"
  cache="$("$JS_MANAGER" config get cache)" || return
  output="$(mktemp "${TMPDIR:-/tmp}/jobs-frontend-npm.XXXXXXXX")" || return
  step "$JS_MANAGER" "$@" 2>&1 | /usr/bin/tee "$output"
  local -a results=( "${pipestatus[@]}" )
  result=${results[1]}
  if (( result != 0 && result != 130 && result != 143 && results[2] == 0 )) &&
     [[ "$cache" == /* && "${cache%/}" != "${fallback%/}" ]] &&
     is_npm_cache_permission_error "$output" "${cache%/}"; then
    /bin/rm -- "$output"
    (umask 077; /bin/mkdir -p -- "$fallback") && [[ -d "$fallback" && ! -L "$fallback" && -O "$fallback" && -w "$fallback" ]] || {
      fail "无法使用当前用户的 npm 备用缓存（$fallback）。"
      return 1
    }
    print -r -- 'npm 缓存权限错误，切换到当前用户的备用缓存并重试。'
    print -r -- 'npm 缓存权限错误，使用当前用户备用缓存。' >> "$LOG"
    export npm_config_cache="$fallback" NPM_CONFIG_CACHE="$fallback"
    step "$JS_MANAGER" "$@"
    return
  fi
  /bin/rm -- "$output"
  return "$result"
}

# 依照当前包管理器和锁文件安装工程依赖。
install_js_dependencies() {
  local -a args
  case "${JS_MANAGER:t}" in
    npm)
      args=(install)
      if [[ -f "$PROJECT/package-lock.json" || -f "$PROJECT/npm-shrinkwrap.json" ]]; then args=(ci); fi
      npm_config_engine_strict=true run_npm_dependency_command "${args[@]}" "$@"
      return
      ;;
    pnpm)
      args=(install)
      if [[ -f "$PROJECT/pnpm-lock.yaml" ]]; then args+=(--frozen-lockfile); fi
      ;;
    yarn)
      args=(install)
      if [[ -f "$PROJECT/yarn.lock" ]]; then
        if [[ "$("$JS_MANAGER" --version)" == 1.* ]]; then args+=(--frozen-lockfile); else args+=(--immutable); fi
      fi
      ;;
    bun)
      args=(install)
      if [[ -f "$PROJECT/bun.lock" || -f "$PROJECT/bun.lockb" ]]; then args+=(--frozen-lockfile); fi
      ;;
  esac
  npm_config_engine_strict=true step "$JS_MANAGER" "${args[@]}"
}

# 查找并实测当前工程可解析的 Expo CLI，支持提升安装与 Yarn Plug'n'Play。
resolve_project_expo() {
  local cli
  local -a runtime=(node)
  EXPO=()
  if [[ "${JS_MANAGER:t}" == yarn && -f "$PROJECT/.pnp.cjs" ]]; then
    runtime=("$JS_MANAGER" node)
  fi
  cli="$("${runtime[@]}" -e '
    const path = require("node:path");
    const manifest = require.resolve("expo/package.json", { paths: [process.cwd()] });
    const { bin } = require(manifest);
    const entry = typeof bin === "string" ? bin : bin?.expo;
    if (!entry) process.exit(1);
    process.stdout.write(path.resolve(path.dirname(manifest), entry));
  ' 2>/dev/null)" || return 1
  if ! "${runtime[@]}" "$cli" --version >/dev/null 2>&1; then
    return 1
  fi
  EXPO=("${runtime[@]}" "$cli")
}

# 依赖安装完成后仍需确认工程实际可运行 Expo。
require_project_expo() {
  resolve_project_expo || fail '依赖已安装，但当前工程的 Expo CLI 不可用。请检查 expo 声明、锁文件及包管理器输出。'
}

# Expo 工程以 CLI 实测为准，其他工程沿用现有安装标记。
ensure_js_dependencies() {
  if [[ "$KIND" == rn ]] && has_package_dependency expo; then
    if resolve_project_expo; then return 0; fi
    print -r -- '当前工程的 Expo CLI 缺失或不可用，正在按工程锁文件安装依赖。'
    install_js_dependencies || return
    require_project_expo
    return
  fi
  if [[ -d "$PROJECT/node_modules" || -f "$PROJECT/.pnp.cjs" ]]; then
    return
  fi
  install_js_dependencies
}

# 按项目脚本的本地 bin 路径检查 uni，支持工作区提升和 Yarn Plug'n'Play。
check_project_uni() {
  local directory="$PROJECT" cli
  while true; do
    if [[ "${JS_MANAGER:t}" == yarn && -f "$directory/.pnp.cjs" ]]; then
      "$JS_MANAGER" run -B uni --version >/dev/null 2>&1
      return
    fi
    cli="$directory/node_modules/.bin/uni"
    if [[ -f "$cli" && -x "$cli" ]]; then
      "$cli" --version >/dev/null 2>&1
      return
    fi
    [[ "$directory" != / ]] || return 1
    directory="${directory:h}"
  done
}

ensure_uni_dependencies() {
  if check_project_uni; then return 0; fi
  print -r -- '当前工程的 uni-app CLI 缺失或不可用，正在按工程清单安装依赖。'
  local -a options=()
  if [[ "${JS_MANAGER:t}" == npm ]]; then options=(--include=dev); fi
  install_js_dependencies "${options[@]}" || return
  check_project_uni || fail '依赖安装后，当前工程的 uni-app CLI 仍不可用。请检查 DCloud 插件声明、锁文件及包管理器输出。'
}

scripts_for() {
  local prefix="$1"
  node -e '
    const scripts = require(process.argv[1]).scripts || {};
    const prefix = process.argv[2];
    for (const name of Object.keys(scripts).sort()) {
      if ((name === prefix || name.startsWith(prefix + ":")) && /^[a-zA-Z0-9:_-]+$/.test(name)) console.log(name);
    }
  ' "$PROJECT/package.json" "$prefix"
}

project_script() {
  step "$JS_MANAGER" run "$@"
}
# 在启动浏览器开发服务前说明终端与服务的关系。
show_browser_run_notice() {
  local title='温馨提示'
  local -a messages=(
    '浏览器中的页面由此终端运行的开发服务提供。使用页面时请保持终端开启，可以最小化窗口。'
    '关闭终端会停止开发服务。需要结束运行时，请在终端按 Ctrl+C。'
  )
  if [[ -t 1 && -n ${TERM:-} && $TERM != dumb && ! -v NO_COLOR && ${PLAIN_OUTPUT:-0} != 1 ]]; then
    printf '\033[1;33m%s\033[0m\n' "$title"
  else
    print -r -- "$title"
  fi
  print -rl -- "${messages[@]}"
  print -rl -- "$title" "${messages[@]}" >> "$LOG"
}
# 识别直接运行的 uni H5 开发脚本，并保留脚本声明的浏览器选项。
uni_h5_browser_mode() {
  local script_body argument mode=open
  script_body="$(pjson "scripts.$1")" || return 1
  local pattern='^[[:blank:]]*uni([[:blank:]]+dev)?([[:blank:]]+-[-[:alnum:]_./:=@,+]+([[:blank:]]+[-[:alnum:]_./:=@,+]+)*)?[[:blank:]]*$'
  [[ "$script_body" =~ "$pattern" ]] || return 1

  local -a words=( ${(z)script_body} )
  shift words
  [[ "${words[1]}" != dev ]] || shift words
  while (( ${#words} )); do
    argument="${words[1]}"
    shift words
    case "$argument" in
      --|-ssr|-ssr=*|--ssr|--ssr=*) return 1 ;;
      --open|--open=*|--no-open|--no-open=*) mode=configured ;;
      -p|--platform)
        [[ "${words[1]}" == h5 || "${words[1]}" == web ]] || return 1
        shift words
        ;;
      -p=*|--platform=*) [[ "${argument#*=}" == h5 || "${argument#*=}" == web ]] || return 1 ;;
      -p?*) return 1 ;;
    esac
  done
  print -r -- "$mode"
}

run_js_project() {
  local prefix="$1" selected discovered browser_mode=""
  shift
  local -a options=("$@")
  if [[ "$KIND" == uniapp ]]; then
    discovered="$(scripts_for "$prefix")" || return
    options=( "${(@f)discovered}" )
    options=( "${(@)options:#}" )
  else
    local name
    options=()
    for name in "$@"; do
      if pjson "scripts.$name" >/dev/null; then options+=("$name"); fi
    done
  fi
  selected="$(select_target '工程脚本' "${options[@]}")" || return
  if [[ "$prefix" == dev ]]; then
    if [[ "$KIND" == uniapp ]]; then
      browser_mode="$(uni_h5_browser_mode "$selected")" || browser_mode=""
    fi
    if [[ "$KIND" == web || -n "$browser_mode" ]]; then
      show_browser_run_notice
    fi
  fi
  if [[ "$KIND" == uniapp ]] && has_package_dependency '@dcloudio/vite-plugin-uni'; then
    ensure_uni_dependencies || return
    if [[ "$browser_mode" == open ]]; then
      local -a browser_args=(--open)
      if [[ "${JS_MANAGER:t}" == npm ]]; then browser_args=(-- --open); fi
      project_script "$selected" "${browser_args[@]}"
      return
    fi
  else
    ensure_js_dependencies || return
  fi
  project_script "$selected"
}

android_sdk() {
  local root="${1:-.}" configured home
  configured="$(/usr/bin/sed -n 's/^sdk\.dir[[:space:]]*=[[:space:]]*//p' "$root/local.properties" 2>/dev/null | /usr/bin/head -n 1)"
  if [[ -n "$configured" ]]; then
    home="${configured//\\ / }"
    [[ -d "$home" ]] || { fail "工程 local.properties 指定的 Android SDK 不存在（$home）。"; return 1; }
  else
    home="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Library/Android/sdk}}"
  fi
  ANDROID_SDK="${home:A}"
  export ANDROID_HOME="$ANDROID_SDK" ANDROID_SDK_ROOT="$ANDROID_SDK"
  export PATH="$ANDROID_SDK/platform-tools:$ANDROID_SDK/emulator:$PATH"
  ADB="$ANDROID_SDK/platform-tools/adb"
}

prepare_java() {
  local home brew
  if [[ -n "${JAVA_HOME:-}" ]]; then
    "${JAVA_HOME}/bin/java" -version || { fail '当前 JAVA_HOME 无法运行。请切换到工程要求的 JDK。'; return 1; }
    return
  fi
  home="$(/usr/libexec/java_home 2>/dev/null)"
  if [[ -n "$home" ]] && "$home/bin/java" -version; then
    export JAVA_HOME="$home"
    return
  fi
  if command -v java >/dev/null && java -version; then return; fi
  brew="$(find_brew)" || { fail '没有可用 JDK。请安装项目声明的 JDK 并设置 JAVA_HOME。'; return 1; }
  fail "没有可用 JDK。请在 $brew 或 Android Studio 中按工程要求准备 JDK，再设置 JAVA_HOME。"
}

require_android() {
  local root="${1:-.}" sdkmanager brew item folder version
  local -a missing=()
  prepare_java || return
  android_sdk "$root" || return
  if [[ ! -x "$ADB" ]] || ! "$ADB" version; then missing+=(platform-tools); fi
  if has_file "$root/gradle/android-sdk-packages.txt"; then
    while IFS= read -r item || [[ -n "$item" ]]; do
      item="${item%$'\r'}"
      [[ -n "$item" && "$item" != \#* ]] || continue
      folder="${item%%;*}"
      version="${item#*;}"
      case "$folder" in
        platforms) [[ "$version" =~ '^android-[0-9]+(\.[0-9]+)?$' ]] || return 1 ;;
        build-tools|ndk|cmake) [[ "$version" =~ '^[0-9]+(\.[0-9]+){1,3}$' ]] || return 1 ;;
        *) fail "无法识别工程声明的 SDK 包（$item）。"; return 1 ;;
      esac
      [[ -f "$ANDROID_SDK/$folder/$version/source.properties" ]] || missing+=("$item")
    done < "$root/gradle/android-sdk-packages.txt"
  fi
  (( ${#missing} > 0 )) || return 0
  sdkmanager="$ANDROID_SDK/cmdline-tools/latest/bin/sdkmanager"
  if [[ ! -x "$sdkmanager" ]]; then sdkmanager="$(command -v sdkmanager)"; fi
  if [[ ! -x "$sdkmanager" ]]; then
    brew="$(find_brew)" || { fail '缺少 Android SDK Command-Line Tools，请通过 Android Studio 安装。'; return 1; }
    HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 retry_download "$brew" install --cask android-commandlinetools || return
    export PATH="${brew:h}:$PATH"
    sdkmanager="$(command -v sdkmanager)"
  fi
  [[ -x "$sdkmanager" ]] || { fail '找不到可用 sdkmanager。请在 SDK 管理器配置命令行工具。'; return 1; }
  print -r -- '补齐缺失 Android SDK 包'
  printf '  %s\n' "${missing[@]}"
  retry_download "$sdkmanager" --sdk_root="$ANDROID_SDK" --install "${missing[@]}" || return
  [[ -x "$ADB" ]] && "$ADB" version
}

gradle_wrapper() {
  if [[ -f ./gradlew && -f ./gradle/wrapper/gradle-wrapper.properties && -f ./gradle/wrapper/gradle-wrapper.jar ]]; then
    GRADLE=(/bin/sh ./gradlew)
  elif command -v gradle >/dev/null; then
    GRADLE=("$(command -v gradle)")
  else
    fail '找不到 Gradle Wrapper 或本机 Gradle。请同步工程的 Wrapper 文件。'
    return 1
  fi
}

gradle_tasks() {
  local matches="$1" available
  if [[ "$ACTION" == upgrade ]]; then
    available="$(android_upgrade_gradle_step '读取工程 Gradle 任务' --console=plain tasks --all)" || return
  else
    available="$("${GRADLE[@]}" --console=plain tasks --all)" || return
  fi
  printf '%s\n' "$available" | /usr/bin/awk -v pattern="$matches" '$1 ~ pattern && $1 !~ /(^|:)uninstall/ {print $1}' | LC_ALL=C /usr/bin/sort -u
}

# 限制卡住的单次 ADB 查询，避免一台异常设备阻塞列表。
android_adb_query() {
  if [[ -x /usr/bin/timeout ]]; then
    /usr/bin/timeout 5 "$ADB" "$@"
  else
    /usr/bin/perl -e 'alarm 5; exec @ARGV or exit 127' "$ADB" "$@"
  fi
}

# 从模拟器控制台核对虚拟设备名称，返回对应的设备序列号。
android_matching_avd_serials() {
  local avd="$1" rows serial state description name
  rows="$(android_adb_query devices)" || return
  while read -r serial state description; do
    [[ "$serial" =~ '^emulator-[0-9]+$' && ( "$state" == device || "$state" == offline ) ]] || continue
    name="$(android_adb_query -s "$serial" emu avd name 2>/dev/null)" || continue
    name="${name%%$'\n'*}"
    [[ "${name%$'\r'}" != "$avd" ]] || print -r -- "$serial"
  done <<< "$rows"
  return 0
}

# 用户进入同名实例明细后，刷新仍原地枚举该 AVD 的在线实例。
android_choose_avd_serial() {
  local avd="$1" rows="$2" selected
  local refresh_label='刷新设备'
  local -a matches
  while true; do
    matches=()
    [[ -z "$rows" ]] || matches=("${(@f)rows}")
    selected="$(select_option --choose '选择同名 Android 模拟器的序列号' "${matches[@]}" "$refresh_label")" || return
    if [[ "$selected" != "$refresh_label" ]]; then
      print -r -- "$selected"
      return
    fi
    rows="$(android_matching_avd_serials "$avd")" || rows=''
  done
}

# 等待被选中的同一个模拟器开机，不接受其它设备的连接结果。
android_wait_for_avd() {
  local avd="$1" device="$2" rows booted deadline=$((SECONDS + 180))
  while (( SECONDS < deadline )); do
    if [[ -z "$device" ]]; then
      rows="$(android_matching_avd_serials "$avd")" || return
      if [[ "$rows" == *$'\n'* ]]; then
        device="$(android_choose_avd_serial "$avd" "$rows")" || return
      else
        device="$rows"
      fi
    fi
    if [[ -n "$device" ]]; then
      booted="$(android_adb_query -s "$device" shell getprop sys.boot_completed 2>/dev/null)" || booted=''
      if [[ "${booted%$'\r'}" == 1 ]]; then print -r -- "$device"; return 0; fi
    fi
    /bin/sleep 2 || return 130
  done
  fail "等待 Android 模拟器开机超时（$avd）。"
  return 1
}

# 显式选择真机或模拟器。模拟器清单包含未启动实例，最后列出创建入口。
android_device() {
  local type rows serial state description selected avd emulator model
  local creation_label='新建模拟器…'
  local refresh_label='刷新设备'
  local -a devices avds
  local -A serial_for_label
  type="$(select_option '选择 Android 运行设备类型' 真机 模拟器)" || return
  if [[ "$type" == 真机 ]]; then
    while true; do
      devices=()
      serial_for_label=()
      rows="$(android_adb_query devices -l)" || rows=''
      while read -r serial state description; do
        [[ "$state" == device && "$serial" != emulator-<-> ]] || continue
        [[ "$serial" =~ '^([A-Za-z0-9_.:%-]+|\[[A-Za-z0-9_.:%-]+\]:[0-9]+)$' ]] || continue
        model="$(android_adb_query -s "$serial" shell getprop ro.kernel.qemu 2>/dev/null)" || continue
        [[ "${model%$'\r'}" != 1 ]] || continue
        model="${description#*model:}"
        model="${model%% *}"
        [[ "$description" == *model:* ]] || model='Android 真机'
        selected="$model（$serial）"
        devices+=("$selected")
        serial_for_label[$selected]="$serial"
      done <<< "$rows"
      if (( ! ${#devices} )); then
        print -u2 -r -- '未发现已授权的 Android 真机。连接设备并允许 USB 调试后，选择刷新设备。'
      fi
      selected="$(select_option --choose '选择 Android 真机' "${devices[@]}" "$refresh_label")" || return
      [[ "$selected" == "$refresh_label" ]] && continue
      print -r -- "$serial_for_label[$selected]"
      return
    done
  fi
  emulator="$ANDROID_SDK/emulator/emulator"
  while true; do
    avds=()
    if [[ -x "$emulator" ]]; then
      if rows="$("$emulator" -list-avds)"; then
        while IFS= read -r avd; do
          avd="${avd%$'\r'}"
          [[ "$avd" =~ '^[A-Za-z0-9][A-Za-z0-9_.-]*$' ]] && avds+=("$avd")
        done <<< "$rows"
      else
        print -u2 -r -- '读取 Android 模拟器列表失败，可选择刷新设备重试。'
      fi
    fi
    avd="$(select_option --choose '选择 Android 模拟器' "${avds[@]}" "$refresh_label" "$creation_label")" || return
    [[ "$avd" == "$refresh_label" ]] || break
  done
  if [[ "$avd" == "$creation_label" ]]; then
    avd="$(frontend_create_simulator Android)" || return
    [[ "$avd" =~ '^[A-Za-z0-9][A-Za-z0-9_.-]*$' ]] ||
      { fail '新建 Android 模拟器的名称无效。'; return 1; }
    android_wait_for_avd "$avd" ''
    return
  fi
  rows="$(android_matching_avd_serials "$avd")" || return
  if [[ "$rows" == *$'\n'* ]]; then
    serial="$(android_choose_avd_serial "$avd" "$rows")" || return
  elif [[ -n "$rows" ]]; then
    serial="$rows"
  else
    [[ -x "$emulator" ]] || { fail '未找到可用的 Android Emulator。'; return 1; }
    "$emulator" -avd "$avd" >"${LOG}.emulator" 2>&1 </dev/null &!
    print -u2 -r -- "正在启动 Android 模拟器 $avd。"
  fi
  android_wait_for_avd "$avd" "$serial"
}

artifact_paths() {
  local type="$1"
  local -a output_paths=(-path '*/build/outputs/*')
  case "$type" in
    hap|app) output_paths+=(-o -path '*/build/*/outputs/*') ;;
  esac
  /usr/bin/find . \( -name .git -o -name node_modules -o -name oh_modules -o -name .gradle -o -name Pods \) -prune \
    -o -type f \( "${output_paths[@]}" \) -name "*.$type" -print
}

# 从所选设备解析当前用户可用的启动入口，并等待 Activity Manager 返回结果。
launch_android_app() {
  local device="$1" package="$2" candidates component class output launch_code=0
  candidates="$(step "$ADB" -s "$device" shell cmd package resolve-activity --brief --user current \
    -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p "$package")" || return
  for component in "${(@f)candidates}"; do
    component="${component%$'\r'}"
    [[ "$component" == "$package/"* ]] || continue
    class="${component#*/}"
    [[ "$class" =~ '^(\.[A-Za-z_$]|[A-Za-z_$])[A-Za-z0-9_.$]*$' ]] || continue
    output="$(step "$ADB" -s "$device" shell am start -W --user current -a android.intent.action.MAIN \
      -c android.intent.category.LAUNCHER -n "'$component'" 2>&1)" || launch_code=$?
    print -r -- "$output"
    (( launch_code == 0 )) || return "$launch_code"
    if /usr/bin/grep -Eq '^[[:space:]]*Status:[[:space:]]+ok[[:space:]]*$' <<< "$output"; then return 0; fi
    fail "APK 已安装，Activity Manager 启动失败或未确认启动（$component）。"
    return 1
  done
  fail "APK 已安装，设备上找不到 $package 的桌面启动入口。"
}

run_android_project() {
  local install_task task module device apk package aapt badging found task_name
  local -a options files tools
  found="$(gradle_tasks '(^|:)install[A-Za-z0-9]*Debug$')" || return
  options=( "${(@f)found}" )
  options=( "${(@)options:#}" )
  install_task="$(select_target 'Android 调试任务' "${options[@]}")" || return
  task_name="${install_task##*:}"
  task="${install_task%$task_name}assemble${task_name#install}"
  module="${install_task%:*}"
  [[ "$module" != "$install_task" ]] || module=app
  module="${module//:/\/}"
  module="${module#/}"
  device="$(android_device)" || return
  step "${GRADLE[@]}" "$task" || return
  files=( "${(@f)$(artifact_paths apk | /usr/bin/awk -v path="./$module/" 'index($0,path)==1 && tolower($0) ~ /debug/ && tolower($0) !~ /androidtest/ {print}')}" )
  files=( "${(@)files:#}" )
  apk="$(select_option '安装 APK' "${files[@]}")" || return
  tools=( "$ANDROID_SDK"/build-tools/*/aapt(NOn) )
  aapt="${tools[1]:-}"
  [[ -x "$aapt" ]] || { fail '缺少 Android Build Tools 的 aapt，无法解析 APK 的应用 ID。'; return 1; }
  badging="$("$aapt" dump badging "$apk")" || return
  package="$(/usr/bin/sed -n "s/^package: name='\([^']*\)'.*/\1/p" <<< "$badging")"
  [[ "$package" =~ '^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$' ]] ||
    { fail '无法从 APK 解析有效的应用 ID。'; return 1; }
  step "$ADB" -s "$device" install -r "$apk" &&
    launch_android_app "$device" "$package"
}

build_android_project() {
  local selected found
  local -a options
  found="$(gradle_tasks '(^|:)(assemble|bundle)[A-Za-z0-9]*(Debug|Release)$')" || return
  options=( "${(@f)found}" )
  options=( "${(@)options:#}" )
  selected="$(select_target 'Android APK / AAB 构建任务' "${options[@]}")" || return
  step "${GRADLE[@]}" "$selected" || return
  artifact_paths apk
  artifact_paths aab
}

prepare_xcode() {
  local dev pod brew
  dev="$(xcode-select -p)" && [[ "$dev" == */Contents/Developer ]] &&
    xcrun --find simctl >/dev/null 2>&1 ||
    { fail '请选择完整版 Xcode 并在其设置中完成 iOS 模拟器组件准备。'; return 1; }
  if [[ -f "$PROJECT/Gemfile" || -f "$PROJECT/ios/Gemfile" ]]; then
    command -v bundle >/dev/null || { fail '工程使用 Gemfile，请先安装 Bundler 并执行 bundle install。'; return 1; }
    return
  fi
  pod="$(command -v pod)"
  if [[ -n "$pod" ]] && "$pod" --version; then return; fi
  brew="$(find_brew)" || { fail '缺少 CocoaPods。请先安装 CocoaPods 或准备 Homebrew。'; return 1; }
  HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 retry_download "$brew" install cocoapods || return
  export PATH="${brew:h}:$PATH"
  pod --version
}

export_ios_archive() {
  local container selected list row scheme output archive export_options
  local -a containers plans schemes
  containers=( "$PROJECT"/ios/*.xcworkspace(N/) )
  if (( ${#containers} == 0 )); then containers=( "$PROJECT"/ios/*.xcodeproj(N/) ); fi
  container="$(select_option 'iOS 工程' "${containers[@]}")" || return
  if [[ "$container" == *.xcworkspace ]]; then
    plans=(-workspace "$container")
  else
    plans=(-project "$container")
  fi
  list="$(xcodebuild "${plans[@]}" -list -json)" || return
  for row in workspace project; do
    selected="$(print -r -- "$list" | /usr/bin/plutil -extract "$row.schemes" json -o - -- - 2>/dev/null)" || continue
    schemes=( "${(@f)$(node -e 'for (const item of JSON.parse(process.argv[1])) console.log(item)' "$selected")}" )
    break
  done
  scheme="$(select_option 'iOS Archive Scheme' "${schemes[@]}")" || return
  /bin/mkdir -p "$PROJECT/build" || return
  output="$(mktemp -d "$PROJECT/build/jobs-ios-archive.XXXXXXXX")" || return
  archive="$output/App.xcarchive"
  step xcodebuild "${plans[@]}" -scheme "$scheme" -configuration Release -destination generic/platform=iOS -archivePath "$archive" archive || return
  print -r -- "iOS Archive $archive"
  for export_options in "$PROJECT/ExportOptions.plist" "$PROJECT/ios/ExportOptions.plist"; do
    if has_file "$export_options"; then
      step xcodebuild -exportArchive -archivePath "$archive" -exportOptionsPlist "$export_options" -exportPath "$output/IPA" || return
      print -r -- "导出目录 $output/IPA"
      return
    fi
  done
}

# 枚举 Xcode 能运行的真机，或列出所有已存在的 iOS 模拟器和状态。
ios_run_device_rows() {
  local kind="$1" devices
  if [[ "$kind" == 真机 ]]; then
    devices="$(xcrun xcdevice list --timeout 5)" || { fail '无法读取 iOS 真机列表。'; return 1; }
  else
    devices="$(xcrun simctl list --json)" || { fail '无法读取 iOS 模拟器列表。'; return 1; }
  fi
  node -e '
    const data = JSON.parse(require("node:fs").readFileSync(0, "utf8"));
    const isId = (value) => typeof value === "string" && /^[a-f0-9][a-f0-9-]{15,63}$/i.test(value);
    const label = (value) => String(value ?? "").replace(/[\x00-\x1f\x7f]/g, " ").trim();
    const seen = new Set();
    const write = (id, name, version, state, available) => {
      if (!isId(id) || seen.has(id.toLowerCase())) return;
      seen.add(id.toLowerCase());
      const details = [label(version), state].filter(Boolean).join(" · ");
      console.log(`${available ? id : "!" + id}\t${label(name) || "未命名设备"}（${details}）  ${id}`);
    };
    if (process.argv[1] === "真机") {
      for (const device of data) {
        if (device.platform !== "com.apple.platform.iphoneos" || device.simulator !== false || device.available !== true) continue;
        const link = { usb: "有线连接", network: "无线连接" }[device.interface] || "已连接";
        write(device.identifier, device.name, device.operatingSystemVersion, link, true);
      }
    } else {
      const runtimes = new Map((data.runtimes ?? []).map((runtime) => [runtime.identifier, runtime]));
      for (const [runtimeId, devices] of Object.entries(data.devices)) {
        const match = runtimeId.match(/^com\.apple\.CoreSimulator\.SimRuntime\.iOS-(\d+(?:-\d+)*)/);
        if (!match) continue;
        const runtime = runtimes.get(runtimeId);
        const version = runtime?.name || `iOS ${match[1].replace(/-/g, ".")}`;
        for (const device of devices) {
          const available = device.isAvailable === true && runtime?.isAvailable !== false;
          const states = { Booted: "已启动", Shutdown: "未启动", Booting: "正在启动", ShuttingDown: "正在关闭" };
          write(device.udid, device.name, version, available ? states[device.state] || "可用" : "运行环境不可用", available);
        }
      }
    }
  ' "$kind" <<< "$devices" || fail '无法解析 Xcode 设备清单。'
}

# 按所选类型显示独立列表，并回传用户明确选择的 UDID。
select_ios_run_device() {
  local kind rows row name selected device
  local -a names
  local -A devices
  kind="$(select_option 'iOS 运行设备类型' 真机 模拟器)" || return
  while true; do
    rows="$(ios_run_device_rows "$kind")" || rows=''
    names=()
    devices=()
    for row in "${(@f)rows}"; do
      [[ "$row" == *$'\t'* ]] || continue
      name="${row#*$'\t'}"
      devices[$name]="${row%%$'\t'*}"
      names+=("$name")
    done
    if [[ "$kind" == 真机 ]] && (( ! ${#names} )); then
      print -u2 -r -- '没有可用的 iOS 真机。请连接并解锁设备，完成信任和开发者模式设置后刷新设备。'
    fi
    names+=('刷新设备')
    [[ "$kind" != 模拟器 ]] || names+=('新建模拟器…')
    selected="$(select_option --choose "选择 iOS ${kind}" "${names[@]}")" || return
    [[ "$selected" == '刷新设备' ]] && continue
    if [[ "$selected" == '新建模拟器…' ]]; then
      device="$(frontend_create_simulator IOS)" || return
    else
      device="${devices[$selected]}"
    fi
    if [[ "$device" == '!'* ]]; then
      fail '所选模拟器的 iOS 运行环境不可用。请在 Xcode 中安装对应运行环境，或另选设备。'
      continue
    fi
    if [[ "$kind" == 模拟器 ]]; then
      [[ "$device" =~ '^[a-fA-F0-9]{8}(-[a-fA-F0-9]{4}){3}-[a-fA-F0-9]{12}$' ]] || { fail 'iOS 模拟器的设备标识无效。'; return 1; }
      print -u2 -r -- '正在确认所选 iOS 模拟器已就绪。'
      step xcrun simctl bootstatus "$device" -b >&2 || return
    fi
    print -r -- "$device"
    return
  done
}

# 向 Expo 或 React Native CLI 传入精确的设备标识，直接运行选中的目标。
run_rn_ios() {
  local device
  local -a separator=()
  [[ "${JS_MANAGER:t}" != npm ]] || separator=(--)
  if (( ${#EXPO} == 0 )) && ! pjson scripts.ios >/dev/null; then
    fail '工程未声明 iOS 运行脚本，请先配置 React Native CLI 或原生入口。'
    return 1
  fi
  device="$(select_ios_run_device)" || return
  if (( ${#EXPO} == 0 )); then
    project_script ios "${separator[@]}" --udid "$device"
  elif [[ "${JS_MANAGER:t}" == npm && "$(pjson scripts.ios)" == 'expo run:ios' &&
    -x "$PROJECT/node_modules/.bin/expo" ]]; then
    project_script ios -- --device "$device"
  else
    step "${EXPO[@]}" run:ios --device "$device"
  fi
}

build_ios_project() {
  local chosen
  local -a build_targets=(archive)
  if (( ${#EXPO} > 0 )) && "${EXPO[@]}" run:ios --help | /usr/bin/grep -q -- '--output'; then
    build_targets=(simulator archive)
  fi
  chosen="$(select_option 'iOS 构建类型（simulator 模拟器 / archive 真机归档）' "${build_targets[@]}")" || return
  if [[ "$chosen" == simulator ]]; then
    step "${EXPO[@]}" run:ios --configuration Release --device generic --output "$PROJECT/build/ios-simulator"
    return
  fi
  if [[ ! -d "$PROJECT/ios" ]] && (( ${#EXPO} > 0 )); then
    step "${EXPO[@]}" prebuild --platform ios || return
  fi
  export_ios_archive
}

# 将已选设备 ID 直接交给 Expo 或 React Native CLI。
run_rn_android() {
  local device script cli="$PROJECT/node_modules/.bin/react-native" options option
  device="$(android_device)" || return
  print -r -- "运行目标 Android $device"
  script="$(pjson scripts.android)" || script=''
  if (( ${#EXPO} > 0 )); then
    if [[ "${JS_MANAGER:t}" == npm && "$script" == 'expo run:android' && -x "$PROJECT/node_modules/.bin/expo" ]]; then
      project_script android -- --device "$device"
    else
      step "${EXPO[@]}" run:android --device "$device"
    fi
  elif [[ -x "$cli" && ( -z "$script" || "$script" == 'react-native run-android' ) ]]; then
    options="$("$cli" run-android --help)" || return
    if [[ "$options" =~ '(^|[[:space:]])--device([[:space:]]|$)' ]]; then
      option=--device
    elif [[ "$options" =~ '(^|[[:space:]])--deviceId([[:space:]]|$)' ]]; then
      option=--deviceId
    else
      fail '当前 React Native CLI 未公开可指定 Android 设备的参数。'
      return 1
    fi
    step "$cli" run-android "$option" "$device"
  elif [[ -n "$script" ]]; then
    ANDROID_SERIAL="$device" project_script android
  else
    fail '工程没有可用的 Android 运行脚本或 React Native CLI。'
  fi
}

rn_native() {
  local task="$1" platform gem_root android_root="$PROJECT"
  local -a platforms=()
  if (( ${#EXPO} == 0 )); then resolve_project_expo || true; fi
  if (( ${#EXPO} > 0 )) || [[ -d "$PROJECT/ios" ]]; then platforms+=(ios); fi
  if (( ${#EXPO} > 0 )) || [[ -d "$PROJECT/android" ]]; then platforms+=(android); fi
  pjson scripts.ios >/dev/null && (( ${platforms[(Ie)ios]} == 0 )) && platforms+=(ios)
  pjson scripts.android >/dev/null && (( ${platforms[(Ie)android]} == 0 )) && platforms+=(android)
  if [[ -n "$TARGET" ]]; then
    platform="$(select_target '选择 RN 目标平台' "${platforms[@]}")" || return
  else
    local -a labels=( "${(@)platforms//ios/iOS}" )
    labels=( "${(@)labels//android/Android}" )
    platform="$(select_option '选择 RN 目标平台' "${labels[@]}")" || return
    platform="${platform:l}"
  fi
  case "$platform" in
    ios) prepare_xcode || return ;;
    android)
      [[ ! -d "$PROJECT/android" ]] || android_root="$PROJECT/android"
      require_android "$android_root" || return
      ;;
  esac
  case "$task/$platform" in
    run/ios) run_rn_ios ;;
    run/android) run_rn_android ;;
    configure/ios)
      if [[ ! -f "$PROJECT/ios/Podfile" ]] && (( ${#EXPO} > 0 )); then step "${EXPO[@]}" prebuild --platform ios --no-install || return; fi
      [[ -f "$PROJECT/ios/Podfile" ]] || { fail '工程的 iOS 目录缺少 Podfile。'; return 1; }
      (
        cd "$PROJECT/ios" || exit 1
        if [[ -f Gemfile || -f ../Gemfile ]]; then
          [[ ! -f Gemfile ]] || gem_root="$PWD/Gemfile"
          export BUNDLE_GEMFILE="${gem_root:-$PROJECT/Gemfile}"
          if ! bundle check; then step bundle install || exit; fi
          step bundle exec pod install
        else
          step pod install
        fi
      )
      ;;
    configure/android)
      if [[ ! -f "$PROJECT/android/gradlew" ]] && (( ${#EXPO} > 0 )); then step "${EXPO[@]}" prebuild --platform android --no-install || return; fi
      ( cd "$PROJECT/android" && gradle_wrapper && step "${GRADLE[@]}" --version && step "${GRADLE[@]}" :app:dependencies )
      ;;
    build/*)
      if pjson "scripts.build:$platform" >/dev/null; then
        project_script "build:$platform"
      elif [[ "$platform" == android ]]; then
        if [[ ! -f "$PROJECT/android/gradlew" ]] && (( ${#EXPO} > 0 )); then step "${EXPO[@]}" prebuild --platform android --no-install || return; fi
        ( cd "$PROJECT/android" && gradle_wrapper && build_android_project )
      else
        build_ios_project
      fi
      ;;
  esac
}

# 校验同一 DevEco 目录内的可用工具，避免混用两套 Node 或 SDK。
activate_harmony_root() {
  local dir="$1" node_home node_bin candidate
  [[ -d "$dir" ]] || return 1
  [[ ! -d "$dir/Contents" ]] || dir="$dir/Contents"
  local -x DEVECO_SDK_HOME="${DEVECO_SDK_HOME:-$dir/sdk}"
  for node_home in "${DEVECO_NODE_HOME:-}" "$dir/tool/node" "$dir/tools/node" "$dir/node"; do
    [[ -n "$node_home" && -d "$node_home" ]] || continue
    for node_bin in "$node_home/bin/node" "$node_home/node"; do
      if [[ -x "$node_bin" ]] && "$node_bin" --version >/dev/null 2>&1; then break 2; fi
    done
    node_bin=''
  done
  if [[ -n "$node_bin" ]]; then
    export DEVECO_NODE_HOME="$node_home"
    export PATH="${node_bin:h}:$PATH"
  fi
  for candidate in "$dir/ohpm/bin/ohpm" "$dir/tools/ohpm/bin/ohpm" "$dir/bin/ohpm"; do
    if [[ -x "$candidate" ]] && "$candidate" --version >/dev/null 2>&1; then OHPM="$candidate"; break; fi
  done
  [[ -n "$OHPM" ]] || return 1
  if [[ -f ./hvigorw ]]; then HVIGOR=(/bin/sh ./hvigorw)
  elif [[ -x "$dir/tools/hvigor/bin/hvigorw" ]]; then HVIGOR=("$dir/tools/hvigor/bin/hvigorw")
  elif [[ -x "$dir/hvigor/bin/hvigorw" ]]; then HVIGOR=("$dir/hvigor/bin/hvigorw")
  elif [[ -n "$node_bin" && -f "$dir/hvigor/hvigor/bin/hvigor.js" ]]; then HVIGOR=("$node_bin" "$dir/hvigor/hvigor/bin/hvigor.js")
  fi
  harmony_requirements_met || return 1
  HARMONY_SDK="$DEVECO_SDK_HOME"
  HARMONY_TOOL_ROOT="$dir"
}

# 仅依赖操作不要求编译器；其余动作按用途检查对应工具。
harmony_requirements_met() {
  case "$ACTION" in
    pull|upgrade) [[ -n "$OHPM" ]] ;;
    automation|build) (( ${#HVIGOR} > 0 )) ;;
    *) [[ -n "$OHPM" ]] && (( ${#HVIGOR} > 0 )) ;;
  esac
}

# 探测显式路径、DevEco Studio、受管缓存和 PATH 中的现存工具。
discover_harmony_tools() {
  local dir explicit="${JOBS_HARMONY_CLT_HOME:-${DEVECO_STUDIO_HOME:-${DEVECO_HOME:-}}}"
  local original_path="$PATH" original_node="${DEVECO_NODE_HOME:-}"
  HARMONY_TOOL_ROOT=''
  local -a roots=( /Applications/DevEco*.app/Contents(N/) "$HOME"/Applications/DevEco*.app/Contents(N/)
    "${JOBS_HARMONY_TOOLS_HOME:-$HOME/Library/Application Support/JobsHarmonySimulator}"/clt-*(N/)
    "$HOME/Library/Caches/JobsSoftwareEnvironments/HarmonyOS"/*/command-line-tools(N/)
    "$HOME/Library/Application Support/JobsIM/Toolchains/HarmonyMirror"/ArkTS-*/command-line-tools(N/) )
  [[ -z "$explicit" ]] || roots=("$explicit")
  for dir in "${roots[@]}"; do
    OHPM='' HVIGOR=()
    if activate_harmony_root "$dir"; then
      export DEVECO_SDK_HOME="$HARMONY_SDK"
      return 0
    fi
    export PATH="$original_path"
    if [[ -n "$original_node" ]]; then export DEVECO_NODE_HOME="$original_node"; else unset DEVECO_NODE_HOME; fi
  done
  OHPM='' HVIGOR=()
  [[ -z "$explicit" ]] || return 1
  if command -v ohpm >/dev/null && ohpm --version >/dev/null 2>&1; then OHPM="$(command -v ohpm)"; fi
  if [[ -f ./hvigorw ]]; then HVIGOR=(/bin/sh ./hvigorw)
  elif command -v hvigorw >/dev/null; then HVIGOR=("$(command -v hvigorw)")
  fi
  harmony_requirements_met
}

# 交给已部署的工具准备入口校验归档及处理官方许可，再重新探测。
prepare_harmony_tools() {
  local worker="$WORKER_FILE" creator receipt result=0
  for creator in "${worker:h}/SimulatorCreators/CreateHarmonySimulator.zsh" \
    "${worker:h:h:h:h:h}/JobsDesktopTools.app/Contents/Resources/CreateHarmonySimulator.zsh" \
    "${worker:h:h:h}/【MacOS】JobsHarmonySimulatorCreator/Scripts/【MacOS】CreateHarmonySimulator.zsh/【MacOS】CreateHarmonySimulator.zsh"; do
    [[ -f "$creator" && ! -L "$creator" ]] && break
  done
  [[ -f "$creator" && ! -L "$creator" ]] || return 1
  [[ -t 0 ]] || return 1
  receipt="$(mktemp "${TMPDIR:-/tmp}/jobs-frontend-deveco.XXXXXXXX")" || return 1
  JOBS_HARMONY_RUN_PREPARE=1 JOBS_HARMONY_TOOLS_RECEIPT="$receipt" step /bin/zsh "$creator" --tools-only || result=$?
  if (( result == 0 )); then
    IFS= read -r JOBS_HARMONY_CLT_HOME < "$receipt" || result=1
  fi
  /bin/rm -- "$receipt"
  return "$result"
}

# 先发现和准备动作所需工具，再解析可选的设备连接命令。
harmony_tools() {
  local result=0
  if ! discover_harmony_tools; then
    if [[ -z "${JOBS_HARMONY_CLT_HOME:-}${DEVECO_STUDIO_HOME:-}${DEVECO_HOME:-}${DEVECO_SDK_HOME:-}" ]]; then
      prepare_harmony_tools || result=$?
      if (( result == 130 || result == 143 )); then return "$result"; fi
    fi
    if (( result != 0 )) || ! discover_harmony_tools; then
      if [[ "$ACTION" == pull || "$ACTION" == upgrade ]]; then
        fail '缺少可用的 OHPM。请用 JOBS_HARMONY_CLT_HOME 指定 DevEco Studio 或 CLT 目录。镜像目录 https://libsdl.org/harmonyos-devtools/'
      else
        fail '缺少当前操作所需的 OHPM 或 Hvigor。请用 JOBS_HARMONY_CLT_HOME 指定 DevEco Studio 或 CLT 目录。镜像目录 https://libsdl.org/harmonyos-devtools/'
      fi
      return 1
    fi
  fi
  HDC="$(command -v hdc)"
  if [[ -z "$HDC" && -d "${DEVECO_SDK_HOME:-/nonexistent}" ]]; then
    local -a candidates=( "$DEVECO_SDK_HOME"/*/*/toolchains/hdc(N.) "$DEVECO_SDK_HOME"/*/toolchains/hdc(N.) )
    HDC="${candidates[1]:-}"
  fi
  return 0
}

harmony_json_field() {
  local file="$1" key="$2"
  /usr/bin/sed -nE "s/.*[\"']?${key}[\"']?[[:space:]]*:[[:space:]]*[\"']([^\"']+)[\"'].*/\1/p" "$file" | /usr/bin/head -n 1
}

# 对本机原生工具的查询设超时，避免设备列表阻塞整个运行入口。
harmony_device_query() {
  local seconds="$1" timeout_tool
  shift
  timeout_tool="$(command -v timeout || command -v gtimeout)"
  if [[ -n "$timeout_tool" ]]; then "$timeout_tool" "$seconds" "$@"; else "$@"; fi
}

# 优先复用工程当前 SDK 和本机 DevEco 的官方 Emulator。
harmony_emulator_tool() {
  local dir candidate help
  local -a roots candidates
  roots=( "${HARMONY_SDK:h}" "${JOBS_HARMONY_CLT_HOME:-}" "${DEVECO_STUDIO_HOME:-}" "${DEVECO_HOME:-}"
    /Applications/DevEco*.app/Contents(N/) "$HOME"/Applications/DevEco*.app/Contents(N/)
    "${JOBS_HARMONY_TOOLS_HOME:-$HOME/Library/Application Support/JobsHarmonySimulator}"/clt-*(N/) )
  for dir in "${roots[@]}"; do
    [[ -n "$dir" && -d "$dir" ]] || continue
    [[ ! -d "$dir/Contents" ]] || dir="$dir/Contents"
    candidates+=("$dir/tools/emulator/Emulator" "$dir/emulator/Emulator")
  done
  candidates+=("$(command -v Emulator 2>/dev/null)")
  if [[ -n "${HARMONY_EMULATOR_BIN:-}" ]]; then candidates=("$HARMONY_EMULATOR_BIN"); fi
  for candidate in "${(@u)candidates}"; do
    [[ -f "$candidate" && -x "$candidate" && "$candidate" != *[[:cntrl:]]* ]] || continue
    help="$(harmony_device_query 10 "$candidate" -help 2>&1)" || continue
    if [[ "$help" =~ '(^|[^[:alnum:]_-])-list([^[:alnum:]_-]|$)' &&
          "$help" =~ '(^|[^[:alnum:]_-])-start([^[:alnum:]_-]|$)' ]]; then
      print -r -- "${candidate:A}"
      return 0
    fi
  done
  return 1
}

# 查询所有官方实例，保留名称、路径与 UUID 供启动前后核对。
harmony_emulator_inventory() {
  local emulator="$1" mode="$2" identity="${3:-}" details parser entry instance port
  parser="${WORKER_FILE:h}/HarmonySimulatorInventory.jxa"
  [[ -f "$parser" ]] || { fail '鸿蒙模拟器清单组件缺失，请更新当前右键工具。'; return 1; }
  details="$(harmony_device_query 20 "$emulator" -list -details)" ||
    { fail 'DevEco 无法列出现有鸿蒙模拟器。'; return 1; }
  (( ${#details} <= 100000 )) || { fail '鸿蒙模拟器清单超过可解析范围。'; return 1; }
  entry="$(/usr/bin/osascript -l JavaScript "$parser" "$mode" "$details" "$identity")" || return
  if [[ "$mode" == target && "$entry" == auto$'\t'* ]]; then
    # CLT 可能只在该实例 QEMU 日志中公开自动分配的端口。
    instance="${entry#*$'\t'}"
    port="$(/usr/bin/awk '/listen bridge socket port [0-9]+$/ { port=$NF } END { print port }' "$instance/Log/qemu.log" 2>/dev/null)" || return 0
    [[ "$port" == <-> && ${#port} -le 5 && "$port" -ge 1 && "$port" -le 65535 ]] || return 0
    /usr/sbin/lsof -nP -a -c /'^Emulator$'/ -iTCP:"$port" -sTCP:LISTEN -Fn 2>/dev/null |
      /usr/bin/grep -Fx "n127.0.0.1:$port" >/dev/null || return 0
    entry="127.0.0.1:$port"
  fi
  print -r -- "$entry"
}

harmony_simulator_name_matches() {
  local target="$1" expected="$2" actual
  actual="$(harmony_device_query 6 "$HDC" -t "$target" shell param get ohos.qemu.hvd.name)" || return
  actual="$(print -r -- "$actual" | /usr/bin/sed -E 's/[[:space:]]+$//')"
  [[ "$actual" == "$expected" ]]
}

# HDC 仅返回设备标识。排除诊断行和控制字符，供两个设备分支复核。
harmony_hdc_targets() {
  local targets
  targets="$(harmony_device_query 10 "$HDC" list targets)" || return
  print -r -- "$targets" | /usr/bin/awk '{sub(/\r$/, ""); if (NF == 1 && /^[A-Za-z0-9][A-Za-z0-9._:%-]*$/) print}'
}

# 真机分支排除本机回环地址，避免把已启动的 DevEco 模拟器当作真机。
harmony_physical_device() {
  local targets device selected
  local -a devices
  while true; do
    devices=()
    targets="$(harmony_hdc_targets)" || targets=''
    for device in "${(@f)targets}"; do
      [[ -n "$device" ]] || continue
      case "$device" in 127.*:*|localhost:*|0.0.0.0:*|::1:*|::ffff:127.*:*) continue ;; esac
      devices+=("$device")
    done
    if (( ! ${#devices} )); then
      print -u2 -r -- '没有已连接的鸿蒙真机。开启调试并在设备上确认连接后，选择刷新设备。'
    fi
    selected="$(select_option --choose '选择鸿蒙真机' "${devices[@]}" '刷新设备')" || return
    [[ "$selected" == '刷新设备' ]] && continue
    print -r -- "$selected"
    return
  done
}

# 官方启动命令可以一直占用前台到关窗。隔离启动输出，再按所选实例接续。
harmony_wait_simulator() {
  local emulator="$1" identity="$2" state target targets started=$SECONDS launch_log='' launcher='' result=0
  local next_connect=0 restart_deadline=0 restart_state
  state="$(harmony_emulator_inventory "$emulator" state "$identity")" || return
  if [[ "${state%%$'\t'*}" == stopped ]]; then
    launch_log="$(umask 077; /usr/bin/mktemp "${LOG}.emulator.XXXXXXXX")" || return
    print -u2 -r -- "正在启动鸿蒙模拟器：${state#*$'\t'}。启动日志 $launch_log"
    (
      cd -- "${launch_log:h}" || exit 1
      exec /usr/bin/nohup "$emulator" -start "${state#*$'\t'}"
    ) </dev/null > "$launch_log" 2>&1 &
    launcher=$!
  fi
  print -u2 -r -- "正在等候鸿蒙模拟器的 HDC 连接：${state#*$'\t'}。"
  while (( SECONDS - started < 240 )); do
    target="$(harmony_emulator_inventory "$emulator" target "$identity")" || return
    if [[ -n "$target" ]]; then
      targets="$(harmony_hdc_targets)" || return
      if [[ $'\n'"$targets"$'\n' == *$'\n'"$target"$'\n'* ]] &&
        harmony_simulator_name_matches "$target" "${state#*$'\t'}"; then
        print -r -- "$target"
        return 0
      fi
      if (( SECONDS >= next_connect )); then
        harmony_device_query 6 "$HDC" tconn "$target" >> "${launch_log:-$LOG}" 2>&1 || true
        next_connect=$((SECONDS + 5))
      fi
    fi
    if [[ -n "$launcher" ]] && ! /bin/kill -0 "$launcher" 2>/dev/null; then
      wait "$launcher" || result=$?
      launcher=''
      if (( result == 137 )); then
        # DevEco 快照启动失败时可能结束原进程并自行冷启动同一实例。
        restart_deadline=$((SECONDS + 15))
        print -u2 -r -- '鸿蒙模拟器启动进程退出（137），正在复核 DevEco 是否接续启动所选实例。'
        print -r -- "鸿蒙模拟器启动进程退出（137）。启动日志 $launch_log" >> "$LOG"
      elif (( result != 0 )); then
        fail "鸿蒙模拟器启动失败（退出码 $result）。启动日志 $launch_log"
        return "$result"
      fi
    fi
    if (( restart_deadline > 0 )); then
      restart_state="$(harmony_emulator_inventory "$emulator" state "$identity")" || break
      if [[ "${restart_state%%$'\t'*}" == running ]]; then
        restart_deadline=0
        print -u2 -r -- 'DevEco 已报告所选实例运行，继续等候 HDC 核对设备。'
      elif (( SECONDS >= restart_deadline )); then
        break
      fi
    fi
    /bin/sleep 2 || return 130
  done
  if (( result == 137 )); then
    fail "鸿蒙模拟器启动进程退出（137），所选实例未通过 HDC 就绪检查。启动日志 $launch_log"
    return "$result"
  fi
  fail "所选鸿蒙模拟器未在时限内连接 HDC。日志 ${launch_log:-$LOG}"
  return 1
}

# 现有实例与新建共用同一中文菜单，新建放在最后并复用系统创建器。
harmony_simulator_device() {
  local emulator rows row label selection device
  local create='新建模拟器…'
  local -a options
  local -A identities
  while true; do
    options=()
    identities=()
    emulator="$(harmony_emulator_tool)" || emulator=''
    if [[ -n "$emulator" ]]; then
      rows="$(harmony_emulator_inventory "$emulator" rows)" || rows=''
      for row in "${(@f)rows}"; do
        [[ -n "$row" ]] || continue
        label="${row#*$'\t'}"
        options+=("$label")
        identities[$label]="${row%%$'\t'*}"
      done
    elif [[ -n "${HARMONY_EMULATOR_BIN:-}" ]]; then
      print -u2 -r -- "指定的鸿蒙模拟器工具不可用（$HARMONY_EMULATOR_BIN）。"
    else
      print -u2 -r -- '未发现可用的 DevEco 模拟器工具，选择新建可进入环境准备。'
    fi
    selection="$(select_option --choose '选择鸿蒙模拟器' "${options[@]}" '刷新设备' "$create")" || return
    [[ "$selection" == '刷新设备' ]] || break
  done
  if [[ "$selection" == "$create" ]]; then
    if [[ -n "$emulator" ]]; then
      HARMONY_EMULATOR_BIN="$emulator" frontend_create_simulator Harmony
    else
      frontend_create_simulator Harmony
    fi
    return
  fi
  device="$(harmony_wait_simulator "$emulator" "${identities[$selection]}")" || return
  printf '%s\t%s\t%s\n' "$device" "${identities[$selection]}" "$emulator"
}

# 先选择真机或模拟器，再编译、复核目标并安装。
run_harmony_project() {
  local mode device selected emulator identity current targets hap bundle ability module module_root output java_home candidate state result=0
  local -a files
  mode="$(select_option '选择鸿蒙运行设备类型' 真机 模拟器)" || return
  harmony_tools || return
  [[ -x "$HDC" ]] || { fail '缺少 HDC，请配置已安装的 HarmonyOS SDK。'; return 1; }
  if [[ "$mode" == 真机 ]]; then
    device="$(harmony_physical_device)" || return
  else
    selected="$(harmony_simulator_device)" || return
    IFS=$'\t' read -r device identity emulator <<< "$selected"
    [[ "$device" == 127.0.0.1:<-> ]] || { fail '鸿蒙模拟器未返回有效的 HDC 运行目标。'; return 1; }
  fi
  local build_script='./Scripts/build.zsh'
  has_file "$build_script" || build_script='./Scripts/Tools/build.zsh'
  has_file "$build_script" || build_script='./Tools/build.zsh'
  if [[ -n "$HARMONY_TOOL_ROOT" ]] && has_file "$build_script" && ! has_file ./hvigorw; then
    java_home="${JAVA_HOME:-$(/usr/libexec/java_home -v 17 2>/dev/null)}"
    JAVA_HOME="$java_home" JOBS_HARMONY_CLT_HOME="$HARMONY_TOOL_ROOT" step /bin/zsh "$build_script" || return
  else
    step "${HVIGOR[@]}" assembleHap --mode module -p buildMode=debug --no-daemon || return
  fi
  for candidate in "${(@f)$(artifact_paths hap)}"; do
    [[ -n "$candidate" ]] || continue
    [[ "$mode" != 真机 || "${candidate:t:l}" != *unsigned* ]] || continue
    files+=("$candidate")
  done
  if (( ! ${#files} )); then
    if [[ "$mode" == 真机 ]]; then fail '真机调试需要签名 HAP，请配置目标设备的调试签名。'
    else fail '编译完成，但未找到可安装的 HAP。'; fi
    return 1
  fi
  hap="$(select_target '选择调试 HAP' "${files[@]}")" || return
  module_root="${hap%%/build/*}"
  bundle="$(harmony_json_field AppScope/app.json5 bundleName)"
  ability="$(harmony_json_field "$module_root/src/main/module.json5" mainElement)"
  module="$(harmony_json_field "$module_root/src/main/module.json5" name)"
  [[ -n "$bundle" && -n "$ability" && -n "$module" ]] || { fail '无法解析 bundleName、模块名或启动 Ability。'; return 1; }
  if [[ -n "$identity" ]]; then
    current="$(harmony_emulator_inventory "$emulator" target "$identity")" || return
    [[ "$current" == "$device" ]] || { fail '所选鸿蒙模拟器的连接已变化，请重新选择。'; return 1; }
    state="$(harmony_emulator_inventory "$emulator" state "$identity")" || return
    harmony_simulator_name_matches "$device" "${state#*$'\t'}" ||
      { fail '安装前复核失败，HDC 目标已不属于所选鸿蒙模拟器。'; return 1; }
  fi
  targets="$(harmony_hdc_targets)" || return
  if [[ $'\n'"$targets"$'\n' != *$'\n'"$device"$'\n'* ]]; then
    fail "所选鸿蒙设备已断开（$device）。"
    return 1
  fi
  output="$(step "$HDC" -t "$device" install -r "$hap" 2>&1)" || result=$?
  print -r -- "$output"
  if (( result != 0 )) || [[ "${output:l}" != *'install bundle successfully'* ]]; then
    fail 'HDC 未成功安装 HAP，已停止启动应用。'
    return "$((result > 0 ? result : 1))"
  fi
  output="$(step "$HDC" -t "$device" shell aa start -b "$bundle" -m "$module" -a "$ability" 2>&1)" || result=$?
  print -r -- "$output"
  if (( result != 0 )) || [[ "${output:l}" != *'start ability successfully'* ]]; then
    fail 'HDC 未成功启动 Ability。'
    return "$((result > 0 ? result : 1))"
  fi
}

# Gradle 源码和可能含本机值的属性只记摘要，供导入核对工程版本。
android_snapshot_fingerprint() {
  case "$1" in
    (settings.gradle|settings.gradle.kts|gradle.properties|gradle/wrapper/gradle-wrapper.properties|build.gradle|build.gradle.kts) return 0 ;;
    (*/build.gradle|*/build.gradle.kts) [[ "${1:h}" != */* ]]; return ;;
  esac
  return 1
}

snapshot_name_allowed() {
  local relative="$1" part
  local -a components=( "${(@s:/:)relative}" )
  for part in "${(@s:/:)relative}"; do
    [[ "$part" =~ '^[[:alnum:]_@.+-]+$' && "$part" != .* && "$part" != *. ]] || return 1
    case "${part:l}" in
      node_modules|oh_modules|pods|dist|build|con|prn|aux|nul|com[1-9]|lpt[1-9]) return 1 ;;
    esac
  done
  if [[ "$KIND" == android ]] && android_snapshot_fingerprint "$relative"; then return 0; fi
  case "$KIND:$relative" in
    (rn:package.json|web:package.json|uniapp:package.json|rn:package-lock.json|web:package-lock.json|uniapp:package-lock.json|rn:npm-shrinkwrap.json|web:npm-shrinkwrap.json|uniapp:npm-shrinkwrap.json|rn:pnpm-lock.yaml|web:pnpm-lock.yaml|uniapp:pnpm-lock.yaml|rn:yarn.lock|web:yarn.lock|uniapp:yarn.lock|rn:bun.lock|web:bun.lock|uniapp:bun.lock|rn:bun.lockb|web:bun.lockb|uniapp:bun.lockb) return 0 ;;
    (rn:pnpm-workspace.yaml|web:pnpm-workspace.yaml|uniapp:pnpm-workspace.yaml) return 0 ;;
    (android:gradle/android-sdk-packages.txt|android:gradle/libs.versions.toml|android:gradle.lockfile|android:*/gradle.lockfile) (( ${#components} <= 2 )); return ;;
    (android:gradle/dependency-locks/*.lockfile) (( ${#components} == 3 )); return ;;
    (harmony:oh-package.json5|harmony:oh-package-lock.json5|harmony:*/oh-package.json5|harmony:*/oh-package-lock.json5) (( ${#components} <= 3 )); return ;;
  esac
  return 1
}

snapshot_candidate_paths() {
  case "$KIND" in
    rn|web|uniapp)
      print -l -- package.json package-lock.json npm-shrinkwrap.json pnpm-lock.yaml yarn.lock bun.lock bun.lockb pnpm-workspace.yaml
      ;;
    android)
      print -l -- settings.gradle settings.gradle.kts build.gradle build.gradle.kts gradle.properties \
        gradle/wrapper/gradle-wrapper.properties */build.gradle(N.) */build.gradle.kts(N.) \
        gradle/android-sdk-packages.txt gradle/libs.versions.toml gradle.lockfile \
        */gradle.lockfile(N.) gradle/dependency-locks/*.lockfile(N.)
      ;;
    harmony)
      print -l -- oh-package.json5 oh-package-lock.json5 */oh-package.json5(N.) */oh-package-lock.json5(N.) \
        */*/oh-package.json5(N.) */*/oh-package-lock.json5(N.)
      ;;
  esac
}

snapshot_checksum() {
  local data
  data="$(/usr/bin/shasum -a 256 "$1")" || return
  print -r -- "${data%% *}"
}

safe_relative_file() {
  local root="$1" relative="$2" entry="$1/$2"
  snapshot_name_allowed "$relative" &&
    [[ "${entry:A}" == "$root/$relative" && ! -L "$entry" ]]
}

write_snapshot() (
  local dest="${SNAPSHOT:-$HOME/Downloads}" folder output relative sum format=JobsFrontendDependencies/1
  local -a extensions
  [[ -d "$dest" ]] || { fail "快照输出目录不存在（$dest）。"; return 1; }
  folder="$(mktemp -d "${dest:A}/.Jobs-$KIND-snapshot-partial.XXXXXXXX")" || return
  output="${folder:h}/Jobs-$KIND-依赖快照.${folder##*.}"
  trap "[[ ! -d ${(q)folder} ]] || /bin/rm -r -- ${(q)folder}" EXIT
  if [[ "$KIND" == android ]]; then format=JobsFrontendDependencies/2; fi
  /bin/mkdir "$folder/files" || return
  printf '%s\t%s\n' "$format" "$KIND" > "$folder/manifest.tsv" || return
  extensions=( "${(@f)$(snapshot_candidate_paths)}" )
  local copied=0
  for relative in "${extensions[@]}"; do
    [[ -f "$PROJECT/$relative" ]] && snapshot_name_allowed "$relative" || continue
    safe_relative_file "$PROJECT" "$relative" || { fail "无法提取包含链接的文件（$relative）。"; return 1; }
    sum="$(snapshot_checksum "$PROJECT/$relative")" || return
    if [[ "$KIND" == android ]] && android_snapshot_fingerprint "$relative"; then
      printf '%s\t%s\n' "$sum" "$relative" >> "$folder/manifest.tsv" || return
      (( copied += 1 ))
      continue
    fi
    if LC_ALL=C /usr/bin/grep -aEq 'https?://[^/@[:space:]]+@' "$PROJECT/$relative"; then
      fail "文件疑似含内嵌 URL 凭据（$relative）。"
      return 1
    fi
    /bin/mkdir -p "$folder/files/${relative:h}" &&
      /bin/cp "$PROJECT/$relative" "$folder/files/$relative" || return
    [[ "$sum" == "$(snapshot_checksum "$folder/files/$relative")" ]] ||
      { fail "提取期间源文件发生变化（$relative）。"; return 1; }
    printf '%s\t%s\n' "$sum" "$relative" >> "$folder/manifest.tsv" || return
    (( copied += 1 ))
  done
  (( copied > 0 )) || { fail '没有可提取的项目依赖声明或锁文件。'; return 1; }
  [[ ! -e "$output" && ! -L "$output" ]] && /bin/mv -- "$folder" "$output" || return
  print -r -- "已提取 $copied 项依赖资料，快照 $output"
  if [[ "$KIND" == android ]]; then print -r -- 'Gradle 构建脚本和属性仅记录 SHA-256，供导入核对。'; fi
)

restore_snapshot() {
  local incoming="$SNAPSHOT" format kind sha relative extra actual backup file staged_sum
  local -a restore=() staged=() changed=()
  local -A seen
  if [[ -z "$incoming" ]]; then
    printf '%s ' '输入或拖入依赖快照目录，回车继续：' >&2
    IFS= read -r incoming || return 130
    incoming="${(Q)incoming}"
  fi
  incoming="${incoming:A}"
  has_file "$incoming/manifest.tsv" && [[ -d "$incoming/files" && ! -L "$incoming/files" ]] ||
    { fail '目录不是有效的依赖快照。'; return 1; }
  {
    IFS=$'\t' read -r format kind extra || return 1
    kind="${kind%$'\r'}"
    [[ ( "$format" == JobsFrontendDependencies/1 || ( "$format" == JobsFrontendDependencies/2 && "$KIND" == android ) ) &&
       "$kind" == "$KIND" && -z "$extra" ]] ||
      { fail '快照版本或项目类型与当前项目不匹配。'; return 1; }
    while IFS=$'\t' read -r sha relative extra || [[ -n "$sha" ]]; do
      relative="${relative%$'\r'}"
      [[ "$sha" =~ '^[0-9a-f]{64}$' && -z "$extra" ]] &&
        safe_relative_file "$incoming/files" "$relative" &&
        safe_relative_file "$PROJECT" "$relative" &&
        [[ -z "${seen[$relative]:-}" ]] ||
        { fail "快照存在重复、非法路径或目标链接（$relative）。"; return 1; }
      seen[$relative]="$sha"
      if [[ "$KIND" == android ]] && android_snapshot_fingerprint "$relative"; then
        [[ "$format" == JobsFrontendDependencies/2 && ! -e "$incoming/files/$relative" && -f "$PROJECT/$relative" ]] &&
          [[ "$sha" == "$(snapshot_checksum "$PROJECT/$relative")" ]] ||
          { fail "Gradle 声明摘要不一致（$relative）。请使用同一版本的工程。"; return 1; }
        continue
      fi
      [[ -f "$incoming/files/$relative" ]] || { fail "快照缺少文件（$relative）。"; return 1; }
      actual="$(snapshot_checksum "$incoming/files/$relative")" || return
      [[ "$sha" == "$actual" ]] || { fail "快照校验失败（$relative）。"; return 1; }
      if [[ "${relative:t}" == package.json || "${relative:t}" == oh-package.json5 || "${relative:t}" == libs.versions.toml ||
            "${relative:t}" == pnpm-workspace.yaml || "$KIND:$relative" == android:gradle/android-sdk-packages.txt ]]; then
        /usr/bin/cmp -s "$PROJECT/$relative" "$incoming/files/$relative" ||
          { fail "目标依赖声明不一致（$relative）。请使用同一版本的工程。"; return 1; }
      else
        [[ -d "$PROJECT/${relative:h}" && ( ! -e "$PROJECT/$relative" || -f "$PROJECT/$relative" ) ]] ||
          { fail "目标文件位置不可用（$relative）。"; return 1; }
        /usr/bin/cmp -s "$PROJECT/$relative" "$incoming/files/$relative" || restore+=("$relative")
      fi
    done
  } < "$incoming/manifest.tsv"
  case "$KIND" in
    rn|web|uniapp) [[ -n "${seen[package.json]:-}" ]] || { fail '快照未包含 package.json。'; return 1; } ;;
    harmony) [[ -n "${seen[oh-package.json5]:-}" ]] || { fail '快照未包含 oh-package.json5。'; return 1; } ;;
    android)
      (( ${#seen} )) || { fail '快照未包含 Android 依赖资料。'; return 1; }
      if [[ "$format" == JobsFrontendDependencies/2 ]]; then
        local -a candidates=( "${(@f)$(snapshot_candidate_paths)}" )
        for relative in "${candidates[@]}"; do
          [[ -f "$PROJECT/$relative" ]] && snapshot_name_allowed "$relative" || continue
          if android_snapshot_fingerprint "$relative" || [[ "$relative" == gradle/android-sdk-packages.txt || "$relative" == gradle/libs.versions.toml ]]; then
            [[ -n "${seen[$relative]:-}" ]] || { fail "快照缺少目标声明（$relative）。"; return 1; }
          fi
        done
      fi
      ;;
  esac
  if (( ${#restore} == 0 )); then
    print -r -- '当前工程已与可恢复的快照内容一致。'
    return
  fi
  printf '将恢复以下依赖锁文件\n'
  printf '  %s\n' "${restore[@]}"
  prompt '输入全大写 YES（区分大小写）恢复，其它输入取消。' YES || return 130
  backup="$(mktemp -d "${TMPDIR:-/tmp}/jobs-frontend-lock-backup.XXXXXXXX")" || return
  print -r -- "备份目录 $backup"
  for relative in "${restore[@]}"; do
    if [[ -e "$PROJECT/$relative" ]]; then
      /bin/mkdir -p "$backup/${relative:h}" && /bin/cp -p "$PROJECT/$relative" "$backup/$relative" || return
    fi
    file="$(mktemp "$PROJECT/${relative:h}/.jobs-frontend-restore.XXXXXXXX")" || break
    staged+=("$file")
    /bin/cp "$incoming/files/$relative" "$file" || break
    staged_sum="$(snapshot_checksum "$file")" || break
    [[ "$staged_sum" == "${seen[$relative]}" ]] || break
  done
  if (( ${#staged} != ${#restore} )) || [[ "$relative" != "${restore[-1]}" ]] ||
     [[ "$staged_sum" != "${seen[${restore[-1]}]}" ]]; then
    for file in "${staged[@]}"; do /bin/rm -- "$file"; done
    fail '无法准备完整的锁文件恢复，原锁文件未被修改。'
    return 1
  fi
  local i
  for (( i=1; i<=${#restore}; i++ )); do
    relative="${restore[i]}"
    safe_relative_file "$PROJECT" "$relative" && /bin/mv -f -- "${staged[i]}" "$PROJECT/$relative" || break
    changed+=("$relative")
  done
  if (( ${#changed} != ${#restore} )); then
    for relative in "${changed[@]}"; do
      if [[ -f "$backup/$relative" ]]; then
        /bin/cp -p "$backup/$relative" "$PROJECT/$relative" || print -u2 -r -- "请从 $backup 手动恢复 $relative"
      else
        /bin/rm -- "$PROJECT/$relative"
      fi
    done
    for file in "${staged[@]}"; do [[ ! -f "$file" ]] || /bin/rm -- "$file"; done
    fail "锁文件恢复失败，备份位于 $backup"
    return 1
  fi
  frontend_success '锁文件已恢复。需要在本机重新解析时，选择“拉取依赖”。'
}

clean_project() {
  local relative git_root
  local -a candidates=() safe=()
  case "$KIND" in
    rn) candidates=(.expo build/ios-simulator build/jobs-ios-archive.*(N/) ios/build android/.gradle android/build android/app/build) ;;
    android) candidates=(.gradle .kotlin build */build(N/)) ;;
    harmony) candidates=(.hvigor build */build(N/) */*/build(N/)) ;;
    web|uniapp) candidates=(dist .vite .next .nuxt .output unpackage/dist) ;;
  esac
  git_root="$(git rev-parse --show-toplevel 2>/dev/null)"
  for relative in "${candidates[@]}"; do
    local full="$PROJECT/$relative"
    [[ -d "$full" && ! -L "$full" && "${full:A}" == "$PROJECT/$relative" ]] || continue
    if [[ -n "$git_root" && -n "$(git ls-files -- "$relative")" ]] ||
       [[ -n "$(/usr/bin/find "$full" -name .git -print -quit)" ]]; then
      print -r -- "保护 Git 跟踪目录 $relative"
    else
      safe+=("$relative")
    fi
  done
  (( ${#safe} > 0 )) || { print -r -- '当前没有可清理的构建输出。'; return; }
  printf '清理以下本工程生成目录\n'
  printf '  %s\n' "${safe[@]}"
  prompt '输入全大写 YES（区分大小写）永久清理，其它输入取消。' YES || return 130
  for relative in "${safe[@]}"; do
    local full="$PROJECT/$relative"
    [[ -d "$full" && ! -L "$full" && "${full:A}" == "$PROJECT/$relative" ]] ||
      { fail "清理路径状态已改变（$relative）。"; return 1; }
    if [[ -n "$git_root" && -n "$(git ls-files -- "$relative")" ]] ||
       [[ -n "$(/usr/bin/find "$full" -name .git -print -quit)" ]]; then
      fail "清理前发现新加入的跟踪文件或仓库（$relative）。"
      return 1
    fi
    /bin/rm -r -- "$full" || return
    frontend_success "已清理：$relative"
  done
}

android_upgrade_status() {
  local message="$1"
  if [[ "${2:-}" == success && -t 2 ]] && terminal_colors_available; then
    printf '\033[1;32m%s\033[0m\n' "$message" >&2
  else
    print -u2 -r -- "$message"
  fi
  print -r -- "$message" >> "$LOG"
}

# Gradle 留在前台接收 Ctrl+C，等待提示独立于它的输出。
android_upgrade_gradle_step() (
  local stage="$1" started=$SECONDS heartbeat='' result
  shift
  trap 'if [[ -n "$heartbeat" ]]; then kill "$heartbeat" 2>/dev/null; wait "$heartbeat" 2>/dev/null; fi' EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  android_upgrade_status "正在${stage}。Gradle 可能在等待远程仓库，可按 Ctrl+C 取消。"
  if zmodload zsh/zselect; then
    (
      while true; do
        zselect -t 1000
        android_upgrade_status "仍在${stage}，已用 $((SECONDS - started)) 秒。按 Ctrl+C 取消。"
      done
    ) &
    heartbeat=$!
  fi
  step "${GRADLE[@]}" "$@"
  result=$?
  if [[ "$stage" == '读取工程 Gradle 任务' ]] && (( result != 0 && result != 130 && result != 143 )); then
    android_upgrade_status "${stage}失败，退出码 $result。请查看上方 Gradle 错误。"
  fi
  return "$result"
)

# 保留 Gradle 退出码，并识别依赖报告里退出码为 0 的解析失败。
refresh_android_dependencies() (
  local output result stage="$1" started=$SECONDS
  shift
  output="$(mktemp "${TMPDIR:-/tmp}/jobs-frontend-gradle.XXXXXXXX")" || return
  trap '/bin/rm -f -- "$output"' EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  android_upgrade_gradle_step "$stage" "$@" --refresh-dependencies --console=plain 2>&1 | /usr/bin/tee "$output"
  local -a results=( "${pipestatus[@]}" )
  result=${results[1]}
  if (( result == 0 )); then
    result=${results[2]}
    if (( result == 0 )) && /usr/bin/grep -Eq '(^|[[:space:]])FAILED([[:space:]]|$)' "$output"; then
      fail 'Gradle 依赖报告包含无法解析的项目。'
      result=1
    fi
  fi
  if (( result == 0 )); then
    android_upgrade_status "✔ ${stage}完成，用时 $((SECONDS - started)) 秒。" success
  elif (( result != 130 && result != 143 )); then
    if /usr/bin/grep -Eiq 'Remote host terminated the handshake|SSLHandshakeException|Read timed out|Connect timed out|Connection timed out|UnknownHostException|Connection reset' "$output"; then
      android_upgrade_status 'Gradle 访问依赖仓库时发生连接错误。请根据上方域名和错误检查网络及 Gradle 的 HTTPS 代理配置，再重试。'
    fi
    android_upgrade_status "${stage}失败，退出码 $result，用时 $((SECONDS - started)) 秒。"
  fi
  return "$result"
)

upgrade_dependencies() {
  local chosen found task
  local -a upgrade_tasks locks reports
  if [[ "$KIND" == android ]]; then
    found="$(gradle_tasks '(^|:)(versionCatalogUpdate|refreshVersions|useLatestVersions|dependencies)$')" || return
    for task in "${(@f)found}"; do
      [[ -n "$task" ]] || continue
      if [[ "${task##*:}" == dependencies ]]; then reports+=(":${task#:}"); else upgrade_tasks+=("$task"); fi
    done
    locks=( gradle.lockfile(N.) */gradle.lockfile(N.) gradle/dependency-locks/*.lockfile(N.) )
    if (( ${#locks} > 0 && ${#reports} > 0 )); then upgrade_tasks+=(刷新依赖锁); fi
    if (( ${#upgrade_tasks} == 0 )); then
      (( ${#reports} > 0 )) || { fail 'Gradle 未列出可用的依赖任务。请检查项目设置。'; return 1; }
      upgrade_tasks+=(刷新依赖解析)
    fi
    chosen="$(select_target '工程依赖升级方式' "${upgrade_tasks[@]}")" || return
    if [[ "$chosen" == 刷新依赖解析 ]]; then
      print -r -- '工程没有自动升级任务或依赖锁。将按当前版本声明刷新依赖解析。'
      print -r -- '如需升级固定版本，请修改工程的 build.gradle、build.gradle.kts 或版本目录，再运行验证。'
      if ! prompt '直接按回车刷新依赖解析，输入任意字符后按回车取消。'; then
        android_upgrade_status '已取消刷新依赖解析。'
        return 130
      fi
      refresh_android_dependencies "$chosen" "${reports[@]}"
      return
    fi
  fi
  printf '%s\n' '按当前工程声明范围更新依赖和锁文件。' '升级结束后检查版本控制差异，并运行工程验证。'
  prompt '输入全大写 YES（区分大小写）执行依赖升级，其它输入取消。' YES || return 130
  SNAPSHOT="${TMPDIR:-/tmp}" write_snapshot || return
  case "$KIND" in
    rn|web|uniapp)
      case "${JS_MANAGER:t}" in
        npm) run_npm_dependency_command update ;;
        pnpm|bun) step "$JS_MANAGER" update ;;
        yarn)
          if [[ "$("$JS_MANAGER" --version)" == 1.* ]]; then
            step "$JS_MANAGER" upgrade
          else
            step "$JS_MANAGER" up -R '*'
          fi
          ;;
      esac || return $?
      frontend_success 'JavaScript 依赖升级完成。'
      ;;
    android)
      if [[ "$chosen" == 刷新依赖锁 ]]; then
        refresh_android_dependencies "$chosen" "${reports[@]}" --write-locks
      else
        step "${GRADLE[@]}" "$chosen" || return $?
        frontend_success 'Gradle 依赖升级完成。'
      fi
      ;;
    harmony)
      step "$OHPM" update || return $?
      frontend_success 'OHPM 依赖升级完成。'
      ;;
  esac
}

project_doctor() {
  local tool
  case "$KIND" in
    rn|web|uniapp) for tool in node npm pnpm yarn bun; do command -v "$tool" || true; done ;;
    android) for tool in java gradle adb; do command -v "$tool" || true; done ;;
    harmony) for tool in ohpm hvigorw hdc; do command -v "$tool" || true; done ;;
  esac
  if [[ "$KIND" == rn ]]; then
    xcode-select -p
    xcrun simctl list devices available
    command -v pod || true
  fi
  if [[ "$KIND" == rn || "$KIND" == android ]]; then
    android_sdk || return
    print -r -- "Android SDK $ANDROID_SDK"
    [[ ! -x "$ADB" ]] || "$ADB" devices -l
  fi
  print -r -- "项目识别 $KIND"
}

js_action() {
  if [[ ! -f package.json ]]; then
    case "$KIND/$ACTION" in
      web/run|web/configure) step open "$PROJECT/index.html" ;;
      web/*) fail '静态 HTML 工程可以直接预览。该操作需要工程声明的构建或依赖配置。' ;;
      uniapp/run|uniapp/configure|uniapp/build)
        print -r -- '这是 HBuilderX 工程。已交给 HBuilderX，在 IDE 中选择运行或发行目标。'
        step open -a HBuilderX "$PROJECT"
        ;;
      *) fail '工程没有 package.json，请在 HBuilderX 管理本项目操作。' ;;
    esac
    return
  fi
  prepare_js_manager || return
  case "$ACTION" in
    pull) install_js_dependencies ;;
    upgrade) upgrade_dependencies ;;
    configure)
      install_js_dependencies || return
      if [[ "$KIND" == rn ]]; then
        if has_package_dependency expo; then require_project_expo || return; fi
        rn_native configure
      fi
      ;;
    run|build)
      if [[ "$KIND" == rn ]]; then
        ensure_js_dependencies || return
        rn_native "$ACTION"
        return
      fi
      if [[ "$ACTION" == run ]]; then run_js_project dev dev start; else run_js_project build build; fi
      ;;
    automation)
      ensure_js_dependencies || return
      local -a options=()
      local name selected
      for name in typecheck lint test check:catalog codegen; do
        if pjson "scripts.$name" >/dev/null; then options+=("$name"); fi
      done
      selected="$(select_target '执行工程自动化脚本' "${options[@]}")" || return
      project_script "$selected"
      ;;
  esac
}

android_action() {
  require_android && gradle_wrapper || return
  case "$ACTION" in
    configure) step "${GRADLE[@]}" --version && step "${GRADLE[@]}" dependencies ;;
    pull) step "${GRADLE[@]}" dependencies ;;
    run) run_android_project ;;
    build) build_android_project ;;
    upgrade) upgrade_dependencies ;;
    automation)
      local -a options
      local chosen found
      found="$(gradle_tasks '(^|:)(check|lint([A-Za-z0-9]*Debug)?|test([A-Za-z0-9]*DebugUnitTest)?)$')" || return
      options=( "${(@f)found}" )
      options=( "${(@)options:#}" )
      chosen="$(select_target '执行 Android 校验任务' "${options[@]}")" || return
      step "${GRADLE[@]}" "$chosen"
      ;;
  esac
}

harmony_action() {
  if [[ "$ACTION" == run ]]; then run_harmony_project; return; fi
  harmony_tools || return
  case "$ACTION" in
    configure) step "$OHPM" --version && step "${HVIGOR[@]}" --version && step "$OHPM" install --all ;;
    pull) step "$OHPM" install --all ;;
    build)
      local chosen
      chosen="$(select_target '鸿蒙构建产物' hap app)" || return
      case "$chosen" in
        hap) step "${HVIGOR[@]}" assembleHap --mode module -p buildMode=release --no-daemon && artifact_paths hap ;;
        app) step "${HVIGOR[@]}" assembleApp --mode project -p buildMode=release --no-daemon && artifact_paths app ;;
      esac
      ;;
    upgrade) upgrade_dependencies ;;
    automation) step "${HVIGOR[@]}" tasks --mode module --no-daemon ;;
  esac
}

run_action() {
  case "$ACTION" in
    export) write_snapshot; return ;;
    import) restore_snapshot; return ;;
    clean) clean_project; return ;;
    doctor) project_doctor; return ;;
  esac
  case "$KIND" in
    rn|web|uniapp) js_action ;;
    android) android_action ;;
    harmony) harmony_action ;;
  esac
}

main() {
  WORKER_FILE="${${(%):-%x}:A}"
  KIND="${1:-}"
  ACTION="${2:-}"
  PROJECT="${3:-}"
  TARGET="${4:-}"
  SNAPSHOT="${5:-}"
  if [[ -n "$PROJECT" && -d "$PROJECT" ]]; then PROJECT="${PROJECT:A}"; fi
  usage
  if [[ "$KIND" == --help || "$KIND" == -h ]]; then return; fi
  [[ -n "$PROJECT" && -d "$PROJECT" ]] || { fail '请对可用的项目文件夹执行本工具。'; return 2; }
  local detected
  detected="$(find_project_kind)"
  [[ "$detected" == "$KIND" && -n "$KIND" ]] || { fail "目录与菜单项目类型不匹配（检测结果 ${detected:-未知}）。"; return 2; }
  case "$ACTION" in
    run|configure|build|pull|export|import|upgrade|automation|doctor|clean) ;;
    *) fail '未知操作。'; return 2 ;;
  esac
  print -r -- "工程 $PROJECT"
  print -r -- "操作 $KIND / $ACTION"
  prompt '按回车继续，或输入任意字符取消。' || return 130

  setopt pipefail
  LOG="$(umask 077; mktemp "${TMPDIR:-/tmp}/jobs-frontend.XXXXXXXX")" || return 1
  trap 'exit 130' INT
  trap 'exit 143' TERM
  cd "$PROJECT" || return 1
  if [[ "$ACTION" == run ]]; then print -r -- "运行项目：${(V)PROJECT:t}" >> "$LOG"; fi
  print -r -- "$KIND/$ACTION $PROJECT" >> "$LOG"
  run_action
  local result=$?
  print -r -- "退出码 $result" >> "$LOG"
  print -r -- "退出码 $result，运行日志 $LOG"
  return "$result"
}

main "$@"
