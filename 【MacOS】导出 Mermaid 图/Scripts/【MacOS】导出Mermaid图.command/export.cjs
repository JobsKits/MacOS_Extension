// Jobs · MacOS / WindowsOS 共用的本地 Mermaid 导出入口
'use strict';

const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const readline = require('node:readline');
const { spawnSync } = require('node:child_process');
const { createHash } = require('node:crypto');
const { setTimeout: delay } = require('node:timers/promises');

const windows = process.platform === 'win32';
const desktop = process.env.JOBS_MERMAID_DESKTOP || path.join(os.homedir(), 'Desktop');
const cache = process.env.JOBS_MERMAID_CACHE || path.join(
    windows ? (process.env.LOCALAPPDATA || path.join(os.homedir(), 'AppData', 'Local'))
        : path.join(os.homedir(), 'Library', 'Caches'), 'JobsMermaidExporter'
);
const exclude = new Set(['.git', 'node_modules', 'pods', '.dart_tool', 'build', 'deriveddata']);
// 输入提示走 stdout，诊断走 stderr。分别判断，避免颜色码进入重定向文件。
const terminal = process.stdin.isTTY && (windows || process.env.TERM) && process.env.TERM !== 'dumb' &&
    !('NO_COLOR' in process.env) && process.env.PLAIN_OUTPUT !== '1' && process.env.JOBS_PLAIN_OUTPUT !== '1' &&
    process.env.IS_SOURCETREE_RUNTIME !== '1' && !Object.keys(process.env).some(key => /^SOURCE_?TREE/i.test(key));
const color = terminal && process.stdout.isTTY;
const styled = (code, value, stream = process.stdout) => terminal && stream.isTTY ? '\x1b[1;' + code + 'm' + value + '\x1b[0m' : value;
const clean = value => String(value).replace(/[\x00-\x1f\x7f-\x9f]/g, ' ');
const cancel = Symbol('取消');

function diagrams(markdown) {
    const lines = markdown.replace(/^\uFEFF/, '').split(/\r\n?|\n/);
    const result = [];
    let heading = '';
    let fence;
    for (let index = 0; index < lines.length; index++) {
        const line = lines[index];
        if (fence) {
            if (fence.end.test(line)) {
                if (fence.mermaid) {
                    result.push({ heading, line: fence.line, code: lines.slice(fence.line, index).join('\n') });
                }
                fence = undefined;
            }
            continue;
        }
        // 普通代码块中的 Mermaid 示例不能当作另一张图。
        const opening = /^ {0,3}([\x60]{3,}|~{3,})[ \t]*(.*)$/.exec(line);
        if (opening && !(opening[1][0] === '\x60' && opening[2].includes('\x60'))) {
            fence = {
                line: index + 1,
                mermaid: /^mermaid(?:\s|$)/i.test(opening[2]),
                end: new RegExp('^ {0,3}' + opening[1][0] + '{' + opening[1].length + ',}[ \\t]*$')
            };
        } else {
            const title = /^ {0,3}#{1,6}[ \t]+(.+)/.exec(line);
            if (title) {
                heading = title[1].replace(/<a\b[^>]*>.*?<\/a>/gi, '').replace(/<[^>]*>/g, '')
                    .replace(/\[([^\]]+)\]\([^)]*\)/g, '$1').replace(/[\x60*]| +#+$/g, '').trim();
            }
        }
    }
    if (fence?.mermaid) result.push({ heading, line: fence.line, error: 'Mermaid 代码块缺少结束标记' });
    return result;
}

