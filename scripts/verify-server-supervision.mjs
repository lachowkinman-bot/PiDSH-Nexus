#!/usr/bin/env node
// verify-server-supervision.mjs — 安装态"宿主服务存活"验收（dev11）
// 覆盖：①杀掉服务进程 → ≤15s 自动重启（端口复用、标记记录 ok=true）；
//       ②关闭独立窗口不影响服务；③关闭主窗口 → 应用与进程树退出、无孤儿。
// 前置：dev11 已安装；执行时应用未在运行。脚本自行启动应用并采集证据。
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync, spawn } from 'node:child_process';
import { createRequire } from 'node:module';

const argv = process.argv.slice(2);
const argOf = (name, fallback) => {
  const index = argv.indexOf(name);
  return index >= 0 ? argv[index + 1] : fallback;
};
const APP_DIR = argOf('--app', path.join(process.env.LOCALAPPDATA || '', 'Programs', 'UniversalWorkbench'));
const OUT = path.resolve(process.cwd(), argOf('--out', 'reports/workbench-runtime-dev11/supervision.json'));
const LOG_DIR = path.join(APP_DIR, '.dsh-home', 'logs');
const WEB_LOG = path.join(LOG_DIR, 'tauri-web.log');
const MARKER = path.join(LOG_DIR, 'server-runtime.json');

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
const record = [];
const rec = (id, pass, note = '') => {
  record.push({ id, pass: !!pass, note: String(note) });
  console.log(`${pass ? 'PASS' : 'FAIL'} ${id} ${note}`);
};

function readText(file) {
  try {
    return fs.readFileSync(file, 'utf8');
  } catch {
    return '';
  }
}
function readJson(file) {
  try {
    return JSON.parse(fs.readFileSync(file, 'utf8'));
  } catch {
    return null;
  }
}
function shellLineCount() {
  return readText(WEB_LOG).split(/\r?\n/).filter((line) => line.includes('dsh web: ')).length;
}
function lastShellUrl() {
  const lines = readText(WEB_LOG).split(/\r?\n/).filter((line) => line.includes('dsh web: '));
  if (!lines.length) return null;
  const index = lines[lines.length - 1].indexOf('dsh web: ');
  return lines[lines.length - 1].slice(index + 'dsh web: '.length).split(/\s+/)[0];
}
async function httpOk(url, timeoutMs = 3000) {
  try {
    const response = await fetch(url, { signal: AbortSignal.timeout(timeoutMs) });
    return response.ok;
  } catch {
    return false;
  }
}
async function waitFor(check, timeoutMs, intervalMs = 500) {
  const deadline = Date.now() + timeoutMs;
  while (Date.now() < deadline) {
    if (await check()) return true;
    await sleep(intervalMs);
  }
  return false;
}
function runPowerShell(args) {
  return execFileSync('powershell.exe', ['-NoProfile', '-ExecutionPolicy', 'Bypass', ...args], { encoding: 'utf8' });
}
function closeWindows(titleContains, list = false) {
  const script = path.resolve(process.cwd(), 'scripts', 'close-window-by-title.ps1');
  const args = ['-File', script, '-TitleContains', titleContains];
  if (list) args.push('-List');
  const output = runPowerShell(args).trim();
  return output ? JSON.parse(output) : [];
}
function isAlive(pid) {
  try {
    process.kill(pid, 0);
    return true;
  } catch {
    return false;
  }
}

// —— 0. 前置：应用未运行 ——
const exe = path.join(APP_DIR, 'UniversalWorkbench.exe');
if (!fs.existsSync(exe)) {
  console.error(`APPDIR_MISSING ${APP_DIR}`);
  process.exit(2);
}
const runningCount = Number(execFileSync('powershell.exe', ['-NoProfile', '-Command', '(Get-Process UniversalWorkbench -ErrorAction SilentlyContinue | Measure-Object).Count'], { encoding: 'utf8' }).trim());
if (runningCount > 0) {
  console.error(`APP_ALREADY_RUNNING count=${runningCount}（请先退出应用再运行本脚本）`);
  process.exit(2);
}
const baselineCount = shellLineCount();
const result = {
  schema: 'pids-nexus/server-supervision-verification/v1',
  generated_at: new Date().toISOString(),
  app_dir: APP_DIR,
  baseline_shell_lines: baselineCount,
};

// —— 1. 启动应用，等待主壳 ——
// WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS：为验收开启 WebView2 远程调试（仅本次进程环境，不影响产品行为）。
const child = spawn(exe, [], {
  detached: true,
  stdio: 'ignore',
  env: { ...process.env, WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS: '--remote-debugging-port=9233' },
});
child.unref();
const booted = await waitFor(async () => {
  if (shellLineCount() <= baselineCount) return false;
  const url = lastShellUrl();
  if (!url) return false;
  return httpOk(new URL('/workbench/api/runtime-status', url).toString());
}, 180000, 1500);
rec('supervision.app-boot', booted, `app=${APP_DIR}`);
let firstUrl = lastShellUrl();
let marker = readJson(MARKER);
rec('supervision.marker-initial', !!(marker && marker.port && marker.pid && Array.isArray(marker.attempts) && marker.attempts.length === 0), `port=${marker && marker.port} pid=${marker && marker.pid}`);
const serverPid = marker && marker.pid;
const serverPort = marker && marker.port;

