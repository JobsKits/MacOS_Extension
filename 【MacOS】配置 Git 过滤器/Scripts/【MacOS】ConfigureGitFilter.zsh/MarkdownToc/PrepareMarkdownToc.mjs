// Created by Jobs on 2026年12月21日，星期一.
// configure 只管理所选目录。prepare 和 check 仅供首次建仓，在普通文件暂存前后运行。
import fs from 'node:fs';
import path from 'node:path';
import { createHash } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { checkMarkdown, inspectMarkdown, sameDirectory, smudgeMarkdown, withLineCount } from './MarkdownToc.mjs';

const [mode, target, gitBinary = 'git'] = process.argv.slice(2);
const root = fs.realpathSync.native(target || '.');
const bundle = path.dirname(fileURLToPath(import.meta.url));
const dir = '.jobs-markdown-toc';
const driver = 'jobs-markdown-toc';
const tool = dir + '/MarkdownToc.mjs';
const manifest = dir + '/manifest.json';
const guide = dir + '/README.md';
const metadata = ['.gitattributes', tool, manifest, guide];
const skip = /^(?:node_modules|pods|\.dart_tool|build|deriveddata|vendor|third[-_ ]?party|generated|dist|\.git)$/i;
const env = { ...process.env };
for (const key of ['GIT_DIR','GIT_WORK_TREE','GIT_COMMON_DIR','GIT_INDEX_FILE','GIT_PREFIX']) delete env[key];
if (path.isAbsolute(gitBinary)) env.PATH = path.dirname(gitBinary) + path.delimiter + (env.PATH || '');
const stat = name => fs.lstatSync(path.join(root, name), { throwIfNoEntry: false });
const read = name => fs.readFileSync(path.join(root, name));
const decode = bytes => new TextDecoder('utf-8', { fatal: true, ignoreBOM: true }).decode(bytes);

function run(program, args, input, allowed = [0]) {
  const result = spawnSync(program, args, { cwd: root, env, input, maxBuffer: 64 * 1024 * 1024 });
  if (result.error) throw result.error;
  if (!allowed.includes(result.status)) throw new Error(result.stderr.toString().trim() || '运行失败：' + args[0]);
  return decode(result.stdout);
}
const git = (args, input, allowed) => run(gitBinary, args, input, allowed);

function attributePattern(relative) {
  const pattern = '/' + relative.replace(/[\\*?\[\]]/g, value => '\\' + value);
  let quoted = '"';
  for (const byte of Buffer.from(pattern)) {
    if (byte === 34 || byte === 92) quoted += '\\' + String.fromCharCode(byte);
    else if (byte >= 32 && byte <= 126) quoted += String.fromCharCode(byte);
    else quoted += '\\' + byte.toString(8).padStart(3, '0');
  }
  return quoted + '"';
}

