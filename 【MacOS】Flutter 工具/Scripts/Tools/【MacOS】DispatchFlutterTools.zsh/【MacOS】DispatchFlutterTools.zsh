#!/bin/zsh
# Finder 固定动作分发；静态清理与相对引用修复无需 SDK，其余 SDK 操作使用项目 FVM。
# 校验固定动作并交给原业务入口，取消和退出码由该入口保持。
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

tools_intro_color() {
  [[ -t 1 && -n "${TERM:-}" && "$TERM" != dumb && -z "${NO_COLOR+x}" && "${PLAIN_OUTPUT:-0}" != 1 &&
     "${IS_SOURCETREE_RUNTIME:-0}" != 1 && -z "${(k)parameters[(I)SOURCETREE*]}" && -z "${(k)parameters[(I)SOURCE_TREE*]}" ]]
}

# 没有独立自述的工具在转交前消费当前 Finder 菜单标题。
show_context_menu_title() {
  local title="${JOBS_CONTEXT_MENU_TITLE:-}"
  unset JOBS_CONTEXT_MENU_TITLE
  [[ -n "$title" ]] || return 0
  if tools_intro_color; then
    /usr/bin/printf '\033[1;32m%s\033[0m\n' "$title"
  else
    print -r -- "$title"
  fi
}

# 直接交给 Dart 的动作在此说明范围，后续写入仍由各工具单独确认。
tools_confirm_action() {
  local details="$1" green="" red="" reset="" answer=""
  show_context_menu_title
  if tools_intro_color; then
    green=$'\033[0;32m'
    red=$'\033[1;31m'
    reset=$'\033[0m'
  fi
  print -r -- "${green}$details${reset}"
  [[ -t 0 ]] || return 130
  while true; do
    printf '%s按回车继续，Ctrl+C 取消。%s' "$red" "$reset"
    IFS= read -r answer || return 130
    [[ -z "$answer" ]] && return 0
  done
}

