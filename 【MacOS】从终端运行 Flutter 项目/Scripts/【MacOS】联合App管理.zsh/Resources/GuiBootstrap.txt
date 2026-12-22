#!/bin/zsh
# 脚本自述：
# - 脚本名称：FinderManagerGUI.zsh（管理面板启动支持库）。
# - 核心用途：校验并启动独立工程的面板成品，也支持按需编译缓存面板。
# - 影响范围：仅当前工程或明确缓存目录中的面板二进制与 App，不执行扩展安装、登记或删除。
# - 运行提示：由管理入口 source；隐私授权须用户在系统设置中操作，不自动更改授权。
# shell: zsh

# JOBS_SOURCE_LAYOUT_V1：源码同名包装与发布旧平铺目录分别解析，不改变运行时资源名。
# 保留实际文件路径；只有源码同名包装才向上还原原资源目录。
jobs_layout_directory() {
  local file="${1:A}" directory="${1:A:h}" levels="${2:-0}"
  [[ "${directory:t}" != "${file:t}" ]] || directory="${directory:h}"
  while (( levels > 0 )); do
    directory="${directory:h}"
    levels=$((levels - 1))
  done
  print -r -- "$directory"
}
# 只取内容，不把源目录、文件名或时间戳写入缓存凭据。
jobs_manager_digest() {
  local digest
  [[ -f "$1" && ! -L "$1" ]] || return 1
  digest="$(/usr/bin/shasum -a 256 < "$1")" || return 1
  print -r -- "${digest%% *}"
}
# 旧缓存没有凭据时只重编一次。源码与产物必须同时匹配。
jobs_manager_cache_matches() {
  local binary="$1" stamp="$1.sha256" actual
  [[ -x "$binary" && -f "$stamp" && ! -L "$stamp" ]] || return 1
  actual="$(jobs_manager_digest "$binary")" || return 1
  [[ "$(<"$stamp")" == "$2 $actual" ]]
}
# 在暂存文件编译，编译或复核失败时保留原缓存。
jobs_manager_compile_panel() {
  local source="$1" binary="$2" source_hash="$3" stage temporary launch_log compiled_hash result=0
  /bin/mkdir -p "${binary:h}" || return 1
  launch_log="$(/usr/bin/mktemp "${TMPDIR:-/tmp}/JobsFinderManagerLaunch.XXXXXXXX")" || return 1
  stage="$(/usr/bin/mktemp -d "${binary}.XXXXXXXX")" || {
    jobs_manager_launch_error '无法创建面板暂存目录' "${binary:h}"
    /bin/rm -f "$launch_log"
    return 1
  }
  temporary="$stage/panel"
  {
    /usr/bin/xcrun swiftc -O "$source" -o "$temporary" > "$launch_log" 2>&1 || result=$?
    if (( result != 0 )); then
      jobs_manager_launch_error '管理面板编译失败，请检查 Xcode 命令行工具。启动日志' "$launch_log"
      return "$result"
    fi
    compiled_hash="$(jobs_manager_digest "$temporary")" || return 1
    [[ -x "$temporary" && "$(jobs_manager_digest "$source")" == "$source_hash" ]] || return 1
    print -r -- "$source_hash $compiled_hash" > "$temporary.sha256" &&
      /bin/mv -f "$temporary" "$binary" &&
      /bin/mv -f "$temporary.sha256" "$binary.sha256" &&
      jobs_manager_cache_matches "$binary" "$source_hash" || return 1
    /bin/rm -f "$launch_log"
  } always {
    /bin/rm -f "$temporary" "$temporary.sha256"
    /bin/rmdir "$stage"
  }
}
# 公开面板与同步选择器使用同一份缓存，检查失败不能继续执行旧版本。
jobs_manager_prepare_panel_binary() {
  local source="$1" binary="$2" cache_dir="${2:h}" source_hash
  if [[ -L "$cache_dir" || -L "$binary" || -L "$binary.sha256" || -d "$binary" || -d "$binary.sha256" ]]; then
    jobs_manager_launch_error '管理面板缓存路径异常，保留原有文件。' "$cache_dir"
    return 1
  fi
  source_hash="$(jobs_manager_digest "$source")" || return 1
  jobs_manager_cache_matches "$binary" "$source_hash" ||
    jobs_manager_compile_panel "$source" "$binary" "$source_hash"
}
# 启动失败时在桌面显示错误，详情保留在本次启动日志中。
jobs_manager_launch_error() {
  local message="$1" details="${2:-}"
  print -u2 -r -- "$message${details:+：$details}"
  /usr/bin/osascript - "$message" "$details" <<'APPLESCRIPT'
on run arguments
  display alert "Finder 扩展管理器无法启动" message ((item 1 of arguments) & return & (item 2 of arguments)) as critical buttons {"好"} default button "好"
end run
APPLESCRIPT
  return 1
}
# 固定身份和执行入口才属于本工具，避免覆盖缓存目录中的同名第三方 App。
jobs_manager_gui_app_is_owned() {
  local app="$1"
  [[ -d "$app" && ! -L "$app" && ! -L "$app/Contents" &&
     -f "$app/Contents/Info.plist" && ! -L "$app/Contents/Info.plist" &&
     -d "$app/Contents/MacOS" && ! -L "$app/Contents/MacOS" &&
     -x "$app/Contents/MacOS/JobsFinderManager" && ! -L "$app/Contents/MacOS/JobsFinderManager" &&
     "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist" 2>/dev/null)" == com.jobs.finderextensions.managementpanel &&
     "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$app/Contents/Info.plist" 2>/dev/null)" == JobsFinderManager ]]
}
# 使用系统标准 ad-hoc 签名；不自定义授权需求、不修改系统隐私数据库。
jobs_manager_sign_gui_app() {
  /usr/bin/codesign --force --sign - "$1"
}
# 包内执行文件和资源都须通过验证，不能复用残缺或已被修改的缓存 App。
jobs_manager_verify_gui_app() {
  /usr/bin/codesign --verify --deep --strict "$1"
}
# 图标随部署库打包，只接受本地普通 ICNS 文件，不读取外部链接资源。
jobs_manager_gui_icon_is_valid() {
  local icon="$1"
  [[ -f "$icon" && -r "$icon" && ! -L "$icon" && "$icon" == *.icns &&
     "$(/usr/bin/head -c 4 "$icon")" == icns ]]
}
# 在私有暂存目录内装配固定身份，签名成功前不触碰已有 App。
jobs_manager_stage_gui_app() {
  local binary="$1" app="$2" source_hash="$3" icon="${4:-}" icon_hash="${5:-}"
  [[ -z "$icon" ]] || jobs_manager_gui_icon_is_valid "$icon" || return 1
  /bin/mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" || return 1
  /bin/cp -p "$binary" "$app/Contents/MacOS/JobsFinderManager" &&
  /bin/chmod 755 "$app/Contents/MacOS/JobsFinderManager" || return 1
  /bin/cat > "$app/Contents/Info.plist" <<'GUI_HOST_PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>com.jobs.finderextensions.managementpanel</string><key>CFBundleName</key><string>Jobs右键菜单管理面板</string><key>CFBundleDisplayName</key><string>Jobs右键菜单管理面板</string><key>CFBundleExecutable</key><string>JobsFinderManager</string><key>CFBundlePackageType</key><string>APPL</string><key>CFBundleVersion</key><string>1</string><key>LSUIElement</key><true/><key>NSAppleEventsUsageDescription</key><string>用于按用户操作在终端查看扩展管理日志。</string></dict></plist>
GUI_HOST_PLIST
  print -r -- "$source_hash" > "$app/Contents/Resources/BinarySource.sha256" || return 1
  if [[ -n "$icon" ]]; then
    /bin/cp -p "$icon" "$app/Contents/Resources/JobsFinderManager.icns" &&
    /usr/libexec/PlistBuddy -c 'Add :CFBundleIconFile string JobsFinderManager.icns' "$app/Contents/Info.plist" &&
    print -r -- "$icon_hash" > "$app/Contents/Resources/IconSource.sha256" || return 1
  fi
  jobs_manager_sign_gui_app "$app" >&2 && jobs_manager_verify_gui_app "$app" >&2
}
# 内容未变时保留稳定 App；新版本完整签名后才原子发布，失败恢复旧 App。
jobs_manager_prepare_gui_app() {
  local binary="$1" cache_dir="${2:A}" icon="${3:-}" app="" source_hash="" icon_hash="" icon_matches=1 stage="" lock="" result=0
  [[ -f "$binary" && -x "$binary" && ! -L "$binary" && -d "$cache_dir" && ! -L "$cache_dir" ]] || return 1
  if [[ -n "$icon" ]]; then
    jobs_manager_gui_icon_is_valid "$icon" || { print -u2 -r -- "管理面板图标缺失、无效或为链接：$icon"; return 1; }
    icon_hash="$(jobs_manager_digest "$icon")" || return 1
    [[ ${#icon_hash} == 64 ]] || return 1
  fi
  app="$cache_dir/Jobs右键菜单管理面板.app"
  if [[ -e "$app" || -L "$app" ]]; then
    jobs_manager_gui_app_is_owned "$app" || { print -u2 -r -- "拒绝覆盖非自有管理 App：$app"; return 1; }
  fi
  source_hash="$(jobs_manager_digest "$binary")" || return 1
  [[ ${#source_hash} == 64 ]] || return 1
  if [[ -n "$icon" ]]; then
    [[ -f "$app/Contents/Resources/IconSource.sha256" && ! -L "$app/Contents/Resources/IconSource.sha256" &&
       "$(<"$app/Contents/Resources/IconSource.sha256")" == "$icon_hash" &&
       -f "$app/Contents/Resources/JobsFinderManager.icns" && ! -L "$app/Contents/Resources/JobsFinderManager.icns" &&
       "$(jobs_manager_digest "$app/Contents/Resources/JobsFinderManager.icns")" == "$icon_hash" &&
       "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIconFile' "$app/Contents/Info.plist" 2>/dev/null)" == JobsFinderManager.icns ]] || icon_matches=0
  fi
  if [[ -f "$app/Contents/Resources/BinarySource.sha256" && ! -L "$app/Contents/Resources/BinarySource.sha256" &&
        "$(<"$app/Contents/Resources/BinarySource.sha256")" == "$source_hash" && "$icon_matches" == 1 ]] && jobs_manager_verify_gui_app "$app" 2>/dev/null; then
    print -r -- "$app"
    return 0
  fi
  lock="$cache_dir/.JobsFinderManagerHost.lock"
  /bin/mkdir "$lock" 2>/dev/null || { print -u2 -r -- "管理面板 App 正在准备，请稍后重试：$lock"; return 1; }
  stage="$(/usr/bin/mktemp -d "$cache_dir/.JobsFinderManagerHost.XXXXXXXX")" || { /bin/rmdir "$lock"; return 1; }
  print -u2 -r -- "来源：本地面板缓存 $binary"
  print -u2 -r -- "目标：可授权原生管理 App $app"
  jobs_manager_stage_gui_app "$binary" "$stage/Jobs右键菜单管理面板.app" "$source_hash" "$icon" "$icon_hash" || result=$?
  if (( ! result )) && [[ -e "$app" || -L "$app" ]]; then
    jobs_manager_gui_app_is_owned "$app" && /bin/mv "$app" "$stage/previous.app" || result=1
  fi
  if (( ! result )); then
    /bin/mv "$stage/Jobs右键菜单管理面板.app" "$app" || result=1
    if (( result )) && [[ -d "$stage/previous.app" ]]; then
      if ! /bin/mv "$stage/previous.app" "$app"; then
        print -u2 -r -- "管理面板恢复失败，原 App 保留：$stage/previous.app"
        return 1
      fi
    fi
  fi
  /bin/rm -r -- "$stage" || result=1
  /bin/rmdir "$lock" || result=1
  (( ! result )) || return "$result"
  print -r -- "$app"
}
# GUI 通过 LaunchServices 建立独立进程身份；联合快照监督层可等待实际面板退出。
jobs_manager_open_gui_app() {
  local app="$1" wait_for_exit="$2"
  shift 2
  local open_arguments=(-n)
  [[ "$wait_for_exit" != 1 ]] || open_arguments+=(-W)
  /usr/bin/open "${open_arguments[@]}" --env "JOBS_FINDER_RESPONSIBLE_APP=$app" "$app" --args "$@"
}
# 校验签名内的两份源文件指纹，避免复制目录或切换版本后仅凭时间戳误用旧面板。
jobs_manager_project_app_matches() {
  local app="$1" source="$2" icon="$3"
  local main="${app:h}/FinderManagerProject/FinderManagerProject.swift"
  local resources="$app/Contents/Resources"
  [[ -f "$main" && ! -L "$main" && ! -L "$source" && ! -L "${app:h}" &&
     -f "$resources/PanelSource.sha256" && ! -L "$resources/PanelSource.sha256" ]] &&
    jobs_manager_gui_app_is_owned "$app" &&
    jobs_manager_verify_gui_app "$app" 2>/dev/null &&
    /usr/bin/cmp -s "$icon" "$resources/JobsFinderManager.icns" &&
    /usr/bin/cmp -s "$resources/PanelSource.sha256" <(/usr/bin/shasum -a 256 < "$source" && /usr/bin/shasum -a 256 < "$main")
}
# 从同名 App 进入后台会话，首次编译失败也通过 GUI 告知用户。
jobs_launch_finder_manager_gui() {
  local entry="$1" scope="$2" action="${3:-install}" gui_session="${4:-0}"
  local entry_dir="$(jobs_layout_directory "$1" 1)" source="" binary=""
  local cache_dir="${JOBS_FINDER_MANAGER_CACHE_DIR:-$entry_dir/work}"
  [[ "$cache_dir" == /* ]] || { jobs_manager_launch_error '管理面板缓存目录必须是绝对路径。' "$cache_dir"; return 1; }
  local native="$entry_dir/管理面板/JobsFinderManager.app" host_app=""
  if [[ -f "$entry_dir/管理面板/SelectFinderExtensionFeatures.swift" ]]; then
    source="$entry_dir/管理面板/SelectFinderExtensionFeatures.swift"
    binary="$cache_dir/SelectFinderExtensionFeatures"
  elif [[ -f "$entry_dir/Scripts/SelectFinderExtensionFeatures.swift" ]]; then
    source="$entry_dir/Scripts/SelectFinderExtensionFeatures.swift"
    binary="$cache_dir/SelectFinderExtensionFeatures"
  else
    source="$entry_dir/Scripts/ManagementPanel.swift"
    binary="$cache_dir/ManagementPanel"
  fi
  [[ -f "$source" && ! -L "$source" ]] || { jobs_manager_launch_error '缺少随包的管理面板源码。' "$source"; return 1; }
  local icon="$entry_dir/Scripts/【MacOS】AppDeployment.zsh/Resources/JobsFinderManager.icns"
  jobs_manager_gui_icon_is_valid "$icon" || { jobs_manager_launch_error '缺少有效的随包管理面板图标。' "$icon"; return 1; }
  if [[ "$gui_session" == 1 && -z "${JOBS_FINDER_MANAGER_CACHE_DIR:-}" && "${source:h}" == "${native:h}" ]] &&
     jobs_manager_project_app_matches "$native" "$source" "$icon"; then
    host_app="$native"
  else
    jobs_manager_prepare_panel_binary "$source" "$binary" || return $?
  fi
  local arguments=(--manager "$entry" --action "$action" --install-location "${JOBS_FINDER_INSTALL_LOCATION:-build}")
  if [[ "${JOBS_FINDER_CLEANUP_BUILD_PRODUCTS:-0}" == 1 ]]; then
    arguments+=(--cleanup-build-products)
  else
    arguments+=(--no-cleanup-build-products)
  fi
  [[ -z "$scope" ]] || arguments+=(--scope "$scope")
  if [[ -z "$host_app" ]]; then
    host_app="$(jobs_manager_prepare_gui_app "$binary" "$cache_dir" "$icon")" || {
      jobs_manager_launch_error '无法准备可授权的管理面板 App，原缓存 App 已保留。' "$cache_dir"
      return 1
    }
  fi
  export JOBS_FINDER_RESPONSIBLE_APP="$host_app"
  if [[ "$gui_session" == 1 ]]; then
    jobs_manager_open_gui_app "$host_app" "${JOBS_FINDER_GUI_WAIT:-0}" "${arguments[@]}" || {
      local launch_status=$?
      jobs_manager_launch_error '无法启动管理面板 App。' "$host_app"
      return "$launch_status"
    }
    return 0
  fi
  # 内部兼容调用需要同步标准输出及真实退出码，不改变原有选择器合同。
  exec "$host_app/Contents/MacOS/JobsFinderManager" "${arguments[@]}"
}
