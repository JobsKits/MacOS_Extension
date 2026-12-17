#!/bin/zsh
# 脚本自述：
# - 脚本名称：从终端运行 Flutter 项目。
# - 核心用途：先体检 iOS / Android / 鸿蒙环境，所选平台通过后独立后台运行 Flutter，并查看日志及控制热重载。
# - 影响范围：Flutter 构建可更新项目依赖和构建目录；可启动已有设备，或复用桌面流程新建 iOS / Android / Harmony 模拟器。
# - 运行提示：先回车确认；关闭终端只离开日志，输入 s 才停止后台任务。
# - 选择方式：交互终端用已验证的fzf方向键选择；显式关闭fzf或非终端时采用带返回入口的文本模式。

# JOBS_SOURCE_LAYOUT_V1：源码同名包装与发布旧平铺目录分别解析，不改变运行时资源名。
# 保留实际文件路径；只有源码同名包装才向上还原原资源目录。
# >>> Jobs Homebrew regional downloads >>>
# 仅在已决定下载时查出口。响应只取地区码，不记录 IP。
jobs_brew_region() {
  local region="" trace=""
  trace="$(/usr/bin/curl -q -fsS --proto '=https' --connect-timeout 2 --max-time 3 --max-filesize 4096 \
    https://www.cloudflare.com/cdn-cgi/trace 2>/dev/null)" || trace=""
  region="$(printf '%s\n' "$trace" | LC_ALL=C /usr/bin/awk '/^loc=/{n++; if ($0 ~ /^loc=[A-Z][A-Z]$/) code=substr($0,5)} END{if (n==1) print code}')"
  case "$region" in XX|T1|'') printf '%s\n' unknown ;; *) printf '%s\n' "$region" ;; esac
}

# 保留用户环境和 brew.env 中的源、认证、代理与空值，不转发凭据。
jobs_brew_pinned() {
  local prefix="$1" cfg base="${XDG_CONFIG_HOME:-${HOMEBREW_XDG_CONFIG_HOME:-}}"
  local keys='HOMEBREW_(API_DOMAIN|BOTTLE_DOMAIN|ARTIFACT_DOMAIN(_NO_FALLBACK)?|BREW_GIT_REMOTE|CORE_GIT_REMOTE|NO_INSTALL_FROM_API|CURLRC|CURL_PATH|CURL_SPEED_(TIME|LIMIT)|DOCKER_REGISTRY_(BASIC_AUTH_)?TOKEN|GITHUB_PACKAGES_AUTH)'
  [ -z "${HOMEBREW_API_DOMAIN+x}\
${HOMEBREW_BOTTLE_DOMAIN+x}\
${HOMEBREW_ARTIFACT_DOMAIN+x}\
${HOMEBREW_ARTIFACT_DOMAIN_NO_FALLBACK+x}\
${HOMEBREW_CURLRC+x}\
${HOMEBREW_CURL_PATH+x}\
${HOMEBREW_DOCKER_REGISTRY_TOKEN+x}\
${HOMEBREW_DOCKER_REGISTRY_BASIC_AUTH_TOKEN+x}\
${HOMEBREW_GITHUB_PACKAGES_AUTH+x}\
${HOMEBREW_BREW_GIT_REMOTE+x}\
${HOMEBREW_CORE_GIT_REMOTE+x}\
${HOMEBREW_NO_INSTALL_FROM_API+x}\
${HOMEBREW_CURL_SPEED_TIME+x}\
${HOMEBREW_CURL_SPEED_LIMIT+x}" ] || return 0
  if [ -n "$base" ]; then base="$base/homebrew"; else base="$HOME/.homebrew"; fi
  for cfg in /etc/homebrew/brew.env "$prefix/etc/homebrew/brew.env" "$base/brew.env"; do
    [ -e "$cfg" ] || continue
    [ -r "$cfg" ] || return 0
    /usr/bin/grep -Eiq "^[[:space:]]*(export[[:space:]]+)?($keys|(http|https|all|no)_proxy)[[:space:]]*(=|$)" "$cfg" && return 0
  done
  return 1
}

# 只采信完整的首段与文件类型。探测样本不写入 Homebrew 缓存。
jobs_brew_sample() {
  local url="$1" family="$2" sample="$3" stats magic
  shift 3
  case "$url" in
    https://ghcr.io/v2/homebrew/core/*) set -- -H 'Authorization: Bearer QQ==' ;;
    *) set -- ;;
  esac
  stats="$(/usr/bin/curl -q -fsSL --proto '=https' --proto-redir '=https' "--$family" "$@" \
    --connect-timeout 2 --max-time 4 --range 0-65535 --max-filesize 65536 \
    -D "$sample.headers" -o "$sample" -w '%{http_code} %{size_download} %{speed_download}' "$url" 2>/dev/null)" || return 1
  case "$stats" in '206 65536 '*) ;; *) return 1 ;; esac
  LC_ALL=C /usr/bin/grep -Eiq '^content-range:[[:space:]]*bytes 0-65535/[0-9]+[[:space:]]*$' "$sample.headers" || return 1
  magic="$(/usr/bin/od -An -tx1 -N2 "$sample" | /usr/bin/tr -d '[:space:]')"
  case "$url/$magic" in *.json/7b*|*.json/5b*|*.tar.gz/1f8b|*/blobs/sha256:*/1f8b) ;; *) return 1 ;; esac
  stats="${stats##* }"
  printf '%s\n' "${stats%%.*}"
}

# 从当前 brew 解析的实际包名和摘要构造等价探测。未识别时仅验证 API。
jobs_brew_object() {
  local binary="$1" action="$2" item="" filename="" tag="" blob="" cached
  local cache="${HOMEBREW_CACHE:-$HOME/Library/Caches/Homebrew}"
  shift 2
  for cached in "$cache"/api/internal/packages.*.jws.json; do
    [ -f "$cached" ] || continue
    cached="${cached##*/}"
    case "$cached" in *[!a-zA-Z0-9._-]*) continue ;; esac
    mirror_path="api/internal/$cached"
    direct="https://formulae.brew.sh/$mirror_path"
    break
  done
  case "$action" in install|upgrade|reinstall|fetch) ;; *) return 0 ;; esac
  for item in "$@"; do
    case "$item" in --cask|--build-from-source|-s) return 0 ;; -*) item=""; continue ;; *) break ;; esac
  done
  if [ -z "$item" ] && [ "$action" = upgrade ]; then
    item="$("$binary" outdated --formula --quiet 2>/dev/null | /usr/bin/sed -n '1p')" || return 0
  fi
  item="${item#homebrew/core/}"
  case "$item" in ''|-*|*[!a-zA-Z0-9_.@-]*) return 0 ;; esac
  filename="$("$binary" --cache --formula "$item" 2>/dev/null)" || return 0
  filename="${filename##*/}"
  case "$filename" in *[!a-zA-Z0-9_.@-]*) return 0 ;; *--"$item"--*.bottle*.tar.gz) ;; *) return 0 ;; esac
  filename="${filename#*--}"
  tag="${filename%.bottle*}"
  tag="${tag##*.}"
  [ -x /usr/bin/jq ] || return 0
  blob="$("$binary" info --formula --json=v2 "$item" 2>/dev/null | /usr/bin/jq -er --arg tag "$tag" --arg name "$item" '
    .formulae[0] | select(.tap=="homebrew/core" and .name==$name) | .bottle.stable.files[$tag] |
    select(.sha256 | test("^[a-f0-9]{64}$")) | select(.url==("https://ghcr.io/v2/homebrew/core/"+($name | gsub("@";"/"))+"/blobs/sha256:"+ .sha256)) | .url' 2>/dev/null)" || return 0
  direct="$blob"
  mirror_path="${item//@/%40}-${filename#*--}"
}

# 同一组 IPv4/IPv6 并行试取。仅明确大陆出口时探测境内镜像，重试也遵守地区限制。
jobs_brew_routes() (
  [ -z "${ZSH_VERSION:-}" ] || setopt LOCAL_OPTIONS NO_NOMATCH
  local IFS=" " url=""
  local binary="$1" prefix region group groups root family work speed best=0 pid pids="" n=0
  local mirror_path=api/formula.jws.json direct=https://formulae.brew.sh/api/formula.jws.json
  local tuna=https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles ustc=https://mirrors.ustc.edu.cn/homebrew-bottles
  export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ANALYTICS=1 HOMEBREW_API_AUTO_UPDATE_SECS=86400
  prefix="$("$binary" --prefix 2>/dev/null)" || return 1
  case "$prefix" in /*) ;; *) return 1 ;; esac
  if jobs_brew_pinned "$prefix"; then printf '%s\n' pinned; return 0; fi
  for url in "$@"; do
    case "$url" in
      "$binary"|homebrew/core/*|homebrew/cask/*) ;;
      */*|--dry-run|--help) printf '%s\n' pinned; return 0 ;;
    esac
  done
  region="${JOBS_DOWNLOAD_REGION:-$(jobs_brew_region)}"
  groups=direct
  case "$region" in
    CN|cn)
      groups="mirror direct"
      [ -z "${JOBS_BREW_AVOID:-}" ] && [ "${JOBS_BREW_RETRY_ROUND:-1}" = 1 ] || groups=all ;;
  esac
  jobs_brew_object "$@" || return 1
  work="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/jobs-brew-probe.XXXXXXXX")" || return 1
  trap '/bin/rm -f -- "$work"/probe*; /bin/rmdir "$work" 2>/dev/null || :' EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  printf 'Homebrew 出口 %s，探测 %s\n' "$region" "$mirror_path" >&2
  : > "$work/probe0.ok" || return 1
  for group in $(printf '%s\n' "$groups"); do
    pids=""
    for root in official "$tuna" "$ustc"; do
      case "$group/$root" in direct/https:*|mirror/official) continue ;; esac
      [ "$groups" = direct ] || [ "$root" != "${JOBS_BREW_AVOID:-}" ] || continue
      url="$root/$mirror_path"
      [ "$root" != official ] || url="$direct"
      for family in ipv4 ipv6; do
        n=$((n+1))
        (
          speed="$(jobs_brew_sample "$url" "$family" "$work/probe$n")" || exit 0
          case "$speed" in ''|*[!0-9]*|0) exit 0 ;; esac
          printf '%s %s %s\n' "$speed" "$root" "$family" > "$work/probe$n.ok"
        ) &
        pids="$pids $!"
      done
    done
    for pid in $(printf '%s\n' "$pids"); do wait "$pid" || :; done
    best="$(/usr/bin/awk '($1>m){m=$1} END{printf "%.0f",m+0}' "$work"/probe*.ok 2>/dev/null)" || best=0
    [ "$best" -lt 131072 ] || break
    [ "$group" != mirror ] || printf 'Homebrew 首选线路不可用或低于 128 KiB/s，检测备用源。\n' >&2
  done
  [ "$best" -gt 0 ] || return 1
  LC_ALL=C /usr/bin/sort -nr "$work"/probe*.ok
)
# 下载配置仅在这次调用有效。原执行器留在当前 Shell，保留停止标记和安装归属。
jobs_brew_via_route() {
  local jobs_routes="" jobs_family="" jobs_source="" jobs_bps="" jobs_rc="" jobs_result=0
  local jobs_round="${JOBS_BREW_RETRY_ROUND:-1}" jobs_limit=32768 jobs_seconds=25
  local -a jobs_invocation
  jobs_invocation=("$@")
  while [ "$#" -gt 0 ]; do
    case "${1##*/}" in brew) break ;; esac
    shift
  done
  case "${2:-}" in
    update|upgrade|install|fetch|reinstall)
      jobs_routes="$(jobs_brew_routes "$@")" || {
        jobs_result=$?
        case "$jobs_result" in 129|130|143) return "$jobs_result" ;; esac
        printf '%s\n' 'Homebrew 未取得有效样本，沿用原下载配置。' >&2
      }
      ;;
  esac
  if [ -z "$jobs_routes" ] || [ "$jobs_routes" = pinned ]; then
    "${jobs_invocation[@]}"
    return $?
  fi
  case "$jobs_round" in ''|*[!0-9]*) jobs_round=1 ;; esac
  if [ "$jobs_round" -ge 3 ] && [ "$((jobs_round%3))" -eq 0 ]; then
    printf '%s\n' 'Homebrew 本轮使用原下载路径和默认速度限制。' >&2
    "${jobs_invocation[@]}"
    return $?
  fi
  if [ "$jobs_round" -gt 1 ]; then
    jobs_limit=8192
    jobs_seconds=45
    case "$jobs_routes" in *$'\n'*) jobs_routes="${jobs_routes#*$'\n'}" ;; esac
  fi
  IFS=' ' read -r jobs_bps jobs_source jobs_family <<< "${jobs_routes%%$'\n'*}"
  case "$jobs_source" in
    https://mirrors.*)
      local -x HOMEBREW_API_DOMAIN="$jobs_source/api"
      case " $* " in *' --cask '*|*' update '*) ;; *) local -x HOMEBREW_BOTTLE_DOMAIN="$jobs_source" ;; esac
      ;;
  esac
  printf 'Homebrew %s → %s (%s, %s KiB/s)\n' "$2" "$jobs_source" "$jobs_family" "$((jobs_bps/1024))" >&2
  jobs_rc="$(/usr/bin/mktemp "${TMPDIR:-/tmp}/jobs-brew-curl.XXXXXXXX")" || return 1
  if ! printf '%s\n' "--$jobs_family" '--connect-timeout 10' "--speed-time $jobs_seconds" "--speed-limit $jobs_limit" > "$jobs_rc"; then
    /bin/rm -f -- "$jobs_rc"
    return 1
  fi
  local -x HOMEBREW_CURLRC="$jobs_rc"
  "${jobs_invocation[@]}" || jobs_result=$?
  /bin/rm -f -- "$jobs_rc"
  return "$jobs_result"
}
# 镜像安装器只在与独立官方内容逐字节一致后交给原安装路径。
jobs_brew_installer() (
  local download_status=0 dir official=https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh region
  dir="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/jobs-installer.XXXXXXXX")" || return 1
  trap '/bin/rm -f -- "$dir/main" "$dir/mirror"; /bin/rmdir "$dir" 2>/dev/null || :' EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  region="${JOBS_DOWNLOAD_REGION:-$(jobs_brew_region)}"
  set -- -q -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 5 --max-time 15 --speed-limit 8192 --speed-time 6
  [ "$region" != cn ] || region=CN
  if [ "$region" != CN ]; then
    /usr/bin/curl "$@" "$official" -o "$dir/main" || {
      download_status=$?
      case "$download_status" in 129|130|143) return "$download_status" ;; esac
      /bin/rm -f -- "$dir/main"
    }
    if [ "$download_status" -eq 0 ] && [ ! -s "$dir/main" ]; then
      printf '%s\n' 'Homebrew 官方安装器响应为空，内容校验失败，未执行安装。' >&2
      return 65
    fi
  fi
  if [ ! -s "$dir/main" ]; then
    if [ "$region" = CN ]; then
      /usr/bin/curl "$@" https://mirrors.ustc.edu.cn/misc/brew-install.sh -o "$dir/mirror" || {
        download_status=$?
        case "$download_status" in 129|130|143) return "$download_status" ;; esac
        /bin/rm -f -- "$dir/mirror"
      }
    fi
    /usr/bin/curl "$@" -H 'Accept: application/vnd.github.raw+json' 'https://api.github.com/repos/Homebrew/install/contents/install.sh?ref=HEAD' -o "$dir/main" || {
      download_status=$?
      case "$download_status" in 129|130|143) return "$download_status" ;; esac
      /usr/bin/curl "$@" "$official" -o "$dir/main" || return $?
    }
    if [ -s "$dir/mirror" ] && /usr/bin/cmp -s "$dir/main" "$dir/mirror"; then
      /bin/mv "$dir/mirror" "$dir/main" || return 1
      printf '%s\n' 'Homebrew 中科大安装器已通过官方内容核对。' >&2
    fi
  fi
  if [ "$(/usr/bin/head -1 "$dir/main")" != '#!/bin/bash' ] || ! /bin/bash -n "$dir/main"; then
    printf '%s\n' 'Homebrew 官方安装器内容校验失败，未执行安装。' >&2
    return 65
  fi
  /bin/cat "$dir/main"
)
# 官方元数据只用于锁定标签。镜像只取对应对象，暂存仓的 origin 保持不变。
jobs_brew_release_route() {
  local version="$1" round="$2" revision="" region="" mirror=""
  [ -x /usr/bin/jq ] || return 0
  jobs_brew_pinned "${HOMEBREW_PREFIX:-/usr/local}" && return 0
  region="${JOBS_DOWNLOAD_REGION:-$(jobs_brew_region)}"
  case "$region" in CN|cn) ;; *) return 0 ;; esac
  case "$((round%3))" in
    1) mirror=https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/brew.git ;;
    2) mirror=https://mirrors.ustc.edu.cn/brew.git ;;
    *) return 0 ;;
  esac
  revision="$(/usr/bin/curl -q -fsS --max-time 5 --max-filesize 16384 "https://api.github.com/repos/Homebrew/brew/git/ref/tags/$version" 2>/dev/null |
    /usr/bin/jq -er --arg tag "$version" 'select(.ref=="refs/tags/"+$tag) | .object.sha | select(test("^[0-9a-f]{40}$"))' 2>/dev/null)" || return 0
  release_remote="$mirror"
  release_ref="$revision"
}
# <<< Jobs Homebrew regional downloads <<<

jobs_layout_directory() {
  local file="${1:A}" directory="${1:A:h}" levels="${2:-0}"
  [[ "${directory:t}" != "${file:t}" ]] || directory="${directory:h}"
  while (( levels > 0 )); do
    directory="${directory:h}"
    (( levels -= 1 ))
  done
  print -r -- "$directory"
}
# 优先兼容已发布的平铺文件，再尝试源码中的同名包装；不跟随链接文件。
jobs_layout_file() {
  local file="$1" directory="${1:h}" name="${1:t}" candidate="" prefixed=""
  if [[ -f "$file" && ! -L "$file" ]]; then
    print -r -- "$file"
    return 0
  fi
  case "$name" in
    EnableFinderExtension.zsh) prefixed="【MacOS@Xcode】$name" ;;
    *.zsh|*.command|*.sh) [[ "$name" == '【MacOS'* ]] && prefixed="$name" || prefixed="【MacOS】$name" ;;
    *.jxa) prefixed="$name" ;;
    *) print -r -- "$file"; return 0 ;;
  esac
  [[ "${directory:t}" != "$name" ]] || directory="${directory:h}"
  candidate="$directory/$prefixed/$prefixed"
  if [[ ! -L "$directory/$prefixed" && -f "$candidate" && ! -L "$candidate" ]]; then
    print -r -- "$candidate"
  else
    print -r -- "$file"
  fi
}

# >>> Jobs terminal style protection v1 >>>
# 临时保护当前终端配色，业务进程自行管理原有退出清理。
jobs_terminal_style_run() {
    # 无法可靠保存原色时，沿用脚本已有的纯文本约定。
    jobs_terminal_style_plain() {
        PLAIN_OUTPUT=1
        NO_COLOR=1
        FORCE_COLOR=0
        CLICOLOR=0
        ANSI_COLORS_DISABLED=1
        npm_config_color=false
        export PLAIN_OUTPUT NO_COLOR FORCE_COLOR CLICOLOR ANSI_COLORS_DISABLED npm_config_color
        if "$@"; then
            jobs_style_exit_status=0
        else
            jobs_style_exit_status=$?
        fi
        exit "$jobs_style_exit_status"
    }
    if [ ! -t 0 ] || [ ! -t 1 ] || [ -z "${TERM:-}" ] ||
       [ "${TERM:-}" = dumb ] || [ "${NO_COLOR+x}" = x ] ||
       [ "${PLAIN_OUTPUT:-0}" = 1 ] || [ "${IS_SOURCETREE_RUNTIME:-0}" = 1 ] ||
       env | LC_ALL=C grep -qiE '^(SOURCETREE|SOURCE_TREE)'; then
        if "$@"; then
            jobs_style_exit_status=0
        else
            jobs_style_exit_status=$?
        fi
        exit "$jobs_style_exit_status"
    fi
    if [ -n "${TMUX:-}${STY:-}" ]; then
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_tty=$(tty 2>/dev/null) || jobs_terminal_style_plain "$@"
    if ! ps -o pgid= -o tpgid= -p "$$" 2>/dev/null |
         LC_ALL=C awk 'NF == 2 && $1 == $2 && $1 > 0 { foreground = 1 } END { exit !foreground }'; then
        jobs_terminal_style_plain "$@"
    fi
    case ${JOBS_TERMINAL_STYLE_OWNER:-} in
        ''|*[!0-9]*) ;;
        *)
            if [ "${JOBS_TERMINAL_STYLE_TTY:-}" = "$jobs_style_tty" ] &&
               kill -0 "$JOBS_TERMINAL_STYLE_OWNER" 2>/dev/null; then
                if "$@"; then
                    jobs_style_exit_status=0
                else
                    jobs_style_exit_status=$?
                fi
                exit "$jobs_style_exit_status"
            fi
            ;;
    esac
    jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || jobs_terminal_style_plain "$@"
    jobs_style_saved=''
    jobs_style_saved_rows=''
    jobs_style_original_rows=''
    jobs_style_applied_rows=''
    jobs_style_changed=0
    jobs_style_applied_complete=0
    jobs_style_query_active=0
    jobs_style_recovery=''
    jobs_style_exit_status=0
    jobs_style_esc=$(printf '\033')
    jobs_style_bel=$(printf '\007')
    # 完整颜色帧有界重发；设置核验与退出恢复容忍帧外回车和明确方向键。
    jobs_terminal_style_query() {
        jobs_style_query_key=$1
        jobs_style_reply=''
        jobs_style_query_buffer=''
        jobs_style_query_target_reply=''
        jobs_style_query_target_normalized=''
        jobs_style_query_target_rgb=''
        jobs_style_query_st="${jobs_style_esc}\\"
        jobs_style_query_stale_count=0
        jobs_style_query_phase=${2:-strict}
        jobs_style_query_cr=$(printf '\r')
        jobs_style_query_lf=$(printf '\n.')
        jobs_style_query_lf=${jobs_style_query_lf%.}
        jobs_style_query_failure='未收到目标颜色的完整答复（最多 3 次查询，每次约 2 秒）'
        for jobs_style_query_round in 1 2 3; do
            printf '\033]%s;?\007' "$jobs_style_query_key" > /dev/tty || {
                jobs_style_query_failure='无法向原终端发送配色查询'
                return 1
            }
            for jobs_style_attempt in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
                # 哨兵保留末尾换行，不能把只有回车的键盘输入误当成无答复。
                jobs_style_piece=$(dd bs=256 count=1 2>/dev/null < /dev/tty; printf '.')
                jobs_style_piece=${jobs_style_piece%.}
                jobs_style_query_buffer=$jobs_style_query_buffer$jobs_style_piece
                while [ -n "$jobs_style_query_buffer" ]; do
                    # 设置核验与退出恢复阶段允许帧外的明确控制键，普通文字仍然失败。
                    if [ "$jobs_style_query_phase" = cleanup ] || [ "$jobs_style_query_phase" = applied ]; then
                        jobs_style_query_control_sequence=''
                        jobs_style_query_control_partial=0
                        case $jobs_style_query_buffer in
                            "$jobs_style_query_cr"*) jobs_style_query_control_sequence=$jobs_style_query_cr ;;
                            "$jobs_style_query_lf"*) jobs_style_query_control_sequence=$jobs_style_query_lf ;;
                        esac
                        if [ -z "$jobs_style_query_control_sequence" ]; then
                            for jobs_style_query_direction in A B C D; do
                                for jobs_style_query_control_candidate in \
                                    "${jobs_style_esc}[${jobs_style_query_direction}" \
                                    "${jobs_style_esc}O${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;2${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;3${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;4${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;5${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;6${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;7${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;8${jobs_style_query_direction}"; do
                                    case $jobs_style_query_buffer in
                                        "$jobs_style_query_control_candidate"*)
                                            jobs_style_query_control_sequence=$jobs_style_query_control_candidate
                                            break 2
                                            ;;
                                    esac
                                    case $jobs_style_query_control_candidate in
                                        "$jobs_style_query_buffer"*) jobs_style_query_control_partial=1 ;;
                                    esac
                                done
                            done
                        fi
                        if [ -n "$jobs_style_query_control_sequence" ]; then
                            jobs_style_phase_control_keys=$(( ${jobs_style_phase_control_keys:-0} + 1 ))
                            if [ "$jobs_style_phase_control_keys" -gt 64 ]; then
                                jobs_style_query_failure='本阶段已识别控制键超过 64 个，已停止自动恢复'
                                return 1
                            fi
                            jobs_style_query_buffer=${jobs_style_query_buffer#"$jobs_style_query_control_sequence"}
                            continue
                        fi
                        if [ "$jobs_style_query_control_partial" = 1 ]; then
                            break
                        fi
                    fi
                    case $jobs_style_query_buffer in
                        "$jobs_style_esc"|"$jobs_style_esc]") break ;;
                        "$jobs_style_esc]"*) ;;
                        *) jobs_style_query_failure='收到非配色查询输入，已停止读取'; return 1 ;;
                    esac
                    jobs_style_query_head=''
                    jobs_style_query_terminator=''
                    case $jobs_style_query_buffer in
                        *"$jobs_style_bel"*)
                            jobs_style_query_head=${jobs_style_query_buffer%%"$jobs_style_bel"*}
                            jobs_style_query_terminator=$jobs_style_bel
                            ;;
                    esac
                    case $jobs_style_query_buffer in
                        *"$jobs_style_query_st"*)
                            jobs_style_query_st_head=${jobs_style_query_buffer%%"$jobs_style_query_st"*}
                            if [ -z "$jobs_style_query_terminator" ] ||
                               [ "${#jobs_style_query_st_head}" -lt "${#jobs_style_query_head}" ]; then
                                jobs_style_query_head=$jobs_style_query_st_head
                                jobs_style_query_terminator=$jobs_style_query_st
                            fi
                            ;;
                    esac
                    [ -n "$jobs_style_query_terminator" ] || break
                    jobs_style_query_frame=$jobs_style_query_head$jobs_style_query_terminator
                    jobs_style_query_buffer=${jobs_style_query_buffer#"$jobs_style_query_frame"}
                    jobs_style_query_body=${jobs_style_query_head#"$jobs_style_esc]"}
                    case $jobs_style_query_body in
                        *';rgb:'*) ;;
                        *) jobs_style_query_failure='配色答复格式或 RGB 数据无效'; return 1 ;;
                    esac
                    jobs_style_query_frame_key=${jobs_style_query_body%%';rgb:'*}
                    case $jobs_style_query_frame_key in
                        10|11|12|'4;'[0-9]|'4;1'[0-5]) ;;
                        *) jobs_style_query_failure='收到不属于本次颜色协议的答复'; return 1 ;;
                    esac
                    jobs_style_query_frame_rgb=${jobs_style_query_body#"$jobs_style_query_frame_key;rgb:"}
                    jobs_style_query_frame_normalized=$(printf '%s\n' "$jobs_style_query_frame_rgb" | LC_ALL=C awk -F/ '
                        BEGIN { valid = 1 }
                        NR != 1 || NF != 3 { valid = 0; exit }
                        {
                            for (i = 1; i <= 3; i++) {
                                h = tolower($i)
                                if (length(h) < 1 || length(h) > 4 || h ~ /[^0-9a-f]/) {
                                    valid = 0
                                    exit
                                }
                                n = 0
                                for (j = 1; j <= length(h); j++) n = n * 16 + index("0123456789abcdef", substr(h, j, 1)) - 1
                                value[i] = int(n * 65535 / (16 ^ length(h) - 1) + 0.5)
                            }
                        }
                        END {
                            if (!valid || NR != 1) exit 1
                            printf "%d/%d/%d", value[1], value[2], value[3]
                        }
                    ')
                    if [ -z "$jobs_style_query_frame_normalized" ]; then
                        jobs_style_query_failure='配色答复格式或 RGB 数据无效'
                        return 1
                    fi
                    if [ "$jobs_style_query_frame_key" = "$jobs_style_query_key" ]; then
                        if [ -n "$jobs_style_query_target_reply" ] &&
                           [ "$jobs_style_query_target_normalized" != "$jobs_style_query_frame_normalized" ]; then
                            jobs_style_query_failure='同一颜色的重复答复不一致，已停止自动恢复'
                            return 1
                        fi
                        jobs_style_query_target_reply=$jobs_style_query_frame
                        jobs_style_query_target_normalized=$jobs_style_query_frame_normalized
                        jobs_style_query_target_rgb=$jobs_style_query_frame_rgb
                    else
                        jobs_style_query_stale_count=$((jobs_style_query_stale_count + 1))
                        if [ "$jobs_style_query_stale_count" -gt 128 ]; then
                            jobs_style_query_failure='收到过多旧颜色答复，已停止读取'
                            return 1
                        fi
                    fi
                done
                if [ -n "$jobs_style_query_target_reply" ] && [ -z "$jobs_style_query_buffer" ]; then
                    jobs_style_reply=$jobs_style_query_target_reply
                    jobs_style_normalized=$jobs_style_query_target_normalized
                    jobs_style_rgb=$jobs_style_query_target_rgb
                    return 0
                fi
            done
            # 残缺帧不能通过重发拼成另一个答复，更不能被当成键盘空输入。
            if [ -n "$jobs_style_query_buffer" ]; then
                jobs_style_query_failure='配色答复帧不完整，已停止自动恢复'
                return 1
            fi
        done
        return 1
    }
    # 查询可用不代表终端允许改色，按目标值核对实际生效结果。
    jobs_terminal_style_accepts_target() {
        jobs_style_requested_hex=''
        case $1 in
            10|12) jobs_style_requested_hex=ffffff ;;
            11) jobs_style_requested_hex=000000 ;;
            '4;'*)
                jobs_style_requested_index=0
                for jobs_style_requested_color in 000000 ff5f56 5fd787 ffd75f 5fafff d787ff 5fd7ff eeeeee 9e9e9e ff8787 87ffaf ffff87 87bfff ffafff afffff ffffff; do
                    if [ "4;$jobs_style_requested_index" = "$1" ]; then
                        jobs_style_requested_hex=$jobs_style_requested_color
                        break
                    fi
                    jobs_style_requested_index=$((jobs_style_requested_index + 1))
                done
                ;;
        esac
        [ -n "$jobs_style_requested_hex" ] || return 1
        printf '%s|%s\n' "$jobs_style_normalized" "$jobs_style_requested_hex" | LC_ALL=C awk -F'|' '
            function hexbyte(h) {
                return (index("0123456789abcdef", substr(h, 1, 1)) - 1) * 16 + index("0123456789abcdef", substr(h, 2, 1)) - 1
            }
            {
                if (split($1, actual, "/") != 3 || length($2) != 6) exit 1
                for (i = 1; i <= 3; i++) {
                    difference = actual[i] - hexbyte(substr($2, i * 2 - 1, 2)) * 257
                    if (difference < -255 || difference > 255) exit 1
                }
            }
        '
    }
    # 核验中断时重新读取当前值，只撤回仍等于本轮目标值的颜色。
    jobs_terminal_style_rollback() {
        jobs_style_rollback_issue='无法读取或设置原终端输入模式'
        jobs_style_rollback_safe=''
        jobs_style_rollback_conflicts=''
        jobs_style_phase_control_keys=0
        jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || jobs_style_stty=''
        if [ -n "$jobs_style_stty" ] && stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty; then
            jobs_style_query_active=1
            jobs_style_rollback_ok=1
            while IFS='|' read -r jobs_style_key jobs_style_original_normalized jobs_style_original; do
                [ -n "$jobs_style_key" ] || continue
                if ! jobs_terminal_style_query "$jobs_style_key" cleanup; then
                    jobs_style_rollback_ok=0
                    jobs_style_rollback_issue="回退颜色项 $jobs_style_key：$jobs_style_query_failure"
                    break
                fi
                if [ "$jobs_style_normalized" = "$jobs_style_original_normalized" ]; then
                    continue
                elif jobs_terminal_style_accepts_target "$jobs_style_key"; then
                    jobs_style_rollback_safe=$jobs_style_rollback_safe$jobs_style_original
                else
                    jobs_style_rollback_conflicts="$jobs_style_rollback_conflicts $jobs_style_key"
                fi
            done <<JOBS_STYLE_ROLLBACK
$jobs_style_original_rows
JOBS_STYLE_ROLLBACK
            stty "$jobs_style_stty" 2>/dev/null < /dev/tty || { jobs_style_rollback_ok=0; jobs_style_rollback_issue='无法恢复原终端输入模式'; }
            jobs_style_query_active=0
            if [ "$jobs_style_rollback_ok" = 1 ] && printf '%s\033[0m' "$jobs_style_rollback_safe" > /dev/tty; then
                if [ -z "$jobs_style_rollback_conflicts" ]; then
                    rm -f "$jobs_style_recovery"
                    rmdir "${jobs_style_recovery%/*}" 2>/dev/null || :
                    return 0
                fi
                printf '检测到运行期间的配色变更，已保留这些项：%s\n' "$jobs_style_rollback_conflicts" >&2
                jobs_style_rollback_issue="核验中断后检测到其它配色变更：$jobs_style_rollback_conflicts"
            fi
        fi
        printf '终端配色未能安全自动恢复（%s）；确认覆盖当前配色后可运行：sh "%s"\n' "$jobs_style_rollback_issue" "$jobs_style_recovery" >&2
        return 1
    }
    # 检测到后续改色时只恢复仍由本次保护持有的项，保留独立恢复入口。
    jobs_terminal_style_cleanup() {
        jobs_style_result=$1
        trap '' HUP INT TERM
        if [ "$jobs_style_query_active" = 1 ]; then
            stty "$jobs_style_stty" 2>/dev/null < /dev/tty || :
            jobs_style_query_active=0
        fi
        if [ "$jobs_style_changed" = 1 ] && [ "$jobs_style_applied_complete" != 1 ]; then
            if jobs_terminal_style_rollback; then
                jobs_style_changed=0
            else
                [ "$jobs_style_result" -ne 0 ] || jobs_style_result=1
            fi
            if [ "${2:-}" = continue ]; then
                jobs_style_cleanup_status=$jobs_style_result
                return 0
            fi
            exit "$jobs_style_result"
        fi
        if [ "$jobs_style_changed" = 1 ]; then
            jobs_style_cleanup_ok=0
            jobs_style_cleanup_issue='无法读取或设置原终端输入模式，或临时配色未完成核验'
            jobs_style_conflicts=''
            jobs_style_restore_safe=''
            jobs_style_phase_control_keys=0
            if [ "$jobs_style_applied_complete" = 1 ]; then
                jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || jobs_style_stty=''
                if [ -n "$jobs_style_stty" ] && stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty; then
                    jobs_style_query_active=1
                    jobs_style_cleanup_ok=1
                    while IFS='|' read -r jobs_style_key jobs_style_expected jobs_style_original; do
                        [ -n "$jobs_style_key" ] || continue
                        if ! jobs_terminal_style_query "$jobs_style_key" cleanup; then
                            jobs_style_cleanup_ok=0
                            jobs_style_cleanup_issue="颜色项 $jobs_style_key：$jobs_style_query_failure"
                            break
                        fi
                        if [ "$jobs_style_normalized" = "$jobs_style_expected" ]; then
                            jobs_style_restore_safe=$jobs_style_restore_safe$jobs_style_original
                        else
                            jobs_style_conflicts="$jobs_style_conflicts $jobs_style_key"
                        fi
                    done <<JOBS_STYLE_APPLIED
$jobs_style_applied_rows
JOBS_STYLE_APPLIED
                    stty "$jobs_style_stty" 2>/dev/null < /dev/tty || { jobs_style_cleanup_ok=0; jobs_style_cleanup_issue='无法恢复原终端输入模式'; }
                    jobs_style_query_active=0
                fi
            fi
            if [ "$jobs_style_cleanup_ok" = 1 ] && printf '%s\033[0m' "$jobs_style_restore_safe" > /dev/tty; then
                if [ -z "$jobs_style_conflicts" ]; then
                    rm -f "$jobs_style_recovery"
                    rmdir "${jobs_style_recovery%/*}" 2>/dev/null || :
                else
                    printf '检测到运行期间的配色变更，已保留这些项：%s\n' "$jobs_style_conflicts" >&2
                    printf '确认要覆盖后续改色时才使用恢复入口：sh "%s"\n' "$jobs_style_recovery" >&2
                    [ "$jobs_style_result" -ne 0 ] || jobs_style_result=1
                fi
            else
                printf '终端配色未能安全自动恢复（%s）；确认覆盖当前配色后可运行：sh "%s"\n' "$jobs_style_cleanup_issue" "$jobs_style_recovery" >&2
                [ "$jobs_style_result" -ne 0 ] || jobs_style_result=1
            fi
        fi
        if [ "${2:-}" = continue ]; then
            jobs_style_cleanup_status=$jobs_style_result
            return 0
        fi
        exit "$jobs_style_result"
    }
    trap 'jobs_terminal_style_cleanup "$jobs_style_exit_status"' 0
    trap 'jobs_style_exit_status=129; jobs_terminal_style_cleanup 129 continue; jobs_style_changed=0; exit 129' HUP
    trap 'jobs_style_exit_status=130; jobs_terminal_style_cleanup 130 continue; jobs_style_changed=0; exit 130' INT
    trap 'jobs_style_exit_status=143; jobs_terminal_style_cleanup 143 continue; jobs_style_changed=0; exit 143' TERM
    if ! stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty; then
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_query_active=1
    jobs_style_probe_ok=1
    for jobs_style_key in 10 11 12 '4;0' '4;1' '4;2' '4;3' '4;4' '4;5' '4;6' '4;7' '4;8' '4;9' '4;10' '4;11' '4;12' '4;13' '4;14' '4;15'; do
        if ! jobs_terminal_style_query "$jobs_style_key"; then
            jobs_style_probe_ok=0
            break
        fi
        jobs_style_saved=$jobs_style_saved$jobs_style_reply
        jobs_style_original_rows="$jobs_style_original_rows$jobs_style_key|$jobs_style_normalized|$jobs_style_reply
"
        jobs_style_saved_rows="$jobs_style_saved_rows$jobs_style_key|$jobs_style_reply
