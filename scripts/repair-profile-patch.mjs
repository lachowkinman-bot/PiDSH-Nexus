#!/usr/bin/env node
// Validate the DSH profile overlay before startup. Repair the known lost-indentation
// form produced by plugin operations, otherwise preserve the bad file and reset to
// the factory overlay so the application can still boot.
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

const argv = process.argv.slice(2);
const argOf = (name) => {
  const index = argv.indexOf(name);
  return index >= 0 ? argv[index + 1] : '';
};

const profileRoot = path.resolve(argOf('--profile'));
const factoryPath = path.resolve(argOf('--factory'));
const patchPath = path.join(profileRoot, 'cordis.patch.yml');
const packagePath = path.join(profileRoot, 'package.json');

if (!argOf('--profile') || !argOf('--factory')) {
  console.error('usage: node scripts/repair-profile-patch.mjs --profile <profile> --factory <cordis.patch.yml>');
  process.exit(2);
}
if (!fs.existsSync(packagePath)) {
  console.error(`PROFILE_PATCH_ERROR missing profile package.json: ${packagePath}`);
  process.exit(2);
}

const profileRequire = createRequire(packagePath);
let YAML;
try {
  YAML = profileRequire('yaml');
} catch (error) {
  console.error(`PROFILE_PATCH_ERROR yaml module unavailable: ${error.message}`);
  process.exit(2);
}

function validate(text, label) {
  let value;
  try {
    value = YAML.parse(text);
  } catch (error) {
    throw new Error(`${label} YAML invalid: ${error.message}`);
  }
  if (!Array.isArray(value)) throw new Error(`${label} must be a top-level YAML array`);
  return value;
}

function writeUtf8(file, text) {
  fs.writeFileSync(file, text, { encoding: 'utf8' });
}

let text = fs.existsSync(patchPath) ? fs.readFileSync(patchPath, 'utf8') : '';
let status = 'unchanged';
let backup = null;

try {
  validate(text, 'cordis.patch.yml');
} catch (originalError) {
  // DSH plugin operations have emitted welcomeNoticeVersion at column 0 while
  // leaving every surrounding config key intact. Re-indent only that known key.
  const newline = text.includes('\r\n') ? '\r\n' : '\n';
  const normalized = text
    .split(/\r?\n/)
    .map((line) => /^\s{0,3}welcomeNoticeVersion\s*:/.test(line)
      ? `    ${line.trimStart()}`
      : line)
    .join(newline);

  if (normalized !== text) {
    let normalizedValid = false;
    try {
      validate(normalized, 'cordis.patch.yml');
      normalizedValid = true;
    } catch {}
    if (normalizedValid) {
      writeUtf8(patchPath, normalized);
      text = normalized;
      status = 'repaired-indentation';
    }
  }

  if (status === 'unchanged') {
    if (!fs.existsSync(factoryPath)) {
      console.error(`PROFILE_PATCH_ERROR invalid overlay and factory missing: ${originalError.message}`);
      process.exit(2);
    }
    const stamp = new Date().toISOString().replace(/[:.]/g, '-');
    backup = path.join(profileRoot, `cordis.patch.invalid-${stamp}.yml`);
    if (fs.existsSync(patchPath)) fs.copyFileSync(patchPath, backup);
    const factory = fs.readFileSync(factoryPath, 'utf8');
    validate(factory, 'factory cordis.patch.yml');
    writeUtf8(patchPath, factory);
    status = 'reset-factory';
  }
}

console.log(JSON.stringify({
  schema: 'pids-nexus/profile-patch-health/v1',
  status,
  patch: patchPath,
  backup,
}));
