# frozen_string_literal: true
# 在独立终端与临时仓库验证首次提交、远端检查和推送。Git 仅允许 file 协议，浏览器由桩记录。

require 'fileutils'
require 'json'
require 'minitest/autorun'
require 'open3'
require 'pty'
require 'io/console'
require 'timeout'
require 'tmpdir'

class GitInitializerScriptTests < Minitest::Test
  SCRIPT = File.expand_path('../../【MacOS】新建Git本地仓并同步/Scripts/【MacOS】InitializeGitRepository.zsh/【MacOS】InitializeGitRepository.zsh', __dir__)
  HTTPS = 'https://host.invalid/group/project.git'
  SSH = 'git@host.invalid:group/project.git'
  SSH_URI = 'ssh://git@host.invalid:2222/group/project.git'
  START = ['直接回车开始', "\n"].freeze
  MESSAGE = ['首次提交说明', "\n"].freeze
  BRANCH = ['远程分支名', "\n"].freeze
  REMOTE = ['请输入远程仓库地址', HTTPS + "\n"].freeze
  PUSH = ['是否同步？', "\n"].freeze
  RETRY_PUSH = ['直接回车重试推送', "\n"].freeze
  RETRY_QUERY = ['直接回车重试查询', "\n"].freeze
  OPEN_REMOTE = ['是否打开远端？', "\n"].freeze

  # 使用隔离的 Git 配置，测试目标特意嵌入另一个仓库。
  def setup
    @root = File.realpath(Dir.mktmpdir('jobs-git-init'))
    @target = File.join(@root, "中文 目录 ' 100%")
    @bare = File.join(@root, 'remote.git')
    @script = File.join(@root, '转移后 入口.zsh')
    @opened = File.join(@root, 'opened')
    @env = {
      'HOME' => @root, 'TMPDIR' => @root, 'PATH' => "#{@root}:/usr/bin:/bin",
      'TERM' => 'xterm-256color', 'TERM_PROGRAM' => 'Apple_Terminal', 'LANG' => 'en_US.UTF-8',
      'GIT_CONFIG_NOSYSTEM' => '1', 'GIT_TERMINAL_PROMPT' => '0', 'GIT_ALLOW_PROTOCOL' => 'file'
    }
    FileUtils.cp(SCRIPT, @script)
    FileUtils.mkdir_p(File.join(@target, 'visible'))
    FileUtils.mkdir_p(File.join(@target, '.github'))
    %w[visible/.nested visible/doc.txt -file .env .github/job ignored].each do |name|
      File.write(File.join(@target, name), name)
    end
    File.write(File.join(@target, '.gitignore'), "ignored\n")
    File.write(File.join(@root, 'open'), "#!/bin/sh\nprintf '%s\\n' \"$@\" >> \"$HOME/opened\"\n")
    File.chmod(0o700, File.join(@root, 'open'))
    git(@root, 'init', '-q')
    git(@root, 'init', '-q', '--bare', @bare)
    git(@root, 'config', '--global', 'user.email', 'test@host.invalid')
    git(@root, 'config', '--global', 'user.name', 'Tester')
    [HTTPS, SSH, SSH_URI].each do |url|
      git(@root, 'config', '--global', '--add', "url.#{@bare}.insteadOf", url)
    end
  end

  # 仅清理本次临时夹具。
  def teardown
    FileUtils.remove_entry_secure(@root)
  end

  # 读取实际 Git 状态，失败时保留诊断。
  def git(directory, *args)
    value, error, result = Open3.capture3(@env, '/usr/bin/git', '-C', directory, *args, unsetenv_others: true)
    assert result.success?, error
    value.chomp
  end

  # 看到对应提示再逐项发送按键，避免测试预先代答尚未出现的确认。
  def interact(*steps, env: {})
    output = +''
    count = 0
    cursor = 0
    result = nil
    PTY.spawn(@env.merge(env), '/bin/zsh', '-f', @script, @target, chdir: '/', unsetenv_others: true) do |reader, writer, pid|
      writer.sync = true
      writer.winsize = [40, 220]
      begin
        Timeout.timeout(12) do
          loop do
            output << reader.readpartial(4096).force_encoding('UTF-8')
            next if count >= steps.size || !output.valid_encoding?
            prompt, answer = steps[count]
            index = output.index(prompt, cursor)
            next unless index
            cursor = index + prompt.length
            count += 1
            answer = answer.call if answer.respond_to?(:call)
            writer.write(answer)
          end
        end
      rescue EOFError, Errno::EIO
        result = Process.wait2(pid).last
      rescue Timeout::Error
        Process.kill('KILL', pid) rescue nil
        Process.wait(pid) rescue nil
        flunk output
      end
    end
    assert_equal steps.size, count, output
    [result.exitstatus, output]
  end

  # 真实提交及推送到空裸仓，核对父仓、顶层隐藏项和上游分支。
  def test_defaults_and_retry
    code, out = interact(['直接回车开始', " \n"], START, MESSAGE, ['远程分支名', "bad..ref\n"], BRANCH,
                         ['请输入远程仓库地址', "\n"], ['请输入远程仓库地址', "--upload-pack=x\n"],
                         ['请输入远程仓库地址', "https://user:token@host.invalid/group/p.git\n"],
                         ['请输入远程仓库地址', "https://host.invalid/missing.git\n"], REMOTE, PUSH, OPEN_REMOTE,
                         env: { 'GIT_DIR' => "#{@root}/.git", 'GIT_WORK_TREE' => @root, 'GIT_INDEX_FILE' => "#{@root}/.git/index" })
    assert_equal 0, code, out
    assert_includes out, "\e[1;32m🌱 新建Git本地仓并同步\e[0m"
    assert_includes out, "\e[1;31m首次提交说明"
    assert_includes out, "\e[32;4m#{HTTPS}\e[0m"
    assert_includes out, '暂时无法访问'
    assert_equal %w[-file .github/job .gitignore visible/.nested visible/doc.txt], git(@target, 'ls-files').lines.map(&:chomp)
    assert_empty git(@root, 'ls-files')
    assert_equal 'first commit', git(@bare, 'log', '-1', '--format=%s', 'main')
    assert_equal 'origin/main', git(@target, 'rev-parse', '--abbrev-ref', '@{upstream}')
    assert_equal HTTPS, git(@target, 'config', '--local', 'remote.origin.url')
    assert_equal ["https://host.invalid/group/project\n"], File.readlines(@opened)
    log = File.read(Dir[File.join(@root, 'JobsGitInitializer.*')].fetch(0))
    refute_match(/\e|user:token/, log)
  end

  # 左键返回不重复提交，不让跟随的回车代替新地址。
  def test_custom_branch_and_back
    msg = '首次提交 "quotes" $(false) 100%'
    code, out = interact(START, ['首次提交说明', msg + "\n"], ['远程分支名', "+team/start\n"], REMOTE,
                         ['是否同步？', "skip\e[D\n"], ['请输入远程仓库地址', SSH_URI + "\n"], PUSH, OPEN_REMOTE)
    assert_equal 0, code, out
    assert_equal msg, git(@bare, 'log', '-1', '--format=%s', 'refs/heads/+team/start')
    assert_equal SSH_URI, git(@target, 'config', '--local', 'remote.origin.url')
    assert_equal "https://host.invalid/group/project\n", File.read(@opened)
    assert_equal 1, out.scan('已提交 ').size
    assert_equal 2, out.scan('请输入远程仓库地址').size
  end

  # 非空输入只设置 origin，禁色时不会写入 SGR。
  def test_skip
    code, out = interact(START, MESSAGE, BRANCH, ['请输入远程仓库地址', SSH + "\n\n"],
                         ['是否同步？', " \n"], env: { 'NO_COLOR' => '' })
    assert_equal 0, code, out
    assert_equal SSH, git(@target, 'config', '--local', 'remote.origin.url')
    assert_empty git(@bare, 'for-each-ref')
    refute_match(/\e\[[0-9;]*m/, out)
    refute File.exist?(@opened)
  end

  # 模拟打开菜单后目录中出现 .git 文件、目录或断链。
  def test_recheck
    marker = File.join(@target, '.git')
    [-> { File.write(marker, 'unrelated') }, -> { Dir.mkdir(marker) }, -> { File.symlink('missing', marker) }].each do |create|
      code, out = interact(['直接回车开始', -> { create.call; "\n" }])
      refute_equal 0, code
      assert_includes out, '已有 .git'
      assert_equal 'unrelated', File.read(marker) if File.file?(marker)
      FileUtils.remove_entry(marker)
    end
    code, out = interact(START, env: { 'JOBS_GIT_INIT_EXPECTED_ID' => '0:1' })
    refute_equal 0, code
    assert_includes out, '目录已被替换'
    refute File.exist?(marker)
  end

  # 文件夹为空时不制造无内容提交。
  def test_empty_folder
    @target = Dir.mktmpdir('empty', @root)
    code, out = interact(START)
    refute_equal 0, code
    assert_includes out, '没有可提交的文件'
    assert_empty git(@target, 'for-each-ref')
  end

  # 直接传入父仓的元数据目录同样需要阻止。
  def test_metadata_folder
    @target = File.join(@root, '.git', 'objects')
    code, out = interact(START)
    refute_equal 0, code
    assert_includes out, '元数据目录'
    refute File.exist?(File.join(@target, '.git'))
  end

  # 验证后如有人另配 origin，不得覆盖，也不能推到新目标。
  def test_concurrent_origin
    code, out = interact(START, MESSAGE, BRANCH, REMOTE, ['是否同步？', lambda {
      git(@target, 'remote', 'add', 'origin', 'unrelated')
      "\n"
    }])
    refute_equal 0, code
    assert_includes out, '未覆盖已有远端'
    assert_equal 'unrelated', git(@target, 'remote', 'get-url', 'origin')
    assert_empty git(@bare, 'for-each-ref')
    refute File.exist?(@opened)
  end

  # 等待确认时外部修改了推送目标，不能依照旧的读取验证继续上传。
  def test_push_url_diverged
    code, out = interact(START, MESSAGE, BRANCH, REMOTE, ['是否同步？', lambda {
      git(@target, 'config', '--local', 'url.unrelated.pushInsteadOf', HTTPS)
      "\n"
    }])
    refute_equal 0, code
    assert_includes out, '推送目标与验证地址不一致'
    assert_empty git(@bare, 'for-each-ref')
    refute File.exist?(@opened)
  end

  # EOF 不是允许推送的空行。
  def test_eof
    code, _out = interact(['直接回车开始', "\x04"])
    assert_equal 130, code
    refute File.exist?(File.join(@target, '.git'))
    code, out = interact(START, MESSAGE, BRANCH, REMOTE, ['是否同步？', "\x04"])
    assert_equal 130, code, out
    assert_empty git(@bare, 'for-each-ref')
    refute File.exist?(@opened)
  end

  # 远端已有不同历史，不能强制覆盖或误报成功。
  def test_rejected_push
    git(@root, 'commit', '-q', '--allow-empty', '-m', 'existing')
    git(@root, 'push', '-q', @bare, 'HEAD:refs/heads/main')
    code, out = interact(START, MESSAGE, BRANCH, REMOTE, PUSH, RETRY_PUSH, [RETRY_PUSH.first, "n\n"])
    assert_equal 130, code, out
    assert_equal 2, out.scan(RETRY_PUSH.first).size
    assert_includes out, '推送失败'
    refute_includes out, '是否打开远端？'
    assert_equal 'existing', git(@bare, 'log', '-1', '--format=%s', 'main')
    assert_equal 'first commit', git(@target, 'log', '-1', '--format=%s')
    refute File.exist?(@opened)
  end

  # 使用 Git 的 URL 改写将两种真实格式映射到隔离裸仓，网页必须去掉尾缀。
  def test_github_urls
    web = 'https://github.com/JobsKits/JobsRelayKits'
    git(@root, 'config', '--global', '--add', "url.#{@bare}.insteadOf", web + '.git')
    code, out = interact(START, MESSAGE, BRANCH, ['请输入远程仓库地址', web + "\n"],
                         ['是否同步？', "\e[D"], ['请输入远程仓库地址', web + ".git\n"], PUSH, OPEN_REMOTE)
    assert_equal 0, code, out
    assert_equal web + '.git', git(@target, 'config', '--local', 'remote.origin.url')
    assert_equal web, File.read(@opened).chomp
    assert_includes out, '文件 5/5'
    assert_includes out, '100%'
    assert_includes out, '速率'
  end

  # 仅在测试 HOME 放置命令替身，从不调用真实 gh。
  def command_stub(name, body)
    file = File.join(@root, name)
    File.write(file, "#!/bin/sh\n" + body)
    File.chmod(0o700, file)
    assert File.executable?(file)
  end

  # 前几次模拟连接超时，收到回车后才允许再次调用。最后一次走真实的文件协议。
  def simulate_timeouts(pushes: 2, queries: 0)
    @env['FAIL_PUSH_COUNT'] = pushes.to_s
    @env['FAIL_QUERY_COUNT'] = queries.to_s
    @attempts = File.join(@root, 'push-attempts')
    @queries = File.join(@root, 'query-attempts')
    command_stub('git', <<~'SH')
      case "$1 $2" in
        'push '*) log="$HOME/push-attempts"; failures="$FAIL_PUSH_COUNT" ;;
        'ls-remote --heads') log="$HOME/query-attempts"; failures="$FAIL_QUERY_COUNT" ;;
        *) exec /usr/bin/git "$@" ;;
      esac
      printf '%s\n' "$*" >> "$log"
      if test "$(wc -l < "$log")" -le "$failures"; then
        echo 'fatal: Failed to connect to github.com port 443 after 75002 ms: Could not connect to server' >&2
        exit 128
      fi
      exec /usr/bin/git "$@"
    SH
  end

  # 推送命令、提交、分支在连续重试时保持不变，打开网页仍单独询问一次。
  def check_push_retries(out, branch)
    attempts = File.readlines(@attempts)
    assert_equal 3, attempts.size
    assert_equal 1, attempts.uniq.size
    assert_includes attempts.first, "origin refs/heads/#{branch}:refs/heads/#{branch}"
    assert_equal 2, out.scan("\e[1;31m直接回车重试推送").size
    assert_equal 1, out.scan('已同步至').size
    assert_equal git(@target, 'rev-parse', "refs/heads/#{branch}"), git(@bare, 'rev-parse', "refs/heads/#{branch}")
    assert_equal "refs/heads/#{branch}", git(@target, 'config', "branch.#{branch}.merge")
  end

  def test_initialize_retry_push
    simulate_timeouts
    code, out = interact(START, MESSAGE, BRANCH, REMOTE, PUSH, RETRY_PUSH, RETRY_PUSH, OPEN_REMOTE)
    assert_equal 0, code, out
    check_push_retries(out, 'main')
    assert_equal 1, out.scan('请输入远程仓库地址').size
    assert_equal 1, out.scan('是否打开远端？').size
    assert_equal ['https://host.invalid/group/project'], File.readlines(@opened, chomp: true)
    assert_equal '1', git(@target, 'rev-list', '--count', 'HEAD')
  end

  # GitHub 公开仓库与提交已经建好，推送 443 超时后只重试推送。
  def test_github_retry_push
    github_entry(true)
    simulate_timeouts
    code, out = interact(START, ['GitHub 仓库名', "Project\n"], MESSAGE, BRANCH, PUSH, RETRY_PUSH, RETRY_PUSH, OPEN_REMOTE)
    assert_equal 0, code, out
    check_push_retries(out, 'main')
    assert_equal 2, out.scan('Failed to connect to github.com port 443').size
    assert_equal 1, File.readlines(@calls).size
    assert_equal 1, out.scan('是否同步？').size
    assert_equal '1', git(@target, 'rev-list', '--count', 'HEAD')
    assert_equal [@url], File.readlines(@opened, chomp: true)
  end

  def test_initialize_retry_rejects_replaced_target
    simulate_timeouts(pushes: 1)
    code, out = interact(START, MESSAGE, BRANCH, REMOTE, PUSH, [RETRY_PUSH.first, lambda {
      git(@target, 'remote', 'set-url', '--push', 'origin', 'changed')
      "\n"
    }])
    refute_equal 0, code, out
    assert_equal 1, File.readlines(@attempts).size
    assert_empty git(@bare, 'for-each-ref')
    refute File.exist?(@opened)
  end

  # 私有启动目录与项目分离，避免依赖终端工作目录。
  def use_entry(name, resource)
    path = "../../【MacOS】#{name}/Scripts/【MacOS】#{resource}.zsh/【MacOS】#{resource}.zsh"
    FileUtils.cp(File.expand_path(path, __dir__), @script)
  end

  # 制作可重复推送的已提交本地分支。
  def push_entry
    use_entry('仅push', 'PushGitRepository')
    git(@target, 'init', '-q', '-b', 'main')
    git(@target, 'add', 'visible/doc.txt')
    git(@target, 'commit', '-qm', 'original')
    git(@target, 'remote', 'add', 'origin', @bare)
  end

  # 即使存在过期缓存和远程标签，远端无 heads 也只能问新名字。
  def test_only_push_empty
    push_entry
    git(@target, 'update-ref', 'refs/remotes/origin/stale', 'HEAD')
    git(@target, 'push', '-q', 'origin', 'HEAD:refs/tags/demo')
    File.write(File.join(@target, 'visible/doc.txt'), 'pending')
    git(@target, 'add', 'visible/doc.txt')
    before = git(@target, 'write-tree')
    code, out = interact(START, ['远程分支名', "bad..ref\n"], BRANCH)
    assert_equal 0, code, out
    assert_equal 'original', git(@bare, 'log', '-1', '--format=%s', 'main')
    assert_equal 'origin/main', git(@target, 'rev-parse', '--abbrev-ref', '@{upstream}')
    assert_equal before, git(@target, 'write-tree')
    assert_equal '1', git(@target, 'rev-list', '--count', 'HEAD')
    refute File.exist?(@opened)
  end

  # 用真实 fzf 上下移动，选择非当前分支；默认选项不能代答。
  def test_only_push_choose_with_fzf
    push_entry
    git(@target, 'branch', 'release/test')
    git(@target, 'push', '-q', 'origin', 'main', 'release/test')
    git(@target, 'commit', '-qm', 'local only', '--allow-empty')
    code, out = interact(START, ['origin/', -> { sleep 0.2; "\e[B\r" }],
                         env: { 'FZF_DEFAULT_OPTS' => '--filter=main', 'FZF_DEFAULT_COMMAND' => 'false' })
    assert_equal 0, code, out
    assert_equal 'release/test', git(@target, 'config', 'branch.release/test.merge').sub('refs/heads/', '')
    assert_equal 'main', git(@target, 'branch', '--show-current')
    assert_equal 'original', git(@bare, 'log', '-1', '--format=%s', 'main')
  end

  # 仅一个分支仍须显式选择。无匹配时可退回，Esc 不推送。
  def test_only_push_back_and_escape
    push_entry
    git(@target, 'push', '-q', 'origin', 'main')
    git(@target, 'commit', '-qm', 'unpublished', '--allow-empty')
    code, out = interact(START, ['origin/', -> { sleep 0.2; "notthere\e[D\r" }], START,
                         ['origin/', -> { sleep 0.2; "\e" }])
    assert_equal 130, code, out
    assert_equal 2, out.scan('正在查询 origin').size
    assert_equal 'original', git(@bare, 'log', '-1', '--format=%s', 'main')
  end

  # 无同名本地分支，不能改用 HEAD。查询失败不得误报空仓。
  def test_only_push_invalid_source_and_remote
    push_entry
    git(@target, 'push', '-q', 'origin', 'main:refs/heads/other')
    code, out = interact(START, ['origin/', -> { sleep 0.2; "\r" }])
    refute_equal 0, code
    assert_includes out, '找不到同名本地分支'
    git(@target, 'remote', 'set-url', 'origin', 'https://user:secret@host.invalid/repo.git')
    code, out = interact(START, [RETRY_QUERY.first, "q\n"])
    assert_equal 130, code, out
    assert_includes out, '查询 origin 失败'
    refute_includes out, '远程分支名（'
    refute_includes out, 'user:secret'
  end

  # 验证父仓、嵌套仓、gitdir 文件及目标变化。
  def test_only_push_nested_and_worktree
    use_entry('仅push', 'PushGitRepository')
    code, out = interact(START)
    refute_equal 0, code
    assert_includes out, '仓库根目录'
    push_entry
    other = File.join(@root, 'linked')
    git(@target, 'worktree', 'add', '-qb', '+other', other)
    @target = other
    assert File.file?(File.join(@target, '.git'))
    code, out = interact(START, ['远程分支名', "\e[D\n"], START, ['远程分支名', "+other\n"])
    assert_equal 0, code, out
    assert_equal 'original', git(@bare, 'log', '-1', '--format=%s', 'refs/heads/+other')
  end

  # 复现 Git 进度的回车分段及 HTTP 空响应，写包完成不能替代远端确认。
  def test_only_push_transfer_failure
    push_entry
    command_stub('git', <<~'SH')
      if test "$1" = push; then
        printf 'Writing objects:  50%% (2/4), 2.30 MiB | 1.15 MiB/s\r' >&2
        sleep 0.1
        printf 'Writing objects: 100%% (4/4), 4.60 MiB | 2.30 MiB/s, done.\r\n' >&2
        printf "fatal: unable to access 'https://user:secret@host.invalid/p': Empty reply from server\n" >&2
        exit 128
      fi
      exec /usr/bin/git "$@"
    SH
    code, out = interact(START, BRANCH, [RETRY_PUSH.first, " \n"])
    assert_equal 130, code, out
    assert_includes out, '2/4 50%'
    assert_includes out, '4.60 MiB'
    assert_includes out, '2.30 MiB/s'
    assert_includes out, 'Empty reply from server'
    assert_includes out, '推送失败'
    refute_includes out, '是否打开远端？'
    refute_includes out, '已同步至'
    refute_includes out, 'user:secret'
    refute_includes File.read(Dir[File.join(@root, 'JobsGitPusher.*')].first), 'user:secret'
  end

  # 查询阶段重试后仍需选分支。推送阶段不再查询，也不改推当前 HEAD。
  def test_only_push_retry_query_then_push
    push_entry
    git(@target, 'branch', 'release/test')
    git(@target, 'push', '-q', 'origin', 'release/test')
    git(@target, 'commit', '-qm', 'local only', '--allow-empty')
    simulate_timeouts(queries: 2)
    code, out = interact(START, RETRY_QUERY, RETRY_QUERY, ['origin/', -> { sleep 0.2; "\r" }], RETRY_PUSH, RETRY_PUSH)
    assert_equal 0, code, out
    check_push_retries(out, 'release/test')
    assert_equal 3, File.readlines(@queries).size
    assert_equal 2, out.scan(RETRY_QUERY.first).size
    refute_includes out, '远程分支名（'
    assert_equal 'main', git(@target, 'branch', '--show-current')
    assert_equal 'original', git(@bare, 'log', '-1', '--format=%s', 'release/test')
  end

  def test_only_push_retry_cancel
    push_entry
    simulate_timeouts(pushes: 10)
    ["n\n", "\x04", "\x03"].each_with_index do |answer, index|
      code, out = interact(START, ['远程分支名', "main\n\n"], [RETRY_PUSH.first, answer])
      assert_equal 130, code, out
      assert_equal index + 1, File.readlines(@attempts).size
      refute_includes out, '已同步至'
    end
    assert_empty git(@bare, 'for-each-ref')
    refute File.exist?(@opened)
  end

  def test_only_push_retry_rejects_new_commit
    push_entry
    simulate_timeouts(pushes: 1)
    code, out = interact(START, BRANCH, [RETRY_PUSH.first, lambda {
      git(@target, 'commit', '-qm', 'new commit', '--allow-empty')
      "\n"
    }])
    refute_equal 0, code, out
    assert_equal 1, File.readlines(@attempts).size
    assert_empty git(@bare, 'for-each-ref')
    refute File.exist?(@opened)
  end


  # 使用和 Finder 相同的单文件终端入口，不调用真实的 GitHub、浏览器或剪贴板。
  def worktree_action(action, remote: false)
    use_entry('仅push', 'PushGitRepository')
    @env['JOBS_GIT_ACTION'] = action
    git(@target, 'init', '-q', '-b', 'main')
    git(@target, 'remote', 'add', 'origin', HTTPS) if remote
    command_stub('pbcopy', 'cat > "$HOME/copied"')
  end

  def test_stage_only_includes_deletions_but_not_ignored
    worktree_action('git-add')
    git(@target, 'add', 'visible/doc.txt')
    git(@target, 'commit', '-qm', 'before')
    File.delete(File.join(@target, 'visible/doc.txt'))
    sub = git(@target, 'rev-parse', 'HEAD')
    code, out = interact(START)
    assert_equal 0, code, out
    assert_equal sub, git(@target, 'rev-parse', 'HEAD')
    assert_equal %w[-file .env .github/job .gitignore visible/.nested], git(@target, 'ls-files').lines.map(&:chomp)
    assert_empty git(@root, 'ls-files')
  end

  def test_stage_commit_custom
    worktree_action('git-add-commit')
    message = '中文 "quotes" & $HOME'
    code, out = interact(START, ['请输入提交说明', message + "\n"])
    assert_equal 0, code, out
    assert_equal message, git(@target, 'log', '-1', '--format=%s')
    assert_empty git(@target, 'status', '--porcelain')
  end

  def test_stage_commit_retry_push_empty_message
    worktree_action('git-add-commit-push', remote: true)
    simulate_timeouts
    code, out = interact(START, ['请输入提交说明', "\n"], ['是否推送', "\n"], RETRY_PUSH, RETRY_PUSH)
    assert_equal 0, code, out
    check_push_retries(out, 'main')
    assert_empty git(@bare, 'log', '-1', '--format=%s', 'main')
    assert_equal '1', git(@target, 'rev-list', '--count', 'HEAD')
    assert_empty git(@target, 'status', '--porcelain')
  end

  def test_commit_push_respects_index_and_upstream
    worktree_action('git_empty_commit_push')
    git(@target, 'remote', 'add', 'work', HTTPS)
    git(@target, 'config', 'branch.main.remote', 'work')
    git(@target, 'config', 'branch.main.merge', 'refs/heads/local-test')
    git(@target, 'add', 'visible/doc.txt')
    code, out = interact(START, ['请输入提交说明', "one\n"], ['work/local-test？', "\n"])
    assert_equal 0, code, out
    assert_equal 'visible/doc.txt', git(@bare, 'ls-tree', '-r', '--name-only', 'local-test')
    assert_equal 'one', git(@bare, 'log', '-1', '--format=%s', 'local-test')
    code, out = interact(START, ['请输入提交说明', "\n"], ['是否推送', "\n"])
    assert_equal 0, code, out
    assert_empty git(@target, 'log', '-1', '--format=%s')
    assert_equal git(@target, 'rev-parse', 'HEAD^:visible/doc.txt'), git(@bare, 'rev-parse', 'local-test:visible/doc.txt')
    assert_equal '2', git(@bare, 'rev-list', '--count', 'local-test')
  end

  def test_combined_push_checks_remote_before_staging
    worktree_action('git-add-commit-push')
    code, out = interact(START)
    refute_equal 0, code, out
    assert_includes out, '未配置 origin'
    assert_empty git(@target, 'ls-files')
    assert_empty git(@target, 'branch')
  end

  def test_declining_push_keeps_just_the_local_commit
    worktree_action('git-add-commit-push', remote: true)
    code, out = interact(START, ['请输入提交说明', "local only\n"], ['是否推送', "no\n"])
    assert_equal 0, code, out
    assert_equal 'local only', git(@target, 'log', '-1', '--format=%s')
    assert_empty git(@bare, 'branch')
    refute File.exist?(@opened)
  end

  def test_changed_index_aborts_commit
    worktree_action('git_empty_commit_push', remote: true)
    code, out = interact(START, ['请输入提交说明', lambda {
      git(@target, 'add', 'visible/doc.txt')
      "\n"
    }])
    refute_equal 0, code, out
    assert_includes out, '暂存区已变化'
    assert_empty git(@target, 'branch')
  end

  def test_paste_and_open_ssh
    worktree_action('git_remote')
    code, out = interact(['请粘贴 Git 远程地址', "https://a:b@host.invalid/test.git\n"],
                         ['请粘贴 Git 远程地址', "ssh://a:b@host.invalid/test.git\n"],
                         ['请粘贴 Git 远程地址', SSH + "\n"])
    assert_equal 0, code, out
    assert_equal SSH, git(@target, 'config', '--local', 'remote.origin.url')
    assert_equal 'https://host.invalid/group/project', File.read(@opened).chomp
    assert_empty git(@target, 'ls-files')
  end

  def test_paste_and_copy_remote
    worktree_action('git_remote_copier')
    code, out = interact(['请粘贴 Git 远程地址', HTTPS + "\n"])
    assert_equal 0, code, out
    assert_equal HTTPS, File.read(File.join(@root, 'copied'))
    assert_equal HTTPS, git(@target, 'config', '--local', 'remote.origin.url')
    refute File.exist?(@opened)
  end

  def test_public_origin_and_copy_or_open
    github_entry
    select_project('Project')
    worktree_action('git_remote_copier')
    %w[git_remote_copier git_remote].each do |action|
      code, out = interact(['请粘贴 Git 远程地址', "\n"], ['是否创建 GitHub 公开空仓库', "\n"],
                           ['默认：Project', "\n"], env: { 'JOBS_GIT_ACTION' => action })
      assert_equal 0, code, out
      assert_equal @url + '.git', git(@target, 'config', '--local', 'remote.origin.url')
      assert_empty git(@target, 'branch')
      assert_empty git(@target, 'ls-files')
      git(@target, 'remote', 'remove', 'origin')
    end
    assert_equal @url + '.git', File.read(File.join(@root, 'copied'))
    assert_equal @url, File.read(@opened).chomp
    assert_equal 2, File.readlines(@calls).size
  end

  def test_cancel_creation_or_inconsistent_receipt
    github_entry
    worktree_action('git_remote')
    code, out = interact(['请粘贴 Git 远程地址', "\n"], ['是否创建 GitHub 公开空仓库', "n\n"])
    assert_equal 130, code, out
    refute File.exist?(@calls)
    code, out = interact(['请粘贴 Git 远程地址', "\n"], ['是否创建 GitHub 公开空仓库', "\n"],
                         ['GitHub 仓库名', "Project\n"], env: { 'TEST_RECEIPT' => JSON.generate(private: true, visibility: 'private', html_url: @url) })
    refute_equal 0, code, out
    assert_equal 1, File.readlines(@calls).size
    assert_empty git(@target, 'remote')
    refute File.exist?(@opened)
  end

  def test_do_not_override_remote_added_during_entry
    worktree_action('git_remote')
    code, out = interact(['请粘贴 Git 远程地址', lambda {
      git(@target, 'remote', 'add', 'other', HTTPS)
      SSH + "\n"
    }])
    refute_equal 0, code, out
    assert_equal 'other', git(@target, 'remote')
    refute File.exist?(@opened)
  end

  # 登录账号及建仓接口都用本地替身，拒绝不符合约定的 API 请求。
  def github_entry(full = false)
    full ? use_entry('创建GitHub仓库并同步', 'CreateAndSyncGitHub') : use_entry('仅创建GitHub远程仓库', 'CreateGitHubRepository')
    @env['GH_TOKEN'] = 'isolated-local-test'
    @env['GH_CONFIG_DIR'] = File.join(@root, 'gh')
    @url = 'https://github.com/Tester/Project'
    @env['TEST_RECEIPT'] = JSON.generate(private: false, visibility: 'public', html_url: @url)
    @env['TEST_JQ'] = ENV['PATH'].split(':').map { |dir| File.join(dir, 'jq') }.find { |file| File.executable?(file) }
    refute_nil @env['TEST_JQ'], '需要 jq 验证测试回执'
    @calls = File.join(@root, 'calls')
    git(@root, 'config', '--global', '--add', "url.#{@bare}.insteadOf", @url + '.git')
    command_stub('gh', <<~'SH')
      case "$*" in
        'api --hostname github.com user --jq .login') echo Tester; exit 0 ;;
        'api --hostname github.com --method POST user/repos --raw-field name='*' --field private=false --field auto_init=false --jq select(.private == false and .visibility == "public") | .html_url') ;;
        *) exit 42 ;;
      esac
      test "$#" -eq 14 || exit 42
      echo "$*" >> "$HOME/calls"
      case "$*" in
        *'name=occupied '*) echo 'gh: name already exists (HTTP 422)' >&2; exit 1 ;;
        *'name=forbidden '*) echo 'gh: 403 secret' >&2; exit 1 ;;
        *'name=unexpected '*) echo 'https://other.invalid/bad'; exit 0 ;;
        *'name=timeout '*) exit 1 ;;
        *'name=Project '*) printf '%s\n' "$TEST_RECEIPT" | "$TEST_JQ" -r "${14}" ;;
        *) exit 1 ;;
      esac
    SH
  end

  def select_project(name)
    folder = File.join(@root, name)
    File.rename(@target, folder)
    @target = folder
  end

  def include_markdown_tools(entry = SCRIPT)
    node = ENV['PATH'].split(':').map { |dir| File.join(dir, 'node') }.find { |file| File.executable?(file) }
    refute_nil node
    File.symlink(node, File.join(@root, 'node'))
    FileUtils.cp_r(File.join(File.dirname(entry), 'MarkdownToc'), @root)
    File.write(File.join(@target, 'README.md'), "# Project\n\n[toc]\n\n## 新功能\n")
    File.write(File.join(@target, '有效 [1].md'), "## 前言\n\n> 当前总行数：0\n\n内容\n")
  end

  # 模拟未建仓时已有的目录过滤器。报告在建仓后受 .gitignore 排除。
  def preseed_markdown
    tools = File.join(@target, '.jobs-markdown-toc')
    FileUtils.mkdir_p(tools)
    %w[MarkdownToc.mjs README.md].each { |name| FileUtils.cp(File.join(@root, 'MarkdownToc', name), tools) }
    FileUtils.mkdir_p(File.join(@target, 'reports'))
    File.write(File.join(@target, 'reports/README.md'), "# Report\n\n[toc]\n")
    File.open(File.join(@target, '.gitignore'), 'a') { |file| file.write("reports/\n.env\n") }
    files = %w[.github/Distribution/README.md .jobs-markdown-toc/README.md README.md reports/README.md]
    File.write(File.join(tools, 'manifest.json'), JSON.pretty_generate(version: 1, files: files) + "\n")
    File.open(File.join(@target, '.gitattributes'), 'w') do |file|
      file.puts '*.txt text', '# jobs-markdown-toc:start'
      files.each { |name| file.puts %("/#{name}" filter=jobs-markdown-toc) }
      file.puts '# jobs-markdown-toc:end'
    end
  end

  def include_github_doc
    FileUtils.mkdir_p(File.join(@target, '.github/Distribution'))
    File.write(File.join(@target, '.github/Distribution/README.md'), "# Distribution\n\n[toc]\n\n## Release\n")
    File.write(File.join(@target, '.github/private.md'), "# Ignored\n\n[toc]\n")
    File.open(File.join(@target, '.gitignore'), 'a') { |file| file.puts '.github/private.md' }
  end

  def check_markdown
    assert_includes git(@target, 'show', 'HEAD:README.md'), '<summary>📚 目录'
    assert_includes git(@target, 'show', 'HEAD:有效 [1].md'), '当前总行数：2'
    assert_includes File.read(File.join(@target, 'README.md')), "[toc]\n"
    assert_equal 'true', git(@target, 'config', '--local', 'filter.jobs-markdown-toc.required')
    hidden = git(@target, 'ls-files').lines.map(&:chomp).grep(/^\./)
    assert_equal %w[.gitattributes .github/Distribution/README.md .github/job .gitignore
                    .jobs-markdown-toc/MarkdownToc.mjs .jobs-markdown-toc/README.md .jobs-markdown-toc/manifest.json], hidden
    assert_includes git(@bare, 'show', 'main:.github/Distribution/README.md'), '<details>'
    assert_includes File.read(File.join(@target, '.github/Distribution/README.md')), "[toc]\n"
    assert_equal File.read(File.join(@target, '.gitignore')).chomp, git(@bare, 'show', 'main:.gitignore')
    manifest = JSON.parse(git(@bare, 'show', 'main:.jobs-markdown-toc/manifest.json'))
    assert_includes manifest.fetch('files'), '.github/Distribution/README.md'
    refute_includes manifest.fetch('files'), '.github/private.md'
    assert_empty git(@target, 'status', '--porcelain', '--untracked-files=no')
  end

  def test_github_default_name
    github_entry
    select_project('Project')
    code, out = interact(START, ['GitHub 仓库名（默认：Project，直接回车即创建）', "\n"], ['直接回车在浏览器', "n\n"])
    assert_equal 0, code, out
    assert_includes out, '🐙 仅创建GitHub远程仓库'
    assert_includes out, '公开空仓库（Public）'
    assert_includes out, '已创建 GitHub 公开仓库'
    assert_includes File.read(@calls), 'name=Project '
    refute File.exist?(File.join(@target, '.git'))
    refute File.exist?(@opened)
  end

  def test_github_default_name_with_sync_and_filter
    github_entry(true)
    select_project('Project')
    include_markdown_tools(File.expand_path('../../【MacOS】创建GitHub仓库并同步/Scripts/【MacOS】CreateAndSyncGitHub.zsh/【MacOS】CreateAndSyncGitHub.zsh', __dir__))
    include_github_doc
    preseed_markdown
    code, out = interact(START, ['默认：Project', "\n"], MESSAGE, BRANCH, PUSH, OPEN_REMOTE)
    assert_equal 0, code, out
    assert_includes out, '公开空仓库（Public）'
    assert_includes out, '已创建 GitHub 公开仓库'
    assert_equal @url + '.git', git(@target, 'config', 'remote.origin.url')
    assert_includes git(@bare, 'show', 'main:README.md'), '<details>'
    check_markdown
    attrs = git(@bare, 'show', 'main:.gitattributes')
    assert_includes attrs, '*.txt text'
    refute_includes attrs, 'reports/README.md'
    refute_includes git(@bare, 'show', 'main:.jobs-markdown-toc/manifest.json'), 'reports/README.md'
    refute_includes git(@bare, 'ls-tree', '-r', '--name-only', 'main'), 'reports/README.md'
    assert File.file?(File.join(@target, 'reports/README.md'))
    assert_empty git(@target, 'status', '--porcelain')
  end

  def test_init_filter_before_remote
    include_markdown_tools
    include_github_doc
    code, out = interact(START, MESSAGE, BRANCH, REMOTE, PUSH, OPEN_REMOTE)
    assert_equal 0, code, out
    check_markdown
  end

  def filter_entry
    use_entry('配置 Git 过滤器', 'ConfigureGitFilter')
    include_markdown_tools(File.expand_path('../../【MacOS】配置 Git 过滤器/Scripts/【MacOS】ConfigureGitFilter.zsh/【MacOS】ConfigureGitFilter.zsh', __dir__))
  end

  # 预置文件、已安装驱动均须二次确认，普通目录不借用父仓。
  def test_filter_confirmation
    filter_entry
    parent_config = File.binread(File.join(@root, '.git/config'))
    code, out = interact(START)
    assert_equal 0, code, out
    assert_includes out, '还原 [toc]'
    assert_includes out, '当前总行数'
    refute File.exist?(File.join(@target, '.git'))
    assert_equal parent_config, File.binread(File.join(@root, '.git/config'))
    prompt = '输入大写 YES'
    manifest = File.join(@target, '.jobs-markdown-toc/manifest.json')
    original = File.binread(manifest)
    File.write(File.join(@target, 'more.md'), "# More\n\n[toc]\n")
    ["\n", "yes\n", "YES \n", "\x04"].each do |answer|
      code, out = interact(START, [prompt, answer])
      assert_equal 130, code, out
      assert_equal original, File.binread(manifest)
    end
    git(@target, 'init', '-q')
    git(@target, 'add', 'visible/doc.txt')
    index = File.join(@target, '.git/index')
    before = File.binread(index)
    code, out = interact(START, [prompt, "YES\n"])
    assert_equal 0, code, out
    assert_includes File.read(manifest), 'more.md'
    assert_equal before, File.binread(index)
    config = File.binread(File.join(@target, '.git/config'))
    code, out = interact(START, [prompt, "\n"])
    assert_equal 130, code, out
    assert_equal config, File.binread(File.join(@target, '.git/config'))
    assert_equal before, File.binread(index)
  end

  def test_filter_upgrade_and_unknown_tool
    filter_entry
    git(@target, 'init', '-q')
    git(@target, 'add', 'visible/doc.txt')
    index = File.binread(File.join(@target, '.git/index'))
    code, out = interact(START)
    assert_equal 0, code, out
    tool = File.join(@target, '.jobs-markdown-toc/MarkdownToc.mjs')
    bundled = File.binread(File.join(@root, 'MarkdownToc/MarkdownToc.mjs'))
    fixture = ENV['JOBS_TEST_MARKDOWN_TOC']
    source = fixture ? File.binread(fixture).gsub("\r\n", "\n") : bundled
    confirm = ['输入大写 YES', "YES\n"]
    [source.gsub("\n", "\r\n"), source].uniq.each do |version|
      File.binwrite(tool, version)
      code, out = interact(START, confirm)
      assert_equal 0, code, out
      assert_equal bundled, File.binread(tool)
      assert_equal index, File.binread(File.join(@target, '.git/index'))
    end

    # 相同模板多一行也不能执行或覆盖。
    File.binwrite(tool, source + "\nimport { writeFileSync as mark } from 'node:fs'; mark('ran-unknown', '1');\n")
    paths = %w[.git/index .git/config .git/jobs-markdown-toc.json .gitattributes
               .jobs-markdown-toc/manifest.json .jobs-markdown-toc/README.md .jobs-markdown-toc/MarkdownToc.mjs]
    snapshot = -> { paths.map { |path| File.binread(File.join(@target, path)) } }
    before = snapshot.call
    code, out = interact(START, confirm)
    assert_equal 1, code, out
    assert_includes out, '无法识别现有转换工具'
    refute File.exist?(File.join(@target, 'ran-unknown'))
    assert_equal before, snapshot.call
  end

  def test_github_confirmed_line_only
    github_entry
    select_project('Other')
    code, out = interact(START, ['默认：Other', "\x04"])
    assert_equal 130, code, out
    refute File.exist?(@calls)
    code, out = interact(['直接回车开始', "\n\n"], ['默认：Other', " \n"], ['默认：Other', "Project\n"], ['直接回车在浏览器', "n\n"])
    assert_equal 0, code, out
    assert_includes File.read(@calls), 'name=Project '
    assert_equal 1, File.readlines(@calls).length
  end

  # 中文和空格不被自动改写，非法名称和重名都要重问。
  def test_github_only
    github_entry
    names = ['', '..', '.git', 'folder/other', 'a b', 'a' * 101, 'occupied', 'Project'].map { |name| ['GitHub 仓库名', name + "\n"] }
    code, out = interact(START, *names, ['直接回车在浏览器', lambda {
      refute File.exist?(@opened)
      "\n"
    }])
    assert_equal 0, code, out
    refute File.exist?(File.join(@target, '.git'))
    assert_equal 2, File.readlines(@calls).length
    assert_equal @url, File.read(@opened).chomp
    assert_includes out, @url
  end

  # 连接中断或信息不可信，不自动二次建仓。
  def test_github_uncertain
    github_entry(true)
    %w[timeout unexpected forbidden].each do |name|
      code, out = interact(START, ['GitHub 仓库名', name + "\n"])
      refute_equal 0, code
      refute_includes out, 'secret'
      refute File.exist?(File.join(@target, '.git'))
    end
    assert_equal 3, File.readlines(@calls).length
    refute File.exist?(@opened)
  end

  # 地址正确也不能替代双字段校验。保留 API 的原始类型，由脚本传入的 jq 表达式过滤。
  def test_github_unconfirmed_visibility
    receipts = [
      { private: true, visibility: 'private' },
      { private: false },
      { visibility: 'public' },
      { private: false, visibility: 'private' },
      { private: true, visibility: 'public' },
      { private: 'false', visibility: 'public' }
    ]
    attempts = 0
    [false, true].each do |full|
      github_entry(full)
      receipts.each do |fields|
        receipt = JSON.generate(fields.merge(html_url: @url))
        code, out = interact(START, ['GitHub 仓库名', "Project\n"], env: { 'TEST_RECEIPT' => receipt })
        refute_equal 0, code, out
        assert_match(/无法核实|未获确认/, out)
        refute_includes out, '已创建 GitHub'
        refute File.exist?(File.join(@target, '.git'))
        refute File.exist?(@opened)
        attempts += 1
        assert_equal attempts, File.readlines(@calls).size
      end
    end
  end

  # API 返回成功后同步至真实本地裸仓，不再问地址。
  def test_github_full
    github_entry(true)
    code, out = interact(START, ['GitHub 仓库名', "Project\n"], MESSAGE, BRANCH, PUSH, OPEN_REMOTE)
    assert_equal 0, code, out
    assert_equal 'first commit', git(@bare, 'log', '-1', '--format=%s', 'main')
    assert_equal @url + '.git', git(@target, 'config', 'remote.origin.url')
    assert_equal @url, File.read(@opened).chomp
    assert_equal 1, File.readlines(@calls).length
    assert_includes out, '文件 5/5'
  end

  # 输入时新增 gitdir 文件，不能继续请求。
  def test_github_marker_inserted_during_prompt
    github_entry
    code, _out = interact(START, ['GitHub 仓库名', lambda {
      File.write(File.join(@target, '.git'), 'gitdir: ../.git')
      "Project\n"
    }])
    refute_equal 0, code
    refute File.exist?(@calls)
  end


  # 实际查询和推送使用独立裸仓，只替换 get-url 的输出，模拟独立的推送地址。
  def push_with_web_origin
    push_entry
    command_stub('git', <<~'SH')
      if test "$*" = 'remote get-url --push --all -- origin'; then
        printf '%s\n' "$TEST_PUSH_URL"
        exit 0
      fi
      exec /usr/bin/git "$@"
    SH
  end

  # 在上游已写好后才可打开，浏览器只收到脱敏的仓库网页。
  def test_only_push_open_remote
    push_with_web_origin
    urls = {
      'https://github.com/JobsKits/JobsRelayKits.git' => 'https://github.com/JobsKits/JobsRelayKits',
      'https://user:secret@host.invalid:8080/group/p.git?token=hidden#ref' => 'https://host.invalid:8080/group/p',
      'git@host.invalid:group/p.git' => 'https://host.invalid/group/p',
      'ssh://git@host.invalid:2222/group/p.git' => 'https://host.invalid/group/p'
    }
    urls.each_with_index do |(url, page), i|
      step = i.zero? ? BRANCH : ['origin/', -> { sleep 0.2; "\r" }]
      code, out = interact(START, step, ['是否打开远端？', lambda {
        assert_equal 'origin/main', git(@target, 'rev-parse', '--abbrev-ref', '@{upstream}')
        assert_equal i, File.exist?(@opened) ? File.readlines(@opened).size : 0
        "\n"
      }], env: { 'TEST_PUSH_URL' => url })
      assert_equal 0, code, out
      assert_equal page, File.readlines(@opened).last.chomp
      assert_operator out.index('已同步至'), :<, out.index('是否打开远端？')
      assert_includes out, "\e[1;31m是否打开远端？"
      refute_match(/user:secret|token=hidden/, out)
    end
    Dir[File.join(@root,'JobsGitPusher.*')].each { |file| refute_match(/user:secret|token=hidden/, File.read(file)) }
  end

  # 前一步粘贴多余回车、非空或 EOF 都不能开网页。
  def test_open_is_a_separate_confirmation
    push_with_web_origin
    env = { 'TEST_PUSH_URL' => HTTPS }
    code, out = interact(START, ['远程分支名', "main\n\n"], ['是否打开远端？', " \n"], env: env)
    assert_equal 0, code, out
    refute File.exist?(@opened)
    code, out = interact(START, ['origin/', -> { sleep 0.2; "\r" }], ['是否打开远端？', "\x04"], env: env)
    assert_equal 130, code, out
    assert_equal 'origin/main', git(@target, 'rev-parse', '--abbrev-ref', '@{upstream}')
    refute File.exist?(@opened)
  end

  # 没有唯一网络仓库时不猜测网页，也不能打开本地文件。
  def test_multiple_push_destinations_do_not_open
    push_with_web_origin
    code, out = interact(START, BRANCH, env: { 'TEST_PUSH_URL' => "#{HTTPS}\n#{SSH}" })
    assert_equal 0, code, out
    assert_includes out, '无法确定唯一的远端网页'
    refute_includes out, '是否打开远端？'
    refute File.exist?(@opened)
  end

  # 浏览器失败不会变成推送失败。
  def test_browser_failure_does_not_retry
    command_stub('open', 'exit 1')
    code, out = interact(START, MESSAGE, BRANCH, REMOTE, PUSH, OPEN_REMOTE)
    assert_equal 0, code, out
    assert_includes out, '浏览器未能启动'
    refute_includes out, '推送失败'
    assert_equal 'first commit', git(@bare, 'log', '-1', '--format=%s', 'main')
  end

  # 完整建仓也必须单独确认，非空只跳过浏览器。
  def test_github_full_skip_browser
    github_entry(true)
    code, out = interact(START, ['GitHub 仓库名', "Project\n"], MESSAGE, BRANCH, PUSH, ['是否打开远端？', "n\n"])
    assert_equal 0, code, out
    refute File.exist?(@opened)
    assert_equal 'origin/main', git(@target, 'rev-parse', '--abbrev-ref', '@{upstream}')
  end

end
