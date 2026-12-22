#!/bin/zsh
# 用途：在临时夹具校验 Finder 大前端工具的分派和安全边界。
# 范围：只写临时目录，不安装依赖、不启动真实模拟器。

fail() { print -u2 -r -- "$*"; exit 1; }
# 按进度请求逐项模拟窗口应答，初始只选 iOS，在公共步骤后追加 Android。
answer_rn_setup() {
  local events="$1" sequence=0 attempt item
  shift
  for item in "$@"; do
    (( ++sequence ))
    attempt=0
    until /usr/bin/grep -Fq "\"setup.next.$sequence\"" "$events"; do
      (( ++attempt <= 200 )) || return 1
      /bin/sleep 0.05
    done
    print -r -- "$item" > "${events:h}/answer"
    /bin/mv "${events:h}/answer" "${events:h}/next-$sequence"
  done
}
# 沿用现有假包管理器、SDK 和 Gradle，不执行真实构建、下载或设备操作。
test_rn_setup() {
  local project="$root/RN 一键配置" events="$root/rn-session/events.jsonl" result responder code=0
  local -x JOBS_FLUTTER_SETUP_EVENTS="$events" JOBS_SETUP_LIVE=0 JOBS_SETUP_TARGETS=''
  local -x JAVA_HOME="$root/jdk" ANDROID_HOME="$sdk" FIXTURE_CALLS="$root/rn-npm"
  local -x FIXTURE_GRADLE_REFRESH_CALLS="$root/rn-gradle" npm_config_cache="$root/rn-cache"
  mkdir -p "$project" "${events:h}"
  cp "$rn/package.json" "$rn/package-lock.json" "$project/"
  result="$(printf 'n\n' | "$worker" rn setup "$project" 2>&1)" || code=$?
  [[ "$code" == 130 && ! -e "$FIXTURE_CALLS" && "$(<"$events")" == *'"setup.input","state":"waiting"'*'"setup.input","state":"running"'* ]] || fail "$result"

  code=0
  result="$(printf '\n' | "$worker" rn setup "$project" ios,invalid 2>&1)" || code=$?
  [[ "$code" == 2 && ! -e "$FIXTURE_CALLS" ]] || fail '非法平台计划不应安装公共依赖'
  code=0
  : > "$events"
  answer_rn_setup "$events" android &
  responder=$!
  result="$(printf '\n' | JOBS_SETUP_LIVE=1 "$worker" rn setup "$project" 2>&1)" || code=$?
  wait "$responder" || fail "$result"
  [[ "$code" == 2 && ! -e "$FIXTURE_CALLS" ]] || fail '配置窗口不应绕过公共步骤'

  : > "$events"
  result="$(printf '\n' | "$worker" rn setup "$project" 2>&1)"
  [[ "$(<"$events")" == *'"targets.common","state":"succeeded"'* && "$(<"$events")" != *'"targets.ios"'* && "$result" != *'expo invoked'* ]] || fail "$result"
  : > "$events"
  code=0
  result="$(printf '\n' | "$worker" rn setup "$project" android,ios 2>&1)" || code=$?
  [[ "$code" == 65 && "$(<"$events")" == *'"targets.android","state":"attention"'*'"targets.ios","state":"attention"'* &&
     "$result" != *'expo invoked'* && ! -d "$project/ios" && ! -d "$project/android" ]] || fail "$result"

  mkdir -p "$project/ios" "$project/android"
  touch "$project/ios/Podfile"
  cp -R "$android/gradle" "$android/gradlew" "$project/android/"
  : > "$events"
  result="$(printf '\n' | JAVA_HOME="$root/invalid" "$worker" rn setup "$project" ios 2>&1)"
  [[ "$(<"$events")" == *'"targets.ios","state":"succeeded"'* && "$(<"$events")" != *'"java"'* &&
     ! -e "$FIXTURE_GRADLE_REFRESH_CALLS" && "$result" == *'pod install fixture'* ]] || fail "$result"
  : > "$events"
  result="$(printf '\n' | "$worker" rn setup "$project" android 2>&1)"
  [[ "$(<"$events")" == *'"targets.android","state":"succeeded"'* && "$(<"$events")" != *'"xcode"'* &&
     "$result" != *'pod install fixture'* && "$result" != *'expo invoked'* ]] || fail "$result"

  : > "$events"
  : > "$FIXTURE_CALLS"
  : > "$FIXTURE_GRADLE_REFRESH_CALLS"
  answer_rn_setup "$events" common ios android done &
  responder=$!
  code=0
  result="$(printf '\n' | JOBS_SETUP_LIVE=1 JOBS_SETUP_TARGETS=ios "$worker" rn setup "$project" 2>&1)" || code=$?
  wait "$responder" || fail "配置窗口未收到全部动态请求 $result"
  [[ "$code" == 0 && "$(<"$FIXTURE_CALLS")" == "ci:$npm_config_cache" && "$result" != *'expo invoked'* &&
     "$(<"$FIXTURE_GRADLE_REFRESH_CALLS")" == $':app:dependencies\n--console=plain'* ]] || fail "$result"
  node - "$events" <<'JS'
const fs = require("node:fs");
const assert = require("node:assert/strict");
const events = fs.readFileSync(process.argv[2], "utf8").trim().split("\n").map(JSON.parse);
const phases = ["targets.common", "node", "manager", "packages", "targets.ios", "xcode", "pods",
                "targets.android", "java", "platforms", "gradle"];
assert.deepEqual(events.filter(e => e.state === "running" && phases.includes(e.id)).map(e => e.id), phases);
for (const id of phases) {
  assert.deepEqual(events.filter(e => e.id === id).map(e => e.state), ["running", "succeeded"]);
}
assert.ok(events.some(e => e.id === "manager.lock" && e.parent === "manager" && e.version === "11.0.0"));
JS
  : > "$events"
  result="$(printf '\n' | NO_PROXY='' FIXTURE_GRADLE_REFRESH_RESULT=report "$worker" rn setup "$project" android,ios 2>&1)" || code=$?
  [[ "$code" == 1 && "$(<"$events")" == *'"targets.android","state":"failed"'*'"targets.ios","state":"succeeded"'* ]] || fail "$result"
  : > "$events"
  code=0
  result="$(printf '\n' | FIXTURE_OTHER_ERROR=1 "$worker" rn setup "$project" ios 2>&1)" || code=$?
  [[ "$code" == 42 && "$(<"$events")" == *'"targets.common","state":"failed"'* && "$(<"$events")" != *'"targets.ios"'* ]] || fail "$result"
  : > "$events"
  code=0
  result="$(printf '\n' | "$worker" rn setup "$project" macos,ohos,windows,ios 2>&1)" || code=$?
  [[ "$code" == 65 && "$(<"$events")" == *'"targets.macos","state":"attention"'*'"targets.ohos","state":"attention"'*'"targets.windows","state":"attention"'*'"targets.ios","state":"succeeded"'* ]] || fail "$result"
  mkdir -p "$project/macos" "$project/windows"
  touch "$project/macos/Podfile" "$project/windows/App.sln"
  local package
  for package in react-native-macos react-native-windows react-native-web react-dom @expo/metro-runtime; do
    mkdir -p "$project/node_modules/$package"
    print -r -- '{"version":"1.2.3"}' > "$project/node_modules/$package/package.json"
  done
  print -r -- '{"name":"fixture-rn","dependencies":{"react-native":"1","expo":"1","react-native-macos":"1","react-native-windows":"1","react-native-web":"1","react-dom":"1","@expo/metro-runtime":"1"}}' > "$project/package.json"
  : > "$events"
  code=0
  result="$(printf '\n' | "$worker" rn setup "$project" windows,macos,web 2>&1)" || code=$?
  [[ "$code" == 65 && "$(<"$events")" == *'"rnw.package","state":"succeeded"'*'"targets.windows","state":"attention"'*'"targets.macos","state":"succeeded"'*'"targets.web","state":"succeeded"'* ]] || fail "$result"
  local platform="$project/Platforms/macos"
  mkdir -p "$platform/macos" "$platform/node_modules/react-native-macos"
  touch "$platform/macos/Podfile" "$platform/package-lock.json"
  print -r -- '{"dependencies":{"react-native":"1","react-native-macos":"1"}}' > "$platform/package.json"
  print -r -- '{"version":"0.83.2"}' > "$platform/node_modules/react-native-macos/package.json"
  print -r -- '{"dependencies":{"react-native":"1","expo":"1"},"jobsRNPlatforms":{"macos":"Platforms/macos","windows":"../windows"}}' > "$project/package.json"
  : > "$events"
  code=0
  result="$(printf '\n' | "$worker" rn setup "$project" windows,macos,ios 2>&1)" || code=$?
  [[ "$code" == 65 && "$result" == *react-native-macos@0.83.2* &&
    "$(<"$events")" == *'"targets.windows","state":"attention"'*'"xcode.packages","state":"succeeded"'*'"targets.macos","state":"succeeded"'*'"targets.ios","state":"succeeded"'* ]] || fail "$result"
  mv "$platform" "$project/another"
  ln -s ../another "$platform"
  : > "$events"
  code=0
  result="$(printf '\n' | "$worker" rn setup "$project" macos 2>&1)" || code=$?
  [[ "$code" == 65 && "$(<"$events")" == *'"targets.macos","state":"attention"'* && "$result" != *react-native-macos@* ]] || fail "$result"
  print -r -- 'RN 一键配置和动态平台队列夹具通过。'
}

