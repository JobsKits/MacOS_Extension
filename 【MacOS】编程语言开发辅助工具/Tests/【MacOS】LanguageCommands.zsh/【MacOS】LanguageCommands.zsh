#!/bin/zsh -f
# 只在临时目录验证真实命令入口，禁止调用系统安装器。可按 Ctrl+C 停止。
# shell: zsh
typeset -r SCRIPT_DIR="${0:A:h}"
typeset -r EXECUTOR="$SCRIPT_DIR/../../Support/【MacOS】JobsLanguageTools.sh/【MacOS】JobsLanguageTools.sh"
typeset FIXTURE='' ROOT='' COUNT=0

# 从测试目录外调用脚本，核对真实退出码。
check_command() {
  local expected=$1 result
  shift
  /bin/zsh -f "$EXECUTOR" "$@" > "$FIXTURE/last.log" 2>&1
  result=$?
  if (( result != expected )); then
    print -u2 -r -- "应为 $expected，实际 $result · $*"
    cat "$FIXTURE/last.log" >&2
    return 1
  fi
  (( ++COUNT ))
}

# 先检查所有计划，再用工具桩覆盖执行和终止路径。
run_tests() {
  local language command
  local -A commands_by_kind=(
    rust 'doctor fetch check build release run test fmt clippy doc clean'
    java 'doctor deps build run test clean'
    go 'doctor deps build run test vet fmt tidy'
    cpp 'doctor configure build release run test clean'
    c 'doctor configure build release run test clean'
    ruby 'doctor deps check run test tasks'
    python 'doctor venv deps check run test build'
  )
  mkdir -p "$ROOT/src" "$FIXTURE/bin" || return
  touch "$ROOT"/{Cargo.toml,go.mod,Gemfile,requirements.txt,pom.xml} || return
  print 'project(Demo LANGUAGES C CXX)' > "$ROOT/CMakeLists.txt"
  for language in rust java go cpp c ruby python; do
    for command in ${=commands_by_kind[$language]}; do
      check_command 0 "$language-$command" "$ROOT" --plan || return
    done
    check_command 66 "$language-doctor" "$ROOT/src" --plan || return
  done
  check_command 64 'rust-run;date' "$ROOT" --plan || return
  check_command 64 python-clean "$ROOT" --plan || return
  check_command 66 rust-run "$ROOT/Cargo.toml" --plan || return
  check_command 130 rust-build "$ROOT" < /dev/null || return
  check_command 130 rust-clean "$ROOT" <<< '' || return
  print 'project(C)\n#[[enable_language(CXX)]]' > "$ROOT/CMakeLists.txt"
  check_command 66 cpp-run "$ROOT" --plan || return
  check_command 66 c-run "$ROOT" --plan || return
  print '#[=[\nproject(Foo LANGUAGES CXX)\nmain.c\n]=]\nproject(Bar DESCRIPTION C LANGUAGES NONE)' > "$ROOT/CMakeLists.txt"
  check_command 66 cpp-run "$ROOT" --plan || return
  check_command 66 c-run "$ROOT" --plan || return
  print 'project("lib#1" LANGUAGES C)' > "$ROOT/CMakeLists.txt"
  check_command 0 c-run "$ROOT" --plan || return
  touch "$ROOT/src/demo.CPP"
  check_command 0 cpp-run "$ROOT" --plan || return
  mv "$ROOT/pom.xml" "$ROOT/old-pom"
  print 'plugins { id("application") }' > "$ROOT/build.gradle.kts"
  check_command 0 java-build "$ROOT" --plan || return
  print 'plugins { id("com.android.application") }' > "$ROOT/build.gradle.kts"
  check_command 66 java-build "$ROOT" --plan || return
  print "println \"id 'java'\"" > "$ROOT/build.gradle.kts"
  check_command 66 java-build "$ROOT" --plan || return
  print 'val url = "https://example.org"; plugins { java }' > "$ROOT/build.gradle.kts"
  check_command 0 java-build "$ROOT" --plan || return

  # 工具桩禁止真实下载，记录业务是否发生，验证失败码透传和只重试准备阶段。
  export PATH="$FIXTURE/bin:/usr/bin:/bin" TRACE="$FIXTURE/calls" TMPDIR="$FIXTURE"
  cat > "$FIXTURE/bin/tool" <<'TOOL'
#!/bin/zsh -f
print -r -- "${0:t} $*" >> "$TRACE"
case "${0:t} $*" in
  "brew "*|"rustup "*) exit 98 ;;
  "cargo test") exit 37 ;;
  "python -I -c "*) [[ -z "$BAD_PREFIX" ]] || exit 41 ;;
  "python -m "*) exit 42 ;;
  "python -I -m build --version") [[ -z "$MISSING_BUILD" ]] || exit 1 ;;
  "rustc --version") [[ -z $BROKEN ]] || exit 42 ;;
  "gofmt ") [[ -n $BROKEN ]] || { /bin/cat; exit 0; } ;;
  "go version")
    if [[ -z "$READY" && ! -f "$TRACE.ready" ]]; then
      touch "$TRACE.ready"
      print 'connection reset'
      exit 2
    fi ;;
