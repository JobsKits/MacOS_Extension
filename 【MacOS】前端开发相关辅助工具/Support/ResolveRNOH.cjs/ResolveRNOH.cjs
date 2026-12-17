// ResolveRNOH.cjs — Jobs RN 项目配置。仅使用公共版本元数据，安装交给工程包管理器。
'use strict'
const fs = require('node:fs')
const path = require('node:path')
const { createRequire } = require('node:module')
const { spawnSync } = require('node:child_process')
const jsName = '@react-native-oh/react-native-harmony'
const nativeName = '@rnoh/react-native-openharmony'

function pending(message) {
  throw Object.assign(new Error(message), { exitCode: 65 })
}

function read(file) {
  if (!fs.lstatSync(file).isFile()) pending('请核对工程文件 ' + file)
  return fs.readFileSync(file, 'utf8')
}

function ranges(manifest, name, updateDirect = false) {
  return ['dependencies', 'devDependencies', 'peerDependencies', 'optionalDependencies', 'overrides']
    .filter(key => !(updateDirect && key === 'dependencies' && /^\d+\.\d+\.\d+$/.test(manifest[key]?.[name])))
    .map(key => manifest[key]?.[name]).filter(value => value !== undefined)
}

// 仅明确选择跟随稳定版的私有工程允许前移直接依赖，peer、overrides 和本地 HAR 继续生效。
function adapterConstraints(manifest, declarations) {
  const track = manifest.private === true && manifest.jobsRNOH?.versionPolicy === 'highest-compatible-stable'
  return ranges(manifest, jsName, track).concat(
    declarations.flatMap(item => ranges(item.manifest, nativeName, track)))
}

// 旧版 SDK 在括号内标 API。新版如 26.0.0 直接以 API 作为主版本号。
function sdkApi(value) {
  const raw = String(value ?? '').trim()
  const explicit = raw.match(/\((\d+)\)$/)
  if (explicit) return Number(explicit[1])
  if (/^\d+$/.test(raw)) return Number(raw)
  const major = Number(raw.split('.')[0])
  return /^\d+\.\d+\.\d+$/.test(raw) && major >= 20 ? major : 0
}

// 发行方也给 RC 分配三段纯数字版本，不能直接使用 latest 或最大数字。
function highest(semver, npm, ohpm, rn, constraints, sdk) {
  if (!semver.valid(rn) || semver.prerelease(rn)) return
  const line = semver.major(rn) + '.' + semver.minor(rn)
  const tags = npm['dist-tags'] || {}
  const stable = tags[line + '-stable']
  if (!stable || !semver.valid(stable) || !stable.startsWith(line + '.') || semver.prerelease(stable)) return
  const previews = new Set(Object.entries(tags)
    .filter(([key]) => /(?:rc|alpha|beta|canary|next|nightly|preview)/i.test(key))
    .map(([, value]) => value))
  return Object.keys(npm.versions).filter(version => {
    const js = npm.versions[version]
    const native = ohpm.versions[version]
    if (!native || !/^\d+\.\d+\.\d+$/.test(version) || !version.startsWith(line + '.') || !semver.valid(version) ||
        semver.prerelease(version) || semver.gt(version, stable) || previews.has(version) ||
        js.deprecated || native.deprecated) return false
    const peer = js.peerDependencies?.['react-native']
    if (peer && !semver.satisfies(rn, peer)) return false
    if (js.engines?.node && !semver.satisfies(process.versions.node, js.engines.node)) return false
    if (sdk && sdkApi(native.compatibleSdkVersion) > sdk) return false
    return constraints.every(spec => typeof spec === 'string' &&
      (spec === line + '-stable' ? version === stable : semver.satisfies(version, spec)))
  }).sort(semver.rcompare)[0]
}

async function registry(url, name) {
  for (let attempt = 0; ; attempt++) {
    try {
      const response = await fetch(url, { signal: AbortSignal.timeout(15000), redirect: 'error' })
      if (!response.ok) throw new Error('HTTP ' + response.status)
      const metadata = await response.json()
      if (metadata.name !== name || !metadata.versions) throw new Error('包信息无效')
      return metadata
    } catch (error) {
      if (attempt) throw new Error('无法核对 ' + name + ' 的发布版本，' + error.message)
    }
  }
}

