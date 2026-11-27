part of 'FlutterDependencyUpgrade.dart';

void planAndroid(String root, List<UpgradeStep> steps) {
  final android = path(root, 'android');
  final wrapper = path(android, Platform.isWindows ? 'gradlew.bat' : 'gradlew');
  final androidType = FileSystemEntity.typeSync(android, followLinks: false);
  final hasAndroid =
      File(path(android, 'settings.gradle')).existsSync() ||
      File(path(android, 'settings.gradle.kts')).existsSync();
  steps.add(
    UpgradeStep(
      'android',
      'Android Gradle · Maven 依赖与 Gradle 锁文件',
      android,
      () => _upgradeAndroid(wrapper, android),
      skip: androidType == FileSystemEntityType.link
          ? 'Android 目录是链接，请选用项目内的 Gradle 工程'
          : !hasAndroid
          ? '未发现 Android Gradle 工程'
          : !File(wrapper).existsSync()
          ? '缺少项目自带的 Gradle Wrapper'
          : null,
    ),
  );
}

const _gradleTask = 'jobsFlutterResolveDependencies';
const _stableMavenVersion = r'[0-9]+(?:\.[0-9]+){1,3}';

// Resolve against the selected Gradle project's own repositories and credentials.
const _gradleUpgradeScript = r'''
import groovy.json.JsonOutput
import groovy.json.JsonSlurper
import org.gradle.api.artifacts.result.UnresolvedDependencyResult

gradle.projectsEvaluated {
    def root = gradle.rootProject
    root.tasks.register('jobsFlutterResolveDependencies') {
        doLast {
            def request = new JsonSlurper().parse(new File(System.getenv('JOBS_GRADLE_UPGRADE_REQUEST')))
            def results = [:]
            request.projects.each { entry ->
                def requestedDirectory = new File(entry.directory).canonicalFile
                def target = root.allprojects.find { it.projectDir.canonicalFile == requestedDirectory }
                if (target == null) {
                    throw new GradleException("Gradle project path unavailable: ${entry.directory}")
                }
                if (request.mode == 'candidates') {
                    entry.modules.each { module ->
                        def query = target.configurations.detachedConfiguration(
                            target.dependencies.create("${module.coordinate}:${module.selector}")
                        )
                        query.transitive = false
                        query.resolutionStrategy.componentSelection.all { selection ->
                            if (!(selection.candidate.version ==~ /[0-9]+(?:\.[0-9]+){1,3}/)) {
                                selection.reject('Require a stable numeric Maven release')
                            }
                        }
                        def result = query.incoming.resolutionResult.root.dependencies.first()
                        if (result instanceof UnresolvedDependencyResult) {
                            throw new GradleException("Unable to resolve ${module.coordinate}", result.failure)
                        }
                        results[module.id] = result.selected.moduleVersion.version
                    }
                } else {
                    def configurations = target.configurations.findAll { configuration ->
                        configuration.canBeResolved && (
                            entry.locks.contains(configuration.name) ||
                            configuration.hierarchy.any { entry.changed.contains(it.name) }
                        )
                    }
                    if (entry.classpathLock) {
                        def classpath = target.buildscript.configurations.findByName('classpath')
                        if (classpath == null || !classpath.canBeResolved) {
                            throw new GradleException("Buildscript lock could not be resolved: ${target.path}")
                        }
                        configurations.add(classpath)
                    }
                    def missing = entry.locks - configurations.collect { it.name }
                    if (!missing.isEmpty()) {
                        throw new GradleException("Locked configurations could not be resolved: ${missing}")
                    }
                    entry.changed.each { name ->
                        if (!configurations.any { configuration ->
                            configuration.hierarchy.any { it.name == name }
                        }) {
                            throw new GradleException("No resolvable configuration consumes ${target.path} ${name}")
                        }
                    }
                    configurations.each { configuration ->
                        def failure = configuration.incoming.resolutionResult.allDependencies.find {
                            it instanceof UnresolvedDependencyResult
                        }
                        if (failure != null) {
                            throw new GradleException("Could not resolve ${target.path} ${configuration.name}", failure.failure)
                        }
                        println("Gradle verified ${target.path} ${configuration.name}")
                    }
                }
            }
            new File(System.getenv('JOBS_GRADLE_UPGRADE_RESULT')).text = JsonOutput.toJson(results)
        }
    }
}
''';