dispatch_dependency_upgrade() {
  local group="$1" flutter="" dart="" root="" candidate=""
  local -a ohpm_candidates=()
  [[ ! -L "$TOOLS_SELECTION" && ! -L "$TOOLS_PROJECT/pubspec.yaml" ]] || {
    print -u2 '请选择实际 Flutter 项目文件夹及普通 pubspec.yaml。'
    return 1
  }
  source "$(jobs_layout_file "$TOOLS_DIR/ProjectEnvironment.zsh")" || return $?
  PE_PROJECT="$TOOLS_PROJECT"
  pe_read_environment || return $?
  if [[ -e .fvmrc || -L .fvmrc || -e .fvm/fvm_config.json || -L .fvm/fvm_config.json ||
        -e .fvm/flutter_sdk || -L .fvm/flutter_sdk ]]; then
    flutter="$TOOLS_PROJECT/.fvm/flutter_sdk/bin/flutter"
  elif [[ -n "$PE_CONFIG_FLUTTER" ]]; then
    flutter="$PE_CONFIG_FLUTTER"
  else
    flutter="$(whence -p flutter)"
  fi
  if [[ -n "$flutter" && -f "$flutter" && -x "$flutter" ]]; then
    flutter="${flutter:A}"
    dart="${flutter:h}/cache/dart-sdk/bin/dart"
  fi
  [[ -n "$dart" && -f "$dart" && -x "$dart" ]] || {
    print -u2 '依赖升级需要可用的项目 Flutter 和已就绪的 Dart，请先通过安装/切换 Flutter SDK 或一键配置准备。'
    return 1
  }
  if [[ "$group" == all || "$group" == android ]]; then
    if [[ -e .java-version || -L .java-version ]]; then
      source "$(jobs_layout_file "$TOOLS_DIR/ManageProjectJava.zsh")" || return $?
      if pj_bind_project_java "$TOOLS_PROJECT" sdk-only; then
        export JOBS_FLUTTER_UPGRADE_JAVA_HOME="$JAVA_HOME"
      else
        # 由 Android 组单独报告 Java 不可用，避免阻断其它依赖组。
        export JOBS_FLUTTER_UPGRADE_JAVA_ERROR='无法解析项目 .java-version，请先配置该项目的 JDK。'
      fi
    elif [[ -n "$PE_CONFIG_JAVA" ]]; then
      export JOBS_FLUTTER_UPGRADE_JAVA_HOME="$PE_CONFIG_JAVA"
    fi
  fi
  if [[ ( "$group" == all || "$group" == harmony ) && -d ohos &&
        -z "${JOBS_FLUTTER_UPGRADE_OHPM:-}" ]] && ! whence -p ohpm >/dev/null; then
    local requested="${DEVECO_STUDIO_HOME:-${TOOL_HOME:-}}"
    local -a roots=(/Applications/DevEco*.app/Contents(N/) "$HOME"/Applications/DevEco*.app/Contents(N/)
                    "$HOME/Library/Application Support/JobsHarmonySimulator"/clt-*(N/))
    [[ -z "$requested" ]] || roots=("$requested" "$requested/Contents")
    for root in "${roots[@]}"; do
      for candidate in "$root/ohpm/bin/ohpm" "$root/tools/ohpm/bin/ohpm"; do
        [[ -f "$candidate" && -x "$candidate" ]] || continue
        candidate="${candidate:A}"
        (( ${ohpm_candidates[(Ie)$candidate]} )) || ohpm_candidates+=("$candidate")
      done
    done
    (( ${#ohpm_candidates} != 1 )) || export JOBS_FLUTTER_UPGRADE_OHPM="${ohpm_candidates[1]}"
  fi
  local worker="$TOOLS_DIR/DependencyUpgrade/FlutterDependencyUpgrade.dart"
  [[ -f "$worker" && ! -L "$worker" ]] || {
    print -u2 'App 缺少依赖升级工具资源，请重新安装。'
    return 1
  }
  tools_confirm_action '检查项目依赖并列出升级计划。输入大写 YES 后才执行，可能修改工程和锁文件。' || return $?
  exec "$dart" "$worker" "$TOOLS_PROJECT" "$group" "$flutter"
}

# 只运行已有原生 Dart 的版本探针。Flutter shim 可能在体检确认前下载组件。
doctor_dart_runner() {
  local found="$(whence -p dart 2>/dev/null)" item native
  local -a candidates=()
  [[ -z "${JOBS_HARMONY_TOOLCHAIN_RECORD:-}" || -z "${TOOLS_RECORDED_DART:-}" ]] || candidates+=("$TOOLS_RECORDED_DART")
  candidates+=("$TOOLS_PROJECT/.fvm/flutter_sdk/bin/cache/dart-sdk/bin/dart")
  if [[ -n "$found" ]]; then
    candidates+=("${found:A:h}/cache/dart-sdk/bin/dart" "$found")
  fi
  local cache
  for cache in "${FVM_CACHE_PATH:-$HOME/fvm}" "$HOME/fvm" "$HOME/Library/Caches/JobsFlutter/fvm/harmony"; do
    [[ "$cache" == /* && -d "$cache/versions" ]] || continue
    candidates+=("$cache"/versions/*/bin/cache/dart-sdk/bin/dart(N))
  done
  for item in "${candidates[@]}"; do
    [[ -x "$item" && -f "$item" ]] || continue
    native="${item:A}"
    [[ "$(/usr/bin/file -b "$native")" == *Mach-O* ]] || continue
    "$native" --version </dev/null >/dev/null 2>&1 || continue
    print -r -- "$native"
    return 0
  done
  return 1
}

dispatch_doctor() {
  local runner="" answer="" scratch=""
  show_context_menu_title
  runner="$(doctor_dart_runner)" || {
    case "$TOOLS_ACTION" in
      windows-doctor|linux-doctor)
        print -u2 -- "当前 macOS 宿主无法运行 ${TOOLS_ACTION%-doctor} 目标的本地构建体检，请在对应系统上运行。"
        return 1 ;;
    esac
    local green='' red='' reset=''
    if tools_intro_color; then
      green=$'\033[1;32m'
      red=$'\033[1;31m'
      reset=$'\033[0m'
    fi
    print -r -- "${green}缺少 Dart，将按需准备 Homebrew、Git、FVM 和稳定版 Flutter，再体检项目：$TOOLS_PROJECT。修复前另行确认。${reset}"
    while true; do
      printf '%s按回车继续，Ctrl+C 取消。%s' "$red" "$reset"
      IFS= read -r answer || return 130
      [[ -z "$answer" ]] && break
    done
    scratch="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/JobsFlutterDoctor.XXXXXX")" || return 1
    /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/ManageFlutterVersion.zsh")" --doctor-runtime "$scratch" || return $?
    runner="$(<"$scratch/dart.path")" || return 1
    [[ "$runner" == /* && -x "$runner" && -f "$runner" ]] || return 1
    export JOBS_FLUTTER_DOCTOR_CONFIRMED=1
  }
  exec "$runner" "$TOOLS_DIR/FlutterProjectTools.dart" "$TOOLS_ACTION" "$TOOLS_PROJECT"
}

dispatch_flutter_tools() {
  setopt NO_NOMATCH PIPE_FAIL
  TOOLS_DIR="$(jobs_layout_directory "$ZSH_ARGZERO")"
  [[ $# == 2 && "$2" == /* && ( -d "$2" || ( "$1" == run && -f "$2" && ! -L "$2" ) ) ]] || { print -u2 '用法：DispatchFlutterTools.zsh <动作> <Flutter项目绝对路径>'; exit 2; }
  TOOLS_ACTION="$1"
  TOOLS_SELECTION="${2:a}"
  TOOLS_PROJECT="$TOOLS_SELECTION"
  if [[ "$TOOLS_ACTION" == run && -f "$TOOLS_SELECTION" ]]; then
    TOOLS_PROJECT="$(/usr/bin/osascript -l JavaScript "$(jobs_layout_file "$TOOLS_DIR/FlutterRunner.jxa")" run-project "$TOOLS_SELECTION")" || exit $?
  fi
  case "$TOOLS_ACTION" in
    upgrade-dependencies|upgrade-pub|upgrade-android|upgrade-ios|upgrade-macos|upgrade-harmony|upgrade-web|upgrade-linux|upgrade-windows|upgrade-native)
      [[ -f "$TOOLS_PROJECT/pubspec.yaml" ]] || { print -u2 '请选择 Flutter 项目根目录。'; exit 1; }
      export PATH="$PATH:$HOME/.pub-cache/bin:$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin"
      cd -- "$TOOLS_PROJECT" || exit 1
      local group="${TOOLS_ACTION#upgrade-}"
      [[ "$group" != dependencies ]] || group=all
      dispatch_dependency_upgrade "$group"
      return $? ;;
  esac
  [[ -f "$TOOLS_PROJECT/pubspec.yaml" && ( "$TOOLS_ACTION" == clean-build-artifacts || "$TOOLS_ACTION" == import-dependencies || "$TOOLS_ACTION" == import-private-dependencies || "$TOOLS_ACTION" == import-all-dependencies || "$TOOLS_ACTION" == export-all-dependencies || -d "$TOOLS_PROJECT/lib" ) ]] || { print -u2 '请选择 Flutter 项目根目录。'; exit 1; }
  export PATH="$PATH:$HOME/.pub-cache/bin:$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin"
  cd -- "$TOOLS_PROJECT" || exit 1
  # 迁移内核只读写本地文件，先于工程 FVM 门禁解析已有原生 Dart。
  case "$TOOLS_ACTION" in
    export-all-dependencies|import-all-dependencies)
      exec /bin/zsh "$TOOLS_DIR/【MacOS】一键迁移Flutter依赖.zsh/【MacOS】一键迁移Flutter依赖.zsh" --project "$TOOLS_PROJECT" --mode "${TOOLS_ACTION%%-*}" ;;
  esac
  # 静态产物清理不调用 SDK；先限定为 Flutter 根目录，避免绕过统一菜单清理原生项目。
  if [[ "$TOOLS_ACTION" == clean-build-artifacts ]]; then
    [[ ! -L "$2" ]] || { print -u2 '目标必须是实际 Flutter 项目文件夹，不能是符号链接。'; exit 1; }
    TOOLS_PROJECT_KIND="$(/bin/zsh "$(jobs_layout_file "$TOOLS_DIR/CleanBuildArtifacts.zsh")" "$TOOLS_PROJECT" --detect)" || exit $?
    [[ "$TOOLS_PROJECT_KIND" == Flutter ]] || { print -u2 '请选择合法 Flutter 项目根目录；原生项目清理请使用对应工程菜单。'; exit 1; }
    exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/CleanBuildArtifacts.zsh")" "$TOOLS_PROJECT"
  fi
  if [[ "$TOOLS_ACTION" == repair-package-imports ]]; then
    [[ ! -L "$2" ]] || { print -u2 '目标必须是实际 Flutter 项目文件夹，不能是符号链接。'; exit 1; }
    TOOLS_PROJECT_KIND="$(/bin/zsh "$(jobs_layout_file "$TOOLS_DIR/CleanBuildArtifacts.zsh")" "$TOOLS_PROJECT" --detect)" || exit $?
    [[ "$TOOLS_PROJECT_KIND" == Flutter ]] || { print -u2 '请选择合法 Flutter 项目根目录。'; exit 1; }
    exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/RepairPackageImports.zsh")" --project "$TOOLS_PROJECT"
  fi
  if [[ "$TOOLS_ACTION" == sdk-manage ]]; then
    exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/ManageFlutterVersion.zsh")" --project "$TOOLS_PROJECT"
  fi
  if [[ "$TOOLS_ACTION" == ohos-sdk-manage ]]; then
    exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/ManageHarmonyFlutterVersion.zsh")" --project "$TOOLS_PROJECT"
  fi
  if [[ "$TOOLS_ACTION" == java-manage ]]; then
    exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/ManageProjectJava.zsh")" --project "$TOOLS_PROJECT"
  fi
  # 环境配置自行选择 FVM / 系统 SDK，Gradle 入口按项目 Java 检查，须在旧 FVM 门禁前转交。
  if [[ "$TOOLS_ACTION" == project-setup ]]; then
    exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/SetupFlutterProject.zsh")" --project "$TOOLS_PROJECT"
  fi
  if [[ "$TOOLS_ACTION" == gradle-download ]]; then
    exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/DownloadProjectGradle.zsh")" --project "$TOOLS_PROJECT"
  fi
  # 每类独立菜单与一键配置共用依赖内核，不能被旧 FVM 硬门禁挡住准备流程。
  case "$TOOLS_ACTION" in
    android-dependencies) exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/FetchProjectDependencies.zsh")" --project "$TOOLS_PROJECT" --kind android ;;
    pods-dependencies) exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/FetchProjectDependencies.zsh")" --project "$TOOLS_PROJECT" --kind pods ;;
    spm-dependencies) exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/FetchProjectDependencies.zsh")" --project "$TOOLS_PROJECT" --kind spm ;;
    ohos-dependencies) exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/FetchProjectDependencies.zsh")" --project "$TOOLS_PROJECT" --kind ohos ;;
    native-dependencies) exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/FetchProjectDependencies.zsh")" --project "$TOOLS_PROJECT" --kind native ;;
    flutter-precache) exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/FetchProjectDependencies.zsh")" --project "$TOOLS_PROJECT" --kind precache ;;
    web-dependencies) exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/FetchProjectDependencies.zsh")" --project "$TOOLS_PROJECT" --kind web ;;
  esac
  # 平台快照操作分别核对缓存兼容性；不使用旧 Pub 源码导入逻辑覆盖原生缓存。
  case "$TOOLS_ACTION" in
    export-gradle-dependencies|import-gradle-dependencies|export-pods-dependencies|import-pods-dependencies|export-spm-dependencies|import-spm-dependencies|export-ohos-dependencies|import-ohos-dependencies|export-native-dependencies|import-native-dependencies|export-precache-dependencies|import-precache-dependencies|export-web-dependencies|import-web-dependencies)
      ARCHIVE_MODE="${TOOLS_ACTION%%-*}"
      ARCHIVE_KIND="${TOOLS_ACTION#*-}"
      ARCHIVE_KIND="${ARCHIVE_KIND%-dependencies}"
      exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/ArchiveProjectDependencies.zsh")" --project "$TOOLS_PROJECT" --mode "$ARCHIVE_MODE" --kind "$ARCHIVE_KIND" ;;
  esac
  # 拉取依赖由业务入口先确认，再按需绑定 / 修复 SDK，不能被旧门禁提前拦截。
  if [[ "$TOOLS_ACTION" == pub-get ]]; then
    exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/InspectFlutterProject.zsh")" "$TOOLS_PROJECT" pub-get
  fi
  if [[ "$TOOLS_ACTION" == harmony-doctor ]]; then
    source "$(jobs_layout_file "$TOOLS_DIR/SetupFlutterRun.zsh")" || return $?
    local record="" recorded_project="" sdk=""
    unset JOBS_HARMONY_TOOLCHAIN_RECORD
    record="$(sr_harmony_record "$TOOLS_PROJECT")" || return 1
    if [[ -e "$record" || -L "$record" ]]; then
      [[ -f "$record" && ! -L "$record" && "${record:a}" == "${record:A}" ]] || { print -u2 "✖ 鸿蒙工具链记录路径含链接或不是普通文件。"; return 1; }
      recorded_project="$(/usr/bin/plutil -extract Project raw -o - "$record")" || return 1
      sdk="$(/usr/bin/plutil -extract FlutterSdk raw -o - "$record")" || return 1
      if [[ "$recorded_project" != "${TOOLS_PROJECT:A}" || "$sdk" != /* || "$sdk" == *[[:cntrl:]]* ]]; then
        print -u2 '✖ 本项目的鸿蒙工具链记录失效，请重新执行一键配置。'
        return 1
      fi
      export JOBS_HARMONY_TOOLCHAIN_RECORD="$record"
      local TOOLS_RECORDED_DART="$sdk/bin/cache/dart-sdk/bin/dart"
      dispatch_doctor
      return $?
    fi
  fi
  case "$TOOLS_ACTION" in
    android-doctor|ios-doctor|web-doctor|macos-doctor|windows-doctor|linux-doctor|harmony-doctor|native-doctor) dispatch_doctor; return $? ;;
  esac
  if [[ ! -f .fvmrc && ! -f .fvm/fvm_config.json ]]; then
    print -u2 '✖ 本项目尚未通过 FVM 绑定 SDK。请先使用“安装/切换Flutter SDK版本”；不会回退到全局 Flutter。'
    exit 1
  fi
  # 只给使用原生工具链的动作绑定 Java，查看 SDK、解析依赖等仍可独立执行。
  case "$TOOLS_ACTION" in
    run|package|package-android|package-ohos|repair-android)
      if [[ -e "$TOOLS_PROJECT/.java-version" || -L "$TOOLS_PROJECT/.java-version" ]]; then
        source "$(jobs_layout_file "$TOOLS_DIR/ManageProjectJava.zsh")" || exit $?
        pj_bind_project_java "$TOOLS_PROJECT" || exit $?
      fi
      ;;
  esac
  # 运行入口已有 FVM 缓存 / 断链恢复流程；声明存在时可交给它修复。
  if [[ "$TOOLS_ACTION" == run ]]; then
    exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/RunFlutterProject.zsh")" --project "$TOOLS_SELECTION"
  fi
  TOOLS_FLUTTER="$TOOLS_PROJECT/.fvm/flutter_sdk/bin/flutter"
  TOOLS_DART="$TOOLS_PROJECT/.fvm/flutter_sdk/bin/cache/dart-sdk/bin/dart"
  [[ -x "$TOOLS_FLUTTER" && -x "$TOOLS_DART" ]] || { print -u2 '✖ 项目 FVM SDK 不完整。请先安装/切换所需版本；不会调用全局 Flutter。'; exit 1; }
  case "$TOOLS_ACTION" in
    export-private-dependencies) exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/ExtractFlutterDependencies.zsh")" --private-only "$TOOLS_PROJECT" ;;
    import-private-dependencies) exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/ImportFlutterDependencies.zsh")" --private-only "$TOOLS_PROJECT" ;;
    extract) exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/ExtractFlutterDependencies.zsh")" "$TOOLS_PROJECT" ;;
    import-dependencies) exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/ImportFlutterDependencies.zsh")" "$TOOLS_PROJECT" ;;
    sdk-version) exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/InspectFlutterSdkVersion.zsh")" --project "$TOOLS_PROJECT" ;;
    package) exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/PackageFlutter.zsh")" --project "$TOOLS_PROJECT" ;;
    package-ohos)
      [[ ! -L "$2" && -d "$TOOLS_PROJECT/lib" && ! -L "$TOOLS_PROJECT/lib" &&
         -d "$TOOLS_PROJECT/ohos" && ! -L "$TOOLS_PROJECT/ohos" &&
         -f "$TOOLS_PROJECT/ohos/build-profile.json5" && ! -L "$TOOLS_PROJECT/ohos/build-profile.json5" &&
         -f "$TOOLS_PROJECT/ohos/oh-package.json5" && ! -L "$TOOLS_PROJECT/ohos/oh-package.json5" ]] || {
        print -u2 '✖ 请选择已适配的鸿蒙 Flutter 根目录（普通 ohos 目录与两份清单）。'; exit 1
      }
      # 一次请求固定生成安装模块和发布包，忽略终端遗留的模式与 flavor。
      exec /usr/bin/env FLAVOR= /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/PackageFlutter.zsh")" --project "$TOOLS_PROJECT" --platform ohos --ohos-target all --mode release ;;
    package-ios|package-android)
      exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/PackageFlutter.zsh")" --project "$TOOLS_PROJECT" --platform "${TOOLS_ACTION#package-}" ;;
    codegen) exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/GenerateFlutterCode.zsh")" "$TOOLS_PROJECT" ;;
    repair-android)
      show_context_menu_title
      exec /bin/zsh "$(jobs_layout_file "$TOOLS_DIR/RepairAndroidSdk.zsh")" "$TOOLS_PROJECT" ;;
    repair-imports|repair-namespace|maintenance|maint-global|maint-clean|maint-ios|maint-android|maint-ohos|maint-web|maint-macos|maint-windows|maint-linux|maint-clean-get|maint-get|maint-upgrade|maint-repair|maint-pub|maint-gradle|maint-sdk)
      case "$TOOLS_ACTION" in
        repair-imports) tools_confirm_action '检查 Dart 导入路径，确认修复后改写源文件。' ;;
        repair-namespace) tools_confirm_action '检查 Flutter 插件的 Android 命名空间，确认修复后改写构建文件。' ;;
        maint-global) tools_confirm_action '将清空 Pub 全局缓存（多个项目共用的依赖包和全局工具）。执行前单独询问是否删除本项目的 pubspec.lock。' ;;
        maint-repair) tools_confirm_action '重新安装全局 Pub 缓存中的包。缓存内手动修改可能会被覆盖。' ;;
        maint-clean|maint-clean-get) tools_confirm_action '使用本项目的 Flutter SDK 清理所有平台的构建产物。仅组合操作会继续拉取依赖。' ;;
        maint-get|maint-upgrade) tools_confirm_action '使用项目 FVM SDK 获取或升级依赖。升级可能改写版本约束和锁文件。' ;;
        maint-ios|maint-android|maint-ohos|maint-web|maint-macos|maint-windows|maint-linux) tools_confirm_action '只清理所选平台的构建产物。按空格确认后直接删除列出的目录。' ;;
        maintenance|maint-pub|maint-gradle|maint-sdk) tools_confirm_action '共享缓存（多个项目共用的下载包或 SDK 文件）清理后可能需要重新下载。执行前请核对范围。' ;;
      esac || return $?
      exec "$TOOLS_DART" "$TOOLS_DIR/FlutterProjectTools.dart" "$TOOLS_ACTION" "$TOOLS_PROJECT" ;;
    *) print -u2 '未知 Flutter 工具动作。'; exit 2 ;;
  esac
}
# 转发器不重复读取业务确认。
main() {
  dispatch_flutter_tools "$@" # 解析来源目录并派发唯一动作。
}
main "$@"
