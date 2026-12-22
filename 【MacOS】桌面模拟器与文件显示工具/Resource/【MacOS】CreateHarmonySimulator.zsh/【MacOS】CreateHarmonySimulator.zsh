#!/bin/zsh
# 脚本自述：
# - 脚本名称：CreateHarmonySimulator.zsh
# - 核心用途：通过华为官方 Emulator CLI，补齐工具和选中的 Release 镜像，新建并按需启动 Harmony 模拟器。
# - 影响范围：写入 DevEco 默认模拟器实例目录；保留已有设备、镜像、代理和系统配置。
# - 运行提示：回车授权缺工具时从 SDL 镜像安装 CLT；缺镜像走官方下载，--check 只读，许可展示后本人回车同意。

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
    # 无法读回调色板时保留原色，支持 ANSI 的终端仍可显示自述与清单。
    jobs_terminal_style_plain() {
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
    jobs_style_menu_color=0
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
       [ "${TERM:-}" = dumb ] || [ "${JOBS_PLAIN_OUTPUT:-0}" = 1 ] ||
       [ "${PLAIN_OUTPUT:-0}" = 1 ] || [ "${IS_SOURCETREE_RUNTIME:-0}" = 1 ] ||
       [ -n "${TMUX:-}${STY:-}" ] ||
       env | LC_ALL=C grep -qiE '^(SOURCETREE|SOURCE_TREE)'; then
        return 0
    fi
    # Terminal.app 无需改调色板。Finder 继承的 NO_COLOR=1 只对本次菜单文字放宽，保留子命令环境。
    if [ "${TERM_PROGRAM:-}" = Apple_Terminal ]; then
        if [ -n "${JOBS_CONTEXT_MENU_TITLE:-}" ] && [ -t 2 ] && [ "${NO_COLOR:-}" = 1 ]; then
            jobs_style_menu_color=1
        fi
        return 0
    fi
    [ "${NO_COLOR+x}" = x ] && return 0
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
  { [ -z "${NO_COLOR+x}" ] || [ "${jobs_style_menu_color:-0}" = 1 ]; } &&
    [ -n "${TERM:-}" ] && [ "${TERM:-}" != dumb ] &&
    [ "${PLAIN_OUTPUT:-0}" != 1 ] && [ "${JOBS_PLAIN_OUTPUT:-0}" != 1 ] &&
    [ "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]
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
    print -r -- "$2" | jobs_url_stream >&2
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
        if print -r -- "$failure" | /usr/bin/grep -Eqi 'File exists|Permission denied|Operation not permitted|No space left on device|Read-only file system|Bad CPU type|Exec format error|unknown option|unrecognized option|invalid argument|version .* (does not exist|not found)|license[^[:cntrl:]]*(not accepted|rejected)|licenses?[^[:cntrl:]]*not accepted|HTTP[^[:cntrl:]]*(401|403|404)|returned error: (401|403|404)|Authentication failed|could not read Username'; then
            jobs_sdk_retry_note "$acquisition_log" "✖ $title 遇到权限、许可、版本或本地环境错误（$result），已停止；请按原始日志处理。"
            return "$result"
        fi
        jobs_sdk_retry_note "$acquisition_log" "⚠ $title 获取未完成（退出码 $result）；${delay} 秒后自动重试，保留已有缓存。"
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

HS_BIN=""
HS_LOG=""
HS_CHECK=0
HS_HELP=0
HS_PREPARE=0
HS_TOOLS_ONLY=0
HS_START=1
HS_NAME=""
HS_IMAGES=""
HS_INSTANCES=""
HS_TYPE=""
HS_VERSION=""
HS_OFFICIAL_URL="https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/ide-emulator-command-line"
HS_DOWNLOAD_URL="https://developer.huawei.com/consumer/cn/download/"
HS_CLT_VERSION=""
HS_CLT_URL=""
HS_CLT_CATALOG="https://libsdl.org/harmonyos-devtools/"
HS_CLT_SIZE=2025336267
# 固定 SDL 镜像快照摘要；不是华为官方公布的校验值。
HS_CLT_SHA256="47d0e558b8285e1452f4d3611863027ec0d1135642761bef23402434e22382d4"
HS_TOOLS_HOME="${JOBS_HARMONY_TOOLS_HOME:-$HOME/Library/Application Support/JobsHarmonySimulator}"
HS_INSTALL_STAGE=""
HS_CAN_BOOTSTRAP=0
HS_LICENSES_CONFIRMED=0
HS_PREFERRED_ROW=""
typeset -a HS_NAMES=()
typeset -a HS_ROWS=()
typeset -a HS_CLT_ROUTE_NAMES=()
typeset -a HS_CLT_ROUTE_PROXIES=()

hs_intro_line() {
  local role="$1" message="$2"
  if [[ -t 1 ]] && jobs_prompt_color_ready; then
    if [[ "$role" == title ]]; then
      printf '\033[1;32m%s\033[0m\n' "$message" | jobs_url_stream
    else
      printf '\033[0;32m%s\033[0m\n' "$message" | jobs_url_stream
    fi
  else
    print -r -- "$message" | jobs_url_stream
  fi
}
# 任何运行入口先展示固定说明，帮助和只读检查由后续流程直接分流。
hs_show_intro() {
  local context_title="${JOBS_CONTEXT_MENU_TITLE:-${${(%):-%x}:t}｜新建 Harmony 模拟器}"
  hs_intro_line title "$context_title"
  hs_intro_line body '1、仅支持 Apple Silicon macOS 与具备 -create / -imageList 的官方 DevEco Emulator（6.1.0 Beta1+）。'
  hs_intro_line body '2、先选机型，再选系统。缺少镜像时先选择并下载 Release 镜像。输入模拟器名或直接回车用默认名。'
  hs_intro_line body '   核对创建清单再回车确认。← 返回上一层，Esc 或 Ctrl+C 取消菜单。只新增实例，保留现有设备。'
  hs_intro_line body '3、下载或启动前展示工具随附的许可原文，回车表示本人同意；任意非空输入取消。'
  hs_intro_line body '4、回车授权缺工具时从 SDL 第三方镜像免登录下载 Mac ARM64 CLT（约 2.03 GB），校验后新增独立目录；健康工具不升级。'
  hs_intro_line body '   华为官网下载工具需登录；SDL 替代工具包下载，系统镜像由官方 Emulator 下载（可能数 GB），保留已有设备与镜像。'
  hs_clt_network_intro
  hs_intro_line body '➤ SDK 工具包、在线清单和系统镜像获取失败持续自动重试，无次数或总时长上限；Ctrl+C 结束。'
  hs_intro_line body '5、交互入口回车继续，Ctrl+C 取消；--prepare 仅准备，--check 只读查询，日志在系统临时目录 JobsHarmonySimulator.* 中。'
}

hs_help() {
  print -r -- '用法：CreateHarmonySimulator.zsh [--create | --prepare | --tools-only | --check] [--name 名称] [--no-start] [--help]'
  print -r -- '--tools-only 只准备 CLT / SDK 工具并由本人阅读许可，不下载系统镜像、不创建或启动设备。'
  print -r -- '环境：HARMONY_EMULATOR_BIN 指定官方 Emulator；DEVECO_STUDIO_HOME / TOOL_HOME 指定 DevEco 或 CLT 根目录。'
  print -r -- 'HARMONY_CLT_ARCHIVE 可指定已下载的 SDL 同版本 ZIP；仍检查固定大小与 SHA-256，不接受任意工具包。'
  print -r -- 'HARMONY_CLT_NETWORK=auto（默认）/ current（当前链路）/ system（已有系统代理）控制 SDL 下载。'
  print -r -- 'HARMONY_IMAGE_HTTP_PROXY 可为官方在线镜像查询与下载指定独立 HTTP(S) 代理，不接受含凭据的地址。'
  print -r -- '--check 仅查询 -help、-imageList -downloaded true、-list -details，不创建、启动或下载。'
  print -r -- '--prepare 补齐缺失工具和选中的 Release 系统镜像，复检完成即退出，不创建设备。'
  hs_log "SDL 替代下载目录：$HS_CLT_CATALOG"
  hs_log "官方说明：$HS_OFFICIAL_URL"
}

hs_clt_network_intro() {
  hs_intro_line body '   SDL 下载默认小流量测速，可能经本机已有代理传输。代理只传给本次下载命令，进程结束即撤回。'
  hs_intro_line body '   HARMONY_CLT_NETWORK=auto/current/system 可重选；华为镜像使用独立链路。Ctrl+C 可中断，诊断记入本次日志。'
}

hs_error() {
  hs_intro_line title "✖ $*" >&2
  [[ -z "$HS_LOG" ]] || print -r -- "✖ $*" | jobs_url_format 0 >> "$HS_LOG"
  return 1
}

# 阶段标题与绿色自述分开显示，磁盘日志保持纯文本。
hs_log() {
  if [[ "$*" == (━━|✖|❌)* ]]; then
    hs_intro_line title "$*"
  elif [[ "$*" == '✔ 已验证下载镜像：'* ]]; then
    printf '\033[1;32m%s\033[0m\n' "$*" | jobs_url_stream
  else
    print -r -- "$*" | jobs_url_stream
  fi
  [[ -z "$HS_LOG" ]] || print -r -- "$*" | jobs_url_format 0 >> "$HS_LOG"
  return 0
}

hs_parse() {
  while (( $# )); do
    case "$1" in
      --help|-h) HS_HELP=1 ;;
      --check) HS_CHECK=1 ;;
      --prepare) HS_PREPARE=1 ;;
      --tools-only) HS_TOOLS_ONLY=1 ;;
      --create) ;;
      --no-start) HS_START=0 ;;
      --name)
        (( $# > 1 )) || { hs_error '--name 缺少名称。'; return 2; }
        HS_NAME="$2"
        shift
        ;;
      *) hs_error "未知参数：$1"; return 2 ;;
    esac
    shift
  done
  (( ! HS_CHECK || ( ! HS_PREPARE && ! HS_TOOLS_ONLY ) )) || { hs_error '--check 与准备模式不能同时使用。'; return 2; }
  (( ! HS_PREPARE || ! HS_TOOLS_ONLY )) || { hs_error '--prepare 与 --tools-only 不能同时使用。'; return 2; }
  [[ -z "$HS_NAME" ]] || hs_valid_name "$HS_NAME" || { hs_error '名称须以英文字母开头，仅含英文字母、数字、空格、下划线或加号；不能以空格结尾，最长 64 字符，不支持连字符 -。'; return 2; }
}