# 新旧 Support 都必须能定位随包创建器，测试只解析路径，不启动模拟器。
test_support_layout() (
  local worker="$1" root="$2" creator name platform
  source <(/usr/bin/sed '/^main "\$@"/,$d' "$worker")
  FRONTEND_SUPPORT="$(frontend_support_directory "$worker")"
  [[ -s "$FRONTEND_SUPPORT/HarmonySimulatorInventory.jxa" && -s "$FRONTEND_SUPPORT/ResolveRNOH.cjs/ResolveRNOH.cjs" ]] ||
    fail '工作脚本未定位到完整的 Support 资源'
  for platform in IOS Android Harmony; do
    name="【MacOS】Create${platform}Simulator.zsh"
    creator="$(frontend_simulator_script "$platform")"
    [[ "$creator" == "$FRONTEND_SUPPORT/SimulatorCreators/$name/$name" ]] || fail "新包装路径错误 $creator"
  done
  mkdir -p "$root/SimulatorCreators"
  FRONTEND_SUPPORT="$(frontend_support_directory "$root/JobsFrontendTools.sh")"
  for platform in IOS Android Harmony; do
    name="Create${platform}Simulator.zsh"
    print -r -- '# old layout' > "$root/SimulatorCreators/$name"
    creator="$(frontend_simulator_script "$platform")"
    [[ "$creator" == "${root:A}/SimulatorCreators/$name" ]] || fail "旧版路径错误 $creator"
  done
)

# 只加载识别函数，覆盖 Finder 菜单和命令执行之间的复核边界。
test_project_detection() (
  local worker="$1" root="$2" name detected
  source <(/usr/bin/sed '/^main "\$@"/,$d' "$worker")
  mkdir -p "$root"/{backup,inline,dependency,link,module,plugin,comments/node_modules/src/main,oversized,typed,mixed,web,external/src/main,linked-main/app/src,android}
  print -r -- "include ':core'" > "$root/backup/settings.gradle"
  print -r -- "plugins { id 'com.android.application' }" > "$root/backup/build.gradle.bak"
  print -r -- "plugins { id 'com.android.applicationExtra' }" > "$root/plugin/build.gradle"
  print -rl -- "// id 'com.android.library'" "/* id 'com.android.application' */" > "$root/comments/build.gradle"
  touch "$root/comments/node_modules/src/main/AndroidManifest.xml"
  print -r -- 'plugins { id("com.android.application") }' > "$root/android/build.gradle.kts"
  print -r -- 'flutter: {}' > "$root/inline/pubspec.yaml"
  touch "$root/inline/index.html" "$root"/external/src/{manifest.json,pages.json,main/AndroidManifest.xml}
  print -r -- '{"dependencies":{"expo":"1"}}' > "$root/external/package.json"
  ln -s "$root/external/package.json" "$root/dependency/package.json"
  ln -s "$root/external/src" "$root/link/src"
  ln -s "$root/external" "$root/module/app"
  ln -s "$root/external/src/main" "$root/linked-main/app/src/main"
  print -r -- "include ':app'" > "$root/module/settings.gradle"
  cp "$root/module/settings.gradle" "$root/linked-main/settings.gradle"
  printf '%1048577s' ' ' > "$root/oversized/package.json"
  cat "$root/external/package.json" >> "$root/oversized/package.json"
  print -r -- '{"dependencies":{"expo":false,"vite":3}}' > "$root/typed/package.json"
  print -r -- '{"dependencies":{"vue":"3"},"devDependencies":{"expo":"1"},"optionalDependencies":{"@dcloudio/uni-app":"2"}}' > "$root/mixed/package.json"
  print -r -- '{"optionalDependencies":{"webpack-dev-server":"1"}}' > "$root/web/package.json"
  for name in backup inline dependency link module linked-main oversized plugin comments typed; do
    PROJECT="$root/$name"
    if detected="$(find_project_kind)"; then
      fail "错误识别工程 $name 为 $detected"
    fi
  done
  PROJECT="$root/mixed"
  [[ "$(find_project_kind)" == uniapp ]] || fail '混合依赖优先级错误'
  PROJECT="$root/web"
  [[ "$(find_project_kind)" == web ]] || fail '未识别可选依赖'
  PROJECT="$root/android"
  [[ "$(find_project_kind)" == android ]] || fail '未识别原生 Android 插件'
)

