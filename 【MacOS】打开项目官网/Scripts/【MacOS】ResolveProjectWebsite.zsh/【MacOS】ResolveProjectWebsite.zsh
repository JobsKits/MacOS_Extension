#!/bin/zsh -f
# 自述
# - 脚本名称：ResolveProjectWebsite.zsh（项目官网远程地址检查）。
# - 入口：用户选择远程官网后传入绝对目录，可追加 --resolve-only 由宿主检查网络。
# - 影响范围：只读所属工作树的远端和当前目录 README.md，默认发送一次 HTTPS HEAD。
# - 运行提示：成功只输出 GitHub Pages 地址，失败静默返回非零。不会启动浏览器。
emulate -R zsh
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR

# 只提取 GitHub 账户和仓库，不输出原始远端地址。
github_project() {
  local LC_ALL=C raw="${1%/}" owner repo
  local pattern='^((https?://([^/@[:space:]]+@)?github\.com(:(80|443))?/)|(ssh://(git@)?(github\.com(:22)?|ssh\.github\.com:443)/)|(git://github\.com(:9418)?/)|((git@)?github\.com:))([a-z0-9-]+)/([a-z0-9._-]+)$'
  setopt LOCAL_OPTIONS
  unsetopt CASE_MATCH
  [[ "$raw" =~ $pattern ]] || return 1
  owner="${match[-2]:l}"
  repo="${match[-1]%.[gG][iI][tT]}"
  [[ "$owner" != -* && "$owner" != *- && ${#owner} -le 39 &&
     -n "$repo" && "$repo" != . && "$repo" != .. ]] || return 1
  print -r -- "$owner/$repo"
}
# 只读所选目录的声明，不读取父目录的官网或把组件列表当作目录首页。
readme_homepages() {
  local file="$1/README.md"
  [[ -f "$file" && ! -L "$file" ]] || return 0
  local label='Pages *(目标地址|发布路径|预定地址)|计划发布地址|项目官网|浏览官网|组件官网|([A-Za-z0-9._@/-]+ *(· *[A-Za-z0-9._-]+ *)?)?汇总官网|([A-Za-z0-9._@-]+ *)?官网'
  local site='https://[A-Za-z0-9-]+\.github\.io/([A-Za-z0-9._-]+/)*([A-Za-z0-9._-]+|官网)?/?'
  LC_ALL=C /usr/bin/grep -Eo "\\[(\\*\\*)?($label)(\\*\\*)?\\]\\(($site|<$site>)\\)" "$file" 2>/dev/null
}

# 子目录没有仓库级兜底。要求网址位于所属仓库内，且目录名或组件名对应当前选择。
matches_subdirectory() {
  local directory="$1" label="$2" relative="$3" repo="$4"
  local name="${directory:t}" route="${relative%/官网}" leaf
  [[ "${relative:l}" == "${repo:l}/"* || "${relative:l}" == "${repo:l}" ]] || return 1
  # 如 OS@Extension，只有明确写着当前目录名的声明才可指向仓库站点本身。
  if [[ "${relative:l}" == "${repo:l}" ]]; then
    [[ "${label:l}" == "${name:l}官网" ]]
    return
  fi
  case "$label" in
    Pages目标地址|Pages发布路径|Pages预定地址|计划发布地址|官网|项目官网|浏览官网|组件官网|Swift官网|SwiftUI官网) ;;
    *汇总官网) [[ "$label" == *"/$name"汇总官网 || "$label" == *"/$name·"*汇总官网 || "$label" == "${name}汇总官网" || "$label" == 汇总官网 ]] || return 1 ;;
    *) [[ "${label:l}" == "${name:l}官网" ]] || return 1 ;;
  esac
  # 部分组件目录直接发布为 /仓库/官网/。
  if [[ "${route:l}" == "${repo:l}" ]]; then
    [[ "$label" == Pages预定地址 || "$label" == Pages发布路径 || "$label" == 计划发布地址 ]]
    return
  fi
  leaf="${route:t}"
  name="${name%@Pods}"
  [[ "${leaf:l}" == "${name:l}" ]] && return 0
  # 组件的目录名和发布名有时不同，如 JobsAdaptiveUIByPub 对应 jobs_adaptive_ui。
  [[ "$label" == 组件官网 && "${route:h:t}" == "${directory:h:t}" ]] || return 1
  if [[ "$name" == *ByPub ]]; then
    name="${name%ByPub}"
    [[ "${(L)leaf//_/}" == "${name:l}" ]] && return 0
  fi
  # 其余别名还须由本组件 README 首行确认。
  LC_ALL=C /usr/bin/head -n 1 "$directory/README.md" | LC_ALL=C /usr/bin/grep -Fqw -- "$leaf"
}

