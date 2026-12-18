// Self-contained Flutter project diagnostics and maintenance, shared by macOS / Windows.
// Repairs use the selected project and platform after an interactive confirmation.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

part 'PlatformDoctor.dart';

String join(String a, String b) => '$a${Platform.pathSeparator}$b';
String get home => Platform.environment[Platform.isWindows ? 'USERPROFILE' : 'HOME'] ?? '';
Never fail(String message) => throw StateError(message);
bool file(String path) => File(path).existsSync();
bool dir(String path) => Directory(path).existsSync();
String read(String path) {
  if (!file(path) || File(path).lengthSync() > 8 * 1024 * 1024) fail('文件缺失或超过 8 MiB：$path');
  return File(path).readAsStringSync();
}
Map<String, dynamic> object(String path) {
  final value = jsonDecode(read(path));
  if (value is! Map<String, dynamic>) fail('需要 JSON 对象：$path');
  return value;
}
bool supportsTerminalColor(Stdout output) {
  final env = Platform.environment;
  final term = env['TERM'] ?? '';
  return output.hasTerminal && output.supportsAnsiEscapes &&
      !env.containsKey('NO_COLOR') && env['PLAIN_OUTPUT'] != '1' &&
      env['IS_SOURCETREE_RUNTIME'] != '1' && !env.keys.any((key) {
        final name = key.toUpperCase();
        return name.startsWith('SOURCETREE') || name.startsWith('SOURCE_TREE');
      }) && term != 'dumb' && (Platform.isWindows || term.isNotEmpty);
}

bool get terminalColor => supportsTerminalColor(stdout);

String terminalExitCode(int code, Stdout destination) {
  if (!supportsTerminalColor(destination)) return '$code';
  final color = code == 0 ? 32 : 31;
  return '\x1b[${color}m$code\x1b[0m';
}

void printSuccess(String message, {Stdout? output}) {
  final destination = output ?? stdout;
  destination.writeln(supportsTerminalColor(destination) ? '\x1b[1;32m$message\x1b[0m' : message);
}

// Match complete JSON strings so escaped quotes or colons inside a value stay intact.
final _versionString = RegExp(r'"((?:[^"\\]|\\.)*)"(\s*:)?');
final _urlScheme = RegExp(r'^[a-z][a-z0-9+.-]*://', caseSensitive: false);

String styleVersionJson(Map<String, dynamic> version) {
  final text = const JsonEncoder.withIndent('  ').convert(version);
  return text.replaceAllMapped(_versionString, (match) {
    final value = match[1]!;
    final separator = match[2];
    if (separator != null) return '\x1b[32m"$value"\x1b[0m$separator';
    if (_urlScheme.hasMatch(value)) return '"\x1b[32;4m$value\x1b[0m"';
    return match[0]!;
  });
}

String inputChoicePrompt(String message) {
  return stdin.hasTerminal && terminalColor ? '\x1b[1;31m$message\x1b[0m' : message;
}

bool confirm(String message, {String word = ''}) {
  stdout.writeln(inputChoicePrompt(message));
  if (!stdin.hasTerminal) fail('请在交互终端执行；预览可用 --dry-run。');
  final answer = stdin.readLineSync();
  return answer != null && answer == word;
}
String safeSdkLog(String value) => value
    .replaceAllMapped(RegExp(r'([a-z][a-z0-9+.-]*://)[^\s/@]+@', caseSensitive: false), (m) => '${m[1]}***@')
    .replaceAllMapped(RegExp(r'(https?://[^\s?#]+)[?#][^\s]*', caseSensitive: false), (m) => '${m[1]}?[已省略]')
    .replaceAll(RegExp(r'(authorization|access[_-]?token|password|secret)\s*[:=]\s*[^\r\n]+', caseSensitive: false), '[已省略]');

Future<void> stopSdkProcessTree(Process process) async {
  if (Platform.isWindows) {
    await Process.run(join(Platform.environment['SystemRoot'] ?? r'C:\Windows', 'System32/taskkill.exe'), ['/PID', '${process.pid}', '/T', '/F']);
  } else {
    final listing = await Process.run('/bin/ps', ['-eo', 'pid=,ppid=']);
    final children = <int, List<int>>{};
    for (final line in '${listing.stdout}'.split('\n')) {
      final parts = line.trim().split(RegExp(r'\s+'));
      if (parts.length != 2) continue;
      final pid = int.tryParse(parts[0]), parent = int.tryParse(parts[1]);
      if (pid != null && parent != null) (children[parent] ??= []).add(pid);
    }
    void stop(int pid) {
      for (final child in children[pid] ?? <int>[]) { stop(child); }
      Process.killPid(pid, ProcessSignal.sigkill);
    }
    stop(process.pid);
  }
}

Future<ProcessResult> run(String command, List<String> args, String project,
    {Map<String, String>? environment, int seconds = 120, bool liveProgress = false}) async {
  final tool = command.split(RegExp(r'[/\\]')).last.toLowerCase();
  final sdk = RegExp(r'^(flutter|dart)(\.(bat|cmd|exe))?$').hasMatch(tool) &&
      args.isNotEmpty && ['--version', 'precache'].contains(args.first);
  if (!sdk) return runOnce(command, args, project, environment: environment, seconds: seconds, liveProgress: liveProgress);
  final log = File(join(Directory.systemTemp.path, 'JobsSdkAcquisition-$pid.log'));
  Process? active;
  var stopping = false;
  Future<void> stop(ProcessSignal signal) async {
    if (stopping) return;
    stopping = true;
    if (active != null) await stopSdkProcessTree(active!);
    stderr.writeln('已停止 SDK 获取。日志：${log.path}');
    exit(signal == ProcessSignal.sighup ? 129 : signal == ProcessSignal.sigint ? 130 : 143);
  }
  final signals = <StreamSubscription<ProcessSignal>>[ProcessSignal.sigint.watch().listen(stop)];
  if (!Platform.isWindows) {
    signals.add(ProcessSignal.sigterm.watch().listen(stop));
    signals.add(ProcessSignal.sighup.watch().listen(stop));
  }
  var attempt = 0;
  void report(String text, {bool success = false, int? code}) {
    final safe = safeSdkLog(text);
    if (success) {
      printSuccess(safe, output: stderr);
    } else {
      final display = code == null
          ? safe
          : safe.replaceFirst('（$code）', '（${terminalExitCode(code, stderr)}）');
      stderr.writeln(display);
    }
    log.writeAsStringSync('$safe\n', mode: FileMode.append);
  }
  try {
    while (true) {
      attempt++;
      report('SDK 首次初始化：$command ${args.join(' ')}；第 $attempt 次；失败自动重试，Ctrl+C 停止；日志：${log.path}');
      try {
        final result = await runOnce(command, args, project, environment: environment,
            seconds: seconds < 120 ? 120 : seconds, liveProgress: true,
            sdkAcquisition: true, sdkLog: log, onProcess: (process) { active = process; });
        active = null;
        if ([129, 130, 137, 143, -1, -2, -9, -15, -1073741510].contains(result.exitCode)) exit([129,137,143].contains(result.exitCode) ? result.exitCode : 130);
        final detail = cleanOutput(result);
        final networkFailure = RegExp(r'Failed to download|Could not (GET|HEAD|download)|IO exception while downloading|Error downloading|Unable to (download|resolve)|Failed to fetch|transfer closed|unexpected end of (file|archive)', caseSensitive: false).hasMatch(detail);
        if (RegExp(r'permission denied|access denied|no space left|disk.+full|invalid argument|unknown option|authentication failed', caseSensitive: false).hasMatch(detail)) fail(detail);
        if (result.exitCode == 0 && !networkFailure) {
          if (args.contains('--machine')) {
            final version = jsonDecode(result.stdout as String);
            if (version is! Map<String, dynamic>) fail('SDK 版本输出应为 JSON 对象。');
            if (liveProgress && supportsTerminalColor(stdout)) {
              stdout.writeln(styleVersionJson(version));
            }
          }
          report('SDK 初始化成功；共 $attempt 次。', success: true);
          return result;
        }
        report(
          'SDK 获取失败（${result.exitCode}）：$detail',
          code: result.exitCode,
        );
      } on TimeoutException catch (error) { report('$error；停止当次下载后自动重试。'); }
      final delay = attempt >= 5 ? 30 : 2 * (1 << (attempt - 1));
      report('$delay 秒后自动重试 SDK 获取。');
      await Future<void>.delayed(Duration(seconds: delay));
    }
  } finally {
    for (final signal in signals) { await signal.cancel(); }
    if (active != null) await stopSdkProcessTree(active!);
  }
}

