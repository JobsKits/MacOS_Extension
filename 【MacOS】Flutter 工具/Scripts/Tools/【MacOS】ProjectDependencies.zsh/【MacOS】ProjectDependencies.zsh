#!/bin/zsh
# 脚本自述：只供 source；按目标处理 Maven、Pods、SPM、OHPM、Web 锁定包及原生构建依赖。
# 使用调用者选择的 Flutter / Java 和日志；不修改全局仓库、不升级依赖、不启动 App。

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

typeset -g PD_PLATFORM="" PD_KIND="" PD_XCODE_CONTAINER="" PD_SPM_BUILD_CACHE=""
# 共享模块只加载定义，安装与目录选择仍由实际业务显式调用。
pd_load_toolchain_support() {
    source "$(jobs_layout_directory "${(%):-%x}")/【MacOS】工程依赖工具链.zsh/【MacOS】工程依赖工具链.zsh"
}
# 所有依赖准备与最终构建使用同一份入口、flavor 和模式。
pd_require_configuration() {
    (( ${#SR_ARGS} )) || sr_choose_configuration || return $?
    sr_validate_arguments
}
# 只展示当前宿主能处理且项目实际存在的平台，不生成缺失平台目录。
pd_choose_platform() {
    local kind="$1" requested="${2:-}" target="" rows="" allowed=""
    case "$kind" in
        android) allowed='android' ;;
        pods|spm) allowed='ios macos' ;;
        ohos) allowed='ohos' ;;
        web) allowed='web' ;;
        native|precache) allowed='android ios macos web ohos' ;;
        *) return 2 ;;
    esac
    for target in ${=allowed}; do
        [[ -d "$SF_PROJECT/$target" && ! -L "$SF_PROJECT/$target" ]] || continue
        [[ -z "$requested" || "$requested" == "$target" ]] || continue
        [[ -z "$rows" ]] || rows+=$'\n'
        rows+="$target"$'\t'"准备 $target 的依赖"
    done
    [[ -n "$rows" ]] || { pe_log "✖ 当前项目没有适用的 $kind 平台；Windows / Linux 原生目标须在对应宿主处理。"; return 3; }
    if [[ "$rows" != *$'\n'* ]]; then PD_PLATFORM="${rows%%$'\t'*}";
    else pe_select '依赖目标平台' "$rows" || return $?; PD_PLATFORM="$PE_SELECTION"; fi
    SR_TARGET="$PD_PLATFORM"
}
# 每个阶段使用独立事件和有界原始日志，失败不发布成功事件。
pd_step() {
    local id="$1" title="$2" result=0 state=failed
    shift 2
    pe_event "pub.$id" pub "$title" running
    "$@" || result=$?
    if (( result == 0 )); then pe_event "pub.$id" pub "$title" succeeded;
    else
        (( result != 3 && result != 10 && result != 130 )) || state=attention
        pe_event "pub.$id" pub "$title" "$state" "退出码 $result；后续依赖准备已停止"
    fi
    return "$result"
}
# 只解析生产变体与构建脚本的外部依赖，保留 Gradle 的严格错误处理。
pd_android_dependencies() {
    local init="$PE_RUN_DIR/project-dependencies.init.gradle" seconds="${JOBS_GRADLE_TASK_TIMEOUT:-1800}"
    local -a plugin_options=()
    [[ "$seconds" == <-> && "$seconds" -ge 30 && "$seconds" -le 7200 ]] || return 2
    [[ -d "$SF_PROJECT/android" && -n "$DG_GRADLE" && -n "$DG_JAVA_HOME" ]] || return 2
    /bin/cat > "$init" <<'GRADLE'
gradle.beforeProject { p ->
    p.tasks.register('jobsResolveProjectDependencies') {
        doLast {
            def resolved = 0
            def production = p.configurations.findAll { cfg ->
                cfg.canBeResolved &&
                    cfg.name ==~ /.*(?:[Cc]ompile|[Rr]untime)Classpath/ &&
                    !(cfg.name =~ /(?:^test|Test)(?=[A-Z0-9_]|$)/)
            }
            (production + p.buildscript.configurations.findAll { it.canBeResolved }).each { cfg ->
                println("Jobs resolving ${p.path}:${cfg.name}")
                def external = cfg.incoming.artifactView { view ->
                    view.componentFilter { id -> id instanceof org.gradle.api.artifacts.component.ModuleComponentIdentifier }
                }
                external.files.each { artifact -> println("Jobs artifact ${artifact.name}") }
                resolved++
            }
            println("Jobs resolved ${p.path}: ${resolved} configurations")
        }
    }
}
gradle.projectsEvaluated {
    gradle.rootProject.tasks.register('jobsResolveAllProjectDependencies') {
        dependsOn gradle.rootProject.allprojects.collect { it.tasks.named('jobsResolveProjectDependencies') }
        doLast { println('JOBS_PROJECT_DEPENDENCIES_RESOLVED') }
    }
}
GRADLE
    # 解析依赖会重新加载构建插件，只沿用本轮验证成功的临时源。
    if [[ "${DG_PLUGIN_INIT:-}" == "$PE_RUN_DIR/repositories.init.gradle" && -f "$DG_PLUGIN_INIT" && ! -L "$DG_PLUGIN_INIT" ]]; then
        if [[ "${DG_PLUGIN_MIRROR:-}" == auto ]]; then
            dg_resolve_region || return $?
        fi
        if [[ "${DG_PLUGIN_MIRROR:-}" == aliyun || ( "${DG_PLUGIN_MIRROR:-}" == auto && "${DG_REGION:u}" == CN ) ]]; then
            plugin_options=(--init-script "$DG_PLUGIN_INIT")
            pe_log '➤ 本次继续使用已验证的公共构建插件镜像。'
        fi
    fi
    pe_log '📥 来源：工程和插件声明的 Maven / Google / 私有仓库；地址由 Gradle 原样输出。目标：实际 Gradle 用户缓存。'
    pe_log '➤ 解析各生产变体编译、运行与构建脚本的外部 Maven 依赖。跳过测试配置和本地工程产物，延迟依赖在实际构建时验证。'
    (
        cd -- "$SF_PROJECT/android" || return 1
        SF_COMMAND_DIRECTORY="$SF_PROJECT/android" SF_COMMAND_TIMEOUT="$seconds" sf_run_diagnostic android-dependencies /usr/bin/env \
            "JAVA_HOME=$DG_JAVA_HOME" "PATH=$DG_JAVA_HOME/bin:$PATH" "$DG_GRADLE" \
            --no-daemon --no-configuration-cache --console plain "-Dorg.gradle.java.home=$DG_JAVA_HOME" \
            "${plugin_options[@]}" --init-script "$init" jobsResolveAllProjectDependencies
    ) || return $?
    /usr/bin/grep -Fxq 'JOBS_PROJECT_DEPENDENCIES_RESOLVED' "$PE_RUN_DIR/android-dependencies.log" || { pe_log '✖ Gradle 未返回完整依赖解析完成标记。'; return 1; }
}
# Pods 始终使用 install 和已有锁策略，沿用平台 Gemfile / Bundler 及健康检查。
pd_pods_dependencies() {
    [[ -f "$SF_PROJECT/$SR_TARGET/Podfile" && ! -L "$SF_PROJECT/$SR_TARGET/Podfile" ]] || { pe_log '➤ 无 Podfile，当前目标不使用 CocoaPods。'; return 0; }
    (( ${#SR_POD_COMMAND} )) || sr_prepare_cocoapods || return $?
    pe_log '📥 来源：Podfile / podspec 声明的 Specs、Git 与二进制源；目标：平台 Pods 及正常 CocoaPods 缓存。'
    sr_install_native_dependencies
}
# 配置生成只按工程当前 Flutter 策略运行；不为拉取依赖切换全局 SPM 开关。
pd_apple_configuration() {
    local help_file="$PE_RUN_DIR/apple-build-help.log"
    SF_COMMAND_TIMEOUT=60 sf_run_diagnostic apple-build-help "$SF_FLUTTER" build "$SR_TARGET" --help || return $?
    if /usr/bin/grep -Eq -- '(^|[[:space:]])--(\[no-\])?config-only([[:space:]]|$)' "$help_file"; then
        local -a args=(build "$SR_TARGET" --config-only "${SR_ARGS[@]}")
        [[ "$SR_TARGET" != ios ]] || args+=(--no-codesign)
        SF_COMMAND_TIMEOUT=1800 sf_run_diagnostic apple-configuration "$SF_FLUTTER" "${args[@]}"
    else
        pe_log '➤ 当前 Flutter 无 config-only，使用现有 Xcode 工程解析；尚未生成的 Flutter 插件包需先运行原生构建依赖入口。'
    fi
}
# 只选平台顶层工程，优先 workspace，多个容器明确选择，避免误选 Pods 工程。
pd_choose_xcode_container() {
    setopt localoptions NO_NOMATCH
    local item="" rows=""
    local -a candidates=("$SF_PROJECT/$SR_TARGET"/*.xcworkspace(N/))
    (( ${#candidates} )) || candidates=("$SF_PROJECT/$SR_TARGET"/*.xcodeproj(N/))
    for item in "${candidates[@]}"; do
        [[ ! -L "$item" && "${item:t}" != Pods.xcodeproj ]] || continue
        [[ -z "$rows" ]] || rows+=$'\n'
        rows+="$item"$'\t'"${item:t}"
    done
    [[ -n "$rows" ]] || { pe_log '✖ 目标缺少可解析的 Xcode 工程。'; return 1; }
    if [[ "$rows" == *$'\n'* ]]; then pe_select 'Xcode 工程' "$rows" || return $?; PD_XCODE_CONTAINER="$PE_SELECTION";
    else PD_XCODE_CONTAINER="${rows%%$'\t'*}"; fi
}
# 优先复用 Flutter 对应的共享 scheme，非标准容器从 Xcode 的实际清单匹配。
pd_choose_xcode_scheme() {
    local index=0 flavor="" option=-project item="" expected=""
    PD_XCODE_SCHEME=""
    for (( index=1; index<=${#SR_ARGS}; index++ )); do
        case "${SR_ARGS[index]}" in
            --flavor) (( index++ )); flavor="${SR_ARGS[index]}" ;;
            --flavor=*) flavor="${SR_ARGS[index]#*=}" ;;
        esac
    done
    [[ "$PD_XCODE_CONTAINER" != *.xcworkspace ]] || option=-workspace
    [[ "$option" == -workspace || -n "$flavor" ]] || return 0
    [[ -z "$flavor" || "$flavor" =~ '^[A-Za-z0-9][A-Za-z0-9_.-]*$' ]] || return 2
    expected="${flavor:-Runner}"
    for item in "$PD_XCODE_CONTAINER"/xcshareddata/xcschemes/*.xcscheme(N.) \
        "${PD_XCODE_CONTAINER:r}.xcodeproj"/xcshareddata/xcschemes/*.xcscheme(N.); do
        if [[ "${item:t:r}" == "$expected" ]]; then
            PD_XCODE_SCHEME="$expected"
            return 0
        fi
    done
    SF_COMMAND_TIMEOUT=120 sf_run_diagnostic spm-schemes /usr/bin/xcodebuild -list -json "$option" "$PD_XCODE_CONTAINER" || return $?
    PD_XCODE_SCHEME="$(/usr/bin/ruby -rjson -e '
        raw, key, flavor, name = ARGV
        # 诊断日志合并了 stderr，保留 Xcode 警告但只解析 JSON 正文。
        json = File.read(raw)[/^[ \t]*\{(?=\s*"(?:workspace|project)"\s*:).*\}[ \t]*$/m]
        abort unless json
        begin
            schemes = JSON.parse(json).dig(key, "schemes")
        rescue JSON::ParserError, TypeError
            abort
        end
        abort unless schemes.is_a?(Array)
        choices = schemes.select { |s| s.is_a?(String) && !s.empty? && !s.match?(/[\x00-\x1f]/) }
        (flavor.empty? ? ["Runner", name] : [flavor]).each do |target|
            if choices.include?(target)
                print target
                exit
            end
            found = choices.select { |s| s.casecmp?(target) }
            if found.length == 1
                print found.first
                exit
            end
        end
        apps = choices.reject { |s| s.match?(/\A(?:Pods(?:-|\z)|FlutterGeneratedPluginSwiftPackage)|Tests?\z/i) }
        abort unless flavor.empty? && apps.length == 1
        print apps.first
    ' "$PE_RUN_DIR/spm-schemes.log" "${option#-}" "$flavor" "${PD_XCODE_CONTAINER:t:r}")" || {
        pe_log "✖ 无法为 ${PD_XCODE_CONTAINER:t} 确认唯一的 Xcode scheme。请在 Xcode 共享 ${expected} 或指定匹配的 --flavor，清单见 $PE_RUN_DIR/spm-schemes.log。"
        return 3
    }
}
# 旧版 Flutter 通过 -showBuildSettings 定位缓存，传入同一 scheme，保留原始 Flutter 参数。
pd_prepare_spm_cache() {
    local -a SR_ARGS=()
    [[ -z "$PD_XCODE_SCHEME" ]] || SR_ARGS=(--flavor "$PD_XCODE_SCHEME")
    pt_prepare_spm_build_cache
}
# SPM 解析 Xcode 工程引用的全部包，已有 Package.resolved 时要求沿用锁定版本。
pd_spm_dependencies() {
    local option=-project locked="" PD_XCODE_SCHEME="" previous=""
    [[ "${1:-}" == configure ]] || pd_require_configuration || return $?
    pd_choose_xcode_container && pd_choose_xcode_scheme || return $?
    previous="$PD_XCODE_CONTAINER"
    pd_load_toolchain_support && pd_prepare_spm_cache || return $?
    pd_apple_configuration || return $?
    # 插件配置可能创建新 workspace，原来已选的 workspace 则不重复询问。
    if [[ "$previous" == *.xcodeproj ]]; then
        pd_choose_xcode_container || return $?
        [[ "$previous" == "$PD_XCODE_CONTAINER" ]] || pd_choose_xcode_scheme || return $?
    fi
    [[ "$PD_XCODE_CONTAINER" != *.xcworkspace ]] || option=-workspace
    local source_packages="$SF_PROJECT/.jobs/dependencies/spm" parent=""
    for parent in "$SF_PROJECT/.jobs" "$SF_PROJECT/.jobs/dependencies" "$source_packages"; do
        [[ ! -L "$parent" && ( ! -e "$parent" || -d "$parent" ) ]] || { pe_log '✖ 项目 SPM 缓存目录身份异常。'; return 2; }
    done
    local -a args=(-resolvePackageDependencies "$option" "$PD_XCODE_CONTAINER" -clonedSourcePackagesDirPath "$PD_SPM_BUILD_CACHE")
    [[ -z "$PD_XCODE_SCHEME" ]] || args+=(-scheme "$PD_XCODE_SCHEME")
    setopt localoptions NO_NOMATCH
    for locked in "$PD_XCODE_CONTAINER/xcshareddata/swiftpm/Package.resolved" \
        "$PD_XCODE_CONTAINER/project.xcworkspace/xcshareddata/swiftpm/Package.resolved" \
        "$SF_PROJECT/$SR_TARGET"/*.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved(N); do
        if [[ -f "$locked" && ! -L "$locked" ]]; then args+=(-onlyUsePackageVersionsFromResolvedFile); break; fi
    done
    pe_log "📥 来源：Xcode 工程 / Package.swift 声明的 Swift 包与二进制制品；构建缓存：$PD_SPM_BUILD_CACHE；快照兼容目录：$source_packages。"
    SF_COMMAND_TIMEOUT=1800 sf_run_diagnostic spm-dependencies /usr/bin/xcodebuild "${args[@]}"
}
# OHPM 包与 Hvigor 插件分开同步，使用项目 wrapper，不安装全局最新版构建器。
pd_ohos_dependencies() {
    pd_load_toolchain_support && pt_prepare_ohos_toolchain || return $?
    local ohpm="$PT_OHPM" hvigor="$PT_HVIGOR"
    [[ -f "$SF_PROJECT/ohos/oh-package.json5" && ! -L "$SF_PROJECT/ohos/oh-package.json5" ]] || return 2
    SF_COMMAND_TIMEOUT=30 sf_run_diagnostic ohpm-version "$ohpm" --version || return $?
    pe_log '📥 来源：oh-package.json5、锁文件与 hvigor-config.json5 声明的源；目标：oh_modules、Hvigor 正常缓存。'
    (
        cd -- "$SF_PROJECT/ohos" || return 1
        SF_COMMAND_DIRECTORY="$SF_PROJECT/ohos" SF_COMMAND_TIMEOUT=1800 sf_run_diagnostic ohpm-dependencies "$ohpm" install &&
            SF_COMMAND_DIRECTORY="$SF_PROJECT/ohos" SF_COMMAND_TIMEOUT=1800 sf_run_diagnostic hvigor-dependencies /bin/sh "$hvigor" --sync
    )
}
# Web 额外 JS 工程仅按已有唯一锁文件安装，缺锁 / 多锁不猜测包管理器或升级版本。
pd_web_dependencies() {
    local directory="" file="" selected="" count=0 tool=""
    for directory in "$SF_PROJECT/web" "$SF_PROJECT"; do
        [[ -f "$directory/package.json" && ! -L "$directory/package.json" ]] || continue
        selected="" count=0
        for file in package-lock.json npm-shrinkwrap.json pnpm-lock.yaml yarn.lock; do
            if [[ -f "$directory/$file" && ! -L "$directory/$file" ]]; then selected="$file"; (( count++ )); fi
        done
        (( count == 1 )) || { pe_log "✖ $directory 缺少唯一 JS 锁文件，请先确认依赖版本与包管理器。"; return 3; }
        pd_load_toolchain_support && pt_prepare_web_toolchain "$directory" "$selected" || return $?
        local -a args
        case "$selected" in
            package-lock.json|npm-shrinkwrap.json) tool="$(command -v npm)"; args=(ci) ;;
            pnpm-lock.yaml) tool="$(command -v pnpm)"; args=(install --frozen-lockfile) ;;
            yarn.lock)
                tool="$(command -v yarn)"
                [[ -x "$tool" ]] || { pe_log '✖ 缺少项目所需 yarn。'; return 3; }
                SF_COMMAND_TIMEOUT=30 sf_run_diagnostic yarn-version "$tool" --version || return $?
                if /usr/bin/grep -Eq '^1\.' "$PE_RUN_DIR/yarn-version.log"; then args=(install --frozen-lockfile); else args=(install --immutable); fi ;;
        esac
        tool="$PT_PACKAGE_MANAGER"
        [[ -x "$tool" ]] || return 3
        pe_log "📥 来源：$directory/package.json 与 $selected 的仓库；目标：工程 node_modules。锁文件安装会执行工程生命周期脚本，npm ci 会重建 node_modules。"
        ( cd -- "$directory" && SF_COMMAND_DIRECTORY="$directory" SF_COMMAND_TIMEOUT=1800 sf_run_diagnostic web-dependencies jobs_npm_run npm "$tool" "${args[@]}" ) || return $?
    done
    pe_log '✔ 已处理存在的 JS 工程；没有 package.json 时不引入 npm 依赖。'
}
# 真实目标构建触发 CMake / FFI Hooks / 延迟二进制下载，不把分析或依赖树当下载成功。
pd_native_dependencies() {
    local command="$SR_TARGET" seconds="${JOBS_NATIVE_DEPENDENCY_TIMEOUT:-3600}"
    [[ "$seconds" == <-> && "$seconds" -ge 30 && "$seconds" -le 14400 ]] || return 2
    pd_require_configuration || return $?
    case "$SR_TARGET" in android) command=apk ;; ios|macos|web) ;; ohos) command=hap ;; *) return 2 ;; esac
    local -a args=(build "$command" "${SR_ARGS[@]}")
    [[ "$SR_TARGET" != ios ]] || args+=(--no-codesign)
    pe_log '📥 来源：所选目标的插件构建脚本 / FFI Hooks / CMake 声明。将实际编译以准备原生库及延迟依赖，写正常 build 缓存；不安装或启动 App，不改签名。'
    if [[ ( "$SR_TARGET" == android || "$SR_TARGET" == ohos ) && -n "$SF_JAVA_HOME" ]]; then
        SF_COMMAND_TIMEOUT="$seconds" sf_run_diagnostic native-dependencies /usr/bin/env \
            "JAVA_HOME=$SF_JAVA_HOME" "PATH=$SF_JAVA_HOME/bin:$PATH" \
            "GRADLE_OPTS=${GRADLE_OPTS:+$GRADLE_OPTS }-Dorg.gradle.java.home=\"$SF_JAVA_HOME\"" \
            "$SF_FLUTTER" "${args[@]}"
    else
        SF_COMMAND_TIMEOUT="$seconds" sf_run_diagnostic native-dependencies "$SF_FLUTTER" "${args[@]}"
    fi
}
# 一键配置只处理当前平台的依赖，不选择启动配置或编译应用。
pd_configure_target_dependencies() {
    case "$SR_TARGET" in
        android) pd_step android 'Android Maven 原生依赖' pd_android_dependencies || return $? ;;
        ios|macos)
            if [[ "${1:-}" == --native-build || ( -f "$SF_PROJECT/$SR_TARGET/Podfile" && ! -L "$SF_PROJECT/$SR_TARGET/Podfile" ) ]]; then
                pd_step pods 'CocoaPods 依赖' pd_pods_dependencies || return $?
            fi
            pd_step spm 'Swift Package 依赖' pd_spm_dependencies configure || return $? ;;
        ohos) pd_step ohos 'OpenHarmony OHPM / Hvigor 依赖' pd_ohos_dependencies || return $? ;;
        web) pd_step web 'Web JS 工程依赖' pd_web_dependencies || return $? ;;
        *) return 2 ;;
    esac
}
# 独立原生依赖入口仍用用户选择的参数进行目标构建。
pd_run_target_dependencies() {
    pd_require_configuration && pd_configure_target_dependencies --native-build || return $?
    pd_step native '原生库与目标构建依赖' pd_native_dependencies
}
