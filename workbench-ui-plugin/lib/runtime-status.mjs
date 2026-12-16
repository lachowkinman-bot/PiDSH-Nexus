// 运行时状态（dev11）：读取宿主（Rust）写入的 .dsh-home/logs/server-runtime.json 与日志尾部，
// 供面板连接横幅（自动恢复提示）与「运行与回退 → 服务日志」卡片消费。
// 只读；不依赖宿主环境变量之外的任何状态。
import fs from 'node:fs';
import path from 'node:path';

const TAIL_LINES = 40;

function readJson(file) {
  try {
    return JSON.parse(fs.readFileSync(file, 'utf8'));
  } catch {
    return null;
  }
}

function tail(file, lines = TAIL_LINES) {
  try {
    const text = fs.readFileSync(file, 'utf8');
    return text.split(/\r?\n/).slice(-lines).join('\n');
  } catch {
    return '';
  }
}

export function buildRuntimeStatus({ bundleRoot }) {
  const dshHome = process.env.DSH_HOME || path.join(bundleRoot, '.dsh-home');
  const logDir = path.join(dshHome, 'logs');
  const marker = readJson(path.join(logDir, 'server-runtime.json'));
  const attempts = marker && Array.isArray(marker.attempts) ? marker.attempts : [];
  const now = Date.now();
  const recent = attempts.filter((item) => {
    const at = Date.parse(item && item.at) || 0;
    return now - at < 10 * 60 * 1000;
  });
  return {
    schema: 'pids-nexus/runtime-status/v1',
    available: !!marker,
    port: marker && Number.isSafeInteger(marker.port) ? marker.port : null,
    pid: marker && Number.isSafeInteger(marker.pid) ? marker.pid : null,
    started_at: (marker && marker.started_at) || null,
    exhausted: !!(marker && marker.exhausted),
    attempts,
    last_exit: (marker && marker.last_exit) || null,
    recent_restart: recent.some((item) => item && item.ok === true),
    log_dir: logDir,
    logs: {
      web: tail(path.join(logDir, 'tauri-web.log')),
      err: tail(path.join(logDir, 'tauri-web.err.log')),
      exit: tail(path.join(logDir, 'server-exit.log')),
    },
  };
}
