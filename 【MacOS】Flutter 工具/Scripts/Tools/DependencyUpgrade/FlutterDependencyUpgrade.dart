// JobsFlutterTools — Flutter project dependency upgrade worker.
import 'dart:convert';
import 'dart:io';

part 'AndroidDependencyUpgrade.dart';

const groups = <String, String>{
  'pub': 'Dart / Flutter Pub',
  'android': 'Android',
  'ios': 'iOS',
  'macos': 'macOS',
  'harmony': 'OpenHarmony',
  'web': 'Web',
  'linux': 'Linux',
  'windows': 'Windows',
  'native': '其他项目依赖',
};

// Only decorate output attached to an interactive terminal.
bool get supportsUpgradeColors {
  final environment = Platform.environment;
  final term = environment['TERM'] ?? '';
  return stdin.hasTerminal &&
      stdout.hasTerminal &&
      !environment.containsKey('NO_COLOR') &&
      environment['PLAIN_OUTPUT'] != '1' &&
      environment['IS_SOURCETREE_RUNTIME'] != '1' &&
      term.toLowerCase() != 'dumb' &&
      (Platform.isWindows || term.isNotEmpty) &&
      stdout.supportsAnsiEscapes;
}

class UpgradeStep {
  UpgradeStep(
    this.group,
    this.title,
    this.directory,
    this.perform, {
    this.skip,
  });

  final String group;
  final String title;
  final String directory;
  final Future<void> Function() perform;
  final String? skip;
}

String path(String base, String other) => base.endsWith(Platform.pathSeparator)
    ? '$base$other'
    : '$base${Platform.pathSeparator}$other';

String leaf(String location) => location.split(Platform.pathSeparator).last;

String pathIdentity(String location) =>
    Platform.isWindows ? location.toLowerCase() : location;

bool plainFile(String location) =>
    FileSystemEntity.typeSync(location, followLinks: false) ==
    FileSystemEntityType.file;

bool plainDirectory(String location) =>
    FileSystemEntity.typeSync(location, followLinks: false) ==
    FileSystemEntityType.directory;

String? findTool(String name) {
  final searchPath = Platform.environment['PATH'] ?? '';
  final suffixes = Platform.isWindows ? ['.exe', '.cmd', '.bat'] : [''];
  for (final entry in searchPath.split(Platform.isWindows ? ';' : ':')) {
    final directory = entry.replaceAll('"', '');
    if (directory.isEmpty || Directory(directory).absolute.path != directory) {
      continue;
    }
    for (final suffix in suffixes) {
      final executable = path(directory, '$name$suffix');
      if (File(executable).existsSync()) return executable;
    }
  }
  return null;
}

Future<void> runTool(
  String executable,
  List<String> arguments,
  String directory, {
  Map<String, String>? environment,
}) async {
  final env = {...?environment};
  final lower = executable.toLowerCase();
  var command = executable;
  var argv = arguments;
  if (Platform.isWindows &&
      (lower.endsWith('.cmd') || lower.endsWith('.bat'))) {
    // CMD expands these values after interpreting its command syntax.
    const quote = '!JOBS_UPGRADE_QUOTE!';
    env['JOBS_UPGRADE_QUOTE'] = '"';
    env['JOBS_UPGRADE_EXE'] = executable;
    final tokens = ['$quote!JOBS_UPGRADE_EXE!$quote'];
    for (var index = 0; index < arguments.length; index++) {
      final key = 'JOBS_UPGRADE_ARG_$index';
      if (arguments[index].contains(RegExp(r'["\r\n\x00]'))) {
        throw FormatException('Windows 批处理参数包含无法安全传递的字符');
      }
      env[key] = arguments[index];
      tokens.add('$quote!$key!$quote');
    }
    argv = ['/d', '/s', '/v:on', '/c', tokens.join(' ')];
    command = path(
      Platform.environment['SystemRoot'] ?? r'C:\Windows',
      r'System32\cmd.exe',
    );
  }
  stdout.writeln('  > ${leaf(executable)} ${arguments.join(' ')}');
  await stdout.flush();
  final process = await Process.start(
    command,
    argv,
    workingDirectory: directory,
    environment: env,
    mode: ProcessStartMode.inheritStdio,
  );
  final result = await process.exitCode;
  if (result != 0) {
    throw ProcessException(executable, arguments, '命令执行失败', result);
  }
}