# 在临时目录验证各平台的业务分派。
main() {
  setopt ERR_EXIT PIPE_FAIL
  local directory="${${(%):-%x}:A:h:h:h}"
  local worker="$directory/Support/【MacOS】JobsFrontendTools.sh/【MacOS】JobsFrontendTools.sh"
  [[ -f "$worker" ]] || worker="$directory/Support/JobsFrontendTools.sh"
  [[ -f "$worker" && ! -L "$worker" ]] || fail '找不到前端工具工作脚本'
  local root result
  local browser_notice=$'温馨提示\n浏览器中的页面由此终端运行的开发服务提供。使用页面时请保持终端开启，可以最小化窗口。\n关闭终端会停止开发服务。需要结束运行时，请在终端按 Ctrl+C。'
  root="$(mktemp -d "${TMPDIR:-/tmp}/jobs-frontend-tests.XXXXXXXX")"
  trap "/bin/rm -r -- ${(q)root}" EXIT
  export TMPDIR="$root"
  test_support_layout "$worker" "$root/旧版 Resources/Support"
  test_project_detection "$worker" "$root/detection"
  export NPM_CONFIG_REGISTRY='https://fixture.invalid/'
  mkdir -p "$root/RN with 空格/node_modules" "$root/tools" "$root/snapshots" "$root/backend" "$root/site/dist" "$root/site/.next" "$root/restore"
  local rn="$root/RN with 空格"
  printf '%s\n' '{"name":"fixture-rn","dependencies":{"expo":"1","react-native":"1"},"scripts":{"ios":"expo run:ios"}}' > "$rn/package.json"
  touch "$rn/package-lock.json"
  export HOME="$root/home" FIXTURE_CACHE="$root/existing cache" FIXTURE_CALLS="$root/npm-calls"
  cat > "$root/tools/npm" <<'SH'
#!/bin/sh
case "$1" in
  --version) printf '11.0.0\n' ;;
  config) printf '%s\n' "$FIXTURE_CACHE" ;;
  ci|update)
    printf '%s\n' "$1:${npm_config_cache:-default}" >> "$FIXTURE_CALLS"
    if [ -n "${FIXTURE_OTHER_ERROR:-}" ]; then
      printf 'npm error code EACCES\nnpm error path %s/node_modules/foo\n' "$PWD" >&2
      exit 42
    fi
    if [ -z "${npm_config_cache:-}" ]; then
      if [ "$1" = update ]; then
        printf 'npm error code EEXIST\nnpm error path %s/_cacache/tmp/file\nnpm error dest %s/_cacache/content-v2/file\n' "$FIXTURE_CACHE" "$FIXTURE_CACHE" >&2
        if [ -z "${FIXTURE_NPM_EXISTS:-}" ]; then
          printf 'npm error Invalid response body: EACCES: permission denied, rename cache file\n' >&2
        fi
        exit 13
      fi
      printf 'npm error code EACCES\nnpm error path %s/_cacache/index-v5/root-owned\n' "$FIXTURE_CACHE" >&2
      exit 243
    fi
    if [ -n "${FIXTURE_BROKEN_EXPO:-}" ]; then exit 0; fi
    mkdir -p node_modules/expo
    printf '%s\n' '{"name":"expo","bin":{"expo":"cli.js"}}' > node_modules/expo/package.json
    printf '%s\n' 'console.log("expo invoked <" + process.argv.slice(2).join("> <") + ">");' > node_modules/expo/cli.js
    ;;
  run) printf 'VITE_FIXTURE\n' ;;
  *) exit 1 ;;
esac
SH
  printf '%s\n' '#!/bin/sh' 'echo /Applications/Xcode.app/Contents/Developer' > "$root/tools/xcode-select"
  cat > "$root/tools/xcrun" <<'SH'
#!/bin/sh
case "$1/$2" in
  --find/simctl) exit 0 ;;
  --sdk/iphoneos|--sdk/macosx) echo '27.0' ;;
  simctl/list)
    if [ -n "${FIXTURE_REFRESH_MENU:-}" ] && [ ! -e "$FIXTURE_REFRESH_RECEIPT" ]; then
      printf '%s\n' '{"devices":{"com.apple.CoreSimulator.SimRuntime.iOS-27-2":[{"udid":"00000000-0000-4000-8000-000000000002","name":"已移除模拟器","state":"Shutdown","isAvailable":true}]}}'
    else
      printf '%s\n' '{"devices":{"com.apple.CoreSimulator.SimRuntime.iOS-27-2":[{"udid":"00000000-0000-4000-8000-000000000001","name":"苹果测试机","state":"Booted","isAvailable":true}]}}'
    fi
    ;;
  simctl/bootstatus|simctl/boot) exit 0 ;;
  *) exit 1 ;;
esac
SH
  export FIXTURE_MENU_LOG="$root/menu-log" FIXTURE_AVD_STATE="$root/avd-state" FIXTURE_REFRESH_RECEIPT="$root/refreshed"
  cat > "$root/tools/fzf" <<'SH'
#!/bin/sh
[ "$1" != --version ] || { echo '0.70.0'; exit 0; }
prompt=''
for arg in "$@"; do
  case "$arg" in --prompt=*) prompt="${arg#--prompt=}" ;; esac
done
rows="$(cat)"
printf '%s\n%s\n' "$prompt" "$rows" >> "$FIXTURE_MENU_LOG"
if [ -n "${FIXTURE_REFRESH_MENU:-}" ] && [ ! -e "$FIXTURE_REFRESH_RECEIPT" ]; then
  case "$prompt" in
    "$FIXTURE_REFRESH_MENU"*)
      printf '%s\n' "$rows" | /usr/bin/grep -qx '刷新设备' || exit 7
      : > "$FIXTURE_REFRESH_RECEIPT"
      echo '刷新设备'
      exit 0
      ;;
  esac
