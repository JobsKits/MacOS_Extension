#!/bin/zsh
# 公开管理入口。完整检出使用统一面板，单独复制的工具包可独立安装或卸载。

launch_frontend_manager() {
  local package="${${${${funcsourcetrace[1]:-}%:*}:-$0}:A:h}" root="" manager=""
  root="${package:h}"
  manager="$root/Scripts/【MacOS】ManageFinderExtensions.zsh/【MacOS】ManageFinderExtensions.zsh"
  if [[ -f "$manager" && ! -L "$manager" && -f "$root/Scripts/SelectFinderExtensionFeatures.swift" ]]; then
    exec /bin/zsh "$manager" --scope frontend-rn,frontend-android,frontend-harmony,frontend-web,frontend-uniapp "$@"
  fi
  exec /bin/zsh "$package/Scripts/【MacOS】ManageFrontendTools.zsh/【MacOS】ManageFrontendTools.zsh" "$@"
}

main() {
  launch_frontend_manager "$@" # 打开统一面板或转交本包独立管理器。
}
main "$@"
