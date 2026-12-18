#!/bin/zsh
# 脚本自述：构建、登记或移除本包 Finder 扩展，保留业务项目；不触发任何项目操作。
# shell: zsh

# 只渲染首屏，后续交互和业务日志沿用各自样式。
jobs_intro_text() {
  if [[ -t 1 && -n "${TERM:-}" && "$TERM" != dumb && -z "${NO_COLOR+x}" &&
        "${PLAIN_OUTPUT:-0}" != 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]]; then
    printf '\033[0;32m%s\033[0m\n' "$@"
  else
    print -rl -- "$@"
  fi
}
show_manager_intro() {
  jobs_intro_text '前端开发辅助工具 · Finder 扩展管理'
  jobs_intro_text '1、可分别安装或卸载 RN、Android、鸿蒙、Web 和 uni-app 的右键菜单子项。'
  jobs_intro_text '2、只处理本包的构建产物、Finder 登记和菜单开关。Ctrl+C 可取消。'
}

select_operation() {
  local selected=""
  if (( $# == 0 )); then
    [[ -t 0 ]] || return 2
    print -r -- '输入 i 安装 / 更新，u 卸载。回车取消。'
    IFS= read -r selected || return 10
    case "$selected" in
      i) operation=install ;;
      u) operation=uninstall ;;
      '') return 10 ;;
      *) return 2 ;;
    esac
    print -r -- '输入项目类型和动作，例如 rn-run,web-build。只输入类型则包含其全部动作。回车取消。'
    print -r -- '类型：rn,android,harmony,web,uniapp。动作：configure,run,build,pull,export,import,upgrade,automation,doctor,clean。'
    print -r -- 'rn-configure 同时管理「一键配置 RN 项目」和「配置开发环境」。'
    print -r -- '鸿蒙另可输入 harmony-open-deveco 安装或卸载「用 DevEco-Studio 打开」。'
    IFS= read -r selected || return 10
    [[ -n "$selected" ]] || return 10
    for selected in ${(s:,:)selected}; do requested+=("frontend-$selected"); done
    return 0
  fi

  while (( $# )); do
    case "$1" in
      --action|--features|--install-location)
        (( $# >= 2 )) || return 2
        case "$1" in
          --action) operation="$2" ;;
          --features)
            [[ -n "$2" && "$2" != ,* && "$2" != *, && "$2" != *,,* ]] || return 2
            requested=(${(s:,:)2})
            ;;
          --install-location) JOBS_FINDER_INSTALL_LOCATION="$2" ;;
        esac
        shift
        ;;
      --skip-finder-restart) skip_refresh=1 ;;
      --non-interactive) confirmed=1 ;;
      *) print -u2 -r -- "未知参数：$1"; return 2 ;;
    esac
    shift
  done
  (( confirmed )) || return 2
}

