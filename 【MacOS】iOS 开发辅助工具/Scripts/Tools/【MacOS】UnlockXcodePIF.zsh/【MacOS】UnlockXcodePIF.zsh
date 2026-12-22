#!/bin/zsh
# 脚本自述：定向结束所选 Xcode 的 GUI 构建服务，供 PIF 传输会话卡住时恢复。
# 先核对当前用户、Xcode 与服务身份，再由用户明确确认。使用 SIGTERM，保留项目数据。
# shell: zsh

pif_display() {
  local style="$1" line="$2"
  if [[ -t 1 && -n "${TERM:-}" && "$TERM" != dumb && -z "${NO_COLOR+x}" &&
        "${PLAIN_OUTPUT:-0}" != 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]]; then
    printf '\033[%sm%s\033[0m\n' "$style" "$line"
  else
    print -r -- "$line"
  fi
}

show_script_intro() {
  if [[ "${JOBS_CONTEXT_MENU_TITLE_SHOWN:-0}" != 1 ]]; then
    pif_display '1;32' "${JOBS_CONTEXT_MENU_TITLE:-🔓 PIF解锁}"
  fi
  pif_display '0;32' '1、用途：PIF 传输会话持续卡住时，定向结束所选 Xcode 的 GUI 构建服务。'
  pif_display '0;32' '2、影响：该服务可能用于同一个 Xcode 实例内的多个工程。请先停止正在进行的构建、测试和归档。'
  pif_display '0;32' '3、先检查进程，核对实际目标后再单独确认是否结束服务。'
  pif_display '0;32' '4、日志：确认后在系统临时目录建立本次操作日志。'
}

pif_error() {
  local message="$1"
  print -u2 -r -- "✖ $message"
  if [[ -n "${pif_log:-}" ]]; then
    print -r -- "✖ $message" >> "$pif_log"
  fi
}

pif_selected_developer_dir() {
  if [[ -n "${DEVELOPER_DIR:-}" ]]; then
    print -r -- "$DEVELOPER_DIR"
  else
    /usr/bin/xcode-select -p
  fi
}