"
    done
    stty "$jobs_style_stty" 2>/dev/null < /dev/tty || { jobs_style_exit_status=1; exit 1; }
    jobs_style_query_active=0
    if [ "$jobs_style_probe_ok" != 1 ]; then
        printf '%s\n' '终端不支持完整配色保存，或启动时收到其它输入；保留原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_recovery_dir=$(umask 077; mktemp -d "${TMPDIR:-/tmp}/jobs-terminal-style.XXXXXX") || jobs_terminal_style_plain "$@"
    jobs_style_recovery=$jobs_style_recovery_dir/restore.sh
    if ! (umask 077; {
        printf '#!/bin/sh\n'
        printf '[ -t 0 ] && [ "$(tty)" = '\''%s'\'' ] || { printf '\''请在原终端运行恢复入口。\\n'\'' >&2; exit 1; }\n' "$jobs_style_tty"
        printf 'printf '\''本操作会覆盖此终端当前配色。确认恢复脚本启动前的配色，请输入 YES：'\'' >&2\n'
        printf 'IFS= read -r jobs_restore_choice\n[ "$jobs_restore_choice" = YES ] || exit 1\n'
        printf 'printf '\''%%s\\033[0m'\'' '\''%s'\'' > /dev/tty\n' "$jobs_style_saved"
    } > "$jobs_style_recovery"); then
        printf '%s\n' '无法保存终端配色恢复入口；保留原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    printf '正在准备本次终端临时配色；强退后恢复入口：sh "%s"\n' "$jobs_style_recovery" >&2
    jobs_style_changed=1
    printf '\033]10;#ffffff\007\033]11;#000000\007\033]12;#ffffff\007' > /dev/tty
    jobs_style_index=0
    for jobs_style_color in 000000 ff5f56 5fd787 ffd75f 5fafff d787ff 5fd7ff eeeeee 9e9e9e ff8787 87ffaf ffff87 87bfff ffafff afffff ffffff; do
        printf '\033]4;%s;#%s\007' "$jobs_style_index" "$jobs_style_color" > /dev/tty
        jobs_style_index=$((jobs_style_index + 1))
    done
    printf '\033[0m' > /dev/tty
    jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || { jobs_style_exit_status=1; exit 1; }
    stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty || { jobs_style_exit_status=1; exit 1; }
    jobs_style_query_active=1
    jobs_style_probe_ok=1
    jobs_style_targets_ok=1
    jobs_style_phase_control_keys=0
    while IFS='|' read -r jobs_style_key jobs_style_original; do
        [ -n "$jobs_style_key" ] || continue
        if ! jobs_terminal_style_query "$jobs_style_key" applied; then
            jobs_style_probe_ok=0
            break
        fi
        jobs_style_applied_rows="$jobs_style_applied_rows$jobs_style_key|$jobs_style_normalized|$jobs_style_original
"
        if ! jobs_terminal_style_accepts_target "$jobs_style_key"; then
            jobs_style_targets_ok=0
        fi
    done <<JOBS_STYLE_ORIGINAL
$jobs_style_saved_rows
JOBS_STYLE_ORIGINAL
    stty "$jobs_style_stty" 2>/dev/null < /dev/tty || { jobs_style_exit_status=1; exit 1; }
    jobs_style_query_active=0
    if [ "$jobs_style_probe_ok" != 1 ]; then
        printf '临时配色核验失败（颜色项 %s：%s），正在核对原色恢复。\n' "$jobs_style_key" "$jobs_style_query_failure" >&2
        jobs_terminal_style_cleanup 0 continue
        jobs_style_changed=0
        if [ "$jobs_style_cleanup_status" != 0 ]; then
            jobs_style_exit_status=1
            exit 1
        fi
        trap 'jobs_style_exit_status=129; jobs_terminal_style_cleanup 129 continue; jobs_style_changed=0; exit 129' HUP
        trap 'jobs_style_exit_status=130; jobs_terminal_style_cleanup 130 continue; jobs_style_changed=0; exit 130' INT
        trap 'jobs_style_exit_status=143; jobs_terminal_style_cleanup 143 continue; jobs_style_changed=0; exit 143' TERM
        printf '%s\n' '已恢复原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    if [ "$jobs_style_targets_ok" != 1 ]; then
        jobs_terminal_style_cleanup 0 continue
        jobs_style_changed=0
        if [ "$jobs_style_cleanup_status" != 0 ]; then
            jobs_style_exit_status=1
            exit 1
        fi
        trap 'jobs_style_exit_status=129; jobs_terminal_style_cleanup 129 continue; jobs_style_changed=0; exit 129' HUP
        trap 'jobs_style_exit_status=130; jobs_terminal_style_cleanup 130 continue; jobs_style_changed=0; exit 130' INT
        trap 'jobs_style_exit_status=143; jobs_terminal_style_cleanup 143 continue; jobs_style_changed=0; exit 143' TERM
        printf '%s\n' '终端未接受本次配色，已恢复原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_applied_complete=1
    printf '%s\n' '本次终端已临时使用黑底白字。' >&2
    JOBS_TERMINAL_STYLE_TTY=$jobs_style_tty
    JOBS_TERMINAL_STYLE_OWNER=$$
    export JOBS_TERMINAL_STYLE_TTY JOBS_TERMINAL_STYLE_OWNER
    if "$@"; then
        jobs_style_exit_status=0
    else
        jobs_style_exit_status=$?
    fi
    exit "$jobs_style_exit_status"
}
# 仅监督直接执行的入口；被 source 时不切换配色、不重新执行业务。
jobs_terminal_style_bootstrap() {
    jobs_style_bootstrap_script=$1
    shift
    if [ -n "${ZSH_VERSION:-}" ]; then
        case ${ZSH_EVAL_CONTEXT:-} in
            *:file|*:file:*) return 0 ;;
        esac
    elif [ -n "${BASH_VERSION:-}" ] && [ "${BASH_SOURCE:-$jobs_style_bootstrap_script}" != "$jobs_style_bootstrap_script" ]; then
        return 0
    fi
    if [ "${JOBS_TERMINAL_STYLE_REEXEC:-}" = "$jobs_style_bootstrap_script" ]; then
        unset JOBS_TERMINAL_STYLE_REEXEC
        return 0
    fi
    if [ ! -t 0 ] || [ ! -t 1 ] || [ -z "${TERM:-}" ] ||
       [ "${TERM:-}" = dumb ] || [ "${NO_COLOR+x}" = x ] ||
       [ "${PLAIN_OUTPUT:-0}" = 1 ] || [ "${IS_SOURCETREE_RUNTIME:-0}" = 1 ] ||
       [ -n "${TMUX:-}${STY:-}" ] ||
       env | LC_ALL=C grep -qiE '^(SOURCETREE|SOURCE_TREE)'; then
        return 0
    fi
    case ${JOBS_TERMINAL_STYLE_OWNER:-} in
        ''|*[!0-9]*) ;;
        *)
            if kill -0 "$JOBS_TERMINAL_STYLE_OWNER" 2>/dev/null &&
               [ "${JOBS_TERMINAL_STYLE_TTY:-}" = "$(tty 2>/dev/null)" ]; then
                return 0
            fi
            ;;
    esac
    JOBS_TERMINAL_STYLE_REEXEC=$jobs_style_bootstrap_script
    export JOBS_TERMINAL_STYLE_REEXEC
    jobs_terminal_style_run /bin/zsh "$jobs_style_bootstrap_script" "$@"
    jobs_style_bootstrap_result=$?
    exit "$jobs_style_bootstrap_result"
}
jobs_terminal_style_bootstrap "$0" "$@"
# <<< Jobs terminal style protection v1 <<<

# JOBS_SDK_RETRY_BEGIN
# 只处理本轮子树，避免超时或取消后残留下载进程占用 SDK 锁。
# 仅格式化展示中的URL；地址原文和已有正文样式保持不变。
jobs_url_format() {
  LC_ALL=en_US.UTF-8 /usr/bin/awk -v color="${1:-0}" -v lines="${2:-1}" '
    # URL 范围只在展示文本上识别；不会改写真实请求或输出数据。
    function urlInit() {
      urlPattern = "[A-Za-z][A-Za-z0-9+.-]*://[^[:space:]<>\"" sprintf("%c", 39) esc "]+"
      urlPunctuationCount = split("，|。|；|：|！|？|、|（|）|【|】|《|》|「|」|『|』|“|”|‘|’", urlPunctuation, "\\|")
    }
    function urlCount(value, token, total, idx) {
      total = 0
      for (idx = 1; idx <= length(value); idx++) if (substr(value, idx, 1) == token) total++
      return total
    }
    function urlTrim(value, idx, at, last) {
      for (idx = 1; idx <= urlPunctuationCount; idx++) {
        at = index(value, urlPunctuation[idx])
        if (at) value = substr(value, 1, at - 1)
      }
      while (length(value)) {
        last = substr(value, length(value), 1)
        if (index(".,;:!?", last) > 0 || (last == ")" && urlCount(value, ")") > urlCount(value, "(")) ||
            (last == "]" && urlCount(value, "]") > urlCount(value, "[")) || (last == "}" && urlCount(value, "}") > urlCount(value, "{"))) {
          value = substr(value, 1, length(value) - 1)
        } else break
      }
      return value
    }
    function urlClean(value, preserve, output, token, start, size) {
      gsub(esc "\\][^" esc sprintf("%c", 7) "]*(" sprintf("%c", 7) "|" esc "\\\\)", "", value)
      output = ""
      while (match(value, esc "\\[[0-?]*[ -/]*[@-~]")) {
        start = RSTART; size = RLENGTH; token = substr(value, start, size)
        output = output substr(value, 1, start - 1)
        if (preserve && token ~ /m$/) output = output token
        value = substr(value, start + size)
      }
      return output value
    }
    # 题干分段前临时遮蔽地址，地址里的 Enter、/、?、= 不参与选项识别。
    function urlProtect(value, output, at, size, token, marker, number, original) {
      urlProtectedCount = 0; output = ""; original = value; number = 0
      while (match(value, urlPattern)) {
        at = RSTART; size = RLENGTH; token = urlTrim(substr(value, at, size))
        do { marker = sprintf("%c", 2) "U" ++number sprintf("%c", 3) } while (index(original, marker))
        urlProtected[++urlProtectedCount] = token; urlMarkers[urlProtectedCount] = marker
        output = output substr(value, 1, at - 1) marker
        value = substr(value, at + length(token))
      }
      return output value
    }
    function urlRestore(value, idx, token, at) {
      for (idx = urlProtectedCount; idx > 0; idx--) {
        token = urlMarkers[idx]
        while ((at = index(value, token))) value = substr(value, 1, at - 1) urlProtected[idx] substr(value, at + length(token))
      }
      return value
    }
    # 保存原 SGR 的有效序列；RGB 中的零值不能误认为整体复位。
    function urlTrack(tokens, token, code, idx, total, reset, fields) {
      while (match(tokens, esc "\\[[0-9;:]*m")) {
        token = substr(tokens, RSTART, RLENGTH)
        tokens = substr(tokens, RSTART + RLENGTH)
        code = substr(token, 3, length(token) - 3); reset = (code == "")
        total = split(code, fields, ";")
        for (idx = 1; idx <= total; idx++) {
          if (fields[idx] == "0") reset = 1
          if ((fields[idx] == "38" || fields[idx] == "48" || fields[idx] == "58") && idx < total) {
            if (fields[idx + 1] == "2") idx += 4
            else if (fields[idx + 1] == "5") idx += 2
          }
        }
        if (reset) urlActive = ""
        urlActive = urlActive token
      }
    }
    # 用可见字符位置映射原 SGR，URL 内已有样式也会重新覆为绿下划线。
    function urlRender(value, output, visible, rest, key, at, size, token, idx, offset, url, inURL) {
      value = urlClean(value, color)
      if (!color) return value
      for (key in urlStyles) delete urlStyles[key]
      for (key in urlStarts) delete urlStarts[key]
      for (key in urlEnds) delete urlEnds[key]
      visible = ""; rest = value
      while (match(rest, esc "\\[[0-9;:]*m")) {
        at = RSTART; size = RLENGTH; token = substr(rest, at, size)
        visible = visible substr(rest, 1, at - 1)
        urlStyles[length(visible) + 1] = urlStyles[length(visible) + 1] token
        rest = substr(rest, at + size)
      }
      visible = visible rest; rest = visible; offset = 0
      while (match(rest, urlPattern)) {
        at = RSTART; size = RLENGTH; url = urlTrim(substr(rest, at, size))
        urlStarts[offset + at] = 1; urlEnds[offset + at + length(url) - 1] = 1
        offset += at + length(url) - 1; rest = substr(visible, offset + 1)
      }
      for (key in exitStarts) delete exitStarts[key]
      for (key in exitEnds) delete exitEnds[key]
      rest = visible; offset = 0
      while (match(rest, /(退出码|退出状态码|[Ee]xit [Cc]ode|命令返回)[[:space:]:=：为]*-?[0-9]+/)) {
        at = RSTART; size = RLENGTH; token = substr(rest, at, size)
        match(token, /-?[0-9]+$/); token = substr(token, RSTART)
        offset += at + size - 1
        exitStarts[offset - length(token) + 1] = (token + 0 == 0 ? "[1;32m" : "[1;31m")
        exitEnds[offset] = 1; rest = substr(visible, offset + 1)
      }
      output = ""; inURL = 0
      for (idx = 1; idx <= length(visible) + 1; idx++) {
        if (idx in urlStyles) {
          token = urlStyles[idx]; output = output token; urlTrack(token)
          if (inURL) output = output esc "[32;4m"
        }
        if (idx > length(visible)) break
        if (idx in urlStarts) { output = output esc "[32;4m"; inURL = 1 }
        if (!inURL && idx in exitStarts) output = output esc exitStarts[idx]
        output = output substr(visible, idx, 1)
        if (!inURL && idx in exitEnds) output = output esc "[0m" urlActive
        if (idx in urlEnds) { output = output esc "[0m" urlActive; inURL = 0 }
      }
      return output
    }
    BEGIN { esc = sprintf("%c", 27); first = 1; urlInit() }
    {
      if (lines == 2) {
        if (!first) printf "%s\n", urlRender(pending)
        pending = $0; first = 0
      } else {
        if (!lines && !first) printf "\n"
        printf "%s", urlRender($0)
        if (lines) printf "\n"
        first = 0
      }
    }
    END {
      if (lines == 2 && !first) {
        sub(sprintf("%c", 1) "$", "", pending)
        printf "%s", urlRender(pending)
      }
    }
  '
}
# 样式只送往当前交互输出；日志和重定向输出始终为纯文本。
jobs_url_stream() {
  local url_color=0
  if [ -t 1 ] && jobs_prompt_color_ready; then url_color=1; fi
  jobs_url_format "$url_color" "${1:-1}"
}

# JOBS_INPUT_CHOICE_STYLE_BEGIN
# 只展示提示选项；不读取答案、不改变默认值、返回码或业务环境。
jobs_prompt_color_ready() {
  env | LC_ALL=C /usr/bin/grep -qiE '^(SOURCETREE|SOURCE_TREE)' && return 1
  [ -z "${NO_COLOR+x}" ] && [ -n "${TERM:-}" ] && [ "${TERM:-}" != dumb ] &&
    [ "${PLAIN_OUTPUT:-0}" != 1 ] && [ "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]
}
# 使用原生 awk 按实际输出类型显示提示与普通文本。
jobs_prompt_format() {
  # 中文字符类按UTF-8字符处理，仅约束此awk进程，保留调用者locale。
  LC_ALL=en_US.UTF-8 /usr/bin/awk -v color="${1:-0}" -v lines="${2:-0}" -v question="${3:-0}" '
    # URL 范围只在展示文本上识别；不会改写真实请求或输出数据。
    function urlInit() {
      urlPattern = "[A-Za-z][A-Za-z0-9+.-]*://[^[:space:]<>\"" sprintf("%c", 39) esc "]+"
      urlPunctuationCount = split("，|。|；|：|！|？|、|（|）|【|】|《|》|「|」|『|』|“|”|‘|’", urlPunctuation, "\\|")
    }
    function urlCount(value, token, total, idx) {
      total = 0
      for (idx = 1; idx <= length(value); idx++) if (substr(value, idx, 1) == token) total++
      return total
    }
    function urlTrim(value, idx, at, last) {
      for (idx = 1; idx <= urlPunctuationCount; idx++) {
        at = index(value, urlPunctuation[idx])
        if (at) value = substr(value, 1, at - 1)
      }
      while (length(value)) {
        last = substr(value, length(value), 1)
        if (index(".,;:!?", last) > 0 || (last == ")" && urlCount(value, ")") > urlCount(value, "(")) ||
            (last == "]" && urlCount(value, "]") > urlCount(value, "[")) || (last == "}" && urlCount(value, "}") > urlCount(value, "{"))) {
          value = substr(value, 1, length(value) - 1)
        } else break
      }
      return value
    }
    function urlClean(value, preserve, output, token, start, size) {
      gsub(esc "\\][^" esc sprintf("%c", 7) "]*(" sprintf("%c", 7) "|" esc "\\\\)", "", value)
      output = ""
      while (match(value, esc "\\[[0-?]*[ -/]*[@-~]")) {
        start = RSTART; size = RLENGTH; token = substr(value, start, size)
        output = output substr(value, 1, start - 1)
        if (preserve && token ~ /m$/) output = output token
        value = substr(value, start + size)
      }
      return output value
    }
    # 保存原 SGR 的有效序列；RGB 中的零值不能误认为整体复位。
    function urlTrack(tokens, token, code, idx, total, reset, fields) {
      while (match(tokens, esc "\\[[0-9;:]*m")) {
        token = substr(tokens, RSTART, RLENGTH)
        tokens = substr(tokens, RSTART + RLENGTH)
        code = substr(token, 3, length(token) - 3); reset = (code == "")
        total = split(code, fields, ";")
        for (idx = 1; idx <= total; idx++) {
          if (fields[idx] == "0") reset = 1
          if ((fields[idx] == "38" || fields[idx] == "48" || fields[idx] == "58") && idx < total) {
            if (fields[idx + 1] == "2") idx += 4
            else if (fields[idx + 1] == "5") idx += 2
          }
        }
        if (reset) urlActive = ""
        urlActive = urlActive token
      }
    }
    # 用可见字符位置映射原 SGR，URL 内已有样式也会重新覆为绿下划线。
    function urlRender(value, output, visible, rest, key, at, size, token, idx, offset, url, inURL) {
      value = urlClean(value, color)
      if (!color) return value
      for (key in urlStyles) delete urlStyles[key]
      for (key in urlStarts) delete urlStarts[key]
      for (key in urlEnds) delete urlEnds[key]
      visible = ""; rest = value
      while (match(rest, esc "\\[[0-9;:]*m")) {
        at = RSTART; size = RLENGTH; token = substr(rest, at, size)
        visible = visible substr(rest, 1, at - 1)
        urlStyles[length(visible) + 1] = urlStyles[length(visible) + 1] token
        rest = substr(rest, at + size)
      }
      visible = visible rest; rest = visible; offset = 0
      while (match(rest, urlPattern)) {
        at = RSTART; size = RLENGTH; url = urlTrim(substr(rest, at, size))
        urlStarts[offset + at] = 1; urlEnds[offset + at + length(url) - 1] = 1
        offset += at + length(url) - 1; rest = substr(visible, offset + 1)
      }
      for (key in exitStarts) delete exitStarts[key]
      for (key in exitEnds) delete exitEnds[key]
      rest = visible; offset = 0
      while (match(rest, /(退出码|退出状态码|[Ee]xit [Cc]ode|命令返回)[[:space:]:=：为]*-?[0-9]+/)) {
        at = RSTART; size = RLENGTH; token = substr(rest, at, size)
        match(token, /-?[0-9]+$/); token = substr(token, RSTART)
        offset += at + size - 1
        exitStarts[offset - length(token) + 1] = (token + 0 == 0 ? "[1;32m" : "[1;31m")
        exitEnds[offset] = 1; rest = substr(visible, offset + 1)
      }
      output = ""; inURL = 0
      for (idx = 1; idx <= length(visible) + 1; idx++) {
        if (idx in urlStyles) {
          token = urlStyles[idx]; output = output token; urlTrack(token)
          if (inURL) output = output esc "[32;4m"
        }
        if (idx > length(visible)) break
        if (idx in urlStarts) { output = output esc "[32;4m"; inURL = 1 }
        if (!inURL && idx in exitStarts) output = output esc exitStarts[idx]
        output = output substr(visible, idx, 1)
        if (!inURL && idx in exitEnds) output = output esc "[0m" urlActive
        if (idx in urlEnds) { output = output esc "[0m" urlActive; inURL = 0 }
      }
      return output
    }
    # 明确等待输入的提示覆盖原样式，普通输出保留原样式和 URL 高亮。
    function render(value) {
      if (!question) return urlRender(value)
      value = urlClean(value, 0)
      return color && value != "" ? esc "[1;31m" value esc "[0m" : value
    }
    BEGIN { esc = sprintf("%c", 27); first = 1; urlInit() }
    {
      if (lines == 2) {
        if (!first) printf "%s\n", render(pending)
        pending = $0
        first = 0
        next
      }
      if (!lines && !first) printf "\n"
      printf "%s", render($0)
      if (lines) printf "\n"
      first = 0
    }
    END {
      if (lines == 2 && !first) {
        sub(sprintf("%c", 1) "$", "", pending)
        printf "%s", render(pending)
      }
    }
  '
}
# read 的命令替换会使 stdout 成为管道，按输入与提示所在 stderr 判断终端。
jobs_prompt_render() {
  local jobs_prompt_color=0
  if [ -t 0 ] && [ -t 2 ] && jobs_prompt_color_ready; then jobs_prompt_color=1; fi
  printf "%s" "$1" | jobs_prompt_format "$jobs_prompt_color" 0 1
}
# 仅放在显示链末端；tee 在此函数之前接收纯文本，不把 ANSI 写入日志。
jobs_prompt_stream() {
  local jobs_prompt_color=0
  if [ -t 1 ] && jobs_prompt_color_ready; then jobs_prompt_color=1; fi
  jobs_prompt_format "$jobs_prompt_color" 1
}
# 显示管道保留原末尾换行；只删除本轮追加的最后一个结束标记。
jobs_prompt_filter() {
  local jobs_prompt_color=0 jobs_prompt_question=0
  case "${1:-0}" in 1|2|--question) jobs_prompt_question=1 ;; esac
  if [ "${1:-0}" != 2 ] && [ -t 1 ] && jobs_prompt_color_ready; then jobs_prompt_color=1; fi
  { /bin/cat; printf '\001'; } | jobs_prompt_format "$jobs_prompt_color" 2 "$jobs_prompt_question"
}
# 仅包装原 printf/echo/print 展示，原参数、尾换行与显示命令退出码保持不变。
jobs_prompt_output() {
  local jobs_prompt_status=0 jobs_prompt_stderr=0 jobs_prompt_arg="" jobs_prompt_previous="" jobs_prompt_question=0
  if [ "${1:-}" = --question ]; then
    jobs_prompt_question=1
    if [ ! -t 0 ]; then jobs_prompt_question=2; fi
    shift
  fi
  if [ "${1:-}" = print ]; then
    for jobs_prompt_arg in "$@"; do
      case "$jobs_prompt_arg" in -?*u2*|-u2) jobs_prompt_stderr=1 ;; esac
      if [ "$jobs_prompt_previous" = -u ] && [ "$jobs_prompt_arg" = 2 ]; then jobs_prompt_stderr=1; fi
      jobs_prompt_previous="$jobs_prompt_arg"
      [ "$jobs_prompt_arg" != -- ] || break
    done
  fi
  if [ -n "${ZSH_VERSION:-}" ]; then
    if [ "$jobs_prompt_stderr" = 1 ]; then
      "$@" 2>&1 | jobs_prompt_filter "$jobs_prompt_question" >&2
      jobs_prompt_status=$(( ${pipestatus[1]} != 0 ? ${pipestatus[1]} : ${pipestatus[2]} ))
    else
      "$@" | jobs_prompt_filter "$jobs_prompt_question"
      jobs_prompt_status=$(( ${pipestatus[1]} != 0 ? ${pipestatus[1]} : ${pipestatus[2]} ))
    fi
  elif [ -n "${BASH_VERSION:-}" ]; then
    "$@" | jobs_prompt_filter "$jobs_prompt_question"
    jobs_prompt_status=$(( ${PIPESTATUS[0]} != 0 ? ${PIPESTATUS[0]} : ${PIPESTATUS[1]} ))
  else
    "$@" | jobs_prompt_filter "$jobs_prompt_question"
    jobs_prompt_status=$?
  fi
  return "$jobs_prompt_status"
}
# 仅替换日志 primitive 的 tee：磁盘同步追加纯文，终端保留非选项原色。
jobs_prompt_tee() {
  local jobs_prompt_log="$1" jobs_prompt_line="" jobs_prompt_newline=0
  while :; do
    jobs_prompt_line=""
    if IFS= read -r jobs_prompt_line; then jobs_prompt_newline=1; else jobs_prompt_newline=0; [ -n "$jobs_prompt_line" ] || break; fi
    if [ "$jobs_prompt_newline" = 1 ]; then
      { printf '%s\n' "$jobs_prompt_line"; printf '\001'; } | jobs_prompt_format 0 2 >> "$jobs_prompt_log" || return $?
      printf '%s\n' "$jobs_prompt_line" | jobs_prompt_filter || return $?
    else
      { printf '%s' "$jobs_prompt_line"; printf '\001'; } | jobs_prompt_format 0 2 >> "$jobs_prompt_log" || return $?
      printf '%s' "$jobs_prompt_line" | jobs_prompt_filter || return $?
    fi
  done
}
# JOBS_INPUT_CHOICE_STYLE_END

jobs_sdk_stop_tree() {
    local root="$1" child=""
    for child in $(/usr/bin/pgrep -P "$root" 2>/dev/null); do
        jobs_sdk_stop_tree "$child"
    done
    /bin/kill -TERM "$root" 2>/dev/null || true
    /bin/kill -KILL "$root" 2>/dev/null || true
}
# 状态写标准错误，机器可读的标准输出不混入重试提示。
jobs_sdk_retry_note() {
    local visible="$2" tone=31
    if [[ -t 2 && -n "${TERM:-}" && "$TERM" != dumb && ${+NO_COLOR} == 0 && "${PLAIN_OUTPUT:-0}" != 1 &&
          "${IS_SOURCETREE_RUNTIME:-0}" != 1 && "${3:-}" == <-> ]]; then
        [[ "$3" != 0 ]] || tone=32
        local colored=$'\e['"${tone}m$3"$'\e[0m'
        visible="${visible/退出码 $3/退出码 $colored}"
    fi
    print -r -- "$visible" | jobs_url_stream >&2
    [[ -z "$1" ]] || print -r -- "$2" >> "$1"
}
# 本地确定错误应明确失败；下载超时、断流和未知获取失败则继续，无次数/总时长上限。
jobs_sdk_retry() {
    setopt LOCAL_OPTIONS LOCAL_TRAPS
    local title="$1" acquisition_log="$2" attempt=1 result=0 delay="${JOBS_SDK_RETRY_DELAY:-2}" maximum="${JOBS_SDK_RETRY_MAX_DELAY:-30}"
    local task_pid="" offset=0 failure="" interrupted=0 history="${2}.attempts.log"
    shift 2
    [[ "$delay" == <-> && "$maximum" == <-> && "$maximum" -gt 0 && "$delay" -le "$maximum" ]] || return 2
    trap 'interrupted=130; [[ -z "$task_pid" ]] || jobs_sdk_stop_tree "$task_pid"' INT
    trap 'interrupted=143; [[ -z "$task_pid" ]] || jobs_sdk_stop_tree "$task_pid"' TERM
    trap 'interrupted=129; [[ -z "$task_pid" ]] || jobs_sdk_stop_tree "$task_pid"' HUP
    while true; do
        jobs_sdk_retry_note "$acquisition_log" "▶ SDK 获取：$title；第 $attempt 次（失败自动重试，Ctrl+C 结束）"
        offset=0
        [[ ! -f "$acquisition_log" ]] || offset="$(/usr/bin/wc -c < "$acquisition_log")"
        [[ "${JOBS_SDK_LOG_REPLACED:-0}" != 1 ]] || offset=0
        # 显式继承 stdin；后台调用仍能进行工具自身的许可/认证交互。
        "$@" <&0 &
        task_pid=$!
        result=0
        wait "$task_pid" || result=$?
        task_pid=""
        (( interrupted == 0 )) || return "$interrupted"
        if [[ -f "$acquisition_log" ]]; then
            (( $(/usr/bin/wc -c < "$acquisition_log") >= offset )) || offset=0
            print -r -- "━━ $title：第 $attempt 次，退出码 $result ━━" >> "$history"
            /usr/bin/tail -c +$((offset + 1)) "$acquisition_log" >> "$history"
        fi
        failure=""
        if [[ -f "$acquisition_log" ]]; then
            failure="$(/usr/bin/tail -c +$((offset + 1)) "$acquisition_log" | /usr/bin/tail -c 65536)"
        fi
        # 部分获取器下载失败仍返回0，明确失败详情不能冒充SDK就绪。
        if (( result == 0 )) && print -r -- "$failure" | /usr/bin/grep -Eqi 'Failed to download|Error downloading|Unable to download|Could not download|Download failed'; then
            result=1
        fi
        (( result != 0 )) || return 0
        # 超时的调用方应返回124；外部中断状态不能被重试循环吞掉。
        case "$result" in 129|130|131|137|143) return "$result" ;; 126|127) return "$result" ;; esac
        failure=""
        if [[ -f "$acquisition_log" ]]; then
            # 兼容调用方每次重建机器输出文件：缩短后从文件开头读取。
            (( $(/usr/bin/wc -c < "$acquisition_log") >= offset )) || offset=0
            failure="$(/usr/bin/tail -c +$((offset + 1)) "$acquisition_log" | /usr/bin/tail -c 65536)"
        fi
        if print -r -- "$failure" | /usr/bin/grep -Eqi 'No available formula|No formulae found|Failed to find package|File exists|Permission denied|Operation not permitted|No space left on device|Read-only file system|Bad CPU type|Exec format error|unknown option|unrecognized option|invalid argument|version .* (does not exist|not found)|license[^[:cntrl:]]*(not accepted|rejected)|licenses?[^[:cntrl:]]*not accepted|HTTP[^[:cntrl:]]*(401|403|404)|returned error: (401|403|404)|Authentication failed|could not read Username'; then
            jobs_sdk_retry_note "$acquisition_log" "✖ $title 遇到权限、许可、版本或本地环境错误（退出码 $result），已停止；请按原始日志处理。" "$result"
            return "$result"
        fi
        jobs_sdk_retry_note "$acquisition_log" "⚠ $title 获取未完成（退出码 $result）；${delay} 秒后自动重试，保留已有缓存。" "$result"
        /bin/sleep "$delay" &
        task_pid=$!
        wait "$task_pid" || { (( interrupted == 0 )) || return "$interrupted"; return 130; }
        task_pid=""
        (( interrupted == 0 )) || return "$interrupted"
        (( attempt++ ))
        (( delay < maximum )) && delay=$(( delay * 2 ))
        (( delay <= maximum )) || delay="$maximum"
    done
}
# JOBS_SDK_RETRY_END

