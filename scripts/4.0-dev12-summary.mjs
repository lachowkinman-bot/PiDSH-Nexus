#!/usr/bin/env node
import crypto from 'node:crypto'
import fs from 'node:fs'
import path from 'node:path'

const root = process.cwd()
const read = (rel) => {
  const file = path.join(root, rel)
  if (!fs.existsSync(file)) return null
  return JSON.parse(fs.readFileSync(file, 'utf8'))
}
const artifact = (rel) => {
  const file = path.join(root, rel)
  if (!fs.existsSync(file)) return null
  return {
    path: rel,
    bytes: fs.statSync(file).size,
    sha256: crypto.createHash('sha256').update(fs.readFileSync(file)).digest('hex'),
  }
}
const lock = read('manifests/runtime-upgrade.lock.json')
const runtimeLock = read('reports/4.0/runtime-lock-verification.json')
const source = read('reports/4.0/source-reproduction.json')
const init = read('reports/4.0/init.json')
const smoke = read('reports/4.0/runtime-ui.json')
const app = read('reports/4.0/app-qa-rc4-20261221.json')
const ui = read('reports/4.0/workbench-ui-v4-rc4-20261221.json')
const action = read('reports/4.0/action-response-verification.json')
const shell = read('reports/shell-audit/qa-rc4-20261221.json')
const writes = read('reports/shell-audit/write-qa-rc4-20261221.json')
const deliveryUi = read('reports/4.0/delivery-ui-rc4-20261221.json')
const dshBehavior = read('reports/4.0/dsh-rc4-behavior.json')
const tauri = read('reports/4.0/tauri-native.json')
const security = read('reports/4.0/security-scan.json')
const capabilities = read('reports/r12-runtime-capabilities.json')
const contracts = read('reports/r12-workflow-contracts.json')
const delivery = read('reports/delivery-matrix.json')
const workflowDelivery = read('reports/r12-workflow-delivery-matrix.json')
const platform = read('reports/platform-verification.json')
const design = read('reports/domain-work-design-validation.json')
const staticResults = read('.work/verify-logs/static-results.json') || []