resolve_xcode() {
  local selected="" bundle_id="" framework="" candidate="" executable=""
  selected="$(pif_selected_developer_dir)" || return 1
  [[ "$selected" == /* && "$selected" != *$'\n'* && "$selected" != *$'\r'* ]] || return 1
  selected="${selected:A}"
  [[ "$selected" != *.app ]] || selected="$selected/Contents/Developer"
  [[ "$selected" == *.app/Contents/Developer && -d "$selected" ]] || return 1
  xcode_app="${selected:h:h}"
  gui_executable="$xcode_app/Contents/MacOS/Xcode"
  [[ -f "$gui_executable" && -x "$gui_executable" && "${gui_executable:A}" == "$gui_executable" ]] || return 1
  bundle_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$xcode_app/Contents/Info.plist" 2>/dev/null)" || return 1
  [[ "$bundle_id" == com.apple.dt.Xcode ]] || return 1
  framework="$xcode_app/Contents/SharedFrameworks"
  for candidate in \
    "$framework/SwiftBuild.framework/PlugIns/SWBBuildService.bundle/Contents/MacOS/SWBBuildService" \
    "$framework/XCBuild.framework/PlugIns/XCBBuildService.bundle/Contents/MacOS/XCBBuildService" \
    "$framework/XCBuild.framework/XPCServices/XCBBuildService.xpc/Contents/MacOS/XCBBuildService"; do
    executable="${candidate:A}"
    if [[ "$executable" == "$xcode_app/Contents/"* && -f "$executable" && -x "$executable" ]]; then
      service_executables+=("$executable")
    fi
  done
  (( ${#service_executables} ))
}

# 使用实际可执行文件路径，避免把命令行参数或同名进程当成服务。
pif_process_snapshot() {
  LC_ALL=C /bin/ps -axww -o pid= -o ppid= -o ruid= -o uid= -o lstart= -o state= -o comm=
}

read_processes() {
  local snapshot="" pid="" parent="" real_uid="" effective_uid="" weekday=""
  local month="" day="" clock="" year="" state="" executable=""
  process_images=() process_parents=() process_identities=() process_states=() process_children=()
  snapshot="$(pif_process_snapshot)" || return 1
  while IFS=$' \t' builtin read -r pid parent real_uid effective_uid weekday month day clock year state executable; do
    [[ "$pid" == <-> && "$parent" == <-> && "$real_uid" == <-> && "$effective_uid" == <-> &&
       "$day" == <-> && "$clock" == <->:<->:<-> && "$year" == <-> && -n "$state" && -n "$executable" ]] || continue
    process_children[$parent]=1
    process_identities[$pid]="$real_uid $effective_uid $weekday $month $day $clock $year $executable"
    process_states[$pid]="$state"
    if [[ "$real_uid" == "$EUID" && "$effective_uid" == "$EUID" && "$state" != Z* ]]; then
      process_images[$pid]="$executable"
      process_parents[$pid]="$parent"
    fi
  done <<< "$snapshot"
  (( ${#process_identities} ))
}

find_gui_services() {
  local pid="" parent=""
  gui_services=()
  read_processes || return 1
  for pid in "${(@k)process_images}"; do
    (( pid > 1 )) || continue
    (( ${service_executables[(Ie)${process_images[$pid]}]} )) || continue
    parent="${process_parents[$pid]}"
    [[ "${process_images[$parent]:-}" == "$gui_executable" ]] || continue
    gui_services+=("$pid")
  done
  return 0
}

pif_terminate() {
  /bin/kill -TERM "$1"
}

pif_wait_tick() {
  /bin/sleep 0.25
}

# 读取针对已展示构建服务的空回车确认。
confirm_service() {
  local answer=""
  [[ -t 0 && -t 1 ]] || return 130
  pif_display '1;31' '确认结束上面列出的构建服务？直接按回车确认；输入任意字符后回车取消。'
  IFS= builtin read -r answer || return 130
  [[ -z "$answer" ]] || return 130
}

stop_confirmed_service() {
  local pid="$1" parent="$2" service_identity="$3" gui_identity="$4" attempt=0 output=""
  local signal_message="正在向 PID $1 发送 SIGTERM。"
  find_gui_services || { pif_error '确认后无法读取进程，已停止。'; return 1; }
  if (( ${#gui_services} != 1 )) ||
     [[ "${gui_services[1]}" != "$pid" || "${process_parents[$pid]:-}" != "$parent" ||
        "${process_identities[$pid]:-}" != "$service_identity" ||
        "${process_identities[$parent]:-}" != "$gui_identity" ||
        -n "${process_children[$pid]:-}" ]]; then
    pif_error '确认后候选、父进程或子任务已变化。本次未发送信号。'
    return 1
  fi
  print -r -- "$signal_message" >> "$pif_log" || { pif_error '无法写入操作日志，未发送信号。'; return 1; }
  print -r -- "$signal_message"
  if ! output="$(pif_terminate "$pid" 2>&1)"; then
    pif_error "SIGTERM 发送失败：$output"
    return 1
  fi
  for (( attempt = 0; attempt <= 20; attempt++ )); do
    read_processes || { pif_error 'SIGTERM 后无法读取进程，未能核实退出。'; return 1; }
    if [[ "${process_identities[$pid]:-}" != "$service_identity" || "${process_states[$pid]:-}" == Z* ]]; then
      print -r -- '✔ 原构建服务已退出。请在 Xcode 重试原操作，核对 PIF 错误是否消失。' | /usr/bin/tee -a "$pif_log"
      return 0
    fi
    if (( attempt < 20 )); then
      pif_wait_tick || return $?
    fi
  done
  pif_error '等待约 5 秒后原进程仍在运行。请保存工作并在 Xcode 内停止任务，必要时退出并重新打开 Xcode。'
  return 1
}

# read 的提示写到 stderr，读取前复位，重定向时只保留原文。
jobs_prompt_render() {
  if [[ -t 0 && -t 2 && -n "${TERM:-}" && "$TERM" != dumb && -z "${NO_COLOR+x}" &&
        "${PLAIN_OUTPUT:-0}" != 1 && "${JOBS_PLAIN_OUTPUT:-0}" != 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]] &&
     ! /usr/bin/env | LC_ALL=C /usr/bin/grep -iE '^(SOURCETREE|SOURCE_TREE)' >/dev/null; then
    printf '\033[1;31m%s\033[0m' "$1"
  else
    printf '%s' "$1"
  fi
}
main() {
  emulate -L zsh
  show_script_intro
  [[ -t 0 ]] || return 130
  local jobs_intro_answer=""
  while true; do
    IFS= read -r "jobs_intro_answer?$(jobs_prompt_render '按回车继续，Ctrl+C 取消：')" || return 130
    [[ -z "$jobs_intro_answer" ]] && break
  done
  local project="" xcode_app="" gui_executable="" pid="" parent="" pif_log=""
  local -a service_executables=() gui_services=()
  local -A process_images=() process_identities=() process_parents=() process_states=() process_children=()
  if (( $# != 1 )) || [[ "$1" != /* || ! -d "$1" || -L "$1" ]]; then
    pif_error '需要一个现有的绝对路径项目目录。'
    return 2
  fi
  project="${1:A}"
  local -a project_files=("$project"/*.xcodeproj(N/) "$project"/*.xcworkspace(N/))
  if (( ! ${#project_files} )); then
    pif_error '需要当前目录直接包含 Xcode 工程或工作区。'
    return 2
  fi
  if (( EUID == 0 || UID != EUID )); then
    pif_error '请以当前普通用户运行。'
    return 1
  fi
  resolve_xcode || { pif_error '无法核实当前所选 Xcode 及其内置构建服务。'; return 1; }
  find_gui_services || { pif_error '无法读取当前进程列表。'; return 1; }
  print -r -- "项目：${(q)project}"
  print -r -- "所选 Xcode：${(q)xcode_app}"
  case "${#gui_services}" in
    0) pif_error '未找到该 Xcode 的 GUI 构建服务。请检查 Xcode 窗口和命令行工具选择。'; return 1 ;;
    1) ;;
    *) pif_error "有多个可匹配的 GUI 构建服务（PID：${(j:, :)gui_services}）。请关闭其它 Xcode 实例后重试。"; return 1 ;;
  esac
  pid="${gui_services[1]}"
  parent="${process_parents[$pid]}"
  print -r -- "GUI Xcode PID：$parent"
  print -r -- "构建服务 PID：$pid；系统进程状态：${process_states[$pid]}"
  print -r -- "构建服务路径：${(q)process_images[$pid]}"
  if [[ -n "${process_children[$pid]:-}" ]]; then
    pif_error '构建服务仍有子进程。请先在 Xcode 停止构建、测试或归档。'
    return 1
  fi
  print -r -- '此检查无法通过系统进程状态确认 Xcode 内的任务是否已经停止。'
  confirm_service || { print -r -- '已取消，未发送信号。'; return 130; }
  pif_log="$(umask 077; /usr/bin/mktemp "${TMPDIR:-/tmp}/JobsXcodePIF.XXXXXXXX")" || {
    pif_error '无法创建本次操作日志，未发送信号。'
    return 1
  }
  print -r -- "日志：$pif_log"
  printf '项目：%s\nXcode：%s\nGUI PID：%s\n服务 PID：%s\n服务路径：%s\n' \
    "${(q)project}" "${(q)xcode_app}" "$parent" "$pid" "${(q)process_images[$pid]}" >> "$pif_log" || return 1
  stop_confirmed_service "$pid" "$parent" "${process_identities[$pid]}" "${process_identities[$parent]}"
}

main "$@"
