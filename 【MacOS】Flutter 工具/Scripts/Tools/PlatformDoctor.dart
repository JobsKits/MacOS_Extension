part of 'FlutterProjectTools.dart';

// Flutter 开发辅助工具的平台诊断与按项修复，由 FlutterProjectTools.dart 的平台入口调用。

String _doctorToolsDir() => File.fromUri(Platform.script).parent.path;

String _windowsShell() => join(
    Platform.environment['SystemRoot'] ?? r'C:\Windows',
    'System32/WindowsPowerShell/v1.0/powershell.exe');

List<String> _powershellArgs(String body) => [
      '-NoProfile',
      '-Command',
      "\$ErrorActionPreference = 'Stop'; $body",
    ];

Future<void> _doctorCommand(
  Project p,
  String executable,
  List<String> args,
  Map<String, String> env,
) async {
  final result = await runOnce(executable, args, p.root, environment: env);
  final message = cleanOutput(result);
  if (result.exitCode != 0) fail('$executable ${args.join(' ')} (${terminalExitCode(result.exitCode, stderr)})\n$message');
  if (message.isNotEmpty) stdout.writeln(message);
}

Future<void> _doctorInstall(
  Project p,
  String executable,
  List<String> args,
  Map<String, String> env,
) async {
  final process = await Process.start(executable, args, workingDirectory: p.root,
      environment: env, mode: ProcessStartMode.inheritStdio);
  final result = await process.exitCode;
  if (result != 0) fail('$executable 返回 $result。');
}

String? _doctorTool(String name, Map<String, String> env, [List<String> extra = const []]) {
  final paths = (env['PATH'] ?? Platform.environment['PATH'] ?? '')
      .split(Platform.isWindows ? ';' : ':')
      .where((path) => path.isNotEmpty)
      .map((path) => join(path, name));
  for (final path in [...paths, ...extra]) {
    if (file(path)) return path;
  }
  return null;
}

void _checkProjectPlatform(Project p, String target) {
  final manifests = switch (target) {
    'android' => ['settings.gradle', 'settings.gradle.kts'],
    'ios' || 'macos' => ['Runner.xcodeproj/project.pbxproj'],
    'web' => ['index.html'],
    'windows' || 'linux' => ['CMakeLists.txt'],
    _ => throw ArgumentError.value(target),
  };
  if (!manifests.any((entry) => file(join(p.root, '$target/$entry')))) {
    fail('缺少 $target/ 下的平台工程入口 ${manifests.join(' 或 ')}。请核对项目是否支持此平台。');
  }
}

// Generate in an empty sibling directory so Flutter can never rewrite the app's Dart sources.
bool _canAddPlatform(Project p, String target) {
  if (FileSystemEntity.typeSync(join(p.root, target), followLinks: false) != FileSystemEntityType.notFound) return false;
  final metadata = join(p.root, '.metadata');
  return file(metadata) && RegExp(r'^project_type:\s*app\s*$', multiLine: true).hasMatch(read(metadata));
}

Future<void> _addPlatform(Project p, String target, Map<String, String> env) async {
  if (!_canAddPlatform(p, target)) fail('项目类型或目标目录已经变化，停止生成。');
  final name = RegExp(r'''^name:\s*["']?([a-z][a-z0-9_]*)["']?\s*(?:#.*)?$''', multiLine: true)
      .firstMatch(read(join(p.root, 'pubspec.yaml')))?[1];
  if (name == null) fail('无法从 pubspec.yaml 确定应用名称。');
  final temp = Directory(p.root).createTempSync('.jobs-flutter-platform-');
  try {
    final scaffold = join(temp.path, 'template');
    final result = await p.flutterRun(['create', '--no-pub', '--platforms=$target', '--project-name', name, scaffold],
        environment: env);
    if (result.exitCode != 0) fail('Flutter 生成 $target 模板失败。');
    final generated = Directory(join(scaffold, target));
    if (!generated.existsSync() || !_canAddPlatform(p, target)) fail('所选平台目录无法发布。');
    generated.renameSync(join(p.root, target));
  } finally {
    temp.deleteSync(recursive: true);
  }
}