const staticExit = (name) => {
  const item = Array.isArray(staticResults) ? staticResults.find((row) => String(row.test || '').endsWith(name)) : null
  return item ? item.exit === 0 : false
}
const row = (id, pass, result, evidence) => ({ id, status: pass ? 'PASS' : 'FAIL', result, evidence })
const staticAll = ['verify-workflow-contracts-v2.mjs', 'verify-workflow-delivery-matrix.mjs', 'verify-delivery-matrix.mjs', 'verify-workflow-platform.mjs', 'verify-domain-work-design.mjs', 'verify-fixtures.mjs'].every(staticExit)
const rows = [
  row('runtime-lock', runtimeLock?.pass === true, `${runtimeLock?.passed || 0}/${runtimeLock?.total || 0}`, 'reports/4.0/runtime-lock-verification.json'),
  row('source-reproduction', source?.pass === true, source ? `build=${source.build_id || 'missing'}` : 'missing', 'reports/4.0/source-reproduction.json'),
  row('offline-init', init?.ok === true, `${init?.steps?.filter((step) => step.status === 'PASS').length || 0} pass steps`, 'reports/4.0/init.json'),
  row('runtime-smoke', smoke?.ok === true, `dsh=${smoke?.dshVersion || 'missing'} http=${smoke?.appPageStatus || 0}`, 'reports/4.0/runtime-ui.json'),
  row('app-api-delivery', app?.total === 45 && app?.pass === 45, `${app?.pass || 0}/${app?.total || 0}`, 'reports/4.0/app-qa-rc4-20261221.json'),
  row('workbench-ui', ui?.pass === true && ui?.passed === ui?.total, `${ui?.passed || 0}/${ui?.total || 0}`, 'reports/4.0/workbench-ui-v4-rc4-20261221.json'),
  row('action-responses', action?.pass === true && action?.passed === action?.total, `${action?.passed || 0}/${action?.total || 0}`, 'reports/4.0/action-response-verification.json'),
  row('shell-modules', shell?.pass === true && shell?.summary?.unknown_controls === 0, `${shell?.summary?.passed || 0}/${shell?.summary?.total || 0}; controls=${shell?.summary?.observed_controls || 0}; unknown=${shell?.summary?.unknown_controls ?? 'na'}`, 'reports/shell-audit/qa-rc4-20261221.json'),
  row('shell-write-actions', writes?.pass === true && writes?.passed === writes?.total, `${writes?.passed || 0}/${writes?.total || 0}`, 'reports/shell-audit/write-qa-rc4-20261221.json'),
  row('delivery-ui', deliveryUi?.pass === deliveryUi?.total && deliveryUi?.total === 23, `${deliveryUi?.pass || 0}/${deliveryUi?.total || 0}`, 'reports/4.0/delivery-ui-rc4-20261221.json'),
  row('security-scan', security?.ok === true && security?.secretFindings === 0 && security?.piiFindings === 0, `files=${security?.scannedFiles || 0}; secret=${security?.secretFindings ?? 'na'}; pii=${security?.piiFindings ?? 'na'}`, 'reports/4.0/security-scan.json'),
  row('runtime-capabilities', capabilities?.pass === true && capabilities?.counts?.fail === 0, `local=${capabilities?.counts?.pass_local || 0}; blocked=${capabilities?.counts?.blocked_external || 0}; n/a=${capabilities?.counts?.not_applicable || 0}; fail=${capabilities?.counts?.fail ?? 'na'}`, 'reports/r12-runtime-capabilities.json'),
  row('workflow-contracts', contracts?.pass === true && contracts?.failed === 0, `${contracts?.passed || 0}/${contracts?.total || contracts?.passed || 0}`, 'reports/r12-workflow-contracts.json'),
  row('workflow-delivery', workflowDelivery?.pass === workflowDelivery?.expected && workflowDelivery?.fail === 0, `${workflowDelivery?.pass || 0}/${workflowDelivery?.expected || 0}`, 'reports/r12-workflow-delivery-matrix.json'),
  row('delivery-matrix', delivery?.pass === 117, `${delivery?.pass || 0}/117`, 'reports/delivery-matrix.json'),
  row('static-suite', staticAll && platform?.passed === platform?.total && design?.passed === design?.total, `platform=${platform?.passed || 0}/${platform?.total || 0}; design=${design?.passed || 0}/${design?.total || 0}; fixtures=${staticExit('verify-fixtures.mjs') ? 'PASS' : 'FAIL'}`, '.work/verify-logs/static-results.json'),
  row('dsh-rc4-behavior', dshBehavior?.pass === true, `${dshBehavior?.passed || 0}/${dshBehavior?.total || 0}; physical CUA pending clean VM`, 'reports/4.0/dsh-rc4-behavior.json'),
  row('tauri-native', tauri?.pass === true, `${tauri?.checks?.filter((item) => item.pass).length || 0}/${tauri?.checks?.length || 0}`, 'reports/4.0/tauri-native.json'),
]
const localPass = rows.every((item) => item.status === 'PASS')
const summary = {
  schema: 'pids-nexus/dev12-acceptance/v1',
  generated_at: new Date().toISOString(),
  candidate: lock.candidate,
  engine: { version: lock.engine.version, upstream_commit: lock.engine.upstreamCommit },
  local_gate_pass: localPass,
  release_gate_complete: false,
  release_recommendation: 'prerelease-only-until-clean-vm-gates-pass',
  rows,
  artifacts: {
    runtime: artifact(lock.runtime.archive),
    installer: artifact('installer-output/UniversalWorkbench-Setup-4.0.0-dev12.exe'),
    tauri_exe: artifact('src-tauri/target/release/universal-workbench.exe'),
  },
  pending_clean_vm: [
    'Windows 11 clean VM: no-dev-tools, non-admin, network-off installer and full local journey matrix',
    'Windows 10 22H2 clean VM: install, core journey, upgrade and rollback smoke',
    'Disposable VM physical CUA: cancel/failure input release, UWP window exclusion, scaled capture',
    'User quality confirmation before any preview/stable claim',
  ],
  limitations: [
    'External model, IM, remote-memory and paid image flows were not called with real credentials; unavailable states were verified.',
    'dsh-whale-widget leaves one non-blocking loopback/same-origin guard notice on rc.4.',
    'Public release is a prerelease and must not be described as stable.',
  ],
}
const out = path.join(root, 'reports/4.0/dev12-acceptance.json')
fs.mkdirSync(path.dirname(out), { recursive: true })
fs.writeFileSync(out, `${JSON.stringify(summary, null, 2)}\n`)
const portable = path.join(root, 'manifests/evidence-summary.json')
fs.writeFileSync(portable, `${JSON.stringify(summary, null, 2)}\n`)
console.log(`DEV12_SUMMARY ${localPass ? 'LOCAL_PASS' : 'LOCAL_FAIL'} rows=${rows.length} complete=${summary.release_gate_complete}`)
if (!localPass) process.exit(1)
