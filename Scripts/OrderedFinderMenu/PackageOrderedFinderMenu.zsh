#!/bin/zsh
# shell: zsh
# 生成签名的 Finder 菜单协调 App，交给联合管理器的部署事务。此脚本只写指定的构建暂存目录。

readonly ORDERED_MENU_SOURCE_DIR="${0:A:h}"

package_app() {
  local stage="$1" source_dir="$ORDERED_MENU_SOURCE_DIR" app="" plugin="" executable=""
  [[ "$stage" == /* && -d "$stage" && ! -L "$stage" && "$stage" == "${stage:A}" ]] || return 2
  app="$stage/JobsOrderedFinderMenu.app"
  plugin="$app/Contents/PlugIns/JobsOrderedFinderMenuFinderSync.appex"
  executable="$stage/JobsOrderedFinderMenuFinderSync"
  [[ ! -e "$app" && ! -L "$app" ]] || return 2

  /usr/bin/xcrun swift "$source_dir/BuildOrderedFinderMenu.swift" \
    --workspace "${source_dir:h:h}" --build-dir "$stage" --sources "$source_dir" || return $?
  /bin/mkdir -p "$app/Contents/MacOS" "$plugin/Contents/MacOS" || return $?
  /bin/mv "$executable" "$plugin/Contents/MacOS/JobsOrderedFinderMenuFinderSync" || return $?
  /bin/cp "$source_dir/FinderSync.Info.plist" "$plugin/Contents/Info.plist" || return $?
  /bin/cp "$source_dir/Host.Info.plist" "$app/Contents/Info.plist" || return $?
  # LaunchServices 使用宿主身份登记 appex。业务仍由独立宿主执行。
  printf '%s\n' '#!/bin/zsh' 'exit 0' > "$app/Contents/MacOS/JobsOrderedFinderMenu" || return $?
  /bin/chmod 755 "$app/Contents/MacOS/JobsOrderedFinderMenu" || return $?
  /usr/bin/codesign --force --sign - --entitlements "$source_dir/FinderSync.entitlements" "$plugin" || return $?
  /usr/bin/codesign --force --sign - "$app" || return $?
  /usr/bin/codesign --verify --deep --strict "$app"
}

main() {
  (( $# == 1 )) || return 2
  package_app "$1"
}

main "$@"
