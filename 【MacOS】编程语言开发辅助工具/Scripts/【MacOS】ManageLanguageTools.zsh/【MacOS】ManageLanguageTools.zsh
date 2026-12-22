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
  jobs_intro_text '编程语言开发辅助工具 · Finder 扩展管理'
  jobs_intro_text '1、可分别安装或卸载 Rust、Java、Go、C++、C、Ruby 和 Python 的右键菜单子项。'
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
    print -r -- '输入语言或动作，例如 rust-run,python-test。只输入语言则包含其全部动作。回车取消。'
    local language=""
    for language in "${projects[@]}"; do
      local -a options=("${(@M)allowed:#${language}-*}")
      print -r -- "${language#language-} → ${(j:, :)${options[@]#${language}-}}"
    done
    IFS= read -r selected || return 10
    [[ -n "$selected" ]] || return 10
    [[ "$selected" != ,* && "$selected" != *, && "$selected" != *,,* ]] || return 2
    for selected in ${(s:,:)selected}; do
      requested+=("language-$selected")
    done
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
  selected="$(expand_language_selection "${(j:,:)requested}" selection)" || { print -u2 -r -- '编程语言工具子项无效。'; return 2; }
  requested=(${(s:,:)selected})
  if [[ "$operation" == install && "$JOBS_FINDER_INSTALL_LOCATION" == applications ]]; then
    print -u2 -r -- '部署到应用程序采用仓库总管理面板，独立包支持安装到本包构建目录。'
    return 2
  fi
}

# 可按语言批量选择，状态仅保存精确动作。
expand_language_selection() {
  local input="$1" mode="$2" token="" feature=""
  local -a expanded=() items=()
  [[ "$input" != ,* && "$input" != *, && "$input" != *,,* ]] || return 1
  for token in ${(s:,:)input}; do
    items=("$token")
    if [[ "$mode" == selection ]] && (( ${projects[(Ie)$token]} )); then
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
  built="${JOBS_FINDER_BUILT_APP_PATH:-$package/work/DerivedData/Build/Products/Debug/JobsLanguageTools.app}"
  selected_app="$(jobs_deployment_app_path "$built")" || return $?
  if [[ -e "$config" || -L "$config" ]]; then
    [[ -f "$config" && ! -L "$config" && ! -L "${config:h}" && -r "$config" ]] || return 1
    (( $(/usr/bin/wc -c < "$config") <= 8192 )) || return 1
    local contents=""
    previous_config="$(/bin/cat "$config" && print -n .)" || return 1
    previous_config="${previous_config%.}"
    previous_config_exists=1
    contents="$(expand_language_selection "$(<"$config")" configuration)" || return 1
    enabled=(${(s:,:)contents})
  fi
}

persist_selection() {
  local value="$1" staging="" directory="${config:h}"
  [[ ! -L "$config" && ! -L "$directory" ]] || return 1
  /bin/mkdir -p "$directory" || return $?
  staging="$(/usr/bin/mktemp "$directory/.language.XXXXXXXX")" || return $?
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

install_language() {
  local arch="$(/usr/bin/uname -m)" identity="" result=0
  local merged=("${enabled[@]}" "${requested[@]}")
  typeset -U merged
  JOBS_SKIP_FINDER_EXTENSION_BUILD_PHASE=1 /usr/bin/xcodebuild -project "$package/JobsLanguageTools.xcodeproj" -scheme JobsLanguageTools \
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

uninstall_language() {
  local other=0 feature="" remaining=()
  [[ -e "$selected_app" || -L "$selected_app" ]] || { print -r -- '所选位置未安装。'; return 0; }
  jobs_deployment_validate_app "$selected_app" "$app_id" "$extension_name" "$extension_id" || return $?
  jobs_deployment_has_other_enabled "$selected_app" "$extension_id" || other=$?
  (( other <= 1 )) || return "$other"
  if (( ! other )); then
    print -r -- '编程语言工具正在其它位置启用；本次未更改共享菜单。'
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
    persist_selection "${(j:,:)remaining}"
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
    install_language
  else
    uninstall_language
  fi
}

with_configuration_lock() {
  local descriptor="" directory="${config:h}" lock="${config:h}/.language-tools.lock"
  [[ "${JOBS_LANGUAGE_CONFIG_LOCK_HELD:-0}" != 1 ]] || { run_worker; return $?; }
  [[ ! -L "$directory" && ! -L "$lock" ]] || return 1
  /bin/mkdir -p "$directory" || return $?
  (umask 077; : >> "$lock") || return $?
  zmodload zsh/system || return $?
  zsystem flock -t 0 -f descriptor "$lock" || { print -u2 '编程语言工具正在由另一个管理进程处理。'; return 1; }
  {
    run_worker
  } always {
    zsystem flock -u "$descriptor"
  }
}

dispatch_operation() {
  local operation="" MANAGER_ACTION="" confirmed=0 skip_refresh=0 code=0
  local JOBS_FINDER_INSTALL_LOCATION="${JOBS_FINDER_INSTALL_LOCATION:-build}"
  local projects=(language-rust language-java language-go language-cpp language-c language-ruby language-python)
  local allowed=(
    language-rust-doctor language-rust-fetch language-rust-check language-rust-build language-rust-release language-rust-run language-rust-test language-rust-fmt language-rust-clippy language-rust-doc language-rust-clean
    language-java-doctor language-java-deps language-java-build language-java-run language-java-test language-java-clean
    language-go-doctor language-go-deps language-go-build language-go-run language-go-test language-go-vet language-go-fmt language-go-tidy
    language-cpp-doctor language-cpp-configure language-cpp-build language-cpp-release language-cpp-run language-cpp-test language-cpp-clean
    language-c-doctor language-c-configure language-c-build language-c-release language-c-run language-c-test language-c-clean
    language-ruby-doctor language-ruby-deps language-ruby-check language-ruby-run language-ruby-test language-ruby-tasks
    language-python-doctor language-python-venv language-python-deps language-python-check language-python-run language-python-test language-python-build
  )
  local requested=() enabled=()
  local previous_config="" previous_config_exists=0
  local package="" built="" selected_app=""
  local config="$HOME/Library/Application Support/JobsFinderExtensions/language-tools-features.conf"
  local app_id=com.jobs.JobsLanguageTools extension_name=JobsLanguageToolsFinderSync.appex
  local extension_id=com.jobs.JobsLanguageTools.FinderSyncExtension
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