# JOBS_FLUTTER_ROUTE_BEGIN
# 每个宿主Shell保留一个私有任务缓存，网络变量仅在wrapper的子进程中修改。
jfs_route_cache_init() {
    if [[ -n "${JFS_ROUTE_CACHE_DIR:-${JOBS_FLUTTER_ROUTE_CACHE_DIR:-}}" ]]; then
        JFS_ROUTE_CACHE_DIR="${JFS_ROUTE_CACHE_DIR:-$JOBS_FLUTTER_ROUTE_CACHE_DIR}"
        [[ -d "$JFS_ROUTE_CACHE_DIR" && ! -L "$JFS_ROUTE_CACHE_DIR" && -f "$JFS_ROUTE_CACHE_DIR/.jobs-sdk-route" && "$(/usr/bin/stat -f %u "$JFS_ROUTE_CACHE_DIR")" == "$UID" && "$(/usr/bin/stat -f %Lp "$JFS_ROUTE_CACHE_DIR")" == 700 ]] && return 0
    fi
    JFS_ROUTE_CACHE_DIR="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp/}JobsFlutterSdkRoute.XXXXXX")" || return 1
    /bin/chmod 700 "$JFS_ROUTE_CACHE_DIR"
    print -r -- v1 > "$JFS_ROUTE_CACHE_DIR/.jobs-sdk-route"
}
# 审计不回显URL凭据或查询串，stdout始终留给SDK自身及机器输出。
jfs_route_note() {
    local output=""
    output="$(print -r -- "$2" | /usr/bin/perl -CSDA -Mutf8 -pe 's{([a-z][a-z0-9+.-]*://)[^\s/@]+@}{$1***@}ig; s{([a-z][a-z0-9+.-]*://[^\s?#，。；（）]+)[?#][^\s，。；（）]*}{$1?[已省略]}ig; s{\e\[[0-9;?]*[ -/]*[@-~]}{}g')"
    # 逐候选诊断只写日志，终端每轮汇总一次。
    if [[ "${3:-}" == detail ]]; then
        [[ -z "$1" ]] || print -r -- "$output" >> "$1"
        return 0
    fi
    local visible="$output" tone=31
    if [[ "$output" == *://* && -t 2 && -n "${TERM:-}" && "$TERM" != dumb && ${+NO_COLOR} == 0 &&
          "${PLAIN_OUTPUT:-0}" != 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]] &&
       ! /usr/bin/env | LC_ALL=C /usr/bin/grep -qiE '^(SOURCETREE|SOURCE_TREE)'; then
        visible="$(print -r -- "$output" | /usr/bin/perl -CSDA -Mutf8 -pe '
            s{([a-z][a-z0-9+.-]*://[^\s\x00-\x1f<>"\x27\x60，。；：！？、（）【】《》“”‘’…]+)}{
                my $u=$1; my $tail="";
                while ($u =~ s/([.,;:!?]|[)\]])\z//) {
                    my $c=$1;
                    if (($c eq ")" && ($u =~ tr/(//) > ($u =~ tr/)//)) ||
                        ($c eq "]" && ($u =~ tr/[//) > ($u =~ tr/]//))) { $u.=$c; last }
                    $tail=$c.$tail;
                }
                "\e[32;4m$u\e[0m$tail"
            }ige')"
    fi
    if [[ -t 2 && -n "${TERM:-}" && "$TERM" != dumb && ${+NO_COLOR} == 0 && "${PLAIN_OUTPUT:-0}" != 1 &&
          "${IS_SOURCETREE_RUNTIME:-0}" != 1 && "${3:-}" == <-> ]]; then
        [[ "$3" != 0 ]] || tone=32
        local colored=$'\e['"${tone}m$3"$'\e[0m'
        visible="${visible/（$3）/（$colored）}"
    fi
    print -u2 -r -- "$visible"
    [[ -z "$1" ]] || print -r -- "$output" >> "$1"
}
# 只回收本轮创建的子树，避免中断后留下SDK下载者。
jfs_route_stop_tree() {
    local child=""
    # Freeze the owned parent first: killed download children cannot trigger a retry fork.
    /bin/kill -STOP "$1" 2>/dev/null || return 0
    for child in $(/usr/bin/pgrep -P "$1" 2>/dev/null); do jfs_route_stop_tree "$child"; done
    # Stopped processes cannot run TERM traps; kill this tree, then the caller reaps its child.
    /bin/kill -KILL "$1" 2>/dev/null || true
}
# 参数仅作为数据交给系统JXA解析，不执行SDK或项目代码。
jfs_route_data() {
    /usr/bin/osascript -l JavaScript - "$@" <<'JXA'
ObjC.import('Foundation');
function run(a) {
    function text(p) { var v=$.NSString.stringWithContentsOfFileEncodingError(p,$.NSUTF8StringEncoding,null), value=v ? ObjC.unwrap(v) : ''; return typeof value==='string' ? value : ''; }
    function json(p) { return JSON.parse(text(p)); }
    function clean(v) { v=String(v===undefined?'':v); if(/[\x00-\x1f\x7f]/.test(v)) throw Error('字段含控制字符'); return v; }
    function sha(v) { return /^[0-9a-f]{40}$/i.test(v||'') ? v.toLowerCase() : ''; }
    function version(v) { return /^v?\d+\.\d+\.\d+(?:[-+][\w.+-]+)?$/.test(v||'') ? v : ''; }
    if(a[0]==='publish-checkout') {
        if (!$.NSFileManager.defaultManager.moveItemAtPathToPathError(a[1],a[2],null)) throw Error('目标已存在或无法放入 FVM 缓存');
        return 'installed';
    }
    if(a[0]==='stable-git-release') {
        var m=json(a[1]), wanted=a[2], current=m.current_release && sha(m.current_release.stable);
        var rows=m.releases.filter(function(r) {return r.channel==='stable' && /^\d+\.\d+\.\d+$/.test(r.version) && sha(r.hash) &&
            (wanted==='stable' ? current && r.hash===current : r.version===wanted.replace(/^v/,''));});
        if (!rows.length || rows.some(function(r){return r.hash!==rows[0].hash || r.version!==rows[0].version;})) throw Error('官方正式版标签和提交不唯一');
        return rows[0].version+'\t'+rows[0].hash;
    }
    if(a[0]==='release-list') {
        var list=json(a[1]);
        if(!list.current_release || !sha(list.current_release.stable) || !Array.isArray(list.releases) ||
           !list.releases.some(function(r){return r.hash===list.current_release.stable && version(r.version);})) throw Error('发布清单无有效 stable');
        return 'valid';
    }
    if(a[0]==='json-valid') { json(a[1]); return 'valid'; }
    if(a[0]==='identity') {
        var root=a[1], wanted=a[2], engine=sha(a[4]) || (!a[4] ? sha(text(root+'/bin/internal/engine.version').trim()) : '');
        var m={}; try {m=json(root+'/bin/cache/flutter.version.json');} catch(_) {}
        var cached=engine && sha(m.engineRevision)===engine ? version(m.frameworkVersion) : '';
        var v=wanted || cached;
        return [clean(v),engine].join('\t');
    }
    if(a[0]==='sdk-base') {
        var update=text(a[1]+'/bin/internal/update_dart_sdk.sh'), line=update.match(/^.*DART_SDK_BASE_URL=.*FLUTTER_STORAGE_BASE_URL.*$/m), match=line && line[0].match(/FLUTTER_STORAGE_BASE_URL:-([^}\s"']+)/);
        return match && /^https:\/\//.test(match[1]) ? clean(match[1]).replace(/\/+$/,'') : '';
    }
    if(a[0]==='realm') {
        var realm=text(a[1]+'/bin/cache/engine.realm').replace(/\s/g,'');
        if(realm && (!/^[A-Za-z0-9_.\/-]+$/.test(realm) || realm.split('/').some(function(v){return v==='..'||v==='.';}))) throw Error('realm路径无效');
        return realm.replace(/^\/+|\/+$/g,'');
    }
    if(a[0]==='manifest') {
        var m=json(a[1]),wanted=a[2],arch=a[3],channel=/^(stable|beta|dev)$/.test(wanted)?wanted:'';
        if(!Array.isArray(m.releases)) throw Error('发布清单无releases');
        var rows=m.releases.filter(function(r) {
            if(channel && (!m.current_release || r.hash!==m.current_release[channel])) return false;
            if(!channel && wanted && r.version.replace(/^v/,'')!==wanted.replace(/^v/,'')) return false;
            if(!/^[0-9a-f]{64}$/i.test(r.sha256||'') || !/^([\w.-]+\/)*flutter_macos_[\w.+-]+\.zip$/.test(r.archive||'')) return false;
            return arch==='arm64' ? (r.dart_sdk_arch==='arm64'||/_arm64_/.test(r.archive)) : (r.dart_sdk_arch==='x64'||!/_arm64_/.test(r.archive));
        });
        if(!rows.length) throw Error('清单无匹配版本和架构');
        var r=rows[0]; return [r.version,'flutter_infra_release/releases/'+r.archive,r.sha256,sha(r.engine_revision||r.engineRevision)].map(clean).join('\t');
    }
    if(a[0]==='metadata-url') { var path=a[1].split('/'); return 'https://www.googleapis.com/storage/v1/b/'+encodeURIComponent(path.shift())+'/o/'+encodeURIComponent(path.join('/'))+'?fields=name,size,md5Hash'; }
    if(a[0]==='metadata') {
        var m=json(a[1]), object=a[2].split('/').slice(1).join('/');
        if(m.name!==object || !/^[0-9]+$/.test(String(m.size)) || !/^[A-Za-z0-9+/]{22}==$/.test(m.md5Hash||'')) throw Error('官方对象身份/摘要无效');
        var alphabet='ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/',bits=0,count=0,hex='';
        m.md5Hash.replace(/=/g,'').split('').forEach(function(c){bits=(bits<<6)|alphabet.indexOf(c);count+=6;if(count>=8){count-=8;hex+=('0'+((bits>>count)&255).toString(16)).slice(-2);}});
        return [m.size,hex].join('\t');
    }
    if(a[0]==='probe') {
        var headers=text(a[1]).replace(/\r\n/g,'\n').trim().split(/\n\n(?=HTTP\/)/i).pop(), metrics=text(a[3]).trim().split('\t'), body=$.NSData.dataWithContentsOfFile(a[2]);
        if(!body) throw Error('无样本');
        var size=Number(body.length),code=Number(metrics[0]),total=Number(a[4]),md5=a[5],kind=a[6];
        var ranges=headers.match(/content-range:\s*bytes\s+0-(\d+)\/(\d+)/ig)||[],range=ranges.length?/0-(\d+)\/(\d+)/.exec(ranges[ranges.length-1]):null;
        if(kind==='source') { if(code!==206 && !(code===200&&size<=262144)) throw Error('来源正文状态无效'); }
        else if(code!==206 || !range || Number(range[2])<=0 || Number(range[1])>=Number(range[2]) || (total&&Number(range[2])!==total)) throw Error('非匹配206/对象总长');
        if(!size || size>262144 || (kind!=='source'&&size<Math.min(4096,total||4096))) throw Error('样本长度无效');
        if(kind!=='source' && range && Number(a[8])===0 && size!==Number(range[1])+1) throw Error('完整样本与Range长度不一致');
        var etagMatch=/^etag:[ \t]*"([a-f0-9]{32})"[ \t]*$/im.exec(headers),etag=etagMatch?etagMatch[1].toLowerCase():'';
        if(md5 && etag!==md5) throw Error('ETag与官方对象MD5不一致');
        var preview=ObjC.unwrap($.NSString.alloc.initWithDataEncoding(body,$.NSISOLatin1StringEncoding))||'';
        if(kind==='source') { if(/^\s*(?:<!doctype\s+html|<html|\{\s*"error")/i.test(preview)) throw Error('错误页面'); if(a[7] && preview.indexOf(a[7])<0) throw Error('原始来源正文未匹配预期'); }
        else if(preview.slice(0,2)!=='PK') throw Error('非ZIP制品');
        return [Number(metrics[2])||size/Math.max(0.001,Number(metrics[3])),Number(metrics[1])||0,size].join('\t');
    }
    if(a[0]==='cache-read') {
        var c=json(a[1]); if(c.key!==a[2] || Number(a[3])-c.at>300 || Number(a[3])<c.at) throw Error('缓存失效');
        return ['base','proxyMode','proxy','object','sha','size','md5','version'].map(function(k){return k+'\t'+clean(c[k]);}).join('\n');
    }
    if(a[0]==='cache-write') {
        var c={key:a[2],at:Number(a[3]),base:a[4],proxyMode:a[5],proxy:a[6],object:a[7],sha:a[8],size:a[9],md5:a[10],version:a[11]};
        if(!$(JSON.stringify(c)).writeToFileAtomicallyEncodingError(a[1],true,$.NSUTF8StringEncoding,null)) throw Error('缓存写入失败');
        return 'saved';
    }
    throw Error('未知路由数据操作');
}
JXA
}
# 当前已设置代理（含空值）优先；候选只来自当前启用的系统代理配置。
jfs_route_candidates() {
    local name="" configured=0 settings="" kind="" enabled="" host="" port="" scheme=""
    local endpoint=''
    JFS_PROXY_MODES=() JFS_PROXY_URLS=()
    for name in HTTP_PROXY HTTPS_PROXY ALL_PROXY http_proxy https_proxy all_proxy; do
        (( ${+parameters[$name]} )) && configured=1
    done
    JFS_CURL_CONFIG=0
    if [[ -f "${JOBS_FLUTTER_ROUTE_CURL_CONFIG:-}" || -f "${CURL_HOME:-$HOME}/.curlrc" || -f "${XDG_CONFIG_HOME:-$HOME/.config}/curlrc" ]]; then JFS_CURL_CONFIG=1; configured=1; fi
    if [[ "$JFS_MODE" == git && -n "$JFS_SOURCE_URL" ]]; then
        /usr/bin/git config --get-urlmatch http.proxy "$JFS_SOURCE_URL" >/dev/null 2>&1 && configured=1
    fi
    if (( configured )); then JFS_PROXY_MODES=(env); JFS_PROXY_URLS=(''); return 0; fi
    JFS_PROXY_MODES=(direct) JFS_PROXY_URLS=('')
    settings="$(/usr/sbin/scutil --proxy 2>/dev/null)"
    for kind in HTTP HTTPS SOCKS; do
        enabled="$(print -r -- "$settings" | /usr/bin/awk -v k="${kind}Enable" '$1==k&&$2==":"{print $3;exit}')"
        host="$(print -r -- "$settings" | /usr/bin/awk -v k="${kind}Proxy" '$1==k&&$2==":"{print $3;exit}')"
        port="$(print -r -- "$settings" | /usr/bin/awk -v k="${kind}Port" '$1==k&&$2==":"{print $3;exit}')"
        [[ "$enabled" == 1 && "$port" == <-> && "$port" -gt 0 && "$port" -le 65535 && "$host" =~ '^[A-Za-z0-9_.:-]+$' ]] || continue
        scheme=http; [[ "$kind" != SOCKS ]] || scheme=socks5h
        [[ "$host" != *:* || "$host" == \[*\] ]] || host="[$host]"
        # HTTP 与 HTTPS 可能共用一个系统代理，同端口的 SOCKS 仍是独立路线。
        endpoint="$scheme://${(L)host}:$port"
        (( ${JFS_PROXY_URLS[(Ie)$endpoint]} )) && continue
        JFS_PROXY_MODES+=(proxy) JFS_PROXY_URLS+=("$endpoint")
    done
}
# 只在探测或真实SDK子进程内调用；原本有显式代理时mode=env不改任何key。
jfs_route_apply_proxy() {
    [[ "$1" != env ]] || return 0
    local value="$2"
    export HTTP_PROXY="$value" HTTPS_PROXY="$value" ALL_PROXY="$value" http_proxy="$value" https_proxy="$value" all_proxy="$value"
}
# Curl受时间、Range和文件大小双重约束；不使用完整SDK测速。
jfs_route_curl() {
    local mode="$1" proxy="$2"; shift 2
    local -a options=()
    (( JFS_CURL_CONFIG )) || options=(--disable)
    [[ ! -f "${JOBS_FLUTTER_ROUTE_CURL_CONFIG:-}" ]] || options+=(--config "$JOBS_FLUTTER_ROUTE_CURL_CONFIG")
    [[ "$mode" == env ]] || options+=(--proxy "$proxy")
    /usr/bin/env LC_ALL=C "${JOBS_FLUTTER_ROUTE_CURL:-/usr/bin/curl}" "${options[@]}" --fail --location --max-redirs 4 --proto '=https' --proto-redir '=https' --connect-timeout 2 --max-time 6 "$@"
}
# 小型官方JSON通过原有网络候选获取，最终还需按具体对象身份解析。
jfs_route_fetch_json() {
    local url="$1" output="$2" index=0 result=1
    local -a tasks=()
    for (( index=1; index<=${#JFS_PROXY_MODES}; index++ )); do
        ( : > "$output.$index" && jfs_route_curl "$JFS_PROXY_MODES[index]" "$JFS_PROXY_URLS[index]" --speed-limit 32768 --speed-time 4 --max-filesize 2097152 --output "$output.$index" "$url" >/dev/null 2> "$output.$index.error" ) &
        tasks+=($!)
    done
    for (( index=1; index<=${#tasks}; index++ )); do
        wait "$tasks[index]" 2>/dev/null || continue
        if (( result )) && [[ -s "$output.$index" ]] && jfs_route_data json-valid "$output.$index" >/dev/null 2>&1; then
            if /bin/cp "$output.$index" "$output"; then
                result=0
                (( ! ${+JFS_JSON_ROUTE} )) || JFS_JSON_ROUTE=$index
            fi
        fi
    done
    return "$result"
}
# 只取出口地区，不记录完整响应。显式出口、代理和私有 SDK 源保持原样。
jfs_route_region() {
    local log_file="$1" location="${JOBS_DOWNLOAD_REGION:-}" reason=""
    if [[ -z "$location" ]]; then
        location="$(
            setopt PIPE_FAIL
            "${JOBS_FLUTTER_ROUTE_CURL:-/usr/bin/curl}" -q -fsS --connect-timeout 2 --max-time 3 --max-filesize 4096 \
                https://www.cloudflare.com/cdn-cgi/trace 2>/dev/null |
                LC_ALL=C /usr/bin/awk '/^loc=/ {n++; if ($0 ~ /^loc=[A-Z][A-Z]$/) code=substr($0,5)} END {if (n==1) print code}'
        )" || location=""
    fi
    case "$location" in
        CN|cn) JFS_REGION=CN; reason='大陆，优先可信国内镜像' ;;
        ''|XX|T1) JFS_REGION=unknown; reason='未知，仅用官方公共来源' ;;
        [A-Z][A-Z]|overseas|OVERSEAS) JFS_REGION=overseas; reason='境外，仅用官方公共来源' ;;
        *) JFS_REGION=unknown; reason='未知，仅用官方公共来源' ;;
    esac
    if [[ "${JFS_PREVIOUS_REGION:-}" != "$JFS_REGION" ]]; then
        jfs_route_note "$log_file" "▶ SDK 下载出口地区$reason。低速或失败时换用已核验的路线。"
    fi
}

# 公开发布记录和 SDK 制品分别选路。用户指定镜像或空值时不自动加入其它来源。
jfs_route_manifest_urls() {
    local object='flutter_infra_release/releases/releases_macos.json'
    local api='https://www.googleapis.com/storage/v1/b/flutter_infra_release/o/releases%2Freleases_macos.json?alt=media'
    local base="${FLUTTER_STORAGE_BASE_URL:-https://storage.googleapis.com}"
    if (( ${+FLUTTER_STORAGE_BASE_URL} )); then
        JFS_MANIFEST_URLS=("${base%/}/$object")
    elif [[ "${JFS_REGION:-unknown}" == CN ]]; then
        JFS_MANIFEST_URLS=("https://storage.flutter-io.cn/$object" "https://mirror.sjtu.edu.cn/$object" "$base/$object" "$api")
    else
        JFS_MANIFEST_URLS=("$base/$object" "$api")
    fi
}

# 正式清单沿用完整 JSON 校验，失败响应不写入 stdout，也不复用上一次的输出。
jfs_route_releases() (
    local log_file="$1" url="" delay=2 JFS_MODE=metadata JFS_CURL_CONFIG=0 JFS_REGION=unknown JFS_JSON_ROUTE=1 result=0
    shift
    local -a JFS_MANIFEST_URLS JFS_PROXY_MODES JFS_PROXY_URLS
    local scratch="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/JobsFlutterManifest.XXXXXX")"
    [[ -d "$scratch" ]] || return 1
    trap '[[ "${scratch:t}" != JobsFlutterManifest.* ]] || /bin/rm -r -- "$scratch"' EXIT
    while true; do
        jfs_route_candidates
        (( ${+FLUTTER_STORAGE_BASE_URL} )) || jfs_route_region "$log_file"
        jfs_route_manifest_urls
        for url in "${JFS_MANIFEST_URLS[@]}"; do
            jfs_route_note "$log_file" "▶ 请求 Flutter 版本清单 $url"
            if jfs_route_fetch_json "$url" "$scratch/manifest" &&
               jfs_route_data release-list "$scratch/manifest" >/dev/null 2>&1; then
                if (( ! $# )); then
                    /bin/cat "$scratch/manifest"
                    return $?
                fi
                # FVM 的输出格式由 FVM 自己生成，仅传递已验证的下载来源。
                result=0
                (
                    if (( ! ${+FLUTTER_STORAGE_BASE_URL} )); then
                        case "$url" in
                            https://www.googleapis.com/*) export FLUTTER_STORAGE_BASE_URL=https://storage.googleapis.com ;;
                            *) export FLUTTER_STORAGE_BASE_URL="${url%/flutter_infra_release/*}" ;;
                        esac
                    fi
                    jfs_route_apply_proxy "$JFS_PROXY_MODES[JFS_JSON_ROUTE]" "$JFS_PROXY_URLS[JFS_JSON_ROUTE]"
                    "$@"
                ) > "$scratch/fvm.out" 2> "$scratch/fvm.err" || result=$?
                /bin/cat "$scratch/fvm.err" >&2
                case "$result" in
                    0) /bin/cat "$scratch/fvm.out"; return $? ;;
                    126|127|129|130|131|137|143) return "$result" ;;
                esac
                # FVM 参数、权限等本地错误原码返回，失败尝试的半截 JSON 不混入标准输出。
                /usr/bin/grep -Eiq 'network|timed? ?out|SocketException|Connection|HTTP|download|failed host lookup|TLS|SSL' \
                    "$scratch/fvm.err" "$scratch/fvm.out" || return "$result"
                jfs_route_note "$log_file" "⚠ FVM 获取清单失败（$result），检查下一来源。" "$result"
                continue
            fi
            jfs_route_note "$log_file" '⚠ 清单超时、不可达或内容无效，检查备用路线。'
        done
        jfs_route_note "$log_file" "⚠ 清单暂不可用，${delay} 秒后重新探测，Ctrl+C 取消。"
        /bin/sleep "$delay" || return 130
        (( delay >= 30 )) || delay=$(( delay < 15 ? delay * 2 : 30 ))
    done
)

# 只有有效速率达标的路线享有地区偏好。其余候选按实际吞吐和首字节排序。
jfs_route_priority() {
    local base="$1" mode="$2" speed="$3" latency="$4"
    JFS_PRIORITY=0
    [[ "$mode" != proxy ]] || return 0
    if [[ "$JFS_MODE" == git ]]; then
        if [[ "$JFS_REGION" == overseas ]] && (( latency < 3 )); then JFS_PRIORITY=1; fi
    elif (( speed >= 131072 && latency < 3 )); then
        case "$JFS_REGION:$base" in
            CN:https://storage.flutter-io.cn|CN:https://mirror.sjtu.edu.cn|overseas:https://storage.googleapis.com|unknown:https://storage.googleapis.com) JFS_PRIORITY=1 ;;
        esac
    fi
    return 0
}

# 已就绪的 Dart 不需要查询出口或探测下载来源。
jfs_route_dart_ready() {
    [[ "$JFS_MODE" == dart && -n "$JFS_ENGINE" && -x "$JFS_SDK_ROOT/bin/cache/dart-sdk/bin/dart" &&
       -f "$JFS_SDK_ROOT/bin/cache/engine-dart-sdk.stamp" && "$(<"$JFS_SDK_ROOT/bin/cache/engine-dart-sdk.stamp")" == "$JFS_ENGINE" ]]
}

# 先按本轮出口限制自动候选，再读缓存。显式源与 fork 自有来源保持原样。
jfs_route_bases() {
    JFS_BASES=('')
    JFS_REGION=unknown
    if [[ "$JFS_MODE" == git || "$JFS_MODE" == source ]]; then
        if [[ "${JFS_FVM_MIRROR_ELIGIBLE:-0}" == 1 || ${#JFS_PROXY_MODES} -gt 1 ]]; then
            jfs_route_region "$JFS_ROUTE_LOG"
        fi
        return 0
    fi
    JFS_SDK_DEFAULT_BASE="$(jfs_route_data sdk-base "$JFS_SDK_ROOT" 2>/dev/null)"
    if (( ${+FLUTTER_STORAGE_BASE_URL} )); then
        JFS_BASES=("${FLUTTER_STORAGE_BASE_URL:-https://storage.googleapis.com}")
    elif [[ -n "$JFS_SDK_DEFAULT_BASE" && "$JFS_SDK_DEFAULT_BASE" != https://storage.googleapis.com && "$JFS_SDK_DEFAULT_BASE" != https://storage.flutter-io.cn && "$JFS_SDK_DEFAULT_BASE" != https://mirror.sjtu.edu.cn ]]; then
        JFS_BASES=("$JFS_SDK_DEFAULT_BASE")
    else
        if [[ -z "$JFS_REALM" && -z "${FLUTTER_PREBUILT_ENGINE_VERSION:-}" &&
              ( ( "$JFS_MODE" == archive && -n "$JFS_REQUESTED_VERSION" ) || -n "$JFS_ENGINE" ) ]] && ! jfs_route_dart_ready; then
            jfs_route_region "$JFS_ROUTE_LOG"
        fi
        if [[ "$JFS_REGION" == CN ]]; then
            JFS_BASES=(https://storage.googleapis.com https://storage.flutter-io.cn https://mirror.sjtu.edu.cn)
        else
            JFS_BASES=(https://storage.googleapis.com https://storage-download.googleapis.com)
            JFS_SDK_DEFAULT_BASE=https://storage.googleapis.com
        fi
    fi
}
# 只有真实官方origin或公开元数据证明，才把未显式授权的对象发给公共镜像。
jfs_route_sdk_is_official() {
    local sdk="$1" origin=""
    [[ -d "$sdk/.git" || -f "$sdk/.git" ]] || return 1
    origin="$(jfs_fvm_timed /usr/bin/env -u GIT_DIR -u GIT_INDEX_FILE -u GIT_WORK_TREE -u GIT_COMMON_DIR GIT_NO_LAZY_FETCH=1 GIT_TERMINAL_PROMPT=0 /usr/bin/git --no-optional-locks -c core.fsmonitor=false -C "$sdk" config --get remote.origin.url 2>/dev/null)" || return 1
    case "${origin%/}" in https://github.com/flutter/flutter|https://github.com/flutter/flutter.git|git@github.com:flutter/flutter.git|ssh://git@github.com/flutter/flutter.git) return 0 ;; esac
    return 1
}
jfs_route_protect_private_namespace() {
    if (( ${#JFS_BASES}>1 )) && [[ -n "$JFS_REALM" || "${JFS_PUBLIC_EVIDENCE:-0}" != 1 ]]; then
        JFS_BASES=("${JFS_SDK_DEFAULT_BASE:-https://storage.googleapis.com}")
        JFS_TRUST_NOTE+=' 对象未能证明属于公开标准命名空间，仅检查原SDK源与既有网络路线，不发送到新增镜像。'
    fi
}

# 无制品身份时只检测实际Git来源；没有可解析来源便保留原命令，不猜公共stable。
jfs_route_unresolved_identity() {
    local origin="${JFS_SOURCE_URL:-}"
    if [[ -d "$JFS_SDK_ROOT/.git" || -f "$JFS_SDK_ROOT/.git" ]]; then
        origin="$(jfs_fvm_timed /usr/bin/env -u GIT_DIR -u GIT_INDEX_FILE -u GIT_WORK_TREE -u GIT_COMMON_DIR GIT_NO_LAZY_FETCH=1 GIT_TERMINAL_PROMPT=0 /usr/bin/git --no-optional-locks -c core.fsmonitor=false -C "$JFS_SDK_ROOT" remote get-url origin 2>/dev/null)" || origin="${JFS_SOURCE_URL:-}"
    fi
    if [[ -n "$origin" && "$origin" != *$'\n'* ]]; then
        JFS_SOURCE_URL="$origin" JFS_MODE=git JFS_BASES=('') JFS_TRUST_NOTE='制品身份尚未解析，仅预检实际Git来源；保留SDK来源与原命令，不猜公共stable或声明二进制已验证。'
    else
        JFS_IDENTITY_UNRESOLVED=1 JFS_WARM=1
    fi
    return 0
}

# 根据具体版本/架构或SDK engine确定对象，官方不可达时允许已获准可信来源继续验证。
jfs_route_target() {
    local identity="" arm="" manifest="" details="" metadata_url="" base="" manifest_source=""
    arm="$(/usr/sbin/sysctl -n hw.optional.arm64 2>/dev/null)"; JFS_ARCH=x64; [[ "$arm" != 1 ]] || JFS_ARCH=arm64
    identity="$(jfs_route_data identity "$JFS_SDK_ROOT" "$JFS_VERSION" "$JFS_ARCH" "${FLUTTER_PREBUILT_ENGINE_VERSION:-}")" || return 1
    JFS_VERSION="${identity%%$'\t'*}" JFS_ENGINE="${identity#*$'\t'}" JFS_WARM=0 JFS_IDENTITY_UNRESOLVED=0
    JFS_REALM="$(jfs_route_data realm "$JFS_SDK_ROOT" "${FLUTTER_REALM:-}" 2>/dev/null)" || return 2
    if jfs_route_dart_ready; then JFS_WARM=1; return 0; fi
    if [[ "$JFS_MODE" == git || "$JFS_MODE" == source ]]; then
        [[ -n "$JFS_SOURCE_URL" ]] || return 2
        return 0
    fi
    JFS_OBJECT="" JFS_SHA="" JFS_SIZE="" JFS_MD5="" JFS_TRUST_NOTE="" JFS_PUBLIC_EVIDENCE=0
    local private_target=0
    if (( ${#JFS_BASES}==1 )) && [[ "$JFS_BASES[1]" != https://storage.googleapis.com && "$JFS_BASES[1]" != https://storage.flutter-io.cn ]]; then private_target=1; fi
    [[ -z "$JFS_REALM" && -z "${FLUTTER_PREBUILT_ENGINE_VERSION:-}" ]] || private_target=1
    if [[ "$JFS_MODE" == archive && ( -d "$JFS_SDK_ROOT/.git" || -f "$JFS_SDK_ROOT/.git" ) ]] && ! jfs_route_sdk_is_official "$JFS_SDK_ROOT"; then private_target=1; fi
    if [[ "$JFS_MODE" == archive && -n "$JFS_SOURCE_URL" ]]; then
        case "${JFS_SOURCE_URL%/}" in https://github.com/flutter/flutter|https://github.com/flutter/flutter.git) ;; *) private_target=1 ;; esac
    fi
    if [[ "$JFS_MODE" == archive && "$private_target" == 1 ]]; then
        if [[ -n "$JFS_ENGINE" ]]; then JFS_MODE=platform
        else jfs_route_unresolved_identity; return $?; fi
    elif [[ ( "$JFS_MODE" != archive && -z "$JFS_ENGINE" ) || ( "$JFS_MODE" == archive && -z "$JFS_REQUESTED_VERSION" ) ]]; then
        jfs_route_unresolved_identity; return $?
    fi
    if [[ -n "$JFS_ENGINE" && "$JFS_MODE" != archive ]]; then
        if [[ -z "$JFS_REALM" && -z "${FLUTTER_PREBUILT_ENGINE_VERSION:-}" ]] && jfs_route_sdk_is_official "$JFS_SDK_ROOT"; then JFS_PUBLIC_EVIDENCE=1; fi
        JFS_OBJECT="flutter_infra_release/flutter/$JFS_ENGINE/dart-sdk-darwin-$JFS_ARCH.zip"
        [[ -z "$JFS_REALM" ]] || JFS_OBJECT="$JFS_REALM/$JFS_OBJECT"
    else
        manifest="$JFS_PROBE_DIR/releases.json"
        local -a JFS_MANIFEST_URLS
        jfs_route_manifest_urls
        for base in "${JFS_MANIFEST_URLS[@]}"; do
            if jfs_route_fetch_json "$base" "$manifest" &&
               details="$(jfs_route_data manifest "$manifest" "${JFS_VERSION:-stable}" "$JFS_ARCH" 2>/dev/null)"; then
                manifest_source="$base"
                break
            fi
            details=""
            jfs_route_note "$JFS_ROUTE_LOG" "⚠ 发布清单超时、无效或缺少目标版本，尝试备用来源。$base"
        done
        [[ -n "$details" ]] || return 1
        IFS=$'\t' read -r JFS_VERSION JFS_OBJECT JFS_SHA JFS_ENGINE <<< "$details"
        JFS_TRUST_NOTE="发布SHA来源：$manifest_source；具体版本/宿主架构已匹配。"
        case "$manifest_source" in
            https://www.googleapis.com/*|https://storage.googleapis.com/*|https://storage.flutter-io.cn/*|https://mirror.sjtu.edu.cn/*) JFS_PUBLIC_EVIDENCE=1 ;;
        esac
    fi
    # 自定义显式源或fork源不向Google泄露其私有engine，也不宣称官方等价。
    if (( ${#JFS_BASES}==1 )) && [[ "$JFS_BASES[1]" != https://storage.googleapis.com && ( "$JFS_BASES[1]" != https://storage.flutter-io.cn || -n "$JFS_REALM" || -n "${FLUTTER_PREBUILT_ENGINE_VERSION:-}" ) ]]; then
        JFS_TRUST_NOTE+=" 自定义来源保持原URL，仅验证精确engine/版本/架构路径及Range/传输一致性，不声明与官方等价。"
        return 0
    fi
    metadata_url="$(jfs_route_data metadata-url "$JFS_OBJECT")" || return 1
    if jfs_route_fetch_json "$metadata_url" "$JFS_PROBE_DIR/object.json" &&
       details="$(jfs_route_data metadata "$JFS_PROBE_DIR/object.json" "$JFS_OBJECT" 2>/dev/null)"; then
        IFS=$'\t' read -r JFS_SIZE JFS_MD5 <<< "$details"
        JFS_TRUST_NOTE+=' 官方对象总长/MD5与候选ETag核验。'
        [[ -n "$JFS_REALM" ]] || JFS_PUBLIC_EVIDENCE=1
    else
        JFS_TRUST_NOTE+=' 官方摘要不可达，使用已获准可信来源的精确路径、Range总长/ETag及正文样本一致性；不冒称官方摘要核验。'
    fi
    jfs_route_protect_private_namespace
}

# 各候选并发探测；--max-filesize和子进程文件限额防止服务器忽略Range时下载整个SDK。
jfs_route_probe() (
    local id="$1" base="$2" mode="$3" proxy="$4" url="" result=0 ref="${JOBS_FLUTTER_ROUTE_GIT_REF:-}" started=0 elapsed=0 pid=""
    local prefix="$JFS_PROBE_DIR/probe.$id"
    ulimit -f 512
    if [[ "$JFS_MODE" == git ]]; then
        jfs_route_apply_proxy "$mode" "$proxy"
        [[ -n "$ref" ]] || { ref="refs/tags/$JFS_VERSION"; case "$JFS_VERSION" in stable|beta|main|master|dev) ref="refs/heads/$JFS_VERSION" ;; '') ref=HEAD ;; esac; }
        zmodload zsh/datetime
        started="$EPOCHREALTIME"
        /usr/bin/env GIT_TERMINAL_PROMPT=0 GIT_OPTIONAL_LOCKS=0 GIT_NO_LAZY_FETCH=1 "${JOBS_FLUTTER_ROUTE_GIT:-/usr/bin/git}" -c protocol.version=2 ls-remote --exit-code "$JFS_SOURCE_URL" "$ref" > "$prefix.body" 2> "$prefix.error" &
        pid=$!
        while /bin/kill -0 "$pid" 2>/dev/null; do
            if (( EPOCHREALTIME-started>=${JFS_GIT_PROBE_TIMEOUT:-6} )); then jfs_route_stop_tree "$pid"; wait "$pid" 2>/dev/null; return 124; fi
            /bin/sleep 0.1
        done
        wait "$pid" || return $?
        # Git 会把标签通配符解析为实际引用名。
        /usr/bin/awk -v ref="$ref" '
            NF == 2 && $1 ~ /^[0-9a-f]+$/ && length($1) == 40 {
                if (ref == "refs/tags/*") {
                    if ($2 ~ /^refs\/tags\/[^*^]+$/) found = 1
                } else if ($2 == ref) {
                    found = 1
                }
            }
            END {exit !found}
        ' "$prefix.body" || return 1
        elapsed=$(( EPOCHREALTIME-started ))
        printf '1\t%.4f\t%s\n' "$elapsed" "$(/usr/bin/wc -c < "$prefix.body")" > "$prefix.valid"
        return 0
    fi
    url="$JFS_SOURCE_URL"
    [[ "$JFS_MODE" == source ]] || url="${base%/}/$JFS_OBJECT"
    jfs_route_curl "$mode" "$proxy" --range 0-262143 --max-filesize 262144 --header 'Accept-Encoding: identity' --dump-header "$prefix.headers" --output "$prefix.body" --write-out '%{http_code}\t%{time_starttransfer}\t%{speed_download}\t%{time_total}' "$url" > "$prefix.metrics" 2> "$prefix.error" || result=$?
    # 只要获得足够且身份正确的206样本，低速导致的当次超时仍可参与真实指标比较。
    (( result==0 || result==28 )) || return "$result"
    jfs_route_data probe "$prefix.headers" "$prefix.body" "$prefix.metrics" "$JFS_SIZE" "$JFS_MD5" "$JFS_MODE" "${JOBS_FLUTTER_ROUTE_EXPECTED_TEXT:-}" "$result" > "$prefix.valid" 2> "$prefix.invalid" || return 1
)
# 缓存只接受本次输入指纹；源码/版本/架构/显式空值变化都重新探测。
jfs_route_key() {
    setopt LOCAL_OPTIONS
    unsetopt NOUNSET
    local name="" cache_engine="$JFS_ENGINE"
    [[ "$JFS_MODE" != archive ]] || cache_engine=""
    { print -r -- "region-route-v4|$JFS_REGION|${JOBS_DOWNLOAD_REGION:-}|$JFS_SDK_ROOT|$JFS_REQUESTED_VERSION|$JFS_ARCH|$cache_engine|${JFS_MODE/(dart|platform)/artifact}|$JFS_REALM|$JFS_SDK_DEFAULT_BASE|$JFS_SOURCE_URL|${JOBS_FLUTTER_ROUTE_GIT_REF:-}|${JOBS_FLUTTER_ROUTE_EXPECTED_TEXT:-}"
      [[ ! -f "${JOBS_FLUTTER_ROUTE_CURL_CONFIG:-}" ]] || /usr/bin/shasum -a 256 "$JOBS_FLUTTER_ROUTE_CURL_CONFIG"
      for name in FLUTTER_STORAGE_BASE_URL PUB_HOSTED_URL FLUTTER_REALM HTTP_PROXY HTTPS_PROXY ALL_PROXY http_proxy https_proxy all_proxy NO_PROXY no_proxy; do print -r -- "$name:${+parameters[$name]}:${(P)name}"; done
    } | /usr/bin/shasum -a 256 | /usr/bin/awk '{print $1}'
}
# 失败的AUTO路线短时冷却，避免小样本始终最快却实际下载永远失败。
jfs_route_fingerprint() {
    print -rn -- "$1|$2|$3" | /usr/bin/shasum -a 256 | /usr/bin/awk '{print $1}'
}
jfs_route_is_cooling() {
    local route="$1" now="$2" failed_at=""
    [[ -f "$JFS_ROUTE_FAILED_FILE" ]] || return 1
    failed_at="$(/usr/bin/awk -v key="$route" '$2==key{stamp=$1} END{print stamp}' "$JFS_ROUTE_FAILED_FILE")"
    [[ "$failed_at" == <-> ]] && (( now-failed_at<60 && now>=failed_at ))
}
# 读取受控缓存字段，不eval任何下载结果。
jfs_route_apply_cache() {
    local data="$1" key="" value="" base="" mode="" proxy=""
    while IFS=$'\t' read -r key value; do
        case "$key" in base) base="$value" ;; proxyMode) mode="$value" ;; proxy) proxy="$value" ;; object) export JOBS_FLUTTER_ROUTE_OBJECT_PATH="$value" ;; sha) export JOBS_FLUTTER_ROUTE_EXPECTED_SHA256="$value" ;; version) export JOBS_FLUTTER_ROUTE_RESOLVED_VERSION="$value" ;; esac
    done <<< "$data"
    if [[ "$JFS_MODE" != git && "$JFS_MODE" != source && ${+FLUTTER_STORAGE_BASE_URL} == 0 ]]; then export FLUTTER_STORAGE_BASE_URL="$base"; fi
    jfs_route_apply_proxy "$mode" "$proxy"
    JFS_ROUTE_SELECTED_ROUTE="$(jfs_route_fingerprint "$base" "$mode" "$proxy")"
}
# 低层接口只供已经隔离作用域的调用者；普通入口使用下面的子进程wrapper。
jobs_flutter_route_prepare() {
    setopt LOCAL_OPTIONS
    unsetopt NOUNSET
    local sdk="$1" version="$2" log_file="$3" mode="${4:-${JOBS_FLUTTER_ROUTE_MODE:-dart}}" attempt=1 delay=2 now=0 key="" cache="" data="" base="" id=0 index=0 task="" best="" speed=0 ttfb=0 bytes=0 best_speed=-1 best_ttfb=999 result=0
    local JFS_PRIORITY=0 best_priority=-1 selected_reason=""
    JFS_REGION=unknown
    local -a bases=() tasks=() ids=() candidate_bases=() candidate_modes=() candidate_proxies=() probe_codes=()
    local JFS_PREVIOUS_REGION="" JFS_GIT_PROBE_TIMEOUT=6 previous_target="" target_info="" limits=""
    local failures="" reason="" timed_out=0 missing_ref=0 interrupted=0
    JFS_WARM=0
    JFS_SDK_ROOT="$sdk" JFS_REQUESTED_VERSION="$version" JFS_VERSION="$version" JFS_MODE="$mode" JFS_SOURCE_URL="${JOBS_FLUTTER_ROUTE_SOURCE_URL:-}" JFS_ENGINE="" JFS_ARCH="" JFS_OBJECT="" JFS_SHA="" JFS_SIZE="" JFS_MD5=""
    case "$mode" in dart|platform|archive|git|source) ;; *) return 2 ;; esac
    if [[ "$mode" == git || "$mode" == source ]]; then [[ -n "$JFS_SOURCE_URL" && "$JFS_SOURCE_URL" != *$'\n'* ]] || return 2; fi
    jfs_route_cache_init || return 1
    export JOBS_FLUTTER_ROUTE_CACHE_DIR="$JFS_ROUTE_CACHE_DIR"
    while true; do
        JFS_PROBE_DIR="$(/usr/bin/mktemp -d "$JFS_ROUTE_CACHE_DIR/probe.XXXXXX")" || return 1
        jfs_route_candidates
        JFS_REALM="$(jfs_route_data realm "$JFS_SDK_ROOT" "${FLUTTER_REALM:-}" 2>/dev/null)" || return 2
        JFS_ARCH=x64; [[ "$(/usr/sbin/sysctl -n hw.optional.arm64 2>/dev/null)" != 1 ]] || JFS_ARCH=arm64
        local local_identity=""
        local_identity="$(jfs_route_data identity "$JFS_SDK_ROOT" "$JFS_REQUESTED_VERSION" "$JFS_ARCH" "${FLUTTER_PREBUILT_ENGINE_VERSION:-}")" || return 2
        JFS_ENGINE="${local_identity#*$'\t'}"
        JFS_ROUTE_LOG="$log_file"
        jfs_route_bases
        key="$(jfs_route_key)"; cache="$JFS_ROUTE_CACHE_DIR/$key.json"; JFS_ROUTE_SELECTED_CACHE="$cache"; JFS_ROUTE_FAILED_FILE="$JFS_ROUTE_CACHE_DIR/$key.failed"; now="$(/bin/date +%s)"
        local source_count=${#JFS_BASES}
        JFS_ROUTE_ROTATION_ALLOWED=0
        (( source_count*${#JFS_PROXY_MODES}>1 )) && JFS_ROUTE_ROTATION_ALLOWED=1
        if data="$(jfs_route_data cache-read "$cache" "$key" "$now" 2>/dev/null)"; then
            jfs_route_note "$log_file" "✓ 复用本任务300秒内同出口地区/版本/架构/配置的SDK路线；无需重复联网测速。"
            jfs_route_apply_cache "$data"; return 0
        fi
        if (( attempt == 1 )) && ! jfs_route_dart_ready; then
            jfs_route_note "$log_file" "▶ SDK网络准备第${attempt}轮：仅本轮进程使用原有源/代理候选，显式值及空值保留；系统/Git/Shell配置不变，退出目标进程即撤回。"
        fi
        failures="未取得目标元数据" reason=""
        if jfs_route_target; then
            JFS_PREVIOUS_REGION="${JFS_REGION:-}"
            if (( JFS_WARM )); then
                if [[ "${JFS_IDENTITY_UNRESOLVED:-0}" == 1 ]]; then
                    jfs_route_note "$log_file" 'ℹ SDK制品身份及原Git来源尚未解析；保留显式源、代理和原命令继续，不猜公共stable，不宣称二进制已通过网络验证。'
                else
                    jfs_route_note "$log_file" '✓ 本地SDK的目标Engine/Dart缓存已就绪，复用健康环境；无下载网络探测。'
                fi
                return 0
            fi
            # 目标重分类后不能把Git路线缓存当archive源读取并导出空storage。
            if [[ "$JFS_MODE" != "$mode" ]]; then
                key="$(jfs_route_key)"; cache="$JFS_ROUTE_CACHE_DIR/$key.json"; JFS_ROUTE_SELECTED_CACHE="$cache"; JFS_ROUTE_FAILED_FILE="$JFS_ROUTE_CACHE_DIR/$key.failed"
            fi
            if [[ "$mode" == git && "${JFS_FVM_MIRROR_ELIGIBLE:-0}" == 1 && "$JFS_REGION" == CN ]]; then
                result=0
                jfs_fvm_seed_verified_release "$sdk" "$version" "$JFS_SOURCE_URL" "$log_file" || result=$?
                case "$result" in 0|129|130|131|137|143) return "$result" ;; esac
                jfs_route_note "$log_file" '⚠ Git 镜像不可用或标签核验失败，改测原仓库。'
            fi
            bases=("${JFS_BASES[@]}")
            JFS_ROUTE_ROTATION_ALLOWED=0
            (( ${#bases}*${#JFS_PROXY_MODES}>1 )) && JFS_ROUTE_ROTATION_ALLOWED=1
            target_info="${JFS_VERSION:-未解析} / Darwin $JFS_ARCH；Engine：${JFS_ENGINE:-不适用}；原始源：${JFS_SOURCE_URL:-${(j:, :)bases}}"
            if [[ "$previous_target" != "$target_info" ]]; then
                [[ -z "${JFS_TRUST_NOTE:-}" ]] || jfs_route_note "$log_file" "ℹ $JFS_TRUST_NOTE"
                limits="每候选连接2秒/总计6秒，小样本≤256KiB"
                [[ "$JFS_MODE" != git ]] || limits="Git 引用查询限时6秒，超时后放宽至12秒"
                jfs_route_note "$log_file" "▶ SDK网络检测：$target_info；$limits。"
                previous_target="$target_info"
            fi
            tasks=() ids=() candidate_bases=() candidate_modes=() candidate_proxies=(); id=0
            for base in "${bases[@]}"; do
                for (( index=1; index<=${#JFS_PROXY_MODES}; index++ )); do
                    (( id++ )); ids+=("$id"); candidate_bases+=("$base"); candidate_modes+=("$JFS_PROXY_MODES[index]"); candidate_proxies+=("$JFS_PROXY_URLS[index]")
                    jfs_route_probe "$id" "$base" "$JFS_PROXY_MODES[index]" "$JFS_PROXY_URLS[index]" & tasks+=($!)
                done
            done
            probe_codes=() timed_out=0 missing_ref=0 interrupted=0
            for task in "${tasks[@]}"; do
                result=0
                wait "$task" 2>/dev/null || result=$?
                case "$result" in 129|130|131|143) interrupted="$result" ;; esac
                probe_codes+=("$result")
            done
            (( interrupted == 0 )) || return "$interrupted"
            best=""; best_speed=-1; best_ttfb=999; best_priority=-1
            local reference_prefix="" sample_prefix=""
            for id in "${ids[@]}"; do
                if [[ "$probe_codes[id]" == 0 && -s "$JFS_PROBE_DIR/probe.$id.valid" ]]; then
                    sample_prefix="$(/bin/dd if="$JFS_PROBE_DIR/probe.$id.body" bs=4096 count=1 2>/dev/null | /usr/bin/shasum -a 256 | /usr/bin/awk '{print $1}')"
                    if [[ -n "$reference_prefix" && "$sample_prefix" != "$reference_prefix" ]]; then
                        jfs_route_note "$log_file" "⚠ 候选${id}与同一目标的其它有效样本前缀/引用不一致，拒绝。"
                        continue
                    fi
                    reference_prefix="$sample_prefix"
                    local route_id="$(jfs_route_fingerprint "$candidate_bases[id]" "$candidate_modes[id]" "$candidate_proxies[id]")"
                    if (( JFS_ROUTE_ROTATION_ALLOWED )) && jfs_route_is_cooling "$route_id" "$now"; then
                        jfs_route_note "$log_file" "➤ 候选${id}小样本有效，但其真实获取刚失败，AUTO冷却60秒；优先尝试其它已验证路线。"
                        continue
                    fi
                    IFS=$'\t' read -r speed ttfb bytes < "$JFS_PROBE_DIR/probe.$id.valid"
                    if [[ "$mode" == git ]]; then speed=$(( 1.0/(ttfb+0.001) )); fi
                    if [[ "$mode" == git ]]; then
                        jfs_route_note "$log_file" "✓ 候选$id：$JFS_SOURCE_URL；网络：${candidate_modes[id]} ${candidate_proxies[id]}；Git目标ref查询=${ttfb}s；引用元数据=${bytes}B。"
                    else
                        jfs_route_note "$log_file" "✓ 候选$id：${candidate_bases[id]:-$JFS_SOURCE_URL}；网络：${candidate_modes[id]} ${candidate_proxies[id]}；首字节=${ttfb}s；样本=${bytes}B；吞吐=${speed}B/s。"
                    fi
                    jfs_route_priority "$candidate_bases[id]" "$candidate_modes[id]" "$speed" "$ttfb"
                    if (( JFS_PRIORITY > best_priority || (JFS_PRIORITY == best_priority &&
                          (speed > best_speed || (speed == best_speed && ttfb < best_ttfb))) )); then
                        best="$id" best_priority="$JFS_PRIORITY" best_speed="$speed" best_ttfb="$ttfb"
                    fi
                else
                    result="${probe_codes[id]}"
                    case "$JFS_MODE:$result" in
                        git:124|*:28) reason="超时"; (( ++timed_out )) ;;
                        git:2) reason="找不到目标引用"; (( ++missing_ref )) ;;
                        git:128) reason="Git 连接或访问失败" ;;
                        *:6) reason="域名解析失败" ;;
                        *:7) reason="连接失败" ;;
                        *) reason="响应或目标对象校验失败" ;;
                    esac
                    jfs_route_note "$log_file" "⚠ 第${attempt}轮候选${id}：${candidate_bases[id]:-$JFS_SOURCE_URL}；网络：${candidate_proxies[id]:-$candidate_modes[id]}；$reason（$result）。" detail
                fi
            done
            if (( missing_ref && missing_ref == ${#ids} )); then
                jfs_route_note "$log_file" "✖ Git 仓库没有请求的引用：${JOBS_FLUTTER_ROUTE_GIT_REF:-$JFS_VERSION}。"
                return 2
            fi
            failures="${#ids} 条路线均未通过"
            if (( ${#ids} == 1 )) && [[ -n "$reason" ]]; then failures="$reason"; fi
            if (( timed_out )); then
                (( ${#ids} == 1 )) || failures+="，其中 ${timed_out} 条超时"
                JFS_GIT_PROBE_TIMEOUT=12
            fi
            if [[ -n "$best" ]]; then
                jfs_route_data cache-write "$cache" "$key" "$now" "$candidate_bases[best]" "$candidate_modes[best]" "$candidate_proxies[best]" "$JFS_OBJECT" "$JFS_SHA" "$JFS_SIZE" "$JFS_MD5" "$JFS_VERSION" >/dev/null || return 1
                data="$(jfs_route_data cache-read "$cache" "$key" "$now")" || return 1
                selected_reason='实测指标最高'
                (( ! best_priority )) || selected_reason='地区首选路线测速达标'
                jfs_route_note "$log_file" "➤ 选用候选$best（${candidate_bases[best]:-$JFS_SOURCE_URL}，$candidate_modes[best]）：身份校验通过，$selected_reason；仅本轮SDK进程及子进程生效，退出后按原入口启动即撤回。"
                jfs_route_apply_cache "$data"; return 0
            fi
        fi
        if [[ "${JOBS_FLUTTER_ROUTE_PREPARE_ONCE:-0}" == 1 ]]; then jfs_route_note "$log_file" "⚠ SDK网络不可达，本轮有界检测已结束；返回上层原有网络重试/双栈回退。"; return 75; fi
        jfs_route_note "$log_file" "⚠ SDK网络第${attempt}轮没有可验证可用路线（$failures），${delay}秒后重测，Ctrl+C 取消。"
        /bin/sleep "$delay" || return 130
        (( attempt++ )); (( delay>=30 )) || delay=$((delay*2)); (( delay<=30 )) || delay=30
    done
}
# 下载失败只删除本模块自己的路线缓存，不清理SDK或用户下载片段。
jobs_flutter_route_invalidate() {
    if [[ "${JFS_ROUTE_ROTATION_ALLOWED:-0}" == 1 && -n "${JFS_ROUTE_SELECTED_ROUTE:-}" && "$JFS_ROUTE_FAILED_FILE" == "$JFS_ROUTE_CACHE_DIR/"*.failed ]]; then
        print -r -- "$(/bin/date +%s) $JFS_ROUTE_SELECTED_ROUTE" >> "$JFS_ROUTE_FAILED_FILE"
        /bin/chmod 600 "$JFS_ROUTE_FAILED_FILE"
        jfs_route_note "${JFS_ROUTE_LOG:-}" '➤ 本次实际获取失败，AUTO候选已短时冷却，下一轮优先其它已验证路线；显式配置不变。'
    fi
    [[ -z "${JFS_ROUTE_SELECTED_CACHE:-}" || "$JFS_ROUTE_SELECTED_CACHE" != "$JFS_ROUTE_CACHE_DIR/"*.json ]] || /bin/rm -f -- "$JFS_ROUTE_SELECTED_CACHE"
}
# 普通入口：独立子进程内选择路线和运行SDK，完整保留命令参数、stdin及stdout。
jobs_flutter_sdk_retry() {
    setopt LOCAL_OPTIONS LOCAL_TRAPS
    unsetopt NOUNSET
    local title="$1" log_file="$2" sdk="$3" version="$4" child="" result=0 cancelled=0 token=""; shift 4
    jfs_route_cache_init || return 1
    if [[ -z "$sdk" ]]; then
        for token in "$@"; do [[ "$token" == */bin/flutter ]] && sdk="${token:A:h:h}" && break; done
        [[ -n "$sdk" || ! -d "$PWD/.fvm/flutter_sdk" ]] || sdk="${PWD}/.fvm/flutter_sdk"
        [[ -n "$sdk" || -z "${commands[flutter]:-}" ]] || sdk="${commands[flutter]:A:h:h}"
    fi
    trap 'cancelled=130; [[ -z "$child" ]] || jfs_route_stop_tree "$child"' INT
    trap 'cancelled=143; [[ -z "$child" ]] || jfs_route_stop_tree "$child"' TERM
    trap 'cancelled=129; [[ -z "$child" ]] || jfs_route_stop_tree "$child"' HUP
    (
        local attempt=1 delay=2 code=0 name="" offset=0 detail="" route_mode="" JFS_REGION=unknown JFS_ARCHIVE_FLOOR=131072

        local -A original_values original_set
        for name in FLUTTER_STORAGE_BASE_URL HTTP_PROXY HTTPS_PROXY ALL_PROXY http_proxy https_proxy all_proxy NO_PROXY no_proxy GIT_HTTP_LOW_SPEED_LIMIT GIT_HTTP_LOW_SPEED_TIME; do original_set[$name]="${+parameters[$name]}"; original_values[$name]="${(P)name}"; done
        while true; do
            for name in ${(k)original_set}; do if [[ "$original_set[$name]" == 1 ]]; then export "$name=$original_values[$name]"; else unset "$name"; fi; done
            route_mode="${JOBS_FLUTTER_ROUTE_MODE:-dart}"
            if [[ "${JOBS_FLUTTER_ROUTE_LEGACY_FVM_AUTO:-0}" == 1 && -s "$sdk/bin/internal/engine.version" ]]; then
                route_mode=platform
                jfs_route_note "$log_file" 'ℹ 旧FVM源码已落地，按其当前engine代表制品检测；后续Git仍保持原源，不把当前engine冒称新版本。'
            fi
            jobs_flutter_route_prepare "$sdk" "$version" "$log_file" "$route_mode" || exit $?
            # 只剩一条通路或已轮过可用来源时，允许低带宽持续推进。
            if [[ "$route_mode" == archive ]] && (( ! JFS_ROUTE_ROTATION_ALLOWED || attempt > 2 )); then
                JFS_ARCHIVE_FLOOR=1024
            fi
            if [[ "$route_mode" == git && "${JFS_FVM_MIRROR_ELIGIBLE:-0}" == 1 ]]; then
                (( ${+GIT_HTTP_LOW_SPEED_LIMIT} )) || export GIT_HTTP_LOW_SPEED_LIMIT=$(( attempt <= 2 ? 131072 : 1024 ))
                (( ${+GIT_HTTP_LOW_SPEED_TIME} )) || export GIT_HTTP_LOW_SPEED_TIME=20
            fi
            if [[ "$route_mode" == dart && "${JFS_WARM:-0}" == 1 && "${JFS_IDENTITY_UNRESOLVED:-0}" != 1 ]]; then
                jfs_route_note "$log_file" "▶ $title；使用本地 SDK。"
            else
                jfs_route_note "$log_file" "▶ $title；SDK获取第${attempt}次。"
            fi
            offset=0; [[ ! -f "$log_file" ]] || offset="$(/usr/bin/wc -c < "$log_file")"
            [[ "${JOBS_SDK_LOG_REPLACED:-0}" != 1 ]] || offset=0
            code=0
            if [[ "${JOBS_FLUTTER_ROUTE_CAPTURE_OUTPUT:-0}" == 1 ]]; then
                "$@" > >(/usr/bin/tee -a "$log_file") 2> >(/usr/bin/tee -a "$log_file" >&2) || code=$?
            else
                "$@" || code=$?
            fi
            if [[ "${JOBS_FLUTTER_ROUTE_ONCE:-0}" == 1 ]]; then exit "$code"; fi
            detail=""; [[ ! -f "$log_file" ]] || detail="$(/usr/bin/tail -c +$((offset+1)) "$log_file" | /usr/bin/tail -c 65536)"
            if (( code==0 )) && print -r -- "$detail" | /usr/bin/grep -Eqi 'Failed to download|Error downloading|Unable to download|Could not download|Download failed'; then
                jfs_route_note "$log_file" '✖ SDK 命令返回（0），下载结果校验失败。' 0
                code=1
            fi
            (( code!=0 )) || exit 0
            case "$code" in 126|127|129|130|131|137|143) exit "$code" ;; esac
            if print -r -- "$detail" | /usr/bin/grep -Eqi 'Permission denied|Operation not permitted|No space left|Bad CPU type|No available formula|No formulae found|Failed to find package|unknown option|invalid argument|bad substitution|syntax error|read-only variable|Exec format error|license.*(not accepted|rejected)'; then exit "$code"; fi
            jobs_flutter_route_invalidate
            jfs_route_note "$log_file" "⚠ SDK获取未完成（$code），已使本轮路线缓存失效；${delay}秒后重测并重试。" "$code"
            /bin/sleep "$delay" || exit 130
            (( attempt++ )); (( delay>=30 )) || delay=$((delay*2)); (( delay<=30 )) || delay=30
        done
    ) <&0 &
    child=$!
    wait "$child" || result=$?
    (( cancelled==0 )) || return "$cancelled"
    return "$result"
}
# 业务只执行一次；调用方先单独使用--version准备SDK，不因业务失败重复构建/运行。
jobs_flutter_sdk_once() {
    JOBS_FLUTTER_ROUTE_ONCE=1 jobs_flutter_sdk_retry "$@"
}
# 仅静态确认文本FVM入口依赖PATH Dart时，准备其真正的Flutter Dart宿主。
# stdout保持空，避免污染 FVM_BIN=$(finder) 等机器输出。
jobs_flutter_fvm_runtime() {
    setopt LOCAL_OPTIONS
    unsetopt NOUNSET
    local title="$1" log_file="$2" manager="$3" kind="" body="" dart_bin="" sdk="" expected=""
    [[ -r "$manager" && -f "$manager" ]] || return 0
    manager="${manager:A}"
    kind="$(/usr/bin/file -b "$manager" 2>/dev/null)" || return 0
    case "$kind" in *Mach-O*|*ELF*) return 0 ;; *text*|*script*) ;; *) return 0 ;; esac
    body="$(/usr/bin/head -c 65536 "$manager")"
    # A local dart function/alias or changed PATH cannot prove an external dependency.
    print -r -- "$body" | /usr/bin/grep -Eq '^[[:space:]]*((function[[:space:]]+)?dart[[:space:]]*\(|alias[[:space:]]+dart=|export[[:space:]]+PATH=|PATH=)' && return 0
    print -r -- "$body" | /usr/bin/grep -Eq '^[[:space:]]*((exec|command|if)[[:space:]]+)?dart([[:space:];]|$)|^#![[:space:]]*/usr/bin/env([[:space:]]+-S)?[[:space:]]+dart([[:space:]]|$)' || return 0
    dart_bin="$(whence -p dart 2>/dev/null)" || return 0
    dart_bin="${dart_bin:A}"
    [[ "${dart_bin:t}" == dart && "${dart_bin:h:t}" == bin ]] || return 0
    sdk="${dart_bin:h:h}"
    [[ -x "$sdk/bin/flutter" && -f "$sdk/bin/internal/update_dart_sdk.sh" && -f "$sdk/bin/internal/shared.sh" ]] || return 0
    # Standalone/native Dart is already executable and must not trigger another SDK.
    kind="$(/usr/bin/file -b "$dart_bin" 2>/dev/null)" || return 0
    case "$kind" in *Mach-O*|*ELF*) return 0 ;; *text*|*script*) ;; *) return 0 ;; esac
    /usr/bin/grep -Eq 'shared\.sh|cache/dart-sdk' "$dart_bin" || return 0
    expected="${FLUTTER_PREBUILT_ENGINE_VERSION:-}"
    [[ -n "$expected" || ! -f "$sdk/bin/internal/engine.version" ]] || expected="$(<"$sdk/bin/internal/engine.version")"
    if [[ -n "$expected" && -x "$sdk/bin/cache/dart-sdk/bin/dart" && -f "$sdk/bin/cache/engine-dart-sdk.stamp" && "$(<"$sdk/bin/cache/engine-dart-sdk.stamp")" == "$expected" ]]; then return 0; fi
    jfs_route_note "$log_file" '▶ FVM文本入口依赖当前PATH的Flutter Dart shim；先准备该真实运行时，再查询FVM元数据。'
    JOBS_FLUTTER_ROUTE_MODE=dart JOBS_FLUTTER_ROUTE_CAPTURE_OUTPUT=1 \
        jobs_flutter_sdk_retry "$title" "$log_file" "$sdk" '' "$sdk/bin/flutter" --version >&2
}

# 小型只读命令必须有界；仅过滤后的上下文字段通过stdout，不落完整环境JSON。
jfs_fvm_timed() (
    local child_pid='' started=$SECONDS result=0 seconds=10
    if [[ "$1" == --download ]]; then shift; seconds=0; fi
    trap '[[ -z "$child_pid" ]] || jfs_route_stop_tree "$child_pid"; exit 130' INT
    trap '[[ -z "$child_pid" ]] || jfs_route_stop_tree "$child_pid"; exit 143' TERM
    trap '[[ -z "$child_pid" ]] || jfs_route_stop_tree "$child_pid"; exit 129' HUP
    "$@" <&0 &
    child_pid=$!
    while /bin/kill -0 "$child_pid" 2>/dev/null; do
        if (( seconds > 0 && SECONDS-started>=seconds )); then
            jfs_route_stop_tree "$child_pid"
            wait "$child_pid" 2>/dev/null
            return 124
        fi
        /bin/sleep 0.1
    done
    wait "$child_pid" || result=$?
    return "$result"
)
# FVM context包含完整环境，仅在内存管道筛选实际Git源和SDK缓存位置。
jfs_fvm_context_fields() {
    local fvm_bin="$1" requested="$2"
    "$fvm_bin" api context 2>/dev/null | /usr/bin/ruby -rjson -e '
      begin
        c=JSON.parse(STDIN.read).fetch("context")
        url=c["flutterUrl"]; cache=c["versionsCachePath"]; wanted=ARGV.fetch(0)
        if wanted.include?("/")
          fork=wanted.split("/",2).first; forks=(c["config"]||{})["forks"]
          entry=forks.is_a?(Hash) ? forks[fork] : nil
          url=entry if entry.is_a?(String)
          url=entry["url"] || entry["flutterUrl"] if entry.is_a?(Hash)
          raise "unresolved fork" if entry.nil?
        end
        raise "missing fields" unless url.is_a?(String) && !url.empty? && cache.is_a?(String) && cache.start_with?("/")
        raise "unsafe fields" if [url,cache].any?{|s|s.match?(/[\x00-\x1f\x7f]/)}
        STDOUT.write([url,cache,((c["config"]||{}).key?("flutterUrl") || ENV.key?("FVM_FLUTTER_URL")) ? "configured" : "default"].join("\t"))
      rescue StandardError
        exit 1
      end
    ' "$requested"
    local -a command_status=("${pipestatus[@]}")
    (( command_status[1]==0 && command_status[2]==0 ))
}
# 老FVM无context API时只读既有配置，不改用户源，不从版本目录猜fork仓库。
jfs_fvm_legacy_fields() {
    /usr/bin/ruby -rjson -e '
      begin
        wanted=ARGV.fetch(0); root=ENV.fetch("HOME")
        cfg={}; file=File.join(root,"Library/Application Support/fvm/.fvmrc")
        cfg=JSON.parse(File.read(file)) if File.file?(file)
        [File.join(Dir.pwd,".fvmrc"),File.join(Dir.pwd,".fvm/fvm_config.json")].each do |project_file|
          if File.file?(project_file)
            project=JSON.parse(File.read(project_file)); cfg=cfg.merge(project); break
          end
        end
        url=ENV.key?("FVM_FLUTTER_URL") ? ENV["FVM_FLUTTER_URL"] : cfg["flutterUrl"]
        url="https://github.com/flutter/flutter.git" if url.nil?
        cache=ENV["FVM_CACHE_PATH"] || ENV["FVM_HOME"] || cfg["cachePath"]
        cache=File.join(root,File.directory?(File.join(root,".fvm/versions")) ? ".fvm" : "fvm") if cache.nil? || cache.empty?
        cache=File.join(cache,"versions")
        if wanted.include?("/")
          forks=cfg["forks"]; entry=forks.is_a?(Hash) ? forks[wanted.split("/",2).first] : nil
          url=entry if entry.is_a?(String)
          url=entry["url"] || entry["flutterUrl"] if entry.is_a?(Hash)
          raise "unresolved fork" if entry.nil?
        end
        raise "unsafe fields" unless url.is_a?(String) && !url.empty? && cache.start_with?("/")
        raise "unsafe fields" if [url,cache].any?{|s|s.match?(/[\x00-\x1f\x7f]/)}
        STDOUT.write([url,cache,(cfg.key?("flutterUrl") || ENV.key?("FVM_FLUTTER_URL")) ? "configured" : "default"].join("\t"))
      rescue StandardError
        exit 1
      end
    ' "$1"
}
# 只对固定公开镜像执行 Git。当前工程或用户的 credential、extraHeader、insteadOf 不随请求带出。
jfs_fvm_public_git() (
    local isolated_home="$1"
    shift
    cd -- "$isolated_home" || return 1
    /usr/bin/env -u GIT_CONFIG -u GIT_CONFIG_PARAMETERS -u GIT_DIR -u GIT_WORK_TREE -u GIT_INDEX_FILE -u GIT_COMMON_DIR \
        -u GIT_OBJECT_DIRECTORY -u GIT_ALTERNATE_OBJECT_DIRECTORIES -u GIT_ASKPASS -u SSH_ASKPASS \
        -u GIT_SSL_NO_VERIFY -u GIT_SSL_CERT -u GIT_SSL_KEY -u GIT_TEMPLATE_DIR \
        HOME="$isolated_home" XDG_CONFIG_HOME="$isolated_home" GIT_CONFIG_COUNT=0 GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 \
        GIT_NO_REPLACE_OBJECTS=1 GIT_TERMINAL_PROMPT=0 /usr/bin/git -c init.templateDir= -c core.hooksPath=/dev/null \
        -c credential.helper= -c http.extraHeader= -c http.followRedirects=false "$@"
)

# 地区优选或 GitHub 获取失败时，只给尚未安装的官方正式版补齐源码。
# 先用官方发布记录核验 Git 对象，再将完整 checkout 原子移入 FVM 版本目录。
jfs_fvm_seed_verified_release() (
    [[ "${JFS_REGION:-unknown}" == CN ]] || return 1
    local sdk="$1" version="$2" source_url="$3" log_file="$4" manifest="" proof="" release="" tag="" commit=""
    local mirror='https://mirrors.tuna.tsinghua.edu.cn/git/flutter-sdk.git' stage="" checkout="" ref="" result=0 index=0 actual=""
    [[ "${JFS_FVM_MIRROR_ELIGIBLE:-0}" == 1 && ( "$source_url" == https://github.com/flutter/flutter.git || "$source_url" == https://github.com/flutter/flutter ) ]] || return 1
    [[ "$version" == stable || "$version" =~ '^v?[0-9]+\.[0-9]+\.[0-9]+$' ]] || return 1
    [[ ! -e "$sdk" && ! -L "$sdk" ]] || return 1
    # 用户已有 Git URL 重写时，继续由原 FVM 来源负责下载。
    [[ "$(GIT_TERMINAL_PROMPT=0 /usr/bin/git ls-remote --get-url "$source_url" 2>/dev/null)" == "$source_url" ]] || return 1
    local -a JFS_MANIFEST_URLS
    jfs_route_manifest_urls
    for manifest in "${JFS_MANIFEST_URLS[@]}"; do
        if jfs_route_fetch_json "$manifest" "$JFS_PROBE_DIR/fvm-release.json"; then
            release="$(jfs_route_data stable-git-release "$JFS_PROBE_DIR/fvm-release.json" "$version" 2>/dev/null)" && break
            release=""
        fi
    done
    [[ -n "$release" ]] || return 1
    case "$manifest" in
        https://storage.flutter-io.cn/*) proof='CFUG 镜像清单 + 清华 TUNA Git 标签核对' ;;
        https://mirror.sjtu.edu.cn/*) proof='上海交大镜像清单 + 清华 TUNA Git 标签核对' ;;
        *) proof='Google 官方发布清单 + 清华 TUNA Git 标签核对' ;;
    esac
    IFS=$'\t' read -r tag commit <<< "$release"
    ref="refs/tags/$tag"
    /bin/mkdir -p -- "${sdk:h}" || return 1
    stage="$(/usr/bin/mktemp -d "${sdk:h}/.jobs-fvm-release.XXXXXX")" || return 1
    trap '[[ -z "$stage" ]] || /bin/rm -rf -- "$stage"' EXIT
    checkout="$stage/sdk"
    jfs_fvm_public_git "$stage" init --quiet "$checkout" || return 1
    for (( index=1; index<=${#JFS_PROXY_MODES}; index++ )); do
        (
            jfs_route_apply_proxy "$JFS_PROXY_MODES[index]" "$JFS_PROXY_URLS[index]"
            jfs_fvm_timed jfs_fvm_public_git "$stage" ls-remote --exit-code "$mirror" "$ref" "$ref^{}" > "$stage/ref" 2> "$stage/error" || exit $?
            # 附注标签以剥离后的提交为准，轻量标签直接比较 ref。
            actual="$(/usr/bin/awk -v ref="$ref" '$2==ref {tag=$1} $2==ref "^{}" {peeled=$1} END {print peeled ? peeled : tag}' "$stage/ref")"
            [[ "$actual" == "$commit" ]] || exit 1
            jfs_route_note "$log_file" "➤ 已核验 Git 镜像，$proof：$tag 对应提交 $commit。清单：$manifest；正在取得该 tag。"
            (( ${+GIT_HTTP_LOW_SPEED_LIMIT} )) || export GIT_HTTP_LOW_SPEED_LIMIT=$(( ${attempt:-1} <= 2 ? 131072 : 1024 ))
            (( ${+GIT_HTTP_LOW_SPEED_TIME} )) || export GIT_HTTP_LOW_SPEED_TIME=20
            jfs_fvm_timed --download jfs_fvm_public_git "$stage" -C "$checkout" fetch --depth=1 --no-tags --no-recurse-submodules "$mirror" "$ref:$ref"
        )
        result=$?
        case "$result" in 0) break ;; 129|130|131|137|143) return "$result" ;; esac
    done
    (( index <= ${#JFS_PROXY_MODES} )) || return 1
    actual="$(jfs_fvm_public_git "$stage" -C "$checkout" rev-parse "$ref^{commit}")" || return 1
    [[ "$actual" == "$commit" ]] || { jfs_route_note "$log_file" '✖ 获取期间镜像标签已变化，未安装。'; return 1; }
    jfs_fvm_public_git "$stage" -C "$checkout" remote add origin "$source_url" || return 1
    if [[ "$version" == stable ]]; then
        jfs_fvm_public_git "$stage" -C "$checkout" checkout --quiet -b stable "$commit" || return 1
        jfs_fvm_public_git "$stage" -C "$checkout" config branch.stable.remote origin || return 1
        jfs_fvm_public_git "$stage" -C "$checkout" config branch.stable.merge refs/heads/stable || return 1
    else
        jfs_fvm_public_git "$stage" -C "$checkout" checkout --quiet --detach "$commit" || return 1
    fi
    [[ -x "$checkout/bin/flutter" ]] || return 1
    jfs_route_data publish-checkout "$checkout" "$sdk" >/dev/null || return 1
    jfs_route_note "$log_file" "✓ 已校验并放入 FVM 版本目录：$sdk；新 checkout 保留官方 origin。"
)

# 把Git获取返回零但缺SDK入口的残缺安装继续留在获取阶段。
jfs_fvm_install_once() {
    local log_file="$1" sdk="$2" fvm_bin="$3" version="$4" code=0
    shift 4
    "$fvm_bin" install "$version" "$@" 2>&1 | /usr/bin/tee -a "$log_file"
    code=${pipestatus[1]}
    (( code==0 )) || return "$code"
    [[ -x "$sdk/bin/flutter" ]] || { jfs_route_note "$log_file" '⚠ FVM返回成功但Flutter入口缺失，将重新获取。'; return 1; }
}
# 旧组合通道先验证同一实际网络环境可读原Git，再执行安装，不能重写其来源。
jfs_fvm_combined_once() {
    local log_file="$1" sdk="$2" fvm_bin="$3" version="$4" url="$5" ref="$6" code=0
    shift 6
    if [[ "${JFS_FVM_MIRROR_ELIGIBLE:-0}" == 1 && "${JFS_REGION:-}" == CN ]]; then
        jfs_fvm_seed_verified_release "$sdk" "$version" "$url" "$log_file" || code=$?
        case "$code" in
            0) jfs_fvm_install_once "$log_file" "$sdk" "$fvm_bin" "$version" "$@"; return $? ;;
            129|130|131|137|143) return "$code" ;;
        esac
        code=0
    fi
    jfs_fvm_timed /usr/bin/env GIT_TERMINAL_PROMPT=0 GIT_OPTIONAL_LOCKS=0 "${JOBS_FLUTTER_ROUTE_GIT:-/usr/bin/git}" -c protocol.version=2 ls-remote --exit-code "$url" "$ref" >/dev/null 2>&1 || code=$?
    case "$code" in 129|130|131|137|143) return "$code" ;; esac
    if (( code != 0 )); then
        jfs_route_note "$log_file" "⚠ FVM组合通道的原Git源未通过有界检查（$code）。" "$code"
        return "$code"
    fi
    jfs_fvm_install_once "$log_file" "$sdk" "$fvm_bin" "$version" "$@"
}
# 先读FVM生效上下文，优先分离Git和SDK自举；原生附加参数及用户fork保持。
jobs_flutter_fvm_install() {
    setopt LOCAL_OPTIONS
    unsetopt NOUNSET
    local title="$1" log_file="$2" fvm_bin="$3" version="$4" fields='' source_url='' versions='' sdk='' help_text='' code=0
    local no_setup=0 setup_flag='' ref='' token='' provenance='' JFS_FVM_MIRROR_ELIGIBLE=0
    local -a install_args=()
    shift 4
    [[ -n "$version" && "$version" != -* && "$version" != /* && "$version" != *$'\n'* && "$version" != *$'\r'* && "/$version/" != */../* && "/$version/" != */./* ]] || { jfs_route_note "$log_file" '✖ FVM版本为空或路径无效。'; return 2; }
    jobs_flutter_fvm_runtime "${title}：FVM所需Dart运行时" "$log_file" "$fvm_bin" || return $?
    fields="$(jfs_fvm_timed jfs_fvm_context_fields "$fvm_bin" "$version")" || code=$?
    case "$code" in 129|130|137|143) return "$code" ;; esac
    if [[ -z "$fields" ]]; then fields="$(jfs_fvm_legacy_fields "$version")" || { jfs_route_note "$log_file" '✖ 无法可靠取得FVM源/缓存配置，保留原配置并停止。'; return 2; }; fi
    IFS=$'\t' read -r source_url versions provenance <<< "$fields"
    sdk="${versions%/}/$version"
    if [[ "$provenance" == default && ${+FVM_FLUTTER_URL} == 0 && ${+JOBS_FLUTTER_ROUTE_SOURCE_URL} == 0 && ${+FLUTTER_GIT_URL} == 0 &&
          ${+FLUTTER_STORAGE_BASE_URL} == 0 && ${+JOBS_FLUTTER_ROUTE_CURL_CONFIG} == 0 &&
          ! -e "$sdk" && ! -L "$sdk" ]]; then JFS_FVM_MIRROR_ELIGIBLE=1; fi
    # 已存在的fork缓存以其真实origin为准，不将自定义仓库改为官方。
    if [[ -d "$sdk/.git" || -f "$sdk/.git" ]]; then
        token="$(/usr/bin/env -u GIT_DIR -u GIT_INDEX_FILE -u GIT_WORK_TREE -u GIT_COMMON_DIR /usr/bin/git --no-optional-locks -c core.fsmonitor=false -C "$sdk" remote get-url origin 2>/dev/null)" && source_url="$token"
    fi
    help_text="$(jfs_fvm_timed "$fvm_bin" install --help 2>/dev/null)" || code=$?
    case "$code" in 129|130|137|143) return "$code" ;; esac
    if [[ "$help_text" == *'--[no-]setup'* || "$help_text" == *'--no-setup'* ]]; then setup_flag=--no-setup
    elif [[ "$help_text" == *'--skip-setup'* ]]; then setup_flag=--skip-setup
    fi
    for token in "$@"; do
        case "$token" in
            --no-setup|--skip-setup) no_setup=1 ;;
            --setup|-s) ;;
            *) install_args+=("$token") ;;
        esac
    done
    token="${version##*/}"
    ref="refs/tags/${token#v}"
    case "$token" in stable|beta|dev|main|master) ref="refs/heads/$token" ;; esac
    [[ "$token" =~ '^[0-9a-fA-F]{7,40}$' ]] && ref=HEAD
    if [[ -n "$setup_flag" ]]; then
        install_args+=("$setup_flag")
        JOBS_FLUTTER_ROUTE_MODE=git JOBS_FLUTTER_ROUTE_SOURCE_URL="$source_url" JOBS_FLUTTER_ROUTE_GIT_REF="$ref" \
            jobs_flutter_sdk_retry "${title}：原Git源获取" "$log_file" "$sdk" "$version" jfs_fvm_install_once "$log_file" "$sdk" "$fvm_bin" "$version" "${install_args[@]}" || return $?
    else
        # 老版没有关闭自举的能力时，制品路线先选定，再验证同环境原Git源可用。
        [[ "$no_setup" == 0 ]] || { jfs_route_note "$log_file" '✖ 当前FVM无法兑现显式仅安装、不自举的要求；未执行安装。'; return 2; }
        local legacy_mode=git legacy_auto=1
        case "${source_url%/}" in
            https://github.com/flutter/flutter|https://github.com/flutter/flutter.git)
                if [[ "$token" == stable || "$token" == beta || "$token" == dev || "$token" =~ '^v?[0-9]+\.[0-9]+\.[0-9]+([-+].*)?$' ]]; then legacy_mode=archive; legacy_auto=0; fi ;;
        esac
        if (( legacy_auto )); then
            jfs_route_note "$log_file" 'ℹ 旧FVM无法分离自举且目标无可信公开archive：先检测原Git来源；源码形成后再检测实际engine制品，不宣称首轮已验证未知二进制。'
        fi
        JOBS_FLUTTER_ROUTE_MODE="$legacy_mode" JOBS_FLUTTER_ROUTE_LEGACY_FVM_AUTO="$legacy_auto" \
        JOBS_FLUTTER_ROUTE_SOURCE_URL="$source_url" JOBS_FLUTTER_ROUTE_GIT_REF="$ref" \
            jobs_flutter_sdk_retry "${title}：Git与制品组合通道" "$log_file" "$sdk" "$version" jfs_fvm_combined_once "$log_file" "$sdk" "$fvm_bin" "$version" "$source_url" "$ref" "${install_args[@]}" || return $?
    fi
    (( no_setup==0 )) || return 0
    JOBS_FLUTTER_ROUTE_MODE=dart \
        JOBS_FLUTTER_ROUTE_CAPTURE_OUTPUT=1 jobs_flutter_sdk_retry "${title}：Dart/引擎自举" "$log_file" "$sdk" "$version" "$sdk/bin/flutter" --version
}

# 升级使用同一选中网络环境检查原跟踪Git，再执行原命令；Git失败也使候选降权。
jfs_flutter_upgrade_once() {
    local log_file="$1" sdk="$2" url="$3" ref="$4" code=0
    shift 4
    jfs_fvm_timed /usr/bin/env GIT_TERMINAL_PROMPT=0 GIT_OPTIONAL_LOCKS=0 \
        "${JOBS_FLUTTER_ROUTE_GIT:-/usr/bin/git}" -c protocol.version=2 \
        ls-remote --exit-code "$url" "$ref" >/dev/null 2>&1 || code=$?
    (( code==0 )) || { jfs_route_note "$log_file" "⚠ SDK升级的原Git跟踪ref在同一网络环境中不可读（$code）；本轮未执行upgrade。" "$code"; return "$code"; }
    "$@" || return $?
    local engine_file="$sdk/bin/cache/engine.stamp"
    [[ -f "$engine_file" ]] || engine_file="$sdk/bin/internal/engine.version"
    [[ -x "$sdk/bin/cache/dart-sdk/bin/dart" && -f "$engine_file" && -f "$sdk/bin/cache/engine-dart-sdk.stamp" ]] && \
        /usr/bin/cmp -s "$engine_file" "$sdk/bin/cache/engine-dart-sdk.stamp" || {
        jfs_route_note "$log_file" '⚠ upgrade返回成功但目标SDK原生Dart/engine stamp仍未就绪，保留在SDK获取阶段。'
        return 1
    }
}
# sdk/channel都来自明确参数或真实本地SDK，不把目录名和公共stable当成用户的升级目标。
jobs_flutter_upgrade() {
    setopt LOCAL_OPTIONS
    unsetopt NOUNSET
    local title="$1" log_file="$2" sdk="$3" requested="$4" branch='' remote='' url='' ref='' target='' mode='' token=''
    shift 4
    (( $#>0 )) || return 2
    if [[ -z "$sdk" ]]; then
        for token in "$@"; do [[ "$token" == */bin/flutter ]] && sdk="${token:A:h:h}" && break; done
        [[ -n "$sdk" || ! -d "$PWD/.fvm/flutter_sdk" ]] || sdk="$PWD/.fvm/flutter_sdk"
        [[ -n "$sdk" || -z "${commands[flutter]:-}" ]] || sdk="${commands[flutter]:A:h:h}"
    fi
    [[ -d "$sdk/.git" || -f "$sdk/.git" ]] || { jfs_route_note "$log_file" '✖ 无法定位SDK原Git仓库，未猜测来源或执行升级。'; return 2; }
    # 只读当前SDK配置，忽略其它仓库遗留的Git目录环境变量。
    local -a local_git=(/usr/bin/env -u GIT_DIR -u GIT_INDEX_FILE -u GIT_WORK_TREE -u GIT_COMMON_DIR \
        "${JOBS_FLUTTER_ROUTE_GIT:-/usr/bin/git}" --no-optional-locks -c core.fsmonitor=false -C "$sdk")
    branch="$("${local_git[@]}" symbolic-ref --quiet --short HEAD 2>/dev/null)" || {
        jfs_route_note "$log_file" '✖ SDK不在可升级的跟踪分支，保留原版本；未猜测频道。'
        return 2
    }
    [[ -n "$branch" && "$branch" != *$'\n'* && "$branch" != *$'\r'* ]] || return 2
    remote="$("${local_git[@]}" config --get "branch.$branch.remote" 2>/dev/null)" || remote=origin
    [[ -n "$remote" && "$remote" != . ]] || { jfs_route_note "$log_file" '✖ SDK跟踪来源不是远端仓库，未执行网络升级。'; return 2; }
    url="$("${local_git[@]}" remote get-url "$remote" 2>/dev/null)" || return 2
    [[ -n "$url" && "$url" != *$'\n'* && "$url" != *$'\r'* ]] || return 2
    ref="$("${local_git[@]}" config --get "branch.$branch.merge" 2>/dev/null)" || ref="refs/heads/$branch"
    [[ "$ref" == refs/heads/* ]] && "${local_git[@]}" check-ref-format "$ref" >/dev/null 2>&1 || return 2
    target="${requested:-$branch}"
    case "$target" in
        stable|beta|dev)
            case "${url%/}" in
                https://github.com/flutter/flutter|https://github.com/flutter/flutter.git) mode=archive ;;
                *) mode=platform; jfs_route_note "$log_file" 'ℹ 自定义SDK跟踪源保持原样；只核验当前实际engine代表制品，不取公共channel归档冒充fork目标。' ;;
            esac
            ;;
        *)
            mode=platform
            jfs_route_note "$log_file" 'ℹ 当前为自定义/开发分支；按当前engine代表制品探测网络，不宣称验证了该分支的新版本制品，不切换到公共stable。'
            ;;
    esac
    JOBS_FLUTTER_ROUTE_MODE="$mode" jobs_flutter_sdk_retry "$title" "$log_file" "$sdk" "$target" \
        jfs_flutter_upgrade_once "$log_file" "$sdk" "$url" "$ref" "$@"
}

# 子进程CLI保留stdin，不需要eval环境，也不依赖固定仓库位置。
jfs_route_main() {
    case "${1:-}" in
        --flutter-upgrade) shift; (( $#>=5 )) || return 2; jobs_flutter_upgrade "$@" ;;
        --fvm-runtime) shift; (( $#==3 )) || return 2; jobs_flutter_fvm_runtime "$@" ;;
        --fvm-install) shift; (( $#>=4 )) || return 2; jobs_flutter_fvm_install "$@" ;;
        --releases) shift; (( $# >= 1 )) || return 2; jfs_route_releases "$@" ;;
        --cache-dir) jfs_route_cache_init || return $?; print -r -- "$JFS_ROUTE_CACHE_DIR" ;;
        --run) shift; (( $#>=5 )) || return 2; jobs_flutter_sdk_retry "$@" ;;
        --once) shift; (( $#>=5 )) || return 2; jobs_flutter_sdk_once "$@" ;;
        --) shift; (( $#>0 )) || return 2; local log_file="${JOBS_FLUTTER_ROUTE_LOG:-}"; [[ -n "$log_file" ]] || log_file="$(/usr/bin/mktemp "${TMPDIR:-/tmp/}JobsFlutterSdkRouteLog.XXXXXX")"; jobs_flutter_sdk_retry 'Flutter SDK' "$log_file" "${JOBS_FLUTTER_ROUTE_SDK_ROOT:-}" "${JOBS_FLUTTER_ROUTE_VERSION:-}" "$@" ;;
        *) print -u2 '内部SDK网络模块：--run 标题 日志 SDK根 版本 命令 参数…'; return 2 ;;
    esac
}
# JOBS_FLUTTER_ROUTE_END

SCRIPT_DIR=""
SCRIPT_PATH=""
SCRIPT_SOURCE="${(%):-%x}"
LOG_FILE=""
PROJECT_PATH=""
PROJECT_SDK_PROFILE=""
PROJECT_SDK_BINDING=""
FLUTTER_BIN=""
SDK_VERSION_LABEL="版本未解析"
typeset -A SDK_RELEASE_CONTEXT
HELPER=""
STATE_ROOT=""
SESSION_DIR=""
JOB_LABEL=""
DEVICE_ID=""
TAIL_PID=""
START_LOCK=""
LOCK_FD=""
QUERY_PID=""
QUERY_PROGRESS_FD=""
QUERY_PROGRESS_URL_PENDING=""
REPLY=""
FZF_BIN=""
HARMONY_PREPARATION_FAILED=0
RUN_CREATED_DEVICE=0
ANDROID_RUN_EMULATOR=""
ANDROID_RUN_ADB=""
typeset -a ROWS=() SDK_ARCHIVE_WRITERS=()

intro_line() {
  local role="$1" message="$2" code="0;34"
  case "$role" in title) code="1;31" ;; success) code="0;32" ;; error) code="0;31" ;; esac
  if [[ -t 1 && -n "${TERM:-}" && "$TERM" != dumb && -z "${NO_COLOR+x}" && "${PLAIN_OUTPUT:-0}" != 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]]; then
    printf '\033[%sm%s\033[0m\n' "$code" "$message" | jobs_url_stream
  else
    print -r -- "$message" | jobs_url_stream
  fi
}

show_run_project() {
  intro_line title "运行项目：${(V)PROJECT_PATH:t}"
  [[ -z "$TARGET_PATH" ]] || intro_line body "Demo 入口：${(V)TARGET_PATH:t}"
}

show_script_intro_and_wait() {
  local context_title="${JOBS_CONTEXT_MENU_TITLE:-${${(%):-%x}:t}｜从终端运行 Flutter 项目}"
  unset JOBS_CONTEXT_MENU_TITLE
  intro_line title "$context_title"
  [[ -z "$PROJECT_PATH" ]] || show_run_project
  intro_line body '1、先展示 iOS / Android / 鸿蒙环境体检，所选运行平台全部通过后才构建、运行；沿用项目 FVM SDK 或终端 Flutter。'
  intro_line body '双版本工程 jobs_flutter_base_config 会执行工程内 Scripts/Tools/flutter.rb/flutter.rb。先用官方稳定版发现设备，选中鸿蒙后在独立副本使用鸿蒙推荐版。仅对可信工程回车确认。'
  intro_line body '入口支持 Flutter 根目录或单个 .dart；文件作为 -t 目标运行，按项目 / 设备 / 入口分别记录会话。'
  intro_line body '2、Flutter 由当前登录会话的 launchd 托管，关闭 Terminal 不影响运行。'
  intro_line body '3、设备分“目前已有的真实移动端设备 / 移动端虚拟设备 / 其他运行目标”；虚拟设备按 iOS / Android / Harmony 分组，先列已有设备，最后提供新建入口。新建时选好机型和系统后输入名称，回车用默认名。提交名称后直接创建并启动，设备就绪后继续运行当前工程。'
  intro_line body '4、可能下载项目依赖、生成构建文件；项目声明的 FVM SDK 缺失时自动下载，失败持续重试直至成功或 Ctrl+C，不升级全局 Flutter；模拟器启动准备使用本轮选定的 Xcode / Android / 鸿蒙工具，保留工程约束与已有镜像。'
  intro_line body '5、选中鸿蒙连接项后，本轮直接准备 SDK、工具、平台与依赖；先备份配置，复检通过后只运行原设备，失败或取消则停止。'
  intro_line body '日志与会话保存在用户资源库 Application Support/JobsFlutterRunner/sessions。'
  jobs_prompt_output intro_line body '6、回车继续，非空或 Ctrl+C 取消；运行后 d 离开日志，s 停止后台任务。'
  intro_line body '7、设备、模拟器型号与系统版本用上下键选择，可直接输入关键字筛选；已确认交互流程缺健康 fzf 时自动准备并复检；仅显式文本模式使用编号，子层 b 返回；非终端不等待。'
  local answer=""
  IFS= read -r "answer?$(jobs_prompt_render '已了解用途与范围，按回车继续；非空取消：')" || exit 0
  [[ -z "$answer" ]] || exit 0
}

initialize_runtime() {
  setopt NO_NOMATCH PIPE_FAIL
  umask 077
  SCRIPT_PATH="${SCRIPT_SOURCE:A}"
  SCRIPT_DIR="$(jobs_layout_directory "$SCRIPT_PATH")"
  HELPER="$(jobs_layout_file "$SCRIPT_DIR/FlutterRunner.jxa")"
  STATE_ROOT="$HOME/Library/Application Support/JobsFlutterRunner/sessions"
  [[ -f "$HELPER" ]] || die '缺少 FlutterRunner.jxa，请保留完整脚本包。'
}

# 阶段标题仅在终端标红，操作日志保留可检索的纯文本。
log() {
  local message="$*"
  if [[ "$message" == ━━* && "$message" == *[^━[:space:]]* ]]; then
    intro_line title "$message"
  elif [[ "$message" == (✓|✔|✅)* ]]; then
    intro_line success "$message"
  elif [[ "$message" == (✖|❌)* ]]; then
    intro_line error "$message"
  else
    print -r -- "$message" | jobs_url_stream
  fi
  [[ -z "$LOG_FILE" ]] || print -r -- "$message" | jobs_url_format 0 >> "$LOG_FILE"
}

die() {
  log "✖ $*"
  exit 1
}

json_helper() {
  /usr/bin/osascript -l JavaScript "$HELPER" "$@"
}

leave_terminal() {
  if [[ -n "$QUERY_PID" ]]; then
    jfs_route_stop_tree "$QUERY_PID"
    wait "$QUERY_PID" 2>/dev/null || true
    QUERY_PID=""
  fi
  close_query_progress
  if [[ -n "$TAIL_PID" ]]; then
    kill "$TAIL_PID" 2>/dev/null
    wait "$TAIL_PID" 2>/dev/null
    TAIL_PID=""
  fi
  if [[ -n "$LOCK_FD" ]]; then
    zsystem flock -u "$LOCK_FD" 2>/dev/null
    LOCK_FD=""
  fi
}

# 跨读取边界保留URL末尾，普通下载进度与原有回车刷新仍即时显示。
show_query_progress_chunk() {
  local chunk="${QUERY_PROGRESS_URL_PENDING:-}$1" tail=""
  QUERY_PROGRESS_URL_PENDING=""
  tail="${chunk##*[[:space:]]}"
  if (( ${#tail} <= 65536 )) && [[ "$tail" == *://* || "$tail" == (h|ht|htt|http|https|https:|https:/) ]]; then
    QUERY_PROGRESS_URL_PENDING="$tail"
    chunk="${chunk%"$tail"}"
  fi
  [[ -z "$chunk" ]] || { print -rn -- "$chunk"; printf '\001'; } | jobs_url_stream 2
}
# 从原始日志增量读取字节，保留下载工具的回车进度，不改变命令 PID 或退出码。
show_query_progress() {
  local chunk=""
  [[ -n "$QUERY_PROGRESS_FD" ]] || return 0
  while sysread -i "$QUERY_PROGRESS_FD" -s 16384 chunk 2>/dev/null; do
    show_query_progress_chunk "$chunk"
  done
}

close_query_progress() {
if [[ -n "${QUERY_PROGRESS_URL_PENDING:-}" ]]; then
  { print -rn -- "$QUERY_PROGRESS_URL_PENDING"; printf '\001'; } | jobs_url_stream 2
  QUERY_PROGRESS_URL_PENDING=""
fi
  if [[ -n "$QUERY_PROGRESS_FD" ]]; then
    exec {QUERY_PROGRESS_FD}<&-
    QUERY_PROGRESS_FD=""
  fi
}

# 有界等待仅用于发现和启动设备，不给持续运行的 Flutter 设置超时。
run_bounded() {
  local seconds="$1" output="$2" task_pid="" elapsed=0 result=0
  shift 2
  if [[ "${RUN_BOUNDED_STREAM:-0}" == 1 ]]; then
    zmodload zsh/system || return 1
    : > "$output" || return 1
    exec {QUERY_PROGRESS_FD}< "$output" || return 1
  fi
  "$@" > "$output" 2>&1 &
  task_pid=$!
  QUERY_PID="$task_pid"
  while kill -0 "$task_pid" 2>/dev/null; do
    if (( elapsed >= seconds )); then
      jfs_route_stop_tree "$task_pid"
      /bin/sleep 1
      wait "$task_pid" 2>/dev/null
      QUERY_PID=""
      show_query_progress
      close_query_progress
      log "⚠ 命令超时（${seconds} 秒）：${1:t}；详情：$output"
      return 124
    fi
    show_query_progress
    /bin/sleep 1
    (( elapsed++ ))
  done
  wait "$task_pid" || result=$?
  QUERY_PID=""
  show_query_progress
  close_query_progress
  return "$result"
}

normalize_path_input() {
  local raw="${1%$'\r'}"
  local -a words=()
  if [[ -e "$raw" && ! -L "$raw" ]]; then
    REPLY="$raw"
    return
  fi
  words=("${(@z)raw}")
  (( ${#words} == 1 )) || die '请只输入或拖入一个项目目录或 .dart 入口。'
  REPLY="${(Q)words[1]}"
  [[ "$REPLY" == '~/'* ]] && REPLY="$HOME/${REPLY#\~/}"
}

read_project() {
  local input="" valid=""
  if (( $# == 2 )) && [[ "$1" == --project ]]; then
    PROJECT_PATH="$2"
  elif (( $# == 0 )); then
    IFS= read -r "input?$(jobs_prompt_render '输入或拖入 Flutter 项目根目录或 .dart 入口：')" || exit 0
    normalize_path_input "$input"
    PROJECT_PATH="$REPLY"
  else
    die '用法：RunFlutterProject.zsh --project <Flutter 项目根目录或 .dart 入口>'
  fi
  TARGET_PATH=""
  [[ ! -L "$PROJECT_PATH" ]] || die '所选入口不能是符号链接。'
  if [[ -f "$PROJECT_PATH" ]]; then
    TARGET_PATH="${PROJECT_PATH:a}"
    PROJECT_PATH="$(json_helper run-project "$TARGET_PATH")" || die '无法定位 Dart 入口的 Flutter 工程。'
  fi
  [[ -d "$PROJECT_PATH" && ! -L "$PROJECT_PATH" ]] || die '项目必须是存在的普通目录。'
  valid="$(json_helper validate "$PROJECT_PATH")" || die '无法解析 pubspec.yaml。'
  [[ "$valid" == true ]] || die '所选目录同层没有真实的 dependencies.flutter.sdk: flutter。'
  PROJECT_PATH="${PROJECT_PATH:A}"
  [[ -z "$TARGET_PATH" ]] || TARGET_PATH="${TARGET_PATH:A}"
}

# 只有根清单、鸿蒙清单和项目启动器同时匹配时，才执行工程内的 Ruby 脚本。
select_project_sdk_profile() {
  local profile="$1" owner="$PROJECT_PATH" launcher="" binding="" package=""
  local result=0 fields="" root="" flutter="" target="" relative=""
  local -a package_args=()
  if [[ "${PROJECT_PATH:t}" == example && "${PROJECT_PATH:h:h:t}" == JobsByPubs && "${PROJECT_PATH:h:t}" == Jobs*ByPub ]]; then
    owner="${PROJECT_PATH:h:h:h}"
    package="${PROJECT_PATH:h:t}/example"
    package_args=(--package "$package")
  fi
  launcher="$owner/Scripts/Tools/flutter.rb/flutter.rb"
  if [[ "$profile" == stable ]]; then
    [[ -f "$owner/pubspec.yaml" && -f "$owner/pubspec.ohos.yaml" &&
       -f "$PROJECT_PATH/pubspec.ohos.yaml" && -f "$launcher" ]] || return 0
  else
    [[ "$profile" == ohos && "$PROJECT_SDK_PROFILE" == stable ]] || return 1
  fi
  /usr/bin/ruby -ryaml -e '
    data = YAML.safe_load(File.read(ARGV.first))
    exit 64 unless data.is_a?(Hash) && data["name"] == "jobs_flutter_base_config"
  ' "$owner/pubspec.yaml" || result=$?
  if (( result != 0 )); then
    [[ "$profile" == stable && "$result" == 64 ]] && return 0
    log '✖ 无法确认双版本工程身份，已停止。'
    return "$result"
  fi
  [[ -f "$launcher" && "${launcher:A}" == "$launcher" && ! -L "$owner/pubspec.yaml" &&
     -f "$owner/pubspec.ohos.yaml" && ! -L "$owner/pubspec.ohos.yaml" && ! -L "$PROJECT_PATH/pubspec.yaml" &&
     -f "$PROJECT_PATH/pubspec.ohos.yaml" && ! -L "$PROJECT_PATH/pubspec.ohos.yaml" ]] || {
    log '✖ 双版本工程的清单或启动器缺失或含符号链接，已停止。'
    return 1
  }
  log "▶ 由工程启动器准备 $profile 版本和对应依赖。"
  fields="$(/usr/bin/ruby "$launcher" "$profile" "${package_args[@]}" launcher)" || {
    result=$?
    log "✖ 工程启动器失败（$result），未切换其它 SDK。"
    return "$result"
  }
  fields="$(/usr/bin/ruby -rjson -e '
    record = JSON.parse(STDIN.read)
    abort unless record.is_a?(Hash)
    paths = record.values_at("root", "flutter")
    abort unless paths.all? { |path| path.is_a?(String) && path.start_with?("/") && !path.match?(/[[:cntrl:]]/) }
    puts paths
  ' <<< "$fields")" || { log '✖ 工程启动器没有返回有效的工程和 Flutter 路径。'; return 1; }
  root="${fields%%$'\n'*}"
  flutter="${fields#*$'\n'}"
  # 普通示例继承主工程 FVM，鸿蒙示例只用自己副本的专版绑定。
  binding="$root"
  [[ "$profile" != stable ]] || binding="$owner"
  [[ -d "$root" && ! -L "$root" && -f "$binding/.fvmrc" && ! -L "$binding/.fvmrc" &&
     ( -z "$package" || "$root" == */JobsByPubs/"$package" ) &&
     -f "$flutter" && -x "$flutter" && "$flutter" == */bin/flutter && "$flutter" -ef "$binding/.fvm/flutter_sdk/bin/flutter" &&
     ( ( "$profile" == stable && "$root" -ef "$PROJECT_PATH" ) ||
       ( "$profile" == ohos && ! "$root" -ef "$PROJECT_PATH" && ! "$flutter" -ef "$FLUTTER_BIN" ) ) &&
     "$(json_helper validate "$root")" == true ]] || {
    log "✖ $profile 工程、FVM 绑定或 SDK 隔离核验失败，已停止。"
    return 1
  }
  root="${root:A}"
  if [[ -n "$TARGET_PATH" ]]; then
    relative="${TARGET_PATH#"$PROJECT_PATH"/}"
    target="$root/$relative"
    [[ "$TARGET_PATH" == "$PROJECT_PATH"/* && "$(json_helper run-project "$target")" == "$root" ]] || {
      log '✖ 无法在对应版本工程中确认原 Dart 入口，已停止。'
      return 1
    }
  fi
  cd -- "$root" || return 1
  PROJECT_PATH="$root"
  TARGET_PATH="$target"
  FLUTTER_BIN="${flutter:A}"
  PROJECT_SDK_PROFILE="$profile"
  PROJECT_SDK_BINDING="${binding:A}"
  log "✓ $profile 工程：$PROJECT_PATH"
}

project_fvm_config() {
  if [[ -f "$PROJECT_PATH/.fvmrc" ]]; then
    REPLY="$PROJECT_PATH/.fvmrc"
    return 0
  fi
  if [[ -f "$PROJECT_PATH/.fvm/fvm_config.json" ]]; then
    REPLY="$PROJECT_PATH/.fvm/fvm_config.json"
    return 0
  fi
  return 1
}

# Dart压缩包名与Flutter的Darwin下载器一致，按物理ARM能力选择。
sdk_dart_download_arch() {
  local physical_arm=""
  physical_arm="$(/usr/sbin/sysctl -n hw.optional.arm64 2>/dev/null)" || physical_arm=""
  case "$physical_arm" in
    1) REPLY=arm64 ;;
    0) REPLY=x64 ;;
    *) REPLY="$(/usr/bin/uname -m)"; [[ "$REPLY" != x86_64 ]] || REPLY=x64 ;;
  esac
}
# 仅检查这个SDK压缩包的写句柄；只读句柄不阻止启动，也不操作已有写入者。
sdk_archive_writers() {
  local archive="$1" result=0 current_pid="" record="" saw_process=0
  SDK_ARCHIVE_WRITERS=()
  [[ -e "$archive" ]] || return 0
  [[ -x /usr/sbin/lsof ]] || return 2
  run_bounded 5 "$LOG_FILE.sdk-writers" /usr/sbin/lsof -n -P -F pfa -- "$archive" || result=$?
  case "$result" in 0|1) ;; *) return "$result" ;; esac
  while IFS= read -r record; do
    case "$record" in
      p<->) current_pid="${record#p}"; saw_process=1 ;;
      aw|au) [[ -z "$current_pid" || "$current_pid" == "$$" ]] || SDK_ARCHIVE_WRITERS+=("$current_pid") ;;
    esac
  done < "$LOG_FILE.sdk-writers"
  SDK_ARCHIVE_WRITERS=("${(@u)SDK_ARCHIVE_WRITERS}")
  # 非空诊断却没有进程记录，不能把查询失败当成“无人写入”。
  (( saw_process )) || [[ ! -s "$LOG_FILE.sdk-writers" ]] || return 2
  return 0
}
# 等待旧下载释放同一缓存，避免新入口与超时遗留进程同时写zip。
wait_for_sdk_download_writers() {
  setopt LOCAL_OPTIONS LOCAL_TRAPS
  local sdk="${${FLUTTER_BIN:A}:h:h}" archive="" result=0 sdk_wait_cancel=0
  sdk_dart_download_arch
  archive="$sdk/bin/cache/dart-sdk-darwin-$REPLY.zip"
  trap 'sdk_wait_cancel=130; leave_terminal' INT
  trap 'sdk_wait_cancel=143; leave_terminal' TERM
  trap 'sdk_wait_cancel=129; leave_terminal' HUP
  while true; do
    result=0
    sdk_archive_writers "$archive" || result=$?
    (( sdk_wait_cancel == 0 )) || return "$sdk_wait_cancel"
    case "$result" in 129|130|131|137|143) return "$result" ;; esac
    if (( result == 0 && ${#SDK_ARCHIVE_WRITERS} == 0 )); then return 0; fi
    if (( result == 0 )); then
      log "⚠ 等待同一SDK已有下载释放缓存；写入PID：${(j:, :)SDK_ARCHIVE_WRITERS}；缓存：$archive"
    else
      log "⚠ 暂不能核对SDK缓存写入者（$result）；继续等待：$archive"
    fi
    log '➤ 2秒后自动复检；Ctrl+C结束当前等待入口。'
    /bin/sleep 2 &
    QUERY_PID=$!
    wait "$QUERY_PID" || result=$?
    QUERY_PID=""
    (( sdk_wait_cancel == 0 )) || return "$sdk_wait_cancel"
  done
}

# 清单沿用 SDK 路由的代理候选与 JSON 检查，每个来源都在独立的临时目录取证。
fetch_sdk_official_metadata() {
  local url="$1" output="$2" seconds="${3:-6}" scratch=""
  if [[ "$url" == *releases_macos.json* ]]; then
    local JFS_MODE=metadata JFS_CURL_CONFIG=0
    local -a JFS_PROXY_MODES JFS_PROXY_URLS
    scratch="$(/usr/bin/mktemp -d "$LOG_FILE.manifest.XXXXXX")" || return 1
    jfs_route_candidates
    run_bounded "$(( seconds + 2 ))" "$scratch/transport.log" jfs_route_fetch_json "$url" "$scratch/manifest.json" || return $?
    /bin/cp "$scratch/manifest.json" "$output"
  else
    run_bounded "$(( seconds + 1 ))" "$output" /usr/bin/curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' --connect-timeout 2 --max-time "$seconds" --max-filesize 1024 "$url"
  fi
}

# 同一次运行的多个准备阶段共享查询时间和来源。镜像有自己的版本记录，
# 只有 Google 官方存储或其 JSON API 的有效响应可以确认官网当前 stable。
read_sdk_release_context() {
  local manifest="$1" arch="$2" sdk="$3" url="" revision="" result=0 reason="" engine="$LOG_FILE.official-engine.version"
  local JFS_REGION=unknown
  (( ${+FLUTTER_STORAGE_BASE_URL} )) || jfs_route_region "$LOG_FILE"
  local key="$manifest|$arch|$JFS_REGION" ttl=60
  [[ "${SDK_RELEASE_CONTEXT[status]:-}" != ok ]] || ttl=300
  if [[ "${SDK_RELEASE_CONTEXT[key]:-}" == "$key" ]] && (( SECONDS - SDK_RELEASE_CONTEXT[clock] < ttl )); then
    return 0
  fi
  SDK_RELEASE_CONTEXT=(key "$key" clock "$SECONDS" queried "$(/bin/date -u '+%Y-%m-%d %H:%M:%S UTC')" status '官方查询未完成' source '' engine '')
  local -a urls=(
    'https://storage.googleapis.com/flutter_infra_release/releases/releases_macos.json'
    'https://www.googleapis.com/storage/v1/b/flutter_infra_release/o/releases%2Freleases_macos.json?alt=media'
  )
  if [[ "$JFS_REGION" == CN ]]; then
    urls=('https://storage.flutter-io.cn/flutter_infra_release/releases/releases_macos.json' "${urls[@]}")
  fi
  for url in "${urls[@]}"; do
    result=0
    fetch_sdk_official_metadata "$url" "$manifest.next" 6 || result=$?
    case "$result" in 129|130|143) SDK_RELEASE_CONTEXT=(); return "$result" ;; esac
    if (( result == 0 )); then
      revision="$(json_helper sdk-official-revision "$manifest.next" "$arch" 2>/dev/null)" || revision=""
      if [[ "$revision" =~ '^[0-9a-fA-F]{40}$' ]]; then
        /bin/mv -f -- "$manifest.next" "$manifest" || { SDK_RELEASE_CONTEXT[status]='无法保存本次清单'; break; }
        SDK_RELEASE_CONTEXT[source]="$url"
        SDK_RELEASE_CONTEXT[status]=ok
        [[ "$url" != https://storage.flutter-io.cn/* ]] || SDK_RELEASE_CONTEXT[status]=mirror
        break
      fi
      reason='本次官方清单无有效stable记录或响应无法解析'
    else
      reason="本次官方查询失败或超时（退出码 $result）"
    fi
    [[ "$url" == https://storage.flutter-io.cn/* ]] || SDK_RELEASE_CONTEXT[status]="$reason"
  done
  if [[ "${SDK_RELEASE_CONTEXT[status]}" == ok ]]; then
    # 从官方清单指向的 commit 读取 Git blob，忽略工作区内容和本地替换引用。
    if [[ -e "$sdk/.git" ]]; then
      result=0
      run_bounded 3 "$engine" /usr/bin/env -u GIT_DIR -u GIT_INDEX_FILE -u GIT_WORK_TREE -u GIT_COMMON_DIR GIT_NO_LAZY_FETCH=1 GIT_NO_REPLACE_OBJECTS=1 GIT_TERMINAL_PROMPT=0 /usr/bin/git --no-optional-locks -C "$sdk" cat-file blob "$revision:bin/internal/engine.version" || result=$?
      case "$result" in 129|130|143) SDK_RELEASE_CONTEXT=(); return "$result" ;; esac
      if (( result == 0 )) && [[ "$(<"$engine")" =~ '^[0-9a-fA-F]{40}$' ]]; then
        SDK_RELEASE_CONTEXT[engine]="$engine"
        return 0
      fi
    fi
    result=0
    fetch_sdk_official_metadata "https://raw.githubusercontent.com/flutter/flutter/$revision/bin/internal/engine.version" "$engine" 3 || result=$?
    case "$result" in 129|130|143) SDK_RELEASE_CONTEXT=(); return "$result" ;; esac
    (( result != 0 )) || SDK_RELEASE_CONTEXT[engine]="$engine"
  fi
  return 0
}
# 下载前对照官网、本机PATH与工程FVM；只读取元数据，不执行Flutter/Dart探测。
# 版本对照只是说明。复用公共 URL 分段和复位规则，蓝色链接仅限本段。
log_sdk_context() {
  local plain="" line="" tone=""
  plain="$(print -r -- "$1" | jobs_url_format 0)" || return 1
  [[ -z "$LOG_FILE" ]] || print -r -- "$plain" >> "$LOG_FILE"
  if [[ ! -t 1 ]] || ! jobs_prompt_color_ready; then
    print -r -- "$plain"
    return
  fi
  while IFS= read -r line; do
    tone=32
    [[ "$line" == ⚠* ]] && tone=33
    [[ "$line" == (✖|❌)* ]] && tone=31
    printf '\033[1;%sm%s\033[0m\n' "$tone" "$line"
  done <<< "$plain" | jobs_url_format 1 | /usr/bin/sed $'s/\033\\[32;4m/\033[34;4m/g'
}

show_sdk_download_context() {
  local executable="$1" target="${2:-}" declared="" config="" sdk="${${1:A}:h:h}" git_tag="" git_revision="" physical_arm="" arch="" context=""
  local official_path="$LOG_FILE.official-releases.json" path_executable="" path_sdk="" candidate="" host_detail=""
  local path_tools="" tool="" tool_path=""
  if project_fvm_config; then
    config="$REPLY"
    declared="$(json_helper fvm-version "$config" 2>/dev/null)" || declared=""
  fi
  if [[ -e "$sdk/.git" ]] && /usr/bin/xcode-select -p >/dev/null 2>&1; then
    if run_bounded 5 "$LOG_FILE.sdk-git-tag" /usr/bin/env -u GIT_DIR -u GIT_INDEX_FILE -u GIT_WORK_TREE -u GIT_COMMON_DIR GIT_NO_LAZY_FETCH=1 GIT_TERMINAL_PROMPT=0 /usr/bin/git --no-optional-locks -c core.fsmonitor=false -C "$sdk" describe --tags --exact-match HEAD; then
      git_tag="$(<"$LOG_FILE.sdk-git-tag")"
    fi
    if run_bounded 5 "$LOG_FILE.sdk-git-head" /usr/bin/env -u GIT_DIR -u GIT_INDEX_FILE -u GIT_WORK_TREE -u GIT_COMMON_DIR GIT_NO_LAZY_FETCH=1 GIT_TERMINAL_PROMPT=0 /usr/bin/git --no-optional-locks -c core.fsmonitor=false -C "$sdk" rev-parse HEAD; then
      git_revision="$(<"$LOG_FILE.sdk-git-head")"
    fi
  fi
  sdk_dart_download_arch
  arch="$REPLY"
  read_sdk_release_context "$official_path" "$arch" "$sdk" || return $?
  path_executable="${commands[flutter]:-}"
  if [[ -n "$path_executable" && -x "$path_executable" && ! -d "$path_executable" ]]; then
    candidate="${${path_executable:A}:h:h}"
    if [[ -f "$candidate/bin/internal/engine.version" || -f "$candidate/packages/flutter_tools/pubspec.yaml" ]]; then path_sdk="$candidate"; fi
  fi
  host_detail="macOS $(/usr/bin/sw_vers -productVersion 2>/dev/null) / 进程 $(/usr/bin/uname -m) / SDK下载架构 $arch"
  for tool in git fvm java pod adb hdc node sdkmanager; do
    tool_path="$(whence -p -- "$tool" 2>/dev/null)" || tool_path=""
    path_tools+="${tool}：${tool_path:-PATH未发现}"$'\n'
  done
  context="$(json_helper sdk-download-context "$sdk" "$declared" "$git_tag" "$git_revision" "Darwin $arch" "${FLUTTER_PREBUILT_ENGINE_VERSION:-}" "$target" "$official_path" "${SDK_RELEASE_CONTEXT[engine]}" "${SDK_RELEASE_CONTEXT[queried]}" "${SDK_RELEASE_CONTEXT[status]}" "$path_sdk" "$path_executable" "$host_detail" "$path_tools" "${SDK_RELEASE_CONTEXT[source]}")" || {
    log "⚠ 无法解析SDK下载上下文；SDK：$sdk；项目声明：${declared:-未解析}；Darwin $arch。"
    return 0
  }
  log_sdk_context "$context"
  SDK_VERSION_LABEL="项目声明 ${declared:-未解析}"
  [[ "$git_tag" =~ '^v?[0-9]+\.[0-9]+\.[0-9]+([-+][0-9A-Za-z._+-]+)?$' ]] && SDK_VERSION_LABEL="$git_tag"
  return 0
}

resolve_fvm_cli() {
  local candidate=""
  for candidate in "${JOBS_FVM_BIN:-}" "${commands[fvm]:-}" /opt/homebrew/bin/fvm /usr/local/bin/fvm \
    "$HOME/.pub-cache/bin/fvm" "$HOME/.local/bin/fvm"; do
    if [[ -n "$candidate" && -x "$candidate" && ! -d "$candidate" ]]; then
      REPLY="${candidate:A}"
      return 0
    fi
  done
  return 1
}

# SDK安装器返回0仍需确认实际Flutter入口存在；残缺获取继续重试。
install_project_fvm_sdk_once() {
  run_bounded 1800 "$LOG_FILE.fvminstall" "$fvm_bin" install "$version" || return $?
  [[ -x "$cached" ]] || { log "⚠ FVM安装返回成功但Flutter入口仍缺失：$cached"; return 1; }
}
# 项目 FVM SDK 就绪就直接返回；断链或缺失时补齐：本机缓存已有只重建链接，没有才下载。
prepare_project_fvm_sdk() {
  local link="$PROJECT_PATH/.fvm/flutter_sdk" config="" version="" fvm_bin="" answer="" cached="" bind_result=0
  if [[ -x "$link/bin/flutter" ]]; then
    REPLY="${link:A}/bin/flutter"
    return 0
  fi
  project_fvm_config || { log '⚠ 项目声明了 FVM，但既没有可用的 .fvm/flutter_sdk，也读不到版本声明。'; return 1; }
  config="$REPLY"
  version="$(json_helper fvm-version "$config")" || { log "⚠ 无法解析 FVM 版本声明：$config"; return 1; }
  resolve_fvm_cli || { log '⚠ 未找到 fvm；请先安装（brew install fvm）或设置 JOBS_FVM_BIN，再重新运行。'; return 1; }
  fvm_bin="$REPLY"
  jobs_flutter_fvm_runtime "FVM所需Dart运行时" "$LOG_FILE.fvm-runtime" "$fvm_bin" || return $?
  log "ℹ 项目声明 Flutter $version，但 .fvm/flutter_sdk 未就绪。"
  cached="$HOME/fvm/versions/$version/bin/flutter"
  if [[ -x "$cached" ]]; then
    log '➤ 本机 FVM 缓存已有该版本，将重建项目链接；不下载。'
  else
    log "➤ 本机 FVM 缓存没有该版本，将下载并初始化 Flutter $version（需要联网，可能几分钟）。"
  fi
  log '➤ 必需 SDK 自动补齐；下载失败持续重试，Ctrl+C 结束。'
  if [[ ! -x "$cached" ]]; then
    show_sdk_download_context "$cached" '项目声明SDK安装 / 初始化' || return $?
    log "▶ 下载并初始化 Flutter $version；FVM：$fvm_bin"
    log "完整下载日志：$LOG_FILE.fvminstall（下方实时显示工具原始进度）"
    RUN_BOUNDED_STREAM=1 JOBS_SDK_LOG_REPLACED=1 jobs_flutter_fvm_install "Flutter $version" "$LOG_FILE.fvminstall" "$fvm_bin" "$version" || {
      bind_result=$?
      log "✖ fvm install $version 失败或已取消，详情：$LOG_FILE.fvminstall"
      return "$bind_result"
    }
  fi
  # 只移除已失效的链接本身，避免FVM下载成功却反复碰到旧机器的断链。
  if [[ -L "$link" && ! -e "$link" ]]; then
    /bin/rm -f -- "$link" || return 1
  fi
  log "▶ 绑定项目 Flutter $version；完整日志：$LOG_FILE.fvmuse"
  RUN_BOUNDED_STREAM=1 JOBS_SDK_LOG_REPLACED=1 jobs_flutter_sdk_once "FVM绑定 Flutter $version" "$LOG_FILE.fvmuse" "${cached:h:h}" "$version" run_bounded 1800 "$LOG_FILE.fvmuse" "$fvm_bin" use "$version" --skip-pub-get --skip-setup \
    || bind_result=$?
  case "$bind_result" in 129|130|131|137|143) return "$bind_result" ;; esac
  (( bind_result == 0 )) || log "⚠ fvm use $version 未成功确认，详情：$LOG_FILE.fvmuse"
  # fvm 在声明版本已一致时可能只写配置、不重建链接，这里按本机缓存兜底。
  if [[ ! -x "$link/bin/flutter" && -x "$cached" ]]; then
    # 只清理失效的符号链接本身，不动真实 SDK 目录。
    if [[ -L "$link" ]] && ! /bin/rm -f -- "$link"; then
      log '⚠ 无法清理失效的 .fvm/flutter_sdk 链接。'
      return 1
    fi
    /bin/ln -s "${cached:h:h}" "$link" || { log '⚠ 无法重建 .fvm/flutter_sdk 链接。'; return 1; }
    log '➤ 已按本机 FVM 缓存重建 .fvm/flutter_sdk 链接。'
  fi
  [[ -x "$link/bin/flutter" ]] || { log "✖ fvm 执行后 .fvm/flutter_sdk 仍不可用：$link"; return 1; }
  REPLY="${link:A}/bin/flutter"
  log "✔ FVM SDK 已就绪：Flutter $version → $REPLY"
}

# 每次获取的原始输出追加归档；下一轮覆盖当前进度文件前保留已结束尝试。
acquire_device_discovery_sdk_once() {
  local output="$LOG_FILE.discovery-sdk" result=0
  run_bounded 1800 "$output" "$FLUTTER_BIN" precache --universal || result=$?
  print -r -- "━━ universal：$(/bin/date '+%Y-%m-%d %H:%M:%S')，退出码 $result ━━" >> "$output.attempts.log"
  [[ ! -f "$output" ]] || /bin/cat "$output" >> "$output.attempts.log"
  return "$result"
}

# devices 也会隐式下载公共制品，先以可见进度完成，避免被设备查询的短超时反复中止。
prepare_device_discovery_sdk() {
  local output="$LOG_FILE.discovery-sdk" sdk="${FLUTTER_BIN:A:h:h}"
  if [[ "$(json_helper universal-ready "$sdk" 2>/dev/null)" == true ]]; then
    log '✓ Flutter 设备发现所需公共SDK缓存已就绪，复用本地组件。'
    return 0
  fi
  if (( ${+functions[show_sdk_download_context]} )); then
    show_sdk_download_context "$FLUTTER_BIN" '设备发现公共组件（universal）' || return $?
  fi
  log "▶ 补齐 Flutter 设备发现公共SDK组件；实时显示进度，失败自动重试，Ctrl+C结束；完整日志：$output"
  RUN_BOUNDED_STREAM=1 JOBS_SDK_LOG_REPLACED=1 JOBS_FLUTTER_ROUTE_MODE=platform jobs_flutter_sdk_retry \
    'Flutter 设备发现公共SDK' "$output" "$sdk" "" acquire_device_discovery_sdk_once
}

find_flutter() {
  local candidate="" output="$LOG_FILE.version" result=0
  if [[ -n "$PROJECT_SDK_PROFILE" ]]; then
    [[ "$FLUTTER_BIN" -ef "$PROJECT_SDK_BINDING/.fvm/flutter_sdk/bin/flutter" ]] || die '启动器返回的 FVM 绑定已变化，停止运行。'
    candidate="$FLUTTER_BIN"
  elif [[ -e "$PROJECT_PATH/.fvmrc" || -e "$PROJECT_PATH/.fvm/fvm_config.json" || -L "$PROJECT_PATH/.fvm/flutter_sdk" ]]; then
    prepare_project_fvm_sdk || {
      result=$?
      case "$result" in 129|130|131|137|143) return "$result" ;; esac
      die '项目 FVM SDK 未就绪且未自动补齐，详见日志；可手动运行 fvm use 后重试。'
    }
    candidate="$REPLY"
  else
    die '项目未绑定 FVM；不会回退全局 Flutter。'
  fi
  [[ -n "$candidate" && -x "$candidate" ]] || die '未找到 Flutter；先配置终端 PATH 或项目 FVM SDK。'
  FLUTTER_BIN="${candidate:A}"
  show_sdk_download_context "$FLUTTER_BIN" || return $?
  wait_for_sdk_download_writers || return $?
  log "▶ 检查 Flutter SDK（首次执行可能下载组件）；完整日志：$output"
  RUN_BOUNDED_STREAM=1 JOBS_SDK_LOG_REPLACED=1 jobs_flutter_sdk_retry "Flutter $SDK_VERSION_LABEL / Dart首次补齐" "$output" "${FLUTTER_BIN:A:h:h}" "" run_bounded 1800 "$output" "$FLUTTER_BIN" --version || {
    result=$?
    case "$result" in 129|130|131|137|143) return "$result" ;; esac
    die "Flutter 体检失败：$output"
  }
  prepare_device_discovery_sdk || return $?
  log "Flutter：$FLUTTER_BIN"
}

# 交互终端必须具备已验证的键盘选择器，文本模式由显式参数或非TTY决定。
# JOBS_FZF_REQUIRED_BEGIN
# Homebrew 条件准备，来源为本轮现行 Jobs 自维护实现。
jobs_brew_note() {
  jobs_prompt_output print -u2 -r -- "ℹ $*"
  if [[ "${_JOBS_ENV_LOG_READY:-0}" == 1 && -n "${LOG_FILE:-}" ]]; then
    print -r -- "ℹ $*" >> "$LOG_FILE"
  fi
  return 0
}
# 验证候选能够执行；共享安装只读不代表未安装。
jobs_brew_candidate_ok() {
  local candidate="$1" prefix
  [[ -n "$candidate" && -x "$candidate" ]] || return 1
  HOMEBREW_NO_AUTO_UPDATE=1 "$candidate" --version >/dev/null 2>&1 || return 1
  prefix="$("$candidate" --prefix 2>/dev/null)" || return 1
  [[ "$prefix" == /* && -d "$prefix" ]]
}
# 发现既有健康安装，不以目录可写性决定是否重新安装。
jobs_brew_find() {
  local candidate
  local -a candidates
  candidates=("${JOBS_HOMEBREW_BIN:-}" "$(command -v brew 2>/dev/null)" /opt/homebrew/bin/brew /usr/local/bin/brew
    "${JOBS_HOMEBREW_INSTALL_PREFIX:-$HOME/.local/homebrew}/bin/brew" "$HOME/.homebrew/bin/brew")
  for candidate in "${candidates[@]}"; do
    if jobs_brew_candidate_ok "$candidate"; then
      print -r -- "$candidate"
      return 0
    fi
  done
  return 1
}
# 计算官方系统目录；实际支持范围和授权交由官方安装器处理。
jobs_brew_system_prefix() {
  case "$(/usr/bin/uname -m)" in
    arm64) print -r -- /opt/homebrew ;;
    *) print -r -- /usr/local ;;
  esac
}
# 缺失时强提示选择安装路径；YES 只表示选择系统目录，不验证密码或权限。
jobs_brew_choose_installation() {
  local answer="" system_prefix="$(jobs_brew_system_prefix)"
  if [[ ! -t 0 || ! -t 2 || "${IS_SOURCETREE_RUNTIME:-0}" == 1 ]]; then
    jobs_brew_note "缺少 Homebrew，需要人工选择安装路径；请在可交互终端重新运行，未执行安装。"
    return 1
  fi
  print -u2 -r -- "⚠ Homebrew 尚未就绪，必须先选择安装路径："
  print -u2 -r -- "1、输入精确大写 YES：选择系统标准目录 $system_prefix（Apple Silicon：/opt/homebrew；Intel：/usr/local）。"
  print -u2 -r -- "   这表示你准备向系统目录安装；官方安装器可能随后要求管理员密码，并自行验证权限。"
  jobs_prompt_output print -u2 -r -- "2、其它输入或直接回车：选择用户目录 ${JOBS_HOMEBREW_INSTALL_PREFIX:-$HOME/.local/homebrew}，不使用 sudo；有管理员权限也可选此路径。"
  print -u2 -r -- "本步骤只选择路径，不收集或验证密码；选定路径失败就停止，不自动切换。按 Ctrl+C 取消整个任务。"
  print -u2 -n -r -- "$(jobs_prompt_render "➤ 安装路径选择：")"
  if ! IFS= read -r answer; then
    jobs_brew_note "输入已取消或结束，停止安装。"
    return 1
  fi
  if [[ "$answer" == YES ]]; then
    typeset -g JOBS_HOMEBREW_INSTALL_MODE=system
  else
    typeset -g JOBS_HOMEBREW_INSTALL_MODE=user
  fi
}
# 持续获取临时网络失败；只尝试已声明官方地址，确定错误和取消立即停止。
jobs_brew_download_file() {
  local destination="$1" description="$2" download_url attempt download_result=1 http_code
  local retry_round=0 retry_delay=1 round_has_retryable=0
  local -a request_headers download_urls
  local -A blocked_urls
  shift 2
  download_urls=("$@")
  (( ${#download_urls} > 0 )) || { jobs_brew_note '没有已声明的官方获取地址。'; return 2; }
  while true; do
    (( retry_round += 1 ))
    round_has_retryable=0
    for download_url in "${download_urls[@]}"; do
      [[ -z "${blocked_urls[$download_url]:-}" ]] || continue
      request_headers=()
      if [[ "$download_url" == https://api.github.com/repos/Homebrew/install/contents/install.sh\?ref=HEAD ]]; then
        request_headers=(-H 'Accept: application/vnd.github.raw+json')
      fi
      for attempt in 1 2 3; do
        jobs_brew_note "下载${description}（第 $retry_round 轮，第 $attempt 次）：$download_url"
        download_result=0
        http_code="$(curl -q -fsSL --proto '=https' --proto-redir '=https' \
          --connect-timeout 10 --max-time 30 --speed-time 8 --speed-limit 4096 "${request_headers[@]}" \
          --write-out '%{http_code}' "$download_url" -o "$destination" \
          2> >(tee -a "${LOG_FILE:-/dev/null}" >&2))" || download_result=$?
        if (( download_result == 0 )); then
          return 0
        fi
        rm -f -- "$destination" || return 1
        jobs_brew_note "${description}下载失败：curl 退出码 $download_result，HTTP ${http_code:-未知}。"
        case "$download_result" in
          129|130|143) return "$download_result" ;;
          5|6|7|18|28|35|52|55|56) ;;
          22)
            if [[ "$http_code" != 408 && "$http_code" != 429 && "$http_code" != 5[0-9][0-9] ]]; then
              blocked_urls[$download_url]=1
              break
            fi
            ;;
          *) blocked_urls[$download_url]=1; break ;;
        esac
        if (( attempt < 3 )); then
          jobs_brew_note '临时连接失败，1 秒后重试同一官方地址；Ctrl+C 可取消。'
          sleep 1 || return $?
        fi
      done
      if [[ -z "${blocked_urls[$download_url]:-}" ]]; then
        round_has_retryable=1
      fi
      jobs_brew_note '当前地址尚未取得可用响应；如有下一已声明官方地址，将按原顺序尝试，安装目录不变。'
    done
    if (( round_has_retryable == 0 )); then
      jobs_brew_note "获取${description}遇到确定错误，停止；未执行安装。日志：${LOG_FILE:-终端输出}。"
      return "$download_result"
    fi
    jobs_brew_note "官方来源暂时不可用，${retry_delay} 秒后继续下一轮；不设总次数或总时长上限，按 Ctrl+C 取消。"
    sleep "$retry_delay" || return $?
    if (( retry_delay < 30 )); then
      retry_delay=$(( retry_delay * 2 ))
      (( retry_delay <= 30 )) || retry_delay=30
    fi
  done
}
# 校验官方安装脚本后仅执行一次，下载失败与安装失败分别报告。
jobs_brew_install_system() {
  local installer system_prefix="$(jobs_brew_system_prefix)" installer_result=0
  command -v curl >/dev/null 2>&1 || { jobs_brew_note "缺少 curl，无法获取官方安装器。"; return 1; }
  installer="$(mktemp "${TMPDIR:-/tmp}/jobs-homebrew-install.XXXXXX")" || return 1
  if jobs_brew_installer > "$installer" || {
    installer_result=$?
    case "$installer_result" in 65|129|130|143) /bin/rm -f -- "$installer"; return "$installer_result" ;; esac
    installer_result=0
    jobs_brew_download_file "$installer" 'Homebrew 官方安装器' \
      https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh \
      'https://api.github.com/repos/Homebrew/install/contents/install.sh?ref=HEAD'
  }; then
    if [[ ! -s "$installer" || "$(head -n 1 "$installer")" != '#!/bin/bash' ]] || ! /bin/bash -n "$installer"; then
      rm -f -- "$installer"
      jobs_brew_note '官方安装器响应为空或内容校验失败（可能是 HTML / JSON 错误页）；未执行安装。'
      return 1
    fi
  else
    installer_result=$?
    rm -f -- "$installer"
    jobs_brew_note "系统目录安装器下载失败（curl 退出码 $installer_result）；尚未执行安装，不自动切换安装路径。"
    return "$installer_result"
  fi
  /bin/bash "$installer" || installer_result=$?
  rm -- "$installer"
  if (( installer_result != 0 )); then
    jobs_brew_note "系统目录安装失败（退出码 $installer_result）；停止，不自动切换安装路径。"
    return "$installer_result"
  fi
  typeset -g JOBS_HOMEBREW_BIN="$system_prefix/bin/brew"
  jobs_brew_candidate_ok "$JOBS_HOMEBREW_BIN" || { jobs_brew_note "官方安装器结束后未找到健康 Homebrew：$JOBS_HOMEBREW_BIN"; return 1; }
}
# 只终止本次获取或等待创建的子进程树，不碰其它 SDK 写者。
jobs_brew_stop_acquisition_tree() {
  local root="$1" child=""
  for child in $(/usr/bin/pgrep -P "$root" 2>/dev/null); do
    jobs_brew_stop_acquisition_tree "$child"
  done
  /bin/kill -TERM "$root" 2>/dev/null || true
  /bin/kill -KILL "$root" 2>/dev/null || true
}
# 在本轮私有暂存目录持续获取固定官方 tag，复用已收对象；不重放安装。
jobs_brew_fetch_release() {
  setopt LOCAL_OPTIONS LOCAL_TRAPS NO_ERREXIT
  local git_bin="$1" release_tag="$2" stage="$3" target="${3}/brew"
  local attempt_log="${3}/git-fetch-attempt.log" history="${3}/git-fetch-history.log"
  local attempt=1 result=0 delay=1 task_pid="" interrupted=0 failure=""
  [[ "$release_tag" =~ '^[0-9]+\.[0-9]+\.[0-9]+$' && "$stage" == /* &&
     "${stage:t}" == .jobs-homebrew.* && -d "$stage" && ! -L "$stage" && ! -e "$target" && ! -L "$target" ]] || {
    jobs_brew_note 'Homebrew 获取版本或私有暂存路径无效，未执行 Git 获取。'
    return 2
  }
  "$git_bin" init --quiet "$target" || { result=$?; jobs_brew_note "Homebrew 暂存仓初始化失败（$result）：$target"; return "$result"; }
  "$git_bin" -C "$target" remote add origin https://github.com/Homebrew/brew.git || return $?
  trap 'interrupted=130; [[ -z "$task_pid" ]] || jobs_brew_stop_acquisition_tree "$task_pid"' INT
  trap 'interrupted=143; [[ -z "$task_pid" ]] || jobs_brew_stop_acquisition_tree "$task_pid"' TERM
  trap 'interrupted=129; [[ -z "$task_pid" ]] || jobs_brew_stop_acquisition_tree "$task_pid"' HUP
  while true; do
    local release_remote=origin release_ref="refs/tags/$release_tag"
    jobs_brew_release_route "$release_tag" "$attempt"
    jobs_brew_note "获取 Homebrew 官方版本 $release_tag（第 $attempt 次）：$release_remote → $target；失败自动重试，Ctrl+C 取消。"
    : > "$attempt_log" || return 1
    print -r -- "━━ Homebrew $release_tag：第 $attempt 次 ━━" >> "$history" || return 1
    (
      local -a acquisition_statuses
      LC_ALL=C GIT_TERMINAL_PROMPT=0 "$git_bin" -C "$target" -c color.ui=false \
        -c http.lowSpeedLimit=32768 -c http.lowSpeedTime=25 fetch --progress --depth 1 "$release_remote" "$release_ref" 2>&1 |
        jobs_prompt_tee "$history" | jobs_prompt_tee "${LOG_FILE:-/dev/null}" | jobs_prompt_tee "$attempt_log" >&2
      acquisition_statuses=("${pipestatus[@]}")
      (( acquisition_statuses[2] == 0 && acquisition_statuses[3] == 0 && acquisition_statuses[4] == 0 )) || exit 74
      exit "${acquisition_statuses[1]}"
    ) <&0 &
    task_pid=$!
    result=0
    wait "$task_pid" || result=$?
    task_pid=""
    (( interrupted == 0 )) || return "$interrupted"
    jobs_brew_note "Homebrew $release_tag 获取第 $attempt 次退出码：$result。"
    if (( result == 0 )); then
      "$git_bin" -C "$target" checkout --quiet --detach FETCH_HEAD || return $?
      return 0
    fi
    case "$result" in
      74) jobs_brew_note "Homebrew 获取日志写入失败，停止；请检查磁盘空间、路径和权限。"; return 74 ;;
      129|130|131|137|143|126|127) return "$result" ;;
    esac
    failure="$(/usr/bin/tail -c 65536 "$attempt_log")" || return 1
    if [[ "$release_remote" != origin ]] && print -r -- "$failure" | /usr/bin/grep -Eqi "not our ref|couldn.t find remote ref|repository .* not found|returned error: (403|404)"; then
      jobs_brew_note '镜像未同步该版本，改用下一条来源。'
      (( attempt += 1 ))
      continue
    fi
    if print -r -- "$failure" | /usr/bin/grep -Eqi \
      'Permission denied|Operation not permitted|No space left on device|Read-only file system|File exists|already exists and is not an empty directory|Bad CPU type|Exec format error|unknown option|unrecognized option|invalid argument|couldn.t find remote ref|Remote branch .* not found|repository .* not found|Authentication failed|could not read Username|terminal prompts disabled|HTTP[^[:cntrl:]]*(401|403|404)|returned error: (401|403|404)|SSL certificate problem|certificate verify failed|unable to get local issuer certificate'; then
      jobs_brew_note "Homebrew 官方版本获取遇到本地、认证、证书或版本确定错误（$result），已停止；请核对日志：${LOG_FILE:-$history}。"
      return "$result"
    fi
    jobs_brew_note "Homebrew 网络获取尚未完成，保留本轮已收对象，${delay} 秒后继续；不设总次数或总时长上限，Ctrl+C 取消。"
    sleep "$delay" &
    task_pid=$!
    wait "$task_pid" || { result=$?; (( interrupted == 0 )) || return "$interrupted"; return "$result"; }
    task_pid=""
    (( interrupted == 0 )) || return "$interrupted"
    (( attempt += 1 ))
    (( delay >= 30 )) || delay=$(( delay * 2 ))
    (( delay <= 30 )) || delay=30
  done
}

# 获取固定官方稳定版本到用户目录；不覆盖非空目录，不调用 sudo。
jobs_brew_install_user() {
  local prefix="${JOBS_HOMEBREW_INSTALL_PREFIX:-$HOME/.local/homebrew}" stage release_tag git_bin release_result=0
  [[ "$prefix" == /* && "$prefix" != / && "$prefix" != *[[:space:]:]* ]] || {
    jobs_brew_note "Homebrew 用户前缀须为不含空白或冒号的绝对目录：$prefix"
    return 1
  }
  if [[ -L "$prefix" || ( -e "$prefix" && ! -d "$prefix" ) || ( -d "$prefix" && -n "$(ls -A "$prefix" 2>/dev/null)" ) ]]; then
    jobs_brew_note "用户安装目标非空或不是普通目录，不覆盖：$prefix"
    return 1
  fi
  local git_health=1 locate_result=0 git_candidate="" selected_developer="" clt_result=0 clt_diagnostic=""
  git_bin="$(command -v git 2>/dev/null)"
  # /usr/bin/git 可能只是CLT占位器；先查询真实工具，避免健康检查自行弹出安装窗口。
  if [[ "$git_bin" == /usr/bin/git || -z "$git_bin" ]]; then
    git_bin="$(/usr/bin/xcrun --find git 2>/dev/null)" || locate_result=$?
    case "$locate_result" in 129|130|131|137|143) return "$locate_result" ;; esac
  fi
  if [[ -n "$git_bin" && -x "$git_bin" ]]; then
    git_health=0;"$git_bin" --version >/dev/null 2>&1 || git_health=$?
    case "$git_health" in 129|130|131|137|143) return "$git_health" ;; esac
  fi
  if (( git_health != 0 )); then
    [[ -z "${DEVELOPER_DIR:-}" ]] || { jobs_brew_note '显式DEVELOPER_DIR没有健康Git，保留用户开发目录，未自动改全局选择。'; return 1; }
    locate_result=0
    selected_developer="$(/usr/bin/xcode-select -p 2>/dev/null)" || locate_result=$?
    case "$locate_result" in 129|130|131|137|143) return "$locate_result" ;; esac
    if [[ -n "$selected_developer" && -d "$selected_developer" ]]; then
      jobs_brew_note "既有开发目录未提供健康Git：$selected_developer；可能是许可、版本或本地文件阻塞，未反复安装或改全局xcode-select。"
      return 1
    fi
    if [[ "${DRY_RUN:-0}" == 1 || "${CHECK_ONLY:-0}" == 1 || ! -t 0 || ! -t 2 || "${IS_SOURCETREE_RUNTIME:-0}" == 1 ]] ||
       env | LC_ALL=C /usr/bin/grep -qiE '^(SOURCETREE|SOURCE_TREE)'; then
      jobs_brew_note '用户目录Homebrew需要健康Git；当前为只读或非交互入口，未打开CLT安装窗口或写安装目标。'
      return 1
    fi
    jobs_brew_note '当前已选用户目录Homebrew安装需要Apple Command Line Tools的Git；只打开一次原生安装窗口，许可由本人处理，当前流程持续复检，Ctrl+C停止。' || return $?
    clt_diagnostic="$(/usr/bin/xcode-select --install 2>&1)" || clt_result=$?
    jobs_brew_note "$clt_diagnostic" || return $?
    if (( clt_result != 0 )) && [[ "$clt_diagnostic" != *'already being installed'* && "$clt_diagnostic" != *'正在安装'* ]]; then return "$clt_result"; fi
    while true; do
      locate_result=0
      git_candidate="$(/usr/bin/xcrun --find git 2>/dev/null)" || locate_result=$?
      case "$locate_result" in 129|130|131|137|143) return "$locate_result" ;; esac
      if [[ -n "$git_candidate" && -x "$git_candidate" ]]; then
        git_health=0;"$git_candidate" --version >/dev/null 2>&1 || git_health=$?
        case "$git_health" in 129|130|131|137|143) return "$git_health" ;; esac
        if (( git_health == 0 )); then git_bin="$git_candidate";break;fi
      fi
      jobs_brew_note '等待Apple CLT提供健康Git；不会重复打开窗口，Ctrl+C停止。' || return $?
      /bin/sleep 3 || return $?
    done
  fi
  command -v curl >/dev/null 2>&1 || { jobs_brew_note "缺少 curl，无法获取官方稳定版本。"; return 1; }
  export HOMEBREW_NO_SUDO=1
  mkdir -p "${prefix:h}" || return 1
  stage="$(mktemp -d "${prefix:h}/.jobs-homebrew.XXXXXX")" || return 1
  if jobs_brew_download_file "$stage/release.json" 'Homebrew 官方稳定版本' \
      https://api.github.com/repos/Homebrew/brew/releases/latest; then
    release_result=0
  else
    release_result=$?
    rm -r -- "$stage"
    jobs_brew_note "获取官方稳定版本已停止（退出码 $release_result），未执行安装。"
    return "$release_result"
  fi
  release_tag="$(sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([0-9][0-9.]*\)".*/\1/p' "$stage/release.json" | head -n 1)"
  if [[ ! "$release_tag" =~ '^[0-9]+\.[0-9]+\.[0-9]+$' ]]; then
    rm -r -- "$stage"
    jobs_brew_note '官方版本响应无有效 tag，停止；不重试版本解析或执行安装。'
    return 1
  fi
  if jobs_brew_fetch_release "$git_bin" "$release_tag" "$stage"; then
    release_result=0
  else
    release_result=$?
    rm -r -- "$stage"
    jobs_brew_note "Homebrew 官方版本获取已停止（退出码 $release_result），未执行安装。"
    return "$release_result"
  fi
  if ! "$git_bin" -C "$stage/brew" checkout -b stable ||
     ! "$git_bin" -C "$stage/brew" config remote.origin.fetch '+refs/heads/*:refs/remotes/origin/*' ||
     ! mkdir -p "$stage/brew/Cellar" "$stage/brew/Caskroom" "$stage/brew/etc" "$stage/brew/var"; then
    rm -r -- "$stage"
    jobs_brew_note "Homebrew 用户目录初始化失败，停止安装。"
    return 1
  fi
  # 空目录也只在下载成功后移除，避免提前改动用户的目标目录。
  if [[ -d "$prefix" ]] && ! rmdir -- "$prefix"; then
    rm -r -- "$stage"
    return 1
  fi
  if ! mv "$stage/brew" "$prefix"; then
    rm -r -- "$stage"
    return 1
  fi
  rm -r -- "$stage"
  typeset -g JOBS_HOMEBREW_BIN="$prefix/bin/brew"
  jobs_brew_candidate_ok "$JOBS_HOMEBREW_BIN" || { jobs_brew_note "用户目录安装后复检失败：$prefix"; return 1; }
}
# 只更新本模块的 shellenv 配置块，并保留配置文件的符号链接和权限。
# 激活当前进程并验证 Ruby 命令层；只有新安装才持久化 shellenv。
jobs_brew_activate() {
  local brew_env
  brew_env="$("$JOBS_HOMEBREW_BIN" shellenv)" || return 1
  eval "$brew_env" || return 1
  typeset -g JOBS_HOMEBREW_PREFIX="$("$JOBS_HOMEBREW_BIN" --prefix)"
  export PATH="$JOBS_HOMEBREW_PREFIX/bin:$JOBS_HOMEBREW_PREFIX/sbin:$PATH"
  rehash
  HOMEBREW_NO_AUTO_UPDATE=1 "$JOBS_HOMEBREW_BIN" config >/dev/null || { jobs_brew_note "Homebrew 命令层复检失败，停止后续业务。"; return 1; }
  if [[ "${1:-}" == installed ]]; then
    if [[ "${JOBS_HOMEBREW_INSTALL_MODE:-}" == user && -z "${HOMEBREW_CASK_OPTS:-}" ]]; then
      export HOMEBREW_CASK_OPTS="--appdir=$HOME/Applications"
    fi
    # 只刷新本次进程，不向用户 Shell 启动文件写入持久配置。
    :
  fi
}
# 用户取消保持信号退出码，其它安装失败沿用原入口失败状态。
jobs_brew_stop_failed_install() {
  case "$1" in
    129|130|143) exit "$1" ;;
    *) exit 1 ;;
  esac
}

# 编排既有健康复用和已选安装路径，失败保留原生取消状态。
jobs_brew_install_or_exit() {
  local installed=""
  if [[ "${DRY_RUN:-0}" == 1 ]]; then
    jobs_brew_note "演练：Homebrew 系统路径 $(jobs_brew_system_prefix)；用户路径 ${JOBS_HOMEBREW_INSTALL_PREFIX:-$HOME/.local/homebrew}；未询问或执行安装。"
    return 0
  fi
  if ! JOBS_HOMEBREW_BIN="$(jobs_brew_find)"; then
    jobs_brew_choose_installation || exit 1
    case "$JOBS_HOMEBREW_INSTALL_MODE" in
      system) jobs_brew_install_system || jobs_brew_stop_failed_install $? ;;
      user) jobs_brew_install_user || jobs_brew_stop_failed_install $? ;;
      *) jobs_brew_note "安装路径选择无效，停止。"; exit 1 ;;
    esac
    installed=installed
  fi
  jobs_brew_activate "$installed" || exit 1
}

# 将依赖诊断写到人类展示流，避免混入选择结果。
jobs_fzf_note() {
  if (( ${+functions[jobs_prompt_output]} )); then
    jobs_prompt_output print -u2 -r -- "$*"
  else
    print -u2 -r -- "$*"
  fi
  if [[ -n "${LOG_FILE:-}" ]]; then print -r -- "$*" >> "$LOG_FILE"; fi
}
# 只给健康探针设置单次上限；下载获取仍由持续重试流程负责。
jobs_fzf_bounded_probe() {
  local child=0 watchdog=0 result=0
  "$@" <&0 &
  child=$!
  ( /bin/sleep 10; jobs_brew_stop_acquisition_tree "$child" ) >/dev/null 2>&1 &
  watchdog=$!
  wait "$child" || result=$?
  jobs_brew_stop_acquisition_tree "$watchdog"
  wait "$watchdog" 2>/dev/null || :
  return "$result"
}
# 验证可执行路径、版本和本轮菜单实际使用的选项；不打开选择面板。
jobs_fzf_probe() {
  local candidate="$1" probe='__JOBS_FZF_HEALTH__' output="" result=0
  [[ -n "$candidate" && -x "$candidate" && ! -d "$candidate" ]] || return 1
  jobs_fzf_bounded_probe /usr/bin/env -u FZF_DEFAULT_OPTS -u FZF_DEFAULT_OPTS_FILE -u FZF_DEFAULT_COMMAND "$candidate" --version >/dev/null 2>&1 || return 1
  output="$(print -r -- "P"$'\t'"$probe" | jobs_fzf_bounded_probe /usr/bin/env -u FZF_DEFAULT_OPTS -u FZF_DEFAULT_OPTS_FILE -u FZF_DEFAULT_COMMAND \
    "$candidate" --filter="$probe" --delimiter=$'\t' --with-nth=2.. --no-multi --sync --print-query --layout=reverse --height=60% --border \
      --bind='up:up,down:down,tab:down,shift-tab:up' --expect=left,shift-left,alt-left,ctrl-left,alt-shift-left,ctrl-shift-left,ctrl-alt-left,ctrl-alt-shift-left --header='↑/↓ 选择；回车确认；← 返回上一层；Esc / Ctrl+C 取消')" || result=$?
  (( result == 0 )) && [[ "${output##*$'\n'}" == P$'\t'"$probe" ]]
}
# 从当前进程和常见安装位置复用真正健康的 fzf，不重复安装。
jobs_fzf_find() {
  local candidate=""
  local -a candidates=("${JOBS_FZF_BIN:-}" "${commands[fzf]:-}" /opt/homebrew/bin/fzf /usr/local/bin/fzf "$HOME/.local/bin/fzf")
  for candidate in "${candidates[@]}"; do
    if jobs_fzf_probe "$candidate"; then JOBS_FZF_BIN="${candidate:A}"; return 0; fi
  done
  return 1
}
# 只读检查不修复；已确认业务仅在缺失或损坏时补齐选择器并刷新当前进程。
jobs_fzf_ensure() {
  local mode="${1:-required}" brew="" action=install result=0 attempt=0 delay=1 output_log="" prefix="" offset=0 log_result=0
  # 选择器使用绝对路径，查找和安装过程中的 PATH 调整只留在本函数。
  local PATH="$PATH"
  local -a command_status
  if [[ "$mode" != check ]] && { [[ ! -t 0 || ! -t 2 ]] || [[ "${IS_SOURCETREE_RUNTIME:-0}" == 1 ]]; }; then
    print -u2 -r -- '✖ 选择器需要可交互终端；未安装依赖或执行后续业务。'
    return 1
  fi
  if jobs_fzf_find; then
    return 0
  fi
  [[ "$mode" != check ]] || { print -u2 -r -- '✖ fzf 路径、版本或菜单选项检查失败；只读模式未安装或修复。'; return 1; }
  jobs_fzf_note '➤ 本次键盘选择需要健康 fzf；仅在缺失或损坏时通过 Homebrew 准备，Ctrl+C 可取消。' || return $?
  jobs_brew_install_or_exit >&2 || return $?
  brew="${JOBS_HOMEBREW_BIN:-}"
  [[ -n "$brew" ]] || { jobs_fzf_note '✖ Homebrew 准备未返回可执行路径。'; return 1; }
  prefix="$("$brew" --prefix)" || return $?
  export PATH="$prefix/bin:$prefix/sbin:$PATH"
  rehash
  output_log="${LOG_FILE:-${TMPDIR:-/tmp}/JobsFzf.$$.log}"
  HOMEBREW_NO_AUTO_UPDATE=1 "$brew" list --versions fzf >/dev/null 2>&1 && action=reinstall
  while true; do
    (( attempt += 1 ))
    jobs_fzf_note "➤ 必需依赖 fzf｜来源：https://formulae.brew.sh/formula/fzf｜目标：$prefix｜$action，第 $attempt 次；网络失败持续重试，Ctrl+C 结束。" || return $?
    offset=0
    [[ ! -f "$output_log" ]] || offset="$(/usr/bin/wc -c < "$output_log")"
    HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 jobs_brew_via_route "$brew" "$action" fzf 2>&1 | jobs_prompt_tee "$output_log" >&2
    command_status=("${pipestatus[@]}")
    result=${command_status[1]}
    log_result=${command_status[2]}
    if (( log_result != 0 )); then print -u2 -r -- "✖ fzf 输出记录失败，退出码 $log_result；未继续重试或报告就绪。"; return "$log_result"; fi
    if (( result == 0 )); then
      rehash
      if jobs_fzf_find; then jobs_fzf_note "✔ fzf 已通过版本与菜单选项复检：$JOBS_FZF_BIN"; return 0; fi
      jobs_fzf_note '✖ 安装器返回成功，但 fzf 仍未通过实际选项复检；保留日志并停止，未进入业务。'
      return 1
    fi
    case "$result" in 129|130|137|143) return "$result" ;; esac
    if /usr/bin/tail -c +$((offset + 1)) "$output_log" | /usr/bin/tail -c 65536 | /usr/bin/grep -Eqi 'Permission denied|Operation not permitted|No space left|No available formula|No formulae found|File exists|unsupported|not supported|license.*(not accepted|rejected)|authentication failed|certificate.*(invalid|verify failed)'; then
      jobs_fzf_note "✖ 必需依赖遇到确定的本地、版本、认证或许可阻塞，退出码 $result；日志：$output_log"
      return "$result"
    fi
    jobs_fzf_note "⚠ fzf 获取失败，退出码 $result；${delay} 秒后继续同一流程。日志：$output_log" || return $?
    /bin/sleep "$delay" || return $?
    (( delay < 30 )) && delay=$(( delay * 2 > 30 ? 30 : delay * 2 ))
  done
}
# 返回、取消和选择器失败分别传播。
jobs_fzf_pick() {
  local title="$1" level="${2:-root}" selected="" result=0 record="" key="" choice="" index=0 header=""
  shift 2
  local -a choices=("$@") menu=()
  JOBS_FZF_SELECTED=""
  JOBS_FZF_SELECTED_INDEX=0
  JOBS_FZF_QUERY="${JOBS_FZF_INITIAL_QUERY:-}"
  (( ${#choices[@]} )) || return 1
  for choice in "${choices[@]}"; do
    [[ "$choice" != *$'\n'* && "$choice" != *$'\r'* ]] || { jobs_fzf_note '✖ 候选包含换行，停止以避免错误映射。'; return 1; }
  done
  local force=0 confirm_root=0 bindings='up:up,down:down,tab:down,shift-tab:up'
  [[ "$level" != confirm-root ]] || confirm_root=1
  if [[ "$level" == confirm-* ]]; then force=1; level="${level#confirm-}"; JOBS_FZF_QUERY=""; fi
  if [[ "$level" == force-* ]]; then force=1; level="${level#force-}"; fi
  if (( ${#choices[@]} == 1 && ! force )); then JOBS_FZF_SELECTED="${choices[1]}" JOBS_FZF_SELECTED_INDEX=1; return 0; fi
  jobs_fzf_ensure >&2 || return $?
  if [[ "$level" == root ]]; then
    header='↑/↓ 或 Tab 选择；回车确认；← / Esc / Ctrl+C 取消'
    if (( confirm_root )); then
      header='先按 ↑/↓ 或 Tab 选择，再按回车确认；← / Esc / Ctrl+C 取消'
      bindings='start:unbind(enter),up:up+rebind(enter),down:down+rebind(enter),tab:down+rebind(enter),shift-tab:up+rebind(enter)'
    fi
  else
    menu+=($'B\t← 返回上一层')
    header='↑/↓ 或 Tab 选择；回车确认；← 返回上一层；Esc / Ctrl+C 取消'
  fi
  for choice in "${choices[@]}"; do
    [[ "$choice" != *$'\n'* && "$choice" != *$'\r'* ]] || { jobs_fzf_note '✖ 候选包含换行，停止以避免错误映射。'; return 1; }
    (( index += 1 ))
    menu+=("D${index}"$'\t'"$choice")
  done
  selected="$(print -rl -- "${menu[@]}" | /usr/bin/env -u FZF_DEFAULT_OPTS -u FZF_DEFAULT_OPTS_FILE -u FZF_DEFAULT_COMMAND \
    "$JOBS_FZF_BIN" --no-multi --sync --print-query --query="$JOBS_FZF_QUERY" --layout=reverse --height=60% --border --delimiter=$'\t' --with-nth=2.. --prompt="$title > " \
      --bind="$bindings" --expect=left,shift-left,alt-left,ctrl-left,alt-shift-left,ctrl-shift-left,ctrl-alt-left,ctrl-alt-shift-left --header="$header")" || result=$?
  if [[ "$selected" == *$'\n'* ]]; then
    JOBS_FZF_QUERY="${selected%%$'\n'*}"
    selected="${selected#*$'\n'}"
    key="${selected%%$'\n'*}"
    record="${selected#*$'\n'}"
  fi
  if [[ "$key" == (left|shift-left|alt-left|ctrl-left|alt-shift-left|ctrl-shift-left|ctrl-alt-left|ctrl-alt-shift-left) ]]; then
    local queued_key=''
    # 退页后必须重新按键，避免将离开页排队的回车交给上一页。
    if [[ -t 0 || -t 2 ]]; then
      while IFS= read -sk 1 -t 0.15 queued_key 2>/dev/null; do :; done
    fi
    [[ "$level" == root ]] && return 130 || return 20
  fi
  (( result == 0 )) || { (( result == 1 || result == 130 )) && return 130; return "$result"; }
  key="${record%%$'\t'*}"
  [[ -n "$record" ]] || return 130
  [[ "$key" != B ]] || return 20
  [[ "$key" == D<-> ]] || { jobs_fzf_note '✖ 选择器返回无效操作标记。'; return 1; }
  index="${key#D}"
  (( index >= 1 && index <= ${#choices[@]} )) && [[ "$record" == "D${index}"$'\t'"${choices[index]}" ]] || {
    jobs_fzf_note '✖ 选择器返回了不属于当前清单的数据。'; return 1
  }
  JOBS_FZF_SELECTED="${choices[index]}"
  JOBS_FZF_SELECTED_INDEX="$index"
  return 0
}
# 按真实候选集记住本层查询；返回保留，候选改变后清空，确认菜单不复用查询。
jobs_fzf_menu() {
  local title="$1" level="${2:-root}" result=0 cache_key="" signature=""
  shift 2
  local -a choices=("$@")
  typeset -gA JOBS_FZF_SAVED_QUERIES JOBS_FZF_SAVED_ROWS
  cache_key="$level"$'\x1f'"$title"
  signature="${(F)choices}"
  local JOBS_FZF_INITIAL_QUERY=""
  if [[ "${JOBS_FZF_SAVED_ROWS[$cache_key]-}" == "$signature" ]]; then
    JOBS_FZF_INITIAL_QUERY="${JOBS_FZF_SAVED_QUERIES[$cache_key]-}"
  fi
  jobs_fzf_pick "$title" "force-$level" "${choices[@]}" || result=$?
  JOBS_FZF_SAVED_ROWS[$cache_key]="$signature"
  JOBS_FZF_SAVED_QUERIES[$cache_key]="$JOBS_FZF_QUERY"
  return "$result"
}
# 为单层旧调用保留纯数据 stdout；多层调用直接使用 pick 的结果和查询字段。
jobs_fzf_choose() {
  jobs_fzf_pick "$@" || return $?
  print -r -- "$JOBS_FZF_SELECTED"
}
# JOBS_FZF_REQUIRED_END

resolve_fzf() {
  jobs_fzf_find || { FZF_BIN=""; return 1; }
  FZF_BIN="$JOBS_FZF_BIN"
}

# 无交互filter模式实际校验所需选项，不用help是否列出反向参数冒充能力。
fzf_capability_probe() {
  jobs_fzf_probe "$FZF_BIN"
}
# JOBS_FLUTTER_RUNNER_FZF：0 关闭；always 忽略终端检测（供测试注入）。
fzf_ready() {
  local mode="${JOBS_FLUTTER_RUNNER_FZF:-auto}"
  [[ "$mode" != 0 ]] || return 1
  [[ "$mode" == always || ( -t 0 && -t 1 ) ]] || return 1
  jobs_fzf_ensure || return $?
  FZF_BIN="$JOBS_FZF_BIN"
  FZF_VALIDATED_BIN="$FZF_BIN"
}

# 只把展示名交给选择器；以原序号映回ID，重复名称也不会误选。
fzf_pick_row() {
  local heading="$1" parent="${2:-0}" result=0 level=root row="" index=0

  local -a lines=() identifiers=()
  for row in "${ROWS[@]}"; do
    if [[ "$row" == *$'\t'* ]]; then
      identifiers+=("${row%%$'\t'*}")
      lines+=("${row#*$'\t'}")
    else
      identifiers+=("$row")
      lines+=("$row")
    fi
  done
  REPLY=""
  [[ "$parent" != 1 ]] || level=child
  jobs_fzf_menu "$heading" "$level" "${lines[@]}" || result=$?
  if (( result == 20 )); then REPLY=__back__; return 0; fi
  (( result == 0 )) || return "$result"
  FZF_BIN="$JOBS_FZF_BIN"
  index="${JOBS_FZF_SELECTED_INDEX:-0}"
  (( index >= 1 && index <= ${#identifiers[@]} )) || return 1
  REPLY="${identifiers[index]}"
}

# 已显示的父页支持返回；保留原有的文本与回车输入。
flutter_config_go_back() {
  flutter_back_pressed=1
  BUFFER=''
  # 页切换前清掉已排队的按键，上一页只接受返回后重新按下的键。
  local pending_key=''
  while IFS= read -sk 1 -t 0.15 pending_key 2>/dev/null; do
    :
  done
  zle accept-line
}

flutter_read_config_answer() {
  local KEYTIMEOUT=30 sequence=''
  local prompt="${1//\%/%%}" keymap=jobs-flutter-runtime flutter_back_pressed=0 rc=0
  [[ -t 0 ]] || return 130
  if jobs_prompt_color_ready; then
    prompt=$'%{\033[1;31m%}'"$prompt"$'%{\033[0m%}'
  fi
  zle -N flutter_config_go_back || return 1
  bindkey -N "$keymap" emacs || { zle -D flutter_config_go_back; return 1; }
  for sequence in $'\e[D' $'\eOD' $'\e\e[D' $'\e\eOD' $'\e[1;'{2..8}D; do
    bindkey -M "$keymap" "$sequence" flutter_config_go_back || { rc=1; break; }
  done
  (( rc != 0 )) || vared -e -p "$prompt" -M "$keymap" -m "$keymap" answer || rc=$?
  bindkey -D "$keymap"
  zle -D flutter_config_go_back
  (( flutter_back_pressed )) && return 20
  (( rc == 0 )) || return 130
}

select_row() {
  local heading="$1" parent="${2:-0}" answer="" row="" index=1 result=0
  (( ${#ROWS} > 0 )) || return 1
  fzf_ready || result=$?
  if (( result == 0 )); then
    log "$heading"
    fzf_pick_row "$heading" "$parent"
    return $?
  fi
  (( result == 1 )) || return "$result"
  [[ "${JOBS_FLUTTER_RUNNER_FZF:-auto}" == 0 && -t 0 && -t 1 ]] || {
    log '✖ 交互选择尚未就绪或缺少终端，已停止；未退回编号输入。'
    return 1
  }
  log "$heading"
  for row in "${ROWS[@]}"; do
    log "  ${index}、${row#*$'\t'}"
    (( index++ ))
  done
  while true; do
    answer=""
    if [[ "$parent" == 1 ]]; then
      result=0
      flutter_read_config_answer '输入编号；← 返回上一页配置；直接回车取消：' || result=$?
      if (( result == 20 )); then REPLY=__back__; return 0; fi
      (( result == 0 )) || return "$result"
    else
      IFS= read -r "answer?$(jobs_prompt_render '输入编号，直接回车取消：')" || return 130
    fi
    [[ -n "$answer" ]] || return 130
    if [[ "$parent" == 1 && "$answer" == [bB] ]]; then REPLY=__back__; return 0; fi
    if [[ "$answer" == <-> ]] && (( answer >= 1 && answer <= ${#ROWS} )); then
      REPLY="${ROWS[$answer]%%$'\t'*}"
      return 0
    fi
    log '⚠ 编号无效，请重新输入。'
  done
}

# 设备枚举使用短超时；公共SDK下载已在选择设备前独立完成。
refresh_devices() {
  local seconds="${1:-30}" output="$LOG_FILE.devices.json" table="" group="${2:-all}"
  log 'ℹ 正在读取 Flutter 设备列表…'
  if run_bounded "$seconds" "$output" "$FLUTTER_BIN" devices --machine --device-timeout 10; then
    table="$(json_helper devices "$output" "$PROJECT_PATH" "$group")" || { log "⚠ 无法解析设备响应：$output"; ROWS=(); return 1; }
    ROWS=("${(@f)table}")
    [[ -n "$table" ]] || ROWS=()
  else
    ROWS=()
    log "⚠ 设备查询失败，可重新加载或选择 iOS 模拟器；详情：$output"
    if [[ -s "$output" ]]; then
      log '➤ 最近输出：'
      /usr/bin/tail -n 5 "$output" | while IFS= read -r line; do log "  $line"; done
    fi
    return 1
  fi
}

# 随包体检延迟加载，Worker 仅执行已经通过门禁的运行任务。
load_run_preflight() {
  local helper="$SCRIPT_DIR/【MacOS】Flutter运行前体检.zsh/【MacOS】Flutter运行前体检.zsh"
  [[ -f "$helper" && ! -L "$helper" ]] || { log "✖ 缺少运行前环境体检模块：$helper；请更新完整工具包。"; return 1; }
  source "$helper" || return $?
  helper="$SCRIPT_DIR/【MacOS】Flutter运行前体检.zsh/【MacOS】Flutter运行环境准备.zsh/【MacOS】Flutter运行环境准备.zsh"
  [[ -s "$helper" && ! -L "$helper" ]] || { log "✖ 缺少运行环境准备模块：$helper"; return 1; }
  source "$helper" || return $?
  (( ${+functions[jobs_flutter_preflight_overview]} && ${+functions[jobs_flutter_preflight_require]} && ${+functions[jobs_flutter_harmony_discovery_rows]} )) || {
    log '✖ 运行前环境体检模块不完整，已停止。'
    return 1
  }
}

# 原选择贯穿准备与设备复核；失败后停止本轮，不重放获取流程或改选其它设备。
prepare_harmony_run_target() {
  local key="$1" result=0 attempt=0 attempts="${JOBS_HARMONY_DEVICE_WAIT_ATTEMPTS:-3}" target=""
  local directory="$SCRIPT_DIR/【MacOS】Flutter运行前体检.zsh" usb="$LOG_FILE.harmony-run.usb.plist"
  local preparation="$directory/【MacOS】鸿蒙运行环境准备.zsh/【MacOS】鸿蒙运行环境准备.zsh"
  HARMONY_PREPARATION_FAILED=1
  DEVICE_ID=""
  [[ "$attempts" == <-> ]] && (( attempts >= 1 && attempts <= 12 )) || { log '✖ 鸿蒙设备等待次数无效，已停止。'; return 1; }
  [[ -f "$preparation" && ! -L "$preparation" && -f "$(jobs_layout_file "$directory/Flutter运行前体检.jxa")" ]] || {
    log '✖ 缺少随包鸿蒙运行环境准备模块，请更新完整工具包。'; return 1
  }
  # 先核验物理身份；没有序列号或已换机时，不为未知目标改写项目环境。
  print -r -- '[]' > "$LOG_FILE.harmony-run.identity.json" || return 1
  if [[ "$key" == __harmony_usb__:* ]]; then
    run_bounded 8 "$usb" /usr/sbin/ioreg -p IOUSB -a -l || return $?
  fi
  /usr/bin/osascript -l JavaScript "$(jobs_layout_file "$directory/Flutter运行前体检.jxa")" harmony-run-target \
    "$key" "$LOG_FILE.harmony-run.identity.json" "$usb" >> "$LOG_FILE" 2>&1 || {
    log "✖ 无法确认原鸿蒙设备身份，未开始环境准备；请重新加载设备。详情：$LOG_FILE"; return 1
  }
  if [[ "$PROJECT_SDK_PROFILE" == stable ]]; then
    select_project_sdk_profile ohos || return $?
  fi
  source "$preparation" || return $?
  (( ${+functions[jobs_flutter_prepare_harmony_for_run]} )) || { log '✖ 鸿蒙运行准备接口不可用。'; return 1; }
  jobs_flutter_prepare_harmony_for_run "$key" || return $?
  [[ "$REPLY" == "$key" ]] || { log '✖ 环境准备返回了不同设备，未继续运行。'; return 1; }
  find_flutter || return $?
  jobs_flutter_preflight_overview || return $?
  if [[ "${JOBS_PREFLIGHT_STATE[ohos]:-failed}" != passed ]]; then
    log "✖ 鸿蒙环境复检未通过，已停止本轮运行：${JOBS_PREFLIGHT_DETAIL[ohos]:-仍有未满足的运行条件。}"
    return 1
  fi
  log '▶ 环境准备完成，等待原鸿蒙设备进入 Flutter 授权列表；只重查设备，不重复准备环境。'
  for (( attempt = 1; attempt <= attempts; attempt++ )); do
    result=0
    if refresh_devices 15; then
      if [[ "$key" == __harmony_usb__:* ]]; then
        run_bounded 8 "$usb" /usr/sbin/ioreg -p IOUSB -a -l || return $?
      fi
      target="$(/usr/bin/osascript -l JavaScript "$(jobs_layout_file "$directory/Flutter运行前体检.jxa")" harmony-run-target \
        "$key" "$LOG_FILE.devices.json" "$usb" 2>> "$LOG_FILE")" || {
        log "✖ 原鸿蒙设备身份复核失败，未改选其它设备；请重新加载。详情：$LOG_FILE"; return 1
      }
      if [[ -n "$target" ]]; then
        DEVICE_ID="$target"
        HARMONY_PREPARATION_FAILED=0
        return 0
      fi
    fi
    (( attempt >= attempts )) || /bin/sleep 1
  done
  log '✖ 原鸿蒙设备仍未授权或未被当前 SDK 识别，已停止本轮；请确认手机 USB 调试授权后重新加载，未运行其它设备。'
  return 1
}

# 平台来自本轮设备 JSON，拒绝设备消失、无法解析或未知平台的绕过。
require_selected_device_environment() {
  local platform="" kind=physical
  platform="$(json_helper precache-platform "$LOG_FILE.devices.json" "$DEVICE_ID")" || {
    log '✖ 无法确认所选设备的平台，请重新加载设备列表后重试。'
    return 1
  }
  [[ -n "$platform" ]] || { log '✖ 所选设备未声明可体检的平台，未启动 Flutter。'; return 1; }
  if (( ${+functions[jobs_run_prepare_required]} )); then
    if [[ "$platform" == ios ]]; then
      kind="$(json_helper device-group "$LOG_FILE.devices.json" "$DEVICE_ID")" || return $?
    fi
    jobs_run_prepare_required "$platform" "$kind" || return $?
  fi
  if [[ "$platform" == ohos && ( "$PROJECT_SDK_PROFILE" == stable || "${JOBS_PREFLIGHT_STATE[ohos]:-failed}" != passed ) ]]; then
    prepare_harmony_run_target "$DEVICE_ID" || return $?
  fi
  jobs_flutter_preflight_require "$platform" "$DEVICE_ID" || return $?
  if (( ! ${RUN_CREATED_DEVICE:-0} && ${+functions[jobs_run_offer_optional]} )); then
    jobs_run_offer_optional "$platform" || return $?
  fi
}

read_simulator_inventory() {
  /usr/bin/xcode-select -p >/dev/null 2>&1 || die '未选择 Xcode 开发目录，请先完成 Xcode 安装与配置。'
  run_bounded 30 "$LOG_FILE.simulators.json" /usr/bin/xcrun simctl list --json || die 'simctl 不可用，请确认当前开发目录是完整 Xcode，且已接受许可。'
}

# 只在明确不兼容且用户精确输入 r 后才重选，一路回车不会再反复弹出型号 / 系统列表。
confirm_simulator_reselection() {
  local answer=""
  if IFS= read -r "answer?$(jobs_prompt_render '输入 r 重新选择型号和系统；直接回车或其它输入停止：')" && [[ "$answer" == [rR] ]]; then
    return 0
  fi
  log '➤ 已停止，未重复选择或再次创建模拟器。'
  return 1
}

# 与独立初始化脚本同款命名：型号名@时间-进程号；创建前刷新已有设备，撞名追加“ (2)”。
simulator_name_for() {
  local type_name="$1" base="" name="" output="$LOG_FILE.devices.json"
  [[ -n "$type_name" ]] || return 1
  base="${type_name}@$(/bin/date '+%Y.%m.%d %H:%M:%S')-$$"
  run_bounded 30 "$output" /usr/bin/xcrun simctl list devices --json || return 1
  name="$(json_helper unique-name "$output" "$base")" || return 1
  [[ -n "$name" ]] || return 1
  REPLY="$name"
}

# 型号与系统分别列出：先按“有无可搭配系统”推荐型号，再只列匹配该型号的系统。
create_simulator() {
  local table="" type_id="" runtime_id="" type_name="" runtime_name="" simulator_name=""
  local simulator_id="" row="" output="$LOG_FILE.create" create_status=0
  while true; do
    table="$(json_helper preferred-types "$LOG_FILE.simulators.json" "$(/usr/bin/uname -m)")" || die '无法解析模拟器型号。'
    ROWS=("${(@f)table}")
    [[ -n "$table" ]] || die 'Xcode 没有可用 iPhone 型号。'
    select_row '选择模拟器设备型号：' 1 || return $?
    [[ "$REPLY" != __back__ ]] || return 10
    type_id="$REPLY"
    type_name=""
    for row in "${ROWS[@]}"; do
      if [[ "${row%%$'\t'*}" == "$type_id" ]]; then
        # 展示列的“（本机无可搭配系统）”标注只用于选择，不进入设备名。
        type_name="${row#*$'\t'}"
        type_name="${type_name%%'（本机无可搭配系统）'}"
        break
      fi
    done
    [[ -n "$type_name" ]] || type_name="$type_id"
    table="$(json_helper runtimes "$LOG_FILE.simulators.json")" || die '无法解析 iOS Runtime。'
    [[ -n "$table" ]] || die '没有可用的 iOS Runtime，请在 Xcode → Settings → Components（旧版 Platforms）安装 iOS，再重新运行。'
    table="$(json_helper compatible-runtimes "$LOG_FILE.simulators.json" "$(/usr/bin/uname -m)" "$type_id")" || die '无法匹配所选型号的 iOS 系统。'
    ROWS=("${(@f)table}")
    if [[ -z "$table" ]]; then
      log '✖ 所选型号没有可搭配的已安装 iOS 系统；请在 Xcode 安装对应 Runtime，或重新选择型号。'
      confirm_simulator_reselection || return 1
      continue
    fi
    select_row '选择 iOS 系统版本（已按所选型号匹配排序）：' 1 || return $?
    [[ "$REPLY" != __back__ ]] || continue
    runtime_id="$REPLY"
    runtime_name=""
    for row in "${ROWS[@]}"; do
      if [[ "${row%%$'\t'*}" == "$runtime_id" ]]; then
        runtime_name="${row#*$'\t'}"
        break
      fi
    done
    simulator_name_for "$type_name" || die '无法确认唯一的模拟器名称。'
    simulator_name="$REPLY"
    log "将创建模拟器：$type_name / $runtime_name"
    log "➤ 新名称：$simulator_name"
    create_status=0
    run_bounded 45 "$output" /usr/bin/xcrun simctl create "$simulator_name" "$type_id" "$runtime_id" || create_status=$?
    simulator_id="$(/bin/cat "$output" 2>/dev/null)"
    if (( create_status == 0 )); then
      if [[ ! "$simulator_id" =~ '^[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}$' ]]; then
        log "✖ simctl 没有返回有效 UDID：$output"
        log '➤ 已停止，未自动重试；请检查 Simulator 设备列表。'
        return 1
      fi
      REPLY="$simulator_id"
      return 0
    fi
    # 只有 Xcode 明确写出 Incompatible device 才算组合不受支持；
    # 泛化的 Unable to create a device for device type 可能来自权限或状态问题，不自动重选。
    if (( create_status != 124 )) && [[ "$simulator_id" == *'Incompatible device'* ]]; then
      log "⚠ 当前型号 / 系统组合不受支持：$simulator_id"
      log '➤ 未删除任何既有模拟器，设备列表保持不变。'
      confirm_simulator_reselection || return 1
      continue
    fi
    log "✖ 创建失败（退出码 ${create_status}），未自动重试，未删除任何既有模拟器：$output"
    return 1
  done
}

# Xcode 27 起模拟器界面改名为 DeviceHub.app 并移到 Xcode.app/Contents/Applications；
# 旧版为 Xcode.app/Contents/Developer/Applications/Simulator.app，两种布局都要认。
simulator_interface_path() {
  local developer="$1" candidate=""
  for candidate in "$developer/Applications/Simulator.app" "${developer:h}/Applications/Simulator.app" \
    "${developer:h}/Applications/DeviceHub.app"; do
    [[ -d "$candidate" ]] || continue
    REPLY="$candidate"
    return 0
  done
  return 1
}

simulator_interface_app() {
  local simctl_path=""
  simctl_path="$(/usr/bin/xcrun --find simctl 2>/dev/null)" || return 1
  [[ "$simctl_path" == */usr/bin/simctl ]] || return 1
  simulator_interface_path "${simctl_path%/usr/bin/simctl}"
}

# 设备已启动，界面打不开只提示，不终止本次运行。
reveal_simulator_interface() {
  local simulator_id="$1" app=""
  if ! simulator_interface_app; then
    log '⚠ 当前 Xcode 没有 Simulator / Device Hub，跳过打开界面；设备已启动，可在 Xcode → Devices and Simulators 查看。'
    return 1
  fi
  app="$REPLY"
  if [[ "${app:t}" == 'Simulator.app' ]]; then
    /usr/bin/open -a "$app" --args -CurrentDeviceUDID "$simulator_id" || {
      log "⚠ 无法打开模拟器界面：$app"
      return 1
    }
    log "➤ 已打开模拟器界面：$app"
    return 0
  fi
  /usr/bin/open -a "$app" || {
    log "⚠ 无法打开模拟器界面：$app"
    return 1
  }
  log "➤ 已打开 Device Hub：$app"
  log "➤ 请在 Device Hub 按设备名选中该模拟器（$simulator_id）。"
}

select_ios_simulator() {
  local table="" simulator_id="" row="" attempt=0 mode="${1:-manage}"
  read_simulator_inventory
  table="$(json_helper simulators "$LOG_FILE.simulators.json")" || die '无法解析模拟器列表。'
  ROWS=("${(@f)table}")
  [[ -n "$table" ]] || ROWS=()
  if [[ "$mode" == unified ]]; then
    ROWS+=($'__refresh__:device\t刷新设备' $'__create__\t新建 iOS 虚拟设备')
    select_row 'iOS 虚拟设备：' 1 || return $?
    case "$REPLY" in
      __back__) return 10 ;;
      __refresh__:device) return 20 ;;
      __create__) run_simulator_creator ios; return $? ;;
      *) simulator_id="$REPLY" ;;
    esac
  elif [[ "$mode" == existing ]]; then
    (( ${#ROWS} > 0 )) || { log 'ℹ 尚无可用 iOS 模拟器，请返回“新建设备”创建。'; return 1; }
    select_row '启动已有 iOS 模拟器：' 1 || return $?
    [[ "$REPLY" != __back__ ]] || return 10
    simulator_id="$REPLY"
  elif (( ${#ROWS} > 0 )); then
    ROWS+=($'create\t创建新的 iOS 模拟器')
    select_row '选择 iOS 模拟器：' || return 1
    simulator_id="$REPLY"
  else
    log 'ℹ 尚无可用 iOS 模拟器，进入内置初始化流程。'
    simulator_id=create
  fi
  if [[ "$simulator_id" == create ]]; then
    create_simulator || return $?
    simulator_id="$REPLY"
  fi
  /usr/bin/xcrun simctl boot "$simulator_id" > "$LOG_FILE.boot" 2>&1 || {
    /usr/bin/xcrun simctl list devices booted | /usr/bin/grep -Fq "$simulator_id" || die "模拟器启动失败：$LOG_FILE.boot"
  }
  log "ℹ 等待所选模拟器就绪：$simulator_id"
  run_bounded 180 "$LOG_FILE.bootstatus" /usr/bin/xcrun simctl bootstatus "$simulator_id" -b || die "模拟器未在 180 秒内启动完成：$LOG_FILE.bootstatus"
  reveal_simulator_interface "$simulator_id" || log 'ℹ 界面未打开不影响运行；Flutter 仍会使用已启动的模拟器。'
  # 模拟器启动后等待Flutter设备发现刷新；公共制品已在前置流程准备。
  wait_for_simulator_recognition "$simulator_id"
}

# 新建模拟器后等设备出现在 Flutter 列表：首次 120 秒、第二次 60 秒、之后 30 秒，共 4 次。
wait_for_simulator_recognition() {
  local simulator_id="$1" attempt=0 timeout=30
  for attempt in 1 2 3 4; do
    if (( attempt == 1 )); then
      timeout=120
    elif (( attempt == 2 )); then
      timeout=60
    else
      timeout=30
    fi
    refresh_devices "$timeout" || { log "ℹ 第 ${attempt} 次读取设备列表失败，将继续重试。"; /bin/sleep 2; continue; }
    for row in "${ROWS[@]}"; do
      if [[ "${(L)${row%%$'\t'*}}" == "${(L)simulator_id}" ]]; then
        DEVICE_ID="${row%%$'\t'*}"
        return 0
      fi
    done
    log 'ℹ Flutter 尚未发现所选模拟器，正在重新加载…'
    /bin/sleep 3
  done
  die '模拟器已启动，但 Flutter 尚未识别；保留模拟器，请检查 flutter doctor 后重试。'
}

# Android SDK 与模拟器选择复用独立运行器的同源实现。
resolve_android_tools() {
  local candidate="" tool="" root="" command_path="${commands[emulator]:-}"
  local -a roots=("${ANDROID_HOME:-}" "${ANDROID_SDK_ROOT:-}" "$HOME/Library/Android/sdk")
  [[ -z "$command_path" ]] || roots+=("${command_path:A:h:h}")
  ANDROID_RUN_SDK=""
  ANDROID_RUN_AVDMANAGER=""
  ANDROID_RUN_SDKMANAGER=""
  for root in "${roots[@]}"; do
    [[ -n "$root" && -d "$root" ]] || continue
    [[ -d "$root/emulator" || -d "$root/cmdline-tools" ]] || continue
    ANDROID_RUN_SDK="${root:A}"
    break
  done
  [[ -n "$ANDROID_RUN_SDK" ]] || { log '⚠ 未找到 Android SDK；先运行“初始化 Android 模拟器”准备工具链，或设置 ANDROID_HOME。'; return 1; }
  ANDROID_RUN_EMULATOR="$ANDROID_RUN_SDK/emulator/emulator"
  ANDROID_RUN_ADB="$ANDROID_RUN_SDK/platform-tools/adb"
  for candidate in "$ANDROID_RUN_SDK/cmdline-tools/latest/bin" "$ANDROID_RUN_SDK"/cmdline-tools/*/bin(N/); do
    [[ -x "$candidate/avdmanager" && -x "$candidate/sdkmanager" ]] || continue
    ANDROID_RUN_AVDMANAGER="$candidate/avdmanager"
    ANDROID_RUN_SDKMANAGER="$candidate/sdkmanager"
    break
  done
  export ANDROID_HOME="$ANDROID_RUN_SDK" ANDROID_SDK_ROOT="$ANDROID_RUN_SDK"
  log "Android SDK：$ANDROID_RUN_SDK"
}
# 清单只包含安全 AVD 名称；已有设备无需依赖 Java 或 avdmanager。
read_android_avds() {
  local output="$LOG_FILE.avds" avd=""
  [[ -x "$ANDROID_RUN_EMULATOR" ]] || { ROWS=(); return 0; }
  run_bounded 30 "$output" "$ANDROID_RUN_EMULATOR" -list-avds || { log "⚠ 无法读取 Android AVD：$output"; return 1; }
  ROWS=()
  while IFS= read -r avd; do
    avd="${avd%$'\r'}"
    [[ "$avd" =~ '^[A-Za-z0-9_.-]+$' ]] && ROWS+=("${avd}"$'\t'"${avd}")
  done < "$output"
}
# 本机 ABI 只列稳定手机 / 平板镜像，优先复用已下载的完整映像。
android_image_rows() {
  local abi="$1" properties="" directory="" package=""
  for properties in "$ANDROID_RUN_SDK"/system-images/*/*/"$abi"/source.properties(N); do
    directory="${properties:h}"
    [[ -f "$directory/system.img" ]] || continue
    package="system-images;${${directory#"$ANDROID_RUN_SDK/system-images/"}//\//;}"
    print -r -- "$package" | /usr/bin/grep -Eq "^system-images;android-[0-9]+(\.[0-9]+)?(-ext[0-9]+)?;(google_apis|google_apis_playstore|default);${abi}$" || continue
    print -r -- "$package"$'\t'"${package#system-images;}（已安装）"
  done
}
# 下载明确选中的缺失组件，许可证保留本人交互，不更新其它 SDK 包。
install_android_packages() {
  local package=""
  (( $# > 0 )) || return 0
  [[ -x "$ANDROID_RUN_SDKMANAGER" ]] || { log '⚠ 缺少 sdkmanager，请先在 Android Studio 安装 Android SDK Command-line Tools。'; return 1; }
  log '来源：Google Android SDK Repository（https://dl.google.com/android/repository/）'
  log "目标：$ANDROID_RUN_SDK"
  for package in "$@"; do
    log "➤ 安装：$package（许可证请本人阅读后选择）"
    "$ANDROID_RUN_SDKMANAGER" --sdk_root="$ANDROID_RUN_SDK" --install "$package" --channel=0 2>&1 | /usr/bin/tee -a "$LOG_FILE"
    (( pipestatus[1] == 0 )) || { log "✖ 安装失败：$package"; return 1; }
  done
}
# 只供有界任务的子进程调用：exec 保持创建器为被计时 PID，避免超时后管道子进程继续创建。
create_android_avd_command() {
  exec "$ANDROID_RUN_AVDMANAGER" create avd -n "$1" -k "$2" --device "$3" <<< no
}
# 型号与系统分层返回，选定系统后补齐组件并创建设备。
create_android_emulator() {
  local output="$LOG_FILE.android-models" table="" models="" model="" image="" abi="" avd="" row="" avd_home=""
  local -a packages=()
  [[ -x "$ANDROID_RUN_AVDMANAGER" ]] || { log '⚠ 缺少 avdmanager，请先在 Android Studio 安装 Android SDK Command-line Tools（含可用 Java），再重试。'; return 1; }
  run_bounded 45 "$output" "$ANDROID_RUN_AVDMANAGER" list device || { log "⚠ 读取 Android 型号失败，请检查 Java / Command-line Tools：$output"; return 1; }
  models="$(/usr/bin/awk '
    /^[[:space:]]*id:/ { id=$0; sub(/^[^"]*"/, "", id); sub(/".*$/, "", id) }
    /^[[:space:]]*Name:/ && id ~ /^[A-Za-z0-9_.-]+$/ {
      name=$0; sub(/^[[:space:]]*Name:[[:space:]]*/, "", name)
      if (tolower(id " " name) !~ /wear|watch|tv|television|automotive|desktop/) print id "\t" name
    }' "$output")"
  [[ -n "$models" ]] || { log "⚠ 未找到 Android 手机 / 平板型号：$output"; return 1; }
  case "$(/usr/bin/uname -m)" in
    arm64) abi=arm64-v8a ;;
    x86_64) abi=x86_64 ;;
    *) log '⚠ 当前主机架构不支持此 Android 模拟器初始化流程。'; return 1 ;;
  esac
  while true; do
    ROWS=("${(@f)models}")
    select_row '选择 Android 模拟器型号：' 1 || return $?
    [[ "$REPLY" != __back__ ]] || return 10
    model="$REPLY"
    while true; do
      table="$(android_image_rows "$abi")"
      ROWS=()
      [[ -z "$table" ]] || ROWS=("${(@f)table}")
      ROWS+=($'__download__\t从 Google 官方源选择其它系统镜像')
      select_row '选择 Android 系统镜像：' 1 || return $?
      [[ "$REPLY" != __back__ ]] || break
      image="$REPLY"
      if [[ "$image" == __download__ ]]; then
        [[ -x "$ANDROID_RUN_SDKMANAGER" ]] || { log '⚠ 缺少 sdkmanager，无法读取官方镜像。'; return 1; }
        log '➤ 从 Google Android SDK Repository 查询稳定系统镜像：https://dl.google.com/android/repository/'
        run_bounded 90 "$LOG_FILE.android-images" "$ANDROID_RUN_SDKMANAGER" --sdk_root="$ANDROID_RUN_SDK" --list --channel=0 || { log "⚠ 镜像清单查询失败：$LOG_FILE.android-images"; return 1; }
        table="$(/usr/bin/awk -F '|' -v abi="$abi" '{ p=$1; gsub(/^[[:space:]]+|[[:space:]]+$/, "", p); if (p ~ ("^system-images;android-[0-9]+(\\.[0-9]+)?(-ext[0-9]+)?;(google_apis|google_apis_playstore|default);" abi "$")) print p "\t" p }' "$LOG_FILE.android-images" | /usr/bin/sort -u)"
        [[ -n "$table" ]] || { log "⚠ 官方清单没有匹配 $abi 的稳定手机 / 平板镜像。"; continue; }
        ROWS=("${(@f)table}")
        select_row '选择要下载的 Android 系统镜像：' 1 || return $?
        [[ "$REPLY" != __back__ ]] || continue
        image="$REPLY"
      fi
      packages=()
      [[ -f "$ANDROID_RUN_SDK/${(j:/:)${(s:;:)image}}/system.img" ]] || packages+=("$image")
      [[ -x "$ANDROID_RUN_EMULATOR" ]] || packages+=(emulator)
      [[ -x "$ANDROID_RUN_ADB" ]] || packages+=(platform-tools)
      avd="Jobs_${model}_$(/bin/date '+%Y%m%d_%H%M%S')_$$"
      avd_home="${ANDROID_AVD_HOME:-${ANDROID_EMULATOR_HOME:-${ANDROID_USER_HOME:-$HOME/.android}}/avd}"
      log "将新建：$avd / $model / $image"
      (( ${#packages} == 0 )) || log "下载所需组件：${(j:、:)packages}；目标：$ANDROID_RUN_SDK"
      install_android_packages "${packages[@]}" || return 1
      [[ -x "$ANDROID_RUN_EMULATOR" && -x "$ANDROID_RUN_ADB" && -f "$ANDROID_RUN_SDK/${(j:/:)${(s:;:)image}}/system.img" ]] || { log '✖ Android 组件安装后复检失败，未创建设备。'; return 1; }
      read_android_avds || return 1
      for row in "${ROWS[@]}"; do
        [[ "${row%%$'\t'*}" != "$avd" ]] || { log '✖ 同名 AVD 已存在，未覆盖。'; return 1; }
      done
      [[ ! -e "$avd_home/$avd.ini" && ! -L "$avd_home/$avd.ini" && ! -e "$avd_home/$avd.avd" && ! -L "$avd_home/$avd.avd" ]] || { log '✖ AVD 名称已有遗留目录，未覆盖。'; return 1; }
      run_bounded 60 "$LOG_FILE.android-create" create_android_avd_command "$avd" "$image" "$model" || { log "✖ 创建失败，未自动重试或覆盖设备：$LOG_FILE.android-create"; return 1; }
      read_android_avds || return 1
      for row in "${ROWS[@]}"; do
        if [[ "${row%%$'\t'*}" == "$avd" ]]; then
          REPLY="$avd"
          return 0
        fi
      done
      log '✖ 创建命令成功但没有找到新 AVD，已停止，请检查 Device Manager。'
      return 1
    done
  done
}
# 用 AVD 名称精确匹配 adb 序列号，避免误选其它已连接手机或模拟器。
android_serial_for_avd() {
  local avd="$1" serial="" state="" rest="" name=""
  run_bounded 10 "$LOG_FILE.adb-devices" "$ANDROID_RUN_ADB" devices || return 1
  while read -r serial state rest; do
    [[ "$serial" == emulator-<-> && "$state" == device ]] || continue
    run_bounded 5 "$LOG_FILE.adb-name" "$ANDROID_RUN_ADB" -s "$serial" emu avd name || continue
    name="$(/usr/bin/head -n 1 "$LOG_FILE.adb-name")"
    if [[ "${name%$'\r'}" == "$avd" ]]; then
      REPLY="$serial"
      return 0
    fi
  done < "$LOG_FILE.adb-devices"
  return 1
}
# 等待目标 Android 完成开机，再等待同一 serial 出现在 Flutter 中。
wait_for_android_avd() {
  local avd="$1" serial="" current="" result=0 started=$SECONDS
  DEVICE_ID=""
  log "ℹ 等待 Android 模拟器就绪：$avd"
  while (( SECONDS - started < 240 )); do
    if [[ -n "${ANDROID_RUN_AVD_IDENTITY:-}" ]]; then
      current="$(jobs_sim_android_avd_identity "$avd")" || return 1
      [[ "$current" == "$ANDROID_RUN_AVD_IDENTITY" ]] || { log '✖ 原 AVD 的登记或配置身份已变化，停止等待，未改选。'; return 1; }
    fi
    if android_serial_for_avd "$avd"; then
      serial="$REPLY"
      if run_bounded 10 "$LOG_FILE.android-boot" "$ANDROID_RUN_ADB" -s "$serial" shell getprop sys.boot_completed &&
          [[ "$(/usr/bin/tr -d '\r\n ' < "$LOG_FILE.android-boot")" == 1 ]]; then
        result=0
        wait_for_simulator_recognition "$serial" || result=$?
        if (( result != 0 )); then
          DEVICE_ID=""
          return "$result"
        fi
        # Flutter枚举可能长时间等待；交接运行前再次绑定原AVD及原ADB端口。
        if [[ -n "${ANDROID_RUN_AVD_IDENTITY:-}" ]]; then
          current="$(jobs_sim_android_avd_identity "$avd")" || { DEVICE_ID=""; return 1; }
          [[ "$current" == "$ANDROID_RUN_AVD_IDENTITY" ]] || { DEVICE_ID=""; log '✖ Flutter等待期间原AVD身份已变化，未交接运行。'; return 1; }
        fi
        if ! android_serial_for_avd "$avd" || [[ "$REPLY" != "$serial" || "$DEVICE_ID" != "$serial" ]]; then
          DEVICE_ID=""
          log '✖ 原AVD的ADB连接已变化，未交接其它设备。'
          return 1
        fi
        return 0
      fi
    fi
    /bin/sleep 3
  done
  log "⚠ Android 未在 240 秒内完成开机；保留设备，请检查模拟器日志并重新加载：$avd"
  return 1
}
# 已有设备直接启动，空清单进入初始化；launchd 保留模拟器独立生命周期。
start_android_emulator() {
  local avd="" answer="" digest="" avd_session="" avd_label="" row="" identity="" mode="${1:-manage}" result=0
  local -A identities=()
  ANDROID_RUN_AVD_IDENTITY=""
  resolve_android_tools || return 1
  read_android_avds || return 1
  if [[ "$mode" == existing || "$mode" == unified ]]; then
    if [[ "$mode" == existing ]] && (( ${#ROWS} == 0 )); then
      log 'ℹ 尚无 Android AVD，请从虚拟设备菜单新建。'
      return 1
    fi
    for row in "${ROWS[@]}"; do
      avd="${row%%$'\t'*}"
      if ! identity="$(jobs_sim_android_avd_identity "$avd")"; then
        log "✖ 已有 AVD 配置无法验证：$avd；仍可选择其它实例或新建。"
        identity=""
      fi
      identities[$avd]="$identity"
    done
    if [[ "$mode" == unified ]]; then
      ROWS+=($'__refresh__:device\t刷新设备' $'__create__\t新建 Android 虚拟设备')
    fi
    select_row 'Android 虚拟设备：' 1 || return $?
    [[ "$REPLY" != __back__ ]] || return 10
    [[ "$mode" != unified || "$REPLY" != __refresh__:device ]] || return 20
    if [[ "$mode" == unified && "$REPLY" == __create__ ]]; then
      run_simulator_creator android
      return $?
    fi
    avd="$REPLY"
    ANDROID_RUN_AVD_IDENTITY="${identities[$avd]:-}"
    identity="$(jobs_sim_android_avd_identity "$avd")" || return 1
    [[ -n "$ANDROID_RUN_AVD_IDENTITY" && "$identity" == "$ANDROID_RUN_AVD_IDENTITY" ]] || { log '✖ 选择期间原 AVD 已被替换，未启动其它设备。'; return 1; }
  elif (( ${#ROWS} > 0 )); then
    ROWS+=($'__create__\t创建新的 Android 模拟器')
    select_row '选择 Android 模拟器：' 1 || return 1
    [[ "$REPLY" != __back__ ]] || return 1
    avd="$REPLY"
  else
    log 'ℹ 尚无 Android AVD，进入内置初始化流程。'
    avd=__create__
  fi
  if [[ "$avd" == __create__ ]]; then
    create_android_emulator || return $?
    avd="$REPLY"
  fi
  run_bounded 20 "$LOG_FILE.emulator-version" "$ANDROID_RUN_EMULATOR" -version || { log "⚠ emulator 不可用：$LOG_FILE.emulator-version"; return 1; }
  if [[ ! -x "$ANDROID_RUN_ADB" ]]; then
    if [[ "$mode" == unified ]]; then
      flutter_read_config_answer '缺少 platform-tools，按回车下载到当前 SDK；← 返回 Android 设备选择；输入其它内容或 Ctrl+C 取消：' || result=$?
      (( result == 0 )) || return "$result"
    else
      IFS= read -r "answer?$(jobs_prompt_render '缺少 platform-tools，按回车下载到当前 SDK，输入其它内容或按 Ctrl+C 取消：')" || return 1
    fi
    [[ -z "$answer" ]] || return 1
    install_android_packages platform-tools || return 1
    [[ -x "$ANDROID_RUN_ADB" ]] || { log '✖ platform-tools 安装后仍缺 adb。'; return 1; }
  fi
  run_bounded 10 "$LOG_FILE.adb-version" "$ANDROID_RUN_ADB" version || { log "⚠ adb 不可用：$LOG_FILE.adb-version"; return 1; }
  if android_serial_for_avd "$avd"; then
    wait_for_android_avd "$avd"
    return $?
  fi
  digest="$(printf '%s\0%s' "$ANDROID_RUN_EMULATOR" "$avd" | /usr/bin/shasum -a 256)"
  digest="${digest%% *}"
  avd_label="com.jobs.flutterrunner.avd.$digest"
  avd_session="$STATE_ROOT/android-$digest"
  [[ ! -L "$STATE_ROOT" && ! -L "$avd_session" ]] || die '模拟器会话目录不能是符号链接。'
  /bin/mkdir -p "$avd_session" || die '无法创建模拟器会话目录。'
  if /bin/launchctl print "gui/$UID/$avd_label" 2>/dev/null | /usr/bin/grep -Fq 'state = running'; then
    log 'ℹ 该 AVD 已由后台启动，继续等待设备就绪。'
    wait_for_android_avd "$avd"
    return $?
  fi
  /bin/launchctl bootout "gui/$UID/$avd_label" >/dev/null 2>&1
  json_helper emulator-plist "$avd_session" "$avd_label" "$ANDROID_RUN_EMULATOR" "$avd" >/dev/null || die '无法生成 Android 模拟器后台配置。'
  /bin/launchctl bootstrap "gui/$UID" "$avd_session/job.plist" >> "$LOG_FILE" 2>&1 || { log "⚠ AVD 启动失败，详情：$LOG_FILE"; return 1; }
  log "✔ 已请求后台启动 AVD：$avd"
  log "模拟器日志：$avd_session/emulator.log"
  wait_for_android_avd "$avd"
}

# 真机与桌面/Web分开展示；鸿蒙诊断仍可在当前流程准备环境。
choose_existing_device() {
  local result=0 table="" row="" group="${1:-physical}" heading='目前已有的真实移动端设备：'
  [[ "$group" != other ]] || heading='其他运行目标（桌面 / Web）：'
  while true; do
    refresh_devices 30 "$group"
    if [[ "$group" == physical ]] && (( ${+functions[jobs_flutter_harmony_discovery_rows]} )); then
      if table="$(jobs_flutter_harmony_discovery_rows "${ROWS[@]}")"; then
        for row in "${(@f)table}"; do
          [[ -n "$row" ]] || continue
          case "$row" in
            __harmony_hdc__:127.*|__harmony_hdc__:localhost*|__harmony_hdc__:%3A%3A1*) continue ;;
          esac
          ROWS+=("$row")
        done
      else
        log "⚠ 鸿蒙连接状态读取失败，可重新加载；详情：$LOG_FILE"
      fi
    fi
    (( ${#ROWS} > 0 )) || log 'ℹ 暂无当前项目可运行的目标，可重新加载设备列表。'
    ROWS+=($'refresh\t刷新设备')
    select_row "$heading" 1 || return $?
    case "$REPLY" in
      refresh) continue ;;
      __back__) return 10 ;;
      __harmony_usb__:*|__harmony_hdc__:*)
        DEVICE_ID=""
        prepare_harmony_run_target "$REPLY"
        return $?
        ;;
      *) DEVICE_ID="$REPLY"; return ;;
    esac
  done
}
# 从完整随包资源解析桌面创建器，不依赖其它扩展已安装或源码绝对路径。
simulator_creator_path() {
  local platform="$1" file="" candidate=""
  case "$platform" in
    ios) file=SetupCreateIOSSimulator.zsh ;;
    android) file=SetupCreateAndroidSimulator.zsh ;;
    harmony) file=SetupCreateHarmonySimulator.zsh/SetupCreateHarmonySimulator.zsh ;;
    *) return 2 ;;
  esac
  candidate="$(jobs_layout_file "$SCRIPT_DIR/$file")"
  [[ -f "$candidate" && ! -L "$candidate" ]] || { log "✖ 缺少随包模拟器创建器：$candidate；请更新完整菜单工具包。"; return 1; }
  REPLY="$candidate"
}
# 只承接创建器明确回传的目标，不将真机或其它模拟器误认为本轮新设备。
continue_created_device() {
  local platform="$1" identity="$2" project_platform="$1"
  if [[ "$platform" == harmony && "$PROJECT_SDK_PROFILE" == stable ]]; then
    # 正式版工程可以没有 ohos/，按已核验的创建回执到鸿蒙副本继续。
    [[ "$identity" == 127.0.0.1:<-> ]] || return 1
    prepare_harmony_run_target "__harmony_hdc__:$identity" || return $?
    RUN_CREATED_DEVICE=1
    return 0
  fi
  [[ "$platform" != harmony ]] || project_platform=ohos
  [[ -d "$PROJECT_PATH/$project_platform" ]] || {
    log "ℹ 新设备已保留，但当前工程没有 $project_platform 平台；返回设备分组。"
    return 10
  }
  log "▶ 新设备已创建，等待就绪后自动运行当前工程：$identity"
  case "$platform" in
    android)
      resolve_android_tools || return $?
      wait_for_android_avd "$identity" || return $?
      ;;
    ios|harmony) wait_for_simulator_recognition "$identity" || return $? ;;
    *) return 1 ;;
  esac
  [[ -n "$DEVICE_ID" ]] || return 1
  RUN_CREATED_DEVICE=1
}
# 同一终端复用桌面创建流程；只有本轮成功回执才能进入等待和运行。
run_simulator_creator() {
  local platform="$1" creator="" result=0 receipt="" row="" identity=""
  DEVICE_ID=""
  simulator_creator_path "$platform" || return $?
  creator="$REPLY"
  receipt="$(/usr/bin/mktemp "$LOG_FILE.created.XXXXXX")" || return 1
  log "▶ 复用桌面模拟器创建入口：$creator"
  if [[ "$platform" == ios ]]; then
    JOBS_FLUTTER_CREATE_AND_RUN=1 JOBS_FLUTTER_CREATED_DEVICE_FILE="$receipt" /bin/zsh "$creator" || result=$?
  else
    JOBS_FLUTTER_CREATE_AND_RUN=1 JOBS_FLUTTER_CREATED_DEVICE_FILE="$receipt" /bin/zsh "$creator" --create || result=$?
  fi
  if [[ -f "$receipt" && ! -L "$receipt" ]]; then
    row="$(< "$receipt")"
  fi
  /bin/rm -f -- "$receipt"
  case "$result" in
    0) ;;
    20) return 20 ;;
    130|129|143) return 130 ;;
    *) log "⚠ 模拟器创建流程未完成（退出码 $result）；保留已有设备，可返回或重新选择。"; return "$result" ;;
  esac
  if [[ -z "$row" ]]; then
    log 'ℹ 创建流程未回传可确认的运行目标（可能已取消）；保留设备，返回设备分组。'
    return 10
  fi
  identity="${row#*$'\t'}"
  if [[ "$row" != "$platform"$'\t'* || -z "$identity" || "$identity" == *[$'\t\r\n']* ]]; then
    log '✖ 创建器回执无效，未启动 Flutter；保留设备，请重新选择。'
    return 1
  fi
  continue_created_device "$platform" "$identity"
}
# 启动环境资源随 SimulatorCreators 整包运输，缺项不能绕过健康门禁。
load_simulator_start_environment() {
  local helper="$SCRIPT_DIR/SimulatorCreators/【MacOS】模拟器启动环境.zsh/【MacOS】模拟器启动环境.zsh"
  [[ -s "$helper" && ! -L "$helper" ]] || { log "✖ 缺少模拟器启动环境模块：$helper"; return 1; }
  source "$helper" || return $?
  (( ${+functions[jobs_flutter_prepare_simulator_environment]} && ${+functions[jobs_flutter_start_harmony_instance]} )) || return 1
}
# 鸿蒙列表只取官方现有实例；同名替换、路径变更与其它手机均不能成为本轮目标。
start_existing_harmony_emulator() {
  local output="$LOG_FILE.harmony-instances" key="" receipt="" identity="" result=0 mode="${1:-existing}"
  jobs_sim_query harmony-instances 60 "$JOBS_SIM_HARMONY_BIN" -list -details || return $?
  output="$LOG_FILE.simulator-harmony-instances"
  key="$(jobs_sim_instance_json rows "$output")" || return 1
  ROWS=("${(@f)key}")
  [[ -n "$key" ]] || ROWS=()
  if [[ "$mode" == unified ]]; then
    ROWS+=($'__refresh__:device\t刷新设备' $'__create__\t新建 Harmony 虚拟设备')
  else
    (( ${#ROWS} )) || { log 'ℹ 尚无已有鸿蒙模拟器，可从虚拟设备菜单新建。'; return 10; }
  fi
  select_row 'Harmony 虚拟设备：' 1 || return $?
  key="$REPLY"
  case "$key" in
    __back__) return 10 ;;
    __refresh__:device) [[ "$mode" == unified ]] && return 20; return 1 ;;
    __create__) [[ "$mode" == unified ]] || return 1; run_simulator_creator harmony; return $? ;;
    __harmony_instance__:*) ;;
    *) return 1 ;;
  esac
  receipt="$(/usr/bin/mktemp "$LOG_FILE.harmony-start.XXXXXX")" || return 1
  jobs_flutter_start_harmony_instance "$key" "$receipt" || result=$?
  if (( result == 0 )) && [[ -s "$receipt" && ! -L "$receipt" ]]; then identity="$(< "$receipt")"; fi
  /bin/rm -f -- "$receipt"
  (( result == 0 )) || return "$result"
  [[ "$identity" == 127.0.0.1:<-> && "$identity" != *[$'\t\r\n']* ]] || return 1
  # 启动就绪后才进入工程运行门禁；项目 SDK / 插件与启动工具链各自负责自己的检查。
  prepare_harmony_run_target "__harmony_hdc__:$identity" || return $?
  jobs_flutter_verify_harmony_instance "$key" "$DEVICE_ID"
}
# 平台选择先于环境准备；← 返回或取消时不安装、不查询或启动设备。
choose_virtual_device() {
  local result=0 platform="" loaded=0
  local -A prepared=()
  while true; do
    ROWS=($'ios\tiOS 虚拟设备' $'android\tAndroid 虚拟设备' $'harmony\tHarmony 虚拟设备')
    select_row '移动端虚拟设备系统：' 1 || return $?
    case "$REPLY" in __back__) return 10 ;; ios|android|harmony) platform="$REPLY" ;; *) return 1 ;; esac
    DEVICE_ID=""
    if (( ${+functions[jobs_run_use_optional]} )); then jobs_run_use_optional "$platform" || return $?; fi
    if (( ! loaded )); then load_simulator_start_environment || return $?; loaded=1; fi
    result=0
    if [[ "${prepared[$platform]:-0}" != 1 ]]; then
      jobs_flutter_prepare_simulator_environment "$platform" || result=$?
      (( result != 10 )) || continue
      (( result == 0 )) || return "$result"
      if (( ${+functions[jobs_flutter_preflight_overview]} )); then
        jobs_flutter_preflight_overview || return $?
      fi
      prepared[$platform]=1
    else
      log 'ℹ 复用本轮已复检的启动环境；返回操作不重放工具获取。'
    fi
    while true; do
      result=0
      case "$platform" in
        ios) select_ios_simulator unified || result=$? ;;
        android) start_android_emulator unified || result=$? ;;
        harmony) start_existing_harmony_emulator unified || result=$? ;;
      esac
      (( HARMONY_PREPARATION_FAILED == 0 )) || return "$result"
      (( result == 20 )) || break
    done
    (( result != 10 )) || continue
    return "$result"
  done
}

# 根层区分真机、虚拟设备与其它目标；不将操作行作为设备ID。
choose_device() {
  local result=0

  HARMONY_PREPARATION_FAILED=0
  RUN_CREATED_DEVICE=0
  while true; do
    ROWS=($'__existing__\t目前已有的真实移动端设备'
      $'__virtual__\t移动端虚拟设备'
      $'__other__\t其他运行目标（桌面 / Web）'
      $'refresh\t刷新设备')
    result=0
    select_row '选择 Flutter 运行设备：' || result=$?
    case "$result" in 0) ;; 1|130) exit 0 ;; *) return "$result" ;; esac
    result=0
    case "$REPLY" in
      __existing__|refresh) choose_existing_device || result=$? ;;
      __other__) choose_existing_device other || result=$? ;;
      __virtual__)
        choose_virtual_device || result=$?
        (( result == 0 || result == 10 || result == 130 )) || return "$result"
        ;;
      *) continue ;;
    esac
    (( result != 0 )) || return 0
    (( HARMONY_PREPARATION_FAILED == 0 )) || return "$result"
    (( result != 130 )) || exit 0
  done
}

# 构建前补齐目标引擎，失败只重试资源获取，不反复构建或启动App。
prepare_target_sdk_resources() {
  local platform="" result=0 output="$LOG_FILE.precache"
  platform="$(json_helper precache-platform "$LOG_FILE.devices.json" "$DEVICE_ID")" || return $?
  [[ -n "$platform" ]] || { log '➤ 自定义设备未声明可识别的Flutter平台，无法选择对应预缓存目标。'; return 0; }
  if [[ "$platform" == ohos ]]; then
    RUN_BOUNDED_STREAM=1 run_bounded 120 "$LOG_FILE.precache-help" "$FLUTTER_BIN" precache --help || return $?
    /usr/bin/grep -Fq -- --ohos "$LOG_FILE.precache-help" || { log '✖ 当前鸿蒙Flutter没有precache --ohos，无法可靠准备目标资源，请使用支持此命令的适配SDK。'; return 1; }
  fi
  show_sdk_download_context "$FLUTTER_BIN" "$platform 平台资源预缓存" || return $?
  log "▶ 准备Flutter $platform 平台SDK资源；失败自动重试，Ctrl+C结束。"
  RUN_BOUNDED_STREAM=1 JOBS_SDK_LOG_REPLACED=1 JOBS_FLUTTER_ROUTE_MODE=platform jobs_flutter_sdk_retry "Flutter $platform 平台资源" "$output" "${FLUTTER_BIN:A:h:h}" "" run_bounded 1800 "$output" "$FLUTTER_BIN" precache "--$platform"
}

session_live() {
  [[ ! -f "$SESSION_DIR/exitcode" ]] || return 1
  /bin/launchctl print "gui/$UID/$JOB_LABEL" 2>/dev/null | /usr/bin/grep -Eq '^[[:space:]]*pid = [1-9][0-9]*'
}

prepare_session() {
  local digest="" tick=0
  if [[ -n "$TARGET_PATH" ]]; then
    digest="$(printf '%s\0%s\0%s' "$PROJECT_PATH" "$DEVICE_ID" "$TARGET_PATH" | /usr/bin/shasum -a 256)"
  else
    digest="$(printf '%s\0%s' "$PROJECT_PATH" "$DEVICE_ID" | /usr/bin/shasum -a 256)"
  fi
  digest="${digest%% *}"
  JOB_LABEL="com.jobs.flutterrunner.$digest"
  SESSION_DIR="$STATE_ROOT/$digest"
  [[ ! -L "$STATE_ROOT" && ! -L "$SESSION_DIR" ]] || die '后台会话目录不能是符号链接。'
  /bin/mkdir -p "$SESSION_DIR" || die '无法创建后台会话目录。'
  if session_live; then
    log 'ℹ 当前项目 / 设备已经在运行，连接已有日志。'
    return
  fi
  START_LOCK="$SESSION_DIR/start.lock"
  [[ ! -L "$START_LOCK" ]] || die '任务锁不能是符号链接。'
  : >> "$START_LOCK"
  zmodload zsh/system || die '系统 zsh 缺少文件锁模块。'
  zsystem flock -t 0 -f LOCK_FD "$START_LOCK" || die '另一个终端正在启动该任务；稍后重新右键。'
  if session_live; then
    zsystem flock -u "$LOCK_FD"
    LOCK_FD=""
    return
  fi
  /bin/launchctl bootout "gui/$UID/$JOB_LABEL" >/dev/null 2>&1
  # 上一次运行保留为独立日志，重启不会擦掉失败现场。
  if [[ -e "$SESSION_DIR/run.log" ]]; then
    /bin/mv "$SESSION_DIR/run.log" "$SESSION_DIR/run.$(/bin/date '+%Y%m%d-%H%M%S').$$.log" || die '无法归档已有日志。'
  fi
  /bin/rm -f "$SESSION_DIR/exitcode" "$SESSION_DIR/control.fifo"
  /bin/cp "$SCRIPT_PATH" "$SESSION_DIR/RunFlutterProject.zsh" || die '无法保存独立后台脚本。'
  /bin/cp "$HELPER" "$SESSION_DIR/FlutterRunner.jxa" || die '无法保存后台解析脚本。'
  /usr/bin/mkfifo "$SESSION_DIR/control.fifo" || die '无法创建后台控制通道。'
  : > "$SESSION_DIR/run.log"
  JOBS_RUN_SDK_PROFILE="$PROJECT_SDK_PROFILE" json_helper plist "$SESSION_DIR" "$JOB_LABEL" "$SESSION_DIR/RunFlutterProject.zsh" "$PROJECT_PATH" "$FLUTTER_BIN" "$DEVICE_ID" "${TARGET_PATH:-}" >/dev/null || die '无法生成 launchd 会话配置。'
  /usr/bin/plutil -lint "$SESSION_DIR/job.plist" >> "$LOG_FILE" 2>&1 || die '后台任务配置无效。'
  /bin/launchctl bootstrap "gui/$UID" "$SESSION_DIR/job.plist" >> "$LOG_FILE" 2>&1 || die 'launchd 无法托管任务，请在当前桌面登录会话重新运行，详见操作日志。'
  for tick in 1 2 3 4 5 6 7 8 9 10; do
    session_live && break
    [[ ! -f "$SESSION_DIR/exitcode" ]] || break
    /bin/sleep 0.2
  done
  zsystem flock -u "$LOCK_FD"
  LOCK_FD=""
  if ! session_live && [[ ! -f "$SESSION_DIR/exitcode" ]]; then
    die "后台任务未成功启动，请检查会话日志：$SESSION_DIR/run.log"
  fi
  log '✔ 后台任务已提交；构建或启动结果请查看下方日志。'
}

send_control() {
  local mode="$1" message=""
  session_live || { log '⚠ 后台任务已结束。'; return 1; }
  message="$(json_helper command "$SESSION_DIR/run.log" "$mode" 2>> "$LOG_FILE")" || { log '⚠ Flutter 尚未提供 appId，稍后重试；构建期间可用 s 停止。'; return 1; }
  # 读写模式打开 FIFO 不会因任务恰好退出而永久等待读端。
  [[ -p "$SESSION_DIR/control.fifo" ]] || return 1
  ( exec 8<>"$SESSION_DIR/control.fifo"; print -r -- "$message" >&8 )
}

stop_session() {
  local tick=0
  send_control stop
  for tick in 1 2 3 4 5; do
    session_live || break
    /bin/sleep 1
  done
  if /bin/launchctl print "gui/$UID/$JOB_LABEL" >/dev/null 2>&1; then
    /bin/launchctl bootout "gui/$UID/$JOB_LABEL" >> "$LOG_FILE" 2>&1 || { log '✖ 无法停止 launchd 任务，请检查操作日志。'; return 1; }
  fi
  log '✔ 已停止该项目 / 设备的后台运行。'
}

watch_session() {
  local answer=""
  log ''
  log '━━━━━━━━━━ Flutter 构建与运行 ━━━━━━━━━━'
  log "完整原始日志：$SESSION_DIR/run.log"
  jobs_prompt_output log '控制：输入 r 热重载 / R 热重启 / s 停止运行 / e 停止本工程后台环境准备 / d 离开，再按回车。'
  log '关闭终端或 Ctrl+C 只离开；[警告] 不等于失败，以 [成功] / [错误] 为准。'
  log '──────────────────────────────────────'
  /usr/bin/osascript -l JavaScript "$HELPER" watch-log "$SESSION_DIR/run.log" "$SESSION_DIR/exitcode" &
  TAIL_PID=$!
  while true; do
    # 不输出悬挂的输入提示符，避免异步日志接在“运行控制 >”后面。
    IFS= read -r answer || return 0
    case "$answer" in
      r) send_control reload ;;
      R) send_control restart ;;
      e)
        if (( ${+functions[jobs_run_stop_optional]} )); then
          jobs_run_stop_optional || log '✖ 部分后台准备任务未停止，请查看任务日志。'
        fi
        ;;
      s) stop_session && return ;;
      d) log '后台任务继续运行；再次右键并选择同一设备可重看日志及停止。'; return ;;
      *)
        if session_live; then
          log 'ℹ 后台任务仍在运行。'
        else
          log "ℹ 后台任务已结束，退出码：$(/bin/cat "$SESSION_DIR/exitcode" 2>/dev/null || print unknown)"
          return
        fi
        ;;
    esac
  done
}

# 只把明确的Pod网络断流视为可重试，不掩盖版本、认证、校验或编译错误。
# 仅补回 trunk 错误点名的公共 CDN 对象；后续解算、源码及完整性校验仍由原 pod install 执行。
pods_restore_public_cdn() {
  [[ -f "$1" ]] && /usr/bin/grep -Fq "CDN: trunk URL couldn't be downloaded:" "$1" || return 1
  /usr/bin/ruby - "$1" "$2" "${commands[curl]:-/usr/bin/curl}" <<'RUBY'
require 'json'
require 'yaml'
require 'tempfile'
require 'digest'
require 'uri'
log, project, curl = ARGV
repo = File.join(ENV.fetch('CP_REPOS_DIR') { File.join(ENV.fetch('CP_HOME_DIR', File.expand_path('~/.cocoapods')), 'repos') }, 'trunk')
marker = File.join(repo, '.url')
exit 1 unless File.directory?(repo) && !File.symlink?(repo) && File.file?(marker) && !File.symlink?(marker)
exit 1 unless File.read(marker).strip.sub(%r{/$}, '') == 'https://cdn.cocoapods.org'
lines = File.readlines(log, encoding: 'UTF-8', invalid: :replace, undef: :replace)
exit 1 if lines.any? { |line| line.match?(/certificate (?:verify|problem)|checksum.*(?:fail|mismatch)|authorization failed|permission denied/i) }
objects = {}
lines.each do |line|
  match = line.match(%r{CDN: trunk URL couldn't be downloaded: (https://\S+) Response: (.+)}i)
  next unless match && match[2].match?(/timed? ?out|timeout|connect|resolve host|reset|network|HTTP.?2|transfer closed|\A(?:408|429|5\d\d)\b/i)
  next if match[2].match?(/certificate|forbidden|unauthorized|\A4\d\d\b/i) && !match[2].match?(/\A(?:408|429)\b/)
  url = match[1]
  rel = case url
        when %r{\Ahttps://cdn\.cocoapods\.org/(.+)\z} then $1
        when %r{\Ahttps://cdn\.jsdelivr\.net/cocoa/(Specs/.+)\z} then $1
        when %r{\Ahttps://cocoapods\.github\.io/cdn\.cocoapods\.org/(.+)\z} then $1
        end
  next unless rel && !rel.include?('..')
  spec = rel.match(%r{\ASpecs/([0-9a-f])/([0-9a-f])/([0-9a-f])/([A-Za-z0-9_+.-]+)/([A-Za-z0-9_+.-]+)/\4\.podspec\.json\z})
  if spec
    next unless Digest::MD5.hexdigest(spec[4]).start_with?(spec[1,3].join)
    urls = ["https://raw.githubusercontent.com/CocoaPods/Specs/master/#{rel}", "https://cdn.jsdelivr.net/cocoa/#{rel}", "https://api.github.com/repos/CocoaPods/Specs/contents/#{rel}?ref=master"]
  elsif rel.match?(/\A(?:all_pods(?:_versions_[0-9a-f]_[0-9a-f]_[0-9a-f])?\.txt|deprecated_podspecs\.txt|CocoaPods-version\.yml)\z/)
    urls = ["https://raw.githubusercontent.com/CocoaPods/cdn.cocoapods.org/gh-pages/#{rel}", "https://cocoapods.github.io/cdn.cocoapods.org/#{rel}"]
  else
    next
  end
  objects[rel] = [spec, urls - [url]]
end
exit 1 if objects.empty?
location = ENV.fetch('JOBS_DOWNLOAD_REGION', '')
if location.empty?
  require 'open3'
  data, status = Open3.capture2(curl, '-q', '-fsS', '--max-time', '3', '--max-filesize', '4096',
                                'https://www.cloudflare.com/cdn-cgi/trace', err: File::NULL)
  rows = data.lines.map(&:chomp).grep(/\Aloc=/)
  location = 'CN' if status.success? && rows == ['loc=CN']
end
restored = 0
objects.each do |rel, (spec, urls)|
  # 仅调换既有公共候选顺序，不给 GitHub 之外的第三方提供任何私有依赖地址。
  urls.sort_by! { |url| url.start_with?('https://cdn.jsdelivr.net/', 'https://cocoapods.github.io/') ? 0 : 1 } if location == 'CN'
  target = File.join(repo, rel)
  next if File.exist?(target) || File.symlink?(target)
  parent = repo
  File.dirname(rel).split('/').reject { |part| part == '.' }.each do |part|
    parent = File.join(parent, part)
    begin
      Dir.mkdir(parent, 0700)
    rescue Errno::EEXIST
    end
    abort '公共 Specs 缓存路径异常。' unless File.directory?(parent) && !File.symlink?(parent)
  end
  Tempfile.create('.jobs-pods-', parent) do |tmp|
    urls.each do |url|
      puts "公共 CocoaPods CDN 备用来源：#{url}"
      fetched = system(curl, '-qfsS', '--proto', '=https', '--connect-timeout', '4', '--max-time', '10', '--speed-limit', '32768', '--speed-time', '4', '--header', 'Accept: application/vnd.github.raw+json', '--max-filesize', '16777216', '--output', tmp.path, url)
      exit(128+$?.termsig) if $?.signaled?
      next unless fetched
      next unless File.size(tmp.path).between?(1,16*1024*1024)
      data = File.read(tmp.path, encoding: 'UTF-8')
      next unless data.valid_encoding? && !data.include?("\0") && !data.lstrip.start_with?('<')
      begin
        if spec
          doc = JSON.parse(data)
          next unless doc.is_a?(Hash) && doc['name'] == spec[4] && doc['version'].to_s == spec[5]
          lock_path = File.join(project, 'Podfile.lock')
          if File.file?(lock_path)
            lock = YAML.safe_load(File.read(lock_path)) || {}
            entries = Array(lock['PODS']).flat_map { |row| row.is_a?(Hash) ? row.keys : [row] }
            locked = entries.any? { |row| row.to_s.match?(/\A#{Regexp.escape(spec[4])}(?:\/[^\s]+)? \(#{Regexp.escape(spec[5])}\)\z/) }
            checksum = lock.fetch('SPEC CHECKSUMS', {})[spec[4]]
            next if locked && checksum && Digest::SHA1.hexdigest(data) != checksum
          end
        elsif rel == 'CocoaPods-version.yml'
          metadata = YAML.safe_load(data)
          next unless metadata.is_a?(Hash) && metadata['min'].to_s.match?(/\A\d+(?:\.\d+)+\z/) && metadata['prefix_lengths'].is_a?(Array)
        else
          line_shape = if rel.start_with?('all_pods_versions_')
                         %r{\A[^\s/<>]+(?:/[^\s/<>]+)+\z}
                       elsif rel == 'deprecated_podspecs.txt'
                         %r{\ASpecs/[0-9a-f]/[0-9a-f]/[0-9a-f]/[^/\s]+/[^/\s]+/[^/\s]+\.podspec\.json\z}
                       else
                         %r{\A[^\s/<>]+\z}
                       end
          next unless data.each_line.all? { |row| row.chomp.match?(line_shape) }
        end
      rescue JSON::ParserError, Psych::Exception, TypeError
        next
      end
      begin
        File.link(tmp.path, target)
        restored += 1
      rescue Errno::EEXIST
      end
      break
    end
  end
end
exit(restored.positive? ? 0 : 1)
RUBY
}
pods_transient_download_failure() {
  local output="$1"
  /usr/bin/grep -Eqi 'Error running pod install|Error installing|CocoaPods.*(error|failed)|(error|failed).*CocoaPods' "$output" || return 1
  /usr/bin/grep -Eqi 'authentication failed|could not read Username|repository not found|certificate verify failed|SSL certificate problem|checksum.*(fail|mismatch)|could not find compatible versions|deployment target|remote branch.*not found|HTTP[^[:cntrl:]]*(401|403|404)|requested URL returned error: (401|403|404)|No space left|Permission denied' "$output" && return 1
  /usr/bin/grep -Eqi 'curl (18|28|35|52|56)|RPC failed.*(transfer closed|stream|connection)|early EOF|unexpected disconnect while reading sideband|Could not resolve host|Failed to connect|Connection (reset|timed out)|Operation timed out' "$output"
}
# 仅本任务Git传输使用HTTP/1.1，保留已有进程配置，不修改全局代理或Git配置。
pods_prepare_retry_transport() {
  local count="${GIT_CONFIG_COUNT:-0}"
  [[ "$count" == <-> ]] && (( count <= 128 )) || return 1
  export "GIT_CONFIG_KEY_$count=http.version" "GIT_CONFIG_VALUE_$count=HTTP/1.1"
  export GIT_CONFIG_COUNT="$((count + 1))" GIT_TERMINAL_PROMPT=0
}
# 由 launchd 启动的独立入口；仅网络型依赖下载失败自动修复后重试原设备。
run_worker() {
  local session="$1" project="$2" flutter="$3" device="$4" target="${5:-}" result=0 child_pid="" attempt=0 pod="" output="" transport=0 repaired=0
  setopt NO_NOMATCH PIPE_FAIL
  umask 077
  [[ -d "$session" && ! -L "$session" ]] || return 64
  print -r -- "运行项目：${(V)project:t}"
  [[ -p "$session/control.fifo" && -x "$flutter" ]] || { print 64 > "$session/exitcode"; return 64; }
  SCRIPT_DIR="${session:A}"
  HELPER="$SCRIPT_DIR/FlutterRunner.jxa"
  [[ "$(json_helper validate "$project")" == true ]] || { print '项目身份已变化，停止运行。'; print 65 > "$session/exitcode"; return 65; }
  local -a target_args=()
  if [[ -n "$target" ]]; then
    [[ "$(json_helper run-project "$target")" == "$project" ]] || { print 'Dart 入口身份已变化，停止运行。'; print 65 > "$session/exitcode"; return 65; }
    target_args=(-t "$target")
  fi
  cd "$project" || { print 66 > "$session/exitcode"; return 66; }
  exec 9<>"$session/control.fifo"
  trap '[[ -z "$child_pid" ]] || jfs_route_stop_tree "$child_pid"; print 143 > "$session/exitcode"; exit 143' TERM INT
  print -r -- "Flutter 后台运行：$project / $device"
  # fd 9 只负责保持 FIFO 打开；Dart 的异步 stdin 必须另用只读描述符。
  # macOS 下直接继承 O_RDWR FIFO 会让 stdin.listen 收不到热重载 / 停止请求。
  while true; do
    attempt=$((attempt + 1))
    output="$session/flutter-attempt-$attempt.log"
    result=0
    ( setopt PIPE_FAIL; "$flutter" run --machine -d "$device" "${target_args[@]}" < "$session/control.fifo" 2>&1 | /usr/bin/tee "$output" ) &
    child_pid=$!
    wait "$child_pid" || result=$?
    child_pid=""
    (( result != 0 )) || break
    [[ -f "$project/ios/Podfile" && ! -L "$project/ios/Podfile" ]] || break
    (( result != 130 && result != 143 )) || break
    repaired=0
    pods_restore_public_cdn "$output" "$project/ios" || repaired=$?
    if (( repaired == 130 || repaired == 143 )); then result=$repaired; break; fi
    (( repaired == 0 )) || pods_transient_download_failure "$output" || break
    pod="${commands[pod]:-}"
    [[ -n "$pod" && -x "$pod" ]] || { print '✖ CocoaPods下载中断，且当前后台环境未找到pod命令。'; break; }
    if (( transport == 0 )); then
      pods_prepare_retry_transport || break
      transport=1
    fi
    print '⚠ CocoaPods源码下载发生网络断流；保留原依赖版本和锁，使用本任务HTTP/1.1重试获取，不清理Pods。'
    while true; do
      result=0
      output="$session/pod-recovery-$attempt.log"
      ( setopt PIPE_FAIL; cd -- "$project/ios" && "$pod" install --no-repo-update 2>&1 | /usr/bin/tee "$output" ) &
      child_pid=$!
      wait "$child_pid" || result=$?
      child_pid=""
      (( result != 0 )) || break
      (( result != 130 && result != 143 )) || break
      repaired=0
      pods_restore_public_cdn "$output" "$project/ios" || repaired=$?
      if (( repaired == 130 || repaired == 143 )); then result=$repaired; break; fi
      (( repaired != 0 )) || continue
      pods_transient_download_failure "$output" || break
      print '⚠ Pod网络仍未恢复，3秒后重试依赖获取；停止本轮后台任务可取消。'
      /bin/sleep 3
    done
    (( result == 0 )) || break
    printf '\033[1;32m%s\033[0m\n' '✓ CocoaPods依赖获取成功，重新运行原工程与原设备。' | jobs_prompt_filter
  done
  print -r -- "Flutter 已退出：$result"
  print -r -- "$result" > "$session/exitcode"
  return "$result"
}

# 由体检汇总页在用户确认后调用，只运行所选修复，不启动设备或拉取项目依赖。
repair_doctor_harmony() {
  local requested="$2" receipt="$3" group="" result=0 sdk_failed=0
  local -a groups=("${(@s:,:)requested}")
  (( ${#groups} > 0 )) || return 64
  for group in "${groups[@]}"; do
    [[ "$group" == (sdk|tools|platform) ]] || return 64
  done
  [[ "$receipt" == /* && ! -e "$receipt" && ! -L "$receipt" && -d "${receipt:h}" ]] || return 64
  initialize_runtime
  read_project --project "$1"
  [[ -z "$TARGET_PATH" ]] || return 64
  cd -- "$PROJECT_PATH" || return 1
  LOG_FILE="$(/usr/bin/mktemp "${TMPDIR:-/tmp/}JobsHarmonyDoctor.XXXXXX")" || return 1
  log "鸿蒙体检修复日志：$LOG_FILE"
  trap 'leave_terminal' EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  local package="$SCRIPT_DIR/【MacOS】Flutter运行前体检.zsh/【MacOS】鸿蒙运行环境准备.zsh"
  source "$package/【MacOS】鸿蒙运行环境准备.zsh" || return $?
  if (( ${groups[(Ie)sdk]} || ${groups[(Ie)platform]} )); then
    jobs_hpr_backup_project || return $?
  else
    JOBS_HARMONY_PREPARE_RUN="${LOG_FILE}.tools"
    /bin/mkdir -m 700 "$JOBS_HARMONY_PREPARE_RUN" || return 1
  fi
  FLUTTER_BIN="$PROJECT_PATH/.fvm/flutter_sdk/bin/flutter"
  local -a environment_keys=()
  if (( ${groups[(Ie)tools]} )); then
    jobs_hpr_prepare_tools || result=$?
    case "$result" in 129|130|143) return "$result" ;; esac
    (( result == 0 )) || log "✖ 鸿蒙工具修复失败（$result）。"
    if [[ -s "$JOBS_HARMONY_PREPARE_RUN/toolchain-root" &&
          "$(<"$JOBS_HARMONY_PREPARE_RUN/toolchain-root")" == "${TOOL_HOME:-}" ]]; then
      environment_keys=(DEVECO_STUDIO_HOME TOOL_HOME DEVECO_SDK_HOME OHOS_SDK_HOME JAVA_HOME PATH)
    fi
  fi
  # 复检子进程只继承工具路径；确认过的选择即使后续 SDK 修复失败也可复用。
  /usr/bin/perl -MJSON::PP -MEncode=decode_utf8 -MFcntl=:DEFAULT -e '
    my $file = shift; my %env = map { $_ => decode_utf8($ENV{$_}) } grep { defined $ENV{$_} } @ARGV;
    sysopen(my $out, $file, O_WRONLY|O_CREAT|O_EXCL, 0600) or die $!;
    print {$out} encode_json(\%env) or die $!; close($out) or die $!;
  ' "$receipt" "${environment_keys[@]}" || return 1
  if (( ${groups[(Ie)sdk]} )); then
    # 此类已确认绑定或能力异常，重新走带工程约束校验的正式版本选择事务。
    JOBS_HARMONY_PREPARE_FORCE_PRIVATE=1 jobs_hpr_prepare_sdk || sdk_failed=$?
    if (( sdk_failed )); then
      log "✖ 鸿蒙 SDK 绑定修复失败（$sdk_failed）。"
      return "$sdk_failed"
    fi
  fi
  if (( ${groups[(Ie)platform]} )); then
    [[ -x "$FLUTTER_BIN" ]] || { log '✖ 项目鸿蒙 Flutter SDK 不可用，未生成平台。'; return 1; }
    jobs_hpr_prepare_platform || return $?
    [[ -f "$PROJECT_PATH/ohos/hvigorfile.ts" || -f "$PROJECT_PATH/ohos/hvigorfile.js" ]] || {
      log '✖ ohos/ 缺少 Hvigor 工程文件，已保留现有目录，请按本工程配置补齐。'
      return 1
    }
  fi
  return "$result"
}

main() {
  if [[ "${1:-}" == --repair-public-pod-cdn ]]; then
    (( $# == 3 )) || return 64
    pods_restore_public_cdn "$2" "$3"
    return $?
  fi
  if [[ "${1:-}" == --doctor-repair-harmony ]]; then
    (( $# == 4 )) || return 64
    repair_doctor_harmony "$2" "$3" "$4"
    return $?
  fi
  if [[ "${1:-}" == --worker ]]; then
    (( $# == 5 || $# == 6 )) || return 64
    run_worker "$2" "$3" "$4" "$5" "${6:-}"
    return $?
  fi
  initialize_runtime
  if (( $# == 0 )); then
    show_script_intro_and_wait
    read_project
    show_run_project
  else
    read_project "$@"
    show_script_intro_and_wait
  fi
  LOG_FILE="$(/usr/bin/mktemp "${TMPDIR:-/tmp/}JobsFlutterRunner.XXXXXX")" || exit 1
  print -r -- "运行项目：${(V)PROJECT_PATH:t}" >> "$LOG_FILE"
  log "操作日志：$LOG_FILE"
  trap 'leave_terminal' EXIT
  trap 'exit 0' HUP INT TERM
  cd "$PROJECT_PATH" || die '不能进入项目目录。'
  log "项目：$PROJECT_PATH"
  [[ -z "$TARGET_PATH" ]] || log "Demo 入口：$TARGET_PATH"
  select_project_sdk_profile stable || return $?
  find_flutter || return $?
  load_run_preflight || return $?
  jobs_run_prepare_project_dependencies || return $?
  jobs_flutter_preflight_overview || return $?
  choose_device || return $?
  require_selected_device_environment || return $?
  prepare_target_sdk_resources || return $?
  prepare_session
  watch_session
}
main "$@"
