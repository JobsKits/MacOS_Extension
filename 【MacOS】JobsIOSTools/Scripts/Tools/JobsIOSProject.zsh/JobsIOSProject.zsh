#!/bin/zsh
# 用途：从 Finder 选定的工程选择主工程 iOS App Scheme，定位构建后的 App。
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

ios_list_app_schemes() {
    setopt LOCAL_OPTIONS PIPE_FAIL
    local kind="$1" container="$2"
    ios_xcodebuild "$kind" "$container" -list -json | /usr/bin/ruby --disable-gems -E UTF-8 -retc -rjson -rrexml/document -e '
      kind, container = ARGV
      root = File.dirname(File.realpath(container))
      workspace = kind == "-workspace"
      names = JSON.parse(STDIN.read).fetch(workspace ? "workspace" : "project").fetch("schemes", [])

      def xml(path)
        REXML::Document.new(File.read(path)).root
      end

      def workspace_projects(element, root, group = root)
        element.elements.flat_map do |child|
          kind, relative = child.attributes["location"].to_s.split(":", 2)
          base = { "group" => group, "container" => root, "absolute" => "/" }[kind]
          next [] unless base && relative
          path = File.expand_path(relative, base)
          case child.name
          when "Group"
            workspace_projects(child, root, path)
          when "FileRef"
            path.end_with?(".xcodeproj") && File.directory?(path) ? [File.realpath(path)] : []
          else
            []
          end
        end
      end

      def platform_settings(objects, owner)
        list = objects.fetch(owner.fetch("buildConfigurationList"))
        list.fetch("buildConfigurations").to_h do |id|
          configuration = objects.fetch(id)
          settings = configuration.fetch("buildSettings", {})
          [configuration.fetch("name"), settings]
        end
      end

      def ios_application?(configurations, project_configurations)
        platforms = configurations.flat_map do |name, settings|
          merged = project_configurations.fetch(name, {}).merge(settings)
          supported = known_platforms(merged["SUPPORTED_PLATFORMS"])
          supported.empty? ? known_platforms(merged["SDKROOT"]) : supported
        end
        # 未在工程内声明的平台可由 xcconfig 提供，保留给 Xcode 解析。
        platforms.empty? || platforms.any? { |platform| platform.start_with?("iphoneos", "iphonesimulator") }
      end

      def known_platforms(value)
        Array(value).flat_map(&:split).grep(
          /\A(?:iphoneos|iphonesimulator|macosx|watchos|watchsimulator|appletvos|appletvsimulator|xros|xrsimulator|driverkit)(?:\d+(?:\.\d+)*)?\z/
        )
      end

      if workspace
        projects = workspace_projects(xml(File.join(container, "contents.xcworkspacedata")), root).uniq
        projects.select! do |path|
          path.start_with?(root + "/") && !path.delete_prefix(root + "/").split("/").any? do |part|
            part.casecmp("Pods").zero? || part.casecmp("Pods.xcodeproj").zero?
          end
        end
      else
        projects = [File.realpath(container)]
      end
      apps = {}
      targets = Hash.new { |table, name| table[name] = [] }
      projects.each do |project|
        pbx = File.join(project, "project.pbxproj")
        raw = IO.popen(["/usr/bin/plutil", "-convert", "json", "-o", "-", pbx], &:read)
        abort "✖ 无法读取 Xcode 工程：#{pbx}" unless $?.success?
        data = JSON.parse(raw)
        objects = data.fetch("objects")
        owner = objects.fetch(data.fetch("rootObject"))
        project_configurations = platform_settings(objects, owner)
        owner.fetch("targets", []).each do |id|
          target = objects.fetch(id)
          key = [project, id]
          targets[target.fetch("name")] << key
          next unless target["productType"] == "com.apple.product-type.application"
          apps[key] = ios_application?(platform_settings(objects, target), project_configurations)
        end
      end

      # 显式 Scheme 以启动对象为准，避免测试宿主及依赖项冒充 App。
      definitions = Hash.new { |table, name| table[name] = [] }
      user_schemes = "xcuserdata/#{Etc.getpwuid.name}.xcuserdatad/xcschemes"
      containers = workspace ? [container, *projects] : projects
      containers.each do |owner|
        ["xcshareddata/xcschemes", user_schemes].each do |folder|
          Dir.children(File.join(owner, folder)).sort.each do |file|
            next unless file.end_with?(".xcscheme")
            name = File.basename(file, ".xcscheme")
            next unless names.include?(name)
            ref = xml(File.join(owner, folder, file)).elements["LaunchAction/BuildableProductRunnable/BuildableReference"]
            location = ref && ref.attributes["ReferencedContainer"].to_s.delete_prefix("container:")
            project = location && File.expand_path(location, File.dirname(owner))
            project = File.realpath(project) if project && File.directory?(project)
            definitions[name] << (ref && [project, ref.attributes["BlueprintIdentifier"]])
          end
        rescue Errno::ENOENT
          next
        end
      end

      names.grep(String).uniq.each do |name|
        next if name.empty? || name.match?(/[[:cntrl:]]/)
        # 没有显式定义时，自动 Scheme 使用同名 Target。
        entries = definitions.fetch(name) { targets[name] }.uniq
        puts name if entries.one? && apps[entries.first]
      end
    ' -- "$kind" "$container"
}

ios_prepare_project() {
    local root="$1" item choice scheme_list level index result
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
        scheme_list="$(ios_list_app_schemes "${IOS_PROJECT_ARGS[@]}")" || return $?
        if [[ -z "$scheme_list" ]]; then
            print -u2 -r -- '✖ 当前 Xcode 工程没有可运行的 iOS App Scheme。请在 Xcode 中检查 Scheme 的 Run 目标。'
            return 1
        fi
        schemes=("${(@f)scheme_list}")
        result=0
        choice="$(ios_choose '选择运行或打包的 App Scheme' "$level" "${schemes[@]}")" || result=$?
        (( result != 20 && result != 21 )) || continue
        (( result == 0 )) || return "$result"
        typeset -g IOS_SCHEME="$choice"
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