void skipStep(
  List<UpgradeStep> steps,
  String group,
  String title,
  String directory,
  String reason,
) {
  steps.add(UpgradeStep(group, title, directory, () async {}, skip: reason));
}

void addTool(
  List<UpgradeStep> steps,
  String group,
  String title,
  String directory,
  String tool,
  List<String> args, {
  String? executable,
}) {
  steps.add(
    UpgradeStep(group, title, directory, () async {
      final resolved = executable ?? findTool(tool);
      if (resolved == null) throw StateError('找不到 $tool，请检查当前终端环境');
      await runTool(resolved, args, directory);
    }),
  );
}

void planHarmony(String root, List<UpgradeStep> steps) {
  final directory = path(root, 'ohos');
  if (!plainDirectory(directory) ||
      !plainFile(path(directory, 'oh-package.json5'))) {
    return;
  }
  final preferred = Platform.environment['JOBS_FLUTTER_UPGRADE_OHPM'];
  addTool(
    steps,
    'harmony',
    'OHPM（oh-package.json5）',
    directory,
    'ohpm',
    ['update', '--all-modules'],
    executable: preferred != null && File(preferred).existsSync()
        ? File(preferred).absolute.path
        : null,
  );
}

void planApple(String root, String group, List<UpgradeStep> steps) {
  final directory = path(root, group);
  if (!plainDirectory(directory)) return;
  if (!Platform.isMacOS) {
    skipStep(steps, group, groups[group]!, directory, '此组需要 macOS 与 Xcode');
    return;
  }
  if (plainFile(path(directory, 'Podfile'))) {
    final gemfile = [directory, root]
        .map((p) => path(p, 'Gemfile'))
        .where(
          (p) =>
              plainFile(p) &&
              RegExp(
                r'''^\s*gem\s*[( ]*['"]cocoapods['"]''',
                multiLine: true,
              ).hasMatch(File(p).readAsStringSync()),
        )
        .firstOrNull;
    final bundled = gemfile != null;
    steps.add(
      UpgradeStep(group, 'CocoaPods（Podfile）', directory, () async {
        final tool = bundled ? 'bundle' : 'pod';
        final executable = findTool(tool);
        if (executable == null) throw StateError('找不到 $tool');
        await runTool(
          executable,
          bundled ? ['exec', 'pod', 'update'] : ['update'],
          directory,
          environment: bundled ? {'BUNDLE_GEMFILE': gemfile} : null,
        );
      }),
    );
  }
  if (plainFile(path(directory, 'Package.swift'))) {
    addTool(steps, group, 'SwiftPM（Package.swift）', directory, 'swift', [
      'package',
      'update',
    ]);
  }
  for (final bundle in Directory(directory).listSync(followLinks: false)) {
    if (bundle is! Directory) continue;
    final name = leaf(bundle.path);
    if (!name.endsWith('.xcodeproj')) continue;
    final projectFile = path(bundle.path, 'project.pbxproj');
    if (!plainFile(projectFile)) continue;
    final workspaceName = '${name.substring(0, name.length - 10)}.xcworkspace';
    final workspace = path(directory, workspaceName);
    final workspaceContents = path(workspace, 'contents.xcworkspacedata');
    final useWorkspace =
        plainDirectory(workspace) &&
        plainFile(workspaceContents) &&
        File(workspaceContents).readAsStringSync().contains('group:$name');
    final container = useWorkspace
        ? workspace
        : path(bundle.path, 'project.xcworkspace');
    final lock = File(path(container, 'xcshareddata/swiftpm/Package.resolved'));
    final refs = File(projectFile).readAsStringSync();
    if (!refs.contains('isa = XCRemoteSwiftPackageReference;') &&
        !(plainFile(lock.path) &&
            refs.contains('isa = XCLocalSwiftPackageReference;'))) {
      continue;
    }
    steps.add(
      UpgradeStep(
        group,
        'Xcode Swift Packages（${useWorkspace ? workspaceName : name}）',
        directory,
        () => upgradeXcodePackages(
          lock,
          directory,
          useWorkspace
              ? [
                  '-workspace',
                  workspaceName,
                  '-scheme',
                  workspaceScheme(workspace, bundle.path),
                ]
              : ['-project', name],
          path(root, '.dart_tool'),
        ),
      ),
    );
  }
}