String? macSdkRouteTaskCache;

Future<ProcessResult> runOnce(String command, List<String> args, String project,
    {Map<String, String>? environment, int seconds = 120, bool liveProgress = false, bool sdkAcquisition = false, File? sdkLog, void Function(Process)? onProcess}) async {
  // Process.start on Windows cannot directly execute .bat; command tokens are individually escaped.
  var executable = command;
  var arguments = args;
  var childEnvironment = environment;
  if (sdkAcquisition && Platform.isWindows) {
    final route = join(File.fromUri(Platform.script).parent.path,
        'SdkDownloadRoute.ps1${Platform.pathSeparator}SdkDownloadRoute.ps1');
    if (!file(route)) fail('缺少随包 SDK 网络选路模块：$route');
    executable = join(Platform.environment['SystemRoot'] ?? r'C:\Windows',
        'System32/WindowsPowerShell/v1.0/powershell.exe');
    arguments = ['-NoLogo', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', route,
      '-RunTool', command, '-RunDirectory', project,
      '-RunArgumentsBase64', base64Encode(utf8.encode(jsonEncode(args)))];
  } else if (sdkAcquisition && Platform.isMacOS) {
    final route = bundledDoctorScript('【MacOS】FlutterSDK网络选路.zsh');
    if (!file(route)) fail('缺少随包 SDK 网络选路模块：$route');
    if (macSdkRouteTaskCache == null) {
      final cache = await Process.run('/bin/zsh', [route, '--cache-dir']);
      if (cache.exitCode != 0) fail('无法建立 SDK 本任务网络缓存。');
      macSdkRouteTaskCache = '${cache.stdout}'.trim();
    }
    var sdkRoot = '';
    if (command.endsWith('/bin/flutter')) {
      sdkRoot = File(command).resolveSymbolicLinksSync();
      sdkRoot = Directory(File(sdkRoot).parent.parent.path).path;
    } else if (environment?['FLUTTER_ROOT'] != null) {
      sdkRoot = environment!['FLUTTER_ROOT']!;
    } else if (dir(join(project, '.fvm/flutter_sdk'))) {
      sdkRoot = Directory(join(project, '.fvm/flutter_sdk')).resolveSymbolicLinksSync();
    }
    childEnvironment = {...?environment,
      'JOBS_FLUTTER_ROUTE_CACHE_DIR': macSdkRouteTaskCache!,
      'JOBS_FLUTTER_ROUTE_CAPTURE_OUTPUT': '1',
      'JOBS_FLUTTER_ROUTE_MODE': args.isNotEmpty && args.first == 'precache' ? 'platform' : 'dart'};
    executable = '/bin/zsh';
    arguments = [route, '--run', 'Flutter SDK网络准备与获取', '${sdkLog?.path ?? join(Directory.systemTemp.path, 'JobsSdkAcquisition-$pid.log')}.route',
      sdkRoot, '', command, ...args];
  } else if (Platform.isWindows && RegExp(r'\.(bat|cmd)$', caseSensitive: false).hasMatch(command)) {
    String quote(String s) {
      if (RegExp(r'["%\r\n\x00]').hasMatch(s)) fail('批处理参数含不支持的字符：$s');
      return '"$s"';
    }
    executable = join(Platform.environment['SystemRoot'] ?? r'C:\Windows', 'System32/cmd.exe');
    arguments = ['/d', '/v:off', '/s', '/c', '"${[command, ...args].map(quote).join(' ')}"'];
  }
  final process = await Process.start(executable, arguments, workingDirectory: project, environment: childEnvironment);
  onProcess?.call(process);
  var lastOutput = DateTime.now();
  Future<String> capture(Stream<List<int>> stream, Stdout display) async {
    final captured = StringBuffer();
    // Hold the possible JSON document for validated display. Ordinary progress stays live.
    var inspectFirstToken = liveProgress && sdkAcquisition && args.contains('--machine') &&
        identical(display, stdout) && supportsTerminalColor(display);
    var holdJson = false;
    await for (final chunk in stream.transform(utf8.decoder)) {
      captured.write(chunk);
      lastOutput = DateTime.now();
      sdkLog?.writeAsStringSync(safeSdkLog(chunk), mode: FileMode.append);
      if (liveProgress) {
        if (holdJson) continue;
        if (inspectFirstToken) {
          final prefix = captured.toString();
          final content = prefix.trimLeft();
          if (content.isEmpty) continue;
          inspectFirstToken = false;
          holdJson = content.startsWith('{');
          if (holdJson) continue;
          display.write(prefix);
        } else {
          display.write(chunk);
        }
        await display.flush();
      }
    }
    return captured.toString();
  }
  final output = capture(process.stdout, stdout);
  final error = capture(process.stderr, stderr);
  int code;
  Timer? idleTimer;
  final idle = Completer<int>();
  if (sdkAcquisition) {
    idleTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (DateTime.now().difference(lastOutput).inMilliseconds >= seconds * 1000 && !idle.isCompleted) {
        idle.completeError(TimeoutException('SDK 无输出超时', Duration(seconds: seconds)));
      }
    });
  }
  try {
    code = sdkAcquisition
        ? await Future.any([process.exitCode, idle.future])
        : await process.exitCode.timeout(Duration(seconds: seconds));
  } catch (_) {
    await stopSdkProcessTree(process);
    await Future.wait([output, error]);
    rethrow;
  } finally { idleTimer?.cancel(); }
  return ProcessResult(process.pid, code, await output, await error);
}
String cleanOutput(ProcessResult result) => '${result.stdout}\n${result.stderr}'.replaceAll(RegExp(r'\x1b\[[0-?]*[ -/]*[@-~]'), '').trim();