fi
case "$prompt" in
  *iOS*设备类型*) printf '%s\n' "$rows" | awk '/模拟器/{print; exit}' ;;
  *Android*设备类型*) printf '%s\n' "${FIXTURE_ANDROID_TYPE:-真机}" ;;
  *鸿蒙*设备类型*) printf '%s\n' "${FIXTURE_HARMONY_TYPE:-真机}" ;;
  *Android*模拟器*)
    if [ -n "${FIXTURE_ANDROID_AVD:-}" ]; then printf '%s\n' "${FIXTURE_ANDROID_AVD}"; else printf '%s\n' "$rows" | head -n 1; fi
    ;;
  *) printf '%s\n' "$rows" | head -n 1 ;;
esac
SH
  printf '%s\n' '#!/bin/sh' 'case "$1" in --version) echo 1.17.0 ;; install) echo "pod install fixture" ;; *) exit 1 ;; esac' > "$root/tools/pod"
  chmod +x "$root/tools/"*
  export PATH="$root/tools:$PATH"
  result="$(printf '\n' | "$worker" rn run "$rn" ios 2>&1)"
  [[ "${${(f)result}[2]}" == '运行项目：RN with 空格' ]] || fail '运行项目名称没有置于自述开头'
  local run_log="${result##*运行日志 }"
  [[ "$(/usr/bin/head -n 1 "$run_log")" == '运行项目：RN with 空格' ]] || fail '运行日志首行缺少项目名称'
  [[ "$result" == *'npm 缓存权限错误'* && "$result" == *'expo invoked <run:ios> <--device> <00000000-0000-4000-8000-000000000001>'* ]] || fail "$result"
  [[ "$result" != *温馨提示* ]] || fail 'RN 原生运行误显示浏览器提示'
  [[ "$(<"$FIXTURE_CALLS")" == $'ci:default\n'"ci:$HOME/Library/Caches/JobsFrontendTools/npm" ]] || fail 'npm 应在权限错误后只重试一次'
  result="$(printf '\n' | "$worker" rn run "$rn" ios 2>&1)"
  [[ "$result" == *'expo invoked <run:ios> <--device> <00000000-0000-4000-8000-000000000001>'* && "$result" != *'正在按工程锁文件安装依赖'* ]] || fail "$result"
  [[ "$(/usr/bin/wc -l < "$FIXTURE_CALLS")" -eq 2 ]] || fail '已有健康 Expo 时重复安装了依赖'
  : > "$FIXTURE_MENU_LOG"
  result="$(printf '\n' | FIXTURE_REFRESH_MENU='选择 iOS 模拟器' "$worker" rn run "$rn" ios 2>&1)"
  [[ "$result" == *'expo invoked <run:ios> <--device> <00000000-0000-4000-8000-000000000001>'* ]] || fail "$result"
  [[ "$(<"$FIXTURE_MENU_LOG")" == *已移除模拟器*苹果测试机* ]] || fail 'iOS 刷新未重新读取设备列表'
  /bin/rm -- "$FIXTURE_REFRESH_RECEIPT"
  : > "$FIXTURE_CALLS"
  local exit_code=0
  result="$(printf '\n' | FIXTURE_OTHER_ERROR=1 "$worker" rn pull "$rn" 2>&1)" || exit_code=$?
  [[ "$exit_code" == 42 && "$(<"$FIXTURE_CALLS")" == 'ci:default' ]] || fail "$result"
  : > "$FIXTURE_CALLS"
  result="$(printf '\nYES\n' | "$worker" rn upgrade "$rn" 2>&1)"
  [[ "$result" == *'npm 缓存权限错误'* && "$(<"$FIXTURE_CALLS")" == $'update:default\n'"update:$HOME/Library/Caches/JobsFrontendTools/npm" ]] || fail "$result"
  : > "$FIXTURE_CALLS"
  exit_code=0
  result="$(printf '\nYES\n' | FIXTURE_NPM_EXISTS=1 "$worker" rn upgrade "$rn" 2>&1)" || exit_code=$?
  [[ "$exit_code" == 13 && "$(<"$FIXTURE_CALLS")" == 'update:default' ]] || fail "$result"
  /bin/rm -- "$rn/node_modules/expo/cli.js"
  exit_code=0
  result="$(printf '\n' | FIXTURE_BROKEN_EXPO=1 "$worker" rn run "$rn" ios 2>&1)" || exit_code=$?
  [[ "$exit_code" == 1 && "$result" == *'Expo CLI 不可用'* && "$result" != *'expo invoked'* ]] || fail "$result"

  local uni="$root/uni-app 工程" uni_tools="$root/uni-tools"
  mkdir -p "$uni/node_modules/@jobs-uni" "$uni_tools"
  printf '%s\n' '{"devDependencies":{"@dcloudio/vite-plugin-uni":"1"},"scripts":{"dev":"uni","dev:h5":"uni -p h5","dev:custom":"uni dev --platform=h5 --port 5100","dev:web":"uni -p web","dev:open":"uni -p h5 --open /preview","dev:no-open":"uni -p h5 --no-open","dev:wrapper":"echo hello && uni -p h5","dev:mp-weixin":"uni -p mp-weixin","dev:app":"uni -p app","dev:ssr":"uni -p h5 --ssr","build:h5":"uni build -p h5"}}' > "$uni/package.json"
  touch "$uni/package-lock.json" "$uni/manifest.json" "$uni/pages.json"
  cat > "$uni_tools/npm" <<'SH'
#!/bin/sh
case "$1" in
  --version) echo '12.0.0' ;;
  config) echo "$FIXTURE_CACHE" ;;
  ci)
    printf '%s\n' "$*" >> "$FIXTURE_CALLS"
    if [ -n "${FIXTURE_UNI_INSTALL_ERROR:-}" ]; then exit 42; fi
    if [ -n "${FIXTURE_UNI_BROKEN:-}" ]; then exit 0; fi
    [ "$2" = --include=dev ] || exit 43
    mkdir -p node_modules/.bin
    printf '%s\n' '#!/bin/sh' 'echo "uni working: $*"' > node_modules/.bin/uni
    chmod +x node_modules/.bin/uni
    ;;
  run)
    printf '%s\n' "$*" >> "$FIXTURE_CALLS"
    node_modules/.bin/uni "$2"
    ;;
  *) exit 1 ;;