function collect(sources) {
    const files = new Map();
    const errors = [];
    let invalidSource = false;
    function report(file, direct, error) {
        if (direct) invalidSource = true;
        const reason = {
            ENOENT: '路径不存在', ENOTDIR: '上级路径不是文件夹',
            EACCES: '没有读取权限', EPERM: '系统拒绝访问'
        }[error.code] || error.message;
        errors.push(file ? file + ' · ' + reason : reason);
    }
    function visit(file, direct) {
        try {
            if (direct) {
                if (!file.trim()) throw Error('来源路径不能为空');
                file = path.resolve(file);
            }
            const stat = fs.lstatSync(file);
            if (stat.isSymbolicLink()) {
                if (direct) throw Error('请选择实际文件或目录');
                return;
            }
            if (stat.isDirectory()) {
                for (const name of fs.readdirSync(file).sort()) {
                    if (!exclude.has(name.toLowerCase())) visit(path.join(file, name), false);
                }
            } else if (stat.isFile() && /\.md$/i.test(file)) {
                const real = fs.realpathSync.native(file);
                if (direct || !files.has(real)) files.set(real, direct);
            } else if (direct) {
                throw Error('仅接受 .md 文件或目录');
            }
        } catch (error) {
            report(file, direct, error);
        }
    }
    for (const source of sources) visit(source, true);
    const charts = [];
    for (const [file, direct] of files) {
        try {
            const blocks = diagrams(fs.readFileSync(file, 'utf8'));
            blocks.forEach((block, i) => {
                const location = file + ':' + block.line;
                if (block.error || !block.code.trim()) {
                    errors.push(location + ' · ' + (block.error || 'Mermaid 内容为空'));
                } else {
                    const name = [path.basename(file).slice(0, -3), block.heading].filter(Boolean)
                        .map(part => Array.from(part.replace(/[<>:"/\\|?*\x00-\x1f\x7f]/g, '_')).slice(0, 28).join(''))
                        .join('-');
                    charts.push({ location, code: block.code, stem: name + '-' + String(i + 1).padStart(2, '0') });
                }
            });
        } catch (error) {
            report(file, direct, error);
        }
    }
    return { files: files.size, charts, errors, invalidSource };
}

// 只识别文件拖放的引号与转义，不执行 shell 展开。
function dropped(text, win = windows) {
    text = text.trim();
    if (!text) return [];
    if (fs.existsSync(text)) return [text];
    const paths = [];
    let value = '';
    let quote = '';
    for (let i = 0; i < text.length; ++i) {
        const c = text[i];
        if (c === quote) {
            quote = '';
        } else if (!quote && (c === '"' || c === "'")) {
            quote = c;
        } else if (!win && c === '\\' && quote !== "'" && i + 1 < text.length) {
            value += text[++i];
        } else if (!quote && /\s/.test(c)) {
            if (value) paths.push(value);
            value = '';
        } else {
            value += c;
        }
    }
    if (quote) throw Error('路径引号未闭合，请重新拖入');
    if (value) paths.push(value);
    return paths.map(item => item.startsWith('~/') ? path.join(os.homedir(), item.slice(2)) : item);
}

function outputFolder(raw, fallback, win = windows) {
    if (!raw) return path.resolve(fallback);
    // 手输的文件夹允许含空格且尚未创建，拖放的路径可能带引号或转义。
    if (fs.existsSync(raw)) return path.resolve(raw);
    const encoded = /^['"]/.test(raw) || (!win && raw.includes('\\'));
    if (encoded || /\s(?:\/|[a-z]:\\)/i.test(raw)) {
        const paths = dropped(raw, win);
        if (paths.length !== 1) throw Error('请只选择一个输出文件夹。');
        return path.resolve(paths[0]);
    }
    return path.resolve(raw.startsWith('~/') ? path.join(os.homedir(), raw.slice(2)) : raw);
}

const choices = {
    format: { svg: 'SVG  · 矢量图', png: 'PNG  · 高清位图', pdf: 'PDF  · 单页文档', all: '全部格式' },
    scale: { 1: '1×', 2: '2×', 3: '3×', 4: '4×' },
    theme: { light: '浅色', dark: '深色', transparent: '透明背景（SVG / PNG）' }
};

function parse(args) {
    const options = { sources: [], format: 'svg', theme: 'light', scale: '3' };
    while (args.length) {
        const arg = args.shift();
        if (arg === '--') {
            options.sources.push(...args);
            break;
        }
        if (arg === '--yes' || arg === '--interactive') {
            options.yes = arg === '--yes';
        } else if (['--format', '--theme', '--scale', '--output'].includes(arg)) {
            const key = arg.slice(2);
            const value = args.shift();
            if (!value || (key !== 'output' && !Object.hasOwn(choices[key], value))) {
                throw Error('请检查参数 ' + arg);
            }
            options[key] = value;
        } else if (arg.startsWith('-')) {
            throw Error('未知参数 ' + arg);
        } else {
            options.sources.push(arg);
        }
    }
    if (options.yes && !options.sources.length) throw Error('批量模式需要指定 .md 文件或目录');
    return options;
}

let input;
async function ask(prompt) {
    const label = styled(31, prompt + ' ');
    if (!process.stdin.isTTY) {
        process.stdout.write(label);
        input ??= readline.createInterface({ input: process.stdin, crlfDelay: Infinity })[Symbol.asyncIterator]();
        const next = await input.next();
        if (next.done) throw cancel;
        return next.value.trim();
    }
    const rl = readline.createInterface({ input: process.stdin, output: process.stdout });
    try {
        return await new Promise((resolve, reject) => {
            rl.once('SIGINT', () => reject(cancel));
            rl.once('close', () => reject(cancel));
            rl.question(label, line => resolve(line.trim()));
        });
    } finally {
        rl.close();
    }
}

function select(key, prompt, current) {
    const entries = Object.entries(choices[key]);
    const result = spawnSync(process.env.JOBS_MERMAID_FZF || 'fzf', [
        '--sync', '--no-multi', '--height=10', '--layout=reverse', '--border', '--no-sort',
        '--prompt=' + prompt + ' › ', '--header=回车选择 · ← 上一步 · Esc 取消',
        ...(color ? [] : ['--color=bw']), '--expect=left', '--bind=load:pos(' + (entries.findIndex(([v]) => v === current) + 1) + ')'
    ], {
        encoding: 'utf8', stdio: ['pipe', 'pipe', 'inherit'],
        env: { ...process.env, FZF_DEFAULT_OPTS: '', FZF_DEFAULT_OPTS_FILE: '' },
        input: entries.map(([, label]) => label).join('\n') + '\n'
    });
    if (result.error) throw result.error;
    if (result.status === 130 || result.status === 1 || result.signal === 'SIGINT') throw cancel;
    if (result.status !== 0) throw Error('无法打开选择菜单，请检查终端和 fzf');
    const [action, selected] = result.stdout.split(/\r?\n/);
    if (action === 'left') return null;
    const match = entries.find(([, label]) => label === selected);
    if (!match) throw cancel;
    return match[0];
}

async function readBatch({ sources, yes }) {
    for (;;) {
        if (!sources.length) {
            const raw = await ask('输入或拖入 .md 文件或目录（可多选，Ctrl+C 停止）');
            try {
                sources = dropped(raw);
            } catch (error) {
                console.error(styled(31, clean(error.message), process.stderr));
                continue;
            }
            if (!sources.length) {
                console.error(styled(31, '来源路径不能为空，请重新输入。', process.stderr));
                continue;
            }
        }
        const batch = collect(sources);
        for (const error of batch.errors) console.error(styled(33, '⚠ ' + clean(error), process.stderr));
        // 手动指定的路径必须全部有效。目录内的个别坏图仍单独报告。
        if (batch.charts.length && (yes || !batch.invalidSource)) return batch;
        const reason = batch.invalidSource ? '来源路径无效'
            : '在 ' + batch.files + ' 个 Markdown 文件中没有找到可导出的 Mermaid 图';
        if (yes) throw Error(reason);
        console.error(styled(31, reason + '，请重新输入。', process.stderr));
        sources = [];
    }
}

async function askOutput(defaultDir) {
    for (;;) {
        const raw = await ask('输入或拖入输出文件夹（回车默认 ' + clean(defaultDir) + '）');
        if (raw === '\x1b') throw cancel;
        try {
            const folder = outputFolder(raw, defaultDir);
            // 允许新目录，确认前只检查最近的已有上级，不创建文件。
            for (let parent = folder; ; parent = path.dirname(parent)) {
                const stat = fs.statSync(parent, { throwIfNoEntry: false });
                if (!stat && parent !== path.dirname(parent)) continue;
                if (!stat?.isDirectory()) throw Error('目标或上级路径不是文件夹');
                fs.accessSync(parent, fs.constants.W_OK | fs.constants.X_OK);
                return folder;
            }
        } catch (error) {
            console.error(styled(31, '输出目录不可用，请重新输入。' + clean(error.message), process.stderr));
        }
    }
}

async function chooseSettings(options, defaultDir) {
    let step = 0;
    while (step < 4) {
        if (step === 0) {
            options.output = await askOutput(defaultDir);
            step++;
            continue;
        }
        const png = ['all', 'png'].includes(options.format);
        if (step === 2 && !png) step++;
        const [key, label] = [null, ['format', '导出格式'], ['scale', 'PNG 倍率'], ['theme', '主题']][step];
        const value = select(key, label, options[key]);
        if (!value) {
            step = step === 3 && !png ? 1 : step - 1;
        } else {
            options[key] = value;
            step++;
        }
    }
}

async function configure(options) {
    const batch = await readBatch(options);
    console.log(styled(34, '已扫描 ' + batch.files + ' 个 Markdown 文件，共 ' + batch.charts.length + ' 张 Mermaid 图。'));
    const defaultDir = options.output || desktop;
    if (options.yes) options.output = path.resolve(defaultDir);
    else await chooseSettings(options, defaultDir);
    for (;;) {
        if (!options.yes) {
            console.log([choices.format[options.format], ...(['png', 'all'].includes(options.format)
                ? [options.scale + '×'] : []), choices.theme[options.theme], clean(options.output)].join('  ·  '));
            if (!/^y(es)?$/i.test(await ask('确认导出？首次运行可能下载本地渲染组件，已有同名文件会保留 [y/N]'))) throw cancel;
        }
        try {
            fs.mkdirSync(options.output, { recursive: true });
            fs.accessSync(options.output, fs.constants.W_OK | fs.constants.X_OK);
            return batch;
        } catch (error) {
            if (options.yes) throw error;
            console.error(styled(31, '无法准备输出目录，请重新输入。' + clean(error.message), process.stderr));
            options.output = await askOutput(defaultDir);
        }
    }
}

// 固定版本与摘要，Mermaid 只取浏览器包，避免下载整套文档与源码。
const packages = {
    mermaid: {
        version: '12.4.1', entry: 'dist/mermaid.min.js',
        hash: 'emFFPYePijlf582lkUxroFFhHkTnsz9HvemlDA4i1TS2G+LX12HVNMoCOnEP2x/Quu8rtcXXKNOnFLWoyI2Uyw=='
    },
    'playwright-core': {
        version: '1.65.1', entry: 'index.js',
        hash: 'hqPpz7blSMPxWVdoeE1yiBSzXsKiVOd2k+kjCvmUywD2GPO2Dd9HfcWnq9NN0GHbNZDFgZ9JfBFr+X5/BLo0qw=='
    }
};
const systemTool = name => windows ? path.join(process.env.SystemRoot, 'System32', name + '.exe') : '/usr/bin/' + name;

// 仅在缓存缺失时判断公网出口。所有备选都必须匹配同一 SHA512。
let mainland;
function mainlandExit() {
    if (mainland !== undefined) return mainland;
    let region = process.env.JOBS_DOWNLOAD_REGION;
    if (!region) {
        const result = spawnSync(systemTool('curl'), [
            '-q', '-fsS', '--proto', '=https', '--connect-timeout', '2', '--max-time', '3',
            '--max-filesize', '4096', 'https://www.cloudflare.com/cdn-cgi/trace'
        ], { encoding: 'utf8', windowsHide: true });
        if (result.signal || result.status === 130) throw cancel;
        const codes = result.status === 0 ? result.stdout.match(/^loc=.*$/gm) : null;
        if (codes?.length === 1 && /^loc=[A-Z]{2}$/.test(codes[0])) region = codes[0].slice(4);
    }
    mainland = region?.toUpperCase() === 'CN';
    return mainland;
}

async function download(urls, mirror, destination, expected) {
    if (mainlandExit()) urls = [mirror, ...urls];
    for (let attempt = 0; ; attempt++) {
        console.error(styled(34, '下载源 · ' + new URL(urls[attempt % urls.length]).hostname, process.stderr));
        const result = spawnSync(systemTool('curl'), [
            '--disable', '--fail', '--silent', '--show-error', '--location', '--proto', '=https',
            '--proto-redir', '=https', '--connect-timeout', '15',
            ...(attempt >= urls.length ? ['--http1.1'] : []),
            '--speed-limit', attempt < urls.length ? '32768' : '1024', '--speed-time', '20',
            '--output', destination, '--write-out', '%{http_code}', urls[attempt % urls.length]
        ], { encoding: 'utf8', windowsHide: true });
        if (!result.status && !result.error && !result.signal) {
            if (createHash('sha512').update(fs.readFileSync(destination)).digest('base64') !== expected) {
                throw Error('下载校验失败，已停止使用该组件');
            }
            return;
        }
        if (result.signal || result.status === 130) throw cancel;
        const transient = [5, 6, 7, 16, 18, 28, 35, 52, 55, 56, 92].includes(result.status)
            || /^(408|429|5\d\d)$/.test(result.stdout);
        if (!transient && !(result.status === 22 && attempt + 1 < urls.length)) {
            throw Error('下载组件失败 · ' + (result.error?.message || result.stderr));
        }
        const seconds = Math.min(30, 2 ** attempt);
        console.error(styled(33, '网络中断，' + seconds + ' 秒后重试，Ctrl+C 停止。', process.stderr));
        await delay(seconds * 1000);
    }
}

async function component(name) {
    const { version, hash, entry } = packages[name];
    const id = name + '-' + version;
    const dir = path.join(cache, id);
    const file = path.join(dir, entry);
    if (fs.existsSync(file)) return file;
    console.log(styled(34, '正在准备 ' + id + ' …'));
    fs.mkdirSync(cache, { recursive: true, mode: 0o700 });
    const staging = fs.mkdtempSync(path.join(cache, '.install-'));
    const root = path.join(staging, 'package');
    try {
        if (name === 'mermaid') {
            fs.mkdirSync(path.dirname(path.join(root, entry)), { recursive: true });
            const target = name + '@' + version + '/' + entry;
            await download(['https://cdn.jsdelivr.net/npm/' + target, 'https://unpkg.com/' + target],
                'https://registry.npmmirror.com/' + name + '/' + version + '/files/' + entry,
                path.join(root, entry), hash);
        } else {
            const archive = path.join(staging, id + '.tgz');
            await download(['https://registry.npmjs.org/' + name + '/-/' + id + '.tgz'],
                'https://registry.npmmirror.com/' + name + '/-/' + id + '.tgz', archive, hash);
            const result = spawnSync(systemTool('tar'), ['-xf', archive, '-C', staging],
                { encoding: 'utf8', windowsHide: true });
            if (result.status !== 0 || !fs.existsSync(path.join(root, entry))) {
                throw Error('无法解包 ' + id + ' · ' + (result.error?.message || result.stderr));
            }
        }
        try {
            fs.renameSync(root, dir);
        } catch (error) {
            if (!fs.existsSync(file)) throw error;
        }
        return file;
    } finally {
        fs.rmSync(staging, { recursive: true, force: true });
    }
}

function browserPath() {
    const candidates = windows
        ? [process.env.ProgramFiles, process.env['ProgramFiles(x86)'], process.env.LOCALAPPDATA]
            .filter(Boolean).flatMap(dir => ['Microsoft/Edge/Application/msedge.exe', 'Google/Chrome/Application/chrome.exe']
                .map(name => path.join(dir, name)))
        : ['/Applications', path.join(os.homedir(), 'Applications')]
            .flatMap(dir => ['Google Chrome', 'Microsoft Edge', 'Chromium']
                .map(name => path.join(dir, name + '.app', 'Contents', 'MacOS', name)));
    return candidates.find(file => fs.existsSync(file));
}

async function engine() {
    const mermaid = await component('mermaid');
    const driver = await component('playwright-core');
    process.env.PLAYWRIGHT_BROWSERS_PATH = path.join(cache, 'browsers');
    const { chromium } = require(driver);
    const executablePath = browserPath();
    if (!executablePath) {
        console.log(styled(34, '正在检查本地 Chromium …'));
        const cli = path.join(path.dirname(driver), 'cli.js');
        const install = spawnSync(process.execPath, [cli, 'install', '--only-shell', 'chromium'], { stdio: 'inherit' });
        if (install.status !== 0) throw Error('准备 Chromium 失败，请检查网络或安装 Chrome / Edge 后重试');
    }
    const browser = await chromium.launch({ executablePath, headless: true, chromiumSandbox: true });
    return { mermaid, browser };
}

// 此函数在无网络的浏览器上下文中运行，Markdown 只作为数据参数传入。
async function draw({ code, theme }) {
    const dark = theme === 'dark';
    const background = dark ? '#15191e' : '#ffffff';
    // Mermaid 默认把超过 5 万字符的图替换为提示图，避免把提示图误报为成功。
    const maxTextSize = 1_000_000;
    if (code.length > maxTextSize) throw Error('单张图超过 100 万字符，请按章节拆分');
    mermaid.initialize({
        maxTextSize, maxEdges: 5000,
        startOnLoad: false, securityLevel: 'strict', theme: dark ? 'dark' : 'default',
        htmlLabels: false, fontFamily: '"PingFang SC", "Microsoft YaHei", sans-serif',
        flowchart: { useMaxWidth: false, htmlLabels: false, diagramPadding: 20 },
        secure: ['securityLevel', 'startOnLoad', 'maxTextSize', 'maxEdges', 'htmlLabels', 'themeCSS']
    });
    const { svg } = await mermaid.render('jobsMermaid', code);
    document.body.innerHTML = svg;
    const el = document.querySelector('svg');
    if (!el || el.querySelector('.error-icon,.error-text')) throw Error('Mermaid 未生成有效图形');
    el.querySelectorAll('script,iframe,object,embed,animate,set').forEach(node => node.remove());
    for (const node of [el, ...el.querySelectorAll('*')]) {
        for (const attr of [...node.attributes]) {
            if (/^on/i.test(attr.name) || (attr.localName === 'href' && !/^(#|data:image\/)/i.test(attr.value))) {
                node.removeAttribute(attr.name);
            }
        }
    }
    await document.fonts.ready;
    const { x, y, width, height } = el.viewBox.baseVal;
    if (!(width > 0 && height > 0 && Number.isFinite(width + height))) throw Error('图形边界无效');
    const w = Math.ceil(width);
    const h = Math.ceil(height);
    el.style.removeProperty('max-width');
    el.style.backgroundColor = 'transparent';
    el.setAttribute('width', w);
    el.setAttribute('height', h);
    if (theme !== 'transparent') {
        const bg = document.createElementNS(el.namespaceURI, 'rect');
        for (const [key, value] of Object.entries({ x, y, width, height, fill: background })) {
            bg.setAttribute(key, value);
        }
        el.prepend(bg);
        document.body.style.backgroundColor = background;
    }
    const xml = new XMLSerializer().serializeToString(el);
    if (new DOMParser().parseFromString(xml, 'image/svg+xml').querySelector('parsererror')) {
        throw Error('SVG 结构校验失败');
    }
    return { w, h, xml };
}

async function outputData(page, diagram, format, options) {
    const { w, h, xml } = diagram;
    if (format === 'svg') return xml;
    if (format === 'png') {
        const scale = Number(options.scale);
        if (w * h * scale ** 2 > 150_000_000 || Math.max(w, h) * scale > 65535) {
            throw Error('超出 PNG 位图安全尺寸，请降低倍率或导出 SVG / PDF');
        }
        const data = await page.locator('svg').first().screenshot({
            omitBackground: options.theme === 'transparent', timeout: 60000
        });
        if (data.readUInt32BE(16) !== w * scale || data.readUInt32BE(20) !== h * scale) {
            throw Error('PNG 尺寸不完整，请降低倍率或导出 SVG');
        }
        return data;
    }
    // 超过 PDF 单页尺寸时等比缩放，保持整图在同一页。
    const fit = Math.min(1, 18000 / Math.max(w, h));
    const width = Math.ceil(w * fit);
    const height = Math.ceil(h * fit);
    await page.addStyleTag({ content:
        '@page {size: ' + width + 'px ' + height + 'px; margin:0}' +
        'body>svg{width:' + width + 'px!important;height:' + height + 'px!important}' });
    return page.pdf({ preferCSSPageSize: true, printBackground: true });
}

function createUnique(folder, stem, extension, create) {
    for (let i = 1; ; i++) {
        const destination = path.join(folder, stem + (i === 1 ? '' : '-' + i) + extension);
        try {
            create(destination);
            return destination;
        } catch (error) {
            if (error.code !== 'EEXIST') throw error;
        }
    }
}

function save(folder, stem, format, data) {
    return createUnique(folder, stem, '.' + format, file => fs.writeFileSync(file, data, { flag: 'wx' }));
}

function exportFiles(output, planned) {
    let folder = planned === 1 ? output : undefined;
    let first;
    let count = 0;
    const show = file => console.log(styled(32, '已导出 ' + clean(file)));
    return {
        write(stem, format, data) {
            // 首份图渲染成功后才创建本批专用目录，不合并先前导出的文件。
            folder ??= createUnique(output, 'Mermaid 导出', '', dir => fs.mkdirSync(dir));
            const file = save(folder, stem, format, data);
            count++;
            if (count === 1) {
                first = file;
                return;
            }
            if (count === 2) show(first);
            show(file);
        },
        finish() {
            if (folder && folder !== output && count < 2) {
                // 部分失败只剩一份时，独占写入上级目录，成功后才移除原件。
                if (count === 1) {
                    const { name, ext } = path.parse(first);
                    const file = createUnique(output, name, ext, target =>
                        fs.copyFileSync(first, target, fs.constants.COPYFILE_EXCL));
                    fs.unlinkSync(first);
                    first = file;
                }
                fs.rmdirSync(folder);
            }
            if (count === 1) show(first);
            if (count > 1) console.log(styled(32, '输出文件夹  ' + clean(folder)));
            return count;
        }
    };
}

async function run(options) {
    const batch = await configure(options);
    const formats = options.format === 'all' ? ['svg', 'png', 'pdf'] : [options.format];
    const { browser, mermaid } = await engine();
    const files = exportFiles(options.output, batch.charts.length * formats.length);
    let success;
    let errors = batch.errors.length;
    try {
        const context = await browser.newContext({
            viewport: { width: 1600, height: 900 }, serviceWorkers: 'block', offline: true,
            deviceScaleFactor: formats.includes('png') ? Number(options.scale) : 1
        });
        await context.route('**/*', route => route.abort());
        for (const chart of batch.charts) {
            const page = await context.newPage();
            const timeout = setTimeout(() => page.close().catch(() => {}), 120000);
            try {
                await page.setContent('<!doctype html><meta charset="utf-8">' +
                    '<style>html,body{margin:0}body>svg{display:block}</style><body></body>');
                await page.addScriptTag({ path: mermaid });
                await page.evaluate(() => {
                    const policy = document.createElement('meta');
                    policy.httpEquiv = 'Content-Security-Policy';
                    policy.content = "default-src 'none'; style-src 'unsafe-inline'; img-src data:; font-src data:";
                    document.head.append(policy);
                });
                const diagram = await page.evaluate(draw, { code: chart.code, theme: options.theme });
                for (const format of formats) {
                    try {
                        const data = await outputData(page, diagram, format, options);
                        files.write(chart.stem, format, data);
                    } catch (error) {
                        console.error(styled(31, clean(chart.location + ' · ' + format + ' · ' + error.message), process.stderr));
                        errors++;
                    }
                }
            } catch (error) {
                const reason = page.isClosed() ? '渲染超时或浏览器意外关闭' : error.message.slice(0, 320);
                console.error(styled(31, clean(chart.location + ' · 渲染失败 · ' + reason), process.stderr));
                errors++;
            } finally {
                clearTimeout(timeout);
                await page.close().catch(() => {});
            }
        }
        await context.close();
    } finally {
        try {
            success = files.finish();
        } finally {
            await browser.close();
        }
    }
    const result = '已导出 ' + success + ' 个文件，' + errors + ' 项异常。';
    if (errors) throw Error(result);
    console.log(styled(32, result));
}

module.exports = { diagrams, dropped, outputFolder, collect, parse, save };
if (require.main === module) {
    Promise.resolve().then(() => run(parse(process.argv.slice(2)))).catch(error => {
        if (error === cancel) {
            console.log(styled(33, '已取消导出。'));
            return;
        }
        console.error(styled(31, '导出失败 · ' + clean(error.message), process.stderr));
        process.exitCode = 1;
    });
}