Iterable<String> sharedXcodeSchemes(String container) sync* {
  final directory = path(container, 'xcshareddata/xcschemes');
  if (!plainDirectory(directory)) return;
  const suffix = '.xcscheme';
  for (final entry in Directory(directory).listSync(followLinks: false)) {
    final name = leaf(entry.path);
    if (entry is File && name.endsWith(suffix) && name.length > suffix.length) {
      yield name.substring(0, name.length - suffix.length);
    }
  }
}

String workspaceScheme(String workspace, String project) {
  final projectFile = leaf(project);
  final projectName = projectFile.substring(
    0,
    projectFile.length - '.xcodeproj'.length,
  );
  final projectSchemes = sharedXcodeSchemes(project).toSet();
  final schemes = {...projectSchemes, ...sharedXcodeSchemes(workspace)};
  if (schemes.contains(projectName)) return projectName;
  if (projectSchemes.length == 1) return projectSchemes.single;
  if (schemes.length == 1) return schemes.single;
  final options = schemes.toList()..sort();
  final reason = options.isEmpty
      ? '找不到共享 Scheme'
      : '无法确定 Scheme（${options.join('、')}）';
  throw StateError('${leaf(workspace)} $reason；请在 Xcode 中共享与项目对应的 Scheme。');
}

Future<void> upgradeXcodePackages(
  File lock,
  String directory,
  List<String> selection,
  String backupRoot,
) async {
  final xcodebuild = findTool('xcodebuild');
  if (xcodebuild == null) throw StateError('找不到 Xcode 的 xcodebuild');
  final container = lock.parent.parent.parent;
  if (!plainDirectory(container.path) ||
      (lock.parent.parent.existsSync() &&
          !plainDirectory(lock.parent.parent.path)) ||
      (lock.parent.existsSync() && !plainDirectory(lock.parent.path))) {
    throw StateError('Xcode 工作区锁文件目录无效或包含链接');
  }
  final type = FileSystemEntity.typeSync(lock.path, followLinks: false);
  if (type != FileSystemEntityType.notFound &&
      type != FileSystemEntityType.file) {
    throw StateError('Package.resolved 需要是普通文件');
  }
  final scratch = Directory.systemTemp.createTempSync('jobs-flutter-xcode-');
  File? previous;
  try {
    if (type == FileSystemEntityType.file) {
      final backup = Directory(backupRoot).createTempSync('jobs-spm-upgrade-');
      previous = lock.renameSync(path(backup.path, 'Package.resolved'));
      stdout.writeln('  原锁文件备份 ${previous.path}');
    }
    await runTool(xcodebuild, [
      ...selection,
      '-resolvePackageDependencies',
      '-clonedSourcePackagesDirPath',
      scratch.path,
    ], directory);
    if (!plainFile(lock.path)) {
      throw StateError('Xcode 未生成 Package.resolved');
    }
    final pins = jsonDecode(lock.readAsStringSync()) as Map;
    if (pins['pins'] is! List && (pins['object'] as Map?)?['pins'] is! List) {
      throw FormatException('无法验证 Xcode 生成的 Package.resolved');
    }
    previous?.deleteSync();
    previous?.parent.deleteSync();
  } catch (_) {
    if (previous != null && plainFile(previous.path)) {
      if (plainFile(lock.path)) {
        lock.renameSync(path(previous.parent.path, 'failed-Package.resolved'));
      }
      if (FileSystemEntity.typeSync(lock.path, followLinks: false) ==
          FileSystemEntityType.notFound) {
        previous.renameSync(lock.path);
        stdout.writeln('  已恢复原 Package.resolved');
      }
    }
    rethrow;
  } finally {
    scratch.deleteSync(recursive: true);
  }
}