function attributes(source, files) {
  const start = '# jobs-markdown-toc:start';
  const end = '# jobs-markdown-toc:end';
  const eol = source.includes('\r\n') ? '\r\n' : '\n';
  const block = [start, ...files.map(file => attributePattern(file) + ' filter=' + driver), end].join(eol);
  if (!source.includes(start) && !source.includes(end)) {
    return source + (source && !source.endsWith('\n') ? eol : '') + block + eol;
  }
  const matches = source.match(/^# jobs-markdown-toc:start\r?\n[\s\S]*?^# jobs-markdown-toc:end(?=\r?$)/gm);
  if (matches?.length !== 1 || source.split(start).length !== 2 || source.split(end).length !== 2 ||
      matches[0].split(/\r?\n/).slice(1, -1).some(line => line && !line.endsWith(' filter=' + driver))) {
    throw new Error('目录过滤器属性块异常，请先检查 .gitattributes。');
  }
  return source.replace(matches[0], () => block);
}

// 未建仓时不借用父仓。已建仓时由 Git 过滤忽略项，并且永不沿链接进入子工程。
function* walk(directory = '') {
  for (const entry of fs.readdirSync(path.join(root, directory), { withFileTypes: true })) {
    const file = directory + entry.name;
    if (skip.test(entry.name) || (!directory && entry.name.startsWith('.') && entry.name !== '.github')) continue;
    if (entry.isDirectory() && !stat(file + '/.git')) yield* walk(file + '/');
    else if (entry.isFile() && /\.md$/i.test(file)) yield file;
  }
}

function regularDocument(file, existed) {
  if (typeof file !== 'string' || !/\.md$/i.test(file) || /[\\\0\r\n]/.test(file) || path.isAbsolute(file)) {
    throw new Error('清单有非法路径。');
  }
  const parts = file.split('/');
  let name = '';
  for (const part of parts) {
    if (!part || part === '..' || part === '.' || skip.test(part)) return false;
    name += part;
    const info = stat(name);
    if (!info || info.isSymbolicLink() || (!info.isFile() && !info.isDirectory())) return false;
    if (info.isDirectory() && stat(name + '/.git')) return false;
    name += '/';
  }
  return stat(file).isFile() && (existed || !file.startsWith('.') || file.startsWith('.github/'));
}

function inventory(repository, previous) {
  const names = new Set(repository
    ? git(['ls-files', '-z', '--cached', '--others', '--exclude-standard', '--', ':(icase,glob)**/*.md']).split('\0').filter(Boolean)
    : walk());
  const known = new Set([...(previous.files || []), ...(previous.countOnly || [])]);
  const files = [], countOnly = [];
  for (const file of new Set([...names, ...known])) {
    if (file === guide) continue;
    if (!regularDocument(file, known.has(file))) {
      if (known.has(file)) throw new Error('原清单路径缺失、越界或不是普通文档：' + file);
      continue;
    }
    // 旧清单可能来自尚未建仓时的预置。保留已跟踪文档，排除被 Git 忽略的本地文件。
    if (repository && !names.has(file)) continue;
    if (mode === 'prepare' && file.startsWith('.') && !file.startsWith('.github/')) continue;
    const bytes = read(file);
    if (!known.has(file) && !/\[toc\]|jobs-toc:|当前总行数/i.test(bytes.toString())) continue;
    const source = decode(bytes);
    if (inspectMarkdown(source).tocCount) files.push(file);
    else if (source.includes('当前总行数') && withLineCount(source, true) === withLineCount(source) &&
             withLineCount(source).includes('代码围栏行，代码正文计入）')) countOnly.push(file);
    else if (known.has(file)) throw new Error('原清单文档不再含目录或统计栏，请核对：' + file);
  }
  return { version: 1, files: files.sort(), countOnly: countOnly.sort() };
}

function assertFilters(files, effective) {
  const values = git(['check-attr', '-z', '--stdin', 'filter'], files.join('\0') + '\0').split('\0');
  files.forEach((file, i) => {
    const value = values[3 * i + 2];
    if (value !== driver && (effective || value !== 'unspecified')) throw new Error('过滤器属性冲突：' + file);
  });
}

function verifyStaged() {
  if (!stat(manifest)) return;
  const list = JSON.parse(git(['cat-file', 'blob', ':' + manifest]));
  const staged = new Set(git(['ls-files', '-z']).split('\0'));
  for (const file of metadata) if (!staged.has(file)) throw new Error('未暂存过滤器文件：' + file);
  let count = 0;
  for (const file of [...list.files, ...list.countOnly]) {
    if (!staged.has(file)) throw new Error('受控文档未暂存：' + file);
    const raw = git(['cat-file', 'blob', ':' + file]);
    if (list.files.includes(file) ? !checkMarkdown(raw) : smudgeMarkdown(raw) !== raw) {
      throw new Error('暂存区目录或统计未生效：' + file);
    }
    count++;
  }
  console.log('已核对暂存区 ' + count + ' 份 Markdown 文档。');
}

function main() {
  if (!['prepare', 'configure', 'check', 'probe'].includes(mode) || !target || !path.isAbsolute(target) ||
      !fs.lstatSync(target).isDirectory() || root === path.parse(root).root || root.split(path.sep).some(p => /^\.git$/i.test(p))) {
    throw new Error('需要一个真实目标目录。');
  }
  const repository = stat('.git');
  if (repository && (repository.isSymbolicLink() || !sameDirectory(root, git(['rev-parse', '--show-toplevel']).trimEnd()))) {
    throw new Error('无法核实本仓根目录。');
  }
  if (mode === 'probe') {
    // 只读检查，不在普通目录中查询父仓的属性和配置。
    const attrs = stat('.gitattributes');
    const existing = stat(dir) || (attrs && (!attrs.isFile() || read('.gitattributes').includes(driver))) ||
      (repository && git(['config', '--name-only', '--get-regexp', '^filter\\.jobs-markdown-toc\\.'], undefined, [0, 1]).trim());
    console.log(existing ? 'existing' : 'new');
    return;
  }
  if (mode !== 'configure' && (!repository || git(['rev-parse', '--verify', '--quiet', 'HEAD'], undefined, [0, 1]).trim())) {
    throw new Error('仅允许在首次建仓期间暂存过滤器。');
  }
  if (stat(dir) && (!stat(dir).isDirectory() || stat(dir + '/.git'))) throw new Error('工具目录不是普通目录。');
  for (const file of metadata) {
    const info = stat(file);
    if (info && (!info.isFile() || info.nlink !== 1)) throw new Error('不支持链接或非常规文件：' + file);
  }
  if (mode === 'check') return verifyStaged();
  const bundled = fs.readFileSync(path.join(bundle, 'MarkdownToc.mjs'));
  const before = new Map(metadata.map(file => [file, stat(file) ? read(file) : null]));
  if (before.get(tool) && !before.get(tool).equals(bundled)) {
    // 只忽略检出造成的换行差异。确认覆盖不授予未知脚本执行权限。
    const existing = decode(before.get(tool)).replaceAll('\r\n', '\n');
    const digest = createHash('sha256').update(existing).digest('hex');
    const knownVersions = [
      '7afc1243a89f5acc2709574ab90d704884bb2415c90853252d0780c94ae636d8', // SwiftUI 基准版
      '6c06f54d0007b1ae7ca100baf4c4c72472081b112b7cb7b957136a6265b4c535', // JobsSkills 目录与行数模板
    ];
    if (!knownVersions.includes(digest) && existing !== decode(bundled).replaceAll('\r\n', '\n')) {
      throw new Error('无法识别现有转换工具（按 LF 计算的 SHA-256 为 ' + digest + '）。已保留原文件，未执行目标目录脚本。请核对 ' + tool + ' 的来源。');
    }
  }
  const previous = before.get(manifest) ? JSON.parse(decode(before.get(manifest))) : { version: 1, files: [] };
  if (previous.version !== 1 || !Array.isArray(previous.files) || !Array.isArray(previous.countOnly ?? [])) {
    throw new Error('原目录清单格式异常。');
  }
  if (!before.get(manifest) && (before.get(guide) || before.get(tool))) throw new Error('工具目录不完整，请先核对原有文件。');
  const list = inventory(repository, previous);
  if (!list.files.length && !list.countOnly.length && !before.get(manifest)) {
    console.log('没有匹配的 Markdown 目录或前言行数标记，未改动文件。');
    return;
  }
  const help = before.get(guide) || fs.readFileSync(path.join(bundle, 'README.md'));
  if (inspectMarkdown(decode(help)).tocCount) list.files.push(guide);
  const all = [...list.files, ...list.countOnly].sort();
  const original = before.get('.gitattributes') ? decode(before.get('.gitattributes')) : '';
  const updated = attributes(original, all);
  if (repository) {
    assertFilters(all, false);
    const metaAttrs = git(['check-attr', '-z', '--stdin', 'filter'], metadata.join('\0') + '\0').split('\0');
    for (const [index, file] of metadata.entries()) {
      const filter = metaAttrs[index * 3 + 2];
      if (filter !== 'unspecified' && filter !== 'unset' && !(file === guide && filter === driver)) {
        throw new Error('工具文件已指定其他过滤器：' + file);
      }
    }
    if (process.platform === 'win32' && stat('git.exe')) throw new Error('请先移走项目根目录的 git.exe。');
  }
  const replacements = new Map([['.gitattributes', updated], [tool, bundled], [guide, help],
    [manifest, JSON.stringify(list, null, 2) + '\n']]);
  const created = !stat(dir);
  if (created) fs.mkdirSync(path.join(root, dir));
  const changed = [];
  let installed = false;
  try {
    for (const [name, value] of replacements) {
      if (before.get(name)?.equals(Buffer.from(value))) continue;
      fs.writeFileSync(path.join(root, name), value, { flag: before.get(name) ? 'w' : 'wx' });
      changed.push(name);
    }
    if (!repository) {
      console.log('已预置过滤器文件。请在 git init 后、首次 git add 前再次运行「配置 Git 过滤器」。');
      return;
    }
    assertFilters(all, true);
    if (!read(tool).equals(bundled)) throw new Error('转换工具已变化。');
    const script = fs.realpathSync(path.join(root, tool));
    const result = run(process.execPath, [script, 'install']).trim();
    if (!result || git(['config', '--local', '--bool', '--get', 'filter.' + driver + '.required']).trim() !== 'true') {
      throw new Error('本仓过滤器未启用，已停止。');
    }
    installed = true;
    console.log('已启用本仓过滤器。');
    const verified = run(process.execPath, [script, 'verify']).trim();
    if (!verified) throw new Error('无法核实本地文档。');
    console.log(verified);
    // 暂存刚核验的同一份属性和清单，避免首次提交后工作区出现差异。
    if (mode === 'prepare') git(['add', '--', ...metadata]);
    console.log('折叠目录 ' + list.files.length + ' 份，另有 ' + list.countOnly.length + ' 份仅统计有效行数。');
  } catch (error) {
    if (!installed) {
      for (const name of changed.reverse()) {
        if (before.get(name)) fs.writeFileSync(path.join(root, name), before.get(name));
        else fs.unlinkSync(path.join(root, name));
      }
      if (created) fs.rmdirSync(path.join(root, dir));
    }
    throw error;
  }
}

try { main(); }
catch (error) {
  console.error('Git 过滤器：' + error.message);
  process.exitCode = 1;
}
