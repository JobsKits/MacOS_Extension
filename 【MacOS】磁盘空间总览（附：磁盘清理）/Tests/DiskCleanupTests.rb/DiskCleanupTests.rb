# frozen_string_literal: true
# Jobs：隔离 HOME、命令替身与临时文件验证门禁和边界，不运行真实 clean。
require 'minitest/autorun'
require 'open3'
require 'tmpdir'
require 'fileutils'
require 'pty'
require 'timeout'
require 'json'

class DiskCleanupTests < Minitest::Test
  ROOT = File.expand_path('../..', __dir__)
  SCRIPT = ENV.fetch('JOBS_CLEAN_TEST_SCRIPT', File.join(ROOT, 'Scripts/【MacOS】清理磁盘空间.command/【MacOS】清理磁盘空间.command'))

  def fixture
    Dir.mktmpdir('jobs-disk-clean-fixture-') do |directory|
      directory = File.realpath(directory)
      home = File.join(directory, '用户 home')
      temp = File.join(directory, '临时 tmp')
      FileUtils.mkdir_p([home, temp, File.join(home, '.Trash')])
      source = File.read(SCRIPT)
      raise 'missing main' unless source.sub!(/^(?:main|initialize_script_module) "\$@"\s*\z/, '')
      definitions = File.join(directory, 'definitions.zsh')
      File.write(definitions, source)
      yield directory, home, temp, definitions
    end
  end

  def run_fixture(home, temp, definitions, code)
    stub = <<~'ZSH'
      source "$1"
      JOBS_CLEAN_CONFIRMED=1
      jobs_clean_cache_select_candidates() { /usr/bin/awk -F '\t' '$1 ~ /^[0-9]+$/ { print $1 }' "$1"; }
      jobs_clean_cache_confirm_selected() { return 0; }
      LOG_FILE="$TMPDIR/fixture.log"
      : > "$LOG_FILE"
      log() { print -r -- "$1" >> "$LOG_FILE"; }
    ZSH
    Open3.capture3({ 'HOME' => home, 'TMPDIR' => temp, 'NO_COLOR' => '1', 'PLAIN_OUTPUT' => '1' }, '/bin/zsh', '-c', stub + code, '--', definitions)
  end

  # 保留真实初始化，只在私有 HOME 和临时目录中创建本轮日志与锁。
  def run_runtime_fixture(home, temp, definitions, code)
    Open3.capture3({ 'HOME' => home, 'TMPDIR' => temp, 'NO_COLOR' => '1', 'PLAIN_OUTPUT' => '1' },
                   '/bin/zsh', '-c', "source \"$1\"\n" + code, '--', definitions)
  end

  def test_runtime_without_confirmation_creates_no_log_or_lock
    fixture do |_directory, home, temp, definitions|
      output, errors, status = run_runtime_fixture(home, temp, definitions, 'jobs_clean_prepare_runtime')
      assert_equal 1, status.exitstatus, output + errors
      assert_empty Dir.children(temp)
    end
  end

  def test_runtime_logs_are_private_unique_and_preserve_literal_files_and_links
    [:file, :link].each do |existing_kind|
      fixture do |directory, home, temp, definitions|
        target = File.join(directory, 'old-log-target')
        literal = File.join(temp, 'JobsDiskSpaceCleanup.XXXXXXXX.log')
        File.write(target, 'old-log-sentinel')
        existing_kind == :link ? File.symlink(target, literal) : File.write(literal, 'old-log-sentinel')
        File.write(File.join(temp, 'JobsDiskSpaceCleanup.XXXXXXXX'), 'template-sentinel')
        paths = 2.times.map do |index|
          output, errors, status = run_runtime_fixture(home, temp, definitions, <<~ZSH)
            umask 000
            JOBS_CLEAN_CONFIRMED=1
            trap jobs_disk_clean_release_lock EXIT
            jobs_clean_prepare_runtime || exit $?
            print -r -- 'run-#{index}' >> "$LOG_FILE"
            print -r -- "JOBS_TEST_LOG=$LOG_FILE"
          ZSH
          assert status.success?, output + errors
          path = output.lines.find { |line| line.start_with?('JOBS_TEST_LOG=') }.to_s.chomp.delete_prefix('JOBS_TEST_LOG=')
          assert File.file?(path), output + errors
          assert_equal 0o600, File.stat(path).mode & 0o777
          assert_equal "run-#{index}\n", File.read(path)
          refute File.exist?(File.join(temp, "JobsDiskSpaceCleanup-#{Process.uid}.lock"))
          path
        end
        assert_equal 2, paths.uniq.length
        assert_equal 'old-log-sentinel', File.read(target)
        assert_equal 'old-log-sentinel', File.read(literal)
        assert_equal(existing_kind == :link, File.symlink?(literal))
        assert_equal 'template-sentinel', File.read(File.join(temp, 'JobsDiskSpaceCleanup.XXXXXXXX'))
      end
    end
  end

  def test_runtime_concurrent_attempts_create_independent_private_logs
    fixture do |_directory, home, temp, definitions|
      environment = { 'HOME' => home, 'TMPDIR' => temp, 'NO_COLOR' => '1', 'PLAIN_OUTPUT' => '1' }
      holder = <<~'ZSH'
        source "$1"
        JOBS_CLEAN_CONFIRMED=1
        jobs_clean_prepare_runtime || exit $?
        print -r -- "JOBS_TEST_READY=$LOG_FILE"
        builtin read -r runtime_release || exit 9
        print -r -- 'first-run-sentinel' >> "$LOG_FILE"
      ZSH
      Open3.popen3(environment, '/bin/zsh', '-c', holder, '--', definitions) do |input, output, errors, waiter|
        begin
          ready = Timeout.timeout(5) do
            loop do
              line = output.gets
              raise '初始化未到达就绪状态' unless line
              break line if line.start_with?('JOBS_TEST_READY=')
            end
          end
          first_log = ready.chomp.delete_prefix('JOBS_TEST_READY=')
          second_output, second_errors, second_status = run_runtime_fixture(home, temp, definitions, <<~'ZSH')
            JOBS_CLEAN_CONFIRMED=1
            jobs_clean_prepare_runtime || :
            [[ -n "$LOG_FILE" && -f "$LOG_FILE" ]] || exit 1
            print -r -- 'second-run-sentinel' >> "$LOG_FILE"
          ZSH
          assert second_status.success?, second_output + second_errors
          logs = Dir.glob(File.join(temp, 'JobsDiskSpaceCleanup.*'))
          assert_equal 2, logs.length
          assert_equal 2, logs.uniq.length
          logs.each { |path| assert_equal 0o600, File.stat(path).mode & 0o777 }
          assert_empty File.read(first_log)
          second_log = (logs - [first_log]).fetch(0)
          assert_equal "second-run-sentinel\n", File.read(second_log)
          input.puts 'release'
          input.close
          assert waiter.value.success?, output.read + errors.read
          assert_equal "first-run-sentinel\n", File.read(first_log)
          assert_equal "second-run-sentinel\n", File.read(second_log)
        ensure
          input.close unless input.closed?
          Process.kill('TERM', waiter.pid) if waiter.alive?
          waiter.value
        end
      end
    end
  end

  def test_runtime_log_creation_failure_stops_before_regular_cleanup
    fixture do |_directory, home, temp, definitions|
      missing_temp = File.join(temp, 'missing temporary directory')
      output, errors, status = run_runtime_fixture(home, missing_temp, definitions, <<~'ZSH')
        jobs_clean_confirm_start() { return 0; }
        jobs_clean_xcode_stage() { return 0; }
        jobs_clean_emulator_stage() { return 0; }
      jobs_clean_developer_stage() { return 0; }
        show_script_intro_and_wait() { JOBS_CLEAN_CONFIRMED=1; }
        clean() { print -r -- 'unexpected-clean' > "$HOME/clean-called"; }
        jobs_clean_run_stages
        runtime_code=$?
        print -r -- "JOBS_TEST_LOG=$LOG_FILE"
        exit "$runtime_code"
      ZSH
      assert_equal 1, status.exitstatus, output + errors
      assert_includes errors, '无法在临时目录创建本轮日志，未执行常规清理'
      assert_includes errors, missing_temp
      assert_includes output, "JOBS_TEST_LOG=\n"
      refute File.exist?(File.join(home, 'clean-called'))
      refute File.exist?(missing_temp)
      assert_empty Dir.children(temp)
    end
  end

  def run_retry_fixture(home, temp, definitions, input, code)
    transcript = +''
    result = nil
    stub = <<~'ZSH'
      source "$1"
      JOBS_CLEAN_CONFIRMED=1
      jobs_clean_cache_select_candidates() { /usr/bin/awk -F '\t' '$1 ~ /^[0-9]+$/ { print $1 }' "$1"; }
      jobs_clean_cache_confirm_selected() { return 0; }
      LOG_FILE="$TMPDIR/retry.log"
      : > "$LOG_FILE"
      log() { print -r -- "$1" >> "$LOG_FILE"; }
      functions -c jobs_clean_user_caches fixture_original_clean_user_caches
      for step in jobs_disk_clean_history jobs_clean_move_indexed_build_apps_to_trash jobs_clean_orphaned_simulators jobs_clean_unregister_non_macos_development_apps jobs_clean_refresh_application_lists jobs_clean_homebrew_cleanup jobs_clean_user_caches; do
        functions[$step]='print -r -- "${funcstack[1]}" >> "$TMPDIR/calls"; return 0'
      done
      jobs_clean_xcode_stage() { print unexpected-xcode; return 99; }
    ZSH
    PTY.spawn({ 'HOME' => home, 'TMPDIR' => temp, 'NO_COLOR' => '1', 'TERM' => 'dumb' }, '/bin/zsh', '-c', stub + code, '--', definitions) do |reader, writer, pid|
      writer.write(input)
      writer.flush
      Timeout.timeout(5) do
        begin
          loop { transcript << reader.readpartial(4096) }
        rescue EOFError, Errno::EIO
          # 子进程退出后 PTY 会关闭。
        end
      end
      _, result = Process.wait2(pid)
    end
    [transcript.force_encoding(Encoding::UTF_8), result]
  end

  def test_return_retries_only_failed_steps_until_the_queue_is_empty
    fixture do |_directory, home, temp, definitions|
      transcript, status = run_retry_fixture(home, temp, definitions, "\n\n", <<~'ZSH')
        local_brew_calls=0
        local_cache_calls=0
        jobs_clean_homebrew_cleanup() {
          print -r -- "${funcstack[1]}" >> "$TMPDIR/calls"
          (( local_brew_calls += 1 ))
          (( local_brew_calls >= 2 ))
        }
        jobs_clean_user_caches() {
          print -r -- "${funcstack[1]}" >> "$TMPDIR/calls"
          (( local_cache_calls += 1 ))
          (( local_cache_calls >= 3 ))
        }
        clean
      ZSH
      assert status.success?, transcript
      calls = File.readlines(File.join(temp, 'calls'), chomp: true).each_with_object(Hash.new(0)) { |name, counts| counts[name] += 1 }
      assert_equal 2, calls.delete('jobs_clean_homebrew_cleanup')
      assert_equal 3, calls.delete('jobs_clean_user_caches')
      assert_equal [1], calls.values.uniq
      assert_equal 5, calls.length
      log = File.read(File.join(temp, 'retry.log'))
      assert_match(/第 3 轮.*1 个步骤/, log)
      assert_includes log, '退出码 1'
      refute_includes transcript, 'unexpected-xcode'
    end
  end

  def test_nonempty_answer_and_eof_keep_failure_without_retry
    ["停止\n", " \n", "\x04"].each do |input|
      fixture do |_directory, home, temp, definitions|
        transcript, status = run_retry_fixture(home, temp, definitions, input, <<~'ZSH')
          jobs_clean_user_caches() { print cache >> "$TMPDIR/calls"; return 7; }
          clean
        ZSH
        assert_equal(input == "\x04" ? 130 : 1, status.exitstatus, transcript)
        assert_equal 1, File.readlines(File.join(temp, 'calls')).count { |line| line.chomp == 'cache' }
        refute_match(/第 2 轮/, File.read(File.join(temp, 'retry.log')))
      end
    end
  end

  def test_noninteractive_failure_does_not_treat_piped_newline_as_confirmation
    fixture do |_directory, home, temp, definitions|
      output, errors, status = run_fixture(home, temp, definitions, <<~'ZSH')
        for step in jobs_disk_clean_history jobs_clean_move_indexed_build_apps_to_trash jobs_clean_orphaned_simulators jobs_clean_unregister_non_macos_development_apps jobs_clean_refresh_application_lists jobs_clean_homebrew_cleanup; do
          functions[$step]='return 0'
        done
        jobs_clean_user_caches() { print cache >> "$TMPDIR/calls"; return 1; }
        clean <<< ''
      ZSH
      assert_equal 130, status.exitstatus, output + errors
      assert_equal 1, File.readlines(File.join(temp, 'calls')).length
      assert_match(/无交互/, File.read(File.join(temp, 'fixture.log')))
    end
  end

  def test_cache_retry_keeps_new_items_and_recreated_successful_paths
    fixture do |_directory, home, temp, definitions|
      cache = File.join(home, 'Library/Caches')
      FileUtils.mkdir_p(cache)
      File.write(File.join(cache, 'succeeded'), 'original')
      File.write(File.join(cache, 'blocked'), 'original blocked')
      File.write(definitions, File.read(definitions).sub('jobs_clean_cache_remove_snapshot "$item" "$work/snapshot"', 'jobs_test_remove_cache "$item"'))
      transcript, status = run_retry_fixture(home, temp, definitions, "\n", <<~'ZSH')
        functions -c fixture_original_clean_user_caches jobs_clean_user_caches
        blocked_attempts=0
        jobs_test_remove_cache() {
          if [[ "${1:t}" == blocked ]]; then
            (( blocked_attempts += 1 ))
            (( blocked_attempts > 1 )) || return 1
          fi
          /bin/rm -rf -- "$1"
        }
        functions -c jobs_clean_confirm_retry fixture_original_confirm_retry
        jobs_clean_confirm_retry() {
          fixture_original_confirm_retry || return $?
          print -n recreated > "$HOME/Library/Caches/succeeded"
          print -n new > "$HOME/Library/Caches/new"
        }
        clean
      ZSH
      assert status.success?, transcript
      refute File.exist?(File.join(cache, 'blocked'))
      assert_equal 'recreated', File.read(File.join(cache, 'succeeded'))
      assert_equal 'new', File.read(File.join(cache, 'new'))
    end
  end

  def test_cache_retry_rejects_replaced_failed_candidate
    fixture do |_directory, home, temp, definitions|
      cache = File.join(home, 'Library/Caches')
      FileUtils.mkdir_p(cache)
      File.write(File.join(cache, 'blocked'), 'original blocked')
      File.write(definitions, File.read(definitions).sub('jobs_clean_cache_remove_snapshot "$item" "$work/snapshot"', 'jobs_test_remove_cache "$item"'))
      transcript, status = run_retry_fixture(home, temp, definitions, "\nstop\n", <<~'ZSH')
        functions -c fixture_original_clean_user_caches jobs_clean_user_caches
        jobs_test_remove_cache() { return 1; }
        functions -c jobs_clean_confirm_retry fixture_original_confirm_retry
        jobs_clean_confirm_retry() {
          fixture_original_confirm_retry || return $?
          /bin/mv "$HOME/Library/Caches/blocked" "$TMPDIR/original-blocked"
          print -n replacement > "$HOME/Library/Caches/blocked"
        }
        clean
      ZSH
      assert_equal 1, status.exitstatus, transcript
      assert_equal 'replacement', File.read(File.join(cache, 'blocked'))
      assert_equal 'original blocked', File.read(File.join(temp, 'original-blocked'))
      assert_equal 1, transcript.scan('是否重试上面列出的可重试步骤？').length
      assert_includes File.read(File.join(temp, 'retry.log')), '仍有 1 项已确认的用户缓存因复检未通过而保留'
    end
  end

  def test_return_reports_changed_cache_as_unfinished_while_other_steps_can_still_retry
    fixture do |_directory, home, temp, definitions|
      cache = File.join(home, 'Library/Caches/GeoServices')
      FileUtils.mkdir_p(cache)
      File.write(File.join(cache, 'remaining.png'), 'original')
      File.write(definitions, File.read(definitions).sub('jobs_clean_cache_remove_snapshot "$item" "$work/snapshot"', 'jobs_test_remove_cache "$item"'))
      transcript, status = run_retry_fixture(home, temp, definitions, "\n\n", <<~'ZSH')
        functions -c fixture_original_clean_user_caches jobs_clean_user_caches
        brew_attempts=0
        jobs_clean_homebrew_cleanup() { (( ++brew_attempts >= 3 )); }
        jobs_test_remove_cache() {
          print -r -- "$1" >> "$TMPDIR/removal-attempts"
          print -r -- 'changed during removal' > "$1/remaining.png"
          return 1
        }
        clean
      ZSH
      assert_equal 1, status.exitstatus, transcript
      assert_equal ["#{cache}\n"], File.readlines(File.join(temp, 'removal-attempts'))
      assert_equal "changed during removal\n", File.read(File.join(cache, 'remaining.png'))
      assert_equal 2, transcript.scan('是否重试上面列出的可重试步骤？').length
      log = File.read(File.join(temp, 'retry.log'))
      assert_includes log, '重试时发现确认后的新增、替换或修改，保留剩余内容'
      assert_includes log, '本轮删除 0 项，已不存在 0 项，保护保留 1 项，可重试失败 0 项'
      assert_includes log, '第 3 轮常规清理：1 个步骤。'
      assert_includes log, '仍有 1 项已确认的用户缓存因复检未通过而保留'
      assert_includes log, '清理结束。退出码：1'
    end
  end

  def test_retrying_app_changes_refreshes_the_application_list_again
    fixture do |_directory, home, temp, definitions|
      transcript, status = run_retry_fixture(home, temp, definitions, "\n", <<~'ZSH')
        move_attempts=0
        jobs_clean_move_indexed_build_apps_to_trash() {
          print move >> "$TMPDIR/calls"
          (( move_attempts += 1 ))
          JOBS_CLEAN_APPLICATION_INDEX_CHANGED=1
          (( move_attempts > 1 ))
        }
        jobs_clean_refresh_application_lists() {
          print refresh >> "$TMPDIR/calls"
          JOBS_CLEAN_APPLICATION_INDEX_CHANGED=0
          return 0
        }
        clean
      ZSH
      assert status.success?, transcript
      calls = File.readlines(File.join(temp, 'calls'), chomp: true)
      assert_equal 2, calls.count('move')
      assert_equal 2, calls.count('refresh')
      assert_equal %w[move refresh], calls.last(2)
    end
  end

  def test_failed_initial_cache_enumeration_never_expands_on_retry
    fixture do |_directory, home, temp, definitions|
      cache = File.join(home, 'Library/Caches')
      FileUtils.mkdir_p(cache)
      File.write(File.join(cache, 'original'), 'keep original')
      source = File.read(definitions).sub('/usr/bin/find "$cache_dir" -mindepth 1 -maxdepth 1 -print0', 'jobs_test_find_cache "$cache_dir"')
      File.write(definitions, source)
      transcript, status = run_retry_fixture(home, temp, definitions, "\nstop\n", <<~'ZSH')
        functions -c fixture_original_clean_user_caches jobs_clean_user_caches
        jobs_test_find_cache() {
          print find >> "$TMPDIR/find-calls"
          print -rn -- "$1/original"$'\0'
          return 1
        }
        functions -c jobs_clean_confirm_retry fixture_original_confirm_retry
        jobs_clean_confirm_retry() {
          fixture_original_confirm_retry || return $?
          print -n new > "$HOME/Library/Caches/new"
        }
        clean
      ZSH
      assert_equal 1, status.exitstatus, transcript
      assert_equal 1, File.readlines(File.join(temp, 'find-calls')).length
      assert_equal 'keep original', File.read(File.join(cache, 'original'))
      assert_equal 'new', File.read(File.join(cache, 'new'))
    end
  end

  def test_cancelled_retry_step_preserves_signal_code_without_another_prompt
    [129, 130, 143].each do |cancel_code|
      fixture do |_directory, home, temp, definitions|
        code = <<~ZSH
          cache_attempts=0
          jobs_clean_user_caches() {
            print cache >> "$TMPDIR/calls"
            (( cache_attempts += 1 ))
            (( cache_attempts > 1 )) && return #{cancel_code}
            return 1
          }
          clean
        ZSH
        transcript, status = run_retry_fixture(home, temp, definitions, "\n", code)
        assert_equal cancel_code, status.exitstatus, transcript
        assert_equal 2, File.readlines(File.join(temp, 'calls')).count { |line| line.chomp == 'cache' }
        refute_match(/第 3 轮/, File.read(File.join(temp, 'retry.log')))
      end
    end
  end

  def test_successful_run_does_not_offer_retry
    fixture do |_directory, home, temp, definitions|
      transcript, status = run_retry_fixture(home, temp, definitions, "\x04", 'clean')
      assert status.success?, transcript
      assert_equal 7, File.readlines(File.join(temp, 'calls')).length
      refute_match(/失败步骤[？?]/, transcript)
    end
  end

  def test_logged_command_shows_failure_cause_and_preserves_shell_state_and_exit_code
    fixture do |_directory, home, temp, definitions|
      output, errors, status = run_fixture(home, temp, definitions, <<~'ZSH')
        attempt_count=0
        typeset -A pending_fixture=([original]=keep)
        jobs_test_failure() {
          (( attempt_count += 1 ))
          pending_fixture[failed]=retained
          print -u2 -r -- 'Permission denied: fixture-cache'
          return 23
        }
        code=0
        jobs_clean_run_logged jobs_test_failure || code=$?
        [[ "$attempt_count" == 1 && "${pending_fixture[failed]}" == retained && "${pending_fixture[original]}" == keep ]] || exit 88
        exit "$code"
      ZSH
      assert_equal 23, status.exitstatus, output + errors
      assert_equal 1, (output + errors).scan('Permission denied: fixture-cache').length
      assert_equal 1, File.read(File.join(temp, 'fixture.log')).scan('Permission denied: fixture-cache').length
    end
  end

  def test_logged_command_preserves_cancellation_codes
    [129, 130, 143].each do |cancel_code|
      fixture do |_directory, home, temp, definitions|
        code = <<~ZSH
          jobs_test_cancel() { print -u2 -r -- 'cancelled-command-#{cancel_code}'; return #{cancel_code}; }
          jobs_clean_run_logged jobs_test_cancel
        ZSH
        output, errors, status = run_fixture(home, temp, definitions, code)
        assert_equal cancel_code, status.exitstatus, output + errors
        assert_includes output + errors, "cancelled-command-#{cancel_code}"
        assert_includes File.read(File.join(temp, 'fixture.log')), "cancelled-command-#{cancel_code}"
      end
    end
  end

  def test_logged_external_command_preserves_arguments_and_failure
    fixture do |_directory, home, temp, definitions|
      output, errors, status = run_fixture(home, temp, definitions, <<~'ZSH')
        jobs_clean_run_logged /bin/zsh -c 'print -u2 -r -- "$1"; exit 23' -- 'Permission denied: fixture path with spaces'
      ZSH
      assert_equal 23, status.exitstatus, output + errors
      assert_equal 1, (output + errors).scan('Permission denied: fixture path with spaces').length
      assert_equal 1, File.read(File.join(temp, 'fixture.log')).scan('Permission denied: fixture path with spaces').length
    end
  end

  def test_logged_command_success_does_not_replay_old_log_or_report_an_error
    fixture do |_directory, home, temp, definitions|
      output, errors, status = run_fixture(home, temp, definitions, <<~'ZSH')
        print -r -- 'old-log-sentinel' >> "$LOG_FILE"
        jobs_test_success() { print -rn -- 'successful-command-without-newline'; return 0; }
        jobs_clean_run_logged jobs_test_success
      ZSH
      assert status.success?, output + errors
      assert_includes output + errors, 'successful-command-without-newline'
      refute_includes output + errors, 'old-log-sentinel'
      refute_match(/失败|ERROR|Permission denied/, output + errors)
      log = File.read(File.join(temp, 'fixture.log'))
      assert_includes log, 'old-log-sentinel'
      assert_equal 1, log.scan('successful-command-without-newline').length
      refute_match(/失败|ERROR|Permission denied/, log)
    end
  end

  def test_logged_command_does_not_replace_command_failure_with_logging_failure
    [0, 23, 130].each do |command_code|
      fixture do |_directory, home, temp, definitions|
        code = <<~ZSH
          jobs_prompt_tee() { /bin/cat >/dev/null; return 9; }
          jobs_test_command() { print -u2 -r -- 'command-output'; return #{command_code}; }
          jobs_clean_run_logged jobs_test_command
        ZSH
        output, errors, status = run_fixture(home, temp, definitions, code)
        assert_equal(command_code.zero? ? 9 : command_code, status.exitstatus, output + errors)
      end
    end
  end

  def test_logged_retry_appends_each_current_failure_reason_once
    fixture do |_directory, home, temp, definitions|
      transcript, status = run_retry_fixture(home, temp, definitions, "\n\n", <<~'ZSH')
        print -r -- 'old-log-sentinel' >> "$LOG_FILE"
        cache_attempts=0
        jobs_test_cache_attempt() {
          (( cache_attempts += 1 ))
          case "$cache_attempts" in
            1) print -u2 -r -- 'Permission denied: retry-attempt-one'; return 23 ;;
            2) print -u2 -r -- 'Resource busy: retry-attempt-two'; return 24 ;;
            *) print -r -- 'retry-attempt-success'; return 0 ;;
          esac
        }
        jobs_clean_user_caches() { jobs_clean_run_logged jobs_test_cache_attempt; }
        clean
      ZSH
      assert status.success?, transcript
      log = File.read(File.join(temp, 'retry.log'))
      %w[retry-attempt-one retry-attempt-two retry-attempt-success].each do |marker|
        assert_equal 1, transcript.scan(marker).length, transcript
        assert_equal 1, log.scan(marker).length, log
      end
      refute_includes transcript, 'old-log-sentinel'
      assert_equal 1, log.scan('old-log-sentinel').length
      refute_includes transcript, 'ClearScrollback'
      refute_includes transcript, "\e[2J"
    end
  end

  def test_cache_delete_failure_cause_is_displayed_and_logged
    fixture do |_directory, home, temp, definitions|
      cache = File.join(home, 'Library/Caches')
      FileUtils.mkdir_p(cache)
      File.write(File.join(cache, 'blocked'), 'keep blocked')
      File.write(definitions, File.read(definitions).sub('jobs_clean_cache_remove_snapshot "$item" "$work/snapshot"', 'jobs_test_remove_cache "$item"'))
      transcript, status = run_retry_fixture(home, temp, definitions, "stop\n", <<~'ZSH')
        functions -c fixture_original_clean_user_caches jobs_clean_user_caches
        jobs_test_remove_cache() { print -u2 -r -- 'Permission denied: blocked-cache-delete'; return 13; }
        clean
      ZSH
      assert_equal 1, status.exitstatus, transcript
      assert_equal 'keep blocked', File.read(File.join(cache, 'blocked'))
      assert_equal 1, transcript.scan('Permission denied: blocked-cache-delete').length, transcript
      assert_equal 1, File.read(File.join(temp, 'retry.log')).scan('Permission denied: blocked-cache-delete').length
    end
  end

  def test_logged_stderr_keeps_machine_stdout_separate
    fixture do |_directory, home, temp, definitions|
      output, errors, status = run_fixture(home, temp, definitions, <<~'ZSH')
        jobs_test_machine_output() {
          printf '%s\0' '{"devices":[]}'
          print -u2 -r -- 'Permission denied: machine-command'
          return 23
        }
        jobs_clean_run_stderr_logged jobs_test_machine_output > "$TMPDIR/machine-snapshot"
      ZSH
      assert_equal 23, status.exitstatus, output + errors
      assert_equal "{\"devices\":[]}\0", File.binread(File.join(temp, 'machine-snapshot'))
      assert_equal 1, errors.scan('Permission denied: machine-command').length
      refute_includes output, 'Permission denied: machine-command'
      log = File.read(File.join(temp, 'fixture.log'))
      assert_equal 1, log.scan('Permission denied: machine-command').length
      refute_includes log, '{"devices":[]}'
    end
  end

  def test_same_log_redirection_records_each_cause_once_as_plain_text
    fixture do |_directory, home, temp, definitions|
      code = <<~'ZSH'
        source "$1"
        LOG_FILE="$TMPDIR/shared-action.log"
        : > "$LOG_FILE"
        jobs_test_all_output() {
          printf '\033[31mPermission denied: same-file-all\033[0m'
          return 23
        }
        jobs_test_stderr_output() {
          printf '%s' 'machine-kept'
          printf '\033[33mResource busy: same-file-stderr\033[0m' >&2
          return 130
        }
        command_code=0
        jobs_clean_run_logged jobs_test_all_output >> "$LOG_FILE" 2>&1 || command_code=$?
        (( command_code == 23 )) || exit 88
        /bin/cp "$LOG_FILE" "$TMPDIR/after-all"
        printf '\n' >> "$LOG_FILE"
        command_code=0
        jobs_clean_run_stderr_logged jobs_test_stderr_output > "$TMPDIR/machine-snapshot" 2>> "$LOG_FILE" || command_code=$?
        (( command_code == 130 )) || exit 89
        /bin/cp "$LOG_FILE" "$TMPDIR/after-stderr"
        printf '\n' >> "$LOG_FILE"
        log $'\033[35msame-file-log\033[0m' >> "$LOG_FILE" 2>&1
      ZSH
      output, errors, status = Open3.capture3({ 'HOME' => home, 'TMPDIR' => temp, 'NO_COLOR' => '1', 'PLAIN_OUTPUT' => '1' }, '/bin/zsh', '-c', code, '--', definitions)
      assert status.success?, output + errors
      assert_empty output + errors
      assert_equal 'Permission denied: same-file-all', File.binread(File.join(temp, 'after-all'))
      assert_equal "Permission denied: same-file-all\nResource busy: same-file-stderr", File.binread(File.join(temp, 'after-stderr'))
      assert_equal 'machine-kept', File.binread(File.join(temp, 'machine-snapshot'))
      log = File.binread(File.join(temp, 'shared-action.log'))
      assert_equal "Permission denied: same-file-all\nResource busy: same-file-stderr\nsame-file-log\n", log
      %w[same-file-all same-file-stderr same-file-log].each { |marker| assert_equal 1, log.scan(marker).length }
      refute_includes log, "\e"
      refute_includes log, "\x01"
    end
  end

  def test_log_delta_shows_only_current_action_without_appending_again
    fixture do |_directory, home, temp, definitions|
      output, errors, status = run_fixture(home, temp, definitions, <<~'ZSH')
        action_log="$TMPDIR/action.log"
        print -r -- 'old-action-sentinel' > "$action_log"
        action_start="$(/usr/bin/stat -f '%z' "$action_log")" || exit 88
        print -r -- 'Permission denied: current-xcode-action' >> "$action_log"
        jobs_xcode_show_log_delta "$action_log" "$action_start" || exit $?
        action_end="$(/usr/bin/stat -f '%z' "$action_log")" || exit 88
        jobs_xcode_show_log_delta "$action_log" "$action_end"
      ZSH
      assert status.success?, output + errors
      refute_includes output + errors, 'old-action-sentinel'
      assert_equal 1, (output + errors).scan('Permission denied: current-xcode-action').length
      assert_equal "old-action-sentinel\nPermission denied: current-xcode-action\n", File.read(File.join(temp, 'action.log'))
      assert_empty File.read(File.join(temp, 'fixture.log'))
    end
  end

  def test_xcode_failed_and_cancelled_actions_show_only_their_current_diagnostics
    fixture do |_directory, home, temp, definitions|
      source = File.read(definitions)
      source = source.gsub('/usr/bin/xcrun --find simctl', 'false')
      File.write(definitions, source)
      output, errors, status = run_fixture(home, temp, definitions, <<~'ZSH')
        fzf() { return 0; }
        jobs_xcode_interactive() { return 0; }
        jobs_xcode_snapshot() { return 0; }
        jobs_xcode_read() { REPLY=''; }
        jobs_clean_read_selection_review() { return 0; }
        jobs_xcode_scan() {
          print -r -- 'old-xcode-log-sentinel' > "$xwork/action.log"
          for index in 1 2; do
            xpaths[$index]="$HOME/Library/Developer/Xcode/DerivedData/fixture-$index"
            xgroups[$index]=DerivedData
            xsizes[$index]=1
            xlabels[$index]="fixture-$index"
            xkinds[$index]=directory
          done
        }
        jobs_xcode_pick_group() { xselected[1]=1; xselected[2]=1; return 0; }
        jobs_xcode_execute_path() {
          print -u2 -r -- "Permission denied: xcode-action-$1"
          [[ "$1" == 1 ]] && return 13
          return 130
        }
        jobs_clean_xcode_stage
      ZSH
      assert_equal 130, status.exitstatus, output + errors
      log_paths = Dir.glob(File.join(temp, 'JobsXcodeCleanup.*/action.log'))
      assert_equal 1, log_paths.length
      log = File.read(log_paths.first)
      %w[xcode-action-1 xcode-action-2].each do |marker|
        assert_equal 1, (output + errors).scan(marker).length, output + errors
        assert_equal 1, log.scan(marker).length, log
      end
      refute_includes output + errors, 'old-xcode-log-sentinel'
      assert_equal 1, log.scan('old-xcode-log-sentinel').length
    end
  end

  def test_help_and_noninteractive_never_delete_cache_or_history
    fixture do |_directory, home, temp, _definitions|
      cache = File.join(home, 'Library/Caches')
      FileUtils.mkdir_p(cache)
      File.write(File.join(cache, 'sentinel'), 'keep')
      File.write(File.join(home, '.zsh_history'), 'keep history')
      environment = { 'HOME' => home, 'TMPDIR' => temp, 'NO_COLOR' => '1' }
      output, status = Open3.capture2e(environment, '/bin/zsh', SCRIPT, '--help')
      assert status.success?, output
      output, status = Open3.capture2e(environment, '/bin/zsh', SCRIPT, stdin_data: "\n")
      assert_equal 130, status.exitstatus, output
      assert_includes output, '可选清理'
      refute_includes output, '是否进入 Xcode 清理？'
      assert_empty Dir.children(temp)
      assert_equal 'keep', File.read(File.join(cache, 'sentinel'))
      assert_equal 'keep history', File.read(File.join(home, '.zsh_history'))
    end
  end

  def test_finder_waits_at_intro_before_offering_xcode_scan
    fixture do |_directory, home, temp, _definitions|
      environment = {
        'HOME' => home, 'TMPDIR' => temp, 'NO_COLOR' => '1',
        'DEVECO_STUDIO_HOME' => home, 'HARMONY_EMULATOR_BIN' => nil,
        'ANDROID_AVD_HOME' => nil, 'ANDROID_USER_HOME' => nil,
        'ANDROID_EMULATOR_HOME' => nil, 'ANDROID_SDK_HOME' => nil
      }
      transcript = ''.b
      PTY.spawn(environment, '/bin/zsh', '-f', SCRIPT) do |reader, writer, pid|
        begin
          read_until = lambda do |prompt|
            Timeout.timeout(5) do
              transcript << reader.readpartial(8192) until transcript.include?(prompt.b)
            end
          end
          read_until.call('阅读自述后按回车继续')
          assert_includes transcript, '清理磁盘空间.command｜磁盘空间清理'.b
          assert_includes transcript, 'Android 模拟器默认临时缓存与鸿蒙模拟器独立日志'.b
          refute_includes transcript, '是否进入 Xcode 清理？'.b
          assert_empty Dir.children(temp)

          writer.write("\n")
          read_until.call('是否进入 Xcode 清理？')
          assert_empty Dir.children(temp)

          writer.write("skip\n")
          read_until.call('是否扫描开发构建产物及可重建依赖？[回车扫描 / 任意字符后回车跳过]')
          assert_empty Dir.children(temp)
          writer.write("s\n")
          read_until.call('确认执行上述常规清理？')
          assert_includes transcript, '已跳过开发构建与依赖清理。'.b
          assert_empty Dir.children(temp)
          writer.write("\u0004")
          _, status = Timeout.timeout(5) { Process.wait2(pid) }
          pid = nil
          assert_equal 130, status.exitstatus, transcript
        ensure
          begin
            if pid
              Process.kill('TERM', pid)
              Process.wait(pid)
            end
          rescue Errno::ESRCH, Errno::ECHILD
            # 已退出的终端无需回收。
          end
        end
      end
    end
  end

  def test_post_xcode_prompts_require_fresh_input_and_regular_cleanup_survives_emulator_failure
    fixture do |_directory, home, temp, definitions|
      environment = { 'HOME' => home, 'TMPDIR' => temp, 'NO_COLOR' => '1', 'TERM' => 'dumb' }
      code = <<~'ZSH'
        source "$1"
        initial_mode="$(/bin/stty -g <&0)"
        jobs_clean_confirm_start() { return 0; }
        jobs_clean_xcode_stage() {
          print -r -- 'fixture-xcode-running'
          until [[ -e "$TMPDIR/finish-xcode" ]]; do /bin/sleep 0.02; done
          print -r -- 'fixture-xcode-done'
        }
        jobs_emulator_android_roots() { print -r -- 'fixture-android'; }
        jobs_emulator_harmony_bins() { print -r -- 'fixture-harmony'; }
        jobs_emulator_scan_android() { print -u2 'unexpected Android scan'; return 1; }
        jobs_emulator_scan_harmony() {
          [[ "$1" == fixture-harmony ]] || return 99
          print -u2 -r -- 'fixture-harmony-failed'
          return 1
        }
        fzf() { [[ "$1" == --version ]]; }
        jobs_developer_scan() { print -r -- 'fixture-developer-scan'; }
        jobs_clean_prepare_runtime() {
          [[ "$JOBS_CLEAN_CONFIRMED" == 1 && "$(/bin/stty -g <&0)" == "$initial_mode" ]]
        }
        clean() { print -r -- 'fixture-regular-ran'; }
        jobs_clean_run_stages
      ZSH
      transcript = ''.b
      PTY.spawn(environment, '/bin/zsh', '-f', '-c', code, '--', definitions) do |reader, writer, pid|
        begin
          read_until = lambda do |prompt|
            Timeout.timeout(8) do
              transcript << reader.readpartial(8192) until transcript.include?(prompt.b)
            end
          end
          read_until.call('fixture-xcode-running')
          writer.write("dew\n\ncd\n\nunfinished")
          read_until.call('unfinished')
          File.write(File.join(temp, 'finish-xcode'), '')
          read_until.call('是否扫描 Android')
          assert_includes transcript, '已忽略上一阶段留下的键入内容'.b
          refute_includes transcript, '是否扫描 鸿蒙'.b
          writer.write("skip\n")
          read_until.call('是否扫描 鸿蒙')
          assert_includes transcript, '已跳过 Android 模拟器缓存'.b
          refute_includes transcript, 'unexpected Android scan'.b
          writer.write("\n")
          read_until.call('fixture-harmony-failed')
          read_until.call('是否扫描开发构建产物及可重建依赖？')
          refute_includes transcript, 'fixture-developer-scan'.b
          finder_script = SCRIPT.include?('清理磁盘空间')
          writer.write(finder_script ? "\n" : "s\n")
          read_until.call('fixture-developer-scan')
          prompt = finder_script ? '确认执行上述常规清理？' : '是否继续常规清理？'
          read_until.call(prompt)
          refute_includes transcript, 'fixture-regular-ran'.b
          writer.write("\n")
          read_until.call('fixture-regular-ran')
          _, status = Timeout.timeout(5) { Process.wait2(pid) }
          pid = nil
          assert_equal 1, status.exitstatus, transcript
        ensure
          if pid
            Process.kill('TERM', pid) rescue nil
            Process.wait(pid) rescue nil
          end
        end
      end
    end
  end

  def emulator_avd(root, name)
    directory = File.join(root, "#{name}.avd")
    FileUtils.mkdir_p(directory)
    File.write(File.join(root, "#{name}.ini"), "path=#{directory}\n")
    File.write(File.join(directory, 'config.ini'), "disk.cachePartition=yes\n")
    File.write(File.join(directory, 'cache.img'), 'temporary cache')
    File.binwrite(File.join(directory, 'cache.img.qcow2'), [0x514649fb, 3].pack('N2') + "\0" * 64)
    File.write(File.join(directory, 'userdata-qemu.img'), 'guest data')
    directory
  end

  def run_emulator_fixture(home, temp, definitions, code)
    stub = <<~'ZSH'
      jobs_xcode_read() { REPLY=""; }
      jobs_emulator_android_stopped() { return 0; }
      jobs_emulator_pick() { print -r -- 1; }
      jobs_clean_read_selection_review() { return 0; }
    ZSH
    run_runtime_fixture(home, temp, definitions, stub + code)
  end

  def test_android_cleans_selected_cache_pair_only_and_preserves_opaque_avds
    fixture do |_directory, home, temp, definitions|
      root = File.join(home, 'custom space', 'avd')
      eligible = emulator_avd(root, '01 selected')
      unselected = emulator_avd(root, '02 unselected')
      locked = emulator_avd(root, '03 locked')
      snapshots = emulator_avd(root, '04 snapshots')
      legacy = emulator_avd(root, '05 legacy')
      override = emulator_avd(root, '06 custom')
      internal = emulator_avd(root, '07 internal')
      linked = emulator_avd(root, '08 linked')
      File.write(File.join(eligible, 'hardware-qemu.ini'),
                 "disk.cachePartition.path = #{root}/../avd/01 selected.avd/cache.img\n")
      File.write(File.join(eligible, 'multiinstance.lock'), '')
      File.write(File.join(locked, 'hardware-qemu.ini.lock'), 'locked')
      FileUtils.mkdir_p(File.join(snapshots, 'snapshots', 'default_boot'))
      File.write(File.join(legacy, 'snapshots.img'), 'legacy snapshots')
      File.write(File.join(override, 'config.ini'), "disk.cachePartition.path=/external/cache.img\n")
      File.open(File.join(internal, 'cache.img.qcow2'), 'r+b') { |file| file.seek(63); file.write("\x01") }
      FileUtils.rm(File.join(linked, 'cache.img'))
      File.symlink(File.join(unselected, 'cache.img'), File.join(linked, 'cache.img'))
      out, err, status = run_emulator_fixture(home, temp, definitions, <<~'ZSH')
        export ANDROID_AVD_HOME="$HOME/custom space/avd"
        unset HARMONY_EMULATOR_BIN
        DEVECO_STUDIO_HOME="$HOME"
        jobs_xcode_interactive() { return 0; }
        jobs_clean_emulator_stage
      ZSH
      assert status.success?, out + err
      assert_equal 'guest data', File.read(File.join(eligible, 'userdata-qemu.img'))
      refute File.exist?(File.join(eligible, 'cache.img'))
      refute File.exist?(File.join(eligible, 'cache.img.qcow2'))
      [unselected, locked, snapshots, legacy, override, internal, linked].each do |avd|
        assert File.exist?(File.join(avd, 'cache.img')), avd
        assert File.exist?(File.join(avd, 'cache.img.qcow2')), avd
      end
      log = Dir.glob(File.join(temp, 'JobsEmulatorCleanup.*/action.log')).fetch(0)
      assert_includes File.read(log), '01 selected.avd/cache.img.qcow2'
      [locked, snapshots, legacy, override, internal, linked].each do |avd|
        assert_includes File.read(log), avd
      end
    end
  end

  def test_android_skips_scan_and_blocks_reload_before_cache_pair_unlink
    fixture do |_directory, home, temp, definitions|
      root = File.join(home, '.android', 'avd')
      target = emulator_avd(root, 'Pixel')
      out, err, status = run_emulator_fixture(home, temp, definitions, <<~'ZSH')
        jobs_xcode_read() { REPLY="skip"; }
        jobs_emulator_scan_android() { print 'unexpected scan'; return 99; }
        jobs_emulator_platform_stage android "$HOME/.android/avd"
      ZSH
      assert status.success?, out + err
      assert_empty Dir.children(temp)
      out, err, status = run_emulator_fixture(home, temp, definitions, <<~'ZSH')
        jobs_clean_read_selection_review() {
          print -r -- 'new lock' > "$HOME/.android/avd/Pixel.avd/hardware-qemu.ini.lock"
          return 0
        }
        jobs_emulator_platform_stage android "$HOME/.android/avd"
      ZSH
      assert_equal 1, status.exitstatus, out + err
      assert File.exist?(File.join(target, 'cache.img'))
      assert File.exist?(File.join(target, 'cache.img.qcow2'))
    end
  end

  def test_android_returns_exact_staged_files_when_emulator_restarts
    fixture do |_directory, home, temp, definitions|
      root = File.join(home, '.android', 'avd')
      target = emulator_avd(root, 'Pixel')
      out, err, status = run_emulator_fixture(home, temp, definitions, <<~'ZSH')
        typeset -i checks=0
        functions -c jobs_emulator_recheck original_emulator_recheck
        jobs_emulator_recheck() {
          (( checks += 1 ))
          (( checks == 1 )) && original_emulator_recheck "$@"
        }
        jobs_emulator_platform_stage android "$HOME/.android/avd"
      ZSH
      assert_equal 1, status.exitstatus, out + err
      assert_equal 'temporary cache', File.read(File.join(target, 'cache.img'))
      assert_equal [0x514649fb, 3].pack('N2') + "\0" * 64, File.binread(File.join(target, 'cache.img.qcow2'))
      assert_empty Dir.glob(File.join(target, '.JobsEmulatorCleanup.*'))
    end
  end

  def test_regular_cache_preserves_custom_android_and_harmony_storage
    fixture do |_directory, home, temp, definitions|
      caches = File.join(home, 'Library', 'Caches')
      android = File.join(caches, 'AndroidCustom', 'nested', 'avd')
      harmony = File.join(caches, 'HarmonyCustom', 'instance')
      FileUtils.mkdir_p([android, harmony])
      File.write(File.join(harmony, 'config.ini'), "name=instance\nharmonyos.sdk.path=/example/sdk\n")
      out, err, status = run_runtime_fixture(home, temp, definitions, <<~'ZSH')
        export ANDROID_AVD_HOME="$HOME/Library/Caches/AndroidCustom/nested/avd"
        jobs_clean_cache_select_candidates() { /usr/bin/awk -F '\t' '$1 ~ /^[0-9]+$/ { print $1 }' "$1"; }
        jobs_clean_cache_confirm_selected() { return 0; }
        JOBS_CLEAN_CONFIRMED=1
        jobs_clean_prepare_runtime || exit $?
        jobs_clean_user_caches
      ZSH
      assert status.success?, out + err
      assert Dir.exist?(android)
      assert File.file?(File.join(harmony, 'config.ini'))
      assert_includes out + err, '识别到 Android 模拟器存储'
      assert_includes out + err, '识别到模拟器配置'
    end
  end

  def test_harmony_only_removes_single_confirmed_owned_log_and_rechecks_running_state
    fixture do |_directory, home, temp, definitions|
      instance = File.join(home, '鸿蒙 fixtures', 'Test phone')
      logs = File.join(instance, 'logs')
      shared = File.join(home, 'DevEco shared logs')
      FileUtils.mkdir_p([logs, shared])
      File.write(File.join(instance, 'config.ini'), "name=Test phone\nsdkPath=/example/sdk\n")
      File.write(File.join(instance, 'userdata.img'), 'guest data')
      File.write(File.join(logs, 'emulator.log'), 'log data')
      File.write(File.join(logs, 'secondary.log.1.gz'), 'rotated log')
      File.write(File.join(logs, 'user.img'), 'keep')
      File.write(File.join(shared, 'danger.log'), 'leave shared logs')
      File.symlink(File.join(shared, 'danger.log'), File.join(logs, 'linked.log'))
      tool = File.join(home, 'Emulator')
      File.write(tool, <<~'SH')
        #!/bin/sh
        case "$*" in
          -help) printf '%s\n' '-list [-details]' ;;
          '-list -details') cat "$HOME/devices.json" ;;
          *) exit 90 ;;
        esac
      SH
      File.chmod(0o700, tool)
      rows = [{ name: 'Test phone', uuid: 'mock-uuid', instancePath: instance, logPath: logs, isRunning: false }]
      File.write(File.join(home, 'devices.json'), JSON.generate(rows))
      File.write(File.join(home, 'running.json'), JSON.generate(rows.map { |row| row.merge(isRunning: true) }))
      File.write(File.join(home, 'shared.json'), JSON.generate(rows.map { |row| row.merge(logPath: shared) }))

      out, err, status = run_emulator_fixture(home, temp, definitions, <<~'ZSH')
        jobs_clean_read_selection_review() {
          /bin/cp "$HOME/running.json" "$HOME/devices.json"
        }
        jobs_emulator_platform_stage harmony "$HOME/Emulator"
      ZSH
      assert_equal 1, status.exitstatus, out + err
      assert File.exist?(File.join(logs, 'emulator.log'))
      FileUtils.cp(File.join(home, 'shared.json'), File.join(home, 'devices.json'))
      out, err, status = run_emulator_fixture(home, temp, definitions, 'jobs_emulator_platform_stage harmony "$HOME/Emulator"')
      assert status.success?, out + err
      assert File.exist?(File.join(shared, 'danger.log'))
      File.write(File.join(home, 'devices.json'), JSON.generate(rows))
      out, err, status = run_emulator_fixture(home, temp, definitions, 'jobs_emulator_platform_stage harmony "$HOME/Emulator"')
      assert status.success?, out + err
      refute File.exist?(File.join(logs, 'emulator.log'))
      assert File.exist?(File.join(logs, 'secondary.log.1.gz'))
      assert File.symlink?(File.join(logs, 'linked.log'))
      assert_equal 'leave shared logs', File.read(File.join(shared, 'danger.log'))
      assert_equal 'keep', File.read(File.join(logs, 'user.img'))
      assert_equal 'guest data', File.read(File.join(instance, 'userdata.img'))
    end
  end

  def test_harmony_multiple_installations_can_skip_or_clean_through_the_selected_tool
    fixture do |_directory, home, temp, definitions|
      install = File.join(home, 'DevEco fixtures')
      first = File.join(install, 'Contents/tools/emulator/Emulator')
      second = File.join(install, 'tools/emulator/Emulator')
      alias_path = File.join(install, 'emulator/Emulator')
      [first, second, alias_path].each { |path| FileUtils.mkdir_p(File.dirname(path)) }
      File.symlink(second, alias_path)
      [first, second].each do |tool|
        File.write(tool, <<~'SH')
          #!/bin/sh
          printf '%s\t%s\n' "$0" "$*" >> "$HOME/tool-calls"
          case "$*" in
            -help) printf '%s\n' '-list [-details]' ;;
            '-list -details') cat "$HOME/devices.json" ;;
            *) exit 90 ;;
          esac
        SH
        File.chmod(0o700, tool)
      end
      instance = File.join(home, '鸿蒙 fixtures', 'Phone')
      logs = File.join(instance, 'logs')
      target = File.join(logs, 'emulator.log')
      FileUtils.mkdir_p(logs)
      File.write(File.join(instance, 'config.ini'), "name=Phone\n")
      File.write(target, 'log data')
      rows = [{ name: 'Phone', uuid: 'mock-uuid', instancePath: instance, logPath: logs, isRunning: false }]
      File.write(File.join(home, 'devices.json'), JSON.generate(rows))

      setup = <<~'ZSH'
        unset HARMONY_EMULATOR_BIN TOOL_HOME
        DEVECO_STUDIO_HOME="$HOME/DevEco fixtures"
        jobs_emulator_android_roots() { return 0; }
        jobs_xcode_interactive() { return 0; }
        scan_prompts=0
        jobs_xcode_read() {
          (( scan_prompts += 1 ))
          REPLY=""
          if [[ "$JOBS_TEST_CHOICE" == left ]] && (( scan_prompts == 2 )); then
            print -r -- 'returned to scan prompt'
            REPLY=skip
          fi
        }
        fzf() {
          [[ "$1" != --version ]] || return 0
          /bin/cat > "$TMPDIR/harmony-sources"
          case "$JOBS_TEST_CHOICE" in
            skip) printf '\nSKIP\t跳过鸿蒙模拟器日志\n' ;;
            left) printf 'left\n'; return 1 ;;
            interrupt) return 130 ;;
            unknown) printf '\n3\t%s\n' "$HOME/unknown/Emulator" ;;
            selected) printf '\n2\t%s\n' "$DEVECO_STUDIO_HOME/tools/emulator/Emulator" ;;
            all) printf '\nALL\t全选 DevEco Emulator（默认焦点）\n' ;;
          esac
        }
      ZSH
      { 'skip' => 0, 'left' => 0, 'interrupt' => 130, 'unknown' => 1, 'selected' => 0, 'all' => 0 }.each do |choice, code|
        File.write(target, 'log data')
        FileUtils.rm_f(File.join(home, 'tool-calls'))
        out, err, status = run_emulator_fixture(home, temp, definitions,
                                               setup + "JOBS_TEST_CHOICE=#{choice}\njobs_clean_emulator_stage\n")
        assert_equal code, status.exitstatus, out + err
        assert_equal ["ALL\t全选 DevEco Emulator（默认焦点）", "SKIP\t跳过鸿蒙模拟器日志", "1\t#{first}", "2\t#{second}"],
                     File.readlines(File.join(temp, 'harmony-sources'), chomp: true)
        assert_includes out, 'returned to scan prompt' if choice == 'left'
        if %w[selected all].include?(choice)
          refute File.exist?(target)
          calls = File.readlines(File.join(home, 'tool-calls'), chomp: true)
          assert_equal(choice == 'all' ? [first, second] : [second], calls.map { |line| line.split("\t").first }.uniq)
          assert_equal 1, out.scan(/已清理：/).length
          assert_operator calls.count { |line| line.end_with?("\t-list -details") }, :>=, 2
        else
          assert File.exist?(target)
          refute File.exist?(File.join(home, 'tool-calls'))
        end
      end

      tool_log = File.join(home, 'tool-calls')
      File.write(tool_log, '')
      out, err, status = run_emulator_fixture(home, temp, definitions, setup + <<~'ZSH')
        HARMONY_EMULATOR_BIN="$DEVECO_STUDIO_HOME/Contents/tools/emulator/Emulator"
        fzf() { print -u2 'unexpected source menu'; return 88; }
        jobs_clean_emulator_stage
      ZSH
      assert status.success?, out + err
      assert_equal [first], File.readlines(tool_log).map { |line| line.split("\t").first }.uniq
      refute_includes out + err, 'unexpected source menu'
    end
  end

  def test_history_and_cache_links_never_follow_external_targets
    fixture do |directory, home, temp, definitions|
      external = File.join(directory, 'external')
      cache = File.join(home, 'Library/Caches')
      FileUtils.mkdir_p([external, cache])
      File.write(File.join(external, 'history'), 'external history')
      File.write(File.join(external, 'cache'), 'external cache')
      File.symlink(File.join(external, 'history'), File.join(home, '.zsh_history'))
      File.symlink(external, File.join(cache, 'linked'))
      File.write(File.join(cache, '.hidden'), 'cache')
      File.write(File.join(cache, "quote '\n$(touch escaped)"), 'cache')
      output, errors, status = run_fixture(home, temp, definitions, <<~'ZSH')
        jobs_disk_clean_history && exit 81
        jobs_clean_user_caches || exit $?
        [[ -d "$HOME/Library/Caches" && ! -e "$HOME/Library/Caches/.hidden" ]] || exit 82
      ZSH
      assert status.success?, output + errors
      assert_equal 'external history', File.read(File.join(external, 'history'))
      assert_equal 'external cache', File.read(File.join(external, 'cache'))
      assert_equal ['linked'], Dir.children(cache)
      refute File.exist?(File.join(directory, 'escaped'))
    end
  end

  def test_xcode_managed_roots_are_preserved_by_legacy_cache_cleanup
    fixture do |_directory, home, temp, definitions|
      cache = File.join(home, 'Library/Caches')
      FileUtils.mkdir_p(cache)
      protected_roots = %w[DeviceSupport CoreSimulator/Caches/dyld Xcode/DerivedData Xcode/Archives Xcode/UserData/Previews]
      protected_roots.each { |name| FileUtils.mkdir_p(File.join(home, 'Library/Developer', name)); File.write(File.join(home, 'Library/Developer', name, 'keep'), 'keep') }
      File.write(File.join(cache, 'ordinary'), 'remove')
      output, errors, status = run_fixture(home, temp, definitions, 'jobs_clean_user_caches')
      assert status.success?, output + errors
      protected_roots.each { |name| assert_equal 'keep', File.read(File.join(home, 'Library/Developer', name, 'keep')) }
      refute File.exist?(File.join(cache, 'ordinary'))
    end
  end

  def test_linked_spotlight_parent_and_outside_home_apps_are_not_moved
    fixture do |directory, home, temp, definitions|
      external = File.join(directory, 'outside/Build/Products/Debug-iphonesimulator/Fake.app')
      FileUtils.mkdir_p(external)
      File.symlink(File.join(directory, 'outside'), File.join(home, 'linked'))
      linked = File.join(home, 'linked/Build/Products/Debug-iphonesimulator/Fake.app')
      regular = File.join(home, 'build/Products/Debug-iphoneos/Owned.app')
      FileUtils.mkdir_p(regular)
      File.write(File.join(temp, 'candidates'), [linked, external, regular].join("\0") + "\0")
      output, errors, status = run_fixture(home, temp, definitions, <<~'ZSH')
        mdfind() { /bin/cat "$TMPDIR/candidates"; }
        LAUNCH_SERVICES_REGISTER=/nonexistent
        jobs_clean_move_indexed_build_apps_to_trash || exit $?
      ZSH
      assert status.success?, output + errors
      assert File.directory?(external)
      refute File.exist?(regular)
      assert_equal 1, Dir.glob(File.join(home, '.Trash/JobsDiskSpaceCleanup-DevelopmentApps.*/**/Owned.app')).length
    end
  end

  def test_cancelled_legacy_step_stops_remaining_pipeline
    fixture do |_directory, home, temp, definitions|
      output, errors, status = run_fixture(home, temp, definitions, <<~'ZSH')
        jobs_disk_clean_history() { return 0; }
        jobs_clean_move_indexed_build_apps_to_trash() { return 0; }
        jobs_clean_orphaned_simulators() { return 130; }
        jobs_clean_unregister_non_macos_development_apps() { print bypassed; return 0; }
        clean
      ZSH
      assert_equal 130, status.exitstatus, output + errors
      refute_includes output, 'bypassed'
    end
  end

  def test_legacy_spotlight_keeps_xcode_managed_build_products
    fixture do |_directory, home, temp, definitions|
      managed = File.join(home, 'Library/Developer/Xcode/DerivedData/Example/Build/Products/Debug-iphonesimulator/Keep.app')
      FileUtils.mkdir_p(managed)
      File.write(File.join(temp, 'candidates'), managed + "\0")
      output, errors, status = run_fixture(home, temp, definitions, <<~'ZSH')
        mdfind() { /bin/cat "$TMPDIR/candidates"; }
        LAUNCH_SERVICES_REGISTER=/nonexistent
        jobs_clean_move_indexed_build_apps_to_trash
      ZSH
      assert status.success?, output + errors
      assert File.directory?(managed), 'Xcode 跳过／未选项目不得在后续旧清理中移走'
      assert_empty Dir.children(File.join(home, '.Trash'))
    end
  end

  def test_cache_root_symbolic_link_is_preserved
    fixture do |directory, home, temp, definitions|
      external = File.join(directory, 'external')
      FileUtils.mkdir_p([external, File.join(home, 'Library')])
      File.write(File.join(external, 'keep'), 'keep')
      File.symlink(external, File.join(home, 'Library/Caches'))
      output, errors, status = run_fixture(home, temp, definitions, 'jobs_clean_user_caches')
      refute status.success?, output + errors
      assert_equal 'keep', File.read(File.join(external, 'keep'))
    end
  end

  def test_terminal_requires_empty_enter_for_legacy_cleanup
    fixture do |_directory, home, temp, definitions|
      %w[YES yes CANCEL].push(' ', '', nil).each do |answer|
        transcript = +''
        code = <<~'ZSH'
          source "$1"
          jobs_clean_xcode_stage() { return 0; }
          jobs_clean_emulator_stage() { return 0; }
      jobs_clean_developer_stage() { return 0; }
          jobs_clean_prepare_runtime() { print PREPARED; }
          clean() { print CLEANED; }
          main
        ZSH
        result = nil
        PTY.spawn({ 'HOME' => home, 'TMPDIR' => temp, 'NO_COLOR' => '1', 'TERM' => 'dumb' }, '/bin/zsh', '-c', code, '--', definitions) do |reader, writer, pid|
          Timeout.timeout(5) do
            begin
              transcript << reader.readpartial(4096) until transcript.include?('阅读自述后按回车继续'.b)
              writer.write("\n")
              transcript << reader.readpartial(4096) until transcript.include?('确认执行上述常规清理？'.b)
              writer.write(answer.nil? ? "\u0004" : answer + "\n")
              loop { transcript << reader.readpartial(4096) }
            rescue EOFError, Errno::EIO
              # 子进程退出后 PTY 会关闭。
            end
          end
          _, result = Process.wait2(pid)
        end
        assert_includes transcript, '确认执行上述常规清理？'.b
        assert_equal(answer == '' ? 0 : 130, result.exitstatus, transcript)
        assert_equal(answer == '', transcript.include?('PREPARED'), transcript)
        assert_equal(answer == '', transcript.include?('CLEANED'), transcript)
      end
    end
  end

  def test_left_at_cache_confirmation_reopens_selection_and_requires_a_fresh_enter
    fixture do |_directory, home, temp, definitions|
      caches = File.join(home, 'Library/Caches')
      FileUtils.mkdir_p(caches)
      %w[first-cache second-cache].each { |name| File.write(File.join(caches, name), name) }
      code = <<~'ZSH'
        JOBS_MAC_ENV_SOURCE_MODE=1
        source "$1"
        LOG_FILE="$TMPDIR/fixture.log"
        : > "$LOG_FILE"
        JOBS_CLEAN_CONFIRMED=1
        picker_round=0
        jobs_clean_cache_select_candidates() {
          (( picker_round += 1 ))
          local name=first-cache
          (( picker_round == 1 )) || name=second-cache
          /usr/bin/awk -F '\t' -v name="$name" 'index($2, name) == 1 {print $1}' "$1"
        }
        jobs_clean_cache_remove_snapshot() {
          print -r -- "${1:t}" >> "$TMPDIR/approved"
        }
        jobs_test_terminal_mode() {
          # BSD 终端从非规范模式恢复时可能标记待重显。比较其它终端设置。
          /bin/stty -a | /usr/bin/tr '\n\t' '  ' | /usr/bin/sed -E 's/ -?pendin / /; s/ +/ /g'
        }
        terminal_mode="$(jobs_test_terminal_mode)" || exit 1
        jobs_clean_user_caches || exit $?
        [[ "$terminal_mode" == "$(jobs_test_terminal_mode)" ]]
      ZSH
      transcript = ''.b
      result = nil
      prompt = '确认仅删除以上已选用户缓存？'.b
      environment = { 'HOME' => home, 'TMPDIR' => temp, 'NO_COLOR' => '1', 'TERM' => 'dumb' }
      PTY.spawn(environment, '/bin/zsh', '-c', code, '--', definitions) do |reader, writer, pid|
        begin
          Timeout.timeout(8) do
            transcript << reader.readpartial(4096) until transcript.include?(prompt)
            writer.write("\e[D")
            writer.flush
            transcript << reader.readpartial(4096) until transcript.scan(prompt).length == 2
            refute File.exist?(File.join(temp, 'approved')), transcript
            writer.write("\n")
            writer.flush
            loop { transcript << reader.readpartial(4096) }
          end
        rescue EOFError, Errno::EIO
          # 子进程结束后 PTY 关闭。
        rescue Timeout::Error
          Process.kill('TERM', pid) rescue nil
          flunk transcript
        rescue StandardError, Minitest::Assertion
          Process.kill('TERM', pid) rescue nil
          raise
        ensure
          _, result = Process.wait2(pid)
        end
      end
      assert result.success?, transcript
      assert_equal 2, transcript.scan(prompt).length, transcript
      assert_equal ["second-cache\n"], File.readlines(File.join(temp, 'approved')), transcript
      assert_equal %w[first-cache second-cache], Dir.children(caches).sort
    end
  end

  def test_cache_directory_replaced_after_snapshot_keeps_new_contents
    fixture do |_directory, home, temp, definitions|
      cache = File.join(home, 'Library/Caches')
      FileUtils.mkdir_p(cache)
      File.write(File.join(cache, 'same-name'), 'original')
      output, errors, status = run_fixture(home, temp, definitions, <<~'ZSH')
        functions[original_reliable_path]="${functions[jobs_disk_clean_reliable_path]}"
        path_checks=0
        jobs_disk_clean_reliable_path() {
          (( path_checks += 1 ))
          if (( path_checks == 2 )); then
            /bin/mv "$HOME/Library/Caches" "$HOME/Library/Caches.original"
            /bin/mkdir "$HOME/Library/Caches"
            print -n -r -- replacement > "$HOME/Library/Caches/same-name"
          fi
          original_reliable_path "$@"
        }
        jobs_clean_user_caches
      ZSH
      refute status.success?, output + errors
      assert_equal 'replacement', File.read(File.join(cache, 'same-name'))
      assert_equal 'original', File.read(File.join(home, 'Library/Caches.original/same-name'))
    end
  end

  def test_history_parent_replaced_with_link_keeps_external_history
    fixture do |directory, home, temp, definitions|
      sessions = File.join(home, '.zsh_sessions')
      external = File.join(directory, 'external-history')
      FileUtils.mkdir_p([sessions, external])
      File.write(File.join(sessions, 'one.history'), 'original')
      File.write(File.join(external, 'one.history'), 'external')
      File.write(File.join(temp, 'external-path'), external)
      output, errors, status = run_fixture(home, temp, definitions, <<~'ZSH')
        functions[original_reliable_path]="${functions[jobs_disk_clean_reliable_path]}"
        history_checks=0
        jobs_disk_clean_reliable_path() {
          if [[ "$1" == "$HOME/.zsh_sessions/one.history" ]]; then
            (( history_checks += 1 ))
            if (( history_checks == 2 )); then
              /bin/mv "$HOME/.zsh_sessions" "$HOME/.zsh_sessions.original"
              /bin/ln -s "$(<"$TMPDIR/external-path")" "$HOME/.zsh_sessions"
            fi
          fi
          original_reliable_path "$@"
        }
        jobs_disk_clean_history
      ZSH
      refute status.success?, output + errors
      assert_equal 'external', File.read(File.join(external, 'one.history'))
      assert_equal 'original', File.read(File.join(home, '.zsh_sessions.original/one.history'))
    end
  end
end