class Project {
  final String root;
  late String sdk, flutter, dart;
  String pin = '';
  String? bindingError;
  final String? harmonyReceipt;
  Map<String, dynamic>? harmonyRecord;
  Project(String path, {bool diagnoseBinding = false, this.harmonyReceipt}) : root = Directory(path).resolveSymbolicLinksSync() {
    if (!dir(root) || !file(join(root, 'pubspec.yaml')) || !dir(join(root, 'lib'))) fail('请选择 Flutter 工程根目录。');
    final yaml = read(join(root, 'pubspec.yaml'));
    if (!RegExp(r'\bsdk\s*:\s*["\x27]?flutter\b').hasMatch(yaml)) fail('pubspec.yaml 未声明 Flutter SDK。');
    final link = join(root, '.fvm/flutter_sdk');
    final receipt = harmonyReceipt;
    if (receipt == null) {
      sdk = dir(link) ? Directory(link).resolveSymbolicLinksSync() : link;
    } else {
      final record = object(receipt);
      for (final key in ['Project', 'FlutterSdk', 'ToolHome', 'DevEcoSdkHome', 'OhosSdkHome', 'JavaHome']) {
        final value = record[key];
        if (value is! String || !Directory(value).isAbsolute) fail('鸿蒙工具链记录的 $key 路径无效。');
      }
      if (!dir(record['Project'] as String) || !FileSystemEntity.identicalSync(record['Project'] as String, root)) fail('鸿蒙工具链记录属于其它工程。');
      harmonyRecord = record;
      final selectedSdk = record['FlutterSdk'] as String;
      sdk = dir(selectedSdk) ? Directory(selectedSdk).resolveSymbolicLinksSync() : selectedSdk;
    }
    flutter = join(sdk, Platform.isWindows ? 'bin/flutter.bat' : 'bin/flutter');
    dart = join(sdk, Platform.isWindows ? 'bin/cache/dart-sdk/bin/dart.exe' : 'bin/cache/dart-sdk/bin/dart');
    if (harmonyRecord != null) {
      if (!file(flutter) || !file(dart)) {
        bindingError = '所选鸿蒙 SDK 缺少 Flutter 或同源 Dart。';
        if (!diagnoseBinding) fail(bindingError!);
      }
      return;
    }
    try {
      final modern = join(root, '.fvmrc');
      final legacy = join(root, '.fvm/fvm_config.json');
      final config = object(file(modern) ? modern : legacy);
      final selected = config['flutter'] ?? config['flutterSdkVersion'];
      if (selected is! String || selected.isEmpty || RegExp(r'[\x00-\x1f]').hasMatch(selected)) {
        fail('FVM 版本声明无效。');
      }
      pin = selected;
      if (!file(flutter) || !file(dart)) fail('项目 FVM 绑定缺失或 SDK 不完整。');
    } catch (error) {
      if (!diagnoseBinding) rethrow;
      bindingError = '$error';
    }
  }
  Project reload({bool diagnoseBinding = false}) => Project(root, diagnoseBinding: diagnoseBinding, harmonyReceipt: harmonyReceipt);

  Future<ProcessResult> flutterRun(List<String> args, {int seconds = 600, Map<String, String>? environment}) => run(flutter, args, root, seconds: seconds, environment: environment, liveProgress: true);
}

class Checks {
  final List<String> failures = [];
  final List<Uri> networkTargets = [];
  final Map<String, List<String>> repairs = {};

  Future<void> check(String title, Future<void> Function() operation, {String? repair}) async {
    try {
      await operation();
      printSuccess('✔ $title');
    } catch (error) {
      failures.add(title);
      if (repair != null) (repairs[repair] ??= []).add(title);
      final message = '✖ $title：$error';
      stdout.writeln(terminalColor ? '\x1b[31m$message\x1b[0m' : message);
    }
  }

}

String? findExecutable(String name, List<String> candidates, Map<String, String> environment) {
  for (final path in [...candidates, ...?(environment['PATH'] ?? Platform.environment['PATH'])?.split(Platform.isWindows ? ';' : ':').map((d) => join(d, name))]) {
    if (file(path)) return path;
  }
  return null;
}

const doctorPlatforms = {
  'native': '原生 Flutter', 'android': 'Android', 'ios': 'iOS', 'web': 'Web',
  'macos': 'macOS', 'windows': 'Windows', 'linux': 'Linux', 'harmony': 'OpenHarmony',
};

