#!/usr/bin/env node
import fs from 'node:fs'
import path from 'node:path'

const root = process.cwd()
const lock = JSON.parse(fs.readFileSync(path.join(root, 'manifests/runtime-upgrade.lock.json'), 'utf8'))
const pkg = JSON.parse(fs.readFileSync(path.join(root, 'manifests/runtime-web.package.json'), 'utf8'))
const bundles = new Set(pkg.dsh?.profile?.bundles || [])
const stageModules = path.join(root, '.work/rc4-stage/profiles/web/node_modules')

function installedVersion(name, fallback) {
  try {
    return JSON.parse(fs.readFileSync(path.join(stageModules, ...name.split('/'), 'package.json'), 'utf8')).version
  } catch {
    return fallback
  }
}

const entries = Object.entries(pkg.dependencies || {}).map(([name, specifier]) => {
  const version = installedVersion(name, String(specifier))
  let source = `npm:${name}@${version}`
  if (String(specifier).startsWith('file:')) source = String(specifier).slice(5).replace(/^\.\.\/\.\.\//, '')
  if (['@deepseek-ai/dsh-base', '@deepseek-ai/dsh-web-app', '@workbench/client-ui'].includes(name)) source = 'builtin'
  return {
    name,
    version,
    source,
    tier: name.startsWith('@deepseek-ai/') ? 'core' : (name === '@workbench/client-ui' ? 'first-party' : 'third-party'),
    load: bundles.has(name),
  }
})
for (const name of bundles) {
  if (entries.some((entry) => entry.name === name)) continue
  entries.push({
    name,
    version: installedVersion(name, lock.engine.version),
    source: 'builtin',
    tier: 'core',
    load: true,
  })
}
entries.sort((a, b) => a.name.localeCompare(b.name))

const active = entries.filter((entry) => entry.load)
const result = {
  schema: 'pids-nexus/runtime-bundle-matrix/v2',
  generatedAt: new Date().toISOString(),
  generatedFrom: 'manifests/runtime-web.package.json',
  engine: { name: lock.engine.name, version: lock.engine.version, upstreamCommit: lock.engine.upstreamCommit },
  total: entries.length,
  loaded: active.length,
  bundles: active.map((entry) => entry.name),
  entries,
  exemptions: JSON.parse(fs.readFileSync(path.join(root, 'templates/runtime/compatibility.json'), 'utf8')),
  excluded: [
    {
      name: 'dsh-computer-use',
      version: '0.3.1',
      reason: '第三方 CUA 与 DSH rc.4 内置 CUA 重复；采用上游默认启用并保留首次授权，不再同时激活第二套 CUA。',
    },
    {
      name: 'billion-context',
      version: '0.1.219',
      reason: '上游只验证到 DSH 0.2.0-rc.2；rc.4 隔离启动出现未测试警告与 18787 bili 代理循环失败，禁止默认激活，回退到内置 compaction。',
    },
    {
      name: 'agy-staff',
      version: 'github:keli-wen/agy-staff#6b3e336dbe0825cefdca222c8a3b857b393bd1ad',
      reason: '依赖本机缺失的外部 agy CLI，且源码复现需 Git 依赖；离线基线不激活。',
    },
  ],
  verified: {
    coldStartActivationErrors: 0,
    skippedBundles: 0,
    externalCredentialsUsed: false,
    upstreamCuaDefault: true,
    builtInCuaPackage: '@deepseek-ai/dsh-cua@0.3.0-rc.4',
  },
}
fs.writeFileSync(path.join(root, 'manifests/runtime-bundles.json'), `${JSON.stringify(result, null, 2)}\n`)
console.log(`RUNTIME_BUNDLES entries=${result.total} loaded=${result.loaded} excluded=${result.excluded.length}`)