function command(cwd, executable, args) {
  // Windows 的 .cmd / .bat 启动器只接收固定包名、选项和经校验的数字版本。
  const cmd = process.platform === 'win32' && !/\.exe$/i.test(executable)
  if (cmd && /["%!\r\n]/.test(executable)) pending('请核对工具路径')
  const result = cmd
    ? spawnSync(process.env.ComSpec || 'cmd.exe', ['/d', '/s', '/c',
        '""' + executable + '" ' + args.join(' ') + '"'], { cwd, stdio: 'inherit', windowsVerbatimArguments: true })
    : spawnSync(executable, args, { cwd, stdio: 'inherit' })
  if (result.error) throw result.error
  if (result.status !== 0) throw Object.assign(new Error(path.basename(executable) + ' 安装失败'),
    { exitCode: result.signal === 'SIGINT' ? 130 : result.status || 1 })
}

function projectTools(root) {
  const manifest = JSON.parse(read(path.join(root, 'package.json')))
  const local = createRequire(path.join(root, 'package.json'))
  const rnPath = local.resolve('react-native/package.json')
  const rn = JSON.parse(read(rnPath)).version
  function dependency(name) {
    for (const from of [local, createRequire(rnPath)]) {
      try { return from(name) } catch (error) {
        if (error.code !== 'MODULE_NOT_FOUND') throw error
      }
    }
    pending('请先补齐工程的 ' + name + ' 依赖，再核验鸿蒙版本。')
  }
  return { manifest, rn, semver: dependency('semver'), local, dependency }
}

function nativeProject(root, tools) {
  const dirs = ['harmony', 'ohos'].map(dir => path.join(root, dir)).filter(dir =>
    fs.lstatSync(dir, { throwIfNoEntry: false })?.isDirectory() && fs.existsSync(path.join(dir, 'oh-package.json5')))
  if (dirs.length !== 1) pending('需要一个有效的 harmony 或 ohos 原生工程，请核对 oh-package.json5。')
  const dir = dirs[0]
  const json5 = tools.dependency('json5')
  const profile = path.join(dir, 'build-profile.json5')
  const build = fs.existsSync(profile) ? json5.parse(read(profile)) : {}
  const modules = new Set([dir])
  for (const mod of build.modules || [{ srcPath: 'entry' }]) {
    if (!mod.srcPath) continue
    const sub = path.resolve(dir, mod.srcPath)
    if (!sub.startsWith(dir + path.sep) || !fs.existsSync(sub)) continue
    if (!fs.realpathSync(sub).startsWith(fs.realpathSync(dir) + path.sep)) pending('鸿蒙模块指向工程外部。')
    modules.add(sub)
  }
  const declarations = []
  for (const folder of modules) {
    const file = path.join(folder, 'oh-package.json5')
    if (!fs.existsSync(file)) continue
    const manifest = json5.parse(read(file))
    const constraints = ranges(manifest, nativeName)
    if (constraints.length) declarations.push({ folder, constraints, manifest })
  }
  if (!declarations.length) pending('原生工程尚未接入 ' + nativeName + '，请先完成 RNOH 原生集成。')
  const apis = (build.app?.products || []).map(product => {
    return sdkApi(product.compileSdkVersion || product.targetSdkVersion || build.app?.compileSdkVersion)
  }).filter(api => api > 0)
  return { dir, declarations, sdk: apis.length ? Math.min(...apis) : null }
}

function install(root, tools, native, version) {
  const manager = ['pnpm', 'yarn', 'bun', 'npm'].find(name =>
    tools.manifest.packageManager?.startsWith(name + '@')) ||
    (fs.existsSync(path.join(root, 'pnpm-lock.yaml')) ? 'pnpm' :
      fs.existsSync(path.join(root, 'yarn.lock')) ? 'yarn' :
      ['bun.lock', 'bun.lockb'].some(file => fs.existsSync(path.join(root, file))) ? 'bun' : 'npm')
  const installed = () => {
    try { return JSON.parse(read(tools.local.resolve(jsName + '/package.json'))).version }
    catch { return null }
  }
  if (installed() !== version) {
    const args = manager === 'npm' ? ['install', '--save-exact'] : ['add', '--exact']
    command(root, manager, [...args, jsName + '@' + version])
    if (installed() !== version) throw new Error('JS 适配包安装后版本不匹配')
  }
  const ohpm = process.env.JOBS_RNOH_OHPM || 'ohpm'
  for (const { folder, constraints } of native.declarations) {
    if (!constraints.every(spec => spec === version)) command(folder, ohpm, ['install', nativeName + '@' + version])
  }
  command(native.dir, ohpm, ['install', '--all'])
  for (const { folder } of native.declarations) {
    const file = [folder, native.dir].map(base => path.join(base, 'oh_modules', nativeName, 'oh-package.json5'))
      .find(file => fs.existsSync(file))
    if (!file || tools.dependency('json5').parse(read(file)).version !== version) {
      throw new Error('OHPM 适配包版本不匹配，请核对原生锁文件和 overrides')
    }
  }
}

async function main(root, mode) {
  const tools = projectTools(root)
  const native = nativeProject(root, tools)
  const constraints = adapterConstraints(tools.manifest, native.declarations)
  const [npm, ohpm] = await Promise.all([
    registry('https://registry.npmjs.org/@react-native-oh%2freact-native-harmony', jsName),
    registry('https://ohpm.openharmony.cn/ohpm/@rnoh/react-native-openharmony', nativeName)
  ])
  for (const spec of ranges(tools.manifest, 'react-native')) {
    if (typeof spec === 'string' && tools.semver.validRange(spec) && !tools.semver.satisfies(tools.rn, spec)) {
      pending('当前安装的 RN 与工程声明不一致，请先按锁文件恢复 JS 依赖。')
    }
  }
  const version = highest(tools.semver, npm, ohpm, tools.rn, constraints, native.sdk)
  if (!version) pending('RN ' + tools.rn + ' 与当前工程约束没有共同兼容的 RNOH 稳定版，保留原有 RN 版本。')
  if (mode && mode !== '--select') {
    if (mode !== version) pending('工程或可用版本已变化，请重新确认鸿蒙配置。')
    install(root, tools, native, version)
  }
  console.log(version)
}

module.exports = { highest, nativeProject, projectTools, adapterConstraints }
if (require.main === module) {
  main(path.resolve(process.argv[2]), process.argv[3]).catch(error => {
    console.error(error.message)
    process.exitCode = error.exitCode || 1
  })
}