hs_valid_name() {
  local value="$1"
  # 官方 Emulator 拒绝连字符；额外限制首字符、尾空格和长度，使两端一致。
  [[ -n "$value" && ${#value} -le 64 && "$value" == [a-zA-Z]* && "$value" != *[^a-zA-Z0-9_+\ ]* && "$value" != *' ' ]]
}

# 常用 macOS 卷不区分大小写，预检按更保守的名称规则保护既有实例。
hs_name_exists() {
  local requested="$1" existing=""
  shift
  for existing in "$@"; do
    [[ "${existing:l}" != "${requested:l}" ]] || return 0
  done
  return 1
}

hs_check_host() {
  [[ "$(/usr/bin/uname -s)" == Darwin ]] || { hs_error '本入口只支持 macOS。'; return 1; }
  if [[ "$(/usr/bin/uname -m)" != arm64 ]]; then
    if [[ "$(/usr/sbin/sysctl -n sysctl.proc_translated 2>/dev/null)" == 1 ]]; then
      hs_error '当前 Terminal 在 Rosetta 下运行；请关闭“使用 Rosetta 打开”，从 Apple Silicon 原生终端重新运行。'
    else
      hs_error '华为Harmony 本地模拟器仅支持 Apple Silicon（arm64）；Intel Mac 不支持。'
    fi
    return 1
  fi
}

# 显式路径失败即停止，不能静默选到另一套 SDK 或 Android emulator。
hs_find_emulator() {
  HS_CAN_BOOTSTRAP=0
  local requested="${HARMONY_EMULATOR_BIN:-}" root="${DEVECO_STUDIO_HOME:-${TOOL_HOME:-}}" candidate="" directory=""
  local -a candidates=() compatible=()
  if [[ -n "$requested" ]]; then
    [[ -f "$requested" && -x "$requested" ]] || { hs_error "指定 Emulator 不可执行：$requested"; return 1; }
    HS_BIN="${requested:A}"
    hs_log "ℹ 指定工具：$HS_BIN"
    hs_check_capabilities
    return $?
  fi
  if [[ -n "$root" ]]; then
    [[ -d "$root" ]] || { hs_error "指定 DevEco / CLT 目录不存在：$root"; return 1; }
    for candidate in "$root/Contents/tools/emulator/Emulator" "$root/tools/emulator/Emulator" "$root/emulator/Emulator"; do
      [[ ! -f "$candidate" || ! -x "$candidate" ]] || candidates+=("${candidate:A}")
    done
  else
    # macOS 常见卷不区分大小写，PATH 的 Emulator 可能实际是 Android emulator。
    # 收集所有路径并逐个验证能力，不能让首个同名工具遮蔽真正的 DevEco。
    for candidate in /Applications/DevEco*.app/Contents/tools/emulator/Emulator(N) "$HOME"/Applications/DevEco*.app/Contents/tools/emulator/Emulator(N); do
      [[ ! -f "$candidate" || ! -x "$candidate" ]] || candidates+=("${candidate:A}")
    done
    for candidate in "$HS_TOOLS_HOME"/clt-*/emulator/Emulator(N); do
      [[ ! -f "$candidate" || ! -x "$candidate" ]] || candidates+=("${candidate:A}")
    done
    for directory in "${path[@]}"; do
      [[ -n "$directory" ]] || continue
      candidate="$directory/Emulator"
      [[ ! -f "$candidate" || ! -x "$candidate" ]] || candidates+=("${candidate:A}")
    done
  fi
  candidates=("${(@u)candidates}")
  for candidate in "${candidates[@]}"; do
    HS_BIN="$candidate"
    hs_log "ℹ 检查候选工具：$candidate"
    if hs_check_capabilities >/dev/null 2>&1; then
      compatible+=("$candidate")
    else
      hs_log "ℹ 已排除不兼容候选：$candidate"
    fi
  done
  HS_BIN=""
  if (( ${#compatible[@]} == 0 )); then
    [[ -n "$requested$root" ]] || HS_CAN_BOOTSTRAP=1
    hs_error '未找到支持新建 Harmony 模拟器的 DevEco Emulator；Android SDK 的 emulator 不能用于此入口。'
    hs_log '请安装 DevEco Studio 6.1.0 Beta1+，在 Tools → Device Manager → Local Emulator 准备工具与 Release 镜像后重试。'
    hs_log '若已安装到其它位置，可用 HARMONY_EMULATOR_BIN 指定官方 Emulator，或 DEVECO_STUDIO_HOME 指定安装目录。'
    hs_log "官方说明：$HS_OFFICIAL_URL"
    return 1
  fi
  if (( ${#compatible[@]} > 1 )); then
    hs_error "找到 ${#compatible[@]} 个兼容 DevEco Emulator；请用 HARMONY_EMULATOR_BIN 明确指定其中一个。"
    for candidate in "${compatible[@]}"; do hs_log "  $candidate"; done
    return 1
  fi
  HS_BIN="${compatible[1]}"
}

# 先验证 SDL 包大小、快照 SHA-256 与归档路径，再解压。
hs_validate_clt_archive() {
  local archive="$1" actual="" listing=""
  actual="$(/usr/bin/stat -f %z "$archive")" || return 1
  [[ "$actual" == "$HS_CLT_SIZE" ]] || { hs_error 'SDL 工具包大小不符，未解压。'; return 1; }
  actual="$(/usr/bin/shasum -a 256 "$archive")" || return 1
  [[ "${actual%% *}" == "$HS_CLT_SHA256" ]] || { hs_error 'SDL 工具包 SHA-256 不符，未解压；请核对下载版本。'; return 1; }
  listing="$(/usr/bin/unzip -Z1 "$archive")" || return 1
  print -r -- "$listing" | /usr/bin/awk '
    !/^(command-line-tools|__MACOSX)\// || /(^|\/)\.\.?(\/|$)/ || /\\/ || /\/\// || /[[:cntrl:]]/ { bad=1 }
    END { exit bad }
  ' || { hs_error 'SDL 工具包包含不安全路径，未解压。'; return 1; }
}

# 只读取当前已启用的代理，不绑定客户端或端口。
hs_clt_network_candidates() {
  local mode="${HARMONY_CLT_NETWORK:-auto}" key settings kind host port scheme proxy
  HS_CLT_ROUTE_NAMES=()
  HS_CLT_ROUTE_PROXIES=()
  case "$mode" in
    auto|current|system) ;;
    *) hs_error 'invalid argument：HARMONY_CLT_NETWORK 只接受 auto、current 或 system。'; return 2 ;;
  esac
  if [[ "$mode" != system ]]; then
    HS_CLT_ROUTE_NAMES=('当前链路')
    HS_CLT_ROUTE_PROXIES=('')
    [[ "$mode" != current ]] || return 0
    for key in https_proxy HTTPS_PROXY all_proxy ALL_PROXY no_proxy NO_PROXY; do
      if (( ${+parameters[$key]} )); then
        HS_CLT_ROUTE_NAMES=('当前链路（保留显式代理环境）')
        return 0
      fi
    done
  fi
  settings="$(/usr/sbin/scutil --proxy 2>/dev/null)" || settings=''
  for kind in HTTPS HTTP SOCKS; do
    IFS=$'\t' read -r host port < <(print -r -- "$settings" | /usr/bin/awk -v kind="$kind" '
      $2==":" && $1==kind"Enable" { enabled=$3 }
      $2==":" && $1==kind"Proxy" { host=$3 }
      $2==":" && $1==kind"Port" { port=$3 }
      END { if (enabled==1) printf "%s\t%s\n", host, port }
    ')
    [[ "$host" =~ '^[A-Za-z0-9_.:-]+$' && "$port" == <-> && ${#port} -le 5 && "$port" -ge 1 && "$port" -le 65535 ]] || continue
    [[ "$host" != *:* ]] || host="[$host]"
    scheme=http
    [[ "$kind" != SOCKS ]] || scheme=socks5h
    proxy="$scheme://$host:$port"
    (( ${HS_CLT_ROUTE_PROXIES[(Ie)$proxy]} == 0 )) || continue
    HS_CLT_ROUTE_NAMES+=("系统 $kind 代理")
    HS_CLT_ROUTE_PROXIES+=("$proxy")
  done
  if (( ${#HS_CLT_ROUTE_NAMES} == 0 )); then
    hs_error 'invalid argument：当前没有启用可用的 HTTP(S) 或 SOCKS 系统代理，请检查设置或选择 current。'
    return 2
  fi
}

hs_clt_curl() {
  local proxy="$1"
  shift
  local -a options=()
  [[ -z "$proxy" ]] || options=(--proxy "$proxy" --noproxy '')
  /usr/bin/curl -q --fail --location --max-redirs 4 --proto '=https' --proto-redir '=https' "${options[@]}" "$@"
}

hs_clt_resolve_online() {
  local resolved="$1" index catalog filename headers actual_size url result=1
  hs_clt_network_candidates || return $?
  for (( index=1; index<=${#HS_CLT_ROUTE_NAMES}; index++ )); do
    catalog="$(hs_clt_curl "${HS_CLT_ROUTE_PROXIES[index]}" --silent --connect-timeout 5 --max-time 12 --max-filesize 65536 -- "$HS_CLT_CATALOG")" || continue
    filename="$(printf '%s\n' "$catalog" | /usr/bin/grep -Eo 'href="commandline-tools-mac-arm64-[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+\.zip"' |
      /usr/bin/sed -E 's/^href="commandline-tools-mac-arm64-([0-9.]+)\.zip"$/\1/' |
      LC_ALL=C /usr/bin/sort -t. -k1,1nr -k2,2nr -k3,3nr -k4,4nr | /usr/bin/head -n 1)"
    [[ "$filename" =~ '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$' ]] || continue
    url="${HS_CLT_CATALOG}commandline-tools-mac-arm64-${filename}.zip"
    headers="$(hs_clt_curl "${HS_CLT_ROUTE_PROXIES[index]}" --silent --head --connect-timeout 5 --max-time 12 -- "$url")" || continue
    actual_size="$(printf '%s\n' "$headers" | /usr/bin/awk 'tolower($1) == "content-length:" {gsub(/\r/,"",$2); size=$2} END {print size}')"
    if [[ "$actual_size" != "$HS_CLT_SIZE" ]]; then
      result=2
      continue
    fi
    print -r -- "$filename" > "$resolved" || { hs_error 'Permission denied 或无法写入 SDL 制品目录记录。'; return 2; }
    hs_log "ℹ SDL 目录及制品头已取得（${HS_CLT_ROUTE_NAMES[index]}）。"
    return 0
  done
  if (( result == 2 )); then
    hs_error 'invalid argument：SDL 目录的 CLT 未匹配已审阅制品的字节数，缺可验证摘要。'
    return 2
  fi
  hs_error '暂未通过可用链路读取 SDL 目录及制品头。'
}

# 从 SDL 目录解析平台归档；只接受通过现有摘要校验的制品。
hs_resolve_clt_artifact() {
  local archive="$1" resolved="$HS_INSTALL_STAGE/clt.version" leaf
  if [[ -n "$archive" ]]; then
    leaf="${archive:t}"
    if [[ "$leaf" =~ '^commandline-tools-mac-arm64-([0-9]+\.[0-9]+\.[0-9]+\.[0-9]+)\.zip$' ]]; then
      HS_CLT_VERSION="${match[1]}"
    else
      HS_CLT_VERSION='verified-local'
    fi
    HS_CLT_URL="$HS_CLT_CATALOG"
    return 0
  fi
  hs_log 'ℹ SDL 目录与下载可按本次模式使用已有系统代理。仅作用于请求进程，Ctrl+C 结束。'
  jobs_sdk_retry 'SDL CLT 制品目录' "$HS_LOG" hs_clt_resolve_online "$resolved" || return $?
  IFS= read -r HS_CLT_VERSION < "$resolved" || return 2
  HS_CLT_URL="${HS_CLT_CATALOG}commandline-tools-mac-arm64-${HS_CLT_VERSION}.zip"
}

hs_probe_clt_route() {
  local proxy="$1" prefix="$2" sample="$3" rc=0 code bytes speed etag
  LC_ALL=C hs_clt_curl "$proxy" --silent --connect-timeout 4 --max-time 9 \
    --range "0-$(( sample - 1 ))" --max-filesize "$sample" --header 'Accept-Encoding: identity' \
    --output /dev/null --dump-header "$prefix.headers" --write-out '%{http_code}\t%{size_download}\t%{speed_download}\n' \
    -- "$HS_CLT_URL" > "$prefix.metrics" || rc=$?
  (( rc == 0 || rc == 28 )) || return 1
  IFS=$'\t' read -r code bytes speed < "$prefix.metrics" || return 1
  [[ "$code" == 206 && "$bytes" == <-> && "$speed" == <-> ]] || return 1
  (( bytes >= (sample < 16384 ? sample : 16384) && bytes <= sample && speed > 0 )) || return 1
  etag="$(/usr/bin/awk -v expected="bytes 0-$(( sample - 1 ))/$HS_CLT_SIZE" '
    /^HTTP\// { range=""; etag="" }
    { sub(/\r$/, "") }
    tolower($0) ~ /^content-range:[[:space:]]*/ { sub(/^[^:]+:[[:space:]]*/, ""); range=$0 }
    tolower($0) ~ /^etag:[[:space:]]*/ { sub(/^[^:]+:[[:space:]]*/, ""); etag=$0 }
    END { if (range==expected && etag ~ /^"[A-Za-z0-9._:-]+"$/) print etag; else exit 1 }
  ' "$prefix.headers")" || return 1
  printf '%s\t%s\n' "$speed" "$etag"
}

hs_download_clt_archive_once() {
  local destination="$1" etag_file="$1.etag" failure_file="$1.route-failed"
  local index task speed etag current_etag='' selected_etag='' failed='' route_id selected_id='' rank best_rank=0
  local bytes=0 fastest=0 best=0 selected=0 floor result=0 sample=$(( HS_CLT_SIZE < 262144 ? HS_CLT_SIZE : 262144 ))
  local -a tasks=() route_ids=()
  hs_clt_network_candidates || return $?
  if [[ -f "$destination" ]]; then
    bytes="$(/usr/bin/stat -f %z "$destination")" || return 2
  fi
  if (( bytes == HS_CLT_SIZE )); then
    return 0
  fi
  if (( bytes > HS_CLT_SIZE )); then
    hs_error 'invalid argument：断点文件大于 SDL 制品长度。'
    return 2
  fi
  if (( bytes > 0 )); then
    if [[ ! -r "$etag_file" ]] || ! IFS= read -r current_etag < "$etag_file"; then
      hs_error 'invalid argument：续传缺少已验证的制品 ETag。'
      return 2
    fi
  fi
  [[ ! -r "$failure_file" ]] || IFS= read -r failed < "$failure_file"
  hs_log 'ℹ 正在对 SDL 工具包做小流量链路测速。'
  for (( index=1; index<=${#HS_CLT_ROUTE_NAMES}; index++ )); do
    route_id="$(printf '%s\n' "${HS_CLT_ROUTE_PROXIES[index]}" | /usr/bin/shasum -a 256)"
    route_ids[index]="${route_id%% *}"
    hs_probe_clt_route "${HS_CLT_ROUTE_PROXIES[index]}" "$destination.probe-$index" "$sample" > "$destination.probe-$index.result" &
    tasks+=($!)
  done
  for task in "${tasks[@]}"; do wait "$task" || true; done
  for (( index=1; index<=${#HS_CLT_ROUTE_NAMES}; index++ )); do
    if ! IFS=$'\t' read -r speed etag < "$destination.probe-$index.result"; then
      hs_log "  ${HS_CLT_ROUTE_NAMES[index]}：未取得有效范围响应。"
      continue
    fi
    if [[ -n "$current_etag" && "$etag" != "$current_etag" ]]; then
      hs_log "  ${HS_CLT_ROUTE_NAMES[index]}：ETag 与已有断点不一致，跳过。"
      continue
    fi
    hs_log "  ${HS_CLT_ROUTE_NAMES[index]}：约 $(( speed / 1024 )) KiB/s。"
    (( speed > fastest )) && fastest=$speed
    # 另一条可用链路优先于上一轮失败的路线；只有一条可用时继续退避重试。
    rank=2
    [[ "${route_ids[index]}" != "$failed" ]] || rank=1
    if (( rank > best_rank || (rank == best_rank && speed > best) )); then
      selected=$index
      best_rank=$rank
      best=$speed
      selected_etag=$etag
      selected_id="${route_ids[index]}"
    fi
  done
  if (( selected == 0 )); then
    hs_error 'SDL 暂无通过制品身份验证的下载链路，保留已下载字节。'
    return 1
  fi
  floor=$(( fastest / 2 < 32768 ? fastest / 2 : 32768 ))
  # 当所有链路都慢时，允许已验证的慢链路向前推进。
  (( best >= floor )) || floor=$(( best / 2 ))
  (( floor >= 1024 )) || floor=1024
  print -r -- "$selected_etag" > "$etag_file" || { hs_error 'Permission denied 或无法保存 SDL 断点标识。'; return 2; }
  hs_log "▶ SDL 下载链路：${HS_CLT_ROUTE_NAMES[selected]}，已取得 $bytes / $HS_CLT_SIZE 字节，接续下方速率与剩余时间。"
  hs_clt_curl "${HS_CLT_ROUTE_PROXIES[selected]}" --connect-timeout 20 \
    --continue-at - --speed-limit "$floor" --speed-time 45 --max-filesize "$HS_CLT_SIZE" \
    --header 'Accept-Encoding: identity' --header "If-Match: $selected_etag" \
    --output "$destination" -- "$HS_CLT_URL" 2>&1 | /usr/bin/tee -a "$HS_LOG"
  result=${pipestatus[1]}
  if (( result == 0 )) && [[ -f "$destination" ]] && [[ "$(/usr/bin/stat -f %z "$destination")" == "$HS_CLT_SIZE" ]]; then
    return 0
  fi
  case "$result" in
    23|26) hs_error 'Permission denied 或本地文件读写失败，请检查下载目录和可用磁盘。'; return "$result" ;;
    129|130|131|137|143) return "$result" ;;
  esac
  print -r -- "$selected_id" > "$failure_file" || { hs_error 'Permission denied 或无法保存下载链路状态。'; return 2; }
  hs_log "⚠ SDL 下载未完成（curl 退出码 $result）；保留断点，下一次重新测速选路。"
  (( result != 0 )) || result=1
  return "$result"
}

hs_download_clt_archive() {
  jobs_sdk_retry 'Harmony CLT 工具包下载' "$HS_LOG" hs_download_clt_archive_once "$@"
}

hs_publish_clt() {
  /usr/bin/osascript -l JavaScript - "$1" "$2" <<'JXA'
ObjC.import('Foundation');
function run(args) {
  var error = Ref();
  if (!$.NSFileManager.defaultManager.moveItemAtPathToPathError(args[0], args[1], error)) {
    throw Error('CLT 目录发布失败；不会覆盖或嵌入已有目录。');
  }
}
JXA
}

hs_cleanup_install() {
  if [[ -n "$HS_INSTALL_STAGE" && "$HS_INSTALL_STAGE" == "$HS_TOOLS_HOME"/.install.* && -d "$HS_INSTALL_STAGE" && ! -L "$HS_INSTALL_STAGE" ]]; then
    /bin/rm -rf -- "$HS_INSTALL_STAGE"
  fi
  HS_INSTALL_STAGE=""
}

hs_perform_clt_install() {
  local stage="$HS_INSTALL_STAGE" archive="${HARMONY_CLT_ARCHIVE:-}" root="" entry="" destination=""
  hs_resolve_clt_artifact "$archive" || return $?
  hs_log "📥 SDL 第三方免登录镜像：$HS_CLT_URL"
  hs_log "ℹ CLT $HS_CLT_VERSION；$HS_CLT_SIZE 字节；快照 SHA-256：$HS_CLT_SHA256"
  hs_log 'ℹ 该摘要固定 SDL 镜像内容，不代表已比对华为官方摘要；包内不含可启动的系统镜像。'
  if [[ -n "$archive" ]]; then
    [[ -f "$archive" ]] || { hs_error 'HARMONY_CLT_ARCHIVE 指定的文件不存在。'; return 1; }
    hs_log "ℹ 使用本地归档：$archive"
  else
    archive="$stage/tools.zip"
    hs_download_clt_archive "$archive" || return 1
  fi
  hs_validate_clt_archive "$archive" || return 1
  hs_log '✔ 工具包校验通过，正在解压依赖；这一步可能需要几分钟。'
  /bin/mkdir "$stage/extract" || return 1
  # macOS bsdtar 默认拒绝目录穿越及经符号链接写出解压根目录。
  /usr/bin/tar -xf "$archive" -C "$stage/extract" --no-same-owner --no-same-permissions || return 1
  root="$stage/extract/command-line-tools"
  [[ -d "$root" && ! -L "$root" && -x "$root/emulator/Emulator" && ! -L "$root/emulator/Emulator" && -f "$root/version.txt" ]] || {
    hs_error 'SDL 包缺少完整 Emulator 或版本文件，未安装。'; return 1
  }
  for entry in "$root"/**/*(ND@); do
    [[ "${entry:A}" == "${root:A}"/* ]] || { hs_error '工具包存在指向安装目录外的符号链接，未安装。'; return 1; }
  done
  HS_BIN="$root/emulator/Emulator"
  if (( HS_TOOLS_ONLY )); then
    [[ -d "$root/sdk/default/openharmony/ets" && -d "$root/sdk/default/openharmony/native" && -x "$root/sdk/default/openharmony/toolchains/hdc" ]] || {
      hs_error 'CLT 包缺少真机所需 OpenHarmony SDK，未安装。'; HS_BIN=""; return 1
    }
  else
    hs_check_capabilities || { HS_BIN=""; return 1; }
  fi
  destination="$HS_TOOLS_HOME/clt-$HS_CLT_VERSION-${${stage:t}#.install.}"
  hs_publish_clt "$root" "$destination" || { HS_BIN=""; return 1; }
  HS_BIN="$destination/emulator/Emulator"
  HARMONY_EMULATOR_BIN="$HS_BIN"
  hs_log "✔ SDL 工具依赖已安装并通过能力复检：$destination"
}

hs_install_clt() {
  setopt LOCAL_TRAPS
  local result=0
  trap 'hs_cleanup_install; return 130' INT TERM HUP
  [[ ! -L "$HS_TOOLS_HOME" && ( ! -e "$HS_TOOLS_HOME" || -d "$HS_TOOLS_HOME" ) ]] || { hs_error '工具安装根目录不是普通目录，停止。'; return 1; }
  /bin/mkdir -p "$HS_TOOLS_HOME" || return 1
  HS_INSTALL_STAGE="$(umask 077; /usr/bin/mktemp -d "$HS_TOOLS_HOME/.install.XXXXXX")" || return 1
  hs_perform_clt_install || result=$?
  hs_cleanup_install
  return "$result"
}

# 将用户选择保留在本次进程；路径只作为参数，不执行 shell 展开或命令。
hs_read_tool_location() {
  local location=""
  IFS= read -r "location?$(jobs_prompt_render '粘贴 DevEco .app / CLT 目录或 Emulator 文件路径（回车返回）：')" || return 130
  [[ -n "$location" ]] || return 0
  location="${(Q)location}"
  [[ "$location" != '~/'* ]] || location="$HOME/${location#\~/}"
  [[ "$location" == /* && "$location" != *[[:cntrl:]]* ]] || { hs_error '请输入现有的绝对路径；不会执行路径中的命令。'; return 1; }
  if [[ -d "$location" ]]; then
    HARMONY_EMULATOR_BIN=""
    DEVECO_STUDIO_HOME="$location"
    TOOL_HOME=""
  elif [[ -f "$location" && -x "$location" ]]; then
    HARMONY_EMULATOR_BIN="$location"
  else
    hs_error "路径不存在或不是可用工具：$location"
    return 1
  fi
}

# 显式工具路径有误时保留手动恢复入口；正常缺镜像直接走官方下载。
hs_preparation_prompt() {
  local answer="" result=0
  while true; do
    hs_log '━━━━━━━━━━ Harmony 环境准备 ━━━━━━━━━━'
    hs_log 'SDL 可免登录下载固定版本 CLT；华为官方下载中心需要本人账号登录。'
    jobs_fzf_menu 'Harmony 工具准备' child \
      $'install\t从 SDL 目录发现并验证 Mac ARM64 CLT（约 2 GB）' \
      $'locate\t指定已经安装 / 解压的 DevEco .app、CLT 或 Emulator' \
      $'official\t打开华为官方下载页（备选）' $'recheck\t准备完成，重新检查并继续' || return $?
    answer="${JOBS_FZF_SELECTED%%$'\t'*}"
    case "$answer" in
      install) hs_install_clt || return $?; return 0 ;;
      locate)
        result=0
        hs_read_tool_location || result=$?
        (( result != 130 )) || return 130
        (( result != 0 )) || return 0
        ;;
      official) /usr/bin/open "$HS_DOWNLOAD_URL" || hs_log "⚠ 自动打开失败，请访问：$HS_DOWNLOAD_URL" ;;
      recheck) return 0 ;;
      *) return 2 ;;
    esac
  done
}

hs_prepare_environment() {
  local result=0
  while true; do
    result=0
    hs_find_emulator || result=$?
    if (( result != 0 )); then
      (( ! HS_CHECK )) || return "$result"
      if (( HS_CAN_BOOTSTRAP )); then
        hs_install_clt || return $?
        continue
      fi
      hs_preparation_prompt tools || return $?
      continue
    fi
    hs_log "ℹ 已确认官方兼容工具能力：$HS_BIN"
    hs_query_state || return $?
    # --check 如实报告数量；只有交互创建 / 准备需要等待镜像就绪。
    (( ! HS_CHECK )) || return 0
    (( ${#HS_ROWS[@]} == 0 )) || return 0
    hs_install_image
    return $?
  done
}

# 真机只需要工具链；健康 SDK 不以模拟器的 -create 能力或系统镜像为前提。
hs_find_toolchain_root() {
  local candidate="${DEVECO_STUDIO_HOME:-${TOOL_HOME:-}}" sdk="" location="" selected=""
  local -a roots=() usable=()
  if [[ -n "$candidate" ]]; then
    [[ ! -d "$candidate/Contents" ]] || candidate+='/Contents'
    roots=("$candidate")
  else
    roots=(/Applications/DevEco*.app/Contents(N/) "$HOME"/Applications/DevEco*.app/Contents(N/) "$HS_TOOLS_HOME"/clt-*(N/))
  fi
  for location in "${roots[@]}"; do
    sdk="${OHOS_SDK_HOME:-${DEVECO_SDK_HOME:-$location/sdk}/default/openharmony}"
    [[ -d "$sdk/ets" && -d "$sdk/native" && -x "$sdk/toolchains/hdc" ]] || continue
    usable+=("${location:A}")
  done
  (( ${#usable[@]} )) || return 3
  if (( ${#usable[@]} == 1 )); then
    HS_TOOLCHAIN_ROOT="${usable[1]}"
  else
    selected="$(hs_choose '选择鸿蒙工具链' "${usable[@]}")" || return $?
    (( ${usable[(Ie)$selected]} > 0 )) || return 2
    HS_TOOLCHAIN_ROOT="$selected"
  fi
}

hs_prepare_tools_only() {
  local result=0 installed=0 receipt="${JOBS_HARMONY_TOOLS_RECEIPT:-}" sdk=""
  HS_TOOLCHAIN_ROOT=""
  hs_find_toolchain_root || result=$?
  if (( result != 0 )); then
    (( result == 3 )) || return "$result"
    [[ -z "${DEVECO_STUDIO_HOME:-${TOOL_HOME:-}}${DEVECO_SDK_HOME:-}${OHOS_SDK_HOME:-}" ]] || { hs_error '指定工具目录缺少完整 SDK；保留显式选择，未安装另一套工具覆盖。'; return 1; }
    hs_install_clt || return $?
    HS_TOOLCHAIN_ROOT="${HS_BIN:h:h}"
    installed=1
  fi
  if (( installed )); then
    hs_review_licenses || return $?
  fi
  [[ "$HS_TOOLCHAIN_ROOT" == /* && "$HS_TOOLCHAIN_ROOT" != *[[:cntrl:]]* && -d "$HS_TOOLCHAIN_ROOT" ]] || return 1
  sdk="${OHOS_SDK_HOME:-${DEVECO_SDK_HOME:-$HS_TOOLCHAIN_ROOT/sdk}/default/openharmony}"
  [[ -d "$sdk/ets" && -d "$sdk/native" && -x "$sdk/toolchains/hdc" ]] || { hs_error '工具包没有完整的配套 OpenHarmony SDK，保留安装现场且未报告准备成功。'; return 1; }
  if [[ -n "$receipt" ]]; then
    [[ "$receipt" == /* && -f "$receipt" && ! -L "$receipt" && "$receipt" != *[[:cntrl:]]* ]] || { hs_error '工具链回执须为调用方已创建的普通文件。'; return 1; }
    print -r -- "$HS_TOOLCHAIN_ROOT" > "$receipt" || return 1
  fi
  hs_log "✔ 鸿蒙 CLT / SDK 工具已就绪：$HS_TOOLCHAIN_ROOT；未下载镜像、创建或启动设备。"
}

# 已展示原文并取得本次明确同意后，才调用官方接受命令；不在首屏隐含接受协议。
hs_review_licenses() {
  (( ! HS_LICENSES_CONFIRMED )) || return 0
  local directory="${HS_BIN:h}/agreement" file="" answer=""
  local -a files=("$directory/HarmonyOS_SDK_Agreement.txt" "$directory/HarmonyOS_Software_Service_Agreement.txt")
  for file in "${files[@]}"; do
    [[ -s "$file" && -r "$file" ]] || { hs_error "找不到可供阅读的官方许可：$file；未接受许可。"; return 1; }
  done
  for file in "${files[@]}"; do
    hs_log "━━━━━━━━━━ 官方许可原文：$file ━━━━━━━━━━"
    /bin/cat "$file" || return $?
    print
  done
  IFS= read -r "answer?$(jobs_prompt_render '阅读以上全部协议后，回车表示本人同意并继续；任意非空输入取消：')" || return 130
  [[ -z "$answer" ]] || return 130
  hs_run_command -license accept || return $?
  HS_LICENSES_CONFIRMED=1
}

hs_install_image() {
  local catalog="" parsed="" selected="" type="" version="" answer="" row="" found=0 result=0
  local proxy="${HARMONY_IMAGE_HTTP_PROXY:-}" port
  local -a available=() image_proxy_args=()
  if [[ -n "$proxy" ]]; then
    port="${proxy##*:}"
    if [[ ! "$proxy" =~ '^https?://([A-Za-z0-9_.-]+|\[[0-9A-Fa-f:]+\]):[0-9]{1,5}$' ||
      "$port" -lt 1 || "$port" -gt 65535 ]]; then
      hs_error 'HARMONY_IMAGE_HTTP_PROXY 须为带端口且不含凭据的 HTTP(S) 代理地址。'
      return 2
    fi
    image_proxy_args=(-http_proxy "$proxy")
    hs_log 'ℹ 华为在线镜像查询与下载使用本次显式代理。'
  else
    hs_log 'ℹ 华为在线镜像使用 Emulator 当前链路。'
  fi
  hs_log 'ℹ 没有本地 Release 镜像，正在读取官方可下载清单（最长 60 秒）…'
  catalog="$(jobs_sdk_retry 'Harmony 官方系统镜像清单' "$HS_LOG" hs_remote_catalog_once)" || return $?
  parsed="$(hs_json available "$catalog")" || { hs_error '官方可下载镜像清单解析失败，未下载或创建。'; return 1; }
  [[ -n "$parsed" ]] || { hs_error '官方没有返回可下载的 Release 镜像，请在 DevEco Device Manager 核对网络或账号要求。'; return 1; }
  available=("${(@f)parsed}")
  hs_pick_release '下载系统镜像（Release，可能数 GB）' 0 "${available[@]}" || return $?
  selected="$REPLY"
  (( ${available[(Ie)$selected]} )) || { hs_error '选择器返回了无效下载镜像。'; return 2; }
  type="${selected%%$'\t'*}"
  version="${${selected#*$'\t'}%%$'\t'*}"
  hs_log "📥 官方 Emulator 下载：$type / $version；目录沿用 DevEco 既有配置。"
  IFS= read -r "answer?$(jobs_prompt_render '回车下载此镜像；任意非空输入取消：')" || return 130
  [[ -z "$answer" ]] || return 130
  hs_review_licenses || return $?
  # 只在用户确认的新镜像安装中跳过重复确认；创建、启动均不使用 -force。
  jobs_sdk_retry "Harmony 系统镜像 ${type} / ${version}" "$HS_LOG" hs_install_image_once "$type" "$version" || result=$?
  if (( result != 0 )); then
    hs_log '下载已停止。请查看上方原始错误与日志；用户取消或明确环境错误不会继续下游。'
    return "$result"
  fi
  hs_query_state || return $?
  for row in "${HS_ROWS[@]}"; do
    if [[ "${row%%$'\t'*}" == "$type" && "${${row#*$'\t'}%%$'\t'*}" == "$version" ]]; then
      HS_PREFERRED_ROW="$row"
      found=1
      break
    fi
  done
  (( found )) || { hs_error '官方安装命令返回，但选中镜像仍未下载就绪；请查看上方许可、网络或账号提示。未创建，不循环复检。'; return 1; }
  hs_log "✔ 已验证下载镜像：$type / $version"
}

# 官方安装 exit 0 仍须看到精确镜像；缺失时继续获取，绝不创建未就绪设备。
hs_install_image_once() {
  local type="$1" version="$2" output="" parsed="" row=""
  hs_run_command -install -deviceType "$type" -osVersion "$version" -force "${image_proxy_args[@]}" || return $?
  output="$(hs_query_output -imageList -downloaded true)" || return $?
  parsed="$(hs_json images "$output")" || { hs_error 'invalid argument：本地镜像清单 JSON 无效。'; return 2; }
  for row in "${(@f)parsed}"; do
    if [[ "${row%%$'\t'*}" == "$type" && "${${row#*$'\t'}%%$'\t'*}" == "$version" ]]; then
      return 0
    fi
  done
  hs_log '⚠ SDK 获取未就绪：官方安装返回成功，但选定镜像尚未出现在本地清单；将继续获取。'
  return 1
}

# 远程清单输出供 JSON 解析；重试提示只走标准错误。
hs_remote_catalog_once() {
  local output="" result=0
  output="$(hs_query_output -imageList -downloaded false "${image_proxy_args[@]}" 2>&1)" || result=$?
  print -r -- "$output" >> "${HS_LOG:-/dev/null}"
  if (( result != 0 )); then
    print -u2 -r -- "$output"
    return "$result"
  fi
  if ! hs_json available "$output" >/dev/null 2>> "${HS_LOG:-/dev/null}"; then
    print -u2 -r -- "$output"
    hs_log '⚠ 官方远程清单尚未返回有效镜像 JSON，将继续获取。' >&2
    return 1
  fi
  print -r -- "$output"
}

# 只对 -help 只读探测设限；创建和启动保留官方交互，不施加该超时。
hs_probe_help() {
  local child_pid watchdog_pid result=0
  "$HS_BIN" -help &
  child_pid=$!
  ( /bin/sleep 15; kill -TERM "$child_pid" 2>/dev/null; /bin/sleep 1; kill -KILL "$child_pid" 2>/dev/null ) >/dev/null 2>&1 &
  watchdog_pid=$!
  wait "$child_pid" 2>/dev/null || result=$?
  kill -TERM "$watchdog_pid" 2>/dev/null
  wait "$watchdog_pid" 2>/dev/null
  (( result < 128 )) || print -u2 -r -- 'Emulator -help 超时或被终止（15 秒）。'
  return "$result"
}

hs_check_capabilities() {
  local help_text="" result=0
  help_text="$(hs_probe_help 2>&1)" || result=$?
  (( result == 0 )) || { hs_error "Emulator -help 失败，退出码 $result：$help_text"; return "$result"; }
  print -r -- "$help_text" | /usr/bin/grep -Eqi -- '(^|[^[:alnum:]_-])-create([^[:alnum:]_-]|$)' &&
    print -r -- "$help_text" | /usr/bin/grep -Eqi -- '(^|[^[:alnum:]_-])-imageList([^[:alnum:]_-]|$)' || {
      hs_error '当前工具未同时提供 -create 与 -imageList；请准备 DevEco Studio 6.1.0 Beta1+，不能用 Android emulator 替代。'
      return 1
    }
}

# 只解析官方 JSON 字段，拒绝畸形、控制字符和混入的日志；输入从不作为代码执行。
hs_json() {
  (( ${#2} <= 100000 )) || { hs_error 'CLI JSON 超过 100 KB，请在 DevEco Device Manager 检查。'; return 1; }
  /usr/bin/osascript -l JavaScript - "$@" <<'JAVASCRIPT'
ObjC.import('Foundation');
function run(argv) {
  var mode = argv[0], records = JSON.parse(argv[1]);
  if (mode !== 'images' && mode !== 'available' && records && !Array.isArray(records) && typeof records === 'object' && typeof records.name === 'string') records = [records];
  if (!Array.isArray(records)) throw new Error('Expected official JSON array for ' + mode);
  function text(value, field) {
    if (typeof value !== 'string' || !value || /[\u0000-\u001f\u007f-\u009f]/.test(value)) throw new Error('Invalid ' + field);
    return value;
  }
  var output = [], seen = Object.create(null);
  records.forEach(function(item) {
    if (!item || typeof item !== 'object' || Array.isArray(item)) throw new Error('Invalid record');
    var line;
    if (mode === 'images' || mode === 'available') {
      var type = text(item.deviceType, 'deviceType'), os = text(item.osVersion, 'osVersion');
      if (os.charAt(0) === '-') throw new Error('Invalid osVersion option');
      var software = text(item.SoftWareVersion, 'SoftWareVersion'), release = text(item.releaseType, 'releaseType');
      if (item.downloaded !== true && item.downloaded !== false && item.downloaded !== 'true' && item.downloaded !== 'false') throw new Error('Invalid downloaded');
      if (String(item.downloaded) !== (mode === 'images' ? 'true' : 'false') || release.toLowerCase() !== 'release') return;
      if (!/^(?:[A-Za-z][A-Za-z0-9_-]*|2in1(?: Foldable)?)$/i.test(type)) throw new Error('Invalid deviceType');
      line = type + '\t' + os + '\t' + software;
    } else if (mode === 'names') {
      line = text(item.name, 'name');
    } else if (mode === 'instancePath') {
      if (text(item.name, 'name') !== argv[2]) return;
      line = text(item.instancePath, 'instancePath');
    } else if (mode === 'connection') {
      if (text(item.name, 'name') !== argv[2]) return;
      var flatPort = item['hw.hdc.port'], nestedPort = item.hw && item.hw.hdc && item.hw.hdc.port;
      if (flatPort !== undefined && nestedPort !== undefined && String(flatPort) !== String(nestedPort)) throw new Error('Conflicting hw.hdc.port representations');
      var port = flatPort !== undefined ? flatPort : nestedPort;
      if (String(item.isRunning) !== 'true') {
        line = 'waiting';
      } else {
        var target = 'auto';
        if (port !== undefined && port !== 'notset') {
          if (!/^[0-9]+$/.test(String(port)) || Number(port) < 1 || Number(port) > 65535) throw new Error('Invalid hw.hdc.port');
          records.forEach(function(other) {
            if (other === item || String(other.isRunning) !== 'true') return;
            var otherPort = other['hw.hdc.port'] !== undefined ? other['hw.hdc.port'] : other.hw && other.hw.hdc && other.hw.hdc.port;
            if (Number(otherPort) === Number(port)) throw new Error('HDC port shared by multiple instances');
          });
          target = '127.0.0.1:' + Number(port);
        }
        var sdk = item.sdkPath === undefined || item.sdkPath === '' ? '' : text(item.sdkPath, 'sdkPath');
        line = target + '\t' + sdk + '\t' + text(item.instancePath, 'instancePath');
      }
    } else if (mode === 'verify') {
      var name = text(item.name, 'name');
      if (name !== argv[2]) return;
      if (text(item.deviceType, 'deviceType').toLowerCase() !== argv[3].toLowerCase()) throw new Error('Created deviceType differs');
      var flatVersion = item['os.osVersion'], nestedVersion = item.os && item.os.osVersion;
      if (flatVersion !== undefined && nestedVersion !== undefined && flatVersion !== nestedVersion) throw new Error('Conflicting os.osVersion representations');
      if (text(flatVersion !== undefined ? flatVersion : nestedVersion, 'os.osVersion') !== argv[4]) throw new Error('Created osVersion differs');
      line = name;
    } else throw new Error('Unknown mode');
    if (seen[line] && mode !== 'images' && mode !== 'available') throw new Error('Duplicate instance name');
    if (!seen[line]) output.push(line);
    seen[line] = true;
  });
  if ((mode === 'verify' || mode === 'instancePath' || mode === 'connection') && output.length !== 1) throw new Error('Created instance not uniquely listed');
  if (mode === 'images' || mode === 'available') output.sort(function(a, b) {
    var left = a.split('\t'), right = b.split('\t');
    var phone = Number(right[0].toLowerCase() === 'phone') - Number(left[0].toLowerCase() === 'phone');
    if (phone) return phone;
    if (left[0] !== right[0]) return left[0].localeCompare(right[0]);
    var av = left[1].match(/\d+/g) || [], bv = right[1].match(/\d+/g) || [];
    for (var i = 0; i < Math.max(av.length, bv.length); i++) {
      var delta = Number(bv[i] || 0) - Number(av[i] || 0);
      if (delta) return delta;
    }
    return a.localeCompare(b);
  });
  return output.join('\n');
}
JAVASCRIPT
}

hs_query_state() {
  local result=0 parsed=""
  HS_IMAGES="$(hs_query_output -imageList -downloaded true)" || result=$?
  (( result == 0 )) || { hs_error "Emulator -imageList 失败，退出码 $result。"; return "$result"; }
  parsed="$(hs_json images "$HS_IMAGES")" || { hs_error '镜像 JSON 无法按官方字段解析，未创建模拟器。'; return 1; }
  HS_ROWS=("${(@f)parsed}")
  [[ -n "$parsed" ]] || HS_ROWS=()
  result=0
  HS_INSTANCES="$(hs_query_output -list -details)" || result=$?
  (( result == 0 )) || { hs_error "Emulator -list -details 失败，退出码 $result。"; return "$result"; }
  parsed="$(hs_json names "$HS_INSTANCES")" || { hs_error '实例 JSON 无法按官方字段解析，停止以保护已有设备。'; return 1; }
  HS_NAMES=("${(@f)parsed}")
  [[ -n "$parsed" ]] || HS_NAMES=()
  hs_log "ℹ 已下载 Release 镜像：${#HS_ROWS[@]}；已有实例：${#HS_NAMES[@]}。"
}

# 6.1.1.200 实测空清单使用这两种非 JSON 响应；只接受退出码 0 与精确文案。
hs_query_output() {
  local output="" result=0
  output="$(hs_bounded_query "$@" 2>&1)" || result=$?
  if (( result != 0 )); then print -u2 -r -- "$output"; return "$result"; fi
  if [[ "$1" == '-imageList' && "$output" == 'No images matching the criteria were found.' ]]; then
    print -r -- '[]'
  elif [[ "$*" == '-list -details' && "$output" == '[Empty]' ]]; then
    print -r -- '[]'
  else
    print -r -- "$output"
  fi
}

hs_bounded_query() {
  local child_pid watchdog_pid result=0 started=$SECONDS
  "$HS_BIN" "$@" &
  child_pid=$!
  ( /bin/sleep 60; kill -TERM "$child_pid" 2>/dev/null; /bin/sleep 1; kill -KILL "$child_pid" 2>/dev/null ) >/dev/null 2>&1 &
  watchdog_pid=$!
  wait "$child_pid" 2>/dev/null || result=$?
  kill -TERM "$watchdog_pid" 2>/dev/null
  wait "$watchdog_pid" 2>/dev/null
  if (( result >= 128 && result != 130 && SECONDS - started >= 60 )); then
    print -u2 -r -- 'Emulator 查询超时或被终止（60 秒）。'
    result=124
  fi
  return "$result"
}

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
  local force=0 confirm_root=0 bindings='up:up,down:down,tab:down,shift-tab:up'
  [[ "$level" != confirm-root ]] || confirm_root=1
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
    [[ -n "$JOBS_FZF_QUERY" ]] || bindings+=',start:pos(2)'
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
    local queued_key='' remaining=64
    # 退页后必须重新按键，避免将离开页排队的回车交给上一页。
    if [[ -t 0 || -t 2 ]]; then
      while (( remaining-- > 0 )) && IFS= read -sk 1 -t 0.15 queued_key 2>/dev/null; do :; done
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
# 单层调用仅返回有效数据。
jobs_fzf_choose() {
  jobs_fzf_pick "$@" || return $?
  print -r -- "$JOBS_FZF_SELECTED"
}
# JOBS_FZF_REQUIRED_END

hs_choose() {
  local title="$1"
  shift
  jobs_fzf_choose "$title" confirm-child "$@"
}

# 命名页用独立键位，← 返回系统选择，避免把转义序列写入名称。
jobs_simulator_back_widget() {
    simulator_back=1
    BUFFER=''
    local pending_key='' remaining=64
    while (( remaining-- > 0 )) && IFS= read -sk 1 -t 0.15 pending_key 2>/dev/null; do
        :
    done
    zle accept-line
}
jobs_simulator_read_name() {
    local KEYTIMEOUT=30 sequence='' keymap=jobs-simulator-name
    local prompt="$1" answer='' simulator_back=0 rc=0
    if [[ -t 0 ]]; then
        zle -N jobs_simulator_back_widget || return 1
        bindkey -N "$keymap" emacs || { zle -D jobs_simulator_back_widget; return 1; }
        for sequence in $'\e[D' $'\eOD' $'\e\e[D' $'\e\eOD' $'\e[1;'{2..8}D; do
            bindkey -M "$keymap" "$sequence" jobs_simulator_back_widget || { rc=1; break; }
        done
        # vared 按可见列定位光标，颜色码不能占用列宽。
        prompt="${prompt//\%/%%}"
        if [[ -t 2 && "${JOBS_PLAIN_OUTPUT:-0}" != 1 ]] && jobs_prompt_color_ready; then
            prompt=$'%{\033[1;31m%}'"$prompt"$'%{\033[0m%}'
        fi
        (( rc != 0 )) || vared -e -M "$keymap" -m "$keymap" -p "$prompt" answer || rc=$?
        bindkey -D "$keymap"
        zle -D jobs_simulator_back_widget
        (( simulator_back )) && return 20
        (( rc == 0 )) || return 130
    else
        print -rn -- "$prompt" >&2
        IFS= read -r answer || return 130
    fi
    REPLY="$answer"
}

# 明确传入 --name 时沿用参数；交互输入始终在选好设备与系统后进行。
hs_choose_name() {
  local name_type="" base="" proposed="" answer="" suffix=1
  if [[ -z "$HS_NAME" ]]; then
    name_type="${HS_TYPE//[^a-zA-Z0-9]/_}"
    base="JobsHarmony_${name_type[1,24]}_$(/bin/date +%Y%m%d_%H%M%S)"
    proposed="$base"
    while hs_name_exists "$proposed" "${HS_NAMES[@]}"; do
      proposed="${base}_${suffix}"
      (( suffix += 1 ))
    done
    hs_plan_line 32 "机型：$HS_TYPE  系统：$HS_VERSION"
    while true; do
      jobs_simulator_read_name "模拟器名称（回车使用 ${proposed}，← 返回系统选择，Ctrl+C 取消）：" || return $?
      answer="${REPLY:-$proposed}"
      if ! hs_valid_name "$answer"; then
        hs_log '⚠ 名称以英文字母开头，仅含英文字母、数字、空格、下划线或加号，不能以空格结尾，最多 64 字符。'
      elif hs_name_exists "$answer" "${HS_NAMES[@]}"; then
        hs_log "⚠ 已有同名实例：$answer，请换名称。"
      else
        HS_NAME="$answer"
        return 0
      fi
    done
  fi
  hs_valid_name "$HS_NAME" || { hs_error '名称无效：须以英文字母开头，仅含英文字母、数字、空格、下划线或加号，不能以空格结尾，最长 64 字符，不支持连字符 -。未创建模拟器。'; return 2; }
  if hs_name_exists "$HS_NAME" "${HS_NAMES[@]}"; then
    hs_error "已有同名实例：$HS_NAME；不会覆盖。"
    return 1
  fi
}

# 直接使用镜像清单中的机型、版本与详细版本，始终分两页选择。
hs_pick_release() {
  local title="$1" resume_system="$2" row="" model="" selected="" result=0
  shift 2
  local -a rows=("$@") models=() versions=()
  for row in "${rows[@]}"; do models+=("${row%%$'\t'*}"); done
  models=("${(@u)models}")
  while true; do
    if (( ! resume_system )); then
      jobs_fzf_menu '选择鸿蒙机型' child "${models[@]}" || return $?
      HS_TYPE="$JOBS_FZF_SELECTED"
    fi
    resume_system=0
    versions=()
    for row in "${rows[@]}"; do
      [[ "${row%%$'\t'*}" != "$HS_TYPE" ]] || versions+=("${row#*$'\t'}")
    done
    result=0
    jobs_fzf_menu "$title" child "${versions[@]}" || result=$?
    (( result != 20 )) || continue
    (( result == 0 )) || return "$result"
    selected="$HS_TYPE"$'\t'"$JOBS_FZF_SELECTED"
    (( ${rows[(Ie)$selected]} )) || { hs_error '选择器返回了无效镜像。'; return 2; }
    HS_VERSION="${JOBS_FZF_SELECTED%%$'\t'*}"
    REPLY="$selected"
    return 0
  done
}

# 创建清单只在实际终端加色，日志使用相同的纯文本。
hs_plan_line() {
  local color="$1" text="$2"
  if [[ -t 1 ]] && jobs_prompt_color_ready; then
    printf '\033[%sm%s\033[0m\n' "$color" "$text"
  else
    print -r -- "$text"
  fi
  [[ -z "${HS_LOG:-}" ]] || print -r -- "$text" >> "$HS_LOG"
  return 0
}

hs_confirm_creation() {
  local action='创建模拟器'
  (( ! HS_START )) || action='创建并启动'
  hs_plan_line 32 '━━━━ 鸿蒙模拟器创建清单 ━━━━'
  hs_plan_line 32 "机型：$HS_TYPE"
  hs_plan_line 32 "系统：$HS_VERSION"
  hs_plan_line 32 "模拟器名：$HS_NAME"
  hs_plan_line 33 "来源：Huawei DevEco Emulator · $HS_BIN"
  hs_plan_line 33 '目标：DevEco 默认实例目录。只新增，不覆盖现有设备。'
  [[ -z "${HS_LOG:-}" ]] || hs_plan_line 33 "日志：$HS_LOG"
  (( ! HS_START )) || hs_plan_line 33 '启动前按提示阅读并确认许可，账号授权由本人完成。'
  jobs_fzf_pick '确认创建' confirm-child "$action" || return $?
  [[ "$JOBS_FZF_SELECTED" == "$action" ]] || return 130
}

# 只有创建前的菜单能触发回退，Emulator 返回相同退出码时也不重复创建。
hs_select_image() {
  local requested="${HS_NAME:-}" page=model result=0 selected=""
  (( ${#HS_ROWS[@]} )) || { hs_error '本地镜像清单为空，未创建模拟器。'; return 1; }
  if [[ -n "$HS_PREFERRED_ROW" ]]; then
    (( ${HS_ROWS[(Ie)$HS_PREFERRED_ROW]} )) || { hs_error '刚下载的镜像未通过本地复检。'; return 1; }
    HS_TYPE="${HS_PREFERRED_ROW%%$'\t'*}"
    selected="${HS_PREFERRED_ROW#*$'\t'}"
    HS_VERSION="${selected%%$'\t'*}"
    HS_PREFERRED_ROW=""
    page=name
  fi
  while true; do
    if [[ "$page" != name ]]; then
      local resume=0
      [[ "$page" != system ]] || resume=1
      hs_pick_release '选择已下载的鸿蒙系统（Release / 详细版本）' "$resume" "${HS_ROWS[@]}" || return $?
    fi
    HS_NAME="$requested"
    result=0
    hs_choose_name || result=$?
    if (( result == 20 )); then page=system; continue; fi
    (( result == 0 )) || return "$result"
    result=0
    hs_confirm_creation || result=$?
    (( result == 20 )) || return "$result"
    if [[ -n "$requested" ]]; then page=system; else page=name; fi
  done
}

# 返回自述时复用已检查的工具、日志和许可状态。
hs_reenter_intro() {
  local answer=""
  hs_show_intro
  while true; do
    IFS= read -r "answer?$(jobs_prompt_render '按回车继续，Ctrl+C 取消：')" || return 130
    [[ -z "$answer" ]] && return 0
  done
}


hs_initialize_log() {
  local directory=""
  umask 077
  directory="$(/usr/bin/mktemp -d "${${TMPDIR:-/tmp}%/}/JobsHarmonySimulator.XXXXXX")" || return 1
  HS_LOG="$directory/CreateHarmonySimulator.log"
  : > "$HS_LOG" || return 1
  hs_log "ℹ 日志：$HS_LOG"
}

# 保留 stdin 和原始退出码；-force 仅用于本人确认后的镜像安装。
hs_run_command() {
  local result=0
  "$HS_BIN" "$@" 2>&1 | /usr/bin/tee -a "$HS_LOG" || result=$?
  (( result == 0 )) || { hs_error "Emulator $1 失败，退出码 $result；保留现场，不删除实例。"; return "$result"; }
}

# 独立 CLT 的 SDK 与 emulator 同级；官方默认推导沿用 Studio 的 tools/emulator 层级，
# 会少一层。只为本次已核验的新实例补 sdkPath；不改全局配置或既有实例。
hs_bind_created_sdk() {
  local sdk="${HS_BIN:h:h}/sdk" directory="" config="" temporary="" line="" found_name=0 found_sdk=0
  [[ -x "$sdk/default/openharmony/toolchains/hdc" ]] || return 0
  directory="$(hs_json instancePath "$1" "$HS_NAME")" || return 1
  [[ "$directory" == /* && "${directory:t}" == "$HS_NAME" && -d "$directory" && ! -L "$directory" ]] || {
    hs_error '新实例路径无效，未写入 SDK 配置。'; return 1
  }
  config="$directory/config.ini"
  [[ -f "$config" && ! -L "$config" ]] || { hs_error '新实例 config.ini 不存在或是符号链接，未写入 SDK 配置。'; return 1; }
  while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line%$'\r'}"
    [[ "$line" != name=* ]] || { [[ "$line" == "name=$HS_NAME" ]] || return 1; (( found_name += 1 )); }
    if [[ "$line" == sdkPath=?* || "$line" == harmonyos.sdk.path=?* ]]; then found_sdk=1; fi
  done < "$config"
  (( found_name == 1 )) || { hs_error '新实例配置中的名称不一致，未写入 SDK 配置。'; return 1; }
  (( ! found_sdk )) || return 0
  temporary="$(/usr/bin/mktemp "$directory/.jobs-sdk.XXXXXX")" || return 1
  if /bin/cp -p "$config" "$temporary" && /usr/bin/awk '!/^sdkPath=\r?$/ && !/^harmonyos.sdk.path=\r?$/' "$config" > "$temporary" &&
      print -r -- "sdkPath=${sdk:A}" >> "$temporary" && /bin/mv -f "$temporary" "$config"; then
    hs_log "✔ 已为新实例配置 CLT SDK：${sdk:A}"
  else
    /bin/rm -f "$temporary"
    hs_error '写入新实例 SDK 路径失败；保留实例，未启动。'; return 1
  fi
}

# 仅向父运行器预建的空普通文件交接已由同实例 HDC 验证的精确目标。
hs_publish_created_device() (
  local created_file="${JOBS_FLUTTER_CREATED_DEVICE_FILE:-}" created_fd="" result=0
  [[ -n "$created_file" ]] || return 0
  if [[ ! -f "$created_file" || -L "$created_file" || -s "$created_file" || ! -O "$created_file" ]]; then
    hs_error "设备交接文件无效；须为本用户预建的空普通文件：$created_file"
    return 1
  fi
  if ! cd -- "${created_file:h}" || ! zmodload zsh/system || ! sysopen -w -o nofollow,nonblock -u created_fd "${created_file:t}"; then
    hs_error "无法打开设备交接文件：$created_file"
    return 1
  fi
  if [[ -f "/dev/fd/$created_fd" && ! -s "/dev/fd/$created_fd" && -O "/dev/fd/$created_fd" ]]; then
    print -r -- $'harmony\t'"$1" >&$created_fd || result=1
  else
    result=1
  fi
  exec {created_fd}>&-
  (( result == 0 )) || hs_error "设备交接失败；保留实例，请重新选择：$created_file"
  return "$result"
)
# SDK 仅来自该新实例元数据或配置；冲突时拒绝使用其它全局 HDC。
hs_created_instance_hdc() {
  local sdk="$1" directory="$2" config="" configured="" candidate="" line="" names=0
  if [[ "$directory" == /* && "${directory:t}" == "$HS_NAME" && -d "$directory" && ! -L "$directory" ]]; then
    config="$directory/config.ini"
    if [[ -f "$config" && ! -L "$config" ]]; then
      while IFS= read -r line || [[ -n "$line" ]]; do
        line="${line%$'\r'}"
        if [[ "$line" == name=* ]]; then
          [[ "$line" == "name=$HS_NAME" ]] || return 1
          (( names += 1 ))
        fi
        if [[ "$line" == sdkPath=?* || "$line" == harmonyos.sdk.path=?* ]]; then
          candidate="${line#*=}"
          [[ -z "$configured" || "$configured" == "$candidate" ]] || return 1
          configured="$candidate"
        fi
      done < "$config"
      (( names == 1 )) || return 1
    fi
  fi
  if [[ -n "$sdk" && -n "$configured" && "${sdk:A}" != "${configured:A}" ]]; then
    return 1
  fi
  [[ -n "$sdk" ]] || sdk="$configured"
  [[ "$sdk" == /* && "$sdk" != *[[:cntrl:]]* && -d "$sdk" ]] || return 1
  for candidate in "$sdk/default/openharmony/toolchains/hdc" "$sdk/openharmony/toolchains/hdc" "$sdk/toolchains/hdc" "$sdk/default/harmonyos/toolchains/hdc" "$sdk/harmonyos/toolchains/hdc"; do
    [[ ! -f "$candidate" || ! -x "$candidate" ]] || { print -r -- "$candidate"; return 0; }
  done
  return 1
}
# HDC 调用设短超时，未确认目标时不会写入自动运行回执。
hs_created_hdc_query() {
  local child_pid="" watchdog_pid="" result=0 started=$SECONDS
  "$@" &
  child_pid=$!
  ( /bin/sleep 10; kill -TERM "$child_pid" 2>/dev/null; /bin/sleep 1; kill -KILL "$child_pid" 2>/dev/null ) >/dev/null 2>&1 &
  watchdog_pid=$!
  wait "$child_pid" 2>/dev/null || result=$?
  kill -TERM "$watchdog_pid" 2>/dev/null
  wait "$watchdog_pid" 2>/dev/null
  if (( result >= 128 && result != 130 && SECONDS - started >= 10 )); then
    result=124
  fi
  return "$result"
}

# CLT 的自动分配端口可能只写在新实例自己的 QEMU 日志里。
hs_created_auto_target() {
  local directory="$1" launch_pid="$2" port="" qemu_log="$1/Log/qemu.log"
  local -a owner_filter=(-c /'^Emulator$'/)
  [[ "$directory" == /* && "${directory:t}" == "$HS_NAME" && ! -L "$directory" &&
     ! -L "$directory/Log" && -f "$qemu_log" && ! -L "$qemu_log" && -O "$qemu_log" ]] || return 1
  port="$(/usr/bin/tail -c 65536 -- "$qemu_log" |
    /usr/bin/awk '/listen bridge socket port [0-9]+$/ { port=$NF } END { print port }')" || return
  [[ "$port" == <-> && ${#port} -le 5 && "$port" -ge 1 && "$port" -le 65535 ]] || return 1
  [[ -z "$launch_pid" ]] || owner_filter=(-p "$launch_pid")
  /usr/sbin/lsof -nP -a "${owner_filter[@]}" -iTCP:"$port" -sTCP:LISTEN -Fn 2>/dev/null |
    /usr/bin/grep -Fxq "n127.0.0.1:$port" || return 1
  print -r -- "127.0.0.1:$port"
}

# 只等待本次新实例：官方端口、同实例 SDK 的 HDC 和父运行器的 Flutter 识别逐层核验。
hs_wait_and_publish_created_device() {
  [[ -n "${JOBS_FLUTTER_CREATED_DEVICE_FILE:-}" ]] || return 0
  local launch_pid="${1:-}" launch_log="${2:-${HS_LOG:-/dev/null}}"
  local limit="${JOBS_HARMONY_CREATED_DEVICE_WAIT_SECONDS:-240}" started=$SECONDS current="" connection="" identity="" remainder="" sdk="" directory="" hdc="" targets="" actual="" result=0 launch_status=0 next_connect=0
  [[ "$limit" == <-> ]] && (( limit <= 3600 )) || { hs_error '新设备等待时限无效。'; return 2; }
  hs_log "ℹ 等待新实例 $HS_NAME 的精确 HDC 目标（最多 ${limit} 秒）。"
  while true; do
    if [[ -n "$launch_pid" ]] && ! kill -0 "$launch_pid" 2>/dev/null; then
      wait "$launch_pid" || launch_status=$?
      launch_pid=""
      if (( launch_status != 0 )); then
        hs_error "Emulator -start 失败，退出码 $launch_status；保留已创建的实例。启动日志：$launch_log"
        return "$launch_status"
      fi
    fi
    result=0
    current="$(hs_query_output -list -details)" || result=$?
    case "$result" in 129|130|143) return "$result" ;; esac
    if (( result == 0 )); then
      connection="$(hs_json connection "$current" "$HS_NAME" 2>> "${HS_LOG:-/dev/null}")" || connection=""
      if [[ -n "$connection" && "$connection" != waiting ]]; then
        identity="${connection%%$'\t'*}"
        remainder="${connection#*$'\t'}"
        sdk="${remainder%%$'\t'*}"
        directory="${remainder#*$'\t'}"
        if [[ "$identity" == auto ]]; then
          identity="$(hs_created_auto_target "$directory" "$launch_pid")" || identity=""
        fi
        hdc="$(hs_created_instance_hdc "$sdk" "$directory")" || hdc=""
        if [[ -z "$hdc" ]]; then
          hs_log '⚠ 新实例已保留；未找到该实例 SDK 对应的 HDC 或 SDK 配置冲突，不自动选择其它设备。'
          return 0
        fi
        if [[ -n "$identity" ]]; then
          result=0
          targets="$(hs_created_hdc_query "$hdc" list targets 2>> "$launch_log")" || result=$?
          case "$result" in 129|130|143) return "$result" ;; esac
          if (( result == 0 )) && print -r -- "$targets" | /usr/bin/tr -d '\r' | /usr/bin/grep -Fxq -- "$identity"; then
            result=0
            actual="$(hs_created_hdc_query "$hdc" -t "$identity" shell param get ohos.qemu.hvd.name 2>> "$launch_log")" || result=$?
            case "$result" in 129|130|143) return "$result" ;; esac
            actual="$(print -r -- "$actual" | /usr/bin/sed -E 's/[[:space:]]+$//')"
            if (( result == 0 )) && [[ "$actual" == "$HS_NAME" ]]; then
              hs_log "✔ 已确认新实例 HDC 目标：$identity"
              hs_publish_created_device "$identity"
              return $?
            fi
          elif (( SECONDS >= next_connect )); then
            next_connect=$((SECONDS + 5))
            result=0
            hs_created_hdc_query "$hdc" tconn "$identity" >> "$launch_log" 2>&1 || result=$?
            case "$result" in 129|130|143) return "$result" ;; esac
          fi
        fi
      fi
    fi
    (( SECONDS - started < limit )) || break
    /bin/sleep 3
  done
  hs_log "⚠ 新实例已保留；尚未确认对应的 HDC 目标，不自动选择其它设备。启动日志：$launch_log"
  return 0
}

hs_create_and_verify() {
  local answer="" result=0 current="" parsed="" launch_log="" launch_pid=""
  # 确认后重新检查，避免覆盖同名实例。
  current="$(hs_query_output -list -details)" || return $?
  parsed="$(hs_json names "$current")" || return 1
  local -a latest_names=("${(@f)parsed}")
  if hs_name_exists "$HS_NAME" "${latest_names[@]}"; then
    hs_error "名称已被其它操作使用：$HS_NAME；停止，不覆盖。"
    return 1
  fi
  hs_run_command -create "$HS_NAME" -deviceType "$HS_TYPE" -osVersion "$HS_VERSION" || return $?
  current="$(hs_query_output -list -details)" || result=$?
  (( result == 0 )) || { hs_error "创建命令已返回，但实例复检失败（退出码 $result），请在 Device Manager 核对。"; return "$result"; }
  hs_json verify "$current" "$HS_NAME" "$HS_TYPE" "$HS_VERSION" >/dev/null || {
    hs_error '创建命令已返回，但未验证到名称、设备类型和系统版本一致的唯一实例；不启动、不删除。'
    return 1
  }
  hs_bind_created_sdk "$current" || return $?
  hs_log "✔ 已验证新建实例：$HS_NAME"
  if (( HS_START )); then
    hs_review_licenses || return $?
    hs_log 'ℹ 即将交给官方启动流程；如官方额外要求账号授权，请按官方提示完成。'
    if [[ -n "${JOBS_FLUTTER_CREATED_DEVICE_FILE:-}" ]]; then
      launch_log="$(/usr/bin/mktemp "${HS_LOG:h}/Emulator-start.XXXXXX")" || return
      hs_log "ℹ 模拟器启动日志：$launch_log"
      # 官方进程会运行到模拟器窗口关闭，集成入口通过 HDC 就绪继续。
      (
        cd -- "${launch_log:h}" || exit 1
        exec /usr/bin/nohup "$HS_BIN" -start "$HS_NAME"
      ) </dev/null > "$launch_log" 2>&1 &
      launch_pid=$!
      hs_wait_and_publish_created_device "$launch_pid" "$launch_log" || result=$?
      disown "$launch_pid" 2>/dev/null || true
      return "$result"
    fi
    hs_run_command -start "$HS_NAME" || return $?
    hs_log '✔ 官方启动命令已返回；最终启动状态请查看模拟器窗口与官方输出。'
  elif [[ -n "${JOBS_FLUTTER_CREATED_DEVICE_FILE:-}" ]]; then
    hs_log 'ℹ 新实例未请求启动，不回传 Flutter 自动运行目标。'
  fi
}

hs_dispatch() {
  setopt NO_NOMATCH PIPE_FAIL
  hs_parse "$@" || return $?
  if (( HS_HELP )); then hs_help; return 0; fi
  if (( ! HS_CHECK )) && [[ "$HS_TOOLS_ONLY" != 1 || "${JOBS_HARMONY_RUN_PREPARE:-0}" != 1 ]]; then
    [[ -t 0 ]] || { hs_error '请在可交互终端运行；无交互时只能使用 --check / --help。'; return 1; }
    local answer=""
    local jobs_intro_answer=""
    while true; do
        IFS= read -r "jobs_intro_answer?$(jobs_prompt_render '按回车继续，Ctrl+C 取消：')" || return 130
        [[ -z "$jobs_intro_answer" ]] && break
    done
  fi
  hs_check_host || return $?
  (( HS_CHECK )) || hs_initialize_log || return $?
  if (( HS_TOOLS_ONLY )); then
    hs_prepare_tools_only
    return $?
  fi
  local result=0
  while true; do
    result=0
    hs_prepare_environment || result=$?
    (( result == 20 )) || break
    [[ "${JOBS_FLUTTER_CREATE_AND_RUN:-0}" != 1 ]] || return 20
    hs_reenter_intro || return $?
  done
  if (( result == 130 )); then
    hs_log '已取消环境准备；未创建模拟器。'
    return 0
  fi
  (( result == 0 )) || return "$result"
  if (( HS_CHECK )); then
    hs_log '✔ 只读检查完成；未创建、启动或下载。'
    return 0
  fi
  if (( HS_PREPARE )); then
    hs_log '✔ 官方工具与已下载 Release 镜像已就绪；--prepare 已完成，未创建或启动模拟器。'
    return 0
  fi
  local requested_name="$HS_NAME"
  while true; do
    HS_NAME="$requested_name"
    result=0
    hs_select_image || result=$?
    if (( result == 20 )); then
      [[ "${JOBS_FLUTTER_CREATE_AND_RUN:-0}" != 1 ]] || return 20
      hs_reenter_intro || return $?
      continue
    fi
    (( result == 0 )) || return "$result"
    hs_create_and_verify
    return $?
  done
}

# 按当前已授权模式展示工具准备或模拟器创建自述。
show_script_intro_and_wait() {
  if (( ${argv[(Ie)--tools-only]} > 0 )); then
    local context_title="${JOBS_CONTEXT_MENU_TITLE:-━━━━━━━━━━ ${${(%):-%x}:t}｜鸿蒙真机运行工具准备 ━━━━━━━━━━}"
    unset JOBS_CONTEXT_MENU_TITLE
    hs_log "$context_title"
    hs_log '复用已有 CLT / SDK；缺少时下载固定摘要工具包，本人阅读官方许可后继续；不下载系统镜像或创建设备。'
    hs_clt_network_intro
  else
    hs_show_intro # 先说明用途、影响、平台要求和取消方式。
  fi
}
# 先说明本模式边界，再准备工具或选择与核验唯一实例。
main() {
  show_script_intro_and_wait "$@" # 保留 tools-only 模式与完整创建模式的原有确认。
  hs_dispatch "$@" # 只读检查或交互选择本地镜像，创建并核验唯一实例。
}

main "$@"
