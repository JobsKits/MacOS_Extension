# frozen_string_literal: true
# 在临时配置和命令替身下验证统一管理计划，不构建、登记扩展或刷新 Finder。
# JOBS_TERMINAL_STYLE_GUARD_V1_BEGIN
if $PROGRAM_NAME == __FILE__
  # 直接运行时由 fork 父进程保护配色；子进程继续原文件，不重放 Ruby 参数和预载模块。
  def jobs_terminal_style_bootstrap_v1
    return unless $PROGRAM_NAME == __FILE__
    plain = lambda do
      ENV.update('PLAIN_OUTPUT' => '1', 'NO_COLOR' => '1', 'FORCE_COLOR' => '0',
                 'CLICOLOR' => '0', 'ANSI_COLORS_DISABLED' => '1', 'npm_config_color' => 'false')
    end
    notify = lambda do |message|
      encoding = $stderr.external_encoding || Encoding::UTF_8
      $stderr.write((message + "\n").encode(encoding, invalid: :replace, undef: :replace))
    end
    return unless $stdin.tty? && $stdout.tty?
    return if ENV.key?('NO_COLOR') || ENV['PLAIN_OUTPUT'] == '1' ||
              ENV['IS_SOURCETREE_RUNTIME'] == '1' ||
              ENV.keys.any? { |key| key.match?(/\A(?:SOURCETREE|SOURCE_TREE)/i) }
    return if ['', 'dumb'].include?(ENV.fetch('TERM', ''))
    if File::ALT_SEPARATOR == '\\' || !Process.respond_to?(:fork) ||
       Thread.list.length > 1 || ENV['TMUX'] || ENV['STY']
      plain.call
      return
    end
    tty_name = IO.popen(['tty'], err: File::NULL, &:read).strip
    groups = IO.popen(['ps', '-o', 'pgid=', '-o', 'tpgid=', '-p', Process.pid.to_s], err: File::NULL, &:read).split
    unless tty_name.match?(%r{\A/dev/[A-Za-z0-9_./-]+\z}) && groups.length == 2 &&
           groups.all? { |group| group.match?(/\A\d+\z/) } && groups[0].to_i > 0 && groups[0] == groups[1]
      plain.call
      return
    end
    owner = ENV['JOBS_TERMINAL_STYLE_OWNER']
    if ENV['JOBS_TERMINAL_STYLE_TTY'] == tty_name && owner && owner.match?(/\A\d+\z/)
      begin
        Process.kill(0, owner.to_i)
        return
      rescue Errno::ESRCH, Errno::EPERM
      end
    end
    require 'io/console'
    require 'tmpdir'
    if Thread.list.length > 1
      plain.call
      return
    end
    tty = File.open('/dev/tty', 'r+')
    tty.binmode
    tty.sync = true
    keys = ['10', '11', '12'] + (0..15).map { |index| "4;#{index}" }
    palette = %w[000000 ff5f56 5fd787 ffd75f 5fafff d787ff 5fd7ff eeeeee
                 9e9e9e ff8787 87ffaf ffff87 87bfff ffafff afffff ffffff]
    targets = { '10' => 'ffffff', '11' => '000000', '12' => 'ffffff' }
    palette.each_with_index { |color, index| targets["4;#{index}"] = color }
    query = lambda do |key|
      tty.write("\e]#{key};?\a")
      bytes = ''.b
      deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 0.3
      loop do
        remaining = deadline - Process.clock_gettime(Process::CLOCK_MONOTONIC)
        return nil if remaining <= 0 || !IO.select([tty], nil, nil, remaining)
        piece = tty.read_nonblock(256, exception: false)
        next if piece == :wait_readable
        return nil unless piece && !piece.empty?
        bytes << piece
        return nil if bytes.bytesize > 256 || !bytes.start_with?("\e".b)
        break if bytes.end_with?("\a".b) || bytes.end_with?("\e\\".b)
      end
      match = bytes.match(/\A\e\]#{Regexp.escape(key)};rgb:([0-9a-fA-F]{1,4})\/([0-9a-fA-F]{1,4})\/([0-9a-fA-F]{1,4})(?:\a|\e\\)\z/n)
      return nil unless match
      components = match.captures.map { |hex| (hex.to_i(16) * 65535.0 / (16**hex.length - 1)).round }
      { raw: bytes, rgb: components }
    rescue IOError, SystemCallError
      nil
    end
    snapshot = lambda do
      values = {}
      tty.raw(min: 0, time: 0, intr: true) do
        keys.each do |key|
          value = query.call(key)
          return nil unless value
          values[key] = value
        end
      end
      values
    rescue IOError, SystemCallError, ArgumentError
      nil
    end
    original = snapshot.call
    unless original
      notify.call('终端不支持完整配色保存，或启动时收到其它输入；保留原配色并使用纯文本。')
      tty.close
      plain.call
      return
    end
    directory = Dir.mktmpdir('jobs-terminal-style-')
    recovery = File.join(directory, 'restore.sh')
    original_bytes = keys.map { |key| original.fetch(key).fetch(:raw) }.join
    recovery_source = "#!/bin/sh\n" \
      "[ -t 0 ] && [ \"$(tty)\" = '#{tty_name}' ] || { printf '请在原终端运行恢复入口。\\n' >&2; exit 1; }\n" \
      "printf '本操作会覆盖此终端当前配色。确认恢复脚本启动前的配色，请输入 YES：' >&2\n" \
      "IFS= read -r jobs_restore_choice\n[ \"$jobs_restore_choice\" = YES ] || exit 1\n" \
      "printf '%s\\033[0m' '#{original_bytes}' > /dev/tty\n"
    File.open(recovery, File::WRONLY | File::CREAT | File::EXCL, 0o600) do |file|
      file.binmode
      file.write(recovery_source.b)
    end
    notify.call("本次终端临时使用黑底白字；强退后恢复入口：sh \"#{recovery}\"")
    changed = false
    applied = nil
    # 比较仍生效的本轮颜色，只恢复未被用户另行修改的项。
    cleanup = lambda do
      current = applied && snapshot.call
      unless current
        notify.call("终端配色未能安全自动恢复；确认覆盖当前配色后可运行：sh \"#{recovery}\"")
        return false
      end
      conflicts = []
      restore_bytes = ''.b
      keys.each do |key|
        if current.fetch(key).fetch(:rgb) == applied.fetch(key).fetch(:rgb)
          restore_bytes << original.fetch(key).fetch(:raw)
        else
          conflicts << key
        end
      end
      tty.write(restore_bytes + "\e[0m".b)
      if conflicts.empty?
        File.unlink(recovery)
        Dir.rmdir(directory)
        true
      else
        notify.call("检测到运行期间的配色变更，已保留这些项：#{conflicts.join(' ')}")
        notify.call("确认要覆盖后续改色时才使用恢复入口：sh \"#{recovery}\"")
        false
      end
    rescue IOError, SystemCallError
      notify.call("终端配色未能安全自动恢复；确认覆盖当前配色后可运行：sh \"#{recovery}\"")
      false
    end
    child_pid = nil
    guardian = false
    interrupted = nil
    previous_signals = {}
    %w[INT TERM HUP].each do |name|
      previous_signals[name] = Signal.trap(name) do
        interrupted = name
        if child_pid && name != 'INT'
          begin
            Process.kill(name, child_pid)
          rescue Errno::ESRCH
          end
        end
      end
    end
    begin
      changed = true
      tty.write(targets.map { |key, color| "\e]#{key};##{color}\a" }.join + "\e[0m")
      applied = snapshot.call
      unless applied
        notify.call('无法核实本次临时配色，已停止启动业务。')
        raise SystemExit, 1
      end
      desired = targets.all? do |key, hex|
        rgb = hex.scan(/../).map { |component| component.to_i(16) * 257 }
        applied.fetch(key).fetch(:rgb).zip(rgb).all? { |actual, expected| (actual - expected).abs <= 255 }
      end
      unless desired
        notify.call('终端未接受本次配色，恢复后使用纯文本。')
        restored = cleanup.call
        changed = false
        raise SystemExit, 1 unless restored
        plain.call
        return
      end
      if interrupted
        raise SystemExit, 128 + Signal.list.fetch(interrupted)
      end
      if Thread.list.length > 1
        restored = cleanup.call
        changed = false
        raise SystemExit, 1 unless restored
        plain.call
        return
      end
      $stdout.flush
      $stderr.flush
      begin
        child_pid = Process.fork
      rescue NotImplementedError, SystemCallError
        restored = cleanup.call
        changed = false
        raise SystemExit, 1 unless restored
        plain.call
        return
      end
      unless child_pid
        changed = false
        ENV['JOBS_TERMINAL_STYLE_TTY'] = tty_name
        ENV['JOBS_TERMINAL_STYLE_OWNER'] = Process.ppid.to_s
        raise SystemExit, 128 + Signal.list.fetch(interrupted) if interrupted
        return
      end
      guardian = true
      result = nil
      loop do
        begin
          _, result = Process.wait2(child_pid)
          break
        rescue Interrupt, Errno::EINTR
        end
      end
      status_code = result.exitstatus || 128 + result.termsig
      %w[INT TERM HUP].each { |name| Signal.trap(name, 'IGNORE') }
      restored = cleanup.call
      changed = false
      status_code = 1 if !restored && status_code.zero?
      tty.close
      Process.exit!(status_code)
    ensure
      if changed
        %w[INT TERM HUP].each { |name| Signal.trap(name, 'IGNORE') }
        cleanup.call
      end
      previous_signals.each { |name, handler| Signal.trap(name, handler) } unless guardian
      tty.close unless tty.closed?
    end
  rescue IOError, SystemCallError, LoadError => error
    if guardian
      notify.call("终端保护监督进程异常：#{error.message}")
      Process.exit!(1)
    end
    raise SystemExit, 1 if changed
    notify.call("终端保护不可用，使用纯文本：#{error.message}")
    plain.call
  end
  jobs_terminal_style_bootstrap_v1

end
# JOBS_TERMINAL_STYLE_GUARD_V1_END

