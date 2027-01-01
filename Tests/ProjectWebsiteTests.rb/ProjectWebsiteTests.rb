# frozen_string_literal: true
# 在临时目录编译 Finder 菜单与独立面板，用本地替身验证 GitHub Pages 探测，不联网、不安装。

require 'fileutils'
require 'minitest/autorun'
require 'open3'
require 'tmpdir'

class ProjectWebsiteTests < Minitest::Test
  PACKAGE = File.expand_path('../../【MacOS】打开项目官网', __dir__)
  SCRIPT = File.join(PACKAGE, 'Scripts/【MacOS】ResolveProjectWebsite.zsh/【MacOS】ResolveProjectWebsite.zsh')
  PROJECT_URL = 'https://jobskits.github.io/SourceTree.sh/'
  REMOTE = 'git@github.com:JobsKits/SourceTree.sh.git'

  def setup
    @root = File.realpath(Dir.mktmpdir('jobs-project-website-'))
    @project = File.join(@root, "项目 ' & % #?+")
    @index = File.join(@project, '官网', 'index.html')
    @readme = File.join(@project, 'README.md')
    @environment = {
      'HOME' => @root, 'TMPDIR' => @root, 'PATH' => '/usr/bin:/bin',
      'LANG' => 'en_US.UTF-8', 'GIT_CONFIG_NOSYSTEM' => '1',
      'GIT_TERMINAL_PROMPT' => '0', 'GIT_ALLOW_PROTOCOL' => 'file'
    }
    FileUtils.mkdir_p(File.dirname(@index))
    File.write(@index, '<html></html>')
  end

  def teardown
    FileUtils.remove_entry_secure(@root) if @root
  end

  def execute(*args)
    output, error, result = Open3.capture3({ 'TMPDIR' => @root }, *args, chdir: @root)
    assert result.success?, "#{args.first}\n#{error}\n#{output}"
    output
  end

  def test_network_and_local_error_handling
    binary = File.join(@root, 'NetworkTests')
    resolver = File.join(PACKAGE, 'JobsProjectWebsite/ProjectWebsiteResolver/ProjectWebsiteResolver.swift')
    tests = File.expand_path('../ProjectWebsiteNetworkTests.swift', __dir__)
    execute('/usr/bin/xcrun', 'swiftc', '-swift-version', '5', '-parse-as-library', resolver, tests, '-o', binary)
    assert_includes execute(binary), '8 project website response checks, 2 local error checks'
  end

  def test_standalone_and_combined_menus
    binary = File.join(@root, 'ProjectWebsiteTests')
    sources = Dir[File.join(PACKAGE, 'Shared/*/*.swift')] + [
      File.join(PACKAGE, 'JobsProjectWebsiteFinderSync/FinderSync.swift'),
      File.expand_path('../ProjectWebsiteTests.swift', __dir__)
    ]
    [[], %w[-D JOBS_ORDERED_FINDER_MENU]].each do |mode|
      execute('/usr/bin/xcrun', 'swiftc', '-swift-version', '5', '-parse-as-library', *mode, *sources, '-o', binary)
      assert_match(/ProjectWebsiteTests: \d+ passed/, execute(binary))
      # 将独立测试程序放入最小应用包，验证宿主带图标时的真实资源加载路径。
      contents = File.join(@root, 'WebsiteIcon.app', 'Contents')
      executable = File.join(contents, 'MacOS', 'ProjectWebsiteTests')
      resources = File.join(contents, 'Resources')
      FileUtils.mkdir_p([File.dirname(executable), resources])
      FileUtils.cp(binary, executable, preserve: true)
      icon = execute('/usr/bin/plutil', '-extract', 'CFBundleIconFile', 'raw',
                     File.join(PACKAGE, 'JobsProjectWebsite/Info.plist')).strip
      assert_equal 'ProjectWebsite.icns', icon
      FileUtils.cp(File.join(PACKAGE, 'JobsProjectWebsite/Resource', icon), resources)
      assert_match(/ProjectWebsiteTests: \d+ passed/, execute(executable, '--require-icon'))
      assert_empty Dir[File.join(@root, 'ProjectWebsite-*')]
    end
  end

  def test_standalone_management_panel
    source = File.read(File.join(PACKAGE, 'Scripts/ManagementPanel.swift'))
    # 去掉面板启动入口，仅调用参数解析与本地化逻辑。
    assert source.sub!(%r{^// MARK: - Entry point.*?^// MARK: - Feature catalog}m, '')
    source << <<~'SWIFT'

      extension FeatureSelectionController {
          func verify(_ action: String) {
              precondition(visibleGroups.map(\.identifier) == ["general"])
              precondition(visibleGroups.first?.identifiers == ["project-website"])
              precondition(scopeIdentifiers == ["project-website"])
              precondition(managementAction == action)
              precondition(installLocation == "applications")
          }
      }
      let scope = ["--scope", "project-website"]
      let manager = ["--manager", CommandLine.arguments[1]]
      try FeatureSelectionController.parseArguments(manager).verify("install")
      for action in ["install", "uninstall"] {
          try FeatureSelectionController.parseArguments(manager + scope + ["--action", action]).verify(action)
      }
      for invalid in ["open-readme", "project-website,open-readme"] {
          precondition((try? FeatureSelectionController.parseArguments(manager + ["--scope", invalid])) == nil)
      }
      let option = FeatureOption.byIdentifier["project-website"]!
      precondition(option.displayTitle(option.title) == "🏠 打开项目官网")
      let variants = ManagerPanelPreferences.shared.variants(option.title)
      precondition(Set(variants).count == 10 && variants.contains("Open project website"))
    SWIFT
    fixture = File.join(@root, 'Panel.swift')
    binary = File.join(@root, 'Panel')
    File.write(fixture, source)
    execute('/usr/bin/xcrun', 'swiftc', fixture, '-o', binary)
    execute(binary, File.join(PACKAGE, 'Scripts/【MacOS】ManageExtension.zsh/【MacOS】ManageExtension.zsh'))
  end

  def git(*args)
    output, error, result = Open3.capture3(@environment, '/usr/bin/git', '-C', @project, *args, unsetenv_others: true)
    assert result.success?, error
    output
  end

  # 在脚本副本中只替换网络调用，保留实际 Git 远端和 README 解析。替换失败时不执行脚本。
  def check(expected, probe: expected, response: '200 text/html; charset=utf-8', status: 0, folder: @project, options: [])
    script = File.join(@root, 'resolve.zsh')
    log = File.join(@root, 'calls')
    source = File.read(SCRIPT)
    assert_equal 1, source.scan('/usr/bin/curl').size
    File.write(script, source.sub('/usr/bin/curl', '"$HOME/curl"'))
    File.write(log, '')
    stub = File.join(@root, 'curl')
    File.write(stub, <<~'SHELL')
      #!/bin/zsh -f
      print -rl -- "$@" >> "$HOME/calls"
      print -rn -- "$RESPONSE"
      exit "$RESULT"
    SHELL
    File.chmod(0o700, stub)
    environment = @environment.merge('RESPONSE' => response, 'RESULT' => status.to_s)
    output, error, result = Open3.capture3(environment, '/bin/zsh', '-f', script, folder, *options,
                                           chdir: '/', unsetenv_others: true)
    assert_equal !expected.nil?, result.success?, "#{error}\n#{output}"
    assert_equal expected ? "#{expected}\n" : '', output
    arguments = %w[-q --silent --head --proto =https --connect-timeout 4 --max-time 8 --output /dev/null --write-out]
    assert_equal probe ? arguments + ['%{http_code} %{content_type}', probe] : [], File.readlines(log, chomp: true)
  end

  def resolve(folder, expected)
    check(expected, probe: nil, folder: folder, options: ['--resolve-only'])
  end

  def subsite(name, readme)
    directory = File.join(@project, name)
    FileUtils.mkdir_p(File.join(directory, '.官网'))
    File.write(File.join(directory, '.官网', 'index.html'), '<html></html>')
    File.write(File.join(directory, 'README.md'), readme)
    directory
  end

  def test_resolve_without_probe_or_inherited_parent_site
    git('init', '-q')
    git('remote', 'add', 'origin', 'git@github.com:JobsKits/JobsGenesis.git')
    base = 'https://jobskits.github.io/JobsGenesis/'
    File.write(@readme, "[**JobsGenesis 官网**](#{base}portal/)")
    resolve(@project, base + 'portal/')
    check(base + 'portal/')
    check(nil, options: ['--unexpected'])
    check(nil, options: ['--resolve-only', '--resolve-only'])
    folder = subsite('OS@Extension', "[**OS@Extension 官网**](#{base})")
    resolve(folder, base)
    check(base, folder: folder)
    resolve(subsite('OS@Extension/Child', ''), nil)
    resolve(subsite('Child', "[项目官网](#{base})"), nil)
    resolve(subsite('Child', "[官网](#{base}portal/)"), nil)
  end

  def test_nested_directory_and_component_declarations
    git('init', '-q')
    git('remote', 'add', 'origin', REMOTE)
    directory = PROJECT_URL + 'byPods/JobsByPods/'
    summary = "[OC/JobsByPods · byPods 汇总官网](#{directory})\n[官网](#{directory}Child/)"
    resolve(subsite('JobsByPods', summary), directory)
    resolve(subsite('JobsByPods/Child@Pods', "[组件官网](#{directory}Child/)"), directory + 'Child/')
    swift = PROJECT_URL + 'JobsModules/'
    resolve(subsite('JobsModules', "[Swift/JobsModules 汇总官网](#{swift})"), swift)
    alias_site = swift + 'JobsSwiftMetalKit/'
    resolve(subsite('JobsModules/MetalKit@Pods', "# `JobsSwiftMetalKit`\n[组件官网](#{alias_site})"), alias_site)
    flutter = PROJECT_URL + 'JobsByPubs/jobs_adaptive_ui/'
    resolve(subsite('JobsByPubs/JobsAdaptiveUIByPub', "[组件官网](#{flutter})"), flutter)
    site = PROJECT_URL + 'JobsByRNPackages/官网/'
    resolve(subsite('JobsByRNPackages', "[计划发布地址](#{site})"), PROJECT_URL + 'JobsByRNPackages/%E5%AE%98%E7%BD%91/')
  end

  def test_nested_spoofed_ambiguous_and_unrelated_sites_are_rejected
    git('init', '-q')
    git('remote', 'add', 'origin', REMOTE)
    [
      'https://other.github.io/SourceTree.sh/Child/',
      'https://jobskits.github.io/Other/Child/',
      'https://jobskits.github.io/SourceTree.sh-Other/Child/',
      PROJECT_URL + 'Other/',
      PROJECT_URL + '../Child/',
      PROJECT_URL + '%2e%2e/Child/',
      PROJECT_URL + 'other//Child/',
      PROJECT_URL + 'Child/?target=other'
    ].each do |url|
      resolve(subsite('Child', "[组件官网](#{url})"), nil)
    end
    links = "[组件官网](#{PROJECT_URL}one/Child/)\n[组件官网](#{PROJECT_URL}two/Child/)"
    folder = subsite('Child', links)
    resolve(folder, nil)
    File.write(@readme, "[组件官网](#{PROJECT_URL}Child/)")
    FileUtils.ln_sf(@readme, File.join(folder, 'README.md'))
    resolve(folder, nil)
  end

  def test_worktree_remote_priority_and_account_page
    check(nil)
    git('init', '-q')
    git('remote', 'add', 'origin', 'git@gitee.com:x/y.git')
    check(nil)
    git('remote', 'add', 'GitHub', REMOTE)
    check(PROJECT_URL)
    check(nil, folder: File.dirname(@index))
    git('remote', 'set-url', 'origin', 'https://github.com/JobsKits/JobsOCBaseConfigDemo.git')
    check('https://jobskits.github.io/JobsOCBaseConfigDemo/')
    git('remote', 'set-url', 'origin', 'ssh://git@ssh.github.com:443/JobsKits/JobsKits.github.io.git')
    check('https://jobskits.github.io/')
  end

  def test_readme_branch_child_and_conflicts
    git('init', '-q')
    git('remote', 'add', 'origin', 'https://github.com/JobsKits/JobsOCBaseConfigDemo.git')
    git('remote', 'add', 'GitHub', REMOTE)
    branch = 'https://jobskits.github.io/JobsOCBaseConfigDemo/byPods/'
    child = 'https://jobskits.github.io/Parent/SourceTree.sh/'
    File.write(@readme, "[**Pages 目标地址**](#{branch})")
    check(branch)
    File.write(@readme, "[Pages 目标地址](#{branch})\n[SourceTree.sh 官网](#{child})")
    check(nil)
    File.write(@readme, "[SourceTree.sh 官网](#{child})")
    check(child)
    File.write(@readme, '[官网](https://other.github.io/JobsOCBaseConfigDemo/)')
    check('https://jobskits.github.io/JobsOCBaseConfigDemo/')
  end

  def test_only_200_html_is_accepted
    git('init', '-q')
    git('remote', 'add', 'origin', REMOTE)
    ['403 text/html', '301 text/html', '404 text/html', '200 application/json', '200 text/html+xml'].each do |response|
      check(nil, probe: PROJECT_URL, response: response)
    end
    check(nil, probe: PROJECT_URL, status: 7)
    check(PROJECT_URL, response: '200 TEXT/HTML')
  end
end