# 从同域链接中筛出当前站点。根工程兼容分支站与父站托管的子项目。
declared_site() {
  local project="$1" link="$2" host="${1:h}.github.io" repo="${1:t}" directory="$3" root="$4"
  local label="${link%%\]*}" url="${link#*\(}" relative
  label="${label//[\[\* ]/}"
  url="${url%\)}"
  url="${url#<}"
  url="${url%>}"
  url="${url%/}/"
  [[ "${url:l}" == "https://$host/"* ]] || return 1
  relative="${url#https://*/}"
  relative="${relative%/}"
  [[ "/$relative/" != */./* && "/$relative/" != */../* && "$relative" != *//* && "$relative" != */ ]] || return 1
  if [[ "$directory" != "$root" ]]; then
    matches_subdirectory "$directory" "$label" "$relative" "$repo" || return 1
  else
    [[ "${label:l}" == "${repo:l}官网" || "$label" == Pages目标地址 || "$label" == 项目官网 ||
       "$label" == 浏览官网 || "$label" == 官网 ]] || return 1
    if [[ "${repo:l}" == "$host" ]]; then
      [[ -z "$relative" ]] || return 1
    elif [[ "${relative:l}" != "${repo:l}" ]]; then
      [[ ( "$label" == Pages目标地址 && "${relative:h:l}" == "${repo:l}" ) ||
         ( "${label:l}" == "${repo:l}官网" && "${relative:l}" == "${repo:l}/portal" ) ||
         ( "${label:l}" == "${repo:l}官网" && "${relative:t:l}" == "${repo:l}" && "${relative:h}" != */* ) ]] || return 1
    fi
  fi
  print -r -- "${url//官网/%E5%AE%98%E7%BD%91}"
}
# 同一地址的 fetch / push 只算一次，多仓库时优先明确链接、origin、GitHub。
resolve_pages_url() {
  local root="$1" directory="$2" line remote raw project link url
  local -aU projects origins githubs declared
  local -a links
  links=("${(@f)$(readme_homepages "$directory")}")
  while IFS=$'\t' read -r remote line; do
    raw="${line% \(*\)}"
    project="$(github_project "$raw")" || continue
    projects+=("$project")
    case "${remote:l}" in
      origin) origins+=("$project") ;;
      github) githubs+=("$project") ;;
    esac
  done < <(LC_ALL=C git -C "$root" remote -v 2>/dev/null)
  for project in "${projects[@]}"; do
    for link in "${links[@]}"; do
      url="$(declared_site "$project" "$link" "$directory" "$root")" && declared+=("$url")
    done
  done
  if (( ${#declared} == 1 )); then
    SITE_URL="$declared[1]"
    return
  elif (( ${#declared} > 1 )) || [[ "$root" != "$directory" ]]; then
    return 1
  elif (( ${#origins} == 1 )); then
    project="$origins[1]"
  elif (( ${#githubs} == 1 )); then
    project="$githubs[1]"
  elif (( ${#projects} == 1 )); then
    project="$projects[1]"
  else
    return 1
  fi
  SITE_URL="https://${project:h}.github.io/"
  [[ "${project:t:l}" == "${project:h}.github.io" ]] || SITE_URL+="${project:t}/"
}

# 不跟随重定向，确认响应为 HTML 后才把地址交回宿主。
check_page() {
  local response html='^200 text/html[[:space:]]*(;.*)?$'
  response="$(/usr/bin/curl -q --silent --head --proto '=https' --connect-timeout 4 --max-time 8 \
      --output /dev/null --write-out '%{http_code} %{content_type}' "$1")" || return 1
  [[ "${response:l}" =~ $html ]]
}

main() {
  local directory top SITE_URL
  [[ $# == 1 || ( $# == 2 && "$2" == --resolve-only ) ]] || return 1
  [[ "$1" == /* && -d "$1" && ! -L "$1" ]] || return 1
  directory="${1:A}"
  top="$(/usr/bin/git -C "$directory" rev-parse --show-toplevel 2>/dev/null)" || {
    [[ ! -e "$directory/.git" ]] || return 4
    return 1
  }
  [[ -n "$top" && ( "$directory" == "${top:A}" || "$directory" == "${top:A}/"* ) ]] || return 1
  resolve_pages_url "${top:A}" "$directory" || return 1
  [[ "$2" == --resolve-only ]] || check_page "$SITE_URL" || return 1
  print -r -- "$SITE_URL"
}

main "$@"
