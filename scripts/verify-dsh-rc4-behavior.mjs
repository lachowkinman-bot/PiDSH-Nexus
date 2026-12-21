#!/usr/bin/env node
import fs from 'node:fs'
import path from 'node:path'

const root = process.cwd()
const argv = process.argv.slice(2)
const arg = (name, fallback = '') => {
  const index = argv.indexOf(name)
  return index >= 0 ? argv[index + 1] : fallback
}
const profile = path.resolve(arg('--profile', process.env.PIDSH_RUNTIME_PROFILE || path.join(root, '.dsh-home/profiles/web')))
const log = arg('--log', process.env.PIDSH_ACTIVATION_LOG || '')
const out = path.resolve(root, arg('--out', 'reports/4.0/dsh-rc4-behavior.json'))
const checks = []
const rec = (id, pass, detail = '') => checks.push({ id, pass: Boolean(pass), detail: String(detail) })
const modules = path.join(profile, 'node_modules')
const readJson = (relative) => JSON.parse(fs.readFileSync(path.join(modules, relative), 'utf8'))

try {
  const dsh = readJson('@deepseek-ai/dsh/package.json')
  const cua = readJson('@deepseek-ai/dsh-cua/package.json')
  const cuaWindows = readJson('@deepseek-ai/dsh-cua-windows/package.json')
  const bashDir = path.join(modules, '@deepseek-ai/dsh-tool-bash')
  const bashSource = path.join(bashDir, 'src/index.ts')
  const bashText = fs.existsSync(bashSource) ? fs.readFileSync(bashSource, 'utf8') : fs.readFileSync(path.join(bashDir, 'lib/index.js'), 'utf8')
  const nativeExe = path.join(modules, '@deepseek-ai/dsh-cua-windows/native/bin/win-x64/dsh-cua-windows.exe')

  rec('dsh.version', dsh.version === '0.3.0-rc.4', dsh.version)
  rec('cua.default-package', cua.version === '0.3.0-rc.4', cua.version)
  rec('cua.windows-package', cuaWindows.version === '0.3.0-rc.4', cuaWindows.version)
  rec('cua.windows-native', fs.existsSync(nativeExe) && fs.statSync(nativeExe).size > 100000, path.relative(profile, nativeExe))
  rec('bash.command-required', /command:\s*\{\s*type:\s*'string',\s*required:\s*true/.test(bashText), 'command remains required')
  rec('bash.description-optional-execution', /args\.description\?\.trim\(\)\.length/.test(bashText) && /args\.description !== undefined/.test(bashText), 'undefined description is accepted; explicit blank remains invalid')
  rec('bash.model-guidance-retained', /required:\s*\['description',\s*'command'\]/.test(bashText), 'model-facing guidance still requests description')

  if (log && fs.existsSync(log)) {
    const text = fs.readFileSync(log, 'utf8')
    rec('startup.no-skipped-bundles', !/skipping profile bundle/i.test(text), 'activation log')
    rec('startup.no-activation-errors', !/did not activate|^[^\n]+\([^)]+\): Error:/m.test(text), 'activation log')
    rec('startup.no-external-model-call', !/api\.deepseek\.com\/models/.test(text), 'OfflineQa did not list provider models')
    const allowedFallback = text.includes('[whale-balance]') && text.includes('回环/同源校验')
    rec('startup.known-fallback-only', text.trim().split(/\r?\n/).filter(Boolean).every((line) => allowedFallback), 'whale-balance loopback guard fallback only')
  }

  const failed = checks.filter((item) => !item.pass)
  const report = {
    schema: 'pids-nexus/dsh-rc4-behavior/v1',
    generated_at: new Date().toISOString(),
    profile: '[QA_PROFILE]',
    pass: failed.length === 0,
    release_gate_complete: false,
    passed: checks.length - failed.length,
    total: checks.length,
    checks,
    pending_clean_vm: ['CUA physical key/mouse release after cancel/failure', 'UWP temporary-window exclusion', 'scaled capture and virtual pointer'],
  }
  fs.mkdirSync(path.dirname(out), { recursive: true })
  fs.writeFileSync(out, `${JSON.stringify(report, null, 2)}\n`)
  console.log(`DSH_RC4_BEHAVIOR ${report.pass ? 'PASS' : 'FAIL'} ${report.passed}/${report.total} -> ${path.relative(root, out)}`)
  if (failed.length) process.exit(1)
} catch (error) {
  console.error(String(error?.stack || error))
  process.exit(1)
}