Future<Checks> inspectEnvironment(Project p, String platform, Map<String, String> environment) async {
  final harmony = platform == 'harmony';
  final saved = p.harmonyRecord;
  stdout.writeln('${doctorPlatforms[platform]} 环境体检\n项目：${p.root}');
  if (saved == null) stdout.writeln('FVM：${p.pin.isEmpty ? '未声明' : p.pin}');
  stdout.writeln('SDK：${p.sdk}');
  final checks = Checks();
  final separator = Platform.isWindows ? ';' : ':';
  final sdkBin = join(p.sdk, 'bin');
  final paths = (environment['PATH'] ?? Platform.environment['PATH'] ?? '').split(separator);
  environment['PATH'] = [sdkBin, ...paths.where((path) => path != sdkBin)].join(separator);
  String? toolRoot, sdkRoot, ohosRoot;
  String? expectedDart;
  if (harmony) {
    await checks.check('DevEco / CLT 与 SDK 定位', () async {
      final configured = saved?['ToolHome'] as String? ?? environment['TOOL_HOME'] ?? Platform.environment['DEVECO_STUDIO_HOME'] ?? Platform.environment['TOOL_HOME'];
      final candidates = <String>[];
      if (configured != null && configured.isNotEmpty) {
        candidates.add(configured.endsWith('.app') ? join(configured, 'Contents') : configured);
      } else {
        final base = Platform.isWindows ? join(Platform.environment['LOCALAPPDATA'] ?? home, 'Jobs/HarmonySimulator/tools') : join(home, 'Library/Application Support/JobsHarmonySimulator');
        if (dir(base)) candidates.addAll(Directory(base).listSync().whereType<Directory>().where((d) => d.path.split(Platform.pathSeparator).last.startsWith('clt-')).map((d) => d.path));
        if (!Platform.isWindows && dir('/Applications')) candidates.addAll(Directory('/Applications').listSync().whereType<Directory>().where((d) => d.path.contains('DevEco') && d.path.endsWith('.app')).map((d) => join(d.path, 'Contents')));
      }
      final usable = candidates.where((r) => dir(r) &&
          dir(saved?['DevEcoSdkHome'] as String? ?? join(r, 'sdk')) &&
          dir(saved?['OhosSdkHome'] as String? ?? join(r, 'sdk/default/openharmony'))).toSet().toList();
      if (usable.length != 1) fail('找到 ${usable.length} 套工具；请通过 TOOL_HOME 指定本次使用的 CLT 根目录或 DEVECO_STUDIO_HOME 指定 Studio。');
      toolRoot = usable.single;
      sdkRoot = saved?['DevEcoSdkHome'] as String? ?? join(toolRoot!, 'sdk');
      ohosRoot = saved?['OhosSdkHome'] as String? ?? join(sdkRoot!, 'default/openharmony');
      if (saved != null) environment.addAll({'FLUTTER_ROOT': p.sdk, 'JAVA_HOME': saved['JavaHome'] as String, 'DEVECO_STUDIO_HOME': toolRoot!});
      environment['TOOL_HOME'] = toolRoot!;
      environment['DEVECO_SDK_HOME'] = sdkRoot!;
      environment['OHOS_SDK_HOME'] = ohosRoot!;
      final paths = [if (saved != null) ...[sdkBin, join(p.sdk, 'bin/cache/dart-sdk/bin'), join(environment['JAVA_HOME']!, 'bin'), join(toolRoot!, 'tool/node/bin')], join(toolRoot!, 'node/bin'), join(toolRoot!, 'node'), join(toolRoot!, 'tools/node/bin'), join(toolRoot!, 'tools/node'), join(toolRoot!, 'ohpm/bin'), join(toolRoot!, 'hvigor/bin'), join(toolRoot!, 'tools/ohpm/bin'), join(toolRoot!, 'tools/hvigor/bin'), join(ohosRoot!, 'toolchains')];
      environment['PATH'] = {...paths, ...environment['PATH']!.split(separator)}.join(separator);
    }, repair: 'tools');
  }
  if (saved == null) await checks.check('FVM 工具', () async {
    final fvm = findExecutable(Platform.isWindows ? 'fvm.bat' : 'fvm', [
      if (Platform.isWindows) ...[join(Platform.environment['LOCALAPPDATA'] ?? home, 'Pub/Cache/bin/fvm.bat'), join(home, 'fvm/bin/fvm.exe'), ...?(environment['PATH'] ?? Platform.environment['PATH'])?.split(';').map((d) => join(d, 'fvm.exe'))],
      join(home, '.pub-cache/bin/fvm'), join(home, 'fvm/bin/fvm')], environment);
    if (fvm == null) fail('找不到可用的 FVM。');
    final result = await run(fvm, ['--version'], p.root, environment: environment, seconds: 30);
    if (result.exitCode != 0 || cleanOutput(result).isEmpty) fail(cleanOutput(result));
    stdout.writeln(cleanOutput(result));
  }, repair: 'sdk');
  await checks.check(saved == null ? '基础 Flutter 与 FVM 版本声明' : '所选鸿蒙 Flutter 版本', () async {
    if (p.bindingError != null) fail(p.bindingError!);
    final result = await p.flutterRun(['--version', '--machine'], environment: environment);
    if (result.exitCode != 0) fail(cleanOutput(result));
    final data = jsonDecode('${result.stdout}');
    if (data is! Map || data['frameworkVersion'] is! String || data['dartSdkVersion'] is! String) fail('版本 JSON 不完整。');
    final base = RegExp(r'(\d+\.\d+\.\d+)').firstMatch(p.pin)?.group(1);
    if (base != null && RegExp(r'^(\d+\.\d+\.\d+)').firstMatch(data['frameworkVersion'])?.group(1) != base) fail('FVM 声明 ${p.pin}，实际 ${data['frameworkVersion']}；请修复绑定。');
    expectedDart = (data['dartSdkVersion'] as String).split(' ').first;
    stdout.writeln('Flutter ${data['frameworkVersion']}；Dart ${data['dartSdkVersion']}');
  }, repair: 'sdk');
  if (p.bindingError == null) {
    await checks.check('同源 Dart', () async {
      final result = await run(p.dart, ['--version'], p.root, environment: environment, seconds: 30, liveProgress: true);
      final version = RegExp(r'Dart SDK version:\s*(\S+)').firstMatch(cleanOutput(result))?.group(1);
      if (result.exitCode != 0 || version == null) fail(cleanOutput(result));
      if (saved != null && expectedDart != version) fail('鸿蒙 Flutter 声明 Dart $expectedDart，所选 SDK 中的 Dart 为 $version。');
    }, repair: 'sdk');
    String doctorOutput = '';
    if (saved == null) await checks.check('Flutter 基础环境 doctor', () async {
      final result = await p.flutterRun(['doctor', '-v'], environment: environment);
      doctorOutput = cleanOutput(result);
      final headers = RegExp(r'^\s*\[([^\]]+)\]\s+(Flutter(?:\s|$)[^\r\n]*)', multiLine: true)
          .allMatches(doctorOutput).toList();
      if (headers.isEmpty && !doctorOutput.contains('No issues found') ||
          headers.any((m) => !['✓', '√', '✔'].contains(m[1])) ||
          result.exitCode != 0 && !RegExp(r'^\s*\[[!x✗]\]', multiLine: true).hasMatch(doctorOutput)) {
        fail('基础环境存在问题，请查看上述 Flutter 诊断。');
      }
    }, repair: 'doctor');
    final network = RegExp(r'^\s*\[([!x✗])\]\s+Network resources[^\n]*(?:\n(?!\s*\[)[^\n]*)*',
        multiLine: true, caseSensitive: false).firstMatch(doctorOutput);
    if (network != null) {
      for (final text in RegExp(r'''https?://[^\s"'<>()]+''').allMatches(network[0]!)) {
        final uri = Uri.tryParse(text[0]!);
        if (uri != null && uri.host.isNotEmpty && uri.userInfo.isEmpty && !uri.hasQuery) {
          checks.networkTargets.add(uri);
        }
      }
      await checks.check('Flutter 网络资源', () async => fail(network[0]!.trim()), repair: 'network');
    }
  }
  if (harmony) {
    if (p.bindingError == null) await checks.check(saved == null ? '当前 FVM SDK 的 Harmony 构建能力' : '所选鸿蒙 SDK 的 HAP 构建能力', () async {
      final result = await p.flutterRun(['build', '-h'], environment: environment);
      if (result.exitCode != 0 || !RegExp(r'^\s*hap\s', multiLine: true).hasMatch(cleanOutput(result))) fail(saved == null ? '当前 FVM SDK 未提供 hap 构建命令；需在 FVM 中绑定 Harmony 适配分支。' : '所选鸿蒙 SDK 未提供 hap 构建命令，请重新执行一键配置。');
    }, repair: 'sdk');
    for (final entry in {'Node': ['node', '--version'], 'OHPM': ['ohpm', '--version'], 'Hvigor': ['hvigorw', '--version'], 'HDC': ['hdc', '-v'], 'Java': ['java', '-version']}.entries) {
      await checks.check(entry.key, () async {
        if (toolRoot == null) fail('DevEco 路径未就绪。');
        if (entry.key == 'Java' && saved != null &&
            !file(join(saved['JavaHome'] as String, Platform.isWindows ? 'bin/java.exe' : 'bin/java'))) {
          fail('记录中指定的 JDK 已失效。');
        }
        final name = entry.value.first;
        final suffix = Platform.isWindows ? (['ohpm', 'hvigorw'].contains(name) ? '.bat' : '.exe') : '';
        final javaHome = environment['JAVA_HOME'] ?? Platform.environment['JAVA_HOME'];
        final candidates = <String>[if (saved != null && name == 'hdc' && ohosRoot != null) join(ohosRoot!, 'toolchains/hdc$suffix'), if (saved != null && name == 'hvigorw') join(p.root, 'ohos/hvigorw$suffix'), if (saved != null && name == 'node') join(toolRoot!, 'tool/node/bin/node$suffix'), if (name == 'java' && javaHome != null) join(javaHome, 'bin/java$suffix')];
        for (final d in ['', 'bin', 'node', 'node/bin', 'ohpm/bin', 'hvigor/bin', 'tools/node', 'tools/node/bin', 'tools/ohpm/bin', 'tools/hvigor/bin', 'jbr/bin', 'jbr/Contents/Home/bin', 'sdk/default/openharmony/toolchains']) { candidates.add(join(join(toolRoot!, d), '$name$suffix')); }
        final executable = findExecutable('$name$suffix', candidates, environment);
        if (executable == null) fail('缺少 $name；请准备配套工具。');
        final wrapper = saved != null && name == 'hvigorw';
        final shell = wrapper && !Platform.isWindows;
        final result = await run(shell ? '/bin/sh' : executable, [if (shell) executable, entry.value.last],
            wrapper && dir(join(p.root, 'ohos')) ? join(p.root, 'ohos') : p.root, environment: environment, seconds: 60);
        if (result.exitCode != 0 || cleanOutput(result).isEmpty) fail(cleanOutput(result));
        stdout.writeln(cleanOutput(result));
      }, repair: 'tools');
    }
    await checks.check('Harmony SDK 编译组件', () async {
      if (ohosRoot == null) fail('SDK 未定位。');
      for (final part in ['ets', 'native', 'toolchains']) { if (!dir(join(ohosRoot!, part))) fail('SDK 缺少 $part'); }
    }, repair: 'tools');
    await checks.check('项目 ohos 平台结构', () async {
      for (final name in ['ohos/build-profile.json5', 'ohos/oh-package.json5', 'ohos/AppScope/app.json5']) { if (!file(join(p.root, name))) fail('缺少 $name'); }
      if (!file(join(p.root, 'ohos/hvigorfile.ts')) && !file(join(p.root, 'ohos/hvigorfile.js'))) fail('缺少 ohos/hvigorfile');
    }, repair: 'platform');
    Map<String, String>? resolvedPackages;
    await checks.check('Flutter 插件依赖清单', () async {
      resolvedPackages = projectPackages(p);
    }, repair: 'pub');
    if (resolvedPackages != null) await checks.check('第三方原生插件 Harmony 适配', () async {
      if (saved != null) {
        await checkRecordedHarmonyPlugins(p, environment);
        return;
      }
      final packages = resolvedPackages!;
      final unsupported = <String>[];
      for (final entry in packages.entries) {
        final spec = join(entry.value, 'pubspec.yaml');
        if (!file(spec)) continue;
        final yaml = read(spec);
        if (RegExp(r'^\s+plugin\s*:', multiLine: true).hasMatch(yaml) && !RegExp(r'^\s+ohos\s*:', multiLine: true).hasMatch(yaml)) unsupported.add(entry.key);
      }
      if (unsupported.isNotEmpty) fail('以下原生插件未声明 ohos 支持，请逐项核对替代/联邦实现：\n  - ${unsupported.join('\n  - ')}');
    });
  }
  if (!harmony && platform != 'native') await inspectPlatform(p, platform, checks, environment);
  return checks;
}