void _checkPlatformCache(Project p, String target) {
  final cache = join(p.sdk, 'bin/cache');
  final stamp = target == 'web' ? 'flutter_web_sdk' : '$target-sdk';
  final engine = read(join(cache, 'engine.stamp')).trim();
  if (engine.isEmpty || !file(join(cache, '$stamp.stamp')) ||
      read(join(cache, '$stamp.stamp')).trim() != engine) {
    fail('$target 缓存版本和当前 Flutter Engine 未对齐。');
  }
  if (target == 'web') {
    if (!file(join(cache, 'flutter_web_sdk/libraries.json'))) fail('缺少 Flutter Web SDK libraries.json。');
    return;
  }
  final directory = Directory(join(cache, 'artifacts/engine'));
  final prefix = {'macos': 'darwin-', 'ios': 'ios', 'android': 'android-', 'windows': 'windows-', 'linux': 'linux-'}[target]!;
  final artifacts = {
    'ios': ['Flutter.xcframework', 'Flutter.framework'],
    'macos': ['FlutterMacOS.xcframework', 'FlutterMacOS.framework'],
    'android': ['flutter.jar'],
    'windows': ['flutter_windows.dll'],
    'linux': ['libflutter_linux_gtk.so'],
  }[target]!;
  if (directory.existsSync() && directory.listSync().whereType<Directory>().any((entry) =>
      entry.uri.pathSegments.where((part) => part.isNotEmpty).last.startsWith(prefix) &&
      artifacts.any((name) => file(join(entry.path, name)) || dir(join(entry.path, name))))) return;
  fail('缺少 $target 引擎制品 ${artifacts.join(' 或 ')}。');
}

Map<String, String> _androidEnvironment(Project p, Map<String, String> env) {
  final properties = join(p.root, 'android/local.properties');
  if (!file(properties)) return env;
  final location = RegExp(r'^\s*sdk\.dir\s*=\s*(.+?)\s*$', multiLine: true).firstMatch(read(properties));
  if (location == null) return env;
  final sdk = location[1]!.replaceAllMapped(RegExp(r'\\([\\:=#! ])'), (match) => match[1]!);
  return {...env, 'ANDROID_HOME': sdk, 'ANDROID_SDK_ROOT': sdk};
}

Future<void> _checkAndroidDoctor(Project p, Map<String, String> env) async {
  // Flutter doctor reports other platforms in the same invocation. Inspect the Android validator only.
  final sdkEnv = _androidEnvironment(p, env);
  final result = await runOnce(p.flutter, ['doctor', '-v'], p.root, environment: sdkEnv);
  final output = cleanOutput(result);
  final blocks = output.split(RegExp(r'(?=^\s*\[[^\]]\]\s+)', multiLine: true));
  final android = blocks.where((block) => RegExp(r'^\s*\[[^\]]\]\s+Android toolchain\b',
      caseSensitive: false).hasMatch(block)).firstOrNull;
  if (android == null || !RegExp(r'^\s*\[(?:✓|√)\]').hasMatch(android)) {
    fail(android?.trim() ?? 'Android toolchain 诊断未返回；请检查本项目 Flutter 的 doctor 输出。');
  }
  stdout.writeln(android.trim());
  final sdk = sdkEnv['ANDROID_HOME'] ?? Platform.environment['ANDROID_HOME'] ??
      Platform.environment['ANDROID_SDK_ROOT'];
  if (sdk == null) return;
  for (final name in ['app/build.gradle', 'app/build.gradle.kts']) {
    final gradle = join(p.root, 'android/$name');
    if (!file(gradle)) continue;
    final content = read(gradle);
    final api = RegExp(r'^\s*compileSdk(?:Version)?\s*(?:=\s*)?(\d+)\b', multiLine: true).firstMatch(content)?[1];
    if (api != null && !file(join(sdk, 'platforms/android-$api/android.jar'))) {
      fail('项目需要 platforms;android-$api，当前 SDK 缺少 android.jar。');
    }
    final build = RegExp(r'^\s*buildToolsVersion\s*(?:=\s*)?["\x27]([0-9.]+)["\x27]', multiLine: true).firstMatch(content)?[1];
    final aapt = Platform.isWindows ? 'aapt2.exe' : 'aapt2';
    if (build != null && !file(join(sdk, 'build-tools/$build/$aapt'))) {
      fail('项目需要 build-tools;$build，当前 SDK 缺少 $aapt。');
    }
  }
}

