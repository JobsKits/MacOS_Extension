#!/bin/zsh
# JobsIOSTools 的终端设备选择与运行流程，由调度入口加载。

typeset -g IOS_FZF_BIN=''

# 独立入口和运行／打包里的新建动作共享同一个模拟器创建器。
ios_simulator_creator_path() {
  local flat="$IOS_TOOLS_DIR/CreateIOSSimulator.zsh"
  local wrapped="$IOS_TOOLS_DIR/【MacOS】CreateIOSSimulator.zsh/【MacOS】CreateIOSSimulator.zsh"
  if [[ -f "$flat" && ! -L "$flat" ]]; then
    print -r -- "$flat"
  elif [[ -f "$wrapped" && ! -L "$wrapped" ]]; then
    print -r -- "$wrapped"
  else
    print -u2 -r -- '✖ 缺少随包的 iOS 模拟器创建器。'
    return 1
  fi
}

ios_require_fzf() {
  local creator candidate version
  [[ -z "${IOS_FZF_BIN:-}" ]] || return 0
  creator="$(ios_simulator_creator_path)" || return $?
  candidate="$(/bin/zsh -f "$creator" --prepare-fzf)" || return $?
  if [[ "$candidate" != /* || "$candidate" == *$'\n'* || ! -x "$candidate" || -d "$candidate" ]]; then
    print -u2 -r -- '✖ 未获得通过健康体检的 fzf 可执行文件。'
    return 1
  fi
  version="$(/usr/bin/env -u FZF_DEFAULT_OPTS -u FZF_DEFAULT_OPTS_FILE -u FZF_DEFAULT_COMMAND "$candidate" --version)" || return $?
  print -u2 -r -- "✔ fzf 健康体检通过：${version%%$'\n'*}"
  typeset -g IOS_FZF_BIN="$candidate"
}

# 输出一条原始候选。20 返回上一级，21 无匹配，130 取消。
ios_choose() {
  local title="$1" level="$2" row output key="" record="" code=0 index=0
  local header='↑/↓ 选择，回车确认，← / Esc / Ctrl+C 取消'
  shift 2
  local -a choices=("$@") menu=()
  if (( ! ${#choices} )); then
    print -u2 -r -- '✖ 没有可供选择的项目。'
    return 21
  fi
  [[ "$level" != child ]] || header='↑/↓ 选择，回车确认，← 返回上一层，Esc / Ctrl+C 取消'
  for row in "${choices[@]}"; do
    if [[ -z "$row" || "$row" == *[$'\r\n']* ]]; then
      print -u2 -r -- '✖ 发现空白或跨行候选，无法安全匹配。'
      return 1
    fi
    (( index += 1 ))
    menu+=("$index"$'\t'"$row")
  done
  ios_require_fzf || return $?
  output="$(print -rl -- "${menu[@]}" | /usr/bin/env -u FZF_DEFAULT_OPTS -u FZF_DEFAULT_OPTS_FILE -u FZF_DEFAULT_COMMAND \
    "$IOS_FZF_BIN" --no-multi --no-sort --sync --print-query --layout=reverse --height=60% --border --delimiter=$'\t' \
    --with-nth=2.. --prompt="$title > " --header="$header" --expect=left,shift-left,alt-left,ctrl-left,alt-shift-left,ctrl-shift-left,ctrl-alt-left,ctrl-alt-shift-left \
    --bind='up:up,down:down,tab:down,shift-tab:up')" || code=$?
  # --print-query 使左键退出时仍能在无匹配的情况下识别返回。
  if [[ "$output" == *$'\n'* ]]; then
    output="${output#*$'\n'}"
    key="${output%%$'\n'*}"
    record="${output#*$'\n'}"
  fi
  if [[ "$key" == (left|shift-left|alt-left|ctrl-left|alt-shift-left|ctrl-shift-left|ctrl-alt-left|ctrl-alt-shift-left) ]]; then
    local queued_key=''
    # 退页后必须重新按键，避免将离开页排队的回车交给上一页。
    if [[ -t 0 || -t 2 ]]; then
      while IFS= read -sk 1 -t 0.15 queued_key 2>/dev/null; do :; done
    fi
    [[ "$level" != child ]] || return 20
    return 130
  fi
  case "$code" in
    0) ;;
    1) return 21 ;;
    129|130|143) return 130 ;;
    *)
      if [[ -t 2 && -n ${TERM:-} && $TERM != dumb && -z ${NO_COLOR+x} && ${PLAIN_OUTPUT:-0} != 1 && ${IS_SOURCETREE_RUNTIME:-0} != 1 ]] &&
          ! /usr/bin/env | LC_ALL=C /usr/bin/grep -iE '^(SOURCETREE|SOURCE_TREE)' >/dev/null; then
        printf '✖ fzf 选择失败，退出码 \033[1;31m%s\033[0m。\n' "$code" >&2
      else
        print -u2 -r -- "✖ fzf 选择失败，退出码 $code。"
      fi
      return "$code" ;;
  esac
  index="${record%%$'\t'*}"
  if [[ "$index" != <-> ]] || (( index < 1 || index > ${#choices} )) || [[ "$record" != "$index"$'\t'"${choices[index]}" ]]; then
    print -u2 -r -- '✖ fzf 未返回当前清单中的有效候选。'
    return 1
  fi
  print -r -- "${choices[index]}"
}

# 固定 Apple 工具入口，同时允许隔离回归替换本函数。
ios_xcrun() {
  /usr/bin/xcrun "$@"
}

ios_parse_device_rows() {
  /usr/bin/ruby -rjson -e '
    payload = JSON.parse(STDIN.read)
    kind = ARGV.fetch(0)
    identity = /\A(?:[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}|[0-9a-f]{8}-[0-9a-f]{16}|[0-9a-f]{40})\z/i
    states = { "Booted" => "已启动", "Shutdown" => "未启动", "Booting" => "正在启动", "Shutting Down" => "正在关闭", "ShuttingDown" => "正在关闭" }
    clean = ->(text) { text.to_s.gsub(/[[:cntrl:]]/, " ").strip }
    seen = {}
    row = lambda do |id, name, detail|
      next unless id.is_a?(String) && identity.match?(id) && !seen[id.downcase]
      seen[id.downcase] = true
      name = clean.call(name)
      puts [id, (name.empty? ? "未命名设备" : name), clean.call(detail)].join("\t")
    end
    if kind == "device"
      raise "无效的真机清单" unless payload.is_a?(Array)
      payload.each do |device|
        next unless device["platform"] == "com.apple.platform.iphoneos" &&
          device["simulator"] == false && device["available"] == true && device["ignored"] != true
        link = { "usb" => "有线", "network" => "无线" }.fetch(device["interface"], "已连接")
        detail = [device["modelName"], device["operatingSystemVersion"], link].compact.join(" · ")
        row.call(device["identifier"], device["name"], detail)
      end
    else
      devices = payload.fetch("devices")
      raise "无效的模拟器清单" unless devices.is_a?(Hash)
      devices.each do |runtime, entries|
        version = runtime[/\Acom\.apple\.CoreSimulator\.SimRuntime\.iOS-(\d+(?:-\d+)*)/, 1]
        next unless version
        entries.each do |device|
          next unless device["isAvailable"] == true
          detail = "iOS #{version.tr("-", ".")} · #{states.fetch(device["state"], "可用")}"
          row.call(device["udid"], device["name"], detail)
        end
      end
    end
  ' "$1"
}

ios_device_rows() {
  local kind="$1" data
  if [[ "$kind" == device ]]; then
    data="$(ios_xcrun xcdevice list --timeout 5)" || {
      print -u2 -r -- '✖ Xcode 无法读取 iOS 真机清单。'
      return 1
    }
  else
    data="$(ios_xcrun simctl list --json devices available)" || {
      print -u2 -r -- '✖ Xcode 无法读取 iOS 模拟器清单。'
      return 1
    }
  fi
  ios_parse_device_rows "$kind" <<< "$data"
}

ios_create_simulator() {
  local creator
  creator="$(ios_simulator_creator_path)" || return $?
  /usr/bin/env -u JOBS_FLUTTER_CREATE_AND_RUN -u JOBS_FLUTTER_CREATED_DEVICE_FILE \
    /bin/zsh -f "$creator"
}

# 创建器写入准确 UDID。回到菜单后重新读取实际注册的设备。
ios_create_simulator_for_workflow() (
  local creator receipt data id result=0
  creator="$(ios_simulator_creator_path)" || return $?
  receipt="$(/usr/bin/mktemp "${TMPDIR:-/tmp}/JobsIOSDevice.XXXXXXXX")" || return $?
  trap '/bin/rm -f -- "$receipt"' EXIT
  JOBS_FLUTTER_CREATE_AND_RUN=1 JOBS_FLUTTER_CREATED_DEVICE_FILE="$receipt" \
    /bin/zsh -f "$creator" >&2 || result=$?
  (( result == 0 )) || return "$result"
  [[ -s "$receipt" ]] || return 130
  data="$(<"$receipt")"
  id="${data#*$'\t'}"
  if [[ "$data" != ios$'\t'* || ! "$id" =~ '^[A-Fa-f0-9]{8}(-[A-Fa-f0-9]{4}){3}-[A-Fa-f0-9]{12}$' ]]; then
    print -u2 -r -- '✖ 创建器返回无效的设备标识。'
    return 1
  fi
  print -r -- "$id"
)

ios_choose_device_row() {
  local kind="$1" data="$2" choice code created_id row
  local -a rows
  while true; do
    rows=("${(@f)data}")
    [[ -n "$data" ]] || rows=()
    if [[ "$kind" == device ]] && (( ! ${#rows} )); then
      print -u2 -r -- '未发现可用的 iOS 真机。连接并解锁设备后可刷新。'
    fi
    rows+=('刷新设备')
    [[ "$kind" != simulator ]] || rows+=('新建 iOS 模拟器…')
    code=0
    if [[ "$kind" == simulator ]]; then
      choice="$(ios_choose '选择 iOS 模拟器' child "${rows[@]}")" || code=$?
    else
      choice="$(ios_choose '选择 iOS 真机' child "${rows[@]}")" || code=$?
    fi
    (( code != 21 )) || continue
    (( code == 0 )) || return "$code"
    case "$choice" in
      '刷新设备') data="$(ios_device_rows "$kind")" || return $? ;;
      '新建 iOS 模拟器…')
        code=0
        created_id="$(ios_create_simulator_for_workflow)" || code=$?
        (( code != 20 )) || continue
        (( code == 0 )) || return "$code"
        data="$(ios_device_rows simulator)" || return $?
        for row in "${(@f)data}"; do
          if [[ "${(U)${row%%$'\t'*}}" == "${(U)created_id}" ]]; then
            print -r -- "$row"
            return 0
          fi
        done
        print -u2 -r -- '✖ 新建模拟器尚未出现在当前 Xcode 的可用设备清单。'
        return 1
        ;;
      *) print -r -- "$choice"; return 0 ;;
    esac
  done
}

ios_choose_device() {
  local flow="$1" title='运行设备类型' kind choice row device_data code
  local -a modes
  ios_require_fzf || return $?
  [[ "$flow" != package ]] || title='打包设备类型'
  while true; do
    modes=('iOS 真机' 'iOS 模拟器')
    if [[ "$flow" == package ]]; then
      device_data="$(ios_device_rows device)" || return $?
      if [[ -z "$device_data" ]]; then
        modes=('iOS 模拟器')
        print -u2 -r -- '未发现可用的 iOS 真机，本次默认打包 iOS 模拟器。'
      fi
    fi
    code=0
    choice="$(ios_choose "$title" child "${modes[@]}")" || code=$?
    (( code != 21 )) || continue
    (( code == 0 )) || return "$code"
    if [[ "$choice" == 'iOS 真机' ]]; then
      kind=device
      [[ "$flow" == package ]] || device_data="$(ios_device_rows device)" || return $?
    else
      kind=simulator
      device_data="$(ios_device_rows simulator)" || return $?
    fi
    row="$(ios_choose_device_row "$kind" "$device_data")" || code=$?
    (( code != 20 )) || continue
    (( code == 0 )) || return "$code"
    typeset -g IOS_DEVICE_KIND="$kind" IOS_DEVICE_ID="${row%%$'\t'*}"
    row="${row#*$'\t'}"
    typeset -g IOS_DEVICE_NAME="${row%%$'\t'*}"
    return 0
  done
}

ios_open_simulator_ui() {
  local simctl_path developer app
  simctl_path="$(ios_xcrun --find simctl)" || return $?
  developer="${simctl_path%/usr/bin/simctl}"
  for app in "$developer/Applications/Simulator.app" "${developer:h}/Applications/Simulator.app" "${developer:h}/Applications/DeviceHub.app"; do
    if [[ -d "$app" ]]; then
      /usr/bin/open -a "$app"
      return $?
    fi
  done
  print -u2 -r -- '✖ 当前 Xcode 缺少 Simulator 或 Device Hub。'
  return 1
}

ios_install_and_launch() {
  local app="$1" bundle_id="$2"
  if [[ "$IOS_DEVICE_KIND" == simulator ]]; then
    ios_xcrun simctl bootstatus "$IOS_DEVICE_ID" -b || return $?
    ios_open_simulator_ui || return $?
    ios_xcrun simctl install "$IOS_DEVICE_ID" "$app" || return $?
    ios_xcrun simctl launch --terminate-running-process "$IOS_DEVICE_ID" "$bundle_id"
  else
    ios_xcrun devicectl device install app --device "$IOS_DEVICE_ID" "$app" || return $?
    ios_xcrun devicectl device process launch --device "$IOS_DEVICE_ID" --terminate-existing "$bundle_id"
  fi
}

ios_run_project() (
  local platform sdk settings app bundle_id
  local -a build_args
  ios_choose_device run || return $?
  if [[ "$IOS_DEVICE_KIND" == simulator ]]; then
    platform='iOS Simulator'
    sdk=iphonesimulator
  else
    platform=iOS
    sdk=iphoneos
    ios_xcrun devicectl device info details --device "$IOS_DEVICE_ID" --timeout 10 >/dev/null || return $?
  fi
  print -r -- "正在构建 $IOS_SCHEME 并运行到 $IOS_DEVICE_NAME（$IOS_DEVICE_ID）。"
  settings="$(/usr/bin/mktemp "${TMPDIR:-/tmp}/JobsIOSBuildSettings.XXXXXXXX")" || return $?
  trap '/bin/rm -f -- "$settings"' EXIT
  build_args=("${IOS_PROJECT_ARGS[@]}" -scheme "$IOS_SCHEME" -configuration Debug -sdk "$sdk"
    -destination "platform=$platform,id=$IOS_DEVICE_ID" -destination-timeout 10)
  ios_xcodebuild "${build_args[@]}" -showBuildSettings -json > "$settings" || return $?
  app="$(ios_app_path "$sdk" "$settings")" || return $?
  ios_xcodebuild "${build_args[@]}" build || return $?
  if [[ ! -d "$app" || ! -f "$app/Info.plist" ]]; then
    print -u2 -r -- '✖ 构建结束，但未找到可安装的 iOS App。'
    return 1
  fi
  bundle_id="$(/usr/bin/plutil -extract CFBundleIdentifier raw -o - -- "$app/Info.plist")" || return $?
  if [[ "$bundle_id" != [A-Za-z0-9]* || "$bundle_id" == *[^A-Za-z0-9.-]* ]]; then
    print -u2 -r -- '✖ 构建产物的 Bundle Identifier 无效。'
    return 1
  fi
  ios_install_and_launch "$app" "$bundle_id" || return $?
  print -r -- "✔ 已在 $IOS_DEVICE_NAME 启动 $bundle_id"
)