Future<void> checkRecordedHarmonyPlugins(Project p, Map<String, String> environment) async {
  if (Platform.isMacOS) {
    final bundled = join(File.fromUri(Platform.script).parent.path, '【MacOS】Flutter运行前体检.zsh/Flutter运行前体检.jxa');
    final script = file(bundled) ? bundled : join(bundled, 'Flutter运行前体检.jxa');
    final result = await run('/usr/bin/osascript', ['-l', 'JavaScript', script, 'ohos', p.root, p.sdk], p.root, environment: environment);
    if (result.exitCode != 0) fail(cleanOutput(result));
    return;
  }
  final helper = join(File.fromUri(Platform.script).parent.path,
      'Actions/run/Scripts/RunPreflight.ps1/PrepareHarmonyRun.ps1/SdkCompatibility.dart');
  final result = await run(join(p.sdk, 'bin/cache/dart-sdk/bin/dart.exe'), [
    '--disable-dart-dev', '--packages=${join(p.sdk, 'packages/flutter_tools/.dart_tool/package_config.json')}',
    helper, p.root, 'plugins', p.sdk,
  ], p.root, environment: environment, seconds: 60);
  if (result.exitCode != 0) fail(cleanOutput(result));
}

String bundledDoctorScript(String name) {
  final root = File.fromUri(Platform.script).parent.path;
  for (final entry in [name, '$name/$name', '【MacOS】$name/【MacOS】$name']) {
    final candidate = join(root, entry);
    if (file(candidate)) return candidate;
  }
  fail('缺少随包脚本：$name');
}