require 'minitest/autorun'
require 'open3'
require 'tmpdir'
require 'fileutils'

require_relative '../SourceLayoutHelper.rb/SourceLayoutHelper'

class FinderManagerTests < Minitest::Test
  ROOT = File.expand_path('..', File.dirname(__dir__))
  MANAGER = JobsSourceLayout.file(File.join(ROOT, 'Scripts/【MacOS】ManageFinderExtensions.zsh/【MacOS】ManageFinderExtensions.zsh'))

  def run_definitions(checks, *arguments, stdin: '', replacements: {}, real_location: false)
    source = File.read(MANAGER).sub(/^main "\$@"\s*\z/, '')
    replacements.each { |from, to| source = source.gsub(from, to) }
    Dir.mktmpdir('jobs-finder-manager-') do |directory|
      fixture = File.join(directory, '管理 定义.zsh')
      # These cases isolate shared feature configuration; location guards have separate filesystem fixtures.
      location_guards = real_location ? '' : "selected_location_has_app() { return 0; }\nanother_location_is_active() { return 1; }\n"
      File.write(fixture, source + "\nLOG_FILE=/dev/null\n" + location_guards + checks)
      Open3.capture3('/bin/zsh', fixture, *arguments, stdin_data: stdin)
    end
  end

  # 使用临时App节点保留真实排队与终态逻辑，系统登记仅记录调用。
  def run_registration_finalization(checks, verification_code: 0, replacements: {})
    Dir.mktmpdir('jobs-final-registration-') do |directory|
      %w[disk-space-info file-hash].each { |key| FileUtils.mkdir_p(File.join(directory, "#{key}.app")) }
      setup = <<~'ZSH'
        fixture_apps="$1"
        verification_code="$2"
        verification_calls=0
        app_path_for_key() { print -r -- "$fixture_apps/$1.app"; }
        functions -c install_feature fixture_actual_install_feature
        ensure_feature_projects_exist() { return 0; }
        install_feature() { print -r -- "DEPLOY:$1"; return 0; }
        load_deployment_support() { return 0; }
        jobs_deployment_verify_registrations() {
          (( verification_calls += 1 ))
          [[ "$1|$2|$3" == '60|150|2' ]] || return 97
          print -r -- "VERIFY:$#"
          return "$verification_code"
        }
        parse_feature_selection disk-space-info,file-hash || exit 98
        MANAGEMENT_ACTION=install
      ZSH
      run_definitions(setup + checks, directory, verification_code.to_s, replacements: replacements)
    end
  end

  # 只在双仓工作区读真实清单，独立 Finder 包不依赖 PowerShell 或 Windows 源码。
  def test_cross_platform_catalog_matches_reviewed_menu_ids
    explorer = File.expand_path('../WindowsOS@Extension', ROOT)
    skip '独立 Finder 工作区' unless File.directory?(explorer)
    report = File.expand_path('../.项目相关报告/双端右键菜单回归巡检.md', ROOT)
    rows = File.readlines(report).grep(/^\| \d+ \|/).map { |row| row.scan(/`([a-z0-9_-]+)`/).flatten }
    output, errors, status = run_definitions('print -l -r -- "${SELECTABLE_FUNCTION_IDS[@]}"')
    assert status.success?, errors
    assert_equal rows.map(&:first), output.lines.map(&:chomp), 'macOS 可选 ID 或默认顺序与对照表不一致'
    skip '跨端清单检查需要 pwsh' unless ENV.fetch('PATH', '').split(':').any? { |dir| File.executable?(File.join(dir, 'pwsh')) }
    query = <<~'POWERSHELL'
      $ErrorActionPreference = 'Stop'
      Import-Module ./管理面板/Scripts/Catalog.psm1 -DisableNameChecking
      Get-JobsSelectableFeatures -Packages (Get-JobsFeaturePackages -Root $PWD.Path) | ForEach-Object Id
    POWERSHELL
    output, errors, status = Open3.capture3('pwsh', '-NoProfile', '-NonInteractive', '-Command', query, chdir: explorer)
    assert status.success?, errors
    expected = rows.map { |row| row[1] }.compact.uniq + %w[open-visual-studio flutter-package frontend-rn-project-setup]
    actual = output.lines.map(&:chomp)
    assert_equal actual.uniq, actual, 'Windows 可选 ID 重复'
    assert_empty expected - actual, 'Windows 缺少已核对的功能'
    assert_empty actual - expected, 'Windows 出现未核对的功能'
  end

  def test_environment_update_scope_deduplicates_and_maps_the_independent_project
    %w[install uninstall].each do |operation|
      output, errors, status = run_definitions(<<~'ZSH', operation)
        parse_management_options --action "$1" --scope environment-update --features environment-update,environment-update --non-interactive || exit $?
        parse_feature_selection "$CLI_FEATURES" || exit $?
        print -r -- "$MANAGEMENT_ACTION|${(j:,:)SELECTED_KEYS}|${(j:,:)SELECTED_FUNCTION_IDS}"
        print -r -- "${FEATURE_PROJECT_DIR[environment-update]}|${FEATURE_SCHEME[environment-update]}|${FEATURE_APP_ID[environment-update]}|${FEATURE_EXTENSION_ID[environment-update]}"
        print -r -- "${#FEATURE_KEYS}|${#SELECTABLE_FUNCTION_IDS}"
      ZSH
      assert status.success?, output + errors
      assert_equal "#{operation}|environment-update|environment-update\nJobsEnvironmentUpdater|JobsEnvironmentUpdater|com.jobs.environmentupdater|com.jobs.environmentupdater.findersync\n26|226\n", output
    end
  end

  def test_mermaid_export_scope_deduplicates_and_maps_the_independent_project
    %w[install uninstall].each do |operation|
      output, errors, status = run_definitions(<<~'ZSH', operation)
        parse_management_options --action "$1" --scope mermaid-export --features mermaid-export,mermaid-export --non-interactive || exit $?
        parse_feature_selection "$CLI_FEATURES" || exit $?
        print -r -- "$MANAGEMENT_ACTION|${(j:,:)SELECTED_KEYS}|${(j:,:)SELECTED_FUNCTION_IDS}"
        print -r -- "${FEATURE_PROJECT_DIR[mermaid-export]}|${FEATURE_SCHEME[mermaid-export]}|${FEATURE_APP_ID[mermaid-export]}|${FEATURE_EXTENSION_ID[mermaid-export]}"
        print -r -- "${#FEATURE_KEYS}|${#SELECTABLE_FUNCTION_IDS}"
      ZSH
      assert status.success?, output + errors
      assert_equal "#{operation}|mermaid-export|mermaid-export\nJobsMermaidExporter|JobsMermaidExporter|com.jobs.mermaidexporter|com.jobs.mermaidexporter.findersync\n26|226\n", output
    end
  end

  def test_git_init_has_an_independent_project_and_remains_separate_from_git_pull
    %w[install uninstall].each do |operation|
      output, errors, status = run_definitions(<<~'ZSH', operation, ROOT)
        WORKSPACE_DIR="$2"
        parse_management_options --action "$1" --scope git-init --features git-init,git-init --non-interactive || exit $?
        select_management_features || exit $?
        feature_projects_ready || exit 1
        print -r -- "$MANAGEMENT_ACTION|${(j:,:)SELECTED_KEYS}|${(j:,:)SELECTED_FUNCTION_IDS}"
        print -r -- "${FEATURE_SCHEME[git-init]}|${FEATURE_APP_ID[git-init]}|${FEATURE_EXTENSION_ID[git-init]}"
        project_file_for_key git-init
        validate_feature_scope git-pull 2>/dev/null && exit 97
        exit 0
      ZSH
      assert status.success?, output + errors
      assert_equal ["#{operation}|git-init|git-init",
                    'JobsGitInitializer|com.jobs.gitinitializer|com.jobs.gitinitializer.findersync',
                    File.join(ROOT, '【MacOS】新建Git本地仓并同步/JobsGitInitializer.xcodeproj')], output.lines.map(&:chomp)
    end
  end

  def test_independent_folder_actions_have_separate_projects
    {
      'github-create' => ['JobsGitHubCreator', '【MacOS】仅创建GitHub远程仓库'],
      'github-init-push' => ['JobsGitHubSync', '【MacOS】创建GitHub仓库并同步'],
      'git-filter' => ['JobsGitFilter', '【MacOS】配置 Git 过滤器'],
      'project-website' => ['JobsProjectWebsite', '【MacOS】打开项目官网']
    }.each do |id, (app, directory)|
      %w[install uninstall].each do |operation|
        output, errors, status = run_definitions(<<~'ZSH', operation, ROOT, id)
          WORKSPACE_DIR="$2"
          parse_management_options --action "$1" --scope "$3" --features "$3,$3" --non-interactive || exit $?
          select_management_features || exit $?
          feature_projects_ready || exit 1
          print -r -- "$MANAGEMENT_ACTION|${(j:,:)SELECTED_KEYS}|${(j:,:)SELECTED_FUNCTION_IDS}"
          print -r -- "${FEATURE_SCHEME[$3]}|${FEATURE_APP_ID[$3]}|${FEATURE_EXTENSION_ID[$3]}"
          project_file_for_key "$3"
          validate_feature_scope git-init 2>/dev/null && exit 96
          validate_feature_scope git-push 2>/dev/null && exit 97
          exit 0
        ZSH
        assert status.success?, output + errors
        identifier = "com.jobs.#{app.delete_prefix('Jobs').downcase}"
        assert_equal ["#{operation}|#{id}|#{id}", "#{app}|#{identifier}|#{identifier}.findersync",
                      File.join(ROOT, directory, "#{app}.xcodeproj")], output.lines.map(&:chomp)
      end
    end
  end

  def test_git_write_switches_work_individually
    %w[git-add git-add-commit git-add-commit-push git_empty_commit_push git-add-to-parent].product(%w[install uninstall]).each do |id, operation|
      output, errors, status = run_definitions(<<~'ZSH', operation, id)
        parse_management_options --action "$1" --scope "$2" --features "$2" --non-interactive || exit $?
        select_management_features || exit $?
        print -r -- "$MANAGEMENT_ACTION|${(j:,:)SELECTED_KEYS}|${(j:,:)SELECTED_FUNCTION_IDS}"
        print -r -- "terminal:$TERMINAL_OPENER_ENABLED_FEATURES"
        validate_feature_scope git-push 2>/dev/null && exit 96
        exit 0
      ZSH
      assert status.success?, output + errors
      assert_equal ["#{operation}|project-tools|#{id}", "terminal:"], output.lines.map(&:chomp)
    end
  end

  def test_git_push_shares_the_project_tools_host_but_not_the_pull_switch
    %w[install uninstall].each do |operation|
      output, errors, status = run_definitions(<<~'ZSH', operation, ROOT)
        WORKSPACE_DIR="$2"
        parse_management_options --action "$1" --scope git-push --features git-push,git-push --non-interactive || exit $?
        select_management_features || exit $?
        feature_projects_ready || exit 1
        print -r -- "$MANAGEMENT_ACTION|${(j:,:)SELECTED_KEYS}|${(j:,:)SELECTED_FUNCTION_IDS}"
        print -r -- "${FEATURE_SCHEME[project-tools]}|${FEATURE_EXTENSION_ID[project-tools]}"
        project_file_for_key project-tools
        validate_feature_scope git-init 2>/dev/null && exit 96
        validate_feature_scope git-pull 2>/dev/null && exit 97
        exit 0
      ZSH
      assert status.success?, output + errors
      assert_equal ["#{operation}|project-tools|git-push",
                    'JobsProjectTools|com.jobs.JobsProjectTools.FinderSyncExtension',
                    File.join(ROOT, '【MacOS】IDE 项目工具 ／ Git操作/JobsProjectTools.xcodeproj')], output.lines.map(&:chomp)
    end
  end

  def test_open_readme_maps_to_its_own_host_and_folder
    %w[install uninstall].each do |operation|
      output, errors, status = run_definitions(<<~'ZSH', operation, ROOT)
        WORKSPACE_DIR="$2"
        parse_management_options --action "$1" --scope open-readme --features open-readme,open-readme --non-interactive || exit $?
        select_management_features || exit $?
        feature_projects_ready || exit 1
        print -r -- "$MANAGEMENT_ACTION|${(j:,:)SELECTED_KEYS}|${(j:,:)SELECTED_FUNCTION_IDS}"
        print -r -- "${FEATURE_SCHEME[open-readme]}|${FEATURE_APP_ID[open-readme]}|${FEATURE_EXTENSION_ID[open-readme]}"
        project_file_for_key open-readme
      ZSH
      assert status.success?, output + errors
      assert_equal ["#{operation}|open-readme|open-readme",
                    'JobsReadmeOpener|com.jobs.readmeopener|com.jobs.readmeopener.findersync',
                    File.join(ROOT, '【MacOS】打开 README.md/JobsReadmeOpener.xcodeproj')], output.lines.map(&:chomp)
    end
  end

  def test_language_menu_plan_and_configuration_remain_isolated
    Dir.mktmpdir('jobs-language-controls-') do |directory|
      config = File.join(directory, 'language-tools-features.conf')
      File.write(config, 'language-rust-doctor,language-go-vet')
      output, errors, status = run_definitions(<<~'ZSH', config)
        LANGUAGE_FEATURE_CONFIG_PATH="$1"
        parse_management_options --action install --scope language-rust --features language-rust-run --non-interactive || exit 90
        validate_feature_scope language-java-run 2>/dev/null && exit 91
        validate_feature_scope language-rust-clean || exit 92
        validate_group_configuration language-tools language-rust-doctor,language-rust-doctor && exit 93
        validate_group_configuration language-tools language-go-clippy && exit 94
        validate_group_configuration language-tools frontend-web-run && exit 95
        [[ "${SELECTABLE_FUNCTION_TITLE[language-cpp-build]}" == 'C++ · 调试构建' ]] || exit 96
        [[ "${SELECTABLE_FUNCTION_TITLE[language-python-build]}" == 'Python · 构建分发包' ]] || exit 97
        [[ "${#LANGUAGE_FUNCTION_IDS}" == 52 ]] || exit 98
        parse_feature_selection language-rust-run,language-rust-run || exit 99
        [[ "${(j:,:)SELECTED_KEYS}" == language-tools && "$LANGUAGE_TOOLS_ENABLED_FEATURES" == language-rust-run ]] || exit 100
        build_feature() { return 0; }
        deploy_feature_to_applications() { ROOT_DEPLOYMENT_ACTIVE=0; return 0; }
        register_and_enable_feature() { return 0; }
        with_frontend_configuration_lock install_feature language-tools || exit 101
        [[ "$(<"$1")" == language-rust-doctor,language-go-vet,language-rust-run ]] || exit 102
        run_independent_uninstall() { print -r -- removing-last-feature; return 0; }
        parse_feature_selection language-rust-doctor,language-rust-run || exit 103
        with_frontend_configuration_lock uninstall_feature language-tools || exit 104
        [[ "$(<"$1")" == language-go-vet ]] || exit 105
        parse_feature_selection language-go-vet || exit 106
        with_frontend_configuration_lock uninstall_feature language-tools
      ZSH
      assert status.success?, "exit=#{status.exitstatus} #{output} #{errors}"
      assert_equal 1, output.scan(/removing-last-feature/).length
    end
  end

  def test_frontend_tools_uninstall_keeps_other_actions_in_all_project_types
    Dir.mktmpdir('jobs-frontend-config-') do |directory|
      config = File.join(directory, 'frontend-tools-features.conf')
      File.write(config, 'frontend-rn,frontend-android-build,frontend-web-pull')
      output, errors, status = run_definitions(<<~'ZSH', config)
        FRONTEND_FEATURE_CONFIG_PATH="$1"
        parse_feature_selection frontend-rn-run,frontend-rn-run || exit $?
        [[ "${(j:,:)SELECTED_KEYS}" == frontend-tools && "$FRONTEND_TOOLS_ENABLED_FEATURES" == frontend-rn-run ]] || exit 1
        frontend_installed_provider_supports_leaves() { return 0; }
        run_independent_uninstall() { print -r -- unexpected-uninstall; return 97; }
        with_frontend_configuration_lock uninstall_feature frontend-tools
      ZSH
      assert status.success?, output + errors
      refute_includes output, 'unexpected-uninstall'
      assert_equal %w[configure build pull export import upgrade automation doctor clean].map { |action| "frontend-rn-#{action}" } +
        %w[frontend-android-build frontend-web-pull], File.read(config).split(',')
    end
  end

  def test_frontend_legacy_host_is_registered_before_rewriting_shared_selections
    Dir.mktmpdir('jobs-frontend-legacy-') do |directory|
      config = File.join(directory, 'frontend-tools-features.conf')
      %w[0 96].each do |registration_result|
        File.write(config, 'frontend-rn,frontend-web')
        output, errors, status = run_definitions(<<~'ZSH', config, registration_result)
          FRONTEND_FEATURE_CONFIG_PATH="$1"
          registration_result="$2"
          parse_feature_selection frontend-rn-run || exit $?
          frontend_installed_provider_supports_leaves() { return 1; }
          ensure_feature_projects_exist() { return 0; }
          build_feature() { return 0; }
          deploy_feature_to_applications() { ROOT_DEPLOYMENT_ACTIVE=0; return 0; }
          register_and_enable_feature() {
            [[ "$(<"$FRONTEND_FEATURE_CONFIG_PATH")" == frontend-rn,frontend-web ]] || return 97
            print -r -- verified-original-config
            return "$registration_result"
          }
          with_frontend_configuration_lock uninstall_feature frontend-tools
        ZSH
        assert_equal registration_result.to_i, status.exitstatus, output + errors
        assert_includes output, 'verified-original-config'
        if status.success?
          remaining = File.read(config).split(',')
          assert_equal 19, remaining.size
          assert_includes remaining, 'frontend-rn-build'
          assert_includes remaining, 'frontend-web-run'
          refute_includes remaining, 'frontend-rn-run'
        else
          assert_equal 'frontend-rn,frontend-web', File.read(config)
        end
      end
    end
  end

  def test_frontend_legacy_scope_expands_without_authorizing_another_project
    output, errors, status = run_definitions(<<~'ZSH')
      parse_management_options --action install --scope frontend-rn --features frontend-rn-run --non-interactive || exit $?
      print -r -- "${#${(s:,:)FEATURE_SCOPE}}"
      validate_feature_scope frontend-android-run 2>/dev/null && exit 96
      parse_feature_selection frontend-rn,frontend-rn-run || exit $?
      print -r -- "${#SELECTED_KEYS}|${#SELECTED_FUNCTION_IDS}"
      expand_frontend_feature_tokens frontend-rn,frontend-rn-run configuration && exit 97
      validate_feature_scope frontend-harmony-open-deveco 2>/dev/null && exit 98
      harmony="$(expand_frontend_feature_tokens frontend-harmony configuration)" || exit $?
      print -r -- "${#${(s:,:)harmony}}|${harmony##*,}"
      print -r -- "${SELECTABLE_FUNCTION_TITLE[frontend-harmony-open-deveco]}"
      expand_frontend_feature_tokens frontend-web-open-deveco configuration && exit 99
      exit 0
    ZSH
    assert status.success?, output + errors
    assert_equal "10\n1|10\n11|frontend-harmony-open-deveco\n鸿蒙 · 用 DevEco-Studio 打开\n", output
  end

  def test_frontend_install_adds_only_the_requested_action
    Dir.mktmpdir('jobs-frontend-install-') do |directory|
      config = File.join(directory, 'frontend-tools-features.conf')
      File.write(config, 'frontend-rn-build,frontend-web-pull')
      output, errors, status = run_definitions(<<~'ZSH', config)
        FRONTEND_FEATURE_CONFIG_PATH="$1"
        parse_feature_selection frontend-harmony-open-deveco || exit $?
        build_feature() { return 0; }
        deploy_feature_to_applications() { ROOT_DEPLOYMENT_ACTIVE=0; return 0; }
        register_and_enable_feature() { return 0; }
        with_frontend_configuration_lock install_feature frontend-tools
      ZSH
      assert status.success?, output + errors
      assert_equal 'frontend-rn-build,frontend-web-pull,frontend-harmony-open-deveco', File.read(config)
    end
  end

  def test_frontend_actions_report_exact_progress_identifiers
    output, errors, status = run_definitions(<<~'ZSH')
      parse_feature_selection frontend-rn-run,frontend-uniapp-clean || exit $?
      emit_project_progress frontend-tools running
    ZSH
    assert status.success?, output + errors
    assert_includes output, "JOBS_MANAGER_EVENT\tfrontend-rn-run\trunning\t"
    assert_includes output, "JOBS_MANAGER_EVENT\tfrontend-uniapp-clean\trunning\t"
  end

  def test_environment_update_registration_initialization_never_starts_update
    output, errors, status = run_definitions(<<~'ZSH', replacements: { '/usr/bin/open "${open_arguments[@]}"' => 'print -rl -- "${open_arguments[@]}"' })
      open_host_for_extension_registration environment-update '/temporary/JobsEnvironmentUpdater.app'
    ZSH
    assert status.success?, output + errors
    assert_equal "-gj\n/temporary/JobsEnvironmentUpdater.app\n--args\n--initialize-finder-extension\n", output
  end

  def test_install_success_is_pending_until_one_shared_final_registration_window_passes
    output, errors, status = run_registration_finalization(<<~'ZSH')
      install_selected_features || exit $?
      print -r -- "BEFORE:${#SUCCEEDED_FEATURES}:${#PENDING_REGISTRATION_KEYS}"
      finalize_pending_registration_checks || exit $?
      print -r -- "AFTER:${#SUCCEEDED_FEATURES}:${#PENDING_REGISTRATION_KEYS}:$verification_calls:$FINAL_EXIT_STATUS"
    ZSH
    assert status.success?, output + errors
    assert_includes output, 'BEFORE:0:2'
    assert_includes output, 'VERIFY:13'
    assert_includes output, 'AFTER:2:0:1:0'
    assert_operator output.index('VERIFY:13'), :<, output.index("\tsucceeded\t")
  end

  def test_failed_or_cancelled_final_registration_never_reports_early_success
    [17, 130].each do |code|
      output, errors, status = run_registration_finalization(<<~'ZSH', verification_code: code)
        install_selected_features || exit $?
        result=0
        finalize_pending_registration_checks || result=$?
        print -r -- "FINAL:$result:$FINAL_EXIT_STATUS:${#SUCCEEDED_FEATURES}:${#FAILED_FEATURES}"
      ZSH
      assert status.success?, output + errors
      assert_includes output, "FINAL:#{code}:#{code == 130 ? 130 : 1}:0:2"
      refute_includes output, "\tsucceeded\t"
    end
  end

  def test_registration_postcheck_runs_after_the_final_refresh
    replacements = { '/usr/bin/pkill' => 'record_pkd_refresh', '/usr/bin/killall' => 'record_finder_refresh' }
    output, errors, status = run_registration_finalization(<<~'ZSH', replacements: replacements)
      record_pkd_refresh() { print REFRESH_PKD; }
      record_finder_refresh() { print REFRESH_FINDER; }
      install_selected_features || exit $?
      restart_finder_after_install || exit $?
    ZSH
    assert status.success?, output + errors
    assert_operator output.index('REFRESH_PKD'), :<, output.index('VERIFY:13')
    assert_operator output.index('REFRESH_FINDER'), :<, output.index('VERIFY:13')
    assert_operator output.index('VERIFY:13'), :<, output.index("\tsucceeded\t")
  end

  def with_ordered_menu_fixture
    Dir.mktmpdir('jobs-ordered-finder-worker-') do |path|
      root = File.realpath(path)
      package = File.join(root, 'Scripts/OrderedFinderMenu/【MacOS】PackageOrderedFinderMenu.zsh/【MacOS】PackageOrderedFinderMenu.zsh')
      FileUtils.mkdir_p(File.dirname(package))
      File.write(package, <<~'ZSH')
        /bin/mkdir "$1/JobsOrderedFinderMenu.app" || exit $?
        print ORDERED_BUILD
      ZSH
      FileUtils.mkdir_p(File.join(root, 'control'))
      %w[JobsFileHasher/JobsFileHasherFinderSync JobsRunAuthorizer/JobsRunAuthorizerFinderSync].each do |app|
        name, plugin = app.split('/')
        info = File.join(root, 'Container.app/Contents/Applications', "#{name}.app", 'Contents/PlugIns',
                         "#{plugin}.appex", 'Contents/Info.plist')
        FileUtils.mkdir_p(File.dirname(info))
        File.write(info, '<?xml version="1.0"?><plist version="1.0"><dict>' \
                         '<key>JobsOrderedFinderMenuVersion</key><integer>1</integer></dict></plist>')
      end
      yield root
    end
  end

  def ordered_menu_fixture_setup
    <<~'ZSH'
      WORKSPACE_DIR="$1"
      MANAGER_CONTROL_DIRECTORY="$1/control"
      container="$1/Container.app"
      applications="$container/Contents/Applications"
      coordinator="$applications/$ORDERED_MENU_APP_NAME"
      fixture_container="$container"
      fixture_apps="$applications"
      JOBS_FINDER_INSTALL_LOCATION=applications
      load_deployment_support() { return 0; }
      jobs_deployment_container_path() { print -r -- "$fixture_container"; }
      app_path_for_key() { print -r -- "$fixture_apps/${FEATURE_APP_NAME[$1]}.app"; }
      jobs_deployment_validate_app() { return 0; }
      jobs_deployment_ordered_menu_route_marker() { print -r -- "$MANAGER_CONTROL_DIRECTORY/route-$1"; }
      jobs_deployment_has_other_enabled() { return 1; }
      jobs_deployment_install() {
        [[ "$1" == "$MANAGER_CONTROL_DIRECTORY"/OrderedMenu.*/JobsOrderedFinderMenu.app && -d "$1" ]] || return 91
        [[ "$2|$3|$4" == "$ORDERED_MENU_APP_ID|$ORDERED_MENU_EXTENSION_NAME|$ORDERED_MENU_EXTENSION_ID" ]] || return 92
        /bin/mkdir "$coordinator" || return $?
        JOBS_DEPLOYMENT_TRANSACTION_TARGET="$coordinator"
        JOBS_DEPLOYMENT_TARGET_IDENTITY="$(/usr/bin/stat -f '%d:%i' "$coordinator")"
        print ORDERED_DEPLOY
      }
      jobs_deployment_retire_transaction_previous_app() { print ORDERED_RETIRE_OLD; }
      jobs_deployment_repair_registration() {
        [[ "$1|$2|$3|$4|$5" == "$coordinator|$ORDERED_MENU_APP_ID|$ORDERED_MENU_EXTENSION_NAME|$ORDERED_MENU_EXTENSION_ID|$JOBS_DEPLOYMENT_TARGET_IDENTITY" ]] || return 93
        print ORDERED_REGISTER
      }
      jobs_deployment_verify_registrations() {
        [[ "$1|$2|$3" == '60|150|2' && $# == 13 && "$9" == "$coordinator" ]] || return 94
        print ORDERED_VERIFY
        return "${VERIFY_RESULT:-0}"
      }
      jobs_deployment_commit() { print ORDERED_COMMIT; }
      jobs_deployment_enabled_extension_paths() {
        case "$1" in
          "$ORDERED_MENU_EXTENSION_ID") print -r -- "$coordinator/Contents/PlugIns/$ORDERED_MENU_EXTENSION_NAME" ;;
          com.jobs.filehasher.findersync) print -r -- "$fixture_apps/JobsFileHasher.app/Contents/PlugIns/JobsFileHasherFinderSync.appex" ;;
          com.jobs.JobsRunAuthorizer.FinderSyncExtension)
            [[ "${PREVIOUS_BUILD_ONLY:-0}" == 1 ]] || print -r -- "$fixture_apps/JobsRunAuthorizer.app/Contents/PlugIns/JobsRunAuthorizerFinderSync.appex"
            ;;
        esac
        return 0
      }
      jobs_deployment_rollback() { /bin/rmdir "$coordinator" && print ORDERED_ROLLBACK; }
      jobs_deployment_uninstall() {
        [[ "$1|$2|$3|$4" == "$coordinator|$ORDERED_MENU_APP_ID|$ORDERED_MENU_EXTENSION_NAME|$ORDERED_MENU_EXTENSION_ID" ]] || return 95
        /bin/rmdir "$coordinator" && print ORDERED_UNINSTALL
      }
      parse_feature_selection file-hash || exit $?
      queue_project_registration_check file-hash || exit $?
    ZSH
  end

  def test_ordered_menu_ignores_retained_build_route_and_waits_for_untracked_path
    with_ordered_menu_fixture do |root|
      output, errors, status = run_definitions(ordered_menu_fixture_setup + <<~'ZSH', root)
        PREVIOUS_BUILD_ONLY=1
        prepare_ordered_menu_install || exit $?
        [[ ! -e "$coordinator" ]] || exit 96
        : > "$(jobs_deployment_ordered_menu_route_marker com.jobs.JobsRunAuthorizer.FinderSyncExtension)"
        prepare_ordered_menu_install || exit $?
        [[ -d "$coordinator" ]] || exit 97
        finish_ordered_menu_install 17
        [[ $? == 17 ]] || exit 98
      ZSH
      assert status.success?, output + errors
      assert_includes output, '固定菜单顺序等待联合 App 的精确登记'
      assert_equal 1, output.scan('ORDERED_BUILD').length
    end
  end

  def test_ordered_menu_migrates_to_one_coordinator_in_shared_registration_window
    with_ordered_menu_fixture do |root|
      replacements = { '/usr/bin/pkill' => 'record_pkd_refresh', '/usr/bin/killall' => 'record_finder_refresh' }
      output, errors, status = run_definitions(ordered_menu_fixture_setup + <<~'ZSH', root, replacements: replacements)
        record_pkd_refresh() { print REFRESH_PKD; }
        record_finder_refresh() { print REFRESH_FINDER; }
        prepare_ordered_menu_install || exit $?
        restart_finder_after_install || exit $?
        [[ -d "$coordinator" && ! -e "$ORDERED_MENU_STAGE" ]] || exit 96
      ZSH
      assert status.success?, output + errors
      assert_equal %w[ORDERED_BUILD ORDERED_DEPLOY ORDERED_RETIRE_OLD ORDERED_REGISTER
                      REFRESH_PKD REFRESH_FINDER ORDERED_VERIFY ORDERED_COMMIT],
                   output.lines.map(&:strip).grep(/\A(?:ORDERED_|REFRESH_)/)
      assert_operator output.index('ORDERED_COMMIT'), :<, output.index("\tsucceeded\t")
    end
  end

  def test_ordered_menu_leaves_legacy_build_and_scoped_routes_unchanged
    with_ordered_menu_fixture do |root|
      info = File.join(root, 'Container.app/Contents/Applications/JobsRunAuthorizer.app/Contents/PlugIns',
                       'JobsRunAuthorizerFinderSync.appex/Contents/Info.plist')
      File.write(info, '<?xml version="1.0"?><plist version="1.0"><dict>' \
                       '<key>JobsOrderedFinderMenuVersion</key><string>1</string></dict></plist>')
      output, errors, status = run_definitions(ordered_menu_fixture_setup + <<~'ZSH', root)
        prepare_ordered_menu_install || exit $?
        JOBS_FINDER_INSTALL_LOCATION=build prepare_ordered_menu_install || exit $?
        FEATURE_SCOPE=file-hash prepare_ordered_menu_install || exit $?
        [[ ! -e "$coordinator" && ! -e "$ORDERED_MENU_STAGE" ]] || exit 96
      ZSH
      assert status.success?, output + errors
      assert_equal 1, output.scan('固定菜单顺序等待更新已安装模块').length
      refute_includes output, 'ORDERED_BUILD'
    end
  end

  def test_ordered_menu_rolls_back_failed_registration_and_uninstalls_after_last_host
    with_ordered_menu_fixture do |root|
      output, errors, status = run_definitions(ordered_menu_fixture_setup + <<~'ZSH', root)
        VERIFY_RESULT=17
        prepare_ordered_menu_install || exit $?
        result=0
        finalize_pending_registration_checks || result=$?
        [[ "$result" == 17 && "$FINAL_EXIT_STATUS" == 1 && ! -e "$coordinator" && ! -e "$ORDERED_MENU_STAGE" ]] || exit 96
        [[ -d "$applications/JobsFileHasher.app" && -d "$applications/JobsRunAuthorizer.app" ]] || exit 97
        /bin/mkdir "$coordinator" || exit $?
        FINAL_EXIT_STATUS=0
        remove_unused_ordered_menu || exit $?
        [[ -d "$coordinator" ]] || exit 98
        /bin/mv "$applications/JobsFileHasher.app" "$applications/JobsRunAuthorizer.app" "$MANAGER_CONTROL_DIRECTORY/" || exit $?
        remove_unused_ordered_menu || exit $?
        [[ "$ORDERED_MENU_REMOVED" == 1 && ! -e "$coordinator" ]] || exit 99
      ZSH
      assert status.success?, output + errors
      assert_includes output, 'ORDERED_ROLLBACK'
      assert_includes output, 'ORDERED_UNINSTALL'
      refute_includes output, 'ORDERED_COMMIT'
    end
  end

  def test_install_cancellation_stops_remaining_units_and_skips_refresh_and_repair
    replacements = { '/usr/bin/pkill' => 'forbidden_refresh', '/usr/bin/killall' => 'forbidden_refresh' }
    output, errors, status = run_registration_finalization(<<~'ZSH', replacements: replacements)
      forbidden_refresh() { print FORBIDDEN_REFRESH; return 97; }
      install_feature() { print -r -- "DEPLOY:$1"; return 130; }
      result=0
      install_selected_features || result=$?
      restart_finder_after_install || true
      print -r -- "CANCELLED:$result:$FINAL_EXIT_STATUS:$verification_calls"
    ZSH
    assert status.success?, output + errors
    assert_equal 1, output.scan(/^DEPLOY:/).length
    assert_includes output, 'CANCELLED:130:130:0'
    refute_includes output, 'FORBIDDEN_REFRESH'
    refute_includes output, "\tsucceeded\t"
  end

  def test_refresh_cancellation_stops_before_registration_repair
    [129, 130, 143].each do |code|
      %w[pkd finder].each do |phase|
        replacements = { '/usr/bin/pkill' => 'record_pkd_refresh', '/usr/bin/killall' => 'record_finder_refresh' }
        checks = <<~ZSH
          record_pkd_refresh() { print REFRESH_PKD; #{phase == 'pkd' ? "return #{code}" : 'return 0'}; }
          record_finder_refresh() { print REFRESH_FINDER; return #{code}; }
          install_selected_features || exit $?
          result=0
          restart_finder_after_install || result=$?
          print -r -- "REFRESH_CANCEL:$result:$FINAL_EXIT_STATUS:$verification_calls"
        ZSH
        output, errors, status = run_registration_finalization(checks, replacements: replacements)
        assert status.success?, output + errors
        assert_includes output, "REFRESH_CANCEL:#{code}:#{code}:0"
        refute_includes output, 'VERIFY:'
        refute_includes output, 'REFRESH_FINDER' if phase == 'pkd'
      end
    end
  end

  def test_actual_install_feature_preserves_build_cancellation_before_the_next_unit
    output, errors, status = run_registration_finalization(<<~'ZSH')
      functions -c fixture_actual_install_feature install_feature
      build_feature() { print -r -- "BUILD:$1"; return 130; }
      result=0
      install_selected_features || result=$?
      print -r -- "CANCELLED:$result:$FINAL_EXIT_STATUS:$verification_calls"
    ZSH
    assert status.success?, output + errors
    assert_equal 1, output.scan(/^BUILD:/).length
    assert_includes output, 'CANCELLED:130:130:0'
    refute_includes output, "\tsucceeded\t"
  end

  def test_registration_query_cancellation_does_not_trigger_enable_or_wait
    output, errors, status = run_definitions(<<~'ZSH', replacements: { '/usr/bin/pluginkit' => 'cancelled_query', '/bin/sleep' => 'forbidden_sleep' })
      cancelled_query() { return 130; }
      forbidden_sleep() { print FORBIDDEN_SLEEP; return 97; }
      result=0
      wait_until_extension_enabled com.jobs.diskspaceinfo.findersync '/fixture/JobsDiskSpaceInfo.app/Contents/PlugIns/JobsDiskSpaceInfoFinderSync.appex' || result=$?
      print -r -- "QUERY_CANCEL:$result"
    ZSH
    assert status.success?, output + errors
    assert_includes output, 'QUERY_CANCEL:130'
    refute_includes output, 'FORBIDDEN_SLEEP'
  end

  def test_explicit_scope_and_action_form_one_deduplicated_plan
    output, errors, status = run_definitions(<<~'ZSH')
      parse_management_options --scope git-pull,git-rollback --features git-pull,git-pull,git-rollback --action uninstall --non-interactive || exit $?
      select_management_features || exit $?
      print -r -- "$MANAGEMENT_ACTION|${(j:,:)SELECTED_KEYS}|${(j:,:)SELECTED_FUNCTION_IDS}"
    ZSH
    assert status.success?, errors
    assert_equal "uninstall|project-tools|git-pull,git-rollback\n", output
  end

  def test_disk_space_is_one_independent_install_unit_with_distinct_identity
    output, errors, status = run_definitions(<<~'ZSH')
      parse_management_options --scope disk-space-info --features disk-space-info,disk-space-info --action install --non-interactive || exit $?
      select_management_features || exit $?
      print -r -- "${(j:,:)SELECTED_KEYS}|${(j:,:)SELECTED_FUNCTION_IDS}"
      print -r -- "${FEATURE_PROJECT_DIR[disk-space-info]}|${FEATURE_APP_ID[disk-space-info]}|${FEATURE_EXTENSION_ID[disk-space-info]}"
    ZSH
    assert status.success?, errors
    assert_equal "disk-space-info|disk-space-info\nJobsDiskSpaceInfo|com.jobs.diskspaceinfo|com.jobs.diskspaceinfo.findersync\n", output
  end

  def test_invalid_unknown_empty_or_out_of_scope_parameters_stop
    [
      %w[--non-interactive],
      %w[--action uninstall --non-interactive],
      %w[--action erase],
      ['--scope', ''],
      %w[--scope unknown],
      %w[--scope git-pull --action uninstall --features git-rollback --non-interactive],
      %w[--action uninstall --features git-pull, --non-interactive],
      %w[--action uninstall --features git-pull,,git-rollback --non-interactive],
      %w[--features git-pull]
    ].each do |arguments|
      _, _, status = run_definitions('parse_management_options "$@"', *arguments)
      refute status.success?, arguments.inspect
    end
  end

  def test_panel_install_and_uninstall_execute_without_another_terminal_read
    %w[install uninstall].each do |action|
      output, errors, status = run_definitions(<<~'ZSH', action)
        MANAGEMENT_ACTION="$1"
        MANAGER_NON_INTERACTIVE=1
        CLI_FEATURES=path_copier
        show_script_intro_and_wait() { return 0; }
        init_runtime() { return 0; }
        select_management_features() { parse_feature_selection path_copier; }
        read() { print -u2 'unexpected terminal confirmation'; return 99; }
        check_environment() { return 0; }
        install_selected_features() { print 'BUSINESS=install'; }
        uninstall_selected_features() { print 'BUSINESS=uninstall'; }
        restart_finder_after_install() { return 0; }
        print_done_tips() { return 0; }
        main
      ZSH
      assert status.success?, errors
      assert_includes output, "BUSINESS=#{action}"
      refute_includes errors, 'unexpected terminal confirmation'
    end
  end

  def test_partial_flutter_uninstall_keeps_sibling_and_never_unloads_package
    Dir.mktmpdir('jobs-flutter-partial-') do |directory|
      config = File.join(directory, '配置 带空格', 'flutter.conf')
      FileUtils.mkdir_p(File.dirname(config))
      File.write(config, 'run,package-android,codegen')
      output, errors, status = run_definitions(<<~'ZSH', config)
        FLUTTER_FEATURE_CONFIG_PATH="$1"
        MANAGEMENT_ACTION=uninstall
        parse_feature_selection flutter-package-android || exit 1
        run_independent_uninstall() { print 'unexpected-full-uninstall'; return 99; }
        uninstall_feature flutter-tools || exit 1
      ZSH
      assert status.success?, errors
      refute_includes output, 'unexpected-full-uninstall'
      assert_equal 'run,codegen', File.read(config)
    end
  end

  def test_last_flutter_action_unloads_only_its_package
    Dir.mktmpdir('jobs-flutter-last-') do |directory|
      config = File.join(directory, 'flutter.conf')
      File.write(config, 'package-android')
      output, errors, status = run_definitions(<<~'ZSH', config)
        FLUTTER_FEATURE_CONFIG_PATH="$1"
        MANAGEMENT_ACTION=uninstall
        parse_feature_selection flutter-package-android || exit 1
        run_independent_uninstall() { print -r -- "unload:$1"; }
        uninstall_feature flutter-tools
      ZSH
      assert status.success?, errors
      assert_includes output, 'unload:flutter-tools'
      refute_includes output, 'unload:terminal_opener'
    end
  end

  def test_terminal_uninstall_preserves_current_and_legacy_siblings
    Dir.mktmpdir('jobs-terminal-partial-') do |directory|
      config = File.join(directory, 'terminal.conf')
      File.write(config, 'open,pod-install,codegraph-bootstrap')
      _, errors, status = run_definitions(<<~'ZSH', config)
        TERMINAL_FEATURE_CONFIG_PATH="$1"
        MANAGEMENT_ACTION=uninstall
        parse_feature_selection terminal_open || exit 1
        run_independent_uninstall() { return 99; }
        uninstall_feature terminal_opener
      ZSH
      assert status.success?, errors
      assert_equal 'pod-install,codegraph-bootstrap', File.read(config)
    end
  end

  def test_file_viewer_maps_to_terminal_and_uninstalls_only_its_action
    Dir.mktmpdir('jobs-file-viewer-selection-') do |directory|
      config = File.join(directory, 'terminal.conf')
      File.write(config, 'open,file-content,pod-install,codegraph-bootstrap')
      output, errors, status = run_definitions(<<~'ZSH', config)
        TERMINAL_FEATURE_CONFIG_PATH="$1"
        parse_feature_selection file_content,file_content || exit 1
        print -r -- "${(j:,:)SELECTED_KEYS}|$TERMINAL_OPENER_ENABLED_FEATURES"
        validate_group_configuration terminal_opener 'file-content' || exit 1
        run_independent_uninstall() { print 'unexpected-full-uninstall'; return 99; }
        uninstall_feature terminal_opener || exit 1
      ZSH
      assert status.success?, errors
      assert_includes output, 'terminal_opener|file-content'
      refute_includes output, 'unexpected-full-uninstall'
      assert_equal 'open,pod-install,codegraph-bootstrap', File.read(config)
    end
  end

  def test_installing_file_viewer_preserves_existing_terminal_choices
    Dir.mktmpdir('jobs-file-viewer-add-') do |directory|
      config = File.join(directory, 'terminal.conf')
      File.write(config, 'open,codegraph-bootstrap')
      _, errors, status = run_definitions(<<~'ZSH', config)
        TERMINAL_FEATURE_CONFIG_PATH="$1"
        TERMINAL_FEATURE_CONFIG_DIR="${1:h}"
        parse_feature_selection file_content || exit 1
        build_feature() { return 0; }
        register_and_enable_feature() { return 0; }
        deploy_feature_to_applications() { ROOT_DEPLOYMENT_ACTIVE=0; return 0; }
        install_feature terminal_opener || exit 1
      ZSH
      assert status.success?, errors
      assert_equal %w[open codegraph-bootstrap file-content].sort, File.read(config).split(',').sort
    end
  end

  def test_terminal_missing_user_config_reads_enabled_app_default
    Dir.mktmpdir('jobs-terminal-fallback-') do |directory|
      app = File.join(directory, '中文 目录', 'JobsTerminalOpener.app')
      info = File.join(app, 'Contents', 'Info.plist')
      FileUtils.mkdir_p(File.dirname(info))
      File.write(info, '<?xml version="1.0"?><plist version="1.0"><dict><key>JobsTerminalEnabledFeatures</key><string>open,codegraph-bootstrap</string></dict></plist>')
      extension = File.join(app, 'Contents', 'PlugIns', 'JobsTerminalFinderSync.appex')
      output, errors, status = run_definitions(<<~'ZSH', File.join(directory, 'missing'), extension, replacements: {'/usr/bin/pluginkit' => 'fake_pluginkit'})
        TERMINAL_FEATURE_CONFIG_PATH="$1"
        MANAGEMENT_ACTION=uninstall
        records="$2"
        fake_pluginkit() { print -r -- '+ com.jobs.JobsTerminalOpener.FinderSyncExtension'; print -r -- "    Path = $records"; }
        parse_feature_selection terminal_open || exit 1
        plan_group_feature_removal terminal_opener || exit 1
        print -r -- "remaining:$REMAINING_CONFIG_FEATURES"
      ZSH
      assert status.success?, errors
      assert_includes output, 'remaining:codegraph-bootstrap'
      refute_includes output, 'pod-install'
    end
  end

  def test_symlink_configuration_is_rejected_before_unload_or_write
    Dir.mktmpdir('jobs-config-link-') do |directory|
      original = File.join(directory, 'original')
      config = File.join(directory, 'linked')
      File.write(original, 'run,codegen')
      File.symlink(original, config)
      _, _, status = run_definitions(<<~'ZSH', config)
        FLUTTER_FEATURE_CONFIG_PATH="$1"
        parse_feature_selection flutter-codegen || exit 1
        MANAGEMENT_ACTION=uninstall
        run_independent_uninstall() { return 0; }
        uninstall_feature flutter-tools
      ZSH
      refute status.success?
      assert_equal 'run,codegen', File.read(original)
    end
  end

  def test_malformed_group_configuration_stops_before_overwrite
    Dir.mktmpdir('jobs-invalid-config-') do |directory|
      config = File.join(directory, 'flutter.conf')
      ['run,unknown', 'run,,codegen', 'run,run', ',run', 'run,'].each do |value|
        File.write(config, value)
        _, _, status = run_definitions(<<~'ZSH', config)
          FLUTTER_FEATURE_CONFIG_PATH="$1"
          parse_feature_selection flutter-codegen || exit 1
          run_independent_uninstall() { return 0; }
          uninstall_feature flutter-tools
        ZSH
        refute status.success?, value
        assert_equal value, File.read(config)
      end
    end
  end

  def test_missing_or_disabled_flutter_registration_does_not_enable_old_defaults
    ['  (no matches)', '- com.jobs.JobsFlutterTools.FinderSyncExtension'].each do |records|
      output, errors, status = run_definitions(<<~'ZSH', records, replacements: {'/usr/bin/pluginkit' => 'fake_pluginkit'})
        FLUTTER_FEATURE_CONFIG_PATH="${0:h}/missing"
        records="$1"
        fake_pluginkit() { print -r -- "$records"; }
        read_group_configuration flutter-tools
      ZSH
      assert status.success?, errors
      assert_empty output
    end
  end

  def test_bad_ios_configuration_stops_before_build_and_keeps_file
    Dir.mktmpdir('jobs-ios-invalid-') do |directory|
      config = File.join(directory, 'ios.conf')
      File.write(config, 'ios-pod-install,unknown')
      output, _, status = run_definitions(<<~'ZSH', config)
        IOS_FEATURE_CONFIG_PATH="$1"
        parse_feature_selection ios-code-snippets || exit 1
        build_feature() { print 'unexpected-build'; return 0; }
        install_feature ios-tools
      ZSH
      refute status.success?
      refute_includes output, 'unexpected-build'
      assert_equal 'ios-pod-install,unknown', File.read(config)
    end
  end

  def test_project_and_desktop_delegates_receive_only_selected_leaf_ids
    output, errors, status = run_definitions(<<~'ZSH', replacements: {'/bin/zsh "$(jobs_layout_file "$(feature_package_directory JobsProjectTools)/Scripts/ManageProjectTools.zsh")"' => 'record_project', '/bin/zsh "$(jobs_layout_file "$(feature_package_directory JobsDesktopTools)/Scripts/ManageDesktopTools.zsh")"' => 'record_desktop'})
      record_project() { print -r -- "project:${(j:|:)@}"; }
      record_desktop() { print -r -- "desktop:${(j:|:)@}"; }
      parse_feature_selection git-rollback,android-simulator-repair || exit 1
      uninstall_selected_features || exit 1
    ZSH
    assert status.success?, errors
    assert_includes output, 'project:uninstall|git-rollback'
    assert_includes output, 'desktop:uninstall|android-simulator-repair|--non-interactive|--skip-finder-restart'
    refute_includes output, 'git-pull'
  end

  def test_installing_one_flutter_action_keeps_existing_choices
    Dir.mktmpdir('jobs-flutter-add-') do |directory|
      config = File.join(directory, 'flutter.conf')
      File.write(config, 'run')
      _, errors, status = run_definitions(<<~'ZSH', config)
        FLUTTER_FEATURE_CONFIG_PATH="$1"
        FLUTTER_FEATURE_CONFIG_DIR="${1:h}"
        parse_feature_selection flutter-codegen || exit 1
        build_feature() { return 0; }
        register_and_enable_feature() { return 0; }
        deploy_feature_to_applications() { ROOT_DEPLOYMENT_ACTIVE=0; return 0; }
        install_feature flutter-tools
      ZSH
      assert status.success?, errors
      assert_equal 'run,codegen', File.read(config)
    end
  end

  def test_failure_reports_selected_leaf_and_keeps_failure_status
    output, errors, status = run_definitions(<<~'ZSH')
      parse_feature_selection git-pull,run-authorize || exit 1
      uninstall_feature() { [[ "$1" == project-tools ]]; }
      uninstall_selected_features
      print -r -- "result:$FINAL_EXIT_STATUS|${(j:,:)SUCCEEDED_FEATURES}|${(j:,:)FAILED_FEATURES}"
    ZSH
    assert status.success?, errors
    assert_includes output, 'result:1|拉取 Git 到最新|授予执行权限（chmod +x）'
  end

  def test_aggregate_pipeline_preserves_each_worker_failure_before_if_finishes
    {
      'git-pull,git-rollback' => ['project-tools', 37],
      'android-simulator-create,harmony-simulator-create' => ['desktop-tools', 47]
    }.each do |selection, (key, expected)|
      replacements = {
        '/bin/zsh "$(jobs_layout_file "$(feature_package_directory JobsProjectTools)/Scripts/ManageProjectTools.zsh")"' => 'failed_worker',
        '/bin/zsh "$(jobs_layout_file "$(feature_package_directory JobsDesktopTools)/Scripts/ManageDesktopTools.zsh")"' => 'failed_worker'
      }
      output, errors, status = run_definitions(<<~'ZSH', selection, key, expected.to_s, replacements: replacements)
        expected="$3"
        failed_worker() { print -r -- "original-worker-failure=$expected"; return "$expected"; }
        parse_feature_selection "$1" || exit 1
        result=0
        uninstall_feature "$2" || result=$?
        print -r -- "preserved-result=$result"
      ZSH
      assert status.success?, errors
      assert_includes output, "original-worker-failure=#{expected}"
      assert_includes output, "preserved-result=#{expected}"
    end
  end

  def test_missing_group_and_single_locations_have_separate_completion_state
    output, errors, status = run_definitions(<<~'ZSH')
      MANAGEMENT_ACTION=uninstall
      selected_location_has_app() { return 1; }
      run_independent_uninstall() { print unexpected-uninstall; return 99; }
      parse_feature_selection git-pull,android-simulator-create,file-hash || exit 1
      uninstall_selected_features
      print -r -- "result:$FINAL_EXIT_STATUS|success:${#SUCCEEDED_FEATURES}|absent:${#NOT_INSTALLED_FEATURES}|failed:${#FAILED_FEATURES}"
      print_done_tips
    ZSH
    assert status.success?, errors
    assert_includes output, 'result:0|success:0|absent:3|failed:0'
    assert_includes output, "JOBS_MANAGER_EVENT\tgit-pull\tnot-installed\t所选位置未安装，无需卸载"
    assert_includes output, "JOBS_MANAGER_EVENT\tandroid-simulator-create\tnot-installed"
    assert_includes output, "JOBS_MANAGER_EVENT\tfile-hash\tnot-installed"
    assert_includes output, '卸载按安装单元汇总：成功 0，所选位置未安装 3，失败 0'
    refute_includes output, 'unexpected-uninstall'
    refute_includes output, "\tsucceeded\t"
  end

  def test_real_worker_exit_three_is_not_confused_with_missing_installation
    replacements = {
      '/bin/zsh "$(jobs_layout_file "$(feature_package_directory JobsProjectTools)/Scripts/ManageProjectTools.zsh")"' => 'failed_worker'
    }
    output, errors, status = run_definitions(<<~'ZSH', replacements: replacements)
      MANAGEMENT_ACTION=uninstall
      failed_worker() { return 3; }
      parse_feature_selection git-pull || exit 1
      uninstall_selected_features
      print -r -- "result:$FINAL_EXIT_STATUS|absent:${#NOT_INSTALLED_FEATURES}|failed:${#FAILED_FEATURES}"
    ZSH
    assert status.success?, errors
    assert_includes output, 'result:1|absent:0|failed:1'
    assert_includes output, '退出码 3'
    assert_includes output, "JOBS_MANAGER_EVENT\tgit-pull\tfailed"
    refute_includes output, "\tnot-installed\t"
  end

  def test_disabled_leaves_of_all_shared_packages_are_not_uninstalled_again
    cases = {
      'project-tools' => ['git-pull', 'vscode_opener,git-sourcetree', 'PROJECT_FEATURE_CONFIG_PATH'],
      'desktop-tools' => ['ios-simulator-create', 'android-simulator-create', 'DESKTOP_FEATURE_CONFIG_PATH'],
      'flutter-tools' => ['flutter-run', 'project-setup', 'FLUTTER_FEATURE_CONFIG_PATH'],
      'terminal_opener' => ['terminal_open', 'file-content', 'TERMINAL_FEATURE_CONFIG_PATH'],
      'ios-tools' => ['ios-pod-update', 'ios-pod-install', 'IOS_FEATURE_CONFIG_PATH']
    }
    cases.each do |key, (selection, configured, variable)|
      Dir.mktmpdir('jobs-shared-absent-') do |directory|
        config = File.join(directory, 'features')
        File.write(config, configured)
        output, errors, status = run_definitions(<<~'ZSH', selection, config, variable)
          MANAGEMENT_ACTION=uninstall
          typeset -g "$3=$2"
          run_independent_uninstall() { print unexpected-worker; return 99; }
          parse_feature_selection "$1" || exit 1
          uninstall_selected_features
          print -r -- "result:$FINAL_EXIT_STATUS|success:${#SUCCEEDED_FEATURES}|absent:${#NOT_INSTALLED_FEATURES}|failed:${#FAILED_FEATURES}"
        ZSH
        assert status.success?, "#{key}: #{errors}"
        assert_includes output, 'result:0|success:0|absent:1|failed:0', key
        assert_includes output, "JOBS_MANAGER_EVENT\t#{selection}\tnot-installed", key
        refute_includes output, "\tsucceeded\t", key
        refute_includes output, 'unexpected-worker', key
        assert_equal configured, File.read(config), key
      end
    end
  end

  def test_mixed_shared_requests_preserve_siblings_and_report_each_leaf_once
    cases = {
      'project-tools' => ['git-pull,git-rollback', 'git-rollback,vscode_opener,git-sourcetree', 'PROJECT_FEATURE_CONFIG_PATH', 'git-pull', 'git-rollback', 'git-rollback,vscode_opener,git-sourcetree'],
      'desktop-tools' => ['ios-simulator-create,android-simulator-create', 'android-simulator-create,harmony-simulator-create', 'DESKTOP_FEATURE_CONFIG_PATH', 'ios-simulator-create', 'android-simulator-create', 'android-simulator-create,harmony-simulator-create'],
      'flutter-tools' => ['flutter-run,flutter-pub-get', 'pub-get,project-setup', 'FLUTTER_FEATURE_CONFIG_PATH', 'flutter-run', 'flutter-pub-get', 'project-setup'],
      'terminal_opener' => ['terminal_open,file_content', 'file-content,file-merge', 'TERMINAL_FEATURE_CONFIG_PATH', 'terminal_open', 'file_content', 'file-merge'],
      'ios-tools' => ['ios-pod-update,ios-pod-build-check', 'ios-pod-build-check,ios-pod-install', 'IOS_FEATURE_CONFIG_PATH', 'ios-pod-update', 'ios-pod-build-check', 'ios-pod-build-check,ios-pod-install']
    }
    replacements = {
      '/bin/zsh "$(jobs_layout_file "$(feature_package_directory JobsProjectTools)/Scripts/ManageProjectTools.zsh")"' => 'record_worker',
      '/bin/zsh "$(jobs_layout_file "$(feature_package_directory JobsDesktopTools)/Scripts/ManageDesktopTools.zsh")"' => 'record_worker'
    }
    cases.each do |key, (selection, configured, variable, absent, removed, expected_config)|
      Dir.mktmpdir('jobs-shared-mixed-') do |directory|
        config = File.join(directory, 'features')
        File.write(config, configured)
        output, errors, status = run_definitions(<<~'ZSH', selection, config, variable, replacements: replacements)
          MANAGEMENT_ACTION=uninstall
          typeset -g "$3=$2"
          record_worker() { print -r -- "worker:$*"; return 0; }
          run_independent_uninstall() { print -r -- "independent:$1"; return 0; }
          parse_feature_selection "$1" || exit 1
          uninstall_selected_features
          print -r -- "result:$FINAL_EXIT_STATUS|success:${#SUCCEEDED_FEATURES}|absent:${#NOT_INSTALLED_FEATURES}|failed:${#FAILED_FEATURES}"
        ZSH
        assert status.success?, "#{key}: #{errors}"
        assert_includes output, 'result:0|success:1|absent:1|failed:0', key
        assert_includes output, "JOBS_MANAGER_EVENT\t#{absent}\tnot-installed", key
        refute_includes output, "JOBS_MANAGER_EVENT\t#{absent}\tsucceeded", key
        assert_includes output, "JOBS_MANAGER_EVENT\t#{removed}\tsucceeded", key
        if %w[project-tools desktop-tools].include?(key)
          assert_match(/worker:uninstall #{Regexp.escape(removed)} --/, output, key)
          refute_match(/worker:.*#{Regexp.escape(absent)}/, output, key)
        end
        assert_equal expected_config, File.read(config), key
      end
    end
  end

  def test_mixed_project_failure_preserves_known_absence_without_hiding_worker_error
    Dir.mktmpdir('jobs-shared-failure-') do |directory|
      config = File.join(directory, 'features')
      File.write(config, 'git-rollback,vscode_opener')
      replacements = {'/bin/zsh "$(jobs_layout_file "$(feature_package_directory JobsProjectTools)/Scripts/ManageProjectTools.zsh")"' => 'failed_worker'}
      output, errors, status = run_definitions(<<~'ZSH', config, replacements: replacements)
        MANAGEMENT_ACTION=uninstall
        PROJECT_FEATURE_CONFIG_PATH="$1"
        failed_worker() { return 37; }
        parse_feature_selection git-pull,git-rollback || exit 1
        uninstall_selected_features
        print -r -- "result:$FINAL_EXIT_STATUS|success:${#SUCCEEDED_FEATURES}|absent:${#NOT_INSTALLED_FEATURES}|failed:${#FAILED_FEATURES}"
      ZSH
      assert status.success?, errors
      assert_includes output, 'result:1|success:0|absent:1|failed:1'
      assert_includes output, '退出码 37'
      assert_includes output, '关联的 1 项菜单共同标记失败'
      assert_includes output, "JOBS_MANAGER_EVENT\tgit-pull\tnot-installed"
      assert_includes output, "JOBS_MANAGER_EVENT\tgit-rollback\tfailed"
      assert_equal 'git-rollback,vscode_opener', File.read(config)
    end
  end

  def test_invalid_shared_configuration_is_failure_and_another_route_never_consumes_it
    Dir.mktmpdir('jobs-shared-invalid-') do |directory|
      config = File.join(directory, 'features')
      File.write(config, 'git-pull,unknown-sibling')
      replacements = {'/bin/zsh "$(jobs_layout_file "$(feature_package_directory JobsProjectTools)/Scripts/ManageProjectTools.zsh")"' => 'record_worker'}
      [false, true].each do |other_active|
        output, errors, status = run_definitions(<<~'ZSH', config, other_active ? '0' : '1', replacements: replacements)
          MANAGEMENT_ACTION=uninstall
          PROJECT_FEATURE_CONFIG_PATH="$1"
          other_status="$2"
          another_location_is_active() { return "$other_status"; }
          record_worker() { print selected-copy-removed; return 0; }
          parse_feature_selection git-pull || exit 1
          uninstall_selected_features
          print -r -- "result:$FINAL_EXIT_STATUS|success:${#SUCCEEDED_FEATURES}|absent:${#NOT_INSTALLED_FEATURES}|failed:${#FAILED_FEATURES}"
        ZSH
        assert status.success?, errors
        assert_includes output, other_active ? 'result:0|success:1|absent:0|failed:0' : 'result:1|success:0|absent:0|failed:1'
        refute_includes output, "\tnot-installed\t"
        assert_equal 'git-pull,unknown-sibling', File.read(config)
      end
      linked = File.join(directory, 'linked-features')
      File.symlink(config, linked)
      real_directory = File.join(directory, 'real-config')
      FileUtils.mkdir_p(real_directory)
      File.write(File.join(real_directory, 'features'), '')
      linked_directory = File.join(directory, 'linked-config')
      File.symlink(real_directory, linked_directory)
      [linked, File.join(linked_directory, 'features')].each do |candidate|
        output, errors, status = run_definitions(<<~'ZSH', candidate, replacements: replacements)
          MANAGEMENT_ACTION=uninstall
          PROJECT_FEATURE_CONFIG_PATH="$1"
          record_worker() { print unexpected-worker; return 0; }
          parse_feature_selection git-pull || exit 1
          uninstall_selected_features
          print -r -- "result:$FINAL_EXIT_STATUS|absent:${#NOT_INSTALLED_FEATURES}|failed:${#FAILED_FEATURES}"
        ZSH
        assert status.success?, errors
        assert_includes output, 'result:1|absent:0|failed:1'
        refute_includes output, 'unexpected-worker'
      end
      assert File.symlink?(linked)
      assert File.symlink?(linked_directory)
      assert_equal 'git-pull,unknown-sibling', File.read(config)
    end
  end

  def test_shared_failure_summary_reports_one_installation_unit_and_multiple_menu_items
    output, errors, status = run_definitions(<<~'ZSH')
      MANAGEMENT_ACTION=uninstall
      parse_feature_selection git-pull,git-rollback,file-hash || exit 1
      uninstall_feature() {
        if [[ "$1" == file-hash ]]; then
          UNINSTALL_OUTCOME=not-installed
          return 3
        fi
        return 9
      }
      uninstall_selected_features
      print_done_tips
    ZSH
    refute status.success?, errors
    assert_equal 1, status.exitstatus
    assert_includes output, '关联的 2 项菜单共同标记失败'
    assert_includes output, '卸载按安装单元汇总：成功 0，所选位置未安装 1，失败 1，未执行 0；菜单项：成功 0，无需卸载 1，失败 2，未执行 0'
    assert_includes output, '失败安装单元：IDE 项目工具 / Git操作'
  end

  def test_aggregate_build_location_matches_each_independent_manager
    output, errors, status = run_definitions(<<~'ZSH')
      WORKSPACE_DIR='/temporary/源码 中文'
      JOBS_FINDER_INSTALL_LOCATION=build
      app_path_for_key project-tools
      app_path_for_key desktop-tools
      JOBS_FINDER_INSTALL_LOCATION=applications
      JOBS_FINDER_APPLICATIONS_DIR='/temporary/应用程序'
      app_path_for_key project-tools
    ZSH
    assert status.success?, errors
    assert_includes output, '/temporary/源码 中文/【MacOS】IDE 项目工具 ／ Git操作/work/DerivedData/Build/Products/Debug/JobsProjectTools.app'
    assert_includes output, '/temporary/源码 中文/【MacOS】桌面模拟器与文件显示工具/work/DerivedData/Build/Products/Debug/JobsDesktopTools.app'
    assert_includes output, '/temporary/应用程序/Jobs自定义右键菜单.app/Contents/Applications/JobsProjectTools.app'
  end

  def test_absent_aggregate_app_only_checks_its_selected_location_and_never_calls_worker
    Dir.mktmpdir('jobs-uninstall-absence-') do |workspace|
      output, errors, status = run_definitions(<<~'ZSH', workspace, real_location: true)
        WORKSPACE_DIR="$1"
        JOBS_FINDER_INSTALL_LOCATION=build
        MANAGEMENT_ACTION=uninstall
        parse_feature_selection git-pull,android-simulator-create || exit 1
        load_deployment_support() { print unexpected-deployment-library; return 99; }
        uninstall_selected_features
        print -r -- "result:$FINAL_EXIT_STATUS|absent:${#NOT_INSTALLED_FEATURES}|failed:${#FAILED_FEATURES}"
      ZSH
      assert status.success?, errors
      assert_includes output, 'result:0|absent:2|failed:0'
      refute_includes output, 'unexpected-deployment-library'
    end
  end

  def test_non_directory_app_collision_is_failure_not_absence
    Dir.mktmpdir('jobs-uninstall-collision-') do |workspace|
      app = File.join(workspace, 'work/JobsFileHasherDerivedData/Build/Products/Debug/JobsFileHasher.app')
      FileUtils.mkdir_p(File.dirname(app))
      File.write(app, 'preserve existing file')
      output, errors, status = run_definitions(<<~'ZSH', workspace, real_location: true)
        WORKSPACE_DIR="$1"
        JOBS_FINDER_INSTALL_LOCATION=build
        MANAGEMENT_ACTION=uninstall
        parse_feature_selection file-hash || exit 1
        uninstall_selected_features
        print -r -- "result:$FINAL_EXIT_STATUS|absent:${#NOT_INSTALLED_FEATURES}|failed:${#FAILED_FEATURES}"
      ZSH
      assert status.success?, errors
      assert_includes output, 'result:1|absent:0|failed:1'
      assert_includes output, '非目录对象占用'
      assert_equal 'preserve existing file', File.read(app)
    end
  end

  def test_app_management_block_keeps_completed_and_absent_results_and_skips_later_units
    output, errors, status = run_definitions(<<~'ZSH')
      MANAGEMENT_ACTION=uninstall
      parse_feature_selection git-pull,file-hash,run-authorize,flutter-run,ios-pod-update || exit 1
      uninstall_feature() {
        print -r -- "attempt:$1"
        case "$1" in
          project-tools) return 0 ;;
          file-hash) UNINSTALL_OUTCOME=not-installed; return 3 ;;
          run-authorize) return 77 ;;
          *) print unexpected-later-uninstall; return 99 ;;
        esac
      }
      uninstall_selected_features
      print -r -- "result:$FINAL_EXIT_STATUS|success:${#SUCCEEDED_FEATURES}|absent:${#NOT_INSTALLED_FEATURES}|failed:${#FAILED_FEATURES}|skipped:${#UNINSTALL_SKIPPED_FEATURES}"
      print_done_tips
    ZSH
    assert_equal 77, status.exitstatus, errors
    assert_includes output, 'result:77|success:1|absent:1|failed:1|skipped:2'
    assert_includes output, "JOBS_MANAGER_BLOCKED\tapp-management\t77"
    assert_includes output, "JOBS_MANAGER_EVENT\tflutter-run\tskipped"
    assert_includes output, "JOBS_MANAGER_EVENT\tios-pod-update\tskipped"
    refute_includes output, 'attempt:flutter-tools'
    refute_includes output, 'attempt:ios-tools'
    refute_includes output, 'unexpected-later-uninstall'
  end

  def test_app_management_control_file_cannot_be_hidden_by_child_success_code
    Dir.mktmpdir('jobs-uninstall-blocked-') do |directory|
      marker = File.join(directory, 'app-management.blocked')
      File.write(marker, '')
      output, errors, status = run_definitions(<<~'ZSH', marker)
        MANAGEMENT_ACTION=uninstall
        JOBS_FINDER_BLOCKED_FILE="$1"
        parse_feature_selection git-pull,path_copier || exit 1
        uninstall_feature() {
          print -r -- "attempt:$1"
          print -r -- app-management > "$JOBS_FINDER_BLOCKED_FILE"
          return 0
        }
        uninstall_selected_features
        print -r -- "result:$FINAL_EXIT_STATUS|success:${#SUCCEEDED_FEATURES}|failed:${#FAILED_FEATURES}|skipped:${#UNINSTALL_SKIPPED_FEATURES}"
      ZSH
      assert status.success?, errors
      assert_includes output, 'result:77|success:0|failed:1|skipped:1'
      refute_includes output, 'attempt:path_copier'
      assert_includes output, "JOBS_MANAGER_EVENT\tgit-pull\tfailed"
      assert_includes output, "JOBS_MANAGER_EVENT\tpath_copier\tskipped"
    end
  end
end