validate_selection() {
  local selected=""
  [[ "$operation" == install || "$operation" == uninstall ]] || return 2
  [[ "$JOBS_FINDER_INSTALL_LOCATION" == applications || "$JOBS_FINDER_INSTALL_LOCATION" == build ]] || return 2
  (( ${#requested} )) || { [[ "$operation" == uninstall ]] || return 2; requested=("${allowed[@]}"); }
  selected="$(expand_frontend_selection "${(j:,:)requested}" selection)" || { print -u2 -r -- '前端工具子项无效。'; return 2; }
  requested=(${(s:,:)selected})
  if [[ "$operation" == install && "$JOBS_FINDER_INSTALL_LOCATION" == applications ]]; then
    print -u2 -r -- '部署到应用程序采用仓库总管理面板，独立包支持安装到本包构建目录。'
    return 2
  fi
}

# 旧的类型 ID 仅作兼容输入，后续状态一律存储精确动作。
expand_frontend_selection() {
  local input="$1" mode="$2" token="" feature=""
  local -a expanded=() items=()
  [[ "$input" != ,* && "$input" != *, && "$input" != *,,* ]] || return 1
  for token in ${(s:,:)input}; do
    items=("$token")
    if (( ${projects[(Ie)$token]} )); then
      items=("${(@M)allowed:#${token}-*}")
    fi
    for feature in "${items[@]}"; do
      (( ${allowed[(Ie)$feature]} )) || return 1
      if (( ${expanded[(Ie)$feature]} )); then
        [[ "$mode" != configuration ]] || return 1
      else
        expanded+=("$feature")
      fi
    done
  done
  print -nr -- "${(j:,:)expanded}"
}

load_local_manager() {
  # 使用未经过提示符展开的路径，保留 C locale 下的中文文件名。
  local script="${${${${funcsourcetrace[1]:-}%:*}:-$0}:A}" scripts=""
  scripts="${script:h}"
  [[ "${scripts:t}" != "${script:t}" ]] || scripts="${scripts:h}"
  package="${scripts:h}"
  local library="$scripts/【MacOS】AppDeployment.zsh/【MacOS】AppDeployment.zsh"
  if [[ ! -f "$library" || -L "$library" ]]; then
    print -u2 -r -- "本包部署模块缺失或无效：$library"
    return 1
  fi
  source "$library" || return $?
  built="${JOBS_FINDER_BUILT_APP_PATH:-$package/work/DerivedData/Build/Products/Debug/JobsFrontendTools.app}"
  selected_app="$(jobs_deployment_app_path "$built")" || return $?
  if [[ -e "$config" || -L "$config" ]]; then
    [[ -f "$config" && ! -L "$config" && ! -L "${config:h}" && -r "$config" ]] || return 1
    (( $(/usr/bin/wc -c < "$config") <= 8192 )) || return 1
    local contents=""
    previous_config="$(/bin/cat "$config" && print -n .)" || return 1
    previous_config="${previous_config%.}"
    previous_config_exists=1
    contents="$(expand_frontend_selection "$(<"$config")" configuration)" || return 1
    enabled=(${(s:,:)contents})
  fi
}

persist_selection() {
  local value="$1" staging="" directory="${config:h}"
  [[ ! -L "$config" && ! -L "$directory" ]] || return 1
  /bin/mkdir -p "$directory" || return $?
  staging="$(/usr/bin/mktemp "$directory/.frontend.XXXXXXXX")" || return $?
  if ! print -nr -- "$value" > "$staging" || ! /bin/chmod 600 "$staging" || ! /bin/mv -f -- "$staging" "$config"; then
    /bin/rm -f -- "$staging"
    return 1
  fi
}

refresh_finder() {
  if (( ! skip_refresh )); then
    /usr/bin/killall Finder 2>/dev/null || true
  fi
}

install_frontend() {
  local arch="$(/usr/bin/uname -m)" identity="" result=0
  local merged=("${enabled[@]}" "${requested[@]}")
  typeset -U merged
  if (( $# )); then merged=(${(s:,:)1}); fi
  /usr/bin/xcodebuild -project "$package/JobsFrontendTools.xcodeproj" -scheme JobsFrontendTools \
    -configuration Debug -destination "platform=macOS,arch=$arch" \
    -derivedDataPath "$package/work/DerivedData" build || return $?
  jobs_deployment_validate_app "$selected_app" "$app_id" "$extension_name" "$extension_id" || return $?
  identity="$(/usr/bin/stat -f '%d:%i' "$selected_app")" || return $?
  jobs_deployment_install "$built" "$app_id" "$extension_name" "$extension_id" || return $?
  jobs_deployment_retire_other_copies "$selected_app" "$app_id" "$extension_name" "$extension_id" || result=$?
  (( result )) || jobs_deployment_repair_registration "$selected_app" "$app_id" "$extension_name" "$extension_id" "$identity" || result=$?
  if (( ! result )); then
    persist_selection "${(j:,:)merged}" || result=$?
  fi
  if (( ! result )); then
    jobs_deployment_commit || {
      result=$?
      if (( previous_config_exists )); then
        persist_selection "$previous_config" || print -u2 -r -- '恢复旧菜单配置失败。'
      else
        /bin/rm -f -- "$config" || print -u2 -r -- '恢复旧菜单配置失败。'
      fi
    }
  fi
  if (( result )); then
    jobs_deployment_rollback
    return "$result"
  fi
  refresh_finder
  jobs_deployment_verify_registrations 3 25 2 "$selected_app" "$app_id" "$extension_name" "$extension_id" "$identity"
}

uninstall_frontend() {
  local other=0 feature="" remaining=()
  [[ -e "$selected_app" || -L "$selected_app" ]] || { print -r -- '所选位置未安装。'; return 0; }
  jobs_deployment_validate_app "$selected_app" "$app_id" "$extension_name" "$extension_id" || return $?
  jobs_deployment_has_other_enabled "$selected_app" "$extension_id" || other=$?
  (( other <= 1 )) || return "$other"
  if (( ! other )); then
    print -r -- '前端工具正在其它位置启用；本次未更改共享菜单。'
    return 0
  fi
  for feature in "${enabled[@]}"; do
    (( ${requested[(Ie)$feature]} )) || remaining+=("$feature")
  done
  if (( ${#remaining} == ${#enabled} && ${#enabled} )); then
    print -r -- '所选菜单子项未安装。'
    return 0
  fi
  if (( ${#remaining} )); then
    local info="$selected_app/Contents/PlugIns/$extension_name/Contents/Info.plist"
    if [[ "$(/usr/bin/plutil -extract JobsOrderedFinderMenuVersion raw -expect integer "$info" 2>/dev/null)" != 2 ]]; then
      # 旧宿主无法读取部分动作，先构建新版本再写入状态。
      install_frontend "${(j:,:)remaining}"
    else
      persist_selection "${(j:,:)remaining}"
    fi
    return $?
  fi
  if [[ "$JOBS_FINDER_INSTALL_LOCATION" == applications ]]; then
    jobs_deployment_uninstall "$selected_app" "$app_id" "$extension_name" "$extension_id" || return $?
  else
    jobs_deployment_unregister_app "$selected_app" "$extension_name" || return $?
    /bin/rm -r -- "$selected_app" || return $?
  fi
  persist_selection '' || return $?
  refresh_finder
}

run_worker() {
  load_local_manager || return $?
  if [[ "$MANAGER_ACTION" == install ]]; then
    install_frontend
  else
    uninstall_frontend
  fi
}

with_configuration_lock() {
  local descriptor="" directory="${config:h}" lock="${config:h}/.frontend-tools.lock"
  [[ "${JOBS_FRONTEND_CONFIG_LOCK_HELD:-0}" != 1 ]] || { run_worker; return $?; }
  [[ ! -L "$directory" && ! -L "$lock" ]] || return 1
  /bin/mkdir -p "$directory" || return $?
  (umask 077; : >> "$lock") || return $?
  zmodload zsh/system || return $?
  zsystem flock -t 0 -f descriptor "$lock" || { print -u2 '前端工具正在由另一个管理进程处理。'; return 1; }
  {
    run_worker
  } always {
    zsystem flock -u "$descriptor"
  }
}

dispatch_operation() {
  local operation="" MANAGER_ACTION="" confirmed=0 skip_refresh=0 code=0
  local JOBS_FINDER_INSTALL_LOCATION="${JOBS_FINDER_INSTALL_LOCATION:-build}"
  local projects=(frontend-rn frontend-android frontend-harmony frontend-web frontend-uniapp)
  local actions=(configure run build pull export import upgrade automation doctor clean)
  local allowed=() project="" action=""
  for project in "${projects[@]}"; do
    for action in "${actions[@]}"; do allowed+=("$project-$action"); done
    if [[ "$project" == frontend-harmony ]]; then
      allowed+=(frontend-harmony-open-deveco)
    fi
  done
  local requested=() enabled=()
  local previous_config="" previous_config_exists=0
  local package="" built="" selected_app=""
  local config="$HOME/Library/Application Support/JobsFinderExtensions/frontend-tools-features.conf"
  local app_id=com.jobs.JobsFrontendTools extension_name=JobsFrontendToolsFinderSync.appex
  local extension_id=com.jobs.JobsFrontendTools.FinderSyncExtension
  select_operation "$@" || { code=$?; (( code == 10 )) && return 0; return "$code"; }
  validate_selection || return $?
  MANAGER_ACTION="$operation"
  with_configuration_lock
}

main() {
  show_manager_intro # 先说明本次只管理扩展。
  dispatch_operation "$@" # 校验范围，再执行所选管理操作。
}
main "$@"
