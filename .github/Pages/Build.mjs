// 只导出经 .gitattributes 选定、类型和内容检查通过的索引对象。
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { mkdirSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = fileURLToPath(new URL('../../', import.meta.url))
if (process.platform === 'win32') assert(process.argv[2] && !process.argv[2].startsWith('--'), '请指定新的导出目录')
const gitExe = process.platform === 'win32' ? (await import('./GitHealth.mjs')).ensureWindowsGit() : 'git'
const git = (...args) =>
  execFileSync(gitExe, args, { cwd: root, maxBuffer: 4 * 1024 ** 2, encoding: 'utf8' })
const source = '.官网/'
const publicFiles = ['index.html', 'app.js', 'content.js', 'site.css', 'Scene.runtime.js', 'Vendor/LICENSE']
const entries = git('ls-files', '--stage', '-z', '--', source).split('\0').filter(Boolean)
const inventory = new Map()
for (const line of entries) {
  const match = /^100644 ([a-f0-9]{40,64}) 0\t(.+)$/u.exec(line)
  assert(match, '官网中只接受普通文件')
  inventory.set(match[2], match[1])
}
const attrs = git('check-attr', '--cached', '-z', 'jobs-pages', '--', ...inventory.keys()).split('\0')
const allowed = []
for (let i = 0; i + 2 < attrs.length; i += 3) if (attrs[i + 2] === 'set') allowed.push(attrs[i])
assert.deepEqual(allowed.sort(), publicFiles.map((name) => source + name).sort(), '公开资源清单不一致')

const blobs = new Map()
for (const name of publicFiles) {
  const content = git('cat-file', 'blob', inventory.get(source + name))
  assert(content.trim() && !content.includes('\uFFFD') && !content.includes('\0'), name)
  assert(!content.startsWith('version https://git-lfs.github.com/spec/'), name)
  blobs.set(name, content)
}
const html = blobs.get('index.html')
assert(html.includes('<h1>'))
for (const file of ['site.css', 'content.js', 'app.js', 'Scene.runtime.js'])
  assert(html.includes('"./' + file + '"'), file)
const raw = blobs.get('content.js')
assert(raw.startsWith('window.site = ') && raw.endsWith(';\n'))
const data = JSON.parse(raw.slice('window.site = '.length, -2))
assert.equal(data.source, 'https://github.com/JobsKits/' + data.repo)
assert.equal(Object.keys(data.ui).length, 10)
assert.equal(data.features.length, 3)
assert(html.includes('<title>' + data.repo + ' · '))
for (const lang of Object.keys(data.ui)) {
  const page = data.translations[lang]
  assert(page.title && page.description && page.features.length === 3 && page.steps.length === 3, lang)
}
for (const url of [
  ...data.features,
  ...data.links.map((x) => x.url),
  ...(data.projects || []).flatMap((x) => [x.url, x.git]),
]) {
  assert(/^https:\/\/(github\.com\/JobsKits|jobskits\.github\.io)\//.test(url), url)
}
if (data.repo === 'JobsSoftware.MacOS') {
  assert(new Set(data.software.map((item) => item.zh.url)).size >= 10)
  for (const { zh, en } of data.software) {
    assert(/^https:\/\/github\.com\/[\w.-]+\/[\w.-]+$/.test(zh.url) && zh.url === en.url)
    for (const row of [zh, en]) assert(row.description && row.install.length && row.usage.length, row.name)
  }
}
assert(process.argv[2], '请指定一个新的导出目录')
const output = resolve(process.argv[2])
mkdirSync(output)
for (const [file, content] of blobs) {
  const dest = join(output, file)
  mkdirSync(dirname(dest), { recursive: true })
  writeFileSync(dest, content, { flag: 'wx' })
}
console.log(data.repo, '·', blobs.size, 'public files')