esac
SH
  chmod +x "$uni_tools/npm"
  : > "$FIXTURE_CALLS"
  exit_code=0
  result="$(printf '\n' | PATH="$uni_tools:$PATH" "$worker" uniapp run "$uni" invalid 2>&1)" || exit_code=$?
  [[ "$exit_code" == 1 && ! -s "$FIXTURE_CALLS" && "$result" != *温馨提示* ]] || fail "$result"
  result="$(printf '\n' | PATH="$uni_tools:$PATH" "$worker" uniapp run "$uni" dev:h5 2>&1)"
  [[ "$result" == *"$browser_notice"*'正在按工程清单安装依赖'*'uni working: dev:h5'* && "$(<"$FIXTURE_CALLS")" == $'ci --include=dev\nrun dev:h5 -- --open' ]] || fail "$result"
  local target
  for target in dev dev:custom dev:web; do
    : > "$FIXTURE_CALLS"
    result="$(printf '\n' | PATH="$uni_tools:$PATH" "$worker" uniapp run "$uni" "$target" 2>&1)"
    [[ "$result" == *"$browser_notice"*"uni working: $target"* && "$(<"$FIXTURE_CALLS")" == "run $target -- --open" ]] || fail "$result"
  done
  for target in dev:open dev:no-open; do
    : > "$FIXTURE_CALLS"
    result="$(printf '\n' | PATH="$uni_tools:$PATH" "$worker" uniapp run "$uni" "$target" 2>&1)"
    [[ "$result" == *"$browser_notice"*"uni working: $target"* && "$(<"$FIXTURE_CALLS")" == "run $target" ]] || fail "$result"
  done
  for target in dev:wrapper dev:mp-weixin dev:app dev:ssr; do
    : > "$FIXTURE_CALLS"
    result="$(printf '\n' | PATH="$uni_tools:$PATH" "$worker" uniapp run "$uni" "$target" 2>&1)"
    [[ "$result" != *温馨提示* && "$(<"$FIXTURE_CALLS")" == "run $target" ]] || fail "$result"
  done
  : > "$FIXTURE_CALLS"
  result="$(printf '\n' | PATH="$uni_tools:$PATH" "$worker" uniapp build "$uni" build:h5 2>&1)"
  [[ "$result" != *温馨提示* && "$(<"$FIXTURE_CALLS")" == 'run build:h5' ]] || fail "$result"
  printf '%s\n' '#!/bin/sh' 'exit 2' > "$uni/node_modules/.bin/uni"
  : > "$FIXTURE_CALLS"
  exit_code=0
  result="$(printf '\n' | PATH="$uni_tools:$PATH" FIXTURE_UNI_BROKEN=1 "$worker" uniapp build "$uni" build:h5 2>&1)" || exit_code=$?
  [[ "$exit_code" == 1 && "$result" == *'CLI 仍不可用'* && "$(<"$FIXTURE_CALLS")" == 'ci --include=dev' ]] || fail "$result"
  : > "$FIXTURE_CALLS"
  result="$(printf '\n' | PATH="$uni_tools:$PATH" FIXTURE_UNI_INSTALL_ERROR=1 "$worker" uniapp build "$uni" build:h5 2>&1)" || exit_code=$?
  [[ "$exit_code" == 42 && "$(<"$FIXTURE_CALLS")" == 'ci --include=dev' ]] || fail "$result"

  local android="$root/android" sdk="$root/sdk"
  export FIXTURE_GRADLE_REFRESH_CALLS="$root/gradle-refresh-calls"
  mkdir -p "$android/app/src/main" "$android/gradle/wrapper" "$sdk/platform-tools" "$sdk/build-tools/1" "$sdk/emulator" "$root/jdk/bin"
  touch "$android/settings.gradle" "$android/app/src/main/AndroidManifest.xml" "$android/gradle/wrapper/gradle-wrapper.properties" "$android/gradle/wrapper/gradle-wrapper.jar"
  cat > "$android/gradlew" <<'SH'
#!/bin/sh
case "$1" in
  --version) echo 'Gradle fixture' ;;
  --console=plain)
    echo 'app:installDebug - Install the debug APK'
    echo 'dependencies - Root dependencies'
    echo 'app:dependencies - App dependencies'
    ;;
  :app:dependencies|:dependencies)
    printf '%s\n' "$@" >> "$FIXTURE_GRADLE_REFRESH_CALLS"
    case "${FIXTURE_GRADLE_REFRESH_RESULT:-}" in
      tls) echo 'Remote host terminated the handshake' >&2; exit 42 ;;
      report) echo '\--- example:dependency:1.0 FAILED' ;;
      *) echo 'Gradle dependency report fixture' ;;
    esac
    ;;
  app:assembleDebug)
    mkdir -p app/build/outputs/apk/debug
    printf 'APK fixture\n' > app/build/outputs/apk/debug/app-debug.apk
    ;;
  *) exit 1 ;;
esac
SH
  cat > "$sdk/platform-tools/adb" <<'SH'