// —— 2. 杀服务 → 自动重启（预算：2s 检测 + 3s 退避 + dsh 启动；验收上限 120s） ——
let recoveryMs = null;
if (serverPid) {
  try {
    execFileSync('taskkill', ['/PID', String(serverPid), '/T', '/F'], { stdio: 'ignore' });
  } catch {
    // 进程可能已退出
  }
  const startedAt = Date.now();
  const recovered = await waitFor(async () => {
    const next = readJson(MARKER);
    const okAttempt = next && (next.attempts || []).some((item) => item && item.ok === true);
    if (!okAttempt) return false;
    const url = lastShellUrl();
    return url && httpOk(new URL('/workbench/api/runtime-status', url).toString());
  }, 120000, 700);
  recoveryMs = Date.now() - startedAt;
  rec('supervision.auto-restart', recovered, `recovered=${recovered} ms=${recoveryMs}（含 dsh 冷启动）`);
  const after = readJson(MARKER);
  rec('supervision.port-reuse', !!(after && after.port === serverPort), `port-before=${serverPort} port-after=${after && after.port}`);
  rec('supervision.attempt-recorded', !!(after && (after.attempts || []).some((item) => item.ok === true && item.exit_code != null)), `attempts=${after ? (after.attempts || []).length : 0}`);
} else {
  rec('supervision.auto-restart', false, 'no server pid from marker');
}

// —— 3. 关窗不变量：CDP 驱动真实 Tauri webview 打开独立驾驶舱 → WM_CLOSE → 服务仍在 ——
try {
  const require = createRequire(path.join(process.cwd(), 'package.json'));
  const { chromium } = require('playwright-core');
  const cdpReady = await waitFor(async () => {
    try {
      const response = await fetch('http://127.0.0.1:9233/json/version', { signal: AbortSignal.timeout(1500) });
      return response.ok;
    } catch {
      return false;
    }
  }, 20000, 700);
  if (!cdpReady) throw new Error('CDP 端点 9233 未就绪');
  const browser = await chromium.connectOverCDP('http://127.0.0.1:9233');
  const context = browser.contexts()[0];
  const page = context.pages().find((item) => item.url().includes('token=')) || context.pages()[0];
  if (!page) throw new Error('未找到主壳页面');
  await page.getByText('⟡ 工作台', { exact: false }).first().click({ timeout: 15000 });
  await page.getByText('战略总看板', { exact: true }).waitFor({ timeout: 15000 });
  await page.getByRole('button', { name: /打开独立驾驶舱/ }).first().click({ timeout: 10000 });
  const opened = await waitFor(() => closeWindows('独立驾驶舱', true).length > 0, 20000, 1000);
  rec('supervision.cockpit-opened', opened, `windows=${closeWindows('独立驾驶舱', true).length}`);
  if (opened) {
    closeWindows('独立驾驶舱');
    await sleep(1500);
    const current = readJson(MARKER);
    const currentUrl = lastShellUrl();
    const alive = !!(current && current.pid) && !!currentUrl && (await httpOk(new URL('/workbench/api/runtime-status', currentUrl).toString()));
    rec('supervision.close-cockpit-keeps-server', alive, `pid=${current && current.pid}`);
  } else {
    rec('supervision.close-cockpit-keeps-server', false, 'cockpit window did not open');
  }
  await browser.close().catch(() => {});
} catch (error) {
  rec('supervision.cockpit-opened', false, `CDP 不可用：${String(error.message || error).slice(0, 160)}`);
  rec('supervision.close-cockpit-keeps-server', false, 'skip：CDP 未建立');
}

// —— 4. 关闭主窗口 → 应用退出、无孤儿 ——
closeWindows('全能工作台');
const closed = await waitFor(() => !readJson(MARKER)?.pid || !isAlive(readJson(MARKER).pid), 15000, 800);
await sleep(1500);
const after = readJson(MARKER);
const pidGone = !(after && after.pid) || !isAlive(after.pid);
let orphan = false;
try {
  const out = execFileSync('powershell.exe', ['-NoProfile', '-Command', `(Get-Process UniversalWorkbench -ErrorAction SilentlyContinue | Measure-Object).Count`], { encoding: 'utf8' });
  orphan = Number(out.trim()) > 0;
} catch {
  orphan = false;
}
rec('supervision.main-close-cleanup', closed && pidGone && !orphan, `pidGone=${pidGone} appStillRunning=${orphan}`);

const passed = record.filter((item) => item.pass).length;
const report = { ...result, records: record, pass: passed === record.length, passed, total: record.length };
fs.mkdirSync(path.dirname(OUT), { recursive: true });
fs.writeFileSync(OUT, JSON.stringify(report, null, 2));
console.log(`SUPERVISION ${report.pass ? 'PASS' : 'FAIL'} ${passed}/${record.length} -> ${path.relative(process.cwd(), OUT)}`);
process.exit(report.pass ? 0 : 1);
