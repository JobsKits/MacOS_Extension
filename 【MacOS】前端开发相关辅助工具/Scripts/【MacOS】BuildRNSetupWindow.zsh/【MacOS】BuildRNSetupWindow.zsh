#!/bin/zsh
# 内部构建入口。仓内只维护 Flutter 的公共窗口，独立包从 Resources 构建。
typeset -r RN_SETUP_DIR="${0:A:h}"
typeset -r RN_SETUP_SHARED="${RN_SETUP_DIR:h:h:h}/【MacOS】Flutter 工具/Scripts"
typeset -r RN_SETUP_MIRROR="$RN_SETUP_DIR/Resources/Scripts"
typeset -r RN_SETUP_BUILDER="【MacOS】BuildSetupWindow.zsh/【MacOS】BuildSetupWindow.zsh"
typeset -ra RN_SETUP_ASSETS=(
    terminal.html xterm.js xterm.css xterm.LICENSE xterm.source.json
    addon-fit.js addon-fit.LICENSE addon-fit.source.json
)

# 只在显式同步时写入独立包，第三方资源连同来源及许可证原样复制。
rn_setup_mirror() {
    local mode="$1" item=""
    local -a files=("$RN_SETUP_BUILDER" Tools/SetupProjectWindow.swift Tools/SetupVersion.json)
    for item in "${RN_SETUP_ASSETS[@]}"; do
        files+=("Tools/SetupGUIAssets/$item")
    done
    for item in "${files[@]}"; do
        if [[ "$mode" == --sync ]]; then
            /bin/mkdir -p "$RN_SETUP_MIRROR/${item:h}"
            /bin/cp -p "$RN_SETUP_SHARED/$item" "$RN_SETUP_MIRROR/$item"
        fi
        /usr/bin/cmp "$RN_SETUP_SHARED/$item" "$RN_SETUP_MIRROR/$item"
    done
}

# 在 Xcode 临时目录构建，宿主只携带签名后的窗口和运行资源。
rn_setup_build() {
    local source_root="$RN_SETUP_MIRROR" item=""
    [[ -f "$RN_SETUP_SHARED/$RN_SETUP_BUILDER" ]] && source_root="$RN_SETUP_SHARED"
    local support="${TARGET_BUILD_DIR:?}/${UNLOCALIZED_RESOURCES_FOLDER_PATH:?}/Support"
    local stage="${TEMP_DIR:?}/RNSetup"
    /bin/mkdir -p "$stage/Tools" "$support/SetupGUIAssets"
    SRCROOT="${source_root:h}" TARGET_BUILD_DIR="$stage" UNLOCALIZED_RESOURCES_FOLDER_PATH=. \
        /bin/zsh "$source_root/$RN_SETUP_BUILDER"
    /bin/mv -f "$stage/Tools/JobsFlutterSetup" "$support/JobsRNSetup"
    /bin/cp -p "$source_root/Tools/SetupVersion.json" "$support/"
    for item in "${RN_SETUP_ASSETS[@]}"; do
        /bin/cp -p "$source_root/Tools/SetupGUIAssets/$item" "$support/SetupGUIAssets/"
    done
}

main() {
    setopt LOCAL_OPTIONS ERR_EXIT NO_UNSET PIPE_FAIL
    case "${1:-}" in
        --sync|--check) rn_setup_mirror "$1" ;; # 从公共源同步或逐项校验。
        '') rn_setup_build ;; # Xcode 构建阶段不修改源码。
        *) return 2 ;;
    esac
}
main "$@"
