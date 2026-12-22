#!/bin/zsh
# 脚本自述：
# - 脚本名称：ManageFlutterVersion.zsh。
# - 核心用途：只对指定 Flutter 项目，通过 fzf 选择历史或最新版本，再由 FVM 安装 / 切换。
# - 影响范围：经确认后准备缺失工具、FVM 缓存、目标 .fvmrc / .fvm 及 FVM 管理的 IDE / 忽略配置。
# - 运行提示：先阅读自述并回车；依赖安装另行确认，版本清单按回车选择，最终安装或切换按空格确认。← 逐层返回自述，Esc 或 Ctrl+C 取消。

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
# 只在原调用方允许重试的单次获取内重新探测。
jobs_brew_retry_route() {
  JOBS_BREW_RETRY_ROUND="${attempt:-1}" jobs_brew_via_route "$@"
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
    # Apple 终端支持 ANSI 文字颜色，跳过可能失答并吞掉按键的调色板查询。
    [ "${TERM_PROGRAM:-}" = Apple_Terminal ] && return 0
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
# JOBS_INPUT_CHOICE_STYLE_BEGIN
# 只展示提示选项；不读取答案、不改变默认值、返回码或业务环境。
# URL仅供显示；纯文本日志传color=0。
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
# URL仅供显示；纯文本日志传color=0。
jobs_url_stream() {
  local url_color=0
  if [ -t 1 ] && jobs_prompt_color_ready; then url_color=1; fi
  jobs_url_format "$url_color" "${1:-1}"
}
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
    print -u2 -r -- "$visible"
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

typeset FM_PROJECT=""
typeset SCRIPT_DIR=""
typeset SCRIPT_PATH=""
typeset SCRIPT_BASENAME="ManageFlutterVersion"
typeset LOG_FILE=""
typeset FM_RUN_DIR=""
typeset FM_BREW=""
typeset FM_BREW_PREFIX=""
typeset FM_FVM=""
typeset FM_FZF=""
typeset FM_GIT=""
typeset FM_CURL=""
typeset FM_CONTEXT_URL=""
typeset FM_CACHE_PATH=""
typeset FM_ORIGINAL_CONFIG=""
typeset FM_ORIGINAL_CONFIG_DIGEST=""
typeset FM_CURRENT="未配置"
typeset FM_SELECTED=""
typeset FM_SELECTED_ROW=""
typeset FM_CHANNEL="stable"
typeset FM_ONLINE=0
typeset FM_MUTATION_STARTED=0
typeset FM_LINK_BEFORE=""
typeset FM_RETURN_FROM_HARMONY=0
typeset FM_NATIVE_CACHE_ROOT=""
typeset FM_RELEASE_SOURCE=""
typeset FM_STORAGE_BASE=""

# 只负责展示配色；日志始终使用纯文本。
fm_intro_line() {
    local role="$1" message="$2"
    if [[ -t 1 && -n "${TERM:-}" && "${TERM:-}" != dumb && -z "${NO_COLOR+x}" &&
        "${PLAIN_OUTPUT:-0}" != 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]]; then
        if [[ "$role" == title ]]; then
            printf '\033[1;32m%s\033[0m\n' "$message"
        else
            printf '\033[0;32m%s\033[0m\n' "$message"
        fi
    else
        print -r -- "$message"
    fi
}
# 使用系统 JavaScript for Automation 解析 JSON 和有限的常见 pubspec 写法，不增加 Python / jq 依赖。
fm_data() {
    /usr/bin/osascript -l JavaScript - "$@" <<'JXA'
ObjC.import('Foundation');
function run(args) {
    function read(path) {
        var data = $.NSString.stringWithContentsOfFileEncodingError(path, $.NSUTF8StringEncoding, null);
        if (!data) throw Error('无法读取文件：' + path);
        return ObjC.unwrap(data);
    }
    function json(path) { return JSON.parse(read(path)); }
    function clean(value) {
        if (typeof value !== 'string' || /[\x00-\x1f\x7f]/.test(value)) throw Error('字段包含控制字符或类型错误');
        return value;
    }
    function version(value) { return typeof value === 'string' && /^v?\d+\.\d+\.\d+(?:-[0-9A-Za-z]+(?:[.-][0-9A-Za-z]+)*)?(?:\+[0-9A-Za-z]+(?:[.-][0-9A-Za-z]+)*)?$/.test(value); }
    function managedHarmony(config) {
        var home = ObjC.unwrap($.NSProcessInfo.processInfo.environment.objectForKey('HOME'));
        return /^custom_jobs_ohos_[0-9a-f]{40}$/.test(config.flutter || '') &&
            config.flutterUrl === 'https://gitcode.com/CPF-Flutter/flutter_flutter.git' &&
            config.cachePath === home + '/Library/Caches/JobsFlutter/fvm/harmony';
    }
    function scalar(value) {
        value = value.trim();
        if (/^'[^']*'$/.test(value) || /^"[^"\\]*"$/.test(value)) return value.slice(1, -1);
        return value;
    }
    function uncomment(line) {
        var quote = '', result = '';
        for (var i = 0; i < line.length; i++) {
            var c = line[i];
            if (quote) {
                result += c;
                if (c === '\\' && quote === '"') { result += line[++i] || ''; continue; }
                if (c === quote) {
                    if (quote === "'" && line[i + 1] === "'") { result += line[++i]; continue; }
                    quote = '';
                }
            } else if (c === '#' && (i === 0 || /\s/.test(line[i - 1]))) break;
            else { result += c; if (c === "'" || c === '"') quote = c; }
        }
        return result.replace(/\s+$/, '');
    }
    function flow(text) {
        var pos = 0;
        function space() { while (/\s/.test(text[pos] || '') && pos < text.length) pos++; }
        function token() {
            space(); var start = pos, quote = text[pos];
            if (quote === '"' || quote === "'") {
                pos++; while (pos < text.length && text[pos] !== quote) { if (text[pos] === '\\') throw Error('不支持转义 flow scalar'); pos++; }
                if (text[pos++] !== quote) throw Error('引号未闭合');
                return text.slice(start + 1, pos - 1);
            }
            while (pos < text.length && !/[,:{}\[\]]/.test(text[pos])) pos++;
            var result = text.slice(start, pos).trim();
            if (!result || /[&*!|>]/.test(result)) throw Error('不支持该 YAML flow 写法');
            return result;
        }
        function map() {
            space(); if (text[pos++] !== '{') throw Error('要求 flow map');
            var result = Object.create(null); space();
            while (text[pos] !== '}') {
                var key = token(); space(); if (text[pos++] !== ':') throw Error('缺少冒号'); space();
                if (Object.prototype.hasOwnProperty.call(result, key)) throw Error('重复 YAML key：' + key);
                result[key] = text[pos] === '{' ? map() : token(); space();
                if (text[pos] === ',') { pos++; space(); } else if (text[pos] !== '}') throw Error('flow map 格式无效');
            }
            pos++; return result;
        }
        var result = map(); space(); if (pos !== text.length) throw Error('flow map 末尾有额外内容');
        return result;
    }
    if (args[0] === 'directory-kind') {
        var url = $.NSURL.fileURLWithPath(args[1]);
        var properties = ObjC.deepUnwrap(url.resourceValuesForKeysError($([$.NSURLIsDirectoryKey, $.NSURLIsPackageKey, $.NSURLIsAliasFileKey, $.NSURLIsSymbolicLinkKey]), null));
        if (!properties || properties.NSURLIsDirectoryKey !== true || properties.NSURLIsPackageKey !== false ||
            properties.NSURLIsAliasFileKey !== false || properties.NSURLIsSymbolicLinkKey !== false) throw Error('目标不是普通目录，或是 package / Alias / 符号链接');
        return 'directory';
    }
    if (args[0] === 'pubspec') {
        var lines = read(args[1]).replace(/^\uFEFF/, '').split(/\r?\n/), start = -1, end = lines.length, count = 0, rootValue = '';
        lines = lines.map(uncomment);
        lines.forEach(function (line, i) {
            if (/^[ \t]*\t/.test(line)) throw Error('pubspec 缩进含 Tab，无法安全识别');
            if (/^\s*(?:---|\.\.\.)(?:\s|$)/.test(line)) throw Error('不支持 YAML 文档分隔标记');
            var match = /^(?:dependencies|"dependencies"|'dependencies')\s*:(?:\s+(.*)|\s*)$/.exec(line);
            if (match) { count++; start = i; rootValue = match[1] || ''; }
        });
        if (count !== 1) throw Error('必须有唯一根级 dependencies');
        if (rootValue) {
            var dependency = flow(rootValue).flutter;
            if (!dependency || typeof dependency !== 'object' || dependency.sdk !== 'flutter') throw Error('dependencies.flutter.sdk 不是 flutter');
            return 'flutter';
        }
        for (var i = start + 1; i < lines.length; i++) if (lines[i] && !/^ /.test(lines[i])) { end = i; break; }
        var depIndent = null, flutterStart = -1, flutterCount = 0, flutterValue = '';
        for (var i = start + 1; i < end; i++) {
            if (!lines[i]) continue;
            var match = /^( +)([^:]+):(?:\s+(.*)|\s*)$/.exec(lines[i]);
            if (!match) throw Error('无法安全识别 dependencies block');
            if (depIndent === null) depIndent = match[1].length;
            if (match[1].length === depIndent && scalar(match[2]) === 'flutter') {
                flutterStart = i; flutterCount++; flutterValue = match[3] || '';
            }
        }
        if (flutterCount !== 1) throw Error('缺少唯一直接依赖 flutter');
        if (flutterValue) {
            if (flow(flutterValue).sdk !== 'flutter') throw Error('flutter.sdk 不是 flutter');
            return 'flutter';
        }
        var sdkIndent = null, sdkValue = null;
        for (var i = flutterStart + 1; i < end; i++) {
            if (!lines[i]) continue;
            var indent = /^ */.exec(lines[i])[0].length;
            if (indent <= depIndent) break;
            var match = /^( +)([^:]+):\s*(.*)$/.exec(lines[i]);
            if (!match) throw Error('无法安全识别 flutter dependency');
            if (sdkIndent === null) sdkIndent = indent;
            if (indent === sdkIndent && scalar(match[2]) === 'sdk') {
                if (sdkValue !== null) throw Error('重复 sdk key');
                sdkValue = scalar(match[3]);
            }
        }
        if (sdkValue !== 'flutter') throw Error('dependencies.flutter.sdk 不是 flutter');
        return 'flutter';
    }
    if (args[0] === 'current' || args[0] === 'source-kind') {
        var config = json(args[1]);
        if (!config || Array.isArray(config) || typeof config !== 'object') throw Error('FVM 配置不是对象');
        if (config.flutterUrl && config.flutterUrl !== 'https://github.com/flutter/flutter.git' && !managedHarmony(config)) throw Error('自定义 flutterUrl 与官方版本列表不兼容；只支持本菜单管理的 CPF 鸿蒙配置切回官方');
        if (config.cachePath && (!clean(config.cachePath).startsWith('/'))) throw Error('cachePath 必须是绝对路径');
        if (args[0] === 'source-kind') return managedHarmony(config) ? 'managed-harmony' : 'native';
        return clean(config.flutter || config.flutterSdkVersion || '未配置');
    }
    if (args[0] === 'native-inspection') {
        var inspection = json(args[1]);
        if (!inspection || Array.isArray(inspection) || typeof inspection !== 'object' || !managedHarmony(inspection)) throw Error('不是可转换的受管 CPF 鸿蒙配置');
        inspection.flutterUrl = 'https://github.com/flutter/flutter.git';
        delete inspection.cachePath; delete inspection.flutter; delete inspection.flutterSdkVersion;
        return JSON.stringify(inspection, null, 2);
    }
    if (args[0] === 'native-merge') {
        var native = json(args[1]), root = clean(args[3]);
        if (!native || Array.isArray(native) || typeof native !== 'object' || !managedHarmony(native) || !version(args[2]) || !root.startsWith('/')) throw Error('受管鸿蒙到官方的配置转换无效');
        native.flutter = args[2]; delete native.flutterSdkVersion;
        native.flutterUrl = 'https://github.com/flutter/flutter.git'; native.cachePath = root;
        native.updateMelosSettings = false;
        return JSON.stringify(native, null, 2);
    }
    if (args[0] === 'context') {
        var context = json(args[1]).context;
        if (!context) throw Error('缺少 FVM context');
        var url = clean(context.flutterUrl), path = clean(context.versionsCachePath);
        if (url !== 'https://github.com/flutter/flutter.git') throw Error('有效 flutterUrl 是自定义仓库，与官方版本列表不兼容：' + url.replace(/\/\/[^/]*@/, '//[redacted]@').split(/[?#]/)[0]);
        if (!path.startsWith('/')) throw Error('FVM 缓存不是绝对路径');
        return url + '\t' + path;
    }
    if (args[0] === 'render') {
        var cached = json(args[2]);
        if (!cached || !Array.isArray(cached.versions)) throw Error('缓存 API 缺少 versions 数组');
        var cache = Object.create(null);
        cached.versions.forEach(function (entry) {
            if (!version(entry.name) || entry.isSetup !== true) return;
            var directory = clean(entry.directory);
            if (!directory.startsWith('/')) throw Error('缓存目录不是绝对路径');
            if ($.NSFileManager.defaultManager.isExecutableFileAtPath(directory + '/bin/flutter') &&
                $.NSFileManager.defaultManager.isExecutableFileAtPath(directory + '/bin/cache/dart-sdk/bin/dart')) cache[entry.name] = true;
        });
        var current = args[3], channel = args[4], arch = args[5], online = args[1] !== '-', rows = [], seen = Object.create(null);
        if (online) {
            var releases = json(args[1]);
            if (!releases || !Array.isArray(releases.releases) || !releases.current_release || !/^[a-f0-9]{40}$/.test(releases.current_release.stable || '')) throw Error('官方版本清单结构无效');
            var stableSeen = false;
            releases.releases.forEach(function (entry) {
                if (!version(entry.version) || !/^(stable|beta|dev)$/.test(entry.channel) || !/^\d{4}-\d\d-\d\dT/.test(entry.release_date || '') || !/^[a-f0-9]{40}$/.test(entry.hash || '')) return;
                if (entry.hash === releases.current_release.stable && entry.channel === 'stable') stableSeen = true;
                if (channel !== 'all' && channel !== entry.channel) return;
                var entryArch = entry.dart_sdk_arch || 'x64';
                if (entryArch !== arch) return;
                var key = entry.version + ':' + entry.channel;
                if (seen[key] && (entryArch !== arch || seen[key].arch === arch)) return;
                var row = { name:entry.version, date:entry.release_date.slice(0, 10), channel:entry.channel, arch:entryArch, latest:entry.hash === releases.current_release.stable && entry.channel === 'stable' };
                seen[key] = row;
            });
            if (!stableSeen) throw Error('清单缺少 current_release 对应 stable，不能确认最新版本');
            Object.keys(seen).forEach(function (key) { rows.push(seen[key]); });
        } else {
            Object.keys(cache).forEach(function (name) { rows.push({name:name, date:'未知日期', channel:'本机缓存', arch:'待SDK核验', latest:false}); });
        }
        rows.sort(function (a,b) { return b.date.localeCompare(a.date) || b.name.localeCompare(a.name, undefined, {numeric:true}); });
        return rows.map(function (row) {
            var flags = []; if (cache[row.name]) flags.push('已缓存'); if (row.name === current) flags.push('当前'); if (row.latest) flags.push('最新 stable');
            if (!online) flags.push('缓存清单/最新未知');
            return [row.name, row.date, row.channel, row.arch, flags.join(' · ') || '未缓存'].join('\t');
        }).join('\n');
    }
    if (args[0] === 'normalize-fvm-releases') {
        // FVM 自带接口能走通网络时，把它返回的清单补成官方清单结构，供后续统一渲染。
        var payload = json(args[1]);
        if (!payload || !Array.isArray(payload.versions)) throw Error('FVM releases 缺少 versions 数组');
        var releases = [], activeStable = '', latestStableDate = '';
        payload.versions.forEach(function (entry) {
            if (!version(entry.version) || !/^(stable|beta|dev)$/.test(entry.channel)) return;
            if (!/^\d{4}-\d\d-\d\dT/.test(entry.release_date || '') || !/^[a-f0-9]{40}$/.test(entry.hash || '')) return;
            var arch = entry.dart_sdk_arch === 'arm64' ? 'arm64' : 'x64';
            if (entry.channel === 'stable') {
                if (entry.active_channel === true) activeStable = entry.hash;
                if (entry.release_date > latestStableDate) latestStableDate = entry.release_date;
            }
            releases.push({ version:entry.version, channel:entry.channel, release_date:entry.release_date, hash:entry.hash, dart_sdk_arch:arch });
        });
        if (!activeStable) {
            // 缺少 active 标记时退回按日期取最晚的 stable，仍不猜测版本内容。
            releases.forEach(function (row) { if (row.channel === 'stable' && row.release_date === latestStableDate) activeStable = row.hash; });
        }
        if (!activeStable) throw Error('FVM releases 未提供可确认的最新 stable');
        return JSON.stringify({ releases:releases, current_release:{ stable:activeStable } });
    }
    if (args[0] === 'merge') {
        var object = args[1] === '-' ? {} : json(args[1]);
        if (!object || Array.isArray(object) || typeof object !== 'object' || !version(args[2])) throw Error('不能合并无效配置');
        object.flutter = args[2]; delete object.flutterSdkVersion;
        object.updateMelosSettings = false;
        return JSON.stringify(object, null, 2);
    }
    if (args[0] === 'preserve') {
        var planned = json(args[1]), produced = json(args[2]), restored = false;
        if (!planned || Array.isArray(planned) || typeof planned !== 'object' ||
            !produced || Array.isArray(produced) || typeof produced !== 'object' || !version(planned.flutter) || !version(produced.flutter)) throw Error('FVM 结果配置缺少真实精确 flutter 版本');
        if (produced.flutter !== planned.flutter) throw Error('FVM 真实版本与确认配置不匹配，不补写原字段');
        Object.keys(planned).forEach(function (key) {
            if (!Object.prototype.hasOwnProperty.call(produced, key)) {
                Object.defineProperty(produced, key, { value:planned[key], enumerable:true, writable:true, configurable:true });
                restored = true;
            }
        });
        return restored ? JSON.stringify(produced, null, 2) : '';
    }
    if (args[0] === 'machine') {
        var machine = json(args[1]);
        if (!version(machine.frameworkVersion)) throw Error('Flutter 版本输出无效');
        return machine.frameworkVersion;
    }
    if (args[0] === 'release-tag') {
        var tag = json(args[1]).tag_name;
        if (!/^\d+\.\d+\.\d+$/.test(tag || '')) throw Error('Homebrew 最新稳定 tag 无效');
        return tag;
    }
    if (args[0] === 'cached-directory') {
        var entries = json(args[1]).versions;
        if (!Array.isArray(entries)) throw Error('缓存缺少 versions');
        var entry = entries.filter(function (entry) { return entry.name === args[2] && entry.isSetup === true; })[0];
        if (!entry) throw Error('选择的缓存不完整');
        return clean(entry.directory);
    }
    if (args[0] === 'redact') return clean(args[1]).replace(/\/\/[^/]*@/, '//[redacted]@').split(/[?#]/)[0];
    throw Error('未知数据操作');
}
JXA
}
# 只读检查精确目标，拒绝把父目录、注释、纯 Dart 或 flutter_test 当成 Flutter 项目。
fm_validate_invocation() {
    local original="" size=""
    [[ "$#" == 2 && "$1" == --project && -n "$2" && -d "$2" ]] || {
        print -u2 -r -- '✖ 用法：/bin/zsh ManageFlutterVersion.zsh --project <Flutter项目目录>'
        exit 1
    }
    original="$2"
    while [[ "$original" == */ && "$original" != / ]]; do original="${original%/}"; done
    [[ -n "$original" && "$original" != / && ! -L "$original" ]] || { print -u2 -r -- '✖ 目标必须是普通文件夹，不能是符号链接或文件系统根目录。'; exit 1; }
    fm_data directory-kind "$original" >/dev/null || { print -u2 -r -- '✖ 目标不是可确认的普通文件夹；请避开 package / Alias / 符号链接。'; exit 1; }
    case "${original:e:l}" in app|appex|framework|bundle|xcodeproj|xcworkspace|playground|photoslibrary|workflow) print -u2 -r -- '✖ 不处理应用或工程 package，请选择包含 pubspec.yaml 的普通项目文件夹。'; exit 1 ;; esac
    FM_PROJECT="${original:A}"
    [[ -f "$FM_PROJECT/pubspec.yaml" && ! -L "$FM_PROJECT/pubspec.yaml" ]] || {
        print -u2 -r -- '✖ 目标同层缺少普通 pubspec.yaml，不搜索父目录或子目录。'
        exit 1
    }
    size="$(/usr/bin/stat -f %z "$FM_PROJECT/pubspec.yaml" 2>/dev/null)"
    [[ "$size" == <-> && "$size" -le 1048576 ]] || { print -u2 -r -- '✖ pubspec.yaml 超过 1 MiB 或无法读取，已停止。'; exit 1; }
    fm_data pubspec "$FM_PROJECT/pubspec.yaml" >/dev/null || {
        print -u2 -r -- '✖ 无法确认 dependencies.flutter.sdk: flutter；未安装工具或改动项目。YAML 锚点 / 多行 flow 等复杂写法请先人工确认并改成普通 block。'
        exit 1
    }
}
# 独立菜单可单独分发。只有配置面板串接时才需要向同一会话报告等待。
fm_await_input() {
    if [[ "${JOBS_FLUTTER_VERSION_CHAINED:-0}" == 1 && -n "${JOBS_FLUTTER_SETUP_EVENTS:-}" ]]; then
        if (( ! ${+functions[pe_await_input]} )); then
            source "$(jobs_layout_file "$(jobs_layout_directory "${(%):-%x}")/ProjectEnvironment.zsh")" || return $?
        fi
        pe_await_input "$@"
    else
        "$@"
    fi
}
# 第一屏先解释用途；精确项目只读校验之后等待回车，再准备运行环境。
show_script_intro_and_wait() {
    local context_title="${JOBS_CONTEXT_MENU_TITLE:-${${(%):-%x}:t}｜Flutter SDK 安装 / 切换（FVM）}"
    unset JOBS_CONTEXT_MENU_TITLE
    fm_intro_line title "$context_title"
    fm_intro_line body '1、仅处理指定目录自身的 Flutter 项目，通过 fzf 单选历史版本 / 当前最新 stable。'
    fm_intro_line body '2、先体检 Git / curl / CLT、Homebrew、fzf、FVM 及实际运行依赖；健康工具复用，缺失或损坏的必要选择器在本流程补齐并复检。'
    fm_intro_line body '3、最终确认后可能修改目标 .fvmrc、.fvm、.gitignore、VSCode 配置及 FVM 缓存；跳过 pub get，不修改全局 SDK / Shell 配置 / 网络代理。'
    fm_intro_line body '4、版本清单按出口地区选路，不可达时尝试备用清单、FVM 内置接口。SDK 制品单独测速。'
    fm_intro_line body '5、日志和配置快照保留在系统临时目录 JobsFlutterVersionMgr.*；Ctrl+C 取消，fzf 按 Esc 退出。'
    fm_intro_line body '版本清单按回车选择，最终安装或切换按空格确认。← 逐层返回自述，Esc 或 Ctrl+C 取消。'
    fm_validate_invocation "$@"
    fm_intro_line body "目标目录：$FM_PROJECT"
    [[ -t 0 && -t 1 ]] || { print -u2 -r -- '✖ 需要可交互 Terminal；没有 TTY，已停止。'; exit 1; }
    local jobs_intro_answer=""
    while true; do
        IFS= fm_await_input read -r "jobs_intro_answer?$(jobs_prompt_render '按回车继续，Ctrl+C 取消：')" || exit 130
        [[ -z "$jobs_intro_answer" ]] && break
    done
}
# 确认后才建立私有日志，所有 PATH 变化仅限本进程和子进程。
fm_initialize_runtime() {
    setopt NO_NOMATCH
    umask 077
    SCRIPT_PATH="${(%):-%x}"
    SCRIPT_PATH="${SCRIPT_PATH:A}"
    SCRIPT_DIR="$(jobs_layout_directory "$SCRIPT_PATH")"
    FM_RUN_DIR="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/JobsFlutterVersionMgr.XXXXXX")" || exit 1
    LOG_FILE="$FM_RUN_DIR/${SCRIPT_BASENAME}.log"
    : > "$LOG_FILE" || exit 1
    export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 HOMEBREW_NO_ANALYTICS=1
    export DART_SUPPRESS_ANALYTICS=true FLUTTER_SUPPRESS_ANALYTICS=true
    jobs_flutter_style_sdk_notes
    trap 'fm_handle_signal INT 130' INT
    trap 'fm_handle_signal TERM 143' TERM
    cd -P -- "$FM_PROJECT" || fm_stop '无法进入目标目录'
    fm_log "ℹ 目标：$FM_PROJECT"
    fm_log "ℹ 日志：$LOG_FILE"
}
# SDK 公共模块先脱敏并落盘。只装饰两种完整的状态通知，下载命令的进度保留原通道。
jobs_flutter_style_sdk_notes() {
    [[ -t 2 ]] && jobs_prompt_color_ready || return 0
    (( ! ${+functions[jobs_flutter_plain_route_note]} )) || return 0
    functions -c jfs_route_note jobs_flutter_plain_route_note || return 1
    functions -c jobs_sdk_retry_note jobs_flutter_plain_retry_note || return 1
    jfs_route_note() {
        jobs_flutter_plain_route_note "$@" 2>&1 | jobs_url_stream >&2
        return "${pipestatus[1]}"
    }
    jobs_sdk_retry_note() {
        jobs_flutter_plain_retry_note "$@" 2>&1 | jobs_url_stream >&2
        return "${pipestatus[1]}"
    }
}
# fd 3 直达终端，首次初始化的普通文本与回车进度无需等待整个 JSON。
jobs_flutter_machine_display() {
    if [[ ! -t 1 ]] || ! jobs_prompt_color_ready; then
        /bin/cat
        return $?
    fi
    {
        /usr/bin/ruby -rjson -e '
            terminal = IO.new(3, "wb")
            terminal.sync = true
            input = STDIN.binmode
            object = nil
            line_start = true
            begin
                loop do
                    chunk = input.readpartial(65536)
                    if object
                        object << chunk
                        next
                    end
                    # Flutter 的机器对象从行首起始。JSON 之外的 SDK 进度立即显示。
                    start = chunk.index(line_start ? /(?:\A|(?<=[\r\n]))[ \t]*\{/n : /(?<=[\r\n])[ \t]*\{/n)
                    if start
                        terminal.write(chunk.byteslice(0, start))
                        object = chunk.byteslice(start..-1)
                    else
                        terminal.write(chunk)
                        line_start = chunk.end_with?("\r", "\n")
                    end
                end
            rescue EOFError
            end
            if object
                begin
                    formatted = JSON.pretty_generate(JSON.parse(object))
                    puts formatted.gsub(/^([ ]*)("(?:\\.|[^"\\])*")(?=:)/) { "#{$1}\e[32m#{$2}\e[0m" }
                rescue JSON::ParserError => error
                    warn "⚠ Flutter 机器输出无法按 JSON 展示：#{error.class}。"
                end
            end
        ' | jobs_prompt_filter
    } 3>&1
}
# 同步写入终端与纯文本日志，不在日志中注入 ANSI。
fm_log() {
    print -r -- "$*" | jobs_prompt_tee "$LOG_FILE"
}
# 给出准确失败层级；写入阶段失败先按项目真实状态对齐配置，再退出。
fm_stop() {
    fm_log "✖ $1；日志：$LOG_FILE"
    if (( FM_MUTATION_STARTED )); then
        if fm_align_project_state; then
            fm_log "ℹ .fvmrc 已对齐项目当前真实状态；FVM 可能已写过 .gitignore / .vscode 等其它文件，配置快照：$FM_RUN_DIR/before"
        else
            fm_log "⚠ 项目或 SDK 缓存可能已经部分变更，无法安全对齐 .fvmrc；配置快照：$FM_RUN_DIR/before。请先查看差异，未自动覆盖 FVM 之后的其它改动。"
        fi
    fi
    exit "${2:-1}"
}
# 失败后让 .fvmrc 回到项目真实状态：链接未变就还原运行前配置，已变则对齐到链接版本。
fm_align_project_state() {
    local linked="" pinned="" current=""
    [[ -n "$FM_PROJECT" && -d "$FM_PROJECT" && -d "$FM_RUN_DIR/before" ]] || return 1
    [[ -f "$FM_PROJECT/.fvmrc" && ! -L "$FM_PROJECT/.fvmrc" ]] || return 1
    if [[ -L "$FM_PROJECT/.fvm/flutter_sdk" ]]; then
        linked="${FM_PROJECT}/.fvm/flutter_sdk"
        linked="${linked:A}"
        pinned="${linked:t}"
    fi
    current="$(fm_data current "$FM_PROJECT/.fvmrc" 2>> "$LOG_FILE")" || return 1
    # 配置已经等于链接版本时无需改动，只说明状态。
    if [[ -n "$pinned" && "$current" == "$pinned" ]]; then
        fm_log "✔ .fvmrc 与 SDK 链接已一致：$pinned，未改写配置"
        return 0
    fi
    [[ -f "$FM_RUN_DIR/next-fvmrc.json" ]] || return 1
    # 只在 .fvmrc 仍是本次写入内容时动手，避免覆盖等待期间的并发修改。
    /usr/bin/cmp -s -- "$FM_RUN_DIR/next-fvmrc.json" "$FM_PROJECT/.fvmrc" || return 1
    if [[ "$linked" == "$FM_LINK_BEFORE" ]]; then
        if [[ -f "$FM_RUN_DIR/before/.fvmrc" ]]; then
            /bin/cp -p -- "$FM_RUN_DIR/before/.fvmrc" "$FM_PROJECT/.fvmrc" || return 1
            fm_log "✔ 已把 .fvmrc 还原为运行前的 $FM_CURRENT；FVM 未改动 SDK 链接"
        else
            /bin/rm -f -- "$FM_PROJECT/.fvmrc" || return 1
            fm_log '✔ 已删除本次新建的 .fvmrc；运行前本项目没有该文件，FVM 也未改动 SDK 链接'
        fi
        return 0
    fi
    [[ "$pinned" =~ '^v?[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z]+([.-][0-9A-Za-z]+)*)?(\+[0-9A-Za-z]+([.-][0-9A-Za-z]+)*)?$' ]] || return 1
    fm_data merge "$FM_PROJECT/.fvmrc" "$pinned" > "$FM_RUN_DIR/aligned-fvmrc.json" 2>> "$LOG_FILE" || return 1
    /bin/cp -- "$FM_RUN_DIR/aligned-fvmrc.json" "$FM_PROJECT/.fvmrc" || return 1
    fm_log "✔ 已把 .fvmrc 对齐到链接的真实版本：$pinned；FVM 已改写 .fvm/flutter_sdk，不回退链接"
}
# 中断时保留日志与配置快照，避免宣称外部 FVM 操作已经回滚。
fm_handle_signal() {
    fm_stop "已收到 $1，操作中断" "$2"
}
# 保留管道首项退出码，不让 tee 掩盖安装失败。
fm_run_logged() {
    local -a results
    fm_log "▶ 执行：${(j: :)${(q)@}}"
    NO_COLOR=1 "$@" 2>&1 | /usr/bin/tee -a "$LOG_FILE"
    results=( "${pipestatus[@]}" )
    (( results[1] == 0 )) || return "${results[1]}"
    (( results[2] == 0 )) || return "${results[2]}"
}
# 独立菜单取消保持成功退出；依赖拉取串接时显式传递取消，阻止下游业务。
fm_cancel() {
    fm_log "$1"
    if [[ "${JOBS_FLUTTER_VERSION_CHAINED:-0}" == 1 ]]; then
        exit 130
    fi
    exit 0
}
# 机器输出单独保存供解析，终端同时显示首次 SDK 初始化与下载进度。
fm_capture_flutter_version() {
    local -a results
    NO_COLOR=1 "$FM_FVM" flutter --version --machine 2> >(/usr/bin/tee -a "$LOG_FILE" >&2) |
        /usr/bin/tee "$FM_RUN_DIR/flutter-machine.json" | jobs_flutter_machine_display
    results=("${pipestatus[@]}")
    (( results[1] == 0 )) || return "${results[1]}"
    (( results[2] == 0 )) || return "${results[2]}"
    return "${results[3]}"
}
# 必需依赖采用现有终端承接规则：回车确认准备，任意内容取消整个流程。
fm_confirm_dependency() {
    local answer=""
    fm_log "⚠ $1"
    IFS= fm_await_input read -r "answer?$(jobs_prompt_render '👉 按回车确认安装 / 修复该必需组件；输入任意内容后回车取消：')" || exit 1
    if [[ -n "$answer" ]]; then
        fm_cancel 'ℹ 已取消依赖准备，未安装 / 切换 Flutter 版本。'
    fi
}
# 拒绝 FVM 将直接写入的配置链接；SDK 链接本身属于正常 FVM 结构。
fm_check_project_boundaries() {
    local item="" config_source="" source_kind=""
    for item in .fvmrc .fvm .gitignore .vscode .vscode/settings.json .fvm/fvm_config.json .fvm/version .fvm/release .fvm/versions; do
        [[ ! -L "$FM_PROJECT/$item" ]] || fm_stop "项目配置是符号链接，停止以免写到其它位置：$item"
    done
    for item in "$FM_PROJECT"/*.code-workspace(N); do
        [[ ! -L "$item" ]] || fm_stop "workspace 配置是符号链接：$item"
    done
    [[ ! -e "$FM_PROJECT/.fvm" || -d "$FM_PROJECT/.fvm" ]] || fm_stop '.fvm 已存在但不是目录'
    if [[ -e "$FM_PROJECT/.fvmrc" ]]; then
        config_source="$FM_PROJECT/.fvmrc"
        FM_CURRENT="$(fm_data current "$FM_PROJECT/.fvmrc" 2>> "$LOG_FILE")" || fm_stop '无法读取 .fvmrc，或自定义 Flutter 仓库 / cachePath 与本入口不兼容'
    elif [[ -e "$FM_PROJECT/.fvm/fvm_config.json" ]]; then
        config_source="$FM_PROJECT/.fvm/fvm_config.json"
        FM_CURRENT="$(fm_data current "$FM_PROJECT/.fvm/fvm_config.json" 2>> "$LOG_FILE")" || fm_stop '无法读取旧版 FVM 配置'
    fi
    if [[ -n "$config_source" ]]; then
        source_kind="$(fm_data source-kind "$config_source" 2>> "$LOG_FILE")" || fm_stop '无法核对 Flutter SDK 来源类型'
        if [[ "$source_kind" == managed-harmony ]]; then
            FM_RETURN_FROM_HARMONY=1
            fm_log 'ℹ 已识别本菜单管理的 CPF 鸿蒙 SDK；本次可选择官方 Flutter 版本切回原生 iOS / Android SDK，确认前不改项目。'
        fi
    fi
    fm_log "ℹ 当前项目配置：$FM_CURRENT"
}
# 私有影子配置模拟精确目标的自身配置，防止只读 API 继承父项目 cachePath / flutterUrl。
fm_prepare_inspection_config() {
    local digest=""
    /bin/mkdir -p "$FM_RUN_DIR/inspection" || fm_stop '无法准备 FVM 只读体检目录'
    if [[ -f "$FM_PROJECT/.fvmrc" ]]; then FM_ORIGINAL_CONFIG="$FM_PROJECT/.fvmrc";
    elif [[ -f "$FM_PROJECT/.fvm/fvm_config.json" ]]; then FM_ORIGINAL_CONFIG="$FM_PROJECT/.fvm/fvm_config.json"; fi
    if [[ -n "$FM_ORIGINAL_CONFIG" ]]; then
        if (( FM_RETURN_FROM_HARMONY )); then
            fm_data native-inspection "$FM_ORIGINAL_CONFIG" > "$FM_RUN_DIR/inspection/.fvmrc" 2>> "$LOG_FILE" || fm_stop '无法建立受管鸿蒙切回官方的影子配置'
        else
            /bin/cp -- "$FM_ORIGINAL_CONFIG" "$FM_RUN_DIR/inspection/.fvmrc" || fm_stop '无法复制目标配置供只读体检'
        fi
        digest="$(/usr/bin/shasum -a 256 -- "$FM_ORIGINAL_CONFIG")" || fm_stop '无法计算目标配置的并发修改校验值'
        FM_ORIGINAL_CONFIG_DIGEST="${digest%% *}"
    else
        print -r -- '{}' > "$FM_RUN_DIR/inspection/.fvmrc" || fm_stop '无法建立私有体检配置'
    fi
}
# 从私有影子项目读取 API，原项目与父项目均不作为当前命令的 FVM 项目。
fm_inspect_api() {
    (cd -P -- "$FM_RUN_DIR/inspection" && "$FM_FVM" api "$@")
}
# osascript 的空字符串可能自带换行，必须检查有效内容而不是仅检查文件字节数。
fm_list_has_rows() {
    [[ -f "$1" ]] && /usr/bin/grep -q '[^[:space:]]' "$1"
}
# 验证必要系统工具；CLT由Apple安装器处理，持续复检后再进入下游。
fm_check_system_tools() {
    local candidate="" developer="" clang=""
    [[ "$(/usr/bin/uname -s)" == Darwin ]] || fm_stop '本脚本只适用于 macOS'
    [[ -x /bin/bash ]] && /bin/bash --version >> "$LOG_FILE" 2>&1 || fm_stop '系统 bash 不可用'
    for candidate in "$(command -v curl 2>/dev/null)" /usr/bin/curl; do
        if [[ -x "$candidate" ]] && "$candidate" --version >> "$LOG_FILE" 2>&1; then FM_CURL="$candidate"; break; fi
    done
    [[ -n "$FM_CURL" ]] || fm_stop 'curl 无健康候选；请先修复系统 curl，未开始安装下游工具'
    developer="$(/usr/bin/xcode-select -p 2>> "$LOG_FILE")"
    clang="$(/usr/bin/xcrun --find clang 2>> "$LOG_FILE")"
    if [[ ! -d "$developer" || ! -x "$clang" ]] || ! "$clang" --version >> "$LOG_FILE" 2>&1; then
        fm_log '➤ 自动打开Apple官方CLT安装界面；安装许可由本人处理。脚本等待工具就绪后自动继续，Ctrl+C结束。'
        fm_run_logged /usr/bin/xcode-select --install || fm_log '⚠ 未启动新安装，请检查已有安装窗口或完整Xcode首次配置；仍继续等待工具就绪。'
        fm_log 'ℹ Apple安装器的网络请求由系统管理；若其下载失败请在系统界面重试。本脚本不代签许可、不修改softwareupdate设置或升级系统。'
        while true; do
            developer="$(/usr/bin/xcode-select -p 2>> "$LOG_FILE")"
            clang="$(/usr/bin/xcrun --find clang 2>> "$LOG_FILE")"
            [[ -d "$developer" && -x "$clang" ]] && "$clang" --version >> "$LOG_FILE" 2>&1 && break
            fm_log '➤ Apple CLT尚未就绪，10秒后自动复检；完成安装后无需重开本脚本。'
            /bin/sleep 10 || return 130
        done
    fi
    for candidate in "$(command -v git 2>/dev/null)" /usr/bin/git; do
        if [[ -x "$candidate" ]] && "$candidate" --version >> "$LOG_FILE" 2>&1; then FM_GIT="$candidate"; break; fi
    done
    [[ -n "$FM_GIT" ]] || fm_stop 'CLT 已选择但 Git 不可用，请修复 Command Line Tools / Xcode 选择路径'
    fm_log "✔ bash / curl / CLT / Git 通过实际执行检查；Git：$FM_GIT"
}
# 已安装的 brew 必须能运行且返回真实绝对前缀。
fm_brew_candidate_ok() {
    local candidate="$1" prefix=""
    [[ -n "$candidate" && -x "$candidate" ]] || return 1
    "$candidate" --version >> "$LOG_FILE" 2>&1 || return 1
    prefix="$("$candidate" --prefix 2>> "$LOG_FILE")" || return 1
    [[ "$prefix" == /* && -d "$prefix" ]] || return 1
    "$candidate" config >> "$LOG_FILE" 2>&1 || return 1
    FM_BREW="$candidate"
    FM_BREW_PREFIX="$prefix"
}
# 依次发现当前 PATH、Apple Silicon、Intel 和既有用户前缀，健康安装复用。
fm_find_brew() {
    local candidate=""
    for candidate in "$(command -v brew 2>/dev/null)" /opt/homebrew/bin/brew /usr/local/bin/brew "${JOBS_HOMEBREW_INSTALL_PREFIX:-$HOME/.local/homebrew}/bin/brew" "$HOME/.homebrew/bin/brew"; do
        fm_brew_candidate_ok "$candidate" && return 0
    done
    return 1
}
# 仅刷新当前进程 PATH，不写 shellenv 到用户配置，也不 eval 包管理器返回的代码。
fm_activate_brew() {
    export PATH="$FM_BREW_PREFIX/bin:$FM_BREW_PREFIX/sbin:$PATH"
    rehash
    fm_brew_candidate_ok "$FM_BREW" || fm_stop 'Homebrew 当前进程环境刷新后复检失败'
}
# 系统目录由官方安装器验证权限；用户目录安装官方稳定 tag，拒绝覆盖非空安装。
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
  if ! IFS= fm_await_input read -r answer; then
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
      --bind='start:pos(2),up:up,down:down,tab:down,shift-tab:up' --expect=left,shift-left,alt-left,ctrl-left,alt-shift-left,ctrl-shift-left,ctrl-alt-left,ctrl-alt-shift-left --header='↑/↓ 选择；回车确认；← 返回上一层；Esc / Ctrl+C 取消')" || result=$?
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
  local -a command_status
  if [[ "$mode" != check ]] && { [[ ! -t 0 || ! -t 2 ]] || [[ "${IS_SOURCETREE_RUNTIME:-0}" == 1 ]]; }; then
    print -u2 -r -- '✖ 选择器需要可交互终端；未安装依赖或执行后续业务。'
    return 1
  fi
  if jobs_fzf_find; then
    if [[ "$mode" != check ]]; then export PATH="${JOBS_FZF_BIN:h}:$PATH"; rehash; fi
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
    if (( log_result != 0 )); then jobs_prompt_output print -u2 -r -- "✖ fzf 输出记录失败，退出码 $log_result；未继续重试或报告就绪。"; return "$log_result"; fi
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
  JOBS_FZF_QUERY="${JOBS_FZF_INITIAL_QUERY:-}"
  (( ${#choices[@]} )) || return 1
  for choice in "${choices[@]}"; do
    [[ "$choice" != *$'\n'* && "$choice" != *$'\r'* ]] || { jobs_fzf_note '✖ 候选包含换行，停止以避免错误映射。'; return 1; }
  done
  local confirm_key='' force=0 confirm_root=0 bindings='up:up,down:down,tab:down,shift-tab:up'
  [[ "$level" != confirm-root ]] || confirm_root=1
  [[ "$level" != confirm-child ]] || confirm_key=space,
  if [[ "$level" == confirm-* ]]; then force=1; level="${level#confirm-}"; JOBS_FZF_QUERY=""; fi
  if [[ "$level" == force-* ]]; then force=1; level="${level#force-}"; fi
  if (( ${#choices[@]} == 1 && ! force )); then JOBS_FZF_SELECTED="${choices[1]}"; return 0; fi
  jobs_fzf_ensure >&2 || return $?
  if [[ "$level" == root ]]; then
    header='↑/↓ 或 Tab 选择；回车确认；← / Esc / Ctrl+C 取消'
    if (( confirm_root )); then
      header='先按 ↑/↓ 或 Tab 选择，再按回车确认；← / Esc / Ctrl+C 取消'
      bindings='start:unbind(enter),up:up+rebind(enter),down:down+rebind(enter),tab:down+rebind(enter),shift-tab:up+rebind(enter)'
    fi
  else
    menu+=($'B\t← 返回上一层')
    [[ -n "$JOBS_FZF_QUERY" ]] || bindings="start:pos(2),$bindings"
    header='↑/↓ 或 Tab 选择；回车确认；← 返回上一层；Esc / Ctrl+C 取消'
    [[ -z "$confirm_key" ]] || header='空格确认安装 / 切换；← 返回上一层；Esc / Ctrl+C 取消'
  fi
  for choice in "${choices[@]}"; do
    [[ "$choice" != *$'\n'* && "$choice" != *$'\r'* ]] || { jobs_fzf_note '✖ 候选包含换行，停止以避免错误映射。'; return 1; }
    (( index += 1 ))
    menu+=("D${index}"$'\t'"$choice")
  done
  selected="$(print -rl -- "${menu[@]}" | /usr/bin/env -u FZF_DEFAULT_OPTS -u FZF_DEFAULT_OPTS_FILE -u FZF_DEFAULT_COMMAND \
    "$JOBS_FZF_BIN" --no-multi --sync --print-query --query="$JOBS_FZF_QUERY" --layout=reverse --height=60% --border --delimiter=$'\t' --with-nth=2.. --prompt="$title > " \
      --bind="$bindings" --expect=${confirm_key}left,shift-left,alt-left,ctrl-left,alt-shift-left,ctrl-shift-left,ctrl-alt-left,ctrl-alt-shift-left --header="$header")" || result=$?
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
  if [[ -n "$confirm_key" && "$key" != space && "$record" == D<->$'\t'* ]]; then return 21; fi
  key="${record%%$'\t'*}"
  [[ -n "$record" ]] || return 130
  [[ "$key" != B ]] || return 20
  [[ "$key" == D<-> ]] || { jobs_fzf_note '✖ 选择器返回无效操作标记。'; return 1; }
  index="${key#D}"
  (( index >= 1 && index <= ${#choices[@]} )) && [[ "$record" == "D${index}"$'\t'"${choices[index]}" ]] || {
    jobs_fzf_note '✖ 选择器返回了不属于当前清单的数据。'; return 1
  }
  JOBS_FZF_SELECTED="${choices[index]}"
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

fm_install_brew() {
    jobs_brew_install_or_exit || return $?
    fm_brew_candidate_ok "$JOBS_HOMEBREW_BIN" || return 1
}
# 既有 Homebrew 不做 update / upgrade / cleanup，仅按真实执行链判断可用性。
fm_ensure_brew() {
    fm_find_brew || fm_install_brew
    fm_activate_brew
    fm_log "✔ 复用健康 Homebrew：$FM_BREW；前缀：$FM_BREW_PREFIX"
}
# 发现能够实际运行的 fzf；不修改其键位或 Shell 启动配置。
fm_find_fzf() {
    jobs_fzf_find || return $?
    FM_FZF="$JOBS_FZF_BIN"
}
# 必要 fzf 缺失时沿当前依赖链获取并复检，临时网络失败可取消地重试。
fm_ensure_fzf() {
    jobs_fzf_ensure || return $?
    FM_FZF="$JOBS_FZF_BIN"
    fm_log "✔ 复用通过版本与菜单选项复检的 fzf：$FM_FZF"
}
# 版本、JSON API 与项目切换接口都能运行才接受 FVM；这同时验证了其实际 Dart / AOT 运行链。
fm_fvm_candidate_ok() {
    local candidate="$1" help=""
    [[ -x "$candidate" ]] || return 1
    jobs_flutter_fvm_runtime "FVM所需Dart运行时" "$LOG_FILE" "$candidate" || return $?
    "$candidate" --version >> "$LOG_FILE" 2>&1 || return 1
    "$candidate" api context --help >> "$LOG_FILE" 2>&1 || return 1
    "$candidate" api list --help >> "$LOG_FILE" 2>&1 || return 1
    help="$("$candidate" use --help 2>> "$LOG_FILE")" || return 1
    [[ "$help" == *--skip-pub-get* ]] || return 1
    FM_FVM="$candidate"
}
# 发现 PATH、Homebrew 和常用用户安装；已有健康 Dart Pub / 独立 FVM 无须迁移。
fm_find_fvm() {
    local candidate="" result=0
    for candidate in "$(command -v fvm 2>/dev/null)" "$FM_BREW_PREFIX/bin/fvm" "$HOME/.pub-cache/bin/fvm" "$HOME/fvm/bin/fvm" "$HOME/.local/bin/fvm"; do
        result=0; fm_fvm_candidate_ok "$candidate" || result=$?
        (( result!=0 )) || return 0
        case "$result" in 129|130|137|143) return "$result" ;; esac
    done
    return 1
}
# Homebrew core FVM 使用 dartaotruntime；损坏的实际运行时先修一次，再判断是否还需要重装 FVM。
fm_repair_aot_runtime() {
    local prefix="" operation=install
    prefix="$("$FM_BREW" --prefix dartaotruntime 2>> "$LOG_FILE")"
    if [[ "$prefix" == /* && -x "$prefix/bin/dartaotruntime" ]] && "$prefix/bin/dartaotruntime" --version >> "$LOG_FILE" 2>&1; then return 0; fi
    "$FM_BREW" list --versions dartaotruntime >> "$LOG_FILE" 2>&1 && operation=reinstall
    fm_log '━━━━━━━━━━ 来源｜FVM 实际 Dart AOT 运行时 ━━━━━━━━━━'
    fm_log "📥 Homebrew core：https://formulae.brew.sh/formula/dartaotruntime；动作：$operation；包 URL 由 Homebrew 解析"
    fm_log "➤ 自动准备现有 FVM 必需的 Dart AOT runtime：brew $operation dartaotruntime；Ctrl+C 结束。"
    jobs_sdk_retry 'Dart AOT runtime' "$LOG_FILE" jobs_brew_retry_route fm_run_logged "$FM_BREW" "$operation" dartaotruntime || fm_stop 'Dart AOT 运行时安装 / 修复失败' "$?"
    fm_activate_brew
    prefix="$("$FM_BREW" --prefix dartaotruntime 2>> "$LOG_FILE")" || fm_stop '无法定位修复后的 Dart AOT 运行时'
    [[ "$prefix" == /* && -x "$prefix/bin/dartaotruntime" ]] && "$prefix/bin/dartaotruntime" --version >> "$LOG_FILE" 2>&1 || fm_stop 'Dart AOT 运行时修复后复检失败，停止下游 FVM'
}
# 根据已安装 formula 的实际归属修复，避免旧 tap / 版本化 FVM 与新同名公式冲突。
fm_ensure_fvm() {
    local formula="" operation=install item="" listing="" dependencies="" result=0
    local -a owners=()
    if fm_find_fvm; then fm_log "✔ 复用健康 FVM 及实际运行链：$FM_FVM"; return 0; else result=$?; case "$result" in 129|130|137|143) fm_stop "FVM运行时准备已取消" "$result" ;; esac; fi
    listing="$("$FM_BREW" list --formula --full-name -1 2>> "$LOG_FILE")" || fm_stop '无法读取 Homebrew 已安装公式归属'
    for item in "${(@f)listing}"; do
        [[ "${item:t}" == fvm || "${item:t}" == fvm@* ]] && owners+=( "$item" )
    done
    (( ${#owners} <= 1 )) || fm_stop "发现多个 FVM formula，无法安全选择修复对象：${(j:, :)owners}"
    if (( ${#owners} == 1 )); then
        formula="${owners[1]}"
        operation=reinstall
        if [[ "$formula" == fvm || "$formula" == homebrew/core/fvm ]]; then
            dependencies="$("$FM_BREW" deps --installed --direct "$formula" 2>> "$LOG_FILE")"
            if [[ $'\n'"$dependencies"$'\n' == *$'\n'dartaotruntime$'\n'* ]]; then
                fm_repair_aot_runtime
                if fm_find_fvm; then fm_log '✔ 修复 Dart AOT 运行时后既有 FVM 已恢复，无须重装 FVM。'; return 0; fi
            fi
        fi
    else
        formula=fvm
    fi
    fm_log '━━━━━━━━━━ 来源｜FVM ━━━━━━━━━━'
    if [[ "$formula" == fvm ]]; then
        fm_log '📥 Homebrew core：https://formulae.brew.sh/formula/fvm；上游：https://github.com/leoafarias/fvm'
    else
        fm_log "📥 保留既有 Homebrew formula 归属：$formula；实际下载 URL 由 Homebrew 解析"
    fi
    fm_log "📂 目标前缀：$FM_BREW_PREFIX；动作：$operation $formula；不自动卸载或迁移其它来源"
    fm_log "➤ 自动准备必需 FVM：brew $operation $formula（连同公式声明的运行依赖）；Ctrl+C 结束。"
    jobs_sdk_retry 'FVM及其运行时' "$LOG_FILE" jobs_brew_retry_route fm_run_logged "$FM_BREW" "$operation" "$formula" || fm_stop 'FVM 安装 / 修复失败；请核对日志内原 formula / tap 和实际运行时' "$?"
    fm_activate_brew
    fm_find_fvm || fm_stop 'FVM 或其 Dart / AOT 运行链修复后仍失败，停止且不重复安装' "$?"
}
# 读取 FVM 实际有效源和缓存；自定义 Flutter fork 不能混用官方发布清单。
fm_read_effective_context() {
    local context="" effective="" resolved=""
    if [[ "${1:-}" == project ]]; then
        "$FM_FVM" api context --compress > "$FM_RUN_DIR/context.json" 2>> "$LOG_FILE" || fm_stop 'FVM context API 不可用'
    else
        fm_inspect_api context --compress > "$FM_RUN_DIR/context.json" 2>> "$LOG_FILE" || fm_stop 'FVM context API 不可用'
    fi
    effective="$(fm_data context "$FM_RUN_DIR/context.json" 2>> "$LOG_FILE")" || fm_stop '有效 FVM Flutter 来源 / 缓存无法安全核对；自定义 flutterUrl 请使用原项目流程'
    FM_CONTEXT_URL="${effective%%$'\t'*}"
    context="${effective#*$'\t'}"
    if [[ -n "$FM_CACHE_PATH" && "$FM_CACHE_PATH" != "$context" ]]; then fm_stop "最终目标配置生效后缓存路径发生变化：$FM_CACHE_PATH → $context。已停止，请重新运行核对本机缓存"; fi
    FM_CACHE_PATH="$context"
    if (( FM_RETURN_FROM_HARMONY )); then
        [[ "$FM_CACHE_PATH" != "$HOME/Library/Caches/JobsFlutter/fvm/harmony" && "$FM_CACHE_PATH" != "$HOME/Library/Caches/JobsFlutter/fvm/harmony/"* ]] || fm_stop '官方影子配置仍继承了鸿蒙专属缓存；请检查本进程 FVM_CACHE_PATH，未改动项目'
        [[ "$FM_CACHE_PATH" == */versions ]] || fm_stop '无法从 FVM versionsCachePath 确认官方缓存根目录，未改动项目'
        FM_NATIVE_CACHE_ROOT="${FM_CACHE_PATH%/versions}"
    fi
    resolved="$("$FM_GIT" ls-remote --get-url "$FM_CONTEXT_URL" 2>> "$LOG_FILE")" || fm_stop '无法解析 Git 已配置的 Flutter 仓库 URL'
    resolved="$(fm_data redact "$resolved" 2>> "$LOG_FILE")" || fm_stop 'Git 来源含无法安全展示的字段'
    fm_log "ℹ FVM 有效 Flutter 仓库：$FM_CONTEXT_URL"
    fm_log "ℹ Git 配置展开后的仓库地址：$resolved（未以此验证重定向终点 / 网络连通）"
    fm_log "ℹ FVM 有效 SDK 缓存：$FM_CACHE_PATH"
    if (( ${+FLUTTER_STORAGE_BASE_URL} )); then
        fm_log "ℹ 当前进程已有 Flutter 资源源：$(fm_data redact "$FLUTTER_STORAGE_BASE_URL")；由 FVM / Flutter 使用，优先沿用该清单来源。"
    else
        fm_log 'ℹ Flutter 资源默认源：https://storage.googleapis.com；具体 SDK 下载由 FVM / Flutter 日志给出。'
    fi
}
# 下载清单并就地校验；只有能按当前架构渲染出条目才算可用，避免半截响应进入列表。
fm_try_release_source() {
    local url="$1" target="$FM_RUN_DIR/releases.json"
    local -a options
    options=(--fail --location --proto '=https' --proto-redir '=https' --connect-timeout 3 --max-time 8 --max-filesize 2097152 --speed-limit 32768 --speed-time 4)
    : > "$target" || return 1
    "$FM_CURL" "${options[@]}" "$url" -o "$target" 2>> "$LOG_FILE" || return 1
    fm_data render "$target" "$FM_RUN_DIR/cache.json" "$FM_CURRENT" all "$(fm_sdk_arch)" > "$FM_RUN_DIR/all.tsv" 2>> "$LOG_FILE" || return 1
    fm_list_has_rows "$FM_RUN_DIR/all.tsv" || return 1
    FM_RELEASE_SOURCE="$(fm_data redact "$url" 2>>"$LOG_FILE")" || return 1
}
# 清单来源和制品测速相互独立。
fm_apply_storage_base() {
    fm_log "ℹ 版本清单来源仅作元数据；SDK真实制品下载前独立检测路线，显式源（含空值）保留。"
}
# 只读取得本机缓存和全量历史；官方清单不可达时依次改用镜像和 FVM 自带接口，全部失败才降级本机缓存。
fm_fetch_versions_once() {
    local entry="" JFS_REGION=unknown
    local -a JFS_MANIFEST_URLS
    fm_inspect_api list --compress > "$FM_RUN_DIR/cache.json" 2>> "$LOG_FILE" || fm_stop '读取 FVM 本机缓存 API 失败'
    fm_data render - "$FM_RUN_DIR/cache.json" "$FM_CURRENT" cached x64 > "$FM_RUN_DIR/cached.tsv" 2>> "$LOG_FILE" || fm_stop 'FVM 缓存 JSON 格式错误，未猜测本机版本'
    fm_log '━━━━━━━━━━ 来源｜Flutter 历史与最新版本 ━━━━━━━━━━'
    FM_RELEASE_SOURCE=""
    (( ${+FLUTTER_STORAGE_BASE_URL} )) || JOBS_FLUTTER_ROUTE_CURL="$FM_CURL" jfs_route_region "$LOG_FILE"
    jfs_route_manifest_urls
    for entry in "${JFS_MANIFEST_URLS[@]}"; do
        jfs_route_note "$LOG_FILE" "📥 Flutter 版本清单来源 $entry"
        fm_try_release_source "$entry" && break
        fm_log '⚠ 清单不可达、低速或无法核验，尝试下一来源。'
    done
    if [[ -z "$FM_RELEASE_SOURCE" ]]; then
        # 最后一层：FVM 自己的网络栈能取到清单时，补成官方结构继续用。
        FM_STORAGE_BASE=""
        fm_log '📥 备用清单源：FVM 内置发布接口（fvm api releases）'
        if fm_inspect_api releases --compress > "$FM_RUN_DIR/fvm-releases.json" 2>> "$LOG_FILE" &&
           fm_data normalize-fvm-releases "$FM_RUN_DIR/fvm-releases.json" > "$FM_RUN_DIR/releases.json" 2>> "$LOG_FILE" &&
           fm_data render "$FM_RUN_DIR/releases.json" "$FM_RUN_DIR/cache.json" "$FM_CURRENT" all "$(fm_sdk_arch)" > "$FM_RUN_DIR/all.tsv" 2>> "$LOG_FILE" &&
           fm_list_has_rows "$FM_RUN_DIR/all.tsv"; then
            FM_RELEASE_SOURCE='FVM 内置发布接口（fvm api releases）'
        fi
    fi
    if [[ -n "$FM_RELEASE_SOURCE" ]]; then
        FM_ONLINE=1
        fm_log "✔ 已取得本次历史清单；来源：$FM_RELEASE_SOURCE；查询时间：$(/bin/date '+%Y-%m-%d %H:%M:%S %Z')。列表标记 current_release 对应的最新 stable。"
        fm_apply_storage_base
    else
        FM_ONLINE=0
        fm_log '⚠ 官方版本查询失败 / 响应无效；无法确认最新版本，仅允许选择可读的本机缓存。已有工具安装不会因 Esc 撤销。'
        fm_list_has_rows "$FM_RUN_DIR/cached.tsv" || return 1
    fi
}
# 有健康缓存可直接离线选择；无缓存时持续获取远程版本清单，不要求重开流程。
fm_fetch_versions() {
    local attempt=1 delay=2 result=0
    while true; do
        result=0
        fm_fetch_versions_once || result=$?
        (( result == 0 )) && return 0
        case "$result" in 129|130|131|137|143) return "$result" ;; esac
        fm_log "⚠ SDK版本清单第${attempt}轮未取得可用结果；${delay}秒后自动继续，Ctrl+C结束。"
        /bin/sleep "$delay" || return 130
        (( attempt++ ))
        (( delay >= 30 )) || delay=$(( delay * 2 ))
        (( delay <= 30 )) || delay=30
    done
}
# 保持本进程架构一致；列表仅展示当前 CPU 架构，避免隐式要求 Rosetta。
fm_sdk_arch() {
    if [[ "$(/usr/bin/uname -m)" == arm64 ]]; then print -r -- arm64; else print -r -- x64; fi
}
# fzf 固定单选并清除继承的默认动作，Esc / 输入流结束都不进入项目写操作。
fm_select_version() {
    local selection="" result=0 channel="" channel_label="" rows="$FM_RUN_DIR/selected-channel.tsv"
    local resume_version="${1:-0}"
    local -a channels=($'stable\t稳定版（默认）' $'beta\t预发布' $'dev\t历史开发版' $'all\t全部渠道' $'cached\t仅本机缓存') versions=()
    if [[ -n "${JOBS_SETUP_REPAIR_PIN:-}" ]]; then
        [[ "$JOBS_SETUP_REPAIR_PIN" == "$FM_CURRENT" ]] || fm_stop '项目版本声明已经更改，结束本轮修复。'
        rows="$FM_RUN_DIR/cached.tsv"; FM_CHANNEL=cached
        if (( FM_ONLINE )); then rows="$FM_RUN_DIR/all.tsv"; FM_CHANNEL=all; fi
        FM_SELECTED_ROW="$(/usr/bin/awk -F '\t' -v pin="$FM_CURRENT" '$1 == pin {print; exit}' "$rows")"
        [[ -n "$FM_SELECTED_ROW" ]] || fm_stop "未找到匹配的工程声明版本 $FM_CURRENT。"
        FM_SELECTED="$FM_CURRENT"
        fm_verify_cached_selection
        return $?
    fi
    while true; do
        if (( FM_ONLINE && ! resume_version )); then
            fm_await_input jobs_fzf_menu '渠道（stable 排首位）' child "${channels[@]}" || return $?
            FM_CHANNEL="${JOBS_FZF_SELECTED%%$'\t'*}"
        elif (( ! FM_ONLINE )); then
            FM_CHANNEL=cached
        fi
        resume_version=0
        if [[ "$FM_CHANNEL" == cached ]]; then
            /bin/cp -- "$FM_RUN_DIR/cached.tsv" "$rows" || fm_stop '无法准备缓存选择列表'
            channel_label='本机缓存；不能据此确认最新版本'
        else
            fm_data render "$FM_RUN_DIR/releases.json" "$FM_RUN_DIR/cache.json" "$FM_CURRENT" "$FM_CHANNEL" "$(fm_sdk_arch)" > "$rows" 2>> "$LOG_FILE" || fm_stop '无法生成渠道列表'
            channel_label="官方 $FM_CHANNEL 历史版本；最新 stable 以清单标记为准"
        fi
        fm_list_has_rows "$rows" || { fm_log '当前渠道没有匹配版本。'; (( FM_ONLINE )) && continue; return 1; }
        versions=("${(@f)$(<"$rows")}")
        result=0
        fm_await_input jobs_fzf_menu "Flutter：$channel_label" child "${versions[@]}" || result=$?
        (( result != 20 || ! FM_ONLINE )) || continue
        (( result == 0 )) || return "$result"
        selection="$JOBS_FZF_SELECTED"
        break
    done
    FM_SELECTED_ROW="$selection"
    FM_SELECTED="${selection%%$'\t'*}"
    [[ "$FM_SELECTED" =~ '^v?[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z]+([.-][0-9A-Za-z]+)*)?(\+[0-9A-Za-z]+([.-][0-9A-Za-z]+)*)?$' ]] || fm_stop '版本格式无效，未传入 FVM'
    fm_verify_cached_selection
}
# 缓存单选后实际运行其中的 Dart；损坏 / 不兼容缓存不进入项目配置写入。
fm_verify_cached_selection() {
    local directory=""
    [[ "$FM_CHANNEL" == cached ]] || return 0
    directory="$(fm_data cached-directory "$FM_RUN_DIR/cache.json" "$FM_SELECTED" 2>> "$LOG_FILE")" || fm_stop '无法定位选中缓存'
    [[ "$directory" == /* && -d "$directory" ]] || fm_stop '选中缓存目录已经失效'
    fm_run_logged "$directory/bin/cache/dart-sdk/bin/dart" --version || fm_stop '选中缓存的实际 Dart runtime 不可运行；请检查完整性和 CPU 架构，未修改项目'
}
# 提前说明本次切换是否需要下载 SDK；下载失败有失败对齐兜底，不留半套配置。
fm_report_cache_state() {
    [[ -f "$FM_RUN_DIR/cache.json" ]] || return 0
    if fm_data cached-directory "$FM_RUN_DIR/cache.json" "$FM_SELECTED" >/dev/null 2>> "$LOG_FILE"; then
        fm_log 'ℹ 目标版本已在本机缓存，切换不会触发 SDK 下载。'
    else
        fm_log 'ℹ 目标版本未在本机缓存：FVM 会先下载并初始化 SDK；下载或初始化失败时，脚本会把 .fvmrc 对齐回项目真实状态。'
    fi
}
# 展示具体改动再确认；按空格确认安装 / 切换，避免连续回车触发写入。
fm_confirm_project_change() {
    local answer=""
    fm_log '━━━━━━━━━━ 即将安装 / 切换 ━━━━━━━━━━'
    fm_log "📂 项目：$FM_PROJECT"
    fm_log "📦 当前 → 目标：$FM_CURRENT → $FM_SELECTED"
    fm_log "ℹ 选择条目：$FM_SELECTED_ROW"
    fm_log "📥 版本依据：$([[ "$FM_CHANNEL" == cached ]] && print -r -- '本机 FVM 缓存（最新未知）' || print -r -- "$FM_RELEASE_SOURCE")"
    fm_report_cache_state
    fm_log "📥 SDK 源：FVM 有效仓库 $FM_CONTEXT_URL；缓存：$FM_CACHE_PATH；详细传输地址由 FVM 解析并输出。"
    if (( FM_RETURN_FROM_HARMONY )); then
        fm_log '📥 来源转换：CPF-Flutter 鸿蒙适配 SDK → https://github.com/flutter/flutter.git 官方原生 SDK。'
        fm_log "📝 确认后将 flutterUrl 写为官方源、cachePath 写为原生缓存 $FM_NATIVE_CACHE_ROOT；保留其它字段和鸿蒙旧缓存。"
    fi
    fm_log '📝 文件影响：合并目标 .fvmrc 并固定精确版本、设置 updateMelosSettings:false；FVM 更新 .fvm / SDK 链接和项目登记，按项目设置可能修改 .gitignore / .vscode/settings.json / *.code-workspace。'
    fm_log "📝 先备份已有相关配置到：$FM_RUN_DIR/before；不会自动覆盖恢复失败后的项目。"
    if [[ "$FM_CHANNEL" == cached ]]; then
        fm_log 'ℹ 选择已初始化且 Dart 可运行的缓存，使用 fvm use <精确版本> --skip-pub-get --skip-setup；Flutter 自身运行检查仍可能请求缺失资源。'
    else
        fm_log 'ℹ 使用 fvm use <精确版本> --skip-pub-get；SDK 初始化仍可能下载 Dart / 引擎。'
    fi
    fm_log 'ℹ 切换完成后需另行执行 fvm flutter pub get 检查依赖兼容。'
    local result=0 JOBS_SDK_CONFIRM_SPACE=1
    while true; do
        result=0
        fm_await_input jobs_fzf_pick '确认安装 / 切换本项目 SDK（按空格确认）' confirm-child "安装 / 切换到 $FM_SELECTED" || result=$?
        (( result == 21 )) || return "$result"
    done
}
# 保存可检查的原配置，再合并精确目标自身配置，防止 FVM 向上选中父项目。
fm_prepare_project_config() {
    local item="" config_source=- digest="" current_config=""
    fm_check_project_boundaries
    fm_data pubspec "$FM_PROJECT/pubspec.yaml" >/dev/null 2>> "$LOG_FILE" || fm_stop '等待交互期间项目身份发生变化，已停止'
    if [[ -f "$FM_PROJECT/.fvmrc" ]]; then current_config="$FM_PROJECT/.fvmrc";
    elif [[ -f "$FM_PROJECT/.fvm/fvm_config.json" ]]; then current_config="$FM_PROJECT/.fvm/fvm_config.json"; fi
    [[ "$current_config" == "$FM_ORIGINAL_CONFIG" ]] || fm_stop '等待交互期间 FVM 配置文件出现 / 消失 / 迁移，请重新运行审阅'
    if [[ -n "$current_config" ]]; then
        digest="$(/usr/bin/shasum -a 256 -- "$current_config")" || fm_stop '最终配置校验失败'
        [[ "${digest%% *}" == "$FM_ORIGINAL_CONFIG_DIGEST" ]] || fm_stop '等待交互期间 FVM 配置已被修改，请重新运行审阅'
    fi
    /bin/mkdir -p "$FM_RUN_DIR/before/.fvm" "$FM_RUN_DIR/before/.vscode" || fm_stop '无法创建配置快照目录'
    for item in .fvmrc .fvm/fvm_config.json .fvm/version .fvm/release .gitignore .vscode/settings.json; do
        if [[ -f "$FM_PROJECT/$item" ]]; then /bin/cp -p -- "$FM_PROJECT/$item" "$FM_RUN_DIR/before/$item" || fm_stop "配置快照失败：$item"; fi
    done
    for item in "$FM_PROJECT"/*.code-workspace(N); do
        [[ ! -f "$item" ]] || /bin/cp -p -- "$item" "$FM_RUN_DIR/before/${item:t}" || fm_stop "workspace 快照失败：$item"
    done
    if [[ -f "$FM_PROJECT/.fvmrc" ]]; then config_source="$FM_PROJECT/.fvmrc";
    elif [[ -f "$FM_PROJECT/.fvm/fvm_config.json" ]]; then config_source="$FM_PROJECT/.fvm/fvm_config.json"; fi
    # 记录写入前的链接指向，失败时据此判断该还原配置还是对齐链接。
    if [[ -L "$FM_PROJECT/.fvm/flutter_sdk" ]]; then
        FM_LINK_BEFORE="${FM_PROJECT}/.fvm/flutter_sdk"
        FM_LINK_BEFORE="${FM_LINK_BEFORE:A}"
    fi
    if (( FM_RETURN_FROM_HARMONY )); then
        [[ -n "$FM_NATIVE_CACHE_ROOT" ]] || fm_stop '缺少已核对的原生 Flutter 缓存根目录'
        fm_data native-merge "$config_source" "$FM_SELECTED" "$FM_NATIVE_CACHE_ROOT" > "$FM_RUN_DIR/next-fvmrc.json" 2>> "$LOG_FILE" || fm_stop '无法保留原字段并转换受管鸿蒙配置为官方原生配置'
    else
        fm_data merge "$config_source" "$FM_SELECTED" > "$FM_RUN_DIR/next-fvmrc.json" 2>> "$LOG_FILE" || fm_stop '无法保留原字段并合并目标 FVM 配置'
    fi
    FM_MUTATION_STARTED=1
    /bin/cp -- "$FM_RUN_DIR/next-fvmrc.json" "$FM_PROJECT/.fvmrc" || fm_stop '目标 .fvmrc 写入失败'
    fm_read_effective_context project
}
# FVM 执行前复核已确认的配置，拒绝前置配置缺失、链接替换或并发修改。
fm_validate_ready_config() {
    [[ -f "$FM_RUN_DIR/next-fvmrc.json" && ! -L "$FM_RUN_DIR/next-fvmrc.json" ]] || fm_stop '缺少本次已确认的目标配置，未执行 FVM'
    [[ -f "$FM_PROJECT/.fvmrc" && ! -L "$FM_PROJECT/.fvmrc" && ! -L "$FM_PROJECT/.fvm" ]] || fm_stop 'FVM 执行前配置变为符号链接或失效，未继续'
    /usr/bin/cmp -s -- "$FM_RUN_DIR/next-fvmrc.json" "$FM_PROJECT/.fvmrc" || fm_stop 'FVM 执行前配置已被修改，请重新运行审阅'
}
# 只补回 FVM 序列化省略的原字段，保留 FVM 实际输出值；原配置和结果快照用于并发核验。
fm_preserve_original_config_fields() {
    local produced="$FM_RUN_DIR/fvm-produced-fvmrc.json" merged="$FM_RUN_DIR/fvm-preserved-fvmrc.json" temporary=""
    [[ -f "$FM_PROJECT/.fvmrc" && ! -L "$FM_PROJECT/.fvmrc" ]] || fm_stop 'FVM 返回后配置变为符号链接或失效，未尝试恢复字段'
    /bin/cp -p -- "$FM_PROJECT/.fvmrc" "$produced" || fm_stop '无法保存 FVM 实际生成的配置'
    [[ ! -L "$FM_PROJECT/.fvmrc" ]] && /usr/bin/cmp -s -- "$produced" "$FM_PROJECT/.fvmrc" || fm_stop '读取 FVM 结果期间配置已被修改，保留现场'
    fm_data preserve "$FM_RUN_DIR/next-fvmrc.json" "$produced" > "$merged" 2>> "$LOG_FILE" || fm_stop '无法在保留 FVM 真实结果的前提下恢复原字段'
    if ! fm_list_has_rows "$merged"; then
        return 0
    fi
    [[ -f "$FM_PROJECT/.fvmrc" && ! -L "$FM_PROJECT/.fvmrc" && "${FM_PROJECT:A}" == "$FM_PROJECT" ]] &&
        /usr/bin/cmp -s -- "$produced" "$FM_PROJECT/.fvmrc" || fm_stop '恢复字段前配置或目标目录已经变化，未覆盖并发改动'
    temporary="$(/usr/bin/mktemp "$FM_PROJECT/.jobs-fvmrc-preserve.XXXXXX")" || fm_stop '无法建立目标同目录的配置临时文件'
    /bin/cp -p -- "$produced" "$temporary" && /bin/cat -- "$merged" > "$temporary" || fm_stop "无法准备字段恢复配置；保留临时文件：$temporary"
    [[ -f "$FM_PROJECT/.fvmrc" && ! -L "$FM_PROJECT/.fvmrc" && "${FM_PROJECT:A}" == "$FM_PROJECT" ]] &&
        /usr/bin/cmp -s -- "$produced" "$FM_PROJECT/.fvmrc" || fm_stop "恢复字段落盘前发现并发改动，未覆盖；保留临时文件：$temporary"
    /bin/mv -f -- "$temporary" "$FM_PROJECT/.fvmrc" || fm_stop "字段恢复配置写入失败；保留临时文件：$temporary"
    [[ -f "$FM_PROJECT/.fvmrc" && ! -L "$FM_PROJECT/.fvmrc" ]] &&
        /usr/bin/cmp -s -- "$merged" "$FM_PROJECT/.fvmrc" || fm_stop '恢复字段后的配置核验失败，保留现场'
    fm_log "✔ 已保留 FVM 序列化省略的原配置字段；FVM 实际输出：$produced"
}
# SDK下载返回0不等于完整安装，实际Flutter入口就绪才允许绑定。
fm_install_sdk_once() {
    fm_run_logged "$FM_FVM" install "$FM_SELECTED" || return $?
    [[ -x "$FM_CACHE_PATH/$FM_SELECTED/bin/flutter" ]] || { fm_log '⚠ FVM下载尚未形成完整Flutter入口，继续获取。'; return 1; }
}
# 调用精确版本并核验配置、实际 SDK 与链接身份；FVM 失败保留现场。
fm_apply_and_verify() {
    local result=0 actual="" pinned="" linked="" cached="" use_help=""
    local -a use_options=(--skip-pub-get)
    fm_validate_ready_config
    use_help="$("$FM_FVM" use --help 2>> "$LOG_FILE")" || fm_stop '无法读取FVM切换参数'
    if [[ "$use_help" == *--skip-setup* ]]; then
        use_options+=(--skip-setup)
    else
        fm_log '➤ 此FVM不支持--skip-setup；已先安装SDK，绑定期间的首次补齐仍自动重试。'
    fi
    if [[ "$FM_CHANNEL" != cached ]]; then
        jobs_flutter_fvm_install "安装Flutter $FM_SELECTED" "$LOG_FILE" "$FM_FVM" "$FM_SELECTED" || result=$?
        (( result == 0 )) || fm_stop 'Flutter SDK 获取失败或已取消' "$result"
        fm_validate_ready_config
    fi
    jobs_flutter_sdk_once "FVM Flutter $FM_SELECTED" "$LOG_FILE" "$FM_CACHE_PATH/$FM_SELECTED" "$FM_SELECTED" fm_run_logged "$FM_FVM" use "$FM_SELECTED" "${use_options[@]}" || result=$?
    (( result == 0 )) || fm_stop "fvm use 失败（退出码 $result）；请检查 SDK 下载、项目约束或架构依赖" "$result"
    [[ -f "$FM_PROJECT/.fvmrc" && ! -L "$FM_PROJECT/.fvmrc" ]] || fm_stop 'FVM 返回后 .fvmrc 失效或变为符号链接'
    pinned="$(fm_data current "$FM_PROJECT/.fvmrc" 2>> "$LOG_FILE")" || fm_stop '切换后 .fvmrc 无法读取'
    [[ "$pinned" == "$FM_SELECTED" ]] || fm_stop "配置版本核对失败：$pinned"
    fm_preserve_original_config_fields
    pinned="$(fm_data current "$FM_PROJECT/.fvmrc" 2>> "$LOG_FILE")" || fm_stop '保留原字段后 .fvmrc 无法读取'
    [[ "$pinned" == "$FM_SELECTED" ]] || fm_stop "保留原字段后配置版本核对失败：$pinned"
    [[ -L "$FM_PROJECT/.fvm/flutter_sdk" && -d "$FM_PROJECT/.fvm/flutter_sdk" ]] || fm_stop 'FVM SDK 链接缺失 / 失效'
    linked="${FM_PROJECT}/.fvm/flutter_sdk"
    linked="${linked:A}"
    cached="$FM_CACHE_PATH/$FM_SELECTED"
    [[ -d "$cached" && "$linked" == "${cached:A}" ]] || fm_stop "SDK 链接不指向本次有效缓存的精确版本：$linked"
    fm_log '▶ 核验项目 Flutter；首次启动补齐的 SDK 资源进度将在下方显示。'
    jobs_flutter_sdk_retry 'Flutter / Dart首次补齐' "$LOG_FILE" "$linked" "$FM_SELECTED" fm_capture_flutter_version || fm_stop '项目 Flutter 实际运行失败；旧 x64 SDK 请核对 Rosetta，其他情况查看 SDK 初始化日志' "$?"
    actual="$(fm_data machine "$FM_RUN_DIR/flutter-machine.json" 2>> "$LOG_FILE")" || fm_stop 'Flutter 机器可读版本输出无效'
    [[ "${actual#v}" == "${FM_SELECTED#v}" ]] || fm_stop "实际 SDK 版本不匹配：$actual"
    fm_run_logged "$FM_FVM" dart --version || fm_stop '切换后项目实际 Dart runtime 不可用'
    fm_log "✔ 项目 Flutter 已核验：$FM_CURRENT → $FM_SELECTED；SDK：$linked"
    fm_log "ℹ 日志：$LOG_FILE；原配置快照：$FM_RUN_DIR/before"
    fm_log 'ℹ 终端日常使用 fvm flutter / fvm dart；需要解析项目依赖时执行 fvm flutter pub get。'
}
# 编排自述、只读体检、交互选择和最终项目变更。
# 选择与发布同属一次版本变更，获取目录失败时不进入选择或写入。
fm_select_and_apply_version() {
    fm_fetch_versions || return $? # 同一次流程只读取一轮版本目录。
    local result=0 resume_version=0
    while true; do
        result=0
        fm_select_version "$resume_version" || result=$?
        resume_version=0
        if (( result == 20 )); then show_script_intro_and_wait --project "$FM_PROJECT"; continue; fi
        if (( result == 130 )); then fm_cancel 'ℹ 已取消，项目版本配置未变更。'; fi
        (( result == 0 )) || return "$result"
        result=0
        fm_confirm_project_change || result=$?
        if (( result == 20 )); then
            if [[ -n "${JOBS_SETUP_REPAIR_PIN:-}" ]]; then show_script_intro_and_wait --project "$FM_PROJECT"; else resume_version=1; fi
            continue
        fi
        if (( result == 130 )); then fm_cancel 'ℹ 已取消，项目版本配置未变更。'; fi
        (( result == 0 )) || return "$result"
        fm_prepare_project_config # 明确确认后才保存配置快照并固定精确目标。
        fm_apply_and_verify # 安装或切换后验证绑定、SDK 链接及实际运行时。
        return $?
    done
}
# 编排首屏、环境预检和已声明的项目级版本变更。
main() {
    show_script_intro_and_wait "$@" # 首屏展示用途，确认精确 Flutter 目录后等待回车。
    fm_initialize_runtime # 用户确认后才创建日志并调整当前子进程环境。
    fm_check_project_boundaries # 在依赖准备前核对配置归属和写入边界。
    fm_prepare_inspection_config # 影子配置模拟目标自身设置，避免只读查询继承父项目。
    fm_check_system_tools # 验证必要系统工具和 CLT 的实际运行情况。
    fm_ensure_brew # 复用健康 Homebrew，缺失时经确认选择安装路径。
    fm_ensure_fzf # 健康复用，缺失时获取并通过菜单选项复检。
    fm_ensure_fvm # 检查 FVM 与真实 Dart / AOT 运行依赖。
    fm_read_effective_context # 显示实际仓库与缓存，不把官方清单冒充下载地址。
    fm_select_and_apply_version # 成功取得版本目录后才选择、确认并发布绑定。
}

# 只有在分派器已取得运行器准备授权后使用，仅在专用临时目录调用 FVM。
fm_prepare_doctor_runtime() {
    local scratch="${1:A}" sdk=""
    [[ -d "$scratch" && ! -L "$1" && "${scratch:t}" == JobsFlutterDoctor.* &&
       "${scratch:h}" == "${${TMPDIR:-/tmp}:A}" && -O "$scratch" &&
       -z "$(command ls -A -- "$scratch")" ]] || return 2
    FM_PROJECT="$scratch"
    print -r -- '{"name":"jobs_doctor_runtime","dependencies":{"flutter":{"sdk":"flutter"}}}' > "$scratch/pubspec.yaml" || return 1
    fm_initialize_runtime
    fm_check_system_tools
    if ! fm_find_fvm; then fm_ensure_brew; fm_ensure_fvm; fi
    fm_read_effective_context project
    jobs_flutter_fvm_install '体检 Dart 运行器' "$LOG_FILE" "$FM_FVM" stable --skip-pub-get || return $?
    sdk="$FM_CACHE_PATH/stable/bin/cache/dart-sdk/bin/dart"
    [[ -x "$sdk" ]] && "$sdk" --version || return 1
    print -r -- "${sdk:A}" > "$scratch/dart.path"
}

if [[ "$#" == 2 && "$1" == --doctor-runtime ]]; then
    fm_prepare_doctor_runtime "$2"
else
    main "$@"
fi