Future<void> inspectPlatform(Project p, String platform, Checks checks,
    [Map<String, String> environment = const {}]) async {
  await checks.check('$platform 平台工程', () async => _checkProjectPlatform(p, platform),
      repair: _canAddPlatform(p, platform) ? 'platform-template' : null);
  await checks.check('$platform Flutter 引擎缓存', () async => _checkPlatformCache(p, platform),
      repair: 'platform-cache');
  switch (platform) {
    case 'android':
      await checks.check('Android SDK、Java 与许可', () => _checkAndroidDoctor(p, environment),
          repair: 'android-tools');
    case 'ios':
    case 'macos':
      await checks.check('Xcode 与 $platform SDK', () async {
        await _doctorCommand(p, '/usr/bin/xcodebuild', ['-version'], environment);
        await _doctorCommand(p, '/usr/bin/xcodebuild', ['-checkFirstLaunchStatus'], environment);
        await _doctorCommand(p, '/usr/bin/xcrun',
            ['--sdk', platform == 'ios' ? 'iphoneos' : 'macosx', '--show-sdk-path'], environment);
      }, repair: 'xcode');
      if (file(join(p.root, '$platform/Podfile'))) {
        await checks.check('CocoaPods', () async {
          final pod = _doctorTool('pod', environment, ['/opt/homebrew/bin/pod', '/usr/local/bin/pod',
            join(Platform.environment['JOBS_HOMEBREW_INSTALL_PREFIX'] ?? join(home, '.local/homebrew'), 'bin/pod'), join(home, '.homebrew/bin/pod')]);
          if (pod == null) fail('工程使用 Podfile，未找到 pod。');
          await _doctorCommand(p, pod, ['--version'], environment);
        }, repair: 'pods');
      }
    case 'web':
      await checks.check('Web 调试浏览器', () async {
        final configured = environment['CHROME_EXECUTABLE'] ?? Platform.environment['CHROME_EXECUTABLE'];
        final browsers = [
          if (configured != null) configured,
          if (Platform.isMacOS) ...[
            '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
            '$home/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
            '/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge',
          ],
          if (Platform.isWindows)
            for (final key in ['ProgramFiles', 'ProgramFiles(x86)', 'LOCALAPPDATA'])
              if (Platform.environment[key] case final String root)
                for (final app in ['Google/Chrome/Application/chrome.exe', 'Microsoft/Edge/Application/msedge.exe'])
                  join(root, app),
          if (Platform.isLinux)
            for (final name in ['google-chrome', 'chromium', 'chromium-browser'])
              if (_doctorTool(name, environment) case final String browser) browser,
        ];
        final browser = browsers.where(file).firstOrNull;
        if (browser == null) fail('没有找到可用的 Chrome / Chromium / Edge。');
        if (Platform.isWindows) {
          await _doctorCommand(p, _windowsShell(), _powershellArgs(
              r'$v = [Diagnostics.FileVersionInfo]::GetVersionInfo($env:JOBS_DOCTOR_BROWSER).ProductVersion; if (-not $v) { throw "Browser version unavailable" }; $v'),
              {...environment, 'JOBS_DOCTOR_BROWSER': browser});
        } else {
          await _doctorCommand(p, browser, ['--version'], environment);
        }
      }, repair: 'browser');
    case 'windows':
      await checks.check('Visual Studio C++、CMake 与 Windows SDK', () =>
          _doctorCommand(p, _windowsShell(), _windowsDesktopArgs(false),
              {...environment, 'JOBS_DOCTOR_TOOLS': _doctorToolsDir()}), repair: 'msvc');
    case 'linux':
      for (final tool in ['clang++', 'cmake', 'ninja', 'pkg-config']) {
        await checks.check('Linux $tool', () => _doctorCommand(p, tool, ['--version'], environment),
            repair: 'linux-tools');
      }
      await checks.check('GTK 3 开发包', () => _doctorCommand(p, 'pkg-config',
          ['--modversion', 'gtk+-3.0'], environment), repair: 'linux-tools');
  }
}

