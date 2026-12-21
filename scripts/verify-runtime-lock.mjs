#!/usr/bin/env node
import crypto from 'node:crypto'
import fs from 'node:fs'
import path from 'node:path'

const root = process.cwd()
const out = path.join(root, 'reports/4.0/runtime-lock-verification.json')
const checks = []
const check = (id, pass, detail = '') => checks.push({ id, pass: Boolean(pass), detail: String(detail) })
const readJson = (relative) => JSON.parse(fs.readFileSync(path.join(root, relative), 'utf8'))
const sha256 = (file) => crypto.createHash('sha256').update(fs.readFileSync(file)).digest('hex')

try {
  const lock = readJson('manifests/runtime-upgrade.lock.json')
  const pkg = readJson('manifests/runtime-web.package.json')
  const matrix = readJson('manifests/runtime-bundles.json')
  const offline = readJson('manifests/runtime-offline-dependencies.json')
  const compatibility = readJson('templates/runtime/compatibility.json')

  check('candidate.channel', lock.candidate?.channel === '4.0.0-dev12', lock.candidate?.channel)
  check('candidate.prerelease', lock.candidate?.prerelease === true, String(lock.candidate?.prerelease))
  check('engine.version', lock.engine?.version === '0.3.0-rc.4', lock.engine?.version)
  check('engine.commit', lock.engine?.upstreamCommit === '22a53e17f6b4c38096bfa655da76c46f2f9887b3', lock.engine?.upstreamCommit)
  const engineFile = path.join(root, lock.engine.tarball)
  check('engine.tarball', fs.existsSync(engineFile) && sha256(engineFile) === lock.engine.sha256, lock.engine.tarball)
  check('toolchain.cordis', lock.toolchain?.cordis === '4.2.1', lock.toolchain?.cordis)
  check('toolchain.schemastery', lock.toolchain?.schemastery === '3.20.1', lock.toolchain?.schemastery)

  const node = path.join(root, lock.toolchain.node.directory, 'node.exe')
  check('toolchain.node', fs.existsSync(node), lock.toolchain.node.directory)
  const dshSpec = pkg.dependencies?.['@deepseek-ai/dsh']
  check('manifest.dsh-exact', dshSpec === `file:../../${lock.engine.tarball}`, dshSpec)
  check('manifest.cordis-exact', pkg.dependencies?.['@deepseek-ai/cordis'] === lock.toolchain.cordis, pkg.dependencies?.['@deepseek-ai/cordis'])
  check('manifest.schemastery-exact', pkg.dependencies?.['@deepseek-ai/schemastery'] === lock.toolchain.schemastery, pkg.dependencies?.['@deepseek-ai/schemastery'])
  const coreMismatch = Object.entries(pkg.dependencies || {})
    .filter(([name, spec]) => name.startsWith('@deepseek-ai/dsh-') && !String(spec).startsWith('file:') && spec !== lock.engine.version)
    .map(([name, spec]) => `${name}@${spec}`)
  check('manifest.core-cohort', coreMismatch.length === 0, coreMismatch.join(', '))

  const bundles = pkg.dsh?.profile?.bundles || []
  const forbidden = new Set(['dsh-computer-use', 'billion-context', 'agy-staff', 'dsh-notifier', 'dsh-network-settings'])
  const activeForbidden = bundles.filter((name) => forbidden.has(name))
  check('bundles.no-forbidden', activeForbidden.length === 0, activeForbidden.join(', '))
  check('bundles.matrix-count', matrix.loaded === bundles.length && matrix.loaded >= 61, `manifest=${bundles.length} matrix=${matrix.loaded}`)
  check('bundles.matrix-exact', bundles.every((name) => matrix.bundles.includes(name)), 'all manifest bundles represented')
  check('bundles.cua-default', lock.policy?.cuaDefault === 'upstream-enabled-with-first-use-authorization', lock.policy?.cuaDefault)

  const gh = compatibility['dsh-github-intelligence@2.9.0'] || []
  check('compatibility.single-exemption', Object.keys(compatibility).length === 1 && gh.includes(lock.engine.version), `${Object.keys(compatibility).length} entries`)

  const missingFiles = []
  const badHashes = []
  for (const item of offline.items || []) {
    const file = path.join(root, item.path)
    if (!fs.existsSync(file)) missingFiles.push(item.path)
    else if (item.sha256 && sha256(file) !== item.sha256) badHashes.push(item.path)
  }
  check('offline.files-present', missingFiles.length === 0, missingFiles.join(', '))
  check('offline.hashes-match', badHashes.length === 0, badHashes.join(', '))
  const lockText = fs.readFileSync(path.join(root, lock.runtime.lockfile), 'utf8')
  check('offline.lock-dsh', lockText.includes('deepseek-ai-dsh-0.3.0-rc.4.tgz'), lock.runtime.lockfile)
  check('offline.lock-no-abs-path', !/[A-Za-z]:\\/.test(lockText), 'no drive-absolute path')

  const runtimeArchive = path.join(root, lock.runtime.archive)
  const buildId = path.join(root, 'offline-3.0/runtime-web.build-id')
  check('runtime.archive', fs.existsSync(runtimeArchive), lock.runtime.archive)
  check('runtime.build-id', fs.existsSync(buildId) && fs.readFileSync(buildId, 'utf8').trim().length === 64, path.relative(root, buildId))
  const excluded = matrix.excluded || []
  check('policy.excluded-recorded', ['dsh-computer-use', 'billion-context', 'agy-staff'].every((name) => excluded.some((item) => item.name === name)), excluded.map((item) => item.name).join(', '))

  const failed = checks.filter((item) => !item.pass)
  const report = {
    schema: 'pids-nexus/runtime-lock-verification/v1',
    generated_at: new Date().toISOString(),
    candidate: lock.candidate,
    engine: lock.engine.version,
    pass: failed.length === 0,
    passed: checks.length - failed.length,
    total: checks.length,
    checks,
  }
  fs.mkdirSync(path.dirname(out), { recursive: true })
  fs.writeFileSync(out, `${JSON.stringify(report, null, 2)}\n`)
  console.log(`RUNTIME_LOCK_VERIFY ${report.pass ? 'PASS' : 'FAIL'} ${report.passed}/${report.total} -> ${path.relative(root, out)}`)
  if (failed.length) {
    for (const item of failed) console.log(`FAIL ${item.id} ${item.detail}`)
    process.exit(1)
  }
} catch (error) {
  console.error(`RUNTIME_LOCK_VERIFY ERROR ${error instanceof Error ? error.stack : error}`)
  process.exit(1)
}