class _AndroidModule {
  _AndroidModule(
    this.directory,
    this.id,
    this.configuration,
    this.coordinate,
    this.current,
    this.start,
  );

  final String directory;
  final String id;
  final String configuration;
  final String coordinate;
  final String current;
  final int start;

  List<BigInt> get versionParts =>
      current.split('.').map(BigInt.parse).toList();

  String get selector {
    final numbers = versionParts;
    final major = numbers.first;
    return major == BigInt.zero ? '0.${numbers[1]}.+' : '$major.+';
  }

  Map<String, String> get query => {
    'id': id,
    'coordinate': coordinate,
    'selector': selector,
  };

  bool canApply(String candidate) {
    if (!RegExp('^$_stableMavenVersion\$').hasMatch(candidate)) return false;
    final newer = candidate.split('.').map(BigInt.parse).toList();
    final current = versionParts;
    if (newer.first != current.first) return false;
    if (current.first == BigInt.zero && newer[1] != current[1]) return false;
    for (var index = 0; index < 4; index++) {
      final left = index < current.length ? current[index] : BigInt.zero;
      final right = index < newer.length ? newer[index] : BigInt.zero;
      if (left != right) return right > left;
    }
    return false;
  }
}

final _gradleToken = RegExp(
  r'''//[^\r\n]*|/\*[\s\S]*?\*/|"{3}[\s\S]*?"{3}|'{3}[\s\S]*?'{3}|\$/[\s\S]*?/\$|"(?:[^"\\]|\\[\s\S])*"|'(?:[^'\\]|\\[\s\S])*'|[{}]|[\w$]+|[^\s]''',
);

final _mavenDeclaration = RegExp(
  r'''^[ \t]*([a-zA-Z][\w]*(?:[Ii]mplementation|[Aa]pi|[Rr]untimeOnly|[Cc]ompileOnly)|implementation|api|runtimeOnly|compileOnly|annotationProcessor|coreLibraryDesugaring|kapt|ksp)[ \t]*(\([ \t]*|[ \t]+)(["'])([A-Za-z0-9_.-]+:[A-Za-z0-9_.-]+):(''' +
      _stableMavenVersion +
      r''')\3[ \t]*(\)?)[ \t]*;?[ \t]*(?://[^\r\n]*)?\r?$''',
  multiLine: true,
);

List<_AndroidModule> _androidModules(
  String directory,
  String manifest,
  String source,
) {
  final declarations = _mavenDeclaration.allMatches(source).iterator;
  var hasDeclaration = declarations.moveNext();
  if (!hasDeclaration) return [];
  final result = <_AndroidModule>[];
  var depth = 0;
  var insideDependencies = false;
  var lastToken = '';
  for (final token in _gradleToken.allMatches(source)) {
    final value = token[0]!;
    if (value.startsWith('//') || value.startsWith('/*')) continue;
    while (hasDeclaration && declarations.current.start < token.end) {
      final declaration = declarations.current;
      if (insideDependencies &&
          depth == 1 &&
          token.start >= declaration.start &&
          token.end <= declaration.end &&
          token[0] == declaration[1] &&
          declaration[2]!.startsWith('(') == declaration[6]!.isNotEmpty) {
        final offset =
            source.indexOf(
              '${declaration[4]}:${declaration[5]}',
              declaration.start,
            ) +
            declaration[4]!.length +
            1;
        result.add(
          _AndroidModule(
            directory,
            '$manifest:$offset',
            declaration[1]!,
            declaration[4]!,
            declaration[5]!,
            offset,
          ),
        );
      }
      hasDeclaration = declarations.moveNext();
    }
    if (value == '{') {
      if (depth == 0 && lastToken == 'dependencies') insideDependencies = true;
      depth++;
    } else if (value == '}') {
      depth--;
      if (depth == 0) insideDependencies = false;
    }
    lastToken = value;
  }
  return result;
}

