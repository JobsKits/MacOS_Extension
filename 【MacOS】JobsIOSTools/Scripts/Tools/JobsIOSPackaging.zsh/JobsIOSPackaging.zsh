#!/bin/zsh
# 用途：按选定 iOS 设备打包，真机通过 Xcode 归档并导出 IPA，模拟器生成 .app.zip。
# 影响：构建写入本次独立工作目录，验收后将产物复制到用户指定目录。Ctrl+C 或输入结束可取消。

ios_package_absolute_path() {
    local value="$1"
    case "$value" in
        '~') value="$HOME" ;;
        '~/'*) value="$HOME/${value#'~/'}" ;;
        /*) ;;
        *) value="$IOS_PROJECT_ROOT/$value" ;;
    esac
    print -r -- "$value"
}

ios_package_normalize_directory() {
    local raw="$1" value token
    local -a words
    [[ -n "$raw" && "$raw" != *[[:cntrl:]]* ]] || return 1
    value="$(ios_package_absolute_path "$raw")"
    if [[ ! -e "$value" && ! -L "$value" ]]; then
        # Finder 拖入可能转义空格和引号，只拆词和解引号，从不执行输入。
        words=("${(@z)raw}")
        if (( ${#words} == 1 )); then
            token="${(Q)words[1]}"
            [[ -n "$token" && "$token" != *[[:cntrl:]]* ]] || return 1
            value="$(ios_package_absolute_path "$token")"
        else
            # 手输路径允许普通空格。多个拖入的绝对路径需要逐个选择。
            for token in "${words[@]:1}"; do
                token="${(Q)token}"
                [[ "$token" != /* && "$token" != '~/'* ]] || return 1
            done
        fi
    fi
    [[ -d "$value" || ( ! -e "$value" && ! -L "$value" ) ]] || return 1
    print -r -- "${value:A}"
}

ios_package_ask_directory() {
    local desktop prompt answer normalized
    desktop="$(/usr/bin/osascript -e 'POSIX path of (path to desktop folder from user domain)' 2>/dev/null)" || desktop="$HOME/Desktop"
    desktop="${desktop%/}"
    prompt="输入或拖入一个产物目录，回车使用系统桌面（$desktop）。Ctrl+C 取消："
    while true; do
        if [[ -t 0 && -t 2 && -n "${TERM:-}" && "$TERM" != dumb && -z "${NO_COLOR+x}" && "${PLAIN_OUTPUT:-0}" != 1 ]]; then
            printf '\033[1;31m%s\033[0m ' "$prompt" >&2
        else
            printf '%s ' "$prompt" >&2
        fi
        IFS= read -r answer || return 130
        if normalized="$(ios_package_normalize_directory "${answer:-$desktop}")"; then
            print -r -- "$normalized"
            return 0
        fi
        print -u2 -r -- '✖ 请输入一个目录路径。文件、失效的链接及多个拖入路径无法使用。'
    done
}

ios_package_build_logged() {
    local log="$1"
    shift
    local -a stage_codes
    "$@" 2>&1 | /usr/bin/tee -a "$log"
    stage_codes=("${pipestatus[@]}")
    (( stage_codes[1] == 0 )) || return "${stage_codes[1]}"
    return "${stage_codes[2]}"
}

ios_package_simulator() {
    local work="$1" app
    local -a arguments=(
        "${IOS_PROJECT_ARGS[@]}"
        -scheme "$IOS_SCHEME"
        -sdk iphonesimulator
        -destination "platform=iOS Simulator,id=$IOS_DEVICE_ID"
        -destination-timeout 10
        -derivedDataPath "$work/DerivedData"
        CODE_SIGNING_ALLOWED=NO
    )
    print -r -- "正在构建模拟器 App（$IOS_DEVICE_NAME）"
    ios_package_build_logged "$work/build.log" ios_xcodebuild "${arguments[@]}" build || return $?
    ios_xcodebuild "${arguments[@]}" -showBuildSettings -json > "$work/settings.json" || return $?
    app="$(ios_app_path iphonesimulator "$work/settings.json")" || return $?
    if [[ "${app:A}" != "$work/"* || ! -d "$app" || ! -f "$app/Info.plist" ]]; then
        print -u2 -r -- "✖ 未在本次构建目录找到可打包的模拟器 App：$app"
        return 1
    fi
    IOS_PACKAGE_ARTIFACT="$work/${app:t}.zip"
    /usr/bin/ditto -c -k --keepParent "$app" "$IOS_PACKAGE_ARTIFACT"
}

ios_package_export_method() {
    local help_output
    help_output="$(LC_ALL=C ios_xcodebuild -help 2>&1)" || return $?
    /usr/bin/awk '
        $1 == "method" && $2 == ":" { found = 1; next }
        found && NF {
            if ($0 ~ /(^|[^[:alnum:]_-])debugging([^[:alnum:]_-]|$)/) print "debugging"
            else if ($0 ~ /(^|[^[:alnum:]_-])development([^[:alnum:]_-]|$)/) print "development"
            else exit 1
            exit
        }
        END { if (!found) exit 1 }
    ' <<< "$help_output"
}

ios_package_verify_device_profile() {
    local work="$1" ipa="$2" provisioned_devices
    local -a apps
    /usr/bin/ditto -x -k "$ipa" "$work/verify" || return $?
    apps=("$work/verify/Payload/"*.app(N/))
    if (( ${#apps} != 1 )) || [[ ! -f "${apps[1]}/embedded.mobileprovision" ]]; then
        print -u2 -r -- '✖ 导出的 IPA 缺少主 App 或其签名描述文件。'
        return 1
    fi
    /usr/bin/security cms -D -i "${apps[1]}/embedded.mobileprovision" -o "$work/provisioning.plist" || return $?
    provisioned_devices="$(/usr/bin/plutil -extract ProvisionedDevices json -o - "$work/provisioning.plist")" || return $?
    if ! /usr/bin/grep -Fqi -- "\"$IOS_DEVICE_ID\"" <<< "$provisioned_devices"; then
        print -u2 -r -- "✖ 导出的描述文件没有包含所选设备 $IOS_DEVICE_NAME。请在 Xcode 核对签名 Team、证书与设备登记。"
        return 1
    fi
}

ios_package_device() {
    local work="$1" method
    local archive="$work/Project.xcarchive" options="$work/ExportOptions.plist"
    local -a products
    method="$(ios_package_export_method)" && [[ -n "$method" ]] || {
        print -u2 -r -- '✖ 当前 Xcode 未报告支持的本地开发签名导出方式。'
        return 1
    }
    /usr/bin/plutil -create xml1 "$options" &&
        /usr/bin/plutil -insert method -string "$method" "$options" &&
        /usr/bin/plutil -insert destination -string export "$options" || return $?

    print -r -- "正在归档真机 App（$IOS_DEVICE_NAME）"
    ios_package_build_logged "$work/build.log" ios_xcodebuild "${IOS_PROJECT_ARGS[@]}" \
        -scheme "$IOS_SCHEME" -sdk iphoneos -destination "platform=iOS,id=$IOS_DEVICE_ID" \
        -destination-timeout 10 -derivedDataPath "$work/DerivedData" -archivePath "$archive" archive || return $?
    print -r -- "正在将归档导出为开发签名 IPA（$method）"
    ios_package_build_logged "$work/build.log" ios_xcodebuild -exportArchive \
        -archivePath "$archive" -exportPath "$work/export" -exportOptionsPlist "$options" || return $?
    products=("$work/export/"*.ipa(N.))
    if (( ${#products} != 1 )) || [[ ! -s "${products[1]}" ]]; then
        print -u2 -r -- '✖ 本次 Xcode 导出没有生成唯一的非空 IPA。'
        return 1
    fi
    ios_package_verify_device_profile "$work" "${products[1]}" || return $?
    IOS_PACKAGE_ARTIFACT="${products[1]}"
}

ios_package_finish() {
    local result="$1" work="$2" output="$3"
    if (( result != 0 )); then
        if [[ -n "$output" ]]; then
            /bin/rm -f -- "$output/.partial"
            /bin/rmdir -- "$output" 2>/dev/null
        fi
        print -u2 -r -- "本次打包未完成，构建现场：$work"
    else
        /bin/rm -rf -- "$work"
    fi
    return "$result"
}

jobs_ios_package_project() (
    local output_root output="" work timestamp final
    local IOS_PACKAGE_ARTIFACT=""
    ios_choose_device package || return $?
    print -r -- "打包项目：$IOS_PROJECT_ROOT"
    print -r -- "打包 Scheme：$IOS_SCHEME"
    print -r -- "目标设备：$IOS_DEVICE_NAME"
    if [[ "$IOS_DEVICE_KIND" == device ]]; then
        print -r -- '产物为开发签名 IPA，使用当前工程和本机已有的签名资源。'
    else
        print -r -- '产物为可解压并安装到兼容模拟器的 .app.zip。'
    fi
    output_root="$(ios_package_ask_directory)" || return $?
    # 写目标之前先验证其可用，构建数据则放本机临时目录。
    /bin/mkdir -p -- "$output_root" || return $?
    if [[ ! -d "$output_root" || ! -w "$output_root" || ! -x "$output_root" ]]; then
        print -u2 -r -- "✖ 产物目录无法写入：$output_root"
        return 1
    fi
    work="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/JobsIOSPackaging.XXXXXXXX")" || return $?
    work="${work:A}"
    trap 'ios_package_finish "$?" "$work" "$output"' EXIT
    trap 'exit 129' HUP
    trap 'exit 130' INT
    trap 'exit 143' TERM

    if [[ "$IOS_DEVICE_KIND" == device ]]; then
        ios_package_device "$work" || return $?
    else
        ios_package_simulator "$work" || return $?
    fi
    if [[ ! -s "$IOS_PACKAGE_ARTIFACT" ]] || ! /usr/bin/unzip -tq "$IOS_PACKAGE_ARTIFACT" >> "$work/build.log"; then
        print -u2 -r -- '✖ 压缩包完整性校验失败。'
        return 1
    fi
    timestamp="$(/bin/date +%Y%m%d-%H%M%S)" || return $?
    output="$(/usr/bin/mktemp -d "$output_root/iOS-$IOS_DEVICE_KIND-$timestamp.XXXXXXXX")" || return $?
    final="$output/${IOS_PACKAGE_ARTIFACT:t}"
    /bin/cp -p -- "$IOS_PACKAGE_ARTIFACT" "$output/.partial" &&
        /usr/bin/cmp -s "$IOS_PACKAGE_ARTIFACT" "$output/.partial" &&
        /bin/mv -- "$output/.partial" "$final" || return $?
    if [[ -t 1 && -n "${TERM:-}" && "$TERM" != dumb && -z "${NO_COLOR+x}" && "${PLAIN_OUTPUT:-0}" != 1 ]]; then
        printf '\033[1;32m✔ 打包完成\033[0m %s\n' "$final"
    else
        print -r -- "✔ 打包完成 $final"
    fi
)