void planJavaScript(String directory, List<UpgradeStep> steps) {
  final manifest = path(directory, 'package.json');
  if (!plainDirectory(directory) || !plainFile(manifest)) return;
  final data = jsonDecode(File(manifest).readAsStringSync());
  if (data is! Map<String, dynamic>) throw FormatException('无效的 $manifest');
  final managerDeclaration = data['packageManager'];
  final lockManagers = {
    'package-lock.json': 'npm',
    'npm-shrinkwrap.json': 'npm',
    'pnpm-lock.yaml': 'pnpm',
    'yarn.lock': 'yarn',
    'bun.lock': 'bun',
    'bun.lockb': 'bun',
  };
  final detected = lockManagers.entries
      .where((entry) => plainFile(path(directory, entry.key)))
      .map((entry) => entry.value)
      .toSet();
  final manager = managerDeclaration is String
      ? managerDeclaration.split('@').first
      : detected.length == 1
      ? detected.single
      : detected.isEmpty
      ? 'npm'
      : null;
  if (manager == null ||
      !lockManagers.containsValue(manager) ||
      detected.any((candidate) => candidate != manager)) {
    skipStep(
      steps,
      'web',
      'JavaScript（package.json）',
      directory,
      'packageManager 与锁文件冲突，或同时存在多种包管理器',
    );
    return;
  }
  var args = <String>['update'];
  if (manager == 'npm' && data['workspaces'] != null) {
    args = ['update', '--workspaces', '--include-workspace-root'];
  }
  if (manager == 'pnpm' && plainFile(path(directory, 'pnpm-workspace.yaml'))) {
    args = ['update', '--recursive'];
  }
  if (manager == 'yarn') {
    final lock = File(path(directory, 'yarn.lock'));
    final classic = managerDeclaration is String
        ? managerDeclaration.startsWith('yarn@1.')
        : plainFile(lock.path) &&
              lock
                  .readAsLinesSync()
                  .take(3)
                  .any((line) => line.contains('yarn lockfile v1'));
    args = classic ? ['upgrade'] : ['up', '-R', '*'];
  }
  addTool(
    steps,
    'web',
    'JavaScript / $manager（package.json）',
    directory,
    manager,
    args,
  );
}

const ignoredNativeDirectories = {
  'build',
  'Pods',
  'DerivedData',
  'node_modules',
  'oh_modules',
  'ephemeral',
  'vendor',
  'target',
  'example',
  'examples',
  'test',
  'tests',
};

Iterable<String> nativeDirectories(String directory) sync* {
  if (!plainDirectory(directory)) return;
  yield directory;
  // A Cargo workspace upgrades its members in one invocation.
  if (plainFile(path(directory, 'Cargo.toml'))) return;
  for (final child in Directory(directory).listSync(followLinks: false)) {
    final name = leaf(child.path);
    if (child is Directory &&
        !name.startsWith('.') &&
        !ignoredNativeDirectories.contains(name) &&
        FileSystemEntity.typeSync(
              path(child.path, '.git'),
              followLinks: false,
            ) ==
            FileSystemEntityType.notFound) {
      yield* nativeDirectories(child.path);
    }
  }
}

Iterable<String> projectPluginRoots(String root) sync* {
  final config = path(root, '.dart_tool/package_config.json');
  final toolDirectory = path(root, '.dart_tool');
  final matches = <String>{};
  if (plainDirectory(toolDirectory) && plainFile(config)) {
    final data = jsonDecode(File(config).readAsStringSync());
    if (data is! Map || data['packages'] is! List) {
      throw FormatException('无效的 package_config.json');
    }
    for (final entry in data['packages'] as List) {
      if (entry is! Map || entry['rootUri'] is! String) continue;
      final uri = Uri.file(config).resolve(entry['rootUri'] as String);
      if (uri.scheme != 'file') continue;
      final candidate = Directory.fromUri(uri);
      if (!candidate.existsSync()) continue;
      final actual = candidate.resolveSymbolicLinksSync();
      final prefix = path(root, '');
      if (!pathIdentity(actual).startsWith(pathIdentity(prefix)) ||
          !plainFile(path(actual, 'pubspec.yaml'))) {
        continue;
      }
      if (actual
          .substring(prefix.length)
          .split(Platform.pathSeparator)
          .any(
            (part) =>
                part.startsWith('.') || ignoredNativeDirectories.contains(part),
          )) {
        continue;
      }
      matches.add(actual);
    }
  }
  // This checkout convention also works before the first Pub resolution.
  final localPackages = path(root, 'JobsByPubs');
  if (plainDirectory(localPackages)) {
    for (final child in Directory(localPackages).listSync(followLinks: false)) {
      if (child is Directory && plainFile(path(child.path, 'pubspec.yaml'))) {
        matches.add(child.path);
      }
    }
  }
  final ordered = matches.toList()..sort();
  for (final candidate in ordered) {
    var cursor = Directory(candidate);
    var nestedGit = false;
    while (cursor.path != root && cursor.path.startsWith(path(root, ''))) {
      if (FileSystemEntity.typeSync(
            path(cursor.path, '.git'),
            followLinks: false,
          ) !=
          FileSystemEntityType.notFound) {
        nestedGit = true;
        break;
      }
      cursor = cursor.parent;
    }
    if (!nestedGit) yield candidate;
  }
}

