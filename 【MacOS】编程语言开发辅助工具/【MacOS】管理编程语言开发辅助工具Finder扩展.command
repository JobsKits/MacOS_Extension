#!/bin/zsh
# 公开管理入口。完整检出使用统一面板，单独复制的工具包可独立安装或卸载。

launch_language_manager() {
  local package="${${${${funcsourcetrace[1]:-}%:*}:-$0}:A:h}" root="" manager=""
  root="${package:h}"
  manager="$root/Scripts/【MacOS】ManageFinderExtensions.zsh/【MacOS】ManageFinderExtensions.zsh"
  # 单项入口的范围固定，外部参数不能改成其它扩展。
  if (( ${argv[(I)--scope]} )); then
    print -u2 '此入口仅管理编程语言工具。'
    return 2
  fi
  if [[ -f "$manager" && ! -L "$manager" && -f "$root/Scripts/SelectFinderExtensionFeatures.swift" ]]; then
    exec /bin/zsh "$manager" --scope language-rust,language-java,language-go,language-cpp,language-c,language-ruby,language-python "$@"
  fi
  exec /bin/zsh "$package/Scripts/【MacOS】ManageLanguageTools.zsh/【MacOS】ManageLanguageTools.zsh" "$@"
}

main() {
  launch_language_manager "$@" # 打开统一面板或转交本包独立管理器。
}
main "$@"
