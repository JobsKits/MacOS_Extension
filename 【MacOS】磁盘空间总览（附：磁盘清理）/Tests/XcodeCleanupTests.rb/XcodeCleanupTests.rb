#!/usr/bin/env ruby
# XcodeCleanupTests.rb | JobsDiskSpaceInfo
# Created by Jobs on 2026年11月15日，星期日.
# 只提取函数块，在临时 HOME 中验证；不运行真实 clean 或真实 simctl。
require 'minitest/autorun'
require 'tmpdir'
require 'fileutils'
require 'open3'
require 'pty'
require 'timeout'

class XcodeCleanupTests < Minitest::Test
  ROOT = File.expand_path('../..', __dir__)
  SCRIPT = File.join(ROOT, 'Scripts/【MacOS】清理磁盘空间.command/【MacOS】清理磁盘空间.command')
  ORIGINAL = File.expand_path('../../../JobsConfigOS/【MacOS】🌍JobsMacEnvVarConfigs/scripts/【MacOS】clean.command/【MacOS】clean.command', ROOT)
  BLOCK_RE = /^# BEGIN JOBS_XCODE_CLEANUP_PHASE\n.*?^# END JOBS_XCODE_CLEANUP_PHASE\n/m

  def setup
    @fixture = File.realpath(Dir.mktmpdir('JobsXcodeCleanupTests-'))
    @home = File.join(@fixture, 'home')
    @work = File.join(@fixture, 'work')
    FileUtils.mkdir_p([@home, @work, File.join(@home, '.Trash')])
    @block = File.read(SCRIPT)[BLOCK_RE]
  end

  def teardown
    FileUtils.remove_entry(@fixture)
  end

  def directory(relative)
    path = File.join(@home, relative)
    FileUtils.mkdir_p(path)
    File.write(File.join(path, 'data'), 'fixture')
    path
  end

  def run_zsh(body, environment = {})
    preamble = <<~'ZSH'
      setopt NO_NOMATCH PIPE_FAIL
      xwork="$JOBS_TEST_WORK"
      xcounter=0
      xsimctl=''
      xrecovery=''
      typeset -A xpaths=() xids=() xgroups=() xkinds=() xrefs=() xsizes=() xlabels=() xselected=()
    ZSH
    harness = File.join(@fixture, 'harness.zsh')
    File.write(harness, @block + preamble + body)
    Open3.capture3({ 'HOME' => @home, 'TMPDIR' => @fixture, 'JOBS_TEST_WORK' => @work }.merge(environment), '/bin/zsh', harness)
  end

  def test_both_inline_blocks_keep_path_protections_and_explicit_picker_keys
    original_block = File.read(ORIGINAL)[BLOCK_RE]
    [@block, original_block].each do |block|
      assert block
      assert_includes block, 'up:up,down:down,tab:down,shift-tab:up'
      assert_includes block, 'enter:transform:'
      assert_includes block, 'space:transform:'
    end
    %w[jobs_xcode_safe_path jobs_xcode_managed_path jobs_xcode_execute_path].each do |name|
      definition = /^#{name}\(\) \{\n.*?^\}\n/m
      assert_match definition, @block
      assert_equal @block[definition], original_block[definition], name
    end
  end

  # 保留工程发现、Git 忽略检查和两次复核，用记录代替最终删除。
  def run_developer_fixture(script, mode = '')
    source = File.read(script)
    @block = source[BLOCK_RE] + source[/^# BEGIN JOBS_DEVELOPER_CLEANUP_PHASE\n.*?^# END JOBS_DEVELOPER_CLEANUP_PHASE\n/m]
    run_zsh(<<~'ZSH', 'JOBS_SCAN_REPLY' => script == SCRIPT ? '' : 's', 'JOBS_TEST_MODE' => mode)
      unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_PREFIX
      JOBS_CLEAN_PROJECT_ROOTS="$HOME/Projects"
      /usr/bin/git -C "$JOBS_CLEAN_PROJECT_ROOTS" init -q || exit 80
      printf 'build/\n.build/\n' > "$JOBS_CLEAN_PROJECT_ROOTS/.gitignore" || exit 81
      jobs_developer_cache_rows() { :; }
      jobs_developer_open_paths() { :; }
      jobs_xcode_interactive() { :; }
      jobs_xcode_read() { REPLY="$JOBS_SCAN_REPLY"; }
      fzf() { [[ "$1" == --version ]]; }
      jobs_xcode_pick_group() {
        local i
        for i in "${(@k)xpaths}"; do xselected[$i]=1; done
      }
      jobs_clean_read_selection_review() {
        if [[ "$JOBS_TEST_MODE" == changed ]]; then
          print -n keep > "$HOME/Projects/普通/build/新增.p12"
        fi
      }
      jobs_xcode_execute_index() {
        print -r -- "EXECUTE ${xpaths[$1]}"
        [[ "$JOBS_TEST_MODE" != failed ]]
      }
      jobs_clean_developer_stage
    ZSH
  end

  def xcode_build(name)
    File.write(File.join(directory("Projects/#{name}/App.xcodeproj"), 'project.pbxproj'), '')
    directory("Projects/#{name}/build")
  end

  def test_developer_protection_is_excluded_before_selection_without_failure
    directory('Projects/依赖/.build/checkouts/swift-syntax/.git')
    File.write(File.join(@home, 'Projects/依赖/Package.swift'), '')
    File.write(File.join(xcode_build('发布'), '真机.ipa'), 'keep')
    File.write(File.join(xcode_build('签名'), '身份.P12'), 'keep')
    [SCRIPT, ORIGINAL].each do |script|
      out, err, status = run_developer_fixture(script)
      assert status.success?, out + err
      assert_includes out, '开发清理预览：0 项'
      %w[真机.ipa 身份.P12 checkouts/swift-syntax/.git].each { |marker| assert_includes err, marker }
      refute_includes out, 'EXECUTE'
    end
  end

  def test_developer_mixed_scope_late_change_and_execution_failure
    File.write(File.join(xcode_build('发布'), '真机.ipa'), 'keep')
    target = xcode_build('普通')
    [SCRIPT, ORIGINAL].each do |script|
      out, err, status = run_developer_fixture(script)
      assert status.success?, out + err
      assert_equal ["EXECUTE #{target}\n"], out.lines.grep(/^EXECUTE/)
      out, err, status = run_developer_fixture(script, 'failed')
      assert_equal 1, status.exitstatus, out + err
      assert_includes out, "EXECUTE #{target}"
      out, err, status = run_developer_fixture(script, 'changed')
      assert_equal 1, status.exitstatus, out + err
      refute_includes out, 'EXECUTE'
      assert_includes err, '新增.p12'
      assert_equal 'keep', File.read(File.join(target, '新增.p12'))
      File.unlink(File.join(target, '新增.p12'))
    end
  end

  # 使用真实 npm 目录层级，数据只存放在临时 HOME。
  def npm_residue(suffix, layout = 'index-v5')
    stage = File.join(@home, '.npm', ".JobsXcodeClean.#{suffix}")
    folder = File.join(stage, 'payload', layout, 'ab', 'cd')
    FileUtils.mkdir_p(folder)
    File.chmod(0700, stage)
    File.write(File.join(folder, 'a' * (layout == 'index-v5' ? 60 : 124)), 'fixture')
    stage
  end

  # 替换属主探针和两条 sudo 命令，真实保留选择、复检、隔离与失败回迁。
  def run_npm_stage(script, mode)
    source = File.read(script)
    @block = source[BLOCK_RE] + source[/^# BEGIN JOBS_DEVELOPER_CLEANUP_PHASE\n.*?^# END JOBS_DEVELOPER_CLEANUP_PHASE\n/m]
    @block.gsub!('/usr/bin/sudo ', 'jobs_test_sudo ')
    calls = File.join(@work, 'sudo-calls')
    File.write(calls, '')
    run_zsh(<<~'ZSH', 'SCAN_REPLY' => script == SCRIPT ? '' : 's', 'MODE' => mode)
      unset npm_config_cache NPM_CONFIG_CACHE GRADLE_USER_HOME PUB_CACHE
      JOBS_CLEAN_PROJECT_ROOTS="$HOME/unused"
      jobs_xcode_root_directory() {
        [[ "$MODE" == plain ]] || print -r -- "$1"
      }
      jobs_test_sudo() {
        print -r -- "$1" >> "$JOBS_TEST_WORK/sudo-calls"
        if [[ "$*" == -v ]]; then
          [[ "$MODE" != auth-failed ]] || return 1
          if [[ "$MODE" == changed ]]; then
            print keep > "$HOME/.npm/.JobsXcodeClean.Ab1234xy/payload/unexpected"
          fi
          return 0
        fi
        [[ "$1 $2 $3 $4" == '-n /bin/sh -p -c' && "$PWD" == "$HOME/.npm/.JobsXcodeClean."???????? ]] || return 79
        [[ "$MODE" != expired ]] || return 1
        if [[ "$MODE" == cwd ]]; then
          mkdir -p "$JOBS_TEST_WORK/other/payload" || return 1
          cd "$JOBS_TEST_WORK/other" || return 1
        fi
        shift
        "$@"
      }
      jobs_developer_open_paths() {
        if [[ "$MODE" == busy || ( "$MODE" == late-busy && -s "$JOBS_TEST_WORK/sudo-calls" ) ]]; then
          print -r -- "$HOME/.npm/.JobsXcodeClean.Ab1234xy"
        fi
      }
      jobs_xcode_interactive() { :; }
      jobs_xcode_read() {
        if [[ "$1" == *sudo* ]]; then
          [[ "$MODE" != eof ]] || return 1
          REPLY=YES
          [[ "$MODE" != decline ]] || REPLY=''
        else
          REPLY="$SCAN_REPLY"
        fi
      }
      fzf() { [[ "$1" == --version ]]; }
      jobs_xcode_pick_group() {
        local i=""
        for i in "${(@k)xpaths}"; do
          [[ "$MODE" != residues || "${xrefs[$i]}" == npm-residue ]] || continue
          xselected[$i]=1
        done
        return 0
      }
      jobs_clean_read_selection_review() {
        [[ "$MODE" != cancel ]] || return 2
        return 0
      }
      jobs_clean_developer_stage
    ZSH
  end

  # 两个旧目录可同时选中，只授权一次，正常缓存、伪造目录、链接及其它数据不受影响。
  def test_npm_residues_are_selected_independently_and_only_remove_verified_payloads
    current = directory('.npm/_cacache')
    extra = npm_residue('Invalid1')
    File.write(File.join(extra, 'keep'), 'keep')
    link = npm_residue('Symlink1')
    File.symlink(current, File.join(link, 'payload', 'extra'))
    shared = npm_residue('HardLink')
    File.link(File.join(current, 'data'), File.join(shared, 'payload', 'index-v5', 'ab', 'cd', 'b' * 60))
    wrong = npm_residue('Bad')
    [SCRIPT, ORIGINAL].each do |script|
      stages = [npm_residue('Ab1234xy'), npm_residue('Bc5678yz', 'content-v2/sha512')]
      out, err, status = run_npm_stage(script, 'residues')
      assert status.success?, out + err
      stages.each do |stage|
        assert_includes out, "npm 清理残留 |"
        refute File.exist?(stage), out + err
      end
      [current, extra, link, shared, wrong].each { |path| assert File.directory?(path) }
      assert_equal ['-v', '-n', '-n'],
                   File.readlines(File.join(@work, 'sudo-calls'), chomp: true)
    end
  end

  # 取消、认证失败、并发变化和过期均不得递归重试或留下嵌套隔离目录。
  def test_npm_residue_cancellation_and_failure_do_not_move_or_delete
    stage = npm_residue('Ab1234xy')
    [SCRIPT, ORIGINAL].each do |script|
      { 'cancel' => 0, 'decline' => 0, 'eof' => 130, 'auth-failed' => 1,
        'busy' => 1, 'late-busy' => 1, 'changed' => 1, 'cwd' => 1, 'expired' => 1 }.each do |mode, code|
        out, err, status = run_npm_stage(script, mode)
        assert_equal code, status.exitstatus, "#{mode}: #{out}#{err}"
        assert_equal [stage], Dir.glob(File.join(@home, '.npm/.JobsXcodeClean.*'))
        assert File.directory?(File.join(stage, 'payload'))
        calls = File.readlines(File.join(@work, 'sudo-calls'), chomp: true)
        assert_empty calls if %w[cancel decline eof busy].include?(mode)
        refute calls.include?('-n') unless %w[expired cwd].include?(mode)
        assert File.directory?(File.join(@work, 'other', 'payload')) if mode == 'cwd'
        FileUtils.rm_f(File.join(stage, 'payload', 'unexpected'))
      end
    end
  end

  # 新缓存的权限判断发生在移动前，非 root 目录不调用 sudo。
  def test_live_npm_cache_rollback_and_unprivileged_cleanup
    [SCRIPT, ORIGINAL].each do |script|
      current = directory('.npm/_cacache')
      out, err, status = run_npm_stage(script, 'expired')
      assert_equal 1, status.exitstatus, out + err
      assert File.file?(File.join(current, 'data'))
      assert_empty Dir.glob(File.join(@home, '.npm/.JobsXcodeClean.*'))
      out, err, status = run_npm_stage(script, 'plain')
      assert status.success?, out + err
      refute File.exist?(current)
      assert_empty File.read(File.join(@work, 'sudo-calls'))
    end
  end

  def test_xcode_lock_release_removes_only_compatibility_link
    out, err, status = run_zsh(<<~'ZSH')
      /bin/mkdir "$JOBS_TEST_WORK/含空格的 锁目录" || exit 79
      lock="$JOBS_TEST_WORK/含空格的 锁目录/JobsXcodeCleanup-${UID}.lock"
      (
        lock_identity="" fd=""
        jobs_xcode_acquire_lock "$lock" || exit 80
        [[ -n "$lock_identity" && -f "$lock" && "$lock" -ef "$lock.flock" ]] || exit 81
        jobs_xcode_release_lock "$lock" "$lock_identity" || exit 82
        [[ ! -e "$lock" && -f "$lock.flock" ]] || exit 83
        print -r -- "$lock_identity"
      ) || exit $?
      (
        lock_identity="" fd=""
        jobs_xcode_acquire_lock "$lock" || exit 84
        [[ -f "$lock" && "$lock" -ef "$lock.flock" ]] || exit 85
        jobs_xcode_release_lock "$lock" "$lock_identity" || exit 86
        print -r -- "$lock_identity"
      )
    ZSH
    assert status.success?, out + err
    identities = out.lines.map(&:chomp)
    assert_equal 2, identities.length
    refute_empty identities.first
    assert_equal identities.first, identities.last
  end

  def test_xcode_lock_conflict_and_recovery_after_unreleased_exit
    out, err, status = run_zsh(<<~'ZSH')
      lock="$JOBS_TEST_WORK/JobsXcodeCleanup-${UID}.lock"
      ready="$JOBS_TEST_WORK/owner.ready"
      release="$JOBS_TEST_WORK/owner.release"
      /usr/bin/mkfifo "$ready" "$release" || exit 80
      (
        lock_identity="" fd="" acquired=0
        jobs_xcode_acquire_lock "$lock" || acquired=$?
        print -r -- "$acquired" > "$ready"
        (( acquired == 0 )) || exit "$acquired"
        IFS= read -r unused < "$release"
        # 模拟未运行退出清理，但内核随子进程退出释放文件锁。
      ) &
      owner=$!
      IFS= read -r owner_status < "$ready" || exit 81
      [[ "$owner_status" == 0 ]] || { wait "$owner"; exit 82; }
      contender_status=0
      (
        lock_identity="" fd=""
        jobs_xcode_acquire_lock "$lock"
      ) || contender_status=$?
      print -r -- release > "$release"
      wait "$owner" || exit 83
      (( contender_status != 0 )) || exit 84
      [[ -f "$lock" && "$lock" -ef "$lock.flock" ]] || exit 85
      lock_identity="" fd=""
      jobs_xcode_acquire_lock "$lock" || exit 86
      jobs_xcode_release_lock "$lock" "$lock_identity" || exit 87
      [[ ! -e "$lock" && -f "$lock.flock" ]]
    ZSH
    assert status.success?, out + err
  end

  def test_xcode_lock_preserves_legacy_directory_and_unrelated_nodes
    out, err, status = run_zsh(<<~'ZSH')
      legacy="$JOBS_TEST_WORK/legacy.lock"
      ordinary="$JOBS_TEST_WORK/ordinary.lock"
      linked="$JOBS_TEST_WORK/linked.lock"
      /bin/mkdir "$legacy" || exit 80
      print -r -- keep > "$ordinary" || exit 81
      /bin/ln -s "$ordinary" "$linked.flock" || exit 82
      for lock in "$legacy" "$ordinary" "$linked"; do
        (
          lock_identity="" fd=""
          jobs_xcode_acquire_lock "$lock"
        ) && exit 83
      done
      [[ -d "$legacy" && ! -L "$legacy" && -L "$linked.flock" && ! -e "$linked" ]] || exit 84
      [[ "$(< "$ordinary")" == keep ]]
    ZSH
    assert status.success?, out + err
  end

  def test_xcode_lock_release_preserves_replacement_of_compatibility_link
    out, err, status = run_zsh(<<~'ZSH')
      lock="$JOBS_TEST_WORK/JobsXcodeCleanup-${UID}.lock"
      lock_identity="" fd=""
      jobs_xcode_acquire_lock "$lock" || exit 80
      /bin/mv "$lock" "$JOBS_TEST_WORK/original" || exit 81
      print -r -- keep > "$lock" || exit 82
      jobs_xcode_release_lock "$lock" "$lock_identity"
      [[ "$(< "$lock")" == keep && "$JOBS_TEST_WORK/original" -ef "$lock.flock" ]]
    ZSH
    assert status.success?, out + err
  end

  # 共用相同展示环境，核对独立脚本实际打印完整自述而非仅保留相同函数名。
  def complete_intro(script)
    source = File.read(script)
    raise 'missing main' if script == SCRIPT && !source.sub!(/^main "\$@"\s*\z/, '')
    definitions = File.join(@fixture, 'intro-definitions.zsh')
    File.write(definitions, source)
    harness = <<~'ZSH'
      JOBS_MAC_ENV_SOURCE_MODE=1
      source "$1"
      LOG_FILE="$JOBS_TEST_WORK/intro.log"
      jobs_clean_show_intro
    ZSH
    Open3.capture3({
      'HOME' => @home, 'TMPDIR' => @fixture, 'NO_COLOR' => '1', 'TERM' => 'dumb',
      'JOBS_TEST_WORK' => @work
    }, '/bin/zsh', '-c', harness, '--', definitions)
  end

  def test_both_mac_entries_describe_scope_and_their_own_scan_default
    outputs = [SCRIPT, ORIGINAL].map do |script|
      out, err, status = complete_intro(script)
      assert status.success?, "#{script}\n#{out}#{err}"
      %w[Xcode Android 鸿蒙 构建产物 npm zsh Spotlight Homebrew 用户缓存 YES 日志].each do |content|
        assert_includes out, content, script
      end
      assert_operator out.lines.size, :<=, 8
      refute_includes out, "\e["
      refute File.exist?(File.join(@work, 'intro.log')), '展示自述不得提前建立业务日志'
      out
    end
    assert_includes outputs.first.lines.first, '｜磁盘空间清理'
    assert_equal "clean - 磁盘空间清理\n", outputs.last.lines.first
    assert_includes outputs.first, '（回车扫描）'
    assert_includes outputs.last, '输入 s 后回车扫描，默认跳过'
    assert_equal(*outputs.map { |out| out.lines.drop(1).reject { |line| line.start_with?('开发工程') } })
  end

  # 用空目录与假工具验证独立入口。屏蔽调用后仍保留通用工程目录。
  def test_private_locations_are_optional_and_explicit_roots_take_priority
    [SCRIPT, ORIGINAL].each do |script|
      source = File.read(script).sub(/^main "\$@"\s*\z/, '')
      harness = <<~'ZSH'
        JOBS_MAC_ENV_SOURCE_MODE=1
        source "$1"
        unset DEVECO_STUDIO_HOME TOOL_HOME JOBS_CLEAN_PROJECT_ROOTS
        jobs_clean_confirm_start() { :; }
        jobs_clean_run_xcode_stage() { :; }
        jobs_clean_run_emulator_stage() { jobs_emulator_harmony_bins; }
        jobs_clean_run_developer_stage() { jobs_developer_roots; }
        show_script_intro_and_wait() { return 130; }
        jobs_developer_inventory() { jobs_developer_roots; }
        [[ -z "$2" ]] || JOBS_CLEAN_PROJECT_ROOTS="$2"
        jobs_clean_run_stages
        jobs_disk_clean_dispatch --scan-developer
      ZSH
      Dir.mktmpdir('不同 用户 ', @fixture) do |home|
        git = File.join(home, 'Documents/GitHub')
        generic = File.join(home, 'Projects')
        emulator = File.join(home, 'Library/Application Support/JobsHarmonySimulator/clt-test/emulator/Emulator')
        FileUtils.mkdir_p(generic)
        run = lambda do |text, override|
          definitions = File.join(home, '脚本 含空格.zsh')
          File.write(definitions, text)
          out, err, status = Open3.capture3({ 'HOME' => home, 'TMPDIR' => @fixture }, '/bin/zsh', '-f', '-c', harness, '--', definitions, override, chdir: '/')
          assert status.success?, err
          out.lines.map(&:chomp).select { |line| line.start_with?(home) }
        end
        assert_equal [generic, generic], run.call(source, '')
        FileUtils.mkdir_p([git, File.dirname(emulator)])
        File.write(emulator, "#!/bin/sh\nexit 1\n")
        File.chmod(0700, emulator)
        assert_equal [emulator, git, generic, git, generic], run.call(source, '')
        assert_equal [emulator, generic, generic], run.call(source, generic)
        disabled = source.sub(/^  jobs_clean_collect_private_paths .*$/, '')
        assert_equal [generic, generic], run.call(disabled, '')
        FileUtils.rmdir(git)
        File.symlink(generic, git)
        File.unlink(emulator)
        File.symlink('/bin/true', emulator)
        assert_equal [generic, generic], run.call(source, '')
      end
    end
  end

  # 保留两入口真实自述及读取，只替换已确认后的准备和清理动作。
  def run_intro_entrypoint(script, answer, extra_environment = {})
    source = File.read(script)
    raise 'missing main' if script == SCRIPT && !source.sub!(/^main "\$@"\s*\z/, '')
    definitions = File.join(@fixture, 'intro-entrypoint-definitions.zsh')
    File.write(definitions, source)
    harness = <<~'ZSH'
      JOBS_MAC_ENV_SOURCE_MODE=1
      source "$1"
      LOG_FILE="$JOBS_TEST_WORK/intro.log"
      clear() { return 0; }
      jobs_clean_xcode_stage() { print INTRO_TEST_XCODE; }
      jobs_clean_emulator_stage() { return 0; }
      jobs_clean_developer_stage() { return 0; }
      jobs_clean_prepare_runtime() { print INTRO_TEST_PREPARED; }
      clean() { print INTRO_TEST_CLEANED; }
      main
    ZSH
    transcript = +''
    result = nil
    environment = {
      'HOME' => @home, 'TMPDIR' => @fixture, 'NO_COLOR' => '1', 'TERM' => 'dumb',
      'JOBS_TEST_WORK' => @work
    }
    PTY.spawn(environment.merge(extra_environment), '/bin/zsh', '-c', harness, '--', definitions) do |reader, writer, pid|
      begin
        Timeout.timeout(5) do
          from_list = extra_environment['JOBS_LIST_PARENT_MENU'] == 'list'
          list_prompt = '按回车继续；← 返回功能菜单'.b
          intro_prompts = from_list ? [list_prompt] : ['阅读自述后按回车继续'.b, '已阅读清理自述，按回车继续'.b]
          until intro_prompts.any? { |prompt| transcript.include?(prompt) }
            transcript << reader.readpartial(8192)
          end
          unless answer.nil? || answer.empty? || answer.start_with?("\e")
            offset = transcript.bytesize
            writer.write(answer + "\n")
            until intro_prompts.any? { |prompt| transcript.b.index(prompt, offset) }
              transcript << reader.readpartial(8192)
            end
            refute_includes transcript, 'INTRO_TEST_XCODE'
            answer = ''
          end
          regular_offset = transcript.bytesize
          writer.write(answer.nil? ? "\u0004" : answer + "\n")
          if answer == ''
            regular_prompts = from_list ? [list_prompt] : ['确认执行上述常规清理？'.b, '是否继续常规清理？'.b]
            until regular_prompts.any? { |prompt| transcript.b.index(prompt, regular_offset) }
              transcript << reader.readpartial(8192)
            end
            writer.write("\n")
          end
          loop { transcript << reader.readpartial(8192) }
        end
      rescue EOFError, Errno::EIO
        # 真实确认结束后仅由命令替身输出执行标记。
      rescue Timeout::Error
        Process.kill('TERM', pid) rescue nil
        flunk '完整自述确认验证超时'
      ensure
        _, result = Process.wait2(pid)
      end
    end
    [transcript.force_encoding(Encoding::UTF_8), result]
  end

  def test_both_entrypoints_show_complete_intro_before_their_own_confirmation
    [[SCRIPT, ''], [ORIGINAL, '']].each do |script, answer|
      transcript, result = run_intro_entrypoint(script, answer)
      assert transcript.valid_encoding?, '自述输出必须保持 UTF-8'
      assert result.success?, "#{script}\n#{transcript}"
      assert_includes transcript, '可选清理', script
      assert_includes transcript, '分阶段确认范围', script
      assert_includes transcript, '大写 YES', script
      assert_equal 1, transcript.scan('INTRO_TEST_XCODE').length
      assert_equal 1, transcript.scan('INTRO_TEST_PREPARED').length
      assert_equal 1, transcript.scan('INTRO_TEST_CLEANED').length
      assert_operator transcript.index('分阶段确认范围'), :<, transcript.index('INTRO_TEST_XCODE')
      assert_operator transcript.index('INTRO_TEST_XCODE'), :<, transcript.index('INTRO_TEST_PREPARED')
    end
  end

  def test_menu_capacity_is_green_and_only_shown_once
    title = '💽 磁盘剩余：12.34 GB / 56.78 GB（21.73%）'
    out, status = run_intro_entrypoint(SCRIPT, '', 'JOBS_CONTEXT_MENU_TITLE' => title, 'NO_COLOR' => nil, 'TERM' => 'xterm-256color')
    assert status.success?, out
    assert_equal 1, out.scan(title).length
    assert_includes out, "\e[1;32m#{title}\e[0m"
    assert_includes out, "\e[0;32m可选清理"
  end

  def test_nonempty_reprompts_and_eof_cancels_before_scanning
    [SCRIPT, ORIGINAL].each do |script|
      ['YES', 'CANCEL', ' ', nil].each do |answer|
        transcript, result = run_intro_entrypoint(script, answer)
        if answer
          assert result.success?, transcript
          assert_equal 1, transcript.scan('INTRO_TEST_XCODE').length
          next
        end
        refute result.success?, transcript
        assert_includes transcript, '可选清理'
        assert_includes transcript, '分阶段确认范围'
        refute_includes transcript, 'INTRO_TEST_XCODE'
        refute_includes transcript, 'INTRO_TEST_PREPARED'
        refute_includes transcript, 'INTRO_TEST_CLEANED'
      end
    end
  end

  def test_list_parent_preserves_return_and_cancel_without_accepting_nonempty_input
    [["\e[D", 20], ["\e", 130], ['YES', 0], [' ', 0], ['', 0], [nil, 130]].each do |answer, expected|
      transcript, result = run_intro_entrypoint(ORIGINAL, answer, 'JOBS_LIST_PARENT_MENU' => 'list')
      assert_equal expected, result.exitstatus, transcript
      assert_equal expected.zero?, transcript.include?('INTRO_TEST_PREPARED'), transcript
      assert_equal expected.zero?, transcript.include?('INTRO_TEST_CLEANED'), transcript
    end
  end

  # 加载真实入口与阶段编排，只把实际清理和确认依赖替换为可核对记录。
  def run_entrypoint(script, entrypoint, overrides = '', environment = {}, stdin_data = '')
    source = File.read(script)
    if script == SCRIPT
      raise 'missing main' unless source.sub!(/^main "\$@"\s*\z/, '')
    end
    source = source.gsub('/usr/bin/xcrun --find simctl', 'false')
    definitions = File.join(@fixture, 'entrypoint-definitions.zsh')
    File.write(definitions, source)
    harness = <<~'ZSH'
      JOBS_MAC_ENV_SOURCE_MODE=1
      source "$1"
      LOG_FILE="$JOBS_TEST_WORK/flow.log"
      : > "$LOG_FILE"
      functions -c jobs_clean_xcode_stage jobs_test_actual_xcode_stage
      functions -c clean jobs_test_actual_clean
      jobs_clean_xcode_stage() {
        print -r -- xcode >> "$JOBS_TEST_WORK/calls"
        return "$JOBS_TEST_XCODE_CODE"
      }
      jobs_clean_confirm_start() { return 0; }
      jobs_clean_emulator_stage() { return 0; }
      jobs_clean_developer_stage() { return 0; }
      show_script_intro_and_wait() {
        print -r -- intro >> "$JOBS_TEST_WORK/calls"
        return "$JOBS_TEST_INTRO_CODE"
      }
      jobs_clean_prepare_runtime() {
        print -r -- prepare >> "$JOBS_TEST_WORK/calls"
        return "$JOBS_TEST_PREPARE_CODE"
      }
      clean() {
        print -r -- clean >> "$JOBS_TEST_WORK/calls"
        return "$JOBS_TEST_REGULAR_CODE"
      }
    ZSH
    environment = {
      'HOME' => @home, 'TMPDIR' => @fixture, 'NO_COLOR' => '1', 'TERM' => 'dumb',
      'JOBS_TEST_WORK' => @work, 'JOBS_TEST_XCODE_CODE' => '0',
      'JOBS_TEST_INTRO_CODE' => '0', 'JOBS_TEST_PREPARE_CODE' => '0',
      'JOBS_TEST_REGULAR_CODE' => '0'
    }.merge(environment)
    command = ['/bin/zsh', '-c', harness + overrides + "\n#{entrypoint}\n", '--', definitions]
    return yield(environment, command) if block_given?

    Open3.capture3(environment, *command, stdin_data: stdin_data)
  end

  # 两种独立入口和终端 source 入口共用同一组行为断言。
  def entrypoint_cases
    [[SCRIPT, 'main']] + terminal_entrypoint_cases
  end

  def terminal_entrypoint_cases
    [[ORIGINAL, 'main'], [ORIGINAL, 'jobs_clean_main']]
  end

  # 每次场景保留准确顺序，确保清理阶段只执行一次。
  def flow_calls
    path = File.join(@work, 'calls')
    File.exist?(path) ? File.readlines(path, chomp: true) : []
  end

  def test_xcode_failure_continues_regular_cleanup_and_keeps_final_failure
    entrypoint_cases.each do |script, entrypoint|
      [0, 1, 23].each do |xcode_code|
        FileUtils.rm_f(File.join(@work, 'calls'))
        out, err, status = run_entrypoint(script, entrypoint, '', 'JOBS_TEST_XCODE_CODE' => xcode_code.to_s)
        assert_equal xcode_code.zero?, status.success?, "#{script}:#{entrypoint} (#{xcode_code})\n#{out}#{err}"
        assert_equal %w[xcode intro prepare clean], flow_calls
      end
    end
  end

  def test_cancelled_xcode_stage_never_reaches_regular_confirmation_or_cleanup
    entrypoint_cases.each do |script, entrypoint|
      [129, 130, 143].each do |xcode_code|
        FileUtils.rm_f(File.join(@work, 'calls'))
        out, err, status = run_entrypoint(script, entrypoint, '', 'JOBS_TEST_XCODE_CODE' => xcode_code.to_s)
        assert_equal xcode_code, status.exitstatus, "#{script}:#{entrypoint}\n#{out}#{err}"
        assert_equal ['xcode'], flow_calls
      end
    end
  end

  def test_regular_confirmation_and_preparation_failures_stop_before_cleanup
    entrypoint_cases.each do |script, entrypoint|
      [['JOBS_TEST_INTRO_CODE', %w[xcode intro]], ['JOBS_TEST_PREPARE_CODE', %w[xcode intro prepare]]].each do |variable, expected|
        FileUtils.rm_f(File.join(@work, 'calls'))
        out, err, status = run_entrypoint(script, entrypoint, '', variable => '130')
        assert_equal 130, status.exitstatus, "#{script}:#{entrypoint}\n#{out}#{err}"
        assert_equal expected, flow_calls
      end
    end
  end

  def test_regular_failure_and_cancel_are_not_hidden_by_xcode_status
    entrypoint_cases.each do |script, entrypoint|
      [0, 1].each do |xcode_code|
        [1, 129, 130, 143].each do |regular_code|
          FileUtils.rm_f(File.join(@work, 'calls'))
          out, err, status = run_entrypoint(script, entrypoint, '', {
            'JOBS_TEST_XCODE_CODE' => xcode_code.to_s, 'JOBS_TEST_REGULAR_CODE' => regular_code.to_s
          })
          refute status.success?, "#{script}:#{entrypoint}\n#{out}#{err}"
          assert_equal regular_code, status.exitstatus, out + err if [129, 130, 143].include?(regular_code)
          assert_equal %w[xcode intro prepare clean], flow_calls
        end
      end
    end
  end

  def test_repeated_source_entry_resets_previous_xcode_failure
    out, err, status = run_entrypoint(ORIGINAL, 'jobs_clean_main', <<~'ZSH')
      JOBS_TEST_XCODE_CODE=1
      jobs_clean_main
      first_code=$?
      (( first_code != 0 )) || exit 80
      JOBS_TEST_XCODE_CODE=0
    ZSH
    assert status.success?, out + err
    assert_equal %w[xcode intro prepare clean xcode intro prepare clean], flow_calls
  end

  # 保留真实阶段和 builtin read，仅替换候选扫描、进程查询与删除动作。
  def selected_stage_overrides
    <<~'ZSH'
      functions -c jobs_test_actual_xcode_stage jobs_clean_xcode_stage
      fzf() { return 0; }
      jobs_xcode_interactive() { return 0; }
      jobs_xcode_scan() {
        print -r -- scan >> "$JOBS_TEST_WORK/calls"
        xpaths[1]="$HOME/Library/Developer/Xcode/DerivedData/fixture"
        xgroups[1]="${JOBS_TEST_GROUP:-DerivedData}"
        xsizes[1]=1
        xlabels[1]=fixture
        xkinds[1]=directory
      }
      jobs_xcode_snapshot() { return 0; }
      jobs_xcode_pick_group() { xselected[1]=1; return 0; }
      jobs_xcode_execute_path() {
        print -r -- xcode-delete >> "$JOBS_TEST_WORK/calls"
        return 0
      }
    ZSH
  end

  def test_final_return_executes_xcode_and_nonempty_input_skips_only_xcode
    entrypoint_cases.each do |script, entrypoint|
      ['', 'skip', 'YES', ' '].each do |answer|
        FileUtils.rm_f(File.join(@work, 'calls'))
        out, err, status = run_entrypoint(script, entrypoint, selected_stage_overrides, {}, "\n#{answer}\n")
        assert status.success?, "#{script}:#{entrypoint} #{answer.inspect}\n#{out}#{err}"
        expected = answer.empty? ? %w[scan xcode-delete intro prepare clean] : %w[scan intro prepare clean]
        assert_equal expected, flow_calls
      end
    end
  end

  def test_final_eof_cancels_whole_run_without_any_cleanup
    entrypoint_cases.each do |script, entrypoint|
      FileUtils.rm_f(File.join(@work, 'calls'))
      out, err, status = run_entrypoint(script, entrypoint, selected_stage_overrides, {}, "\n")
      assert_equal 130, status.exitstatus, "#{script}:#{entrypoint}\n#{out}#{err}"
      assert_equal ['scan'], flow_calls
    end
  end

  def test_final_left_reselects_without_executing_the_previous_xcode_plan
    overrides = selected_stage_overrides + <<~'ZSH'
      picker_round=0
      jobs_xcode_pick_group() {
        [[ "$1" == 'Device Support' ]] || return 0
        (( picker_round += 1 ))
        print -r -- "pick:$picker_round" >> "$JOBS_TEST_WORK/calls"
        (( picker_round == 1 )) && xselected[1]=1
        return 0
      }
    ZSH
    entrypoint_cases.each do |script, entrypoint|
      ["\e[D", "\eOD"].each do |left|
        FileUtils.rm_f(File.join(@work, 'calls'))
        out, err, status = run_entrypoint(script, entrypoint, overrides, {}, "\n#{left}\n")
        assert status.success?, "#{script}:#{entrypoint}\n#{out}#{err}"
        assert_equal %w[scan pick:1 pick:2 intro prepare clean], flow_calls
        assert_equal 1, (out + err).scan('← 返回重选').length, out + err
      end
    end
  end

  def test_escape_at_final_xcode_confirmation_cancels_the_whole_run
    entrypoint_cases.each do |script, entrypoint|
      FileUtils.rm_f(File.join(@work, 'calls'))
      out, err, status = run_entrypoint(script, entrypoint, selected_stage_overrides, {}, "\n\e")
      assert_equal 130, status.exitstatus, "#{script}:#{entrypoint}\n#{out}#{err}"
      assert_equal ['scan'], flow_calls
    end
  end

  def test_both_entries_clean_a_mixed_xcode_plan_with_the_ide_open
    overrides = <<~'ZSH'
      functions -c jobs_test_actual_xcode_stage jobs_clean_xcode_stage
      fzf() { return 0; }
      jobs_xcode_interactive() { return 0; }
      jobs_xcode_wait_for_exit() { print -r -- unexpected-process-wait >> "$JOBS_TEST_WORK/calls"; return 99; }
      jobs_xcode_pick_group() {
        local index=""
        for index in "${(@k)xpaths}"; do
          [[ "$1" == "${xgroups[$index]}" ]] || continue
          case "$1:${xpaths[$index]:t}" in
            'DerivedData:Project-picked 甲'|Archives:*.xcarchive) xselected[$index]=1 ;;
          esac
        done
        return 0
      }
    ZSH
    entrypoint_cases.each_with_index do |(script, entrypoint), run|
      target = directory('Library/Developer/Xcode/DerivedData/Project-picked 甲')
      unselected = directory('Library/Developer/Xcode/DerivedData/Project-keep')
      archive = directory("Library/Developer/Xcode/Archives/2026-11-25/App-#{run}.xcarchive")
      FileUtils.rm_f(File.join(@work, 'calls'))
      out, err, status = run_entrypoint(script, entrypoint, overrides, {}, "\n\n")
      assert status.success?, out + err
      assert_includes out, 'Xcode 和 iOS 模拟器可以保持打开'
      assert_equal %w[intro prepare clean], flow_calls
      refute File.exist?(target)
      refute File.exist?(archive)
      assert File.file?(File.join(unselected, 'data'))
      assert_equal 1, Dir.glob(File.join(@home, ".Trash/JobsXcodeClean-Archives.*/*-App-#{run}.xcarchive/data")).size
    end
  end

  def test_initial_stage_skip_does_not_scan_and_still_starts_regular_stage
    entrypoint_cases.each do |script, entrypoint|
      FileUtils.rm_f(File.join(@work, 'calls'))
      out, err, status = run_entrypoint(script, entrypoint, selected_stage_overrides, {}, "skip\n")
      assert status.success?, "#{script}:#{entrypoint}\n#{out}#{err}"
      assert_equal %w[intro prepare clean], flow_calls
    end
  end

  def test_successful_regular_cleanup_keeps_xcode_failure_visible_without_clearing_screen
    entrypoint_cases.each do |script, entrypoint|
      FileUtils.rm_f(File.join(@work, 'calls'))
      overrides = <<~'ZSH'
        functions -c jobs_test_actual_clean clean
        show_script_intro_and_wait() { JOBS_CLEAN_CONFIRMED=1; return 0; }
        for step in jobs_disk_clean_history jobs_clean_move_indexed_build_apps_to_trash jobs_clean_orphaned_simulators jobs_clean_unregister_non_macos_development_apps jobs_clean_refresh_application_lists jobs_clean_homebrew_cleanup jobs_clean_user_caches; do
          functions[$step]='print -r -- "${funcstack[1]}" >> "$JOBS_TEST_WORK/calls"; return 0'
        done
      ZSH
      out, err, status = run_entrypoint(script, entrypoint, overrides, 'JOBS_TEST_XCODE_CODE' => '1')
      refute status.success?, "#{script}:#{entrypoint}\n#{out}#{err}"
      assert_equal 9, flow_calls.length
      assert_equal %w[xcode prepare], flow_calls.first(2)
      refute_includes out + err, "\e[2J"
      refute_includes out + err, 'ClearScrollback'
      assert_includes File.read(File.join(@work, 'flow.log')), '清理阶段退出码：Xcode 1，Android／鸿蒙模拟器 0'
    end
  end

  def test_regular_terminal_intro_keeps_prior_xcode_failure_on_screen
    [0, 1].each do |xcode_code|
      transcript = +''
      result = nil
      harness = <<~'ZSH'
        JOBS_MAC_ENV_SOURCE_MODE=1
        source "$1"
        JOBS_CLEAN_XCODE_RESULT="$JOBS_TEST_XCODE_CODE"
        clear() { print CLEAR_CALLED; return 0; }
        print XCODE_ERROR_SENTINEL
        show_script_intro_and_wait
        exit $?
      ZSH
      environment = {
        'HOME' => @home, 'TMPDIR' => @fixture, 'NO_COLOR' => '1', 'TERM' => 'dumb',
        'JOBS_TEST_XCODE_CODE' => xcode_code.to_s
      }
      PTY.spawn(environment, '/bin/zsh', '-c', harness, '--', ORIGINAL) do |reader, writer, pid|
        begin
          Timeout.timeout(5) do
            transcript << reader.readpartial(8192) until transcript.include?('是否继续常规清理？'.b)
            writer.write("\n")
            loop { transcript << reader.readpartial(8192) }
          end
        rescue EOFError, Errno::EIO
          # 隔离终端在真实自述完成后关闭。
        rescue Timeout::Error
          Process.kill('TERM', pid) rescue nil
          flunk '常规自述验证超时'
        ensure
          _, result = Process.wait2(pid)
        end
      end
      assert result.success?, transcript
      assert_includes transcript, 'XCODE_ERROR_SENTINEL'
      refute_includes transcript, 'CLEAR_CALLED'
    end
  end

  def test_skip_and_eof_never_reach_scan_or_write
    [ ['skip', 0], ['eof', 130] ].each do |mode, expected|
      out, err, status = run_zsh(<<~'ZSH', 'JOBS_TEST_MODE' => mode)
        jobs_xcode_interactive() { return 0; }
        jobs_xcode_read() {
          [[ "$JOBS_TEST_MODE" != eof ]] || return 1
          REPLY=skip
        }
        jobs_xcode_scan() { print scan > "$JOBS_TEST_WORK/forbidden"; return 0; }
        jobs_clean_xcode_stage
        exit $?
      ZSH
      assert_equal expected, status.exitstatus, out + err
      refute File.exist?(File.join(@work, 'forbidden'))
      assert_empty Dir.glob(File.join(@fixture, 'JobsXcodeCleanup.*'))
    end
  end

  def test_six_groups_find_services_and_logs_and_keep_unrelated_caches_and_runtime
    directory('Library/Developer/Xcode/iOS DeviceSupport/18.0')
    directory('Library/Developer/Xcode/DerivedData/Project-abc')
    directory('Library/Developer/Xcode/Archives/2026-01-01/App.xcarchive')
    directory('Library/Developer/CoreSimulator/Caches/dyld/arm64/runtime-hash')
    directory('Library/Caches/com.apple.dt.Xcode/TestReport')
    directory('Library/Caches/com.apple.dt.Xcode.ITunesSoftwareService/fsCachedData')
    directory('Library/Logs/CoreSimulator')
    directory('Library/Caches/UnrelatedApp')
    directory('Library/Developer/CoreSimulator/Profiles/Runtimes/iOS.simruntime')
    out, err, status = run_zsh(<<~'ZSH')
      jobs_xcode_scan || exit $?
      (( xcounter == 7 )) || exit 80
      for index in ${(on)${(k)xpaths}}; do print -r -- "${xgroups[$index]}|${xpaths[$index]}"; done
    ZSH
    assert status.success?, out + err
    %w[Device\ Support DerivedData Archives Caches].each { |name| assert_includes out, name }
    assert_includes out, 'Library/Caches/com.apple.dt.Xcode'
    assert_includes out, 'Library/Logs/CoreSimulator'
    refute_includes out, 'UnrelatedApp'
    refute_includes out, '.simruntime'
  end

  def test_parent_symlink_and_nested_change_are_preserved
    target = directory('Library/Developer/Xcode/DerivedData/Project-abc')
    outside = File.join(@fixture, 'outside')
    FileUtils.mkdir_p(outside)
    File.symlink(outside, File.join(@home, 'link'))
    out, err, status = run_zsh(<<~'ZSH', 'JOBS_TEST_TARGET' => target)
      jobs_xcode_safe_path "$HOME/link/folder" && exit 81
      jobs_xcode_add DerivedData directory "$JOBS_TEST_TARGET" || exit $?
      [[ ! -e "$xwork/manifest-1" ]] || exit 84
      jobs_xcode_snapshot 1 || exit $?
      print changed > "$JOBS_TEST_TARGET/data"
      jobs_xcode_execute_path 1 && exit 82
      [[ -d "$JOBS_TEST_TARGET" ]] || exit 83
    ZSH
    assert status.success?, out + err
    assert_equal "changed\n", File.read(File.join(target, 'data'))
  end

  def derived_data_retry_overrides
    <<~'ZSH'
      functions -c jobs_test_actual_xcode_stage jobs_clean_xcode_stage
      functions -c jobs_clean_read_selection_review jobs_test_actual_selection_review
      functions -c jobs_xcode_retry_changed_derived_data jobs_test_actual_retry
      fzf() { return 0; }
      jobs_xcode_interactive() { return 0; }
      jobs_xcode_pick_group() {
        [[ "$1" != DerivedData ]] || xselected[1]=1
        return 0
      }
      jobs_test_replace_target() {
        /bin/mv "$JOBS_TEST_TARGET" "$JOBS_TEST_WORK/original" || return 1
        /bin/mkdir "$JOBS_TEST_TARGET" || return 1
        print -r -- 'replacement' > "$JOBS_TEST_TARGET/data"
      }
      jobs_xcode_retry_changed_derived_data() {
        if [[ "$JOBS_TEST_MODE" == replace-before-retry ]]; then
          jobs_test_replace_target || return 1
        fi
        jobs_test_actual_retry "$@"
      }
      jobs_clean_read_selection_review() {
        case "$1" in
          '确认仅执行以上 Xcode 范围？'*)
            case "$JOBS_TEST_MODE" in
              root-change)
                /bin/mkdir "$JOBS_TEST_TARGET/new-entry" "$JOBS_TEST_LATE_CANDIDATE" || return 1
                /usr/bin/touch -t 202401010000 "$JOBS_TEST_TARGET" || return 1
                ;;
              replace-before-cleanup) jobs_test_replace_target || return 1 ;;
              *)
                /bin/chmod 600 "$JOBS_TEST_TARGET/data" || return 1
                /bin/chmod 644 "$JOBS_TEST_TARGET/data" || return 1
                ;;
            esac
            ;;
          '继续清理以上 DerivedData？'*)
            [[ -f "$JOBS_TEST_TARGET/data" ]] || return 99
            if [[ "$JOBS_TEST_MODE" == change-again ]]; then
              print -r -- 'second change' > "$JOBS_TEST_TARGET/data" || return 1
            fi
            ;;
        esac
        jobs_test_actual_selection_review "$@"
      }
    ZSH
  end

  def test_changed_derived_data_requires_fresh_confirmation_and_reports_final_result
    scenarios = [
      ['confirm', "\n\n\n", 0, '内容或元数据已变化，保留'],
      ['root-change', "\n\n\n", 0, '目录元数据已变化，暂缓清理'],
      ['keep', "\n\nkeep\n", 1, '内容或元数据已变化，保留'],
      ['change-again', "\n\n\n", 1, '再次复检时仍有变化'],
      ['cancel-eof', "\n\n", 130, '终端输入已结束'],
      ['cancel-esc', "\n\n\e", 130, '收到 Esc'],
      ['cancel-interrupt', "\n\n\u0003", 130, '收到 Ctrl+C'],
      ['replace-before-cleanup', "\n\n", 1, '候选已变化，保留'],
      ['replace-before-retry', "\n\n", 1, '目录身份变化或无法重新核验']
    ]
    [[SCRIPT, 'main'], [ORIGINAL, 'main']].each do |script, entrypoint|
      scenarios.each do |mode, input, expected, diagnostic|
        FileUtils.rm_f(File.join(@work, 'calls'))
        target = directory('Library/Developer/Xcode/DerivedData/a-picked')
        unselected = directory('Library/Developer/Xcode/DerivedData/z-unselected')
        late_candidate = File.join(File.dirname(unselected), 'z-added-during-confirmation')
        environment = {
          'JOBS_TEST_TARGET' => target,
          'JOBS_TEST_MODE' => mode,
          'JOBS_TEST_LATE_CANDIDATE' => late_candidate
        }
        out, err, status = run_entrypoint(script, entrypoint, derived_data_retry_overrides, environment, input)
        assert_equal expected, status.exitstatus, "#{script}: #{mode}\n#{out}#{err}"
        assert_includes err, diagnostic
        refute_includes err, '是否重新扫描以上保留项？'
        replaced = mode.start_with?('replace-')
        assert_equal (replaced ? 0 : 1), err.scan('继续清理以上 DerivedData？').size
        refute_includes out, unselected
        if replaced
          assert_equal "replacement\n", File.read(File.join(target, 'data'))
          assert_equal 'fixture', File.read(File.join(@work, 'original', 'data'))
          FileUtils.remove_entry(File.join(@work, 'original'))
        end
        if mode == 'root-change'
          assert File.directory?(late_candidate)
          refute_includes out, late_candidate
          FileUtils.remove_entry(late_candidate)
        end
        assert_equal (expected != 0), File.directory?(target)
        assert File.file?(File.join(unselected, 'data'))
        assert_equal (expected == 130 ? [] : %w[intro prepare clean]), flow_calls
        FileUtils.remove_entry(target) if File.exist?(target)
      end
    end
  end

  def test_retry_ignores_enter_typed_before_the_derived_data_review
    overrides = derived_data_retry_overrides + <<~'ZSH'
      functions -c jobs_xcode_retry_changed_derived_data jobs_test_retry_after_wait
      jobs_xcode_retry_changed_derived_data() {
        print JOBS_TEST_RETRY_WAITING
        until [[ -f "$JOBS_TEST_WORK/allow-retry" ]]; do
          /bin/sleep 0.01
        done
        jobs_test_retry_after_wait "$@"
      }
    ZSH
    [[SCRIPT, 'main'], [ORIGINAL, 'main']].each do |script, entrypoint|
      target = directory('Library/Developer/Xcode/DerivedData/a-picked')
      marker = File.join(@work, 'allow-retry')
      transcript = +''
      result = nil
      run_entrypoint(script, entrypoint, overrides, 'JOBS_TEST_TARGET' => target) do |environment, command|
        PTY.spawn(environment, *command) do |reader, writer, pid|
          begin
            Timeout.timeout(8) do
              transcript << reader.readpartial(8192) until transcript.include?('是否进入 Xcode 清理？'.b)
              writer.write("\n")
              transcript << reader.readpartial(8192) until transcript.include?('确认仅执行以上 Xcode 范围？'.b)
              writer.write("\n")
              transcript << reader.readpartial(8192) until transcript.include?('JOBS_TEST_RETRY_WAITING')
              writer.write("\n")
              File.write(marker, '')
              transcript << reader.readpartial(8192) until transcript.include?('继续清理以上 DerivedData？'.b)
              writer.write("keep\n")
              loop { transcript << reader.readpartial(8192) }
            end
          rescue EOFError, Errno::EIO
            # 当前确认完成后，隔离终端关闭。
          rescue Timeout::Error
            Process.kill('TERM', pid) rescue nil
            flunk transcript.force_encoding(Encoding::UTF_8)
          ensure
            _, result = Process.wait2(pid)
          end
        end
      end
      assert_equal 1, result.exitstatus, transcript.force_encoding(Encoding::UTF_8)
      assert File.file?(File.join(target, 'data'))
      FileUtils.rm_f(marker)
    end
  end

  def test_selected_directory_is_deleted_and_archives_are_recoverable
    derived = directory('Library/Developer/Xcode/DerivedData/Project-abc')
    archive = directory('Library/Developer/Xcode/Archives/2026-01-01/App.xcarchive')
    out, err, status = run_zsh(<<~'ZSH', 'JOBS_TEST_DERIVED' => derived, 'JOBS_TEST_ARCHIVE' => archive)
      jobs_xcode_add DerivedData directory "$JOBS_TEST_DERIVED" || exit $?
      jobs_xcode_add Archives archive "$JOBS_TEST_ARCHIVE" || exit $?
      jobs_xcode_snapshot 1 && jobs_xcode_snapshot 2 || exit $?
      jobs_xcode_execute_path 1 || exit $?
      jobs_xcode_execute_path 2 || exit $?
      [[ -f "$xrecovery/2-App.xcarchive/data" ]] || exit 84
    ZSH
    assert status.success?, out + err
    refute File.exist?(derived)
    refute File.exist?(archive)
    assert_equal 1, Dir.glob(File.join(@home, '.Trash/JobsXcodeClean-Archives.*/2-App.xcarchive/data')).size
  end

  def test_unwritable_or_linked_archive_recovery_does_not_delete_source
    archive = directory('Library/Developer/Xcode/Archives/2026-01-01/App.xcarchive')
    FileUtils.remove_entry(File.join(@home, '.Trash'))
    File.symlink(@work, File.join(@home, '.Trash'))
    out, err, status = run_zsh(<<~'ZSH', 'JOBS_TEST_ARCHIVE' => archive)
      jobs_xcode_add Archives archive "$JOBS_TEST_ARCHIVE" || exit $?
      jobs_xcode_snapshot 1 || exit $?
      jobs_xcode_execute_path 1 && exit 85
      [[ -f "$JOBS_TEST_ARCHIVE/data" ]] || exit 86
    ZSH
    assert status.success?, out + err
    assert File.exist?(File.join(archive, 'data'))
  end

  def test_change_after_staging_is_restored_without_deleting_new_data
    target = directory('Library/Developer/Xcode/DerivedData/Project-abc')
    out, err, status = run_zsh(<<~'ZSH', 'JOBS_TEST_TARGET' => target)
      jobs_xcode_add DerivedData directory "$JOBS_TEST_TARGET" || exit $?
      jobs_xcode_snapshot 1 || exit $?
      functions[jobs_test_manifest]="${functions[jobs_xcode_manifest]}"
      jobs_xcode_manifest() {
        [[ "$1" != */payload ]] || print late-change > "$1/data"
        jobs_test_manifest "$@"
      }
      jobs_xcode_execute_path 1 && exit 87
      [[ -f "$JOBS_TEST_TARGET/data" ]] || exit 88
    ZSH
    assert status.success?, out + err
    assert_equal "late-change\n", File.read(File.join(target, 'data'))
  end

  # 用会从 Booted 转为 Shutdown 的夹具模拟用户在脚本外关闭设备。
  def protected_simulator_overrides
    <<~'ZSH'
      functions -c jobs_test_actual_xcode_stage jobs_clean_xcode_stage
      functions -c jobs_xcode_scan jobs_test_scan
      fzf() {
        [[ "$1" == --version ]] && return 0
        print -r -- pick >> "$JOBS_TEST_WORK/calls"
        /usr/bin/head -n 1
      }
      jobs_xcode_interactive() { return 0; }
      jobs_xcode_scan() {
        xsimctl=/bin/true
        jobs_test_scan
      }
      list_calls=0
      device_deleted=0
      jobs_xcode_simctl() {
        local set_path="$1" action="$2" state=Booted
        shift 2
        [[ "$set_path" == "$HOME/Library/Developer/CoreSimulator/Devices" ]] || return 92
        print -r -- "$action${1:+:$1}" >> "$JOBS_TEST_WORK/calls"
        case "$action" in
          list)
            (( list_calls += 1 ))
            (( list_calls < 2 )) || state="$JOBS_TEST_RESCANNED_STATE"
            if (( device_deleted )); then
              print -r -- '{"devices":{}}'
            else
              printf '{"devices":{"fixture":[{"udid":"%s","state":"%s","name":"Jobs Flutter 验收"}]}}\n' "$JOBS_TEST_UUID" "$state"
            fi
            ;;
          delete)
            (( list_calls == 3 )) && [[ "$JOBS_TEST_RESCANNED_STATE" == Shutdown && "$1" == "$JOBS_TEST_UUID" && $# == 1 ]] || return 91
            device_deleted=1
            ;;
          *) return 90 ;;
        esac
      }
    ZSH
  end

  def test_xcode_keeps_and_reports_running_simulators_without_cleanup
    uuid = '11111111-2222-3333-4444-555555555555'
    data_path = directory("Library/Developer/CoreSimulator/Devices/#{uuid}/data")
    environment = { 'JOBS_TEST_UUID' => uuid, 'JOBS_TEST_RESCANNED_STATE' => 'Shutting Down' }

    entrypoint_cases.each do |script, entrypoint|
      {
        "\n\n" => [0, %w[list:devices intro prepare clean]],
        "\nr\n\n" => [0, %w[list:devices list:devices intro prepare clean]],
        "\n" => [130, ['list:devices']]
      }.each do |input, (expected_code, expected_calls)|
        FileUtils.rm_f(File.join(@work, 'calls'))
        out, err, status = run_entrypoint(script, entrypoint, protected_simulator_overrides, environment, input)
        assert_equal expected_code, status.exitstatus, out + err
        assert_equal expected_calls, flow_calls
        assert_includes out + err, "保留正在运行或状态未稳定的设备：Jobs Flutter 验收 / #{uuid} [Booted] · Simulators"
        assert_includes out + err, '扫描时保留 1 个正在运行或状态未稳定的模拟器设备。'
        assert_includes out + err, '[Shutting Down]' if input.include?('r')
        refute_includes out, '确认仅执行以上 Xcode 范围？'
        assert_equal expected_code.zero?, (out + err).include?('Xcode：本轮保留了扫描时正在运行或状态未稳定的设备。')
        assert File.file?(File.join(data_path, 'data'))
      end
    end
  end

  def test_xcode_rescan_offers_shutdown_simulator_and_requires_fresh_confirmation
    uuid = '11111111-2222-3333-4444-555555555555'
    path = File.dirname(directory("Library/Developer/CoreSimulator/Devices/#{uuid}/data"))
    File.write(File.join(path, 'device.plist'), 'fixture')
    environment = { 'JOBS_TEST_UUID' => uuid, 'JOBS_TEST_RESCANNED_STATE' => 'Shutdown' }

    entrypoint_cases.each do |script, entrypoint|
      { "\nR\n\n" => true, "\nr\nkeep\n" => false }.each do |input, confirmed|
        FileUtils.rm_f(File.join(@work, 'calls'))
        out, err, status = run_entrypoint(script, entrypoint, protected_simulator_overrides, environment, input)
        assert status.success?, out + err
        expected_calls = %w[list:devices list:devices pick]
        expected_calls.concat(['list:devices', "delete:#{uuid}", 'list:devices']) if confirmed
        assert_equal expected_calls + %w[intro prepare clean], flow_calls, out + err
        assert_equal 1, (out + err).scan('保留正在运行或状态未稳定的设备').length
        refute_includes out + err, 'Xcode：本轮保留了扫描时正在运行或状态未稳定的设备。'
        assert_includes out, path
        assert_equal 2, out.scan('Xcode 预览完成').length
      end
    end
  end

  def test_simulator_deletes_only_the_selected_shutdown_device_and_never_stops_booted_one
    uuid = '11111111-2222-3333-4444-555555555555'
    path = directory("Library/Developer/CoreSimulator/Devices/#{uuid}")
    out, err, status = run_zsh(<<~'ZSH', 'JOBS_TEST_TARGET' => path, 'JOBS_TEST_UUID' => uuid)
      jobs_xcode_add Simulators simulator "$JOBS_TEST_TARGET" "$JOBS_TEST_UUID" fixture || exit $?
      jobs_xcode_snapshot 1 || exit $?
      JOBS_TEST_DEVICE_STATE=Booted
      jobs_xcode_simctl() {
        local set_path="$1" action="$2"
        shift 2
        case "$action" in
          list) print '{}';;
          shutdown)
            print -r -- "unexpected-shutdown:$1" >> "$JOBS_TEST_WORK/calls"
            return 90 ;;
          delete)
            [[ "$1" == "$JOBS_TEST_UUID" && $# == 1 && "$JOBS_TEST_DEVICE_STATE" == Shutdown ]] || return 91
            JOBS_TEST_DEVICE_STATE=Deleted
            print -r -- "delete:$1" >> "$JOBS_TEST_WORK/calls";;
          *) return 92;;
        esac
      }
      jobs_xcode_device_rows() {
        [[ "$JOBS_TEST_DEVICE_STATE" == Deleted ]] || print -r -- "$JOBS_TEST_UUID"$'\t'"$JOBS_TEST_DEVICE_STATE"$'\tfixture'
      }
      jobs_xcode_execute_simulator 1 && exit 89
      [[ ! -e "$JOBS_TEST_WORK/calls" ]] || exit 88
      JOBS_TEST_DEVICE_STATE=Shutdown
      jobs_xcode_execute_simulator 1 || exit $?
    ZSH
    assert status.success?, out + err
    assert_equal ["delete:#{uuid}"], File.readlines(File.join(@work, 'calls'), chomp: true)
  end

  def test_missing_orphan_is_filtered_to_selected_uuid_and_recreated_directory_is_preserved
    set_path = File.join(@home, 'Library/Developer/CoreSimulator/Devices')
    FileUtils.mkdir_p(set_path)
    uuid = '11111111-2222-3333-4444-555555555555'
    other = 'AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE'
    out, err, status = run_zsh(<<~'ZSH', 'JOBS_TEST_SET' => set_path, 'JOBS_TEST_UUID' => uuid, 'JOBS_TEST_OTHER' => other)
      jobs_xcode_add_missing_device Simulators "$JOBS_TEST_SET" "$JOBS_TEST_UUID" fixture || exit $?
      jobs_clean_simulator_missing() { return 0; }
      jobs_clean_simctl() { return 0; }
      jobs_clean_simulator_rows() {
        print -r -- "$JOBS_TEST_UUID"$'\tShutdown'
        print -r -- "$JOBS_TEST_OTHER"$'\tShutdown'
      }
      functions[jobs_xcode_device_rows]="${functions[jobs_clean_simulator_rows]}"
      jobs_clean_orphaned_simulators() {
        jobs_clean_simulator_rows > "$JOBS_TEST_WORK/orphan-filtered"
        [[ "$JOBS_CLEAN_CONFIRMED" == 1 ]] || return 93
      }
      jobs_xcode_execute_orphan 1 || exit $?
      /bin/mkdir "$JOBS_TEST_SET/$JOBS_TEST_UUID" || exit $?
      jobs_xcode_execute_orphan 1 && exit 94
      [[ -d "$JOBS_TEST_SET/$JOBS_TEST_UUID" ]] || exit 95
    ZSH
    assert status.success?, out + err
    assert_equal ["#{uuid}\tShutdown"], File.readlines(File.join(@work, 'orphan-filtered'), chomp: true)
    refute_includes File.read(File.join(@work, 'orphan-filtered')), other
  end

  def test_device_parser_accepts_other_platforms_but_rejects_foreign_data_paths
    uuid = '11111111-2222-3333-4444-555555555555'
    set_path = File.join(@home, 'Library/Developer/CoreSimulator/Devices')
    payload = { devices: { 'com.apple.CoreSimulator.SimRuntime.watchOS-27-0' => [
      { udid: uuid, name: 'Apple Watch', state: 'Shutdown', dataPath: "#{set_path}/#{uuid}/data" }
    ] } }
    require 'json'
    json_path = File.join(@work, 'device.json')
    File.write(json_path, JSON.generate(payload))
    out, err, status = run_zsh('jobs_xcode_device_rows "$JOBS_TEST_JSON" "$JOBS_TEST_SET"', 'JOBS_TEST_JSON' => json_path, 'JOBS_TEST_SET' => set_path)
    assert status.success?, out + err
    assert_includes out, uuid
    payload[:devices].values.first.first[:dataPath] = '/external/data'
    File.write(json_path, JSON.generate(payload))
    _, _, status = run_zsh('jobs_xcode_device_rows "$JOBS_TEST_JSON" "$JOBS_TEST_SET"', 'JOBS_TEST_JSON' => json_path, 'JOBS_TEST_SET' => set_path)
    refute status.success?
  end

  def test_skipping_one_group_does_not_select_it
    target = directory('Library/Developer/Xcode/DerivedData/Project-abc')
    picker = File.join(@fixture, 'pick-skip')
    File.write(picker, "#!/bin/zsh\nprint -r -- $'SKIP\\t跳过当前组'\n")
    FileUtils.chmod(0700, picker)
    out, err, status = run_zsh(<<~'ZSH', 'JOBS_TEST_TARGET' => target, 'JOBS_TEST_PICKER' => picker)
      jobs_xcode_add DerivedData directory "$JOBS_TEST_TARGET" || exit $?
      xfzf="$JOBS_TEST_PICKER"
      jobs_xcode_pick_group DerivedData || exit $?
      (( ${#xselected} == 0 )) || exit 99
    ZSH
    assert status.success?, out + err
    assert File.exist?(File.join(target, 'data'))
  end

  def test_managed_paths_are_protected_from_legacy_broad_cleaning
    out, err, status = run_zsh(<<~'ZSH')
      jobs_xcode_managed_path "$HOME/Library/Developer/Xcode/DerivedData/project/Build/Products/Debug-iphonesimulator/App.app" || exit 96
      jobs_xcode_managed_path "$HOME/Library/Developer/CoreSimulator/Devices/UUID/data/Containers/Bundle/Application/ID/App.app" || exit 97
      jobs_xcode_managed_path "$HOME/Documents/project/build/Debug-iphoneos/App.app" && exit 98
      exit 0
    ZSH
    assert status.success?, out + err
  end

  def test_fzf_default_all_and_environment_are_isolated_and_final_skip_deletes_nothing
    target = directory('Library/Developer/Xcode/DerivedData/Project-abc')
    bin = File.join(@fixture, 'bin')
    FileUtils.mkdir_p(bin)
    picker = File.join(bin, 'fzf')
    File.write(picker, <<~'ZSH')
      #!/bin/zsh
      [[ "$1" != --version ]] || { print 0.60; exit 0; }
      [[ -z "$FZF_DEFAULT_OPTS" && -z "$FZF_DEFAULT_OPTS_FILE" ]] || exit 91
      IFS= read -r first || exit 92
      [[ "$first" == ALL$'\t'* ]] || exit 93
      print -r -- "$first"
    ZSH
    FileUtils.chmod(0700, picker)
    out, err, status = run_zsh(<<~'ZSH', 'PATH' => bin + ':' + ENV.fetch('PATH'), 'FZF_DEFAULT_OPTS' => '--filter=unsafe', 'FZF_DEFAULT_OPTS_FILE' => '/does/not/exist')
      jobs_xcode_interactive() { return 0; }
      jobs_xcode_read() { REPLY=''; }
      jobs_clean_read_selection_review() { return 2; }
      jobs_clean_xcode_stage
      exit $?
    ZSH
    assert_equal 0, status.exitstatus, out + err
    assert File.exist?(File.join(target, 'data'))
    assert_includes out, 'DerivedData'
  end

  # 真实 fzf 归还终端后，最终确认仍应读取按键并恢复终端模式。
  def test_real_fzf_selection_and_final_review_use_the_same_terminal
    fzf = ENV.fetch('PATH').split(File::PATH_SEPARATOR).map { |dir| File.join(dir, 'fzf') }.find { |path| File.executable?(path) && File.file?(path) }
    skip 'fzf 未安装；其它测试仍验证隔离与默认行契约' unless fzf
    first = directory('Library/Developer/Xcode/DerivedData/Project-first')
    second = directory('Library/Developer/Xcode/DerivedData/Project-second')
    source = File.read(SCRIPT)
    raise 'missing main' unless source.sub!(/^main "\$@"\s*\z/, '')
    definitions = File.join(@fixture, 'real-fzf-definitions.zsh')
    File.write(definitions, source)
    harness = File.join(@fixture, 'real-fzf.zsh')
    File.write(harness, <<~'ZSH')
      source "$1"
      stty rows 25 columns 110
      xwork="$JOBS_TEST_WORK"
      xcounter=0
      typeset -A xpaths=() xids=() xgroups=() xkinds=() xrefs=() xsizes=() xlabels=() xselected=()
      xfzf="$JOBS_TEST_FZF"
      jobs_xcode_add DerivedData directory "$JOBS_TEST_FIRST" || exit $?
      jobs_xcode_add DerivedData directory "$JOBS_TEST_SECOND" || exit $?
      jobs_xcode_pick_group DerivedData || exit $?
      typeset -a selected_ids=(${(on)${(k)xselected}})
      print -r -- "RESULT:${#xselected}:${(j:,:)selected_ids}"
      terminal_mode="$(/bin/stty -g)" || exit 83
      review_code=0
      jobs_clean_read_selection_review 'FINAL_REVIEW > ' || review_code=$?
      [[ "$(/bin/stty -g)" == "$terminal_mode" ]] || exit 84
      exit "$review_code"
    ZSH
    environment = {
      'HOME' => @home, 'TMPDIR' => @fixture, 'TERM' => 'xterm-256color', 'NO_COLOR' => '1',
      'JOBS_TEST_WORK' => @work, 'JOBS_TEST_FZF' => fzf,
      'JOBS_TEST_FIRST' => first, 'JOBS_TEST_SECOND' => second,
      'FZF_DEFAULT_OPTS' => '--filter=unsafe', 'FZF_DEFAULT_OPTS_FILE' => '/does/not/exist'
    }
    {
      [' ', "\r"] => [0, 'RESULT:2:1,2'],
      ["\r", "\r"] => [0, 'RESULT:2:1,2'],
      ["\r\r", "\e[D"] => [20, 'RESULT:2:1,2'], # 选全时连按回车不能代替清单确认。
      ["\t\r\e[A\r", "\e[D"] => [20, 'RESULT:2:1,2'],
      ["\t ", "\r"] => [0, 'RESULT:1:1'],
      ["\t\r ", "\r"] => [0, 'RESULT:1:1'],
      ["\t\r\t ", "\r"] => [0, 'RESULT:1:1'],
      ["\t\r\r ", "\r"] => [0, 'RESULT:1:1'],
      ["\t\r\t\r ", "\r"] => [0, 'RESULT:2:1,2'],
      ["\t\t\t ", "\r"] => [0, 'RESULT:0:'],
      ["\e", nil] => [130, nil],
      [' ', "\e[A\eOB\e[C\r"] => [0, 'RESULT:2:1,2'],
      [' ', "\e[D"] => [20, 'RESULT:2:1,2'],
      [' ', "\eOD"] => [20, 'RESULT:2:1,2'],
      [' ', "\e"] => [130, 'RESULT:2:1,2', '收到 Esc'],
      [' ', "\u0003"] => [130, 'RESULT:2:1,2', '收到 Ctrl+C'],
      [' ', "\u0004"] => [130, 'RESULT:2:1,2', '收到 Ctrl+D'],
      [' ', "skip\r"] => [2, 'RESULT:2:1,2']
    }.each do |(picker_keys, review_keys), (expected_code, expected_selection, diagnostic)|
      output = +''
      result = nil
      PTY.spawn(environment, '/bin/zsh', harness, definitions) do |reader, writer, pid|
        begin
          Timeout.timeout(8) do
            sent_picker = false
            sent_review = false
            loop do
              output << reader.readpartial(8192)
              # 等真实候选完整绘制后发键，避免初始化期间吞掉 Tab 而误选 ALL。
              if !sent_picker && output.include?('Project-second') && output.include?('4/4 (0)')
                writer.write(picker_keys)
                writer.flush
                sent_picker = true
              elsif review_keys && !sent_review && output.include?('FINAL_REVIEW > ')
                writer.write(review_keys)
                writer.flush
                sent_review = true
              end
            end
          end
        rescue Errno::EIO, EOFError
          # PTY closes when the isolated picker exits.
        rescue Timeout::Error
          Process.kill('TERM', pid) rescue nil
          flunk "fzf 或最终确认按键验证超时：#{picker_keys.inspect} / #{review_keys.inspect}"
        ensure
          _, result = Process.wait2(pid) rescue nil
        end
      end
      assert_equal expected_code, result.exitstatus, output
      assert_includes output, expected_selection if expected_selection
      assert_includes output, diagnostic.b if diagnostic
    end
    assert File.exist?(File.join(first, 'data'))
    assert File.exist?(File.join(second, 'data'))
  end
end
