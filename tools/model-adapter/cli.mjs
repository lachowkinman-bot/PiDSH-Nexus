#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import { loadModelConfig, probeModel, runModel, writeJsonAtomic } from './index.mjs';

function arg(name, fallback = '') {
  const index = process.argv.indexOf(name);
  return index >= 0 ? process.argv[index + 1] ?? fallback : fallback;
}

const root = path.resolve(arg('--root', process.cwd()));
const configPath = arg('--config', '');
const outPath = arg('--out', '');
const promptFile = arg('--prompt-file', '');
const promptArg = arg('--prompt', '');
const skill = arg('--skill', '');
const probe = process.argv.includes('--probe');
const deepTools = process.argv.includes('--deep-tools');
const requireL2 = process.argv.includes('--require-l2');

try {
  const config = loadModelConfig({
    configPath: configPath || undefined,
    root,
    requireCredential: false
  });
  const result = probe
    ? await probeModel(config, { deepTools })
    : await runModel(
      config,
      promptFile ? fs.readFileSync(path.resolve(promptFile), 'utf8') : promptArg,
      { system: skill ? `Execute workbench skill ${skill}.` : undefined }
    );

  if (requireL2 && !result.capabilities?.L2) {
    result.ok = false;
    result.error = 'MODEL_CAPABILITY_L2_REQUIRED';
    process.exitCode = 2;
  }
  if (outPath) writeJsonAtomic(path.resolve(outPath), result);
  process.stdout.write(`${JSON.stringify(result, null, 2)}\n`);
} catch (error) {
  const failure = {
    schemaVersion: '1.0',
    ok: false,
    error: String(error.message || error).slice(0, 500),
    finishedAt: new Date().toISOString()
  };
  if (outPath) writeJsonAtomic(path.resolve(outPath), failure);
  process.stderr.write(`${JSON.stringify(failure, null, 2)}\n`);
  process.exitCode = 1;
}