void planNative(String root, List<UpgradeStep> steps, List<String> selected) {
  for (final group in selected.where((group) => group != 'pub')) {
    if ((group == 'ios' || group == 'macos') && !Platform.isMacOS) continue;
    final directory = group == 'native'
        ? root
        : path(root, group == 'harmony' ? 'ohos' : group);
    if (!plainDirectory(directory)) continue;
    if (plainFile(path(directory, 'Gemfile'))) {
      addTool(steps, group, 'Bundler（Gemfile）', directory, 'bundle', [
        'update',
        '--all',
      ]);
    }
    final scopes = group == 'native'
        ? [root, ...projectPluginRoots(root).expand(nativeDirectories)]
        : nativeDirectories(directory);
    for (final scope in scopes.toSet()) {
      if (plainFile(path(scope, 'Cargo.toml'))) {
        addTool(steps, group, 'Rust Cargo（Cargo.toml）', scope, 'cargo', [
          'update',
        ]);
      }
      if (plainFile(path(scope, 'vcpkg.json'))) {
        final home = Platform.environment['VCPKG_ROOT'];
        final local = home == null
            ? null
            : path(home, Platform.isWindows ? 'vcpkg.exe' : 'vcpkg');
        addTool(
          steps,
          group,
          'vcpkg（vcpkg.json）',
          scope,
          'vcpkg',
          ['x-update-baseline'],
          executable: local != null && File(local).existsSync()
              ? File(local).absolute.path
              : null,
        );
      }
      if (plainFile(path(scope, 'conanfile.txt')) ||
          plainFile(path(scope, 'conanfile.py'))) {
        addTool(steps, group, 'Conan 2', scope, 'conan', [
          'lock',
          'create',
          '.',
          '--update',
          '--lockfile=',
        ]);
      }
      final cmake = path(scope, 'CMakeLists.txt');
      if (plainFile(cmake) &&
          RegExp(
            r'\b(?:FetchContent_Declare|ExternalProject_Add)\s*\(',
            caseSensitive: false,
          ).hasMatch(File(cmake).readAsStringSync())) {
        skipStep(
          steps,
          group,
          'CMake 外部源码依赖',
          scope,
          'FetchContent / ExternalProject 的版本由项目声明维护',
        );
      }
    }
  }
}

void planGroup(
  List<UpgradeStep> steps,
  String group,
  String directory,
  void Function() discover,
) {
  try {
    discover();
  } catch (error) {
    steps.add(UpgradeStep(group, '依赖清单预检', directory, () async => throw error));
  }
}