// Both operations use the package's architecture-aware MSVC/SDK checks.
List<String> _windowsDesktopArgs(bool install) {
  final action = install
      ? r'if (-not $tools.Ready) { Install-JobsSetupWindowsDesktopTools $project $tools }'
      : r'if (-not $tools.Ready) { throw ($tools.Issues -join "; ") }; $tools.VersionText';
  return _powershellArgs(r"$module = Import-Module (Join-Path $env:JOBS_DOCTOR_TOOLS 'ProjectSetup.psm1') -DisableNameChecking -PassThru; " +
      r'& $module { $project = (Get-Location).Path; $tools = Get-JobsSetupWindowsDesktopTools $project; ' + action + ' }');
}

Future<void> _repairXcode(Project p, String platform, Map<String, String> env) async {
  const developer = '/Applications/Xcode.app/Contents/Developer';
  final active = await runOnce('/usr/bin/xcode-select', ['-p'], p.root, environment: env);
  final current = env['DEVELOPER_DIR'] ?? Platform.environment['DEVELOPER_DIR'] ??
      (active.stdout as String).trim();
  if (current.endsWith('.app/Contents/Developer') && dir(current)) {
    env['DEVELOPER_DIR'] = current;
  } else if (dir(developer)) {
    env['DEVELOPER_DIR'] = developer;
  } else {
    await _doctorInstall(p, '/usr/bin/open', ['macappstore://itunes.apple.com/app/id497799835'], env);
    stdout.writeln('请在 App Store 完成 Xcode 安装，按回车继续。');
    if (stdin.readLineSync() != '' || !dir(developer)) fail('尚未确认完整 Xcode 安装。');
    env['DEVELOPER_DIR'] = developer;
  }
  // Leave license acceptance and administrator authorization to Apple's native workflow.
  final ready = await runOnce('/usr/bin/xcodebuild', ['-checkFirstLaunchStatus'], p.root, environment: env);
  if (ready.exitCode != 0) {
    final app = Directory(env['DEVELOPER_DIR']!).parent.parent.path;
    await _doctorInstall(p, '/usr/bin/open', [app], env);
    stdout.writeln('请在 Xcode 中完成首次配置和许可，按回车复检。');
    if (stdin.readLineSync() != '') fail('Xcode 首次配置未确认。');
  }
  if (platform == 'ios') {
    final sdk = await runOnce('/usr/bin/xcrun', ['--sdk', 'iphoneos', '--show-sdk-path'], p.root, environment: env);
    if (sdk.exitCode != 0) {
      await _doctorInstall(p, '/usr/bin/xcodebuild', ['-downloadPlatform', 'iOS'], env);
    }
  }
}

Future<void> _linuxPackages(Project p, Map<String, String> env, bool browser) async {
  final apt = _doctorTool('apt-get', env), dnf = _doctorTool('dnf', env);
  if (apt == null && dnf == null) fail('请通过当前发行版的软件源准备缺失的工具。此入口支持 apt-get 和 dnf。');
  final packages = browser
      ? [apt != null && file('/etc/lsb-release') && read('/etc/lsb-release').contains('Ubuntu') ? 'chromium-browser' : 'chromium']
      : apt != null
          ? ['clang', 'cmake', 'ninja-build', 'pkg-config', 'libgtk-3-dev', 'g++']
          : ['clang', 'cmake', 'ninja-build', 'pkgconf-pkg-config', 'gtk3-devel', 'gcc-c++'];
  final manager = apt ?? dnf!;
  final uid = await Process.run('id', ['-u'], environment: env);
  final root = uid.exitCode == 0 && '${uid.stdout}'.trim() == '0';
  stdout.writeln('使用本机已配置的软件源安装 ${packages.join(' ')}。');
  await _doctorInstall(p, root ? manager : 'sudo',
      [if (!root) manager, 'install', ...packages], env);
}

