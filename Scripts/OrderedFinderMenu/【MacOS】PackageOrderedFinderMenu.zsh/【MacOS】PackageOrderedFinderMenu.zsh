#!/bin/zsh
# shell: zsh
# 用途：为 Finder 联合菜单构建并临时签名双架构 App。
# 入口：管理器传入空暂存目录的绝对路径。仅写该目录，不登记或启用扩展。

readonly ORDERED_MENU_SOURCE_DIR="${0:A:h:h}"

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
  # 同一个无窗口宿主按需处理组名点击，业务动作继续交给各自的模块。
  local architecture=""
  for architecture in arm64 x86_64; do
    /usr/bin/xcrun swiftc -target "${architecture}-apple-macosx12.0" -swift-version 5 -O -parse-as-library \
      "$source_dir/FinderGroupClicks.swift" -o "$stage/JobsOrderedFinderMenu.$architecture" || return $?
  done
  /usr/bin/xcrun lipo -create "$stage/JobsOrderedFinderMenu.arm64" "$stage/JobsOrderedFinderMenu.x86_64" \
    -output "$app/Contents/MacOS/JobsOrderedFinderMenu" || return $?
  /bin/rm -f "$stage/JobsOrderedFinderMenu.arm64" "$stage/JobsOrderedFinderMenu.x86_64" || return $?
  /usr/bin/codesign --force --sign - --entitlements "$source_dir/FinderSync.entitlements" "$plugin" || return $?
  /usr/bin/codesign --force --sign - "$app" || return $?
  /usr/bin/codesign --verify --deep --strict "$app"
}

main() {
  (( $# == 1 )) || return 2
  package_app "$1"
}

main "$@"
