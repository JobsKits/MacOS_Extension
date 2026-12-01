#!/bin/zsh
# 用途：从 Finder 选定的 iOS 工程选择 Xcode 容器和 Scheme，定位构建后的 iOS App。
# 影响：运行或打包前查询构建设置，允许 Xcode 正常解析工程依赖。Esc / Ctrl+C 取消。

ios_xcodebuild() {
    /usr/bin/xcrun xcodebuild "$@"
}

ios_check_xcode() {
    local version
    version="$(ios_xcodebuild -version)" && [[ "$version" == Xcode\ * ]] || {
        print -u2 -r -- '✖ 需要完整 Xcode。请检查 xcode-select -p，并在 Xcode 中完成首次启动设置。'
        return 1
    }
    print -r -- "✔ ${version%%$'\n'*}"
}

ios_list_schemes() {
    ios_xcodebuild "$@" -list -json | /usr/bin/ruby -rjson -e '
      data = JSON.parse(STDIN.read)
      rows = (data["workspace"] || data["project"] || {}).fetch("schemes", [])
      rows.grep(String).reject { |name| name.empty? || name.match?(/[[:cntrl:]]/) }.uniq.each { |name| puts name }
    '
}

ios_prepare_project() {
    local root="$1" item choice scheme_list scheme level index result
    local -a candidates=() menu=() schemes=()
    for item in "$root"/*.xcworkspace(N/) "$root"/*.xcodeproj(N/); do
        [[ -L "$item" || "${item:t}" == Pods.* ]] && continue
        [[ "$item" != *.xcodeproj || ! -f "${item:r}.xcworkspace/contents.xcworkspacedata" || -L "${item:r}.xcworkspace" ]] || continue
        if [[ "$item" == *.xcworkspace ]]; then
            [[ -f "$item/contents.xcworkspacedata" && ! -L "$item/contents.xcworkspacedata" ]] || continue
        else
            [[ -f "$item/project.pbxproj" && ! -L "$item/project.pbxproj" ]] || continue
        fi
        candidates+=("$item")
        menu+=("${#candidates[@]}"$'\t'"${(V)item:t}")
    done
    if (( ${#candidates[@]} == 0 )); then
        print -u2 -r -- '✖ 当前目录没有可用的 Xcode workspace 或 project。'
        return 1
    fi
    while true; do
        item="${candidates[1]}"
        level=root
        if (( ${#candidates[@]} > 1 )); then
            result=0
            choice="$(ios_choose '选择 Xcode 工程' root "${menu[@]}")" || result=$?
            (( result != 21 )) || continue
            (( result == 0 )) || return "$result"
            index="${choice%%$'\t'*}"
            item="${candidates[$index]}"
            level=child
        fi
        if [[ "$item" == *.xcworkspace ]]; then
            typeset -ga IOS_PROJECT_ARGS=(-workspace "$item")
        else
            typeset -ga IOS_PROJECT_ARGS=(-project "$item")
        fi
        print -r -- "正在读取 Xcode Scheme：${item:t}" >&2
        scheme_list="$(ios_list_schemes "${IOS_PROJECT_ARGS[@]}")" || return $?
        if [[ -z "$scheme_list" ]]; then
            print -u2 -r -- '✖ Xcode 未报告可用 Scheme。请先在 Xcode 中检查工程与 Scheme 设置。'
            return 1
        fi
        schemes=("${(@f)scheme_list}")
        local -a scheme_rows=()
        for scheme in "${schemes[@]}"; do
            scheme_rows+=("$scheme"$'\t'"$scheme")
        done
        result=0
        choice="$(ios_choose '选择运行或打包的 App Scheme' "$level" "${scheme_rows[@]}")" || result=$?
        (( result != 20 && result != 21 )) || continue
        (( result == 0 )) || return "$result"
        typeset -g IOS_SCHEME="${choice%%$'\t'*}"
        return 0
    done
}

ios_app_path() {
    local sdk="$1" settings_file="$2"
    /usr/bin/ruby -rjson -e '
      sdk, scheme, settings_file = ARGV
      apps = JSON.parse(File.read(settings_file)).map do |row|
        settings = row.fetch("buildSettings", {})
        next unless settings["PRODUCT_TYPE"] == "com.apple.product-type.application"
        next unless settings["PLATFORM_NAME"] == sdk
        name = settings["FULL_PRODUCT_NAME"].to_s
        directory = settings["TARGET_BUILD_DIR"].to_s
        next unless name.end_with?(".app") && File.basename(name) == name && directory.start_with?("/")
        [row["target"], File.join(directory, name)]
      end.compact
      matches = apps.select { |target, _| target == scheme }
      paths = (matches.empty? ? apps : matches).map(&:last).uniq
      abort "✖ 无法唯一确定 iOS App，请选择对应的 App Scheme。" unless paths.length == 1
      puts paths.first
    ' "$sdk" "$IOS_SCHEME" "$settings_file"
}

main() {
    setopt PIPE_FAIL
    local action="$1" result
    case "$action" in
        ios-create-simulator|ios-run-project|ios-package-project) ;;
        *) print -u2 -r -- '✖ 未知原生 iOS 动作。'; return 2 ;;
    esac
    typeset -g IOS_PROJECT_ROOT="$2"
    typeset -g IOS_TOOLS_DIR="${JOBS_IOS_TOOLS_DIR:-${${(%):-%x}:A:h}}"
    source "$JOBS_IOS_DEVICES_SCRIPT" || return $?
    print -r -- "项目：$IOS_PROJECT_ROOT"
    if [[ "$action" == ios-create-simulator ]]; then
        ios_create_simulator
        return $?
    fi
    ios_check_xcode || return $?
    ios_require_fzf || return $?
    if [[ "$action" == ios-package-project ]]; then
        source "$JOBS_IOS_PACKAGING_SCRIPT" || return $?
    fi
    while true; do
        ios_prepare_project "$IOS_PROJECT_ROOT" || return $?
        result=0
        if [[ "$action" == ios-run-project ]]; then
            ios_run_project || result=$?
        else
            jobs_ios_package_project || result=$?
        fi
        (( result == 20 )) || return "$result"
    done
}

if [[ "${ZSH_EVAL_CONTEXT}" == toplevel ]]; then
    main "$@"
fi