String? _readGradleFile(String filename) {
  if (FileSystemEntity.typeSync(filename, followLinks: false) !=
      FileSystemEntityType.file)
    return null;
  return File(filename).readAsStringSync();
}

Set<String> _gradleLockConfigurations(String? lock) {
  if (lock == null) return {};
  return {
    for (final line in const LineSplitter().convert(lock))
      if (!line.startsWith('#') && line.contains('='))
        ...line
            .substring(line.indexOf('=') + 1)
            .split(',')
            .where((name) => name.isNotEmpty),
  };
}

Future<Map<String, Object?>> _runGradleUpgrade(
  String wrapper,
  String android,
  Directory scratch,
  String mode,
  List<Map<String, Object?>> projects, {
  bool writeLocks = false,
}) async {
  final request = File(path(scratch.path, 'request.json'));
  final result = File(path(scratch.path, 'result.json'));
  final initScript = path(scratch.path, 'jobs-dependency-upgrade.gradle');
  if (result.existsSync()) result.deleteSync();
  request.writeAsStringSync(jsonEncode({'mode': mode, 'projects': projects}));
  final javaHome = Platform.environment['JOBS_FLUTTER_UPGRADE_JAVA_HOME'];
  await runTool(
    wrapper,
    [
      '--console=plain',
      '--no-configuration-cache',
      '--init-script',
      initScript,
      if (mode == 'candidates' || writeLocks) '--refresh-dependencies',
      if (writeLocks) '--write-locks',
      ':$_gradleTask',
    ],
    android,
    environment: {
      'JOBS_GRADLE_UPGRADE_REQUEST': request.path,
      'JOBS_GRADLE_UPGRADE_RESULT': result.path,
      if (javaHome != null && javaHome.isNotEmpty) 'JAVA_HOME': javaHome,
    },
  );
  if (!result.existsSync()) {
    throw StateError('Gradle 未返回依赖解析结果');
  }
  return (jsonDecode(result.readAsStringSync()) as Map<String, dynamic>)
      .cast<String, Object?>();
}

