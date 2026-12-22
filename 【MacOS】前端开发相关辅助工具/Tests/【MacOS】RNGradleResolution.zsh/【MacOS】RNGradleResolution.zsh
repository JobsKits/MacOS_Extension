#!/bin/zsh
# 用临时工程模拟 Gradle 缓存缺口、系统代理、握手断开和不可重试的错误。

abort_test() {
  print -u2 -r -- "RN Gradle 夹具失败：$*"
  exit 1
}

fixture_proxy() {
  print -r -- 'HTTPSEnable : 1
HTTPSProxy : 127.0.0.1
HTTPSPort : 8123
ExceptionsList : <array> {
  0 : localhost,*.local
}'
}

fixture_probe() {
  print -r -- "$*" >>"$root/probes"
  print -r -- '<artifactId>kotlin-stdlib</artifactId>
200 1305 10000 0.13'
}

fixture_gradle() {
  local opts="$*" pass=0
  [[ "$1" == :app:dependencies && "$opts" == *--no-daemon* && "$3" == --init-script && -s "$4" ]] || return 86
  /usr/bin/grep -q CompileClasspath "$4" && /usr/bin/grep -q RuntimeClasspath "$4" || return 86
  if [[ "$opts" == *--offline* ]]; then
    case "$scenario" in
      warm) return 0 ;;
      broken) print 'Gradle DSL error'; return 44 ;;
      missing) print '\--- example:missing:2 FAILED'; return 0 ;;
      *) print 'No cached version available for offline mode.'; return 1 ;;
    esac
  fi
  print -r -- "$opts" >>"$root/calls"
  pass="$(/usr/bin/wc -l < "$root/calls")"
  case "$scenario" in
    reconnect)
      (( pass > 4 )) && return 0
      print -r -- 'Remote host terminated the handshake'
      return 1 ;;
    cancel) return 130 ;;
    cancel_wait) print 'Read timed out'; return 1 ;;
    auth) print 'status code 401, Connection reset'; return 42 ;;
    cert) print 'Remote host terminated the handshake: PKIX path building failed'; return 43 ;;
    missing) print '\--- example:missing:2 FAILED' ;;
  esac
  return 0
}

run_fixture() {
  local scenario="$1" expected="$2" count="$3" rc=0
  : > "$root/calls"
  : > "$root/probes"
  : > "$LOG"
  refresh_android_dependencies '解析 Android 依赖' :app:dependencies > "$root/output" 2>&1 || rc=$?
  (( rc == expected && $(/usr/bin/wc -l < "$root/calls") == count )) || {
    /bin/cat "$root/output" >&2
    abort_test "$scenario 退出码 $rc"
  }
  [[ "$(<"$LOG")" != *8123* ]] || abort_test '日志泄露代理信息'
  [[ -z "$(find "$root" -name 'jobs-frontend-gradle.*' -print -quit)" ]] || abort_test '未清理临时目录'
}

main() (
  setopt pipefail no_nomatch
  local support="${${(%):-%x}:A:h:h:h}/Support"
  local worker="$support/【MacOS】JobsFrontendTools.sh/【MacOS】JobsFrontendTools.sh" root
  [[ -f "$worker" ]] || worker="$support/JobsFrontendTools.sh"
  [[ -s "$worker" ]] || abort_test '找不到业务脚本'
  source <(/usr/bin/sed '/^main "\$@"/,$d' "$worker")
  root="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/JobsRNGradleTest.XXXXXXXX")" || exit 1
  trap 'cd /; /bin/rm -r -- "$root"' EXIT
  export HOME="$root" TMPDIR="$root" GRADLE_USER_HOME="$root/cache"
  unset HTTP_PROXY http_proxy HTTPS_PROXY https_proxy ALL_PROXY all_proxy NO_PROXY no_proxy
  unset JAVA_OPTS GRADLE_OPTS JAVA_TOOL_OPTIONS JDK_JAVA_OPTIONS _JAVA_OPTIONS
  PROJECT="$root/测试工程 RN"
  /bin/mkdir -p "$PROJECT/android" "$GRADLE_USER_HOME" && cd "$PROJECT/android" || exit 1
  KIND=rn ACTION=setup LOG="$root/log"
  GRADLE=(fixture_gradle)
  function /usr/sbin/scutil() { fixture_proxy; }
  function /usr/bin/curl() { fixture_probe "$@"; }
  function sleep() { [[ "$scenario" != cancel_wait ]]; }
  [[ "$(/usr/sbin/scutil --proxy)" == *'HTTPSPort : 8123'* && "$(/usr/bin/curl -V)" == *'10000 0.13'* ]] ||
    abort_test '未拦截系统代理和下载探针'
  run_fixture warm 0 0
  [[ ! -s "$root/probes" ]] || abort_test '命中缓存仍联网'
  run_fixture broken 44 0
  run_fixture reconnect 0 5
  [[ "$(sed -n '1p' "$root/calls")" == *'-Dhttps.proxyPort=8123'*'localhost|*.local'* &&
     "$(sed -n '2p' "$root/calls")" != *'-Dhttps.proxyPort='* ]] || abort_test '本机代理或备用路线不正确'
  run_fixture cancel 130 1
  run_fixture cancel_wait 130 1
  run_fixture auth 42 1
  run_fixture cert 43 1
  run_fixture missing 1 1
  HTTPS_PROXY='' run_fixture pinned 0 1
  [[ ! -s "$root/probes" && "$(<"$root/calls")" != *proxyPort* ]] || abort_test '覆盖显式空值'
  print 'systemProp.https.proxyHost=example.invalid' > "$GRADLE_USER_HOME/gradle.properties"
  run_fixture pinned 0 1
  [[ ! -s "$root/probes" && "$(<"$root/calls")" != *proxyPort* ]] || abort_test '覆盖 Gradle 代理'
  print 'RN Gradle 离线检查、代理继承、连续失败恢复、取消和故障分类回归通过。'
)

main "$@"