Future<int> callDoctorWorker(Project p, String name, List<String> args, Map<String, String> env) async {
  final path = bundledDoctorScript(name);
  final executable = Platform.isWindows ? _windowsShell() : '/bin/zsh';
  final process = await Process.start(
    executable,
    [if (Platform.isWindows) ...['-NoLogo', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File'], path, ...args],
    workingDirectory: p.root,
    environment: env,
    mode: ProcessStartMode.inheritStdio,
  );
  return process.exitCode;
}

Future<void> repairHarmony(Project p, Set<String> groups, Map<String, String> env) async {
  final scratch = Directory.systemTemp.createTempSync('JobsHarmonyDoctor-');
  final receipt = join(scratch.path, 'environment.json');
  final categories = groups.join(',');
  try {
    final record = p.harmonyReceipt;
    final int status;
    if (Platform.isWindows) {
      status = await callDoctorWorker(p, 'RepairHarmonyDoctor.ps1', [
        '-Project', p.root, '-Categories', categories, '-Receipt', receipt,
        if (record != null) ...['-ToolchainRecord', record],
      ], env);
    } else if (record != null) {
      status = await callDoctorWorker(p, 'SetupFlutterRun.zsh', ['--doctor-repair-recorded-harmony', p.root, record], env);
    } else {
      status = await callDoctorWorker(p, 'RunFlutterProject.zsh', ['--doctor-repair-harmony', p.root, categories, receipt], env);
    }
    if (status == 130) throw const DoctorCancelled();
    if (file(receipt) && !FileSystemEntity.isLinkSync(receipt)) {
      const allowed = {'DEVECO_STUDIO_HOME', 'TOOL_HOME', 'DEVECO_SDK_HOME', 'OHOS_SDK_HOME', 'JAVA_HOME', 'PATH'};
      for (final entry in object(receipt).entries) {
        if (allowed.contains(entry.key) && entry.value is String) env[entry.key] = entry.value;
      }
    }
    if (status != 0) fail('鸿蒙环境补齐退出码 ${terminalExitCode(status, stderr)}。');
  } finally {
    scratch.deleteSync(recursive: true);
  }
}

Future<void> prepareDoctorNetwork(Checks checks, Map<String, String> env) async {
  final inherited = {...Platform.environment, ...env};
  final explicit = inherited.keys.any((key) => const {
    'http_proxy', 'https_proxy', 'all_proxy', 'no_proxy',
  }.contains(key.toLowerCase()));
  // Only reuse the system's static route. PAC, bypass rules and explicit shell policy take precedence.
  String? candidate, exclusions;
  if (!explicit && Platform.isMacOS && checks.networkTargets.isNotEmpty) {
    final result = await Process.run('/usr/sbin/scutil', ['--proxy']);
    final settings = '${result.stdout}';
    String? field(String name) =>
        RegExp('^\\s*$name\\s*:\\s*(\\S+)\\s*\$', multiLine: true).firstMatch(settings)?[1];
    final host = field('HTTPSProxy'), port = int.tryParse(field('HTTPSPort') ?? '');
    final exceptions = RegExp(r'ExceptionsList\s*:\s*<array>\s*\{([^}]*)\}').firstMatch(settings);
    final bypass = RegExp(r'^\s*\d+\s*:\s*(\S+)', multiLine: true)
        .allMatches(exceptions?[1] ?? '').map((match) => match[1]!).toList();
    if (result.exitCode == 0 && field('HTTPSEnable') == '1' && host != null &&
        RegExp(r'^[a-zA-Z0-9.-]+$').hasMatch(host) && port != null && port > 0 && port <= 65535 &&
        field('ProxyAutoConfigEnable') != '1' && field('ProxyAutoDiscoveryEnable') != '1' &&
        bypass.every((rule) => !rule.contains('/') && !rule.contains('?') &&
            (!rule.contains('*') || rule.startsWith('*.') && rule.indexOf('*', 1) == -1))) {
      candidate = 'http://$host:$port';
      if (bypass.isNotEmpty) exclusions = bypass.map((r) => r.replaceFirst(RegExp(r'^\*\.'), '.')).join(',');
    }
  }
  final targets = checks.networkTargets.where((uri) => uri.scheme == 'https').toSet();
  final curl = Platform.isWindows ? 'curl.exe' : '/usr/bin/curl';
  final trial = {...env, if (candidate != null) 'https_proxy': candidate, if (exclusions != null) 'no_proxy': exclusions};
  var reachable = targets.isNotEmpty;
  for (final uri in targets) {
    final result = await Process.run(curl, [
      '--disable', '--silent', '--show-error', '--head', '--output', Platform.isWindows ? 'NUL' : '/dev/null',
      '--connect-timeout', '5', '--max-time', '12', '--write-out', '%{http_code}', uri.toString(),
    ], environment: trial);
    stdout.writeln('${uri.host}：HTTP ${result.stdout}，连接检测退出码 ${terminalExitCode(result.exitCode, stdout)}。');
    if (result.exitCode != 0) reachable = false;
  }
  if (reachable && candidate != null) {
    env['https_proxy'] = candidate;
    if (exclusions != null) env['no_proxy'] = exclusions;
    stdout.writeln('已为本次复检采用系统 HTTPS 代理 $candidate。');
  }
  if (!reachable) stdout.writeln('将用现有网络重新运行 Flutter doctor，保留仍不可达的地址。');
}

Future<void> repairProjectSdk(Project p, Map<String, String> env) async {
  if (Platform.isLinux) {
    final pubCache = Platform.environment['PUB_CACHE'] ?? join(home, '.pub-cache');
    final bin = join(pubCache, 'bin');
    env['PATH'] = '$bin:${env['PATH'] ?? Platform.environment['PATH'] ?? ''}';
    var fvm = findExecutable('fvm', [], env);
    if (fvm == null) {
      final dart = join(File(Platform.resolvedExecutable).parent.path, 'dart');
      await _doctorInstall(p, dart, ['pub', 'global', 'activate', 'fvm'], env);
      fvm = findExecutable('fvm', [], env);
    }
    if (fvm == null) fail('安装后仍无法定位 FVM。');
    if (p.pin.isEmpty && (file(join(p.root, '.fvmrc')) || file(join(p.root, '.fvm/fvm_config.json')))) {
      fail('现有 FVM 声明无法解析，请检查其内容。');
    }
    final version = p.pin.isEmpty ? 'stable' : p.pin;
    if (version.startsWith('-')) fail('FVM 版本声明无效。');
    await _doctorInstall(p, fvm, ['install', version], env);
    await _doctorInstall(p, fvm, ['use', version, '--skip-pub-get'], env);
    return;
  }
  final status = Platform.isWindows
      ? await callDoctorWorker(p, 'Invoke.ps1', ['-Action', 'sdk-manage', '-Target', p.root], env)
      : await callDoctorWorker(p, 'ManageFlutterVersion.zsh', ['--project', p.root], env);
  if (status == 130) throw const DoctorCancelled();
  if (status != 0) fail('SDK 管理器退出码 ${terminalExitCode(status, stderr)}。');
}

class DoctorCancelled implements Exception {
  const DoctorCancelled();
}

Future<void> diagnose(Project p, String platform) async {
  final requiredHost = {'ios': 'macos', 'macos': 'macos', 'windows': 'windows', 'linux': 'linux'}[platform];
  final foreignHost = requiredHost != null && requiredHost != Platform.operatingSystem;
  // 跨平台的非交互检查仍只读工程目录。缺 Dart 时外层已获确认。
  if (Platform.environment['JOBS_FLUTTER_DOCTOR_CONFIRMED'] != '1' &&
      (!foreignHost || stdin.hasTerminal)) {
    if (!stdin.hasTerminal) fail('请在交互终端执行；预览可用 --dry-run。');
    final scope = foreignHost
        ? '仅检查平台工程，构建环境需在 $requiredHost 上验证。'
        : '检查项目 SDK 和构建环境，修复前另行确认。';
    final intro = '${doctorPlatforms[platform]} 环境体检 · ${p.root}\n$scope';
    stdout.writeln(terminalColor ? '\x1b[1;32m$intro\x1b[0m' : intro);
    while (true) {
      stdout.writeln(inputChoicePrompt('按回车继续，Ctrl+C 取消。'));
      final answer = stdin.readLineSync();
      if (answer == null) {
        exitCode = 130;
        return;
      }
      if (answer.isEmpty) break;
    }
  }
  if (foreignHost) {
    stdout.writeln('项目：${p.root}');
    final local = Checks();
    await local.check('${doctorPlatforms[platform]} 平台工程', () async => _checkProjectPlatform(p, platform));
    stdout.writeln('${doctorPlatforms[platform]} 构建环境需要 $requiredHost 宿主；当前为 ${Platform.operatingSystem}。此项未验证。');
    exitCode = 2;
    return;
  }
  final env = <String, String>{};
  final attempted = <String>{};
  while (true) {
    final checks = await inspectEnvironment(p, platform, env);
    if (checks.failures.isEmpty) {
      final title = platform == 'harmony' ? '基础 Flutter 与 Harmony 所有检查均通过' : '${doctorPlatforms[platform]} 环境体检通过';
      printSuccess('✔ $title。');
      return;
    }
    stdout.writeln('体检结束，${checks.failures.length} 项未通过。');
    final planned = checks.repairs.keys.where((id) => !attempted.contains(id)).toSet();
    final actionable = checks.repairs.values.expand((titles) => titles).toSet();
    for (final title in checks.failures.where((title) => !actionable.contains(title))) {
      stdout.writeln('需在项目中处理：$title');
    }
    if (planned.isEmpty) fail('仍未通过：${checks.failures.join('、')}。');
    stdout.writeln('本次可补齐：${planned.expand((key) => checks.repairs[key]!).join('、')}。');
    if (planned.contains('network')) {
      stdout.writeln('将实测失败地址；已有显式代理优先。若系统 HTTP(S) 代理可用，仅在本次体检进程内采用，退出后撤回。');
    }
    if (planned.contains('pub')) stdout.writeln('将执行项目 Flutter pub get，可能更新依赖缓存、项目锁文件及 .dart_tool。');
    if (planned.contains('sdk')) {
      stdout.writeln(p.harmonyReceipt == null
          ? 'SDK 修复可能安装 FVM、下载 SDK 并更新项目 .fvmrc 和 .fvm 链接。'
          : '将修复本项目单独配置的鸿蒙 SDK，并更新对应工具链记录。项目主 FVM 绑定保持原值。');
    }
    if (planned.contains('platform-template')) stdout.writeln('将用项目 Flutter 的默认应用模板生成缺少的 $platform/，新平台采用模板默认的包标识。');
    if (planned.contains('platform')) stdout.writeln('将尝试为当前项目补齐 ohos 平台骨架。');
    stdout.writeln('工具链补齐可能下载并安装所选平台组件。许可证及系统授权按工具本身提示处理。');
    if (!stdin.hasTerminal || !confirm('回车立即补齐并复检；其它输入跳过：')) {
      fail('已跳过补齐，${checks.failures.length} 项未通过。');
    }
    attempted.addAll(planned);
    try {
      final groups = planned.intersection({'tools', 'sdk', 'platform'});
      if (platform == 'harmony' && groups.isNotEmpty) {
        try {
          await repairHarmony(p, groups, env);
        } on DoctorCancelled { rethrow; }
          catch (e) { stderr.writeln('✖ 鸿蒙工具：$e'); }
        planned.removeAll(groups);
      }
      for (final issue in planned) {
        try {
          if (issue == 'sdk') {
            await repairProjectSdk(p, env);
          } else if (issue == 'pub') {
            final current = p.reload();
            final result = await current.flutterRun(['pub', 'get'], environment: env);
            if (result.exitCode != 0) fail('项目依赖清单生成失败。');
          } else if (issue == 'network') {
            await prepareDoctorNetwork(checks, env);
          } else if (issue == 'doctor') {
            stdout.writeln('使用项目 SDK 重新绑定本次进程的 PATH，检查公共缓存并重测 Flutter 报告的网络资源。');
            final current = p.reload();
            final result = await current.flutterRun(['precache', '--universal'], environment: env);
            if (result.exitCode != 0) fail('公共 SDK 缓存准备失败。');
          } else {
            await repairPlatform(p.reload(diagnoseBinding: true), platform, {issue}, env);
          }
        } on DoctorCancelled { rethrow; }
          catch (e) { stderr.writeln('✖ 补齐 ${checks.repairs[issue]!.join('、')}：$e'); }
      }
    } on DoctorCancelled {
      stderr.writeln('已取消补齐。');
      exitCode = 130;
      return;
    }
    stdout.writeln('重新读取项目绑定并复检 ${doctorPlatforms[platform]} 环境。');
    p = p.reload(diagnoseBinding: true);
  }
}

Map<String, String> projectPackages(Project p) {
  final configPath = join(p.root, '.dart_tool/package_config.json');
  final data = object(configPath);
  if (data['configVersion'] != 2 || data['packages'] is! List) fail('请先拉取 Flutter 第三方依赖，生成有效 package_config.json。');
  final result = <String, String>{};
  for (final entry in data['packages'] as List) {
    if (entry is! Map || entry['name'] is! String || entry['rootUri'] is! String) fail('依赖解析记录无效。');
    final uri = File(configPath).uri.resolve(entry['rootUri'] as String);
    if (uri.scheme != 'file' || !dir(uri.toFilePath())) fail('依赖路径不可用：${entry['name']}');
    final name = entry['name'] as String;
    if (result.containsKey(name)) fail('依赖解析记录重复：$name');
    result[name] = Directory.fromUri(uri).resolveSymbolicLinksSync();
  }
  final expectedFlutter = join(p.sdk, 'packages/flutter');
  if (!dir(expectedFlutter) || result['flutter'] != Directory(expectedFlutter).resolveSymbolicLinksSync()) fail('依赖清单没有指向当前 FVM SDK 的 Flutter；请先用此版本重新拉取第三方依赖。');
  return result;
}

class Edit {
  final String path, before, after;
  Edit(this.path, this.before, this.after);
}

String decodeChinese(String value) {
  // Decode only valid UTF-8 percent sequences containing non-ASCII letters, preserving URI delimiters.
  return value.replaceAllMapped(RegExp(r'(?:%[0-9a-fA-F]{2})+'), (m) {
    try {
      final decoded = Uri.decodeComponent(m[0]!);
      if (!decoded.runes.any((c) => c > 127) || RegExp(r'''[\x00-\x20/\\'"#$?]''').hasMatch(decoded)) return m[0]!;
      return decoded;
    } catch (_) { return m[0]!; }
  });
}

// Mask comments and quoted strings while preserving offsets; used to locate real Dart/Gradle statements.
String codeMask(String text) {
  final out = text.split('');
  var i = 0;
  void mask(int a, int b) { for (var j = a; j < b; j++) { if (out[j] != '\n' && out[j] != '\r') out[j] = ' '; } }
  while (i < text.length) {
    if (text.startsWith('//', i)) { final end = text.indexOf('\n', i); final b = end < 0 ? text.length : end; mask(i, b); i = b; }
    else if (text.startsWith('/*', i)) {
      final start = i; var depth = 1; i += 2;
      while (i < text.length && depth > 0) {
        if (text.startsWith('/*', i)) { depth++; i += 2; }
        else if (text.startsWith('*/', i)) { depth--; i += 2; }
        else { i++; }
      }
      mask(start, i);
    }
    else if (text[i] == '"' || text[i] == "'") {
      final start = i, quote = text[i];
      final triple = text.startsWith(quote * 3, i), delimiter = triple ? quote * 3 : quote;
      i += delimiter.length;
      while (i < text.length) { if (text[i] == '\\') { i += 2; continue; } if (text.startsWith(delimiter, i)) { i += delimiter.length; break; } i++; }
      if (i > text.length) i = text.length;
      mask(start, i);
    } else { i++; }
  }
  return out.join();
}

List<Edit> importEdits(Project p) {
  final edits = <Edit>[];
  final excluded = {'.git', '.fvm', '.dart_tool', 'build', '.import_backup', '.jobs_flutter_backups', 'Pods', 'node_modules'};
  void visit(Directory directory) {
    for (final entry in directory.listSync(followLinks: false)) {
      final name = entry.path.split(Platform.pathSeparator).last;
      if (entry is Directory && !excluded.contains(name) && !name.startsWith('.')) visit(entry);
      if (entry is! File || !name.endsWith('.dart')) continue;
      final original = read(entry.path), mask = codeMask(original);
      final replacements = <(int, int, String)>[];
      for (final match in RegExp(r'\b(?:import|export|part)\s+').allMatches(mask)) {
        final start = match.start;
        final statement = original.substring(start);
        final directive = RegExp(r'''^(?:import|export|part)\s+(['"])([^\r\n]*?)\1''').firstMatch(statement);
        if (directive == null) continue;
        final value = directive[2]!, decoded = decodeChinese(value);
        if (value != decoded) { final offset = start + directive[0]!.indexOf(directive[1]!) + 1; replacements.add((offset, offset + value.length, decoded)); }
      }
      var updated = original;
      for (final item in replacements.reversed) updated = updated.replaceRange(item.$1, item.$2, item.$3);
      if (updated != original) edits.add(Edit(entry.path, original, updated));
    }
  }
  visit(Directory(p.root));
  return edits;
}

List<Edit> namespaceEdits(Project p) {
  final edits = <Edit>[];
  for (final entry in projectPackages(p).entries) {
    final pluginSpec = join(entry.value, 'pubspec.yaml');
    if (!file(pluginSpec) || !RegExp(r'^\s+plugin\s*:', multiLine: true).hasMatch(read(pluginSpec))) continue;
    for (final name in ['build.gradle', 'build.gradle.kts']) {
      final path = join(entry.value, 'android/$name');
      if (!file(path) || FileSystemEntity.isLinkSync(path)) continue;
      final original = read(path), mask = codeMask(original);
      if (RegExp(r'\bnamespace\b').hasMatch(mask)) continue;
      final blocks = RegExp(r'^\s*android\s*\{', multiLine: true).allMatches(mask).toList();
      if (blocks.length != 1) { stdout.writeln('跳过无法确定 android 块的插件：${entry.key}'); continue; }
      final manifest = join(entry.value, 'android/src/main/AndroidManifest.xml');
      if (!file(manifest)) continue;
      final xml = read(manifest).replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');
      final package = RegExp(r'''<manifest\b[^>]*\bpackage\s*=\s*['"]([A-Za-z_][A-Za-z0-9_]*(?:\.[A-Za-z_][A-Za-z0-9_]*)+)['"]''').firstMatch(xml)?[1];
      if (package == null) { stdout.writeln('跳过缺少明确 manifest package 的插件：${entry.key}'); continue; }
      final position = blocks.single.end;
      final newline = original.contains('\r\n') ? '\r\n' : '\n';
      final declaration = name.endsWith('.kts') ? 'namespace = "$package"' : "namespace '$package'";
      edits.add(Edit(path, original, original.replaceRange(position, position, '$newline    $declaration$newline')));
    }
  }
  return edits;
}

void applyEdits(Project p, List<Edit> edits, bool preview, String label) {
  stdout.writeln('$label：计划修改 ${edits.length} 个文件。');
  for (final edit in edits) stdout.writeln('  ${edit.path}');
  if (edits.isEmpty || preview) return;
  if (label.contains('namespace')) stdout.writeln('这些插件可能位于多个项目共用的 Pub 缓存；只处理本项目解析到的依赖，备份会保存到当前项目。');
  if (!confirm('输入 REPAIR 确认上述修改；其它输入取消：', word: 'REPAIR')) return;
  for (final edit in edits) { if (read(edit.path) != edit.before || FileSystemEntity.isLinkSync(edit.path)) fail('文件在预览后变化，未开始修复：${edit.path}'); }
  final backupRoot = join(p.root, '.jobs_flutter_backups');
  if (FileSystemEntity.isLinkSync(backupRoot)) fail('备份目录是链接，未修改文件。');
  final backup = Directory(join(backupRoot, '${DateTime.now().microsecondsSinceEpoch}'))..createSync(recursive: true);
  final manifest = <Map<String, String>>[];
  for (var i = 0; i < edits.length; i++) {
    final edit = edits[i], copy = join(backup.path, '$i.original');
    File(edit.path).copySync(copy);
    if (read(copy) != edit.before) fail('备份时文件发生变化，未开始写入：${edit.path}');
    manifest.add({'path': edit.path, 'backup': '$i.original'});
  }
  File(join(backup.path, 'manifest.json')).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(manifest), flush: true);
  stdout.writeln('已完成原始文件备份：${backup.path}');
  for (final edit in edits) {
    if (FileSystemEntity.isLinkSync(edit.path) || read(edit.path) != edit.before) fail('文件被并发修改，停止后续写入；请核对备份：${backup.path}');
    final bytes = File(edit.path).readAsBytesSync();
    final bom = bytes.length >= 3 && bytes[0] == 0xef && bytes[1] == 0xbb && bytes[2] == 0xbf;
    File(edit.path).writeAsBytesSync([if (bom) ...[0xef, 0xbb, 0xbf], ...utf8.encode(edit.after)], flush: true);
  }
  printSuccess('✔ 修复完成。备份与原路径映射：${backup.path}');
}

void validateCacheTargets(List<String> targets) {
  // Inspect all targets before deleting any. A linked ancestor can redirect a safe-looking cache path.
  for (final target in targets) {
    var current = Directory(target).absolute;
    while (current.parent.path != current.path) {
      if (FileSystemEntity.isLinkSync(current.path)) fail('缓存路径包含链接，停止：${current.path}');
      current = current.parent;
    }
  }
}

Future<void> maintenance(Project p) async {
  stdout.writeln('Flutter清理维护工具\n项目：${p.root}\nFVM SDK：${p.sdk}');
  final options = ['刷新依赖（pub get）', '项目清理（clean 后 pub get，保留锁文件）', '升级项目依赖（pub upgrade --major-versions）', '修复 Pub 共享缓存', '清理 Pub 共享下载缓存（保留 FVM 可执行文件）', '清理 Gradle 共享 caches（保留配置与凭据）', '清理当前 FVM SDK 的 bin/cache（影响共用此版本的项目）', if (!Platform.isWindows) '清理本项目 iOS 生成缓存（保留 Podfile.lock / pubspec.lock / ios/Flutter 源文件）'];
  for (var i = 0; i < options.length; i++) stdout.writeln('${i + 1}、${options[i]}');
  if (!stdin.hasTerminal) fail('维护需在交互终端选择；没有执行清理。');
  stdout.write(inputChoicePrompt('输入编号，回车 / q 取消：'));
  final choice = int.tryParse(stdin.readLineSync() ?? '');
  if (choice == null) return;
  if (choice < 1 || choice > options.length) fail('无效编号。');
  if (choice <= 4) {
    if (!confirm('将执行：${options[choice - 1]}。回车继续，其它输入取消：')) return;
    final commands = switch (choice) { 1 => [['pub', 'get']], 2 => [['clean'], ['pub', 'get']], 3 => [['pub', 'upgrade', '--major-versions']], _ => [['pub', 'cache', 'repair']] };
    for (final args in commands) { final result = await p.flutterRun(args, seconds: 1800); if (result.exitCode != 0) fail('维护失败（${terminalExitCode(result.exitCode, stderr)}），已停止。'); }
    return;
  }
  final pubCache = Platform.environment['PUB_CACHE'] ?? (Platform.isWindows ? join(Platform.environment['LOCALAPPDATA'] ?? home, 'Pub/Cache') : join(home, '.pub-cache'));
  final gradle = Platform.environment['GRADLE_USER_HOME'] ?? join(home, '.gradle');
  for (final cacheRoot in [pubCache, gradle]) {
    final absolute = Directory(cacheRoot).absolute.path;
    if (!File(cacheRoot).isAbsolute || absolute == Directory(absolute).parent.path || absolute == home || absolute == p.root) fail('共享缓存根目录过于宽泛或不是绝对路径：$cacheRoot');
  }
  final targets = switch (choice) {
    5 => [join(pubCache, 'hosted'), join(pubCache, 'hosted-hashes'), join(pubCache, 'git')],
    6 => [join(gradle, 'caches')],
    7 => [join(p.sdk, 'bin/cache')],
    _ => ['ios/Pods', 'ios/.symlinks', 'ios/Flutter/ephemeral', 'build/ios'].map((x) => join(p.root, x)).toList()
  };
  validateCacheTargets(targets);
  stdout.writeln('将删除以下可再生成缓存；请先关闭相关构建进程：');
  for (final path in targets) stdout.writeln('  $path');
  if (!confirm('输入 CLEAN 确认；其它输入取消：', word: 'CLEAN')) return;
  validateCacheTargets(targets);
  for (final path in targets) {
    if (FileSystemEntity.isLinkSync(path)) fail('缓存路径是链接，停止：$path');
    if (dir(path)) Directory(path).deleteSync(recursive: true);
  }
  printSuccess('✔ 所选缓存清理完成；后续构建可能重新下载。');
}

Future<void> main(List<String> args) async {
  try {
    if (args.length < 2 || args.length > 3 || (args.length == 3 && args[2] != '--dry-run')) fail('用法：FlutterProjectTools.dart <动作> <项目目录> [--dry-run]');
    final preview = args.contains('--dry-run');
    if (args[0].endsWith('-doctor')) {
      final platform = args[0].substring(0, args[0].length - '-doctor'.length);
      if (!doctorPlatforms.containsKey(platform)) fail('未知体检平台：$platform');
      final receipt = platform == 'harmony' ? Platform.environment['JOBS_HARMONY_TOOLCHAIN_RECORD'] : null;
      final project = Project(args[1], diagnoseBinding: true, harmonyReceipt: receipt);
      if (preview) {
        stdout.writeln('项目：${project.root}；尚未执行体检。');
      } else {
        await diagnose(project, platform);
      }
      return;
    }
    final p = Project(args[1]);
    switch (args[0]) {
      case 'repair-imports': applyEdits(p, importEdits(p), preview, '修复 Flutter 项目中文路径（Dart URI）');
      case 'repair-namespace': applyEdits(p, namespaceEdits(p), preview, '修复 Flutter 插件 namespace');
      case 'maintenance': if (!preview) await maintenance(p); else stdout.writeln('清理仅在交互选择并确认后执行。');
      default: fail('未知动作：${args[0]}');
    }
  } catch (e) { stderr.writeln('✖ $e'); exitCode = 1; }
}