Future<void> _upgradeAndroid(String wrapper, String android) async {
  final sourceFiles = <String, String>{};
  final modulesByFile = <String, List<_AndroidModule>>{};
  final projects = <Map<String, Object?>>[];
  stdout.writeln('Gradle Wrapper、AGP、Kotlin、版本目录和严格约束由各项目的兼容矩阵管理。');
  for (final location in [android, path(android, 'app')]) {
    if (FileSystemEntity.typeSync(location, followLinks: false) !=
        FileSystemEntityType.directory)
      continue;
    final directory = Directory(location).resolveSymbolicLinksSync();
    final gradle = path(directory, 'build.gradle');
    final kotlin = path(directory, 'build.gradle.kts');
    final existingFiles = [
      gradle,
      kotlin,
    ].where((name) => File(name).existsSync());
    if (existingFiles.length > 1) {
      throw StateError('同一模块存在两种 Gradle 脚本，请明确实际入口：$directory');
    }
    final modules = <_AndroidModule>[];
    for (final manifest in existingFiles) {
      final source = _readGradleFile(manifest);
      if (source == null) continue;
      final declared = _androidModules(directory, manifest, source);
      sourceFiles[manifest] = source;
      modulesByFile[manifest] = declared;
      modules.addAll(declared);
    }
    final lock = _readGradleFile(path(directory, 'gradle.lockfile'));
    final classpathLock = _readGradleFile(
      path(directory, 'buildscript-gradle.lockfile'),
    );
    if (modules.isEmpty && lock == null && classpathLock == null) continue;
    projects.add({
      'directory': directory,
      'modules': modules.map((module) => module.query).toList(),
      'locks': _gradleLockConfigurations(lock).toList(),
      'classpathLock': classpathLock != null,
      'hasLock': lock != null || classpathLock != null,
      'changed': <String>[],
    });
  }

  if (projects.isEmpty) {
    stdout.writeln('未发现根模块或 app 中可安全升级的 Maven 声明或现有标准锁文件。');
    return;
  }
  final javaError = Platform.environment['JOBS_FLUTTER_UPGRADE_JAVA_ERROR'];
  if (javaError != null && javaError.isNotEmpty) throw StateError(javaError);

  final scratch = Directory.systemTemp.createTempSync('jobs-gradle-upgrade-');
  final changes = <String, String>{};
  try {
    File(path(scratch.path, 'jobs-dependency-upgrade.gradle'))
        .writeAsStringSync(_gradleUpgradeScript);
    final candidates = modulesByFile.values.any((modules) => modules.isNotEmpty)
        ? await _runGradleUpgrade(
            wrapper,
            android,
            scratch,
            'candidates',
            projects,
          )
        : <String, Object?>{};
    for (final entry in modulesByFile.entries) {
      var updated = sourceFiles[entry.key]!;
      for (final module in entry.value.reversed) {
        final candidate = candidates[module.id];
        if (candidate is! String) {
          throw StateError('未收到 Maven 解析结果：${module.coordinate}');
        }
        if (!module.canApply(candidate)) {
          stdout.writeln('${module.coordinate} ${module.current}：同版本线无较高稳定发布。');
          continue;
        }
        updated = updated.replaceRange(
          module.start,
          module.start + module.current.length,
          candidate,
        );
        final project = projects.firstWhere(
          (item) => item['directory'] == module.directory,
        );
        (project['changed'] as List<String>).add(module.configuration);
        stdout.writeln('${module.coordinate} ${module.current} → $candidate');
      }
      if (updated != sourceFiles[entry.key]) changes[entry.key] = updated;
    }
    final wrote = <String>[];
    try {
      for (final entry in changes.entries) {
        if (_readGradleFile(entry.key) != sourceFiles[entry.key]) {
          throw StateError('Gradle 脚本已被其他进程修改：${entry.key}');
        }
        _replaceGradleFile(entry.key, entry.value);
        wrote.add(entry.key);
      }
      final writeLocks = projects.any((project) => project['hasLock'] == true);
      if (wrote.isNotEmpty || writeLocks) {
        await _runGradleUpgrade(
          wrapper,
          android,
          scratch,
          'verify',
          projects,
          writeLocks: writeLocks,
        );
      }
    } catch (error, stack) {
      for (final filename in wrote.reversed) {
        try {
          if (_readGradleFile(filename) != changes[filename]) {
            stderr.writeln('Gradle 脚本已再次修改，请人工核对：$filename');
            continue;
          }
          _replaceGradleFile(filename, sourceFiles[filename]!);
          stderr.writeln('已恢复验证失败前的版本声明：$filename');
        } on FileSystemException catch (restoreError) {
          stderr.writeln('恢复 Gradle 声明失败，请人工核对：$restoreError');
        }
      }
      Error.throwWithStackTrace(error, stack);
    }
  } finally {
    scratch.deleteSync(recursive: true);
  }
}

void _replaceGradleFile(String filename, String contents) {
  final file = File(filename);
  final scratch = file.parent.createTempSync('.jobs-gradle-upgrade-');
  final staging = File(path(scratch.path, 'manifest'));
  try {
    file.copySync(staging.path);
    staging.writeAsStringSync(contents, flush: true);
    staging.renameSync(filename);
  } finally {
    scratch.deleteSync(recursive: true);
  }
}