esac
print 'ok 1.0'
TOOL
  chmod +x "$FIXTURE/bin/tool"
  for command in cargo rustc rustup brew cc go gofmt java javac; do ln -s tool "$FIXTURE/bin/$command" || return; done
  touch "$ROOT/gradlew"
  check_command 1 java-doctor "$ROOT" <<< '' || return
  check_command 37 rust-test "$ROOT" <<< $'no\n \n' || return
  [[ $(grep -cx 'cargo test' "$TRACE") == 1 ]] || return 1
  BROKEN=1 check_command 1 rust-test "$ROOT" <<< '' || return
  [[ $(grep -cx 'cargo test' "$TRACE") == 1 ]] || return 1
  check_command 0 go-run "$ROOT" <<< '' || return
  [[ $(grep -cx 'go version' "$TRACE") == 2 && $(grep -cx 'go run .' "$TRACE") == 1 ]] || return 1
  check_command 0 go-doctor "$ROOT" <<< '' || return
  grep -Fq '✔ gofmt' "$FIXTURE/last.log" || return 1
  BROKEN=1 check_command 1 go-doctor "$ROOT" <<< '' || return
  grep -Fq '✖ gofmt' "$FIXTURE/last.log" && ! grep -q $'\033' "$FIXTURE/last.log" || return 1
  mkdir -p "$ROOT/.venv/bin" || return
  touch "$ROOT/.venv/pyvenv.cfg" "$ROOT/pip.py" "$ROOT/build.py"
  ln -s "$FIXTURE/bin/tool" "$ROOT/.venv/bin/python" || return
  BAD_PREFIX=1 check_command 1 python-doctor "$ROOT" <<< '' || return
  check_command 0 python-doctor "$ROOT" <<< '' || return
  check_command 0 python-check "$ROOT" <<< '' || return
  check_command 0 python-deps "$ROOT" <<< '' || return
  check_command 0 python-build "$ROOT" <<< '' || return
  MISSING_BUILD=1 check_command 1 python-build "$ROOT" <<< '' || return
  [[ $(grep -cx 'python -I -m build' "$TRACE") == 1 &&
     $(grep -cx 'python -I -m pip install build' "$TRACE") == 1 ]] || return 1
  ! grep -q '^brew ' "$TRACE" || return 1
  print "PASS $COUNT checks"
}

# 只回收本轮的临时工程。
main() {
  print '编程语言命令隔离测试 · 只操作临时工程，Ctrl+C 取消。' # 说明测试范围。
  FIXTURE="$(mktemp -d "${TMPDIR:-/tmp}/JobsCommands.XXXXXXXX")" || return 1 # 本轮独享目录。
  ROOT="$FIXTURE/中文 空格 & [项目]" # 验证原样路径。
  { run_tests } always { /usr/bin/find "$FIXTURE" -depth -delete } # 只回收本轮夹具。
}

main "$@"