Future<void> repairPlatform(Project p, String platform, Set<String> issues,
    Map<String, String> environment) async {
  if (issues.contains('platform-template')) await _addPlatform(p, platform, environment);
  if (issues.contains('android-tools')) {
    if (Platform.isMacOS) {
      const name = '【MacOS】RepairAndroidSdk.zsh';
      final flat = join(_doctorToolsDir(), 'RepairAndroidSdk.zsh');
      await _doctorInstall(p, '/bin/zsh',
          [file(flat) ? flat : join(_doctorToolsDir(), '$name/$name'), p.root, '--confirmed'], environment);
    } else if (Platform.isWindows) {
      await _doctorInstall(p, _windowsShell(), _powershellArgs(
          r"$m = Import-Module (Join-Path $env:JOBS_DOCTOR_TOOLS 'Action.psm1') -DisableNameChecking -PassThru; & $m { Repair-JobsToolsAndroidSdk (Get-Location).Path -Confirmed }"),
          {...environment, 'JOBS_DOCTOR_TOOLS': _doctorToolsDir()});
    } else {
      fail('此宿主没有随包 Android SDK 安装器；请通过 Android Studio SDK Manager 准备组件。');
    }
    final sdkEnvironment = _androidEnvironment(p, environment);
    final doctor = await runOnce(p.flutter, ['doctor', '-v'], p.root, environment: sdkEnvironment);
    if (RegExp(r'Android license status unknown|Android licenses? not accepted|Android licenses? have not been accepted',
        caseSensitive: false).hasMatch(cleanOutput(doctor))) {
      if (Platform.isWindows) {
        await _doctorInstall(p, _windowsShell(), _powershellArgs(
            r'& $env:JOBS_DOCTOR_FLUTTER doctor --android-licenses; exit $LASTEXITCODE'),
            {...sdkEnvironment, 'JOBS_DOCTOR_FLUTTER': p.flutter});
      } else {
        await _doctorInstall(p, p.flutter, ['doctor', '--android-licenses'], sdkEnvironment);
      }
    }
  }
  if (issues.contains('xcode')) await _repairXcode(p, platform, environment);
  if (issues.contains('pods') || (issues.contains('browser') && Platform.isMacOS)) {
    final pods = issues.contains('pods');
    stdout.writeln(pods ? '通过 Homebrew 安装 CocoaPods。' : '通过 Homebrew Cask 安装 Google Chrome。');
    final status = await callDoctorWorker(p, 'SetupHomebrew.zsh', ['--doctor-install', p.root, pods ? 'cocoapods' : 'google-chrome'], environment);
    if (status == 130) throw const DoctorCancelled();
    if (status != 0) fail('Homebrew 安装退出码 ${terminalExitCode(status, stderr)}。');
  }
  if (issues.contains('browser') && Platform.isWindows) {
    await _doctorInstall(p, 'winget.exe',
        ['install', '--id', 'Google.Chrome', '--exact', '--source', 'winget', '--interactive'], environment);
  }
  if (issues.contains('msvc')) {
    await _doctorInstall(p, _windowsShell(), _windowsDesktopArgs(true),
        {...environment, 'JOBS_DOCTOR_TOOLS': _doctorToolsDir()});
  }
  if (issues.contains('linux-tools') || (issues.contains('browser') && Platform.isLinux)) {
    await _linuxPackages(p, environment, issues.contains('browser'));
  }
  if (issues.contains('platform-cache')) {
    final result = await p.flutterRun(['precache', '--$platform'], environment: environment, seconds: 1800);
    if (result.exitCode != 0) fail('Flutter precache --$platform 返回 ${terminalExitCode(result.exitCode, stderr)}。');
  }
}