Future<int> upgrade(List<String> args) async {
  if (args.length != 3 || (args[1] != 'all' && !groups.containsKey(args[1]))) {
    stderr.writeln('用法: FlutterDependencyUpgrade.dart <工程> <依赖组> <Flutter 路径>');
    return 64;
  }
  final root = Directory(args[0]).resolveSymbolicLinksSync();
  final manifest = File(path(root, 'pubspec.yaml'));
  if (!plainFile(manifest.path) ||
      !RegExp(r'\bsdk\s*:\s*["\x27]?flutter\b')
          .hasMatch(manifest.readAsStringSync())) {
    throw StateError('所选目录缺少声明 Flutter SDK 的 pubspec.yaml');
  }
  final selection = args[1];
  final flutter = File(args[2]).absolute.path;
  final selected = selection == 'all' ? groups.keys.toList() : [selection];
  final planned = <UpgradeStep>[];
  if (selected.contains('pub')) {
    final overrides = File(path(root, 'pubspec_overrides.yaml'));
    final workspaceMember = RegExp(
      r'^resolution\s*:\s*["\x27]?workspace\b',
      multiLine: true,
    );
    if (workspaceMember.hasMatch(manifest.readAsStringSync()) ||
        (plainFile(overrides.path) &&
            workspaceMember.hasMatch(overrides.readAsStringSync()))) {
      skipStep(
        planned,
        'pub',
        'Pub（workspace）',
        root,
        '请从 Pub workspace 根目录启动，以核对共用的清单和锁文件',
      );
    } else {
      addTool(
        planned,
        'pub',
        'Pub（pubspec.yaml / pubspec.lock）',
        root,
        'flutter',
        ['pub', 'upgrade'],
        executable: flutter,
      );
    }
  }
  if (selected.contains('android')) {
    planGroup(planned, 'android', root, () => planAndroid(root, planned));
  }
  for (final platform in ['ios', 'macos']) {
    if (selected.contains(platform)) {
      planGroup(
        planned,
        platform,
        root,
        () => planApple(root, platform, planned),
      );
    }
  }
  if (selected.contains('harmony')) planHarmony(root, planned);
  if (selected.contains('web')) {
    for (final directory in [root, path(root, 'web')]) {
      planGroup(
        planned,
        'web',
        directory,
        () => planJavaScript(directory, planned),
      );
    }
  }
  for (final group in selected.where((group) => group != 'pub')) {
    planGroup(planned, group, root, () => planNative(root, planned, [group]));
  }
  final steps = [
    for (final group in selected)
      ...planned.where((step) => step.group == group),
  ];
  final useColors = supportsUpgradeColors;
  String styled(String message, int color) =>
      useColors ? '\x1b[1;${color}m$message\x1b[0m' : message;

  stdout.writeln('Flutter 项目依赖升级\n工程 $root');
  stdout.writeln('将按下列清单和包管理器规则解析版本，可能写入声明、锁文件和依赖缓存。');
  for (final step in steps) {
    final status = step.skip == null ? '执行' : '跳过';
    stdout.writeln('  [$status] ${step.title} · ${step.directory}');
    if (step.skip != null) stdout.writeln('    ${step.skip}');
  }
  if (steps.any((step) => step.skip == null)) {
    stdout.write(styled('输入 YES 并回车执行（区分大小写），其它输入取消 > ', 31));
    await stdout.flush();
    if (stdin.readLineSync() != 'YES') {
      stdout.writeln('已取消依赖升级。');
      return 0;
    }
  }

  RandomAccessFile? lease;
  var completed = 0;
  var failed = 0;
  var skipped = 0;
  final signal = ProcessSignal.sigint.watch().listen(
    (_) => _interrupted = true,
  );
  try {
    if (steps.any((step) => step.skip == null)) {
      final cache = Directory(path(root, '.dart_tool'));
      if (FileSystemEntity.typeSync(cache.path, followLinks: false) ==
          FileSystemEntityType.notFound) {
        cache.createSync();
      }
      if (!plainDirectory(cache.path)) throw StateError('.dart_tool 需要是普通目录');
      final lockFile = File(path(cache.path, 'jobs-dependency-upgrade.lock'));
      final lockType = FileSystemEntity.typeSync(
        lockFile.path,
        followLinks: false,
      );
      if (lockType != FileSystemEntityType.notFound &&
          lockType != FileSystemEntityType.file) {
        throw StateError('依赖升级锁需要是普通文件');
      }
      lease = lockFile.openSync(mode: FileMode.append);
      try {
        lease.lockSync(FileLock.exclusive);
      } on FileSystemException {
        throw StateError('无法获取依赖升级锁，检查是否已有升级正在运行');
      }
    }
    for (final group in selected) {
      stdout.writeln(
        '\n==================== ${groups[group]} ====================',
      );
      final groupSteps = steps.where((step) => step.group == group);
      if (groupSteps.isEmpty) {
        stdout.writeln('[跳过] 未找到支持升级的依赖清单。');
        skipped++;
      }
      for (final step in groupSteps) {
        if (_interrupted) break;
        stdout.writeln('\n----- ${step.title} -----');
        stdout.writeln('目录 ${step.directory}');
        if (step.skip != null) {
          stdout.writeln('[跳过] ${step.skip}');
          skipped++;
          continue;
        }
        try {
          await step.perform();
          stdout.writeln(styled('[完成] ${step.title}', 32));
          completed++;
        } catch (error) {
          stderr.writeln('[失败] ${step.title} · $error');
          failed++;
        }
      }
      if (_interrupted) break;
    }
  } finally {
    try {
      lease?.closeSync();
    } finally {
      await signal.cancel();
    }
  }
  stdout.writeln('\n==================== 升级汇总 ====================');
  final completion = '完成 $completed 组';
  stdout.writeln(
    '${completed > 0 ? styled(completion, 32) : completion}'
    ' · 失败 $failed 组 · 跳过 $skipped 组',
  );
  if (_interrupted) {
    stdout.writeln('本轮已中止，已完成组的结果保留。');
    return 130;
  }
  return failed == 0 ? 0 : 1;
}

var _interrupted = false;

Future<void> main(List<String> args) async {
  try {
    exitCode = await upgrade(args);
  } catch (error) {
    stderr.writeln('[失败] $error');
    exitCode = 1;
  }
}