#!/bin/sh
case "$1" in
  version) echo 'Android Debug Bridge fixture' ;;
  devices)
    printf 'List of devices attached\nfixture-01 device model:fixture\nemulator-5554 device model:unrelated\n'
    if [ -s "$FIXTURE_AVD_STATE" ]; then printf 'emulator-5556 device model:selected\n'; fi
    ;;
  -s)
    target="$2"
    shift 2
    case "$1/$2" in
      emu/avd)
        if [ "$target" = emulator-5554 ]; then echo Running_Other; else cat "$FIXTURE_AVD_STATE"; fi
        echo OK
        exit 0
        ;;
      shell/getprop)
        if [ "$3" = sys.boot_completed ]; then echo 1; else echo 0; fi
        exit 0
        ;;
    esac
    printf 'target=%s %s\n' "$target" "$*"
    case "$1/$2" in
      install/*) ;;
      shell/cmd)
        if [ "${FIXTURE_LAUNCH_MODE:-}" = missing ]; then
          printf 'No activity found\n'
        else
          printf '%s\n' 'priority=0 preferredOrder=0' 'com.jobs.fixture/.Launcher$Alias'
        fi
        ;;
      shell/am)
        for argument in "$@"; do last_argument="$argument"; done
        [ "$last_argument" = "'com.jobs.fixture/.Launcher\$Alias'" ] || exit 77
        if [ "${FIXTURE_LAUNCH_MODE:-}" = timeout ]; then
          printf 'Status: timeout\n'
        else
          printf 'Status: ok\n'
        fi
        ;;
      *) exit 1 ;;
    esac
    ;;
  *) exit 1 ;;
esac
SH
  cat > "$sdk/emulator/emulator" <<'SH'
#!/bin/sh
case "$1" in
  -list-avds)
    if [ -n "${FIXTURE_REFRESH_MENU:-}" ] && [ ! -e "$FIXTURE_REFRESH_RECEIPT" ]; then
      printf 'Removed_AVD\n'
    else
      printf 'Running_Other\nStopped_Target\n'
    fi
    ;;
  -avd) printf '%s\n' "$2" > "$FIXTURE_AVD_STATE" ;;
  *) exit 1 ;;
esac
SH
  printf '%s\n' '#!/bin/sh' "printf \"package: name='com.jobs.fixture'\\n\"" > "$sdk/build-tools/1/aapt"
  printf '%s\n' '#!/bin/sh' 'echo fixture-jdk' > "$root/jdk/bin/java"
  chmod +x "$sdk/platform-tools/adb" "$sdk/build-tools/1/aapt" "$sdk/emulator/emulator" "$root/jdk/bin/java"
  test_rn_setup
  local answer
  for answer in $'\nYES\n' $'\n \n' $'\n'; do
    exit_code=0
    result="$(printf %s "$answer" | ANDROID_HOME="$sdk" JAVA_HOME="$root/jdk" "$worker" android upgrade "$android" 2>&1)" || exit_code=$?
    [[ "$exit_code" == 130 && "$result" == *'已取消刷新依赖解析'* && ! -e "$FIXTURE_GRADLE_REFRESH_CALLS" ]] || fail "$result"
  done
  result="$(printf '\n\n' | ANDROID_HOME="$sdk" JAVA_HOME="$root/jdk" "$worker" android upgrade "$android" 2>&1)"
  [[ "$result" == *'正在读取工程 Gradle 任务'*'直接按回车刷新依赖解析'*'正在刷新依赖解析'*'Gradle dependency report fixture'*'刷新依赖解析完成'* ]] || fail "$result"
  [[ "$(<"$FIXTURE_GRADLE_REFRESH_CALLS")" == $':app:dependencies\n:dependencies\n--refresh-dependencies\n--console=plain' ]] || fail '刷新依赖解析参数错误'
  exit_code=0
  result="$(printf '\n\n' | ANDROID_HOME="$sdk" JAVA_HOME="$root/jdk" FIXTURE_GRADLE_REFRESH_RESULT=tls "$worker" android upgrade "$android" 2>&1)" || exit_code=$?
  [[ "$exit_code" == 42 && "$result" == *'Remote host terminated the handshake'*'Gradle 访问依赖仓库时发生连接错误'*'刷新依赖解析失败，退出码 42'* ]] || fail "$result"
  exit_code=0
  result="$(printf '\n\n' | ANDROID_HOME="$sdk" JAVA_HOME="$root/jdk" FIXTURE_GRADLE_REFRESH_RESULT=report "$worker" android upgrade "$android" 2>&1)" || exit_code=$?
  [[ "$exit_code" == 1 && "$result" == *'Gradle 依赖报告包含无法解析的项目'*'刷新依赖解析失败，退出码 1'* ]] || fail "$result"

  result="$(printf '\n' | ANDROID_HOME="$sdk" JAVA_HOME="$root/jdk" "$worker" android run "$android" app:installDebug 2>&1)"
  [[ "$result" == *'target=fixture-01 install'* && "$result" == *'target=fixture-01 shell am start -W'* && "$result" == *'Status: ok'* ]] || fail "$result"
  result="$(printf '\n' | ANDROID_HOME="$sdk" JAVA_HOME="$root/jdk" FIXTURE_ANDROID_TYPE=模拟器 FIXTURE_ANDROID_AVD=Stopped_Target FIXTURE_REFRESH_MENU='选择 Android 模拟器' "$worker" android run "$android" app:installDebug 2>&1)"
  [[ "$result" == *'正在启动 Android 模拟器 Stopped_Target'* && "$result" == *'target=emulator-5556 install'* && "$result" != *'target=emulator-5554 install'* ]] || fail "$result"
  [[ "$(<"$FIXTURE_MENU_LOG")" == *$'Removed_AVD\n刷新设备\n新建模拟器…'*$'Running_Other\nStopped_Target\n刷新设备\n新建模拟器…'* ]] || fail 'Android 模拟器未刷新或入口排序错误'
  /bin/rm -- "$FIXTURE_REFRESH_RECEIPT"
  result="$(printf '\n' | ANDROID_HOME="$sdk" JAVA_HOME="$root/jdk" FIXTURE_ANDROID_TYPE=模拟器 FIXTURE_ANDROID_AVD=Stopped_Target "$worker" rn run "$rn" android 2>&1)"
  [[ "$result" == *'expo invoked <run:android> <--device> <emulator-5556>'* && "$result" != *'正在启动 Android 模拟器'* ]] || fail "$result"
  exit_code=0
  result="$(printf '\n' | ANDROID_HOME="$sdk" JAVA_HOME="$root/jdk" FIXTURE_LAUNCH_MODE=timeout "$worker" android run "$android" app:installDebug 2>&1)" || exit_code=$?
  [[ "$exit_code" == 1 && "$result" == *'Activity Manager 启动失败或未确认启动'* ]] || fail "$result"
  exit_code=0
  result="$(printf '\n' | ANDROID_HOME="$sdk" JAVA_HOME="$root/jdk" FIXTURE_LAUNCH_MODE=missing "$worker" android run "$android" app:installDebug 2>&1)" || exit_code=$?
  [[ "$exit_code" == 1 && "$result" == *'找不到 com.jobs.fixture 的桌面启动入口'* && "$result" != *'shell am start'* ]] || fail "$result"

  local harmony="$root/harmony" clt="$root/DevEco CLT"
  mkdir -p "$harmony" "$clt/ohpm/bin" "$clt/hvigor/bin"
  printf '{}\n' > "$harmony/oh-package.json5"
  printf '{}\n' > "$harmony/build-profile.json5"
  printf '%s\n' '#!/bin/sh' 'echo "OHPM $*"' > "$clt/ohpm/bin/ohpm"
  chmod +x "$clt/ohpm/bin/ohpm"
  result="$(printf '\n' | JOBS_HARMONY_CLT_HOME="$clt" "$worker" harmony pull "$harmony" 2>&1)"
  [[ "$result" == *'OHPM install --all'* ]] || fail "$result"
  exit_code=0
  result="$(printf '\n' | JOBS_HARMONY_CLT_HOME="$clt" "$worker" harmony configure "$harmony" 2>&1)" || exit_code=$?
  [[ "$exit_code" == 1 && "$result" == *'libsdl.org/harmonyos-devtools/'* && "$result" != *'OHPM install'* ]] || fail "$result"
  printf '%s\n' '#!/bin/sh' 'echo "Hvigor $*"' > "$clt/hvigor/bin/hvigorw"
  chmod +x "$clt/hvigor/bin/hvigorw"
  result="$(printf '\n' | JOBS_HARMONY_CLT_HOME="$clt" "$worker" harmony configure "$harmony" 2>&1)"
  [[ "$result" == *'Hvigor --version'* && "$result" == *'OHPM install --all'* ]] || fail "$result"
  mkdir -p "$harmony/AppScope" "$harmony/entry/src/main" "$harmony/entry/build/outputs/hap"
  printf '%s\n' '{bundleName:"com.jobs.fixture"}' > "$harmony/AppScope/app.json5"
  printf '%s\n' '{' '  name:"entry",' '  mainElement:"EntryAbility"' '}' > "$harmony/entry/src/main/module.json5"
  : > "$harmony/entry/build/outputs/hap/demo.hap"
  cat > "$root/tools/hdc" <<'SH'
#!/bin/sh
case "$1" in
  list)
    if [ -e "$FIXTURE_REFRESH_RECEIPT" ]; then echo 'fresh-phone'; else echo 'old-phone'; fi
    if [ "${FIXTURE_HARMONY_BOOT:-}" != restart ] || [ -e "$FIXTURE_HARMONY_CONNECTED" ]; then
      echo '127.0.0.1:9000'
    fi
    ;;
  tconn)
    [ "$2" = '127.0.0.1:9000' ] || exit 1
    : > "$FIXTURE_HARMONY_CONNECTED"
    ;;
  -t)
    case "$3/$4" in
      install/-r)
        printf 'HDC target=%s action=%s HAP=%s\n' "$2" "$3" "$5"
        if [ -n "${FIXTURE_HARMONY_INSTALL_ERROR:-}" ]; then printf 'install failed\n'; else printf 'install bundle successfully.\n'; fi
        ;;
      shell/param) printf '模拟测试机 \n' ;;
      shell/aa)
        printf 'HDC target=%s launch=%s\n' "$2" "$*"
        printf 'start ability successfully.\n'
        ;;
      *) exit 1 ;;
    esac
    ;;
  *) exit 1 ;;
esac
SH
  chmod +x "$root/tools/hdc"
  result="$(printf '\n' | JOBS_HARMONY_CLT_HOME="$clt" FIXTURE_REFRESH_MENU='选择鸿蒙真机' "$worker" harmony run "$harmony" 2>&1)"
  [[ "$result" == *'HDC target=fresh-phone action=install'* ]] || fail "$result"
  [[ "$(<"$FIXTURE_MENU_LOG")" == *$'old-phone\n刷新设备'*$'fresh-phone\n刷新设备'* ]] || fail '鸿蒙真机列表未刷新'
  /bin/rm -- "$FIXTURE_REFRESH_RECEIPT"

  mkdir -p "$harmony/Scripts/Tools" "$harmony/Tools"
  printf '%s\n' 'printf "脚本路径：Scripts/build.zsh\n"' > "$harmony/Scripts/build.zsh"
  printf '%s\n' 'printf "脚本路径：Scripts/Tools/build.zsh\n"' > "$harmony/Scripts/Tools/build.zsh"
  printf '%s\n' 'printf "脚本路径：Tools/build.zsh\n"' > "$harmony/Tools/build.zsh"
  local harmony_build_path
  for harmony_build_path in Scripts/build.zsh Scripts/Tools/build.zsh Tools/build.zsh; do
    result="$(printf '\n' | JOBS_HARMONY_CLT_HOME="$clt" JAVA_HOME="$root/jdk" "$worker" harmony run "$harmony" 2>&1)"
    [[ "$result" == *"脚本路径：$harmony_build_path"* ]] || fail "$result"
    /bin/rm -- "$harmony/$harmony_build_path"
  done

  export FIXTURE_HARMONY_STARTED="$root/harmony-started" FIXTURE_HARMONY_CLOSED="$root/harmony-closed"
  export FIXTURE_HARMONY_RESTART_PROBED="$root/harmony-restart-probed" FIXTURE_HARMONY_CONNECTED="$root/harmony-connected"
  cat > "$root/tools/Emulator" <<'SH'
#!/bin/sh
case "$1" in
  -help) printf '%s\n' '-list -start' ;;
  -list)
    running=false
    if [ -e "$FIXTURE_HARMONY_STARTED" ]; then
      case "${FIXTURE_HARMONY_BOOT:-}" in
        restart)
          if [ -e "$FIXTURE_HARMONY_RESTART_PROBED" ]; then
            running=true
          else
            : > "$FIXTURE_HARMONY_RESTART_PROBED"
          fi
          ;;
        no-restart|fail) ;;
        *) running=true ;;
      esac
    fi
    printf '[{"name":"模拟测试机","instancePath":"/fixture/device","uuid":"00000000-0000-4000-8000-000000000001","deviceType":"phone","os.osVersion":"HarmonyOS 6.1.1(24)","isRunning":%s,"hw.hdc.port":"9000"}]\n' "$running"
    ;;
  -start)
    : > "$FIXTURE_HARMONY_STARTED"
    case "${FIXTURE_HARMONY_BOOT:-}" in
      restart|no-restart) exit 137 ;;
      fail) exit 23 ;;
    esac
    sleep 12
    : > "$FIXTURE_HARMONY_CLOSED"
    ;;
  *) exit 1 ;;
esac
SH
  chmod +x "$root/tools/Emulator"
  /bin/rm -- "$harmony/entry/build/outputs/hap/demo.hap"
  mkdir -p "$harmony/entry/build/default/outputs/default"
  : > "$harmony/entry/build/default/outputs/default/demo-unsigned.hap"
  result="$(printf '\n' | JOBS_HARMONY_CLT_HOME="$clt" HARMONY_EMULATOR_BIN="$root/tools/Emulator" FIXTURE_HARMONY_TYPE=模拟器 "$worker" harmony run "$harmony" 2>&1)"
  [[ -e "$FIXTURE_HARMONY_STARTED" && ! -e "$FIXTURE_HARMONY_CLOSED" ]] || fail '鸿蒙模拟器须在启动进程退出前继续安装'
  [[ "$result" == *'HDC target=127.0.0.1:9000 action=install'*demo-unsigned.hap*'start ability successfully'* && "$result" == *'-m entry -a EntryAbility'* ]] || fail "$result"
  exit_code=0
  result="$(printf '\n' | JOBS_HARMONY_CLT_HOME="$clt" "$worker" harmony run "$harmony" 2>&1)" || exit_code=$?
  [[ "$exit_code" == 1 && "$result" == *'真机调试需要签名 HAP'* && "$result" != *'action=install'* ]] || fail "$result"
  exit_code=0
  result="$(printf '\n' | JOBS_HARMONY_CLT_HOME="$clt" HARMONY_EMULATOR_BIN="$root/tools/Emulator" FIXTURE_HARMONY_TYPE=模拟器 FIXTURE_HARMONY_INSTALL_ERROR=1 "$worker" harmony run "$harmony" 2>&1)" || exit_code=$?
  [[ "$exit_code" == 1 && "$result" == *'HDC 未成功安装 HAP'* && "$result" != *'start ability successfully'* ]] || fail "$result"
  /bin/rm -- "$FIXTURE_HARMONY_STARTED"
  result="$(printf '\n' | JOBS_HARMONY_CLT_HOME="$clt" HARMONY_EMULATOR_BIN="$root/tools/Emulator" FIXTURE_HARMONY_TYPE=模拟器 FIXTURE_HARMONY_BOOT=restart "$worker" harmony run "$harmony" 2>&1)"
  [[ "$result" == *'启动进程退出（137）'*'所选实例运行'*'HDC target=127.0.0.1:9000 action=install'*'start ability successfully'* ]] || fail "$result"
  /bin/rm -- "$FIXTURE_HARMONY_STARTED"
  exit_code=0
  result="$(printf '\n' | JOBS_HARMONY_CLT_HOME="$clt" HARMONY_EMULATOR_BIN="$root/tools/Emulator" FIXTURE_HARMONY_TYPE=模拟器 FIXTURE_HARMONY_BOOT=no-restart "$worker" harmony run "$harmony" 2>&1)" || exit_code=$?
  [[ "$exit_code" == 137 && "$result" == *'所选实例未通过 HDC 就绪检查'* && "$result" != *'action=install'* ]] || fail "$result"
  /bin/rm -- "$FIXTURE_HARMONY_STARTED"
  exit_code=0
  result="$(printf '\n' | JOBS_HARMONY_CLT_HOME="$clt" HARMONY_EMULATOR_BIN="$root/tools/Emulator" FIXTURE_HARMONY_TYPE=模拟器 FIXTURE_HARMONY_BOOT=fail "$worker" harmony run "$harmony" 2>&1)" || exit_code=$?
  [[ "$exit_code" == 23 && "$result" == *'鸿蒙模拟器启动失败（退出码 23）'* && "$result" != *'action=install'* ]] || fail "$result"

  printf '%s\n' '{"name":"fixture-api","scripts":{"start":"node api.js"}}' > "$root/backend/package.json"
  if printf '\n' | "$worker" web doctor "$root/backend" >/dev/null 2>&1; then fail '误识别了纯后端'; fi
  printf '%s\n' '{"name":"fixture-web","devDependencies":{"vite":"1"},"scripts":{"dev":"vite --open","build":"echo VITE_FIXTURE"}}' > "$root/site/package.json"
  printf '%s\n' '{"lockfileVersion":3}' > "$root/site/package-lock.json"
  mkdir "$root/site/node_modules"
  result="$(printf '\n' | JOBS_CONTEXT_MENU_TITLE='从终端运行项目' "$worker" web run "$root/site" 2>&1)"
  [[ "$result" == *"$browser_notice"*VITE_FIXTURE* ]] || fail "$result"
  run_log="${result##*运行日志 }"
  [[ "$(<"$run_log")" == *"$browser_notice"*$'\n开始 npm'* ]] || fail '运行日志未在启动前记录温馨提示'
  result="$(printf '\n' | "$worker" web build "$root/site" build 2>&1)"
  [[ "$result" == *VITE_FIXTURE* && "$result" != *温馨提示* ]] || fail "$result"
  mkdir "$root/static-site" "$root/hbuilder-project"
  touch "$root/static-site/index.html" "$root/hbuilder-project/manifest.json" "$root/hbuilder-project/pages.json"
  printf '%s\n' '#!/bin/sh' 'printf "open fixture: %s\n" "$*"' > "$root/tools/open"
  chmod +x "$root/tools/open"
  result="$(printf '\n' | "$worker" web run "$root/static-site" 2>&1)"
  [[ "$result" == *'open fixture:'*'/static-site/index.html'* && "$result" != *温馨提示* ]] || fail "$result"
  result="$(printf '\n' | "$worker" uniapp run "$root/hbuilder-project" 2>&1)"
  [[ "$result" == *'open fixture: -a HBuilderX'* && "$result" != *温馨提示* ]] || fail "$result"
  cp "$root/site/package.json" "$root/restore/package.json"
  printf '\n' | "$worker" web export "$root/site" '' "$root/snapshots" >/dev/null 2>&1
  local -a outputs=( "$root/snapshots/"* )
  local snapshot="${outputs[1]}"
  printf '\nYES\n' | "$worker" web import "$root/restore" '' "$snapshot" >/dev/null 2>&1
  cmp "$root/site/package-lock.json" "$root/restore/package-lock.json"
  printf '\ncorruption\n' >> "$snapshot/files/package-lock.json"
  if printf '\nYES\n' | "$worker" web import "$root/restore" '' "$snapshot" >/dev/null 2>&1; then fail '接受了损坏的快照'; fi
  cmp "$root/site/package-lock.json" "$root/restore/package-lock.json"

  git -C "$root/site" init -q
  print kept > "$root/site/.next/tracked.txt"
  git -C "$root/site" add -f .next/tracked.txt
  mkdir "$root/target-with-source"
  ln -s "$root/target-with-source" "$root/site/.vite"
  if printf '\nno\n' | "$worker" web clean "$root/site" >/dev/null 2>&1; then fail '取消清理应返回取消状态'; fi
  [[ -d "$root/site/dist" ]] || fail '取消后 dist 应保留'
  printf '\nYES\n' | "$worker" web clean "$root/site" >/dev/null 2>&1
  [[ ! -e "$root/site/dist" && -f "$root/site/.next/tracked.txt" && -L "$root/site/.vite" && -d "$root/target-with-source" ]] || fail '清理范围错误'
  print -r -- 'macOS 大前端命令、快照和清理夹具通过。'
}

main "$@"
