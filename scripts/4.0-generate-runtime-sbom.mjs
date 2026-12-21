#!/usr/bin/env node
import fs from 'node:fs'
import path from 'node:path'

const root = process.cwd()
const modules = path.join(root, '.work/runtime-web/node_modules')
const lock = JSON.parse(fs.readFileSync(path.join(root, 'manifests/runtime-upgrade.lock.json'), 'utf8'))
const seen = new Map()
function walk(directory) {
  if (!fs.existsSync(directory)) return
  for (const entry of fs.readdirSync(directory, { withFileTypes: true })) {
    if (!entry.isDirectory() || entry.name === '.pnpm' || entry.name === '.bin') continue
    const full = path.join(directory, entry.name)
    if (entry.name.startsWith('@')) {
      walk(full)
      continue
    }
    const manifest = path.join(full, 'package.json')
    if (fs.existsSync(manifest)) {
      try {
        const pkg = JSON.parse(fs.readFileSync(manifest, 'utf8'))
        if (pkg.name && pkg.version) seen.set(`${pkg.name}@${pkg.version}`, { ...pkg, __dir: full })
      } catch {}
    }
    const nested = path.join(full, 'node_modules')
    if (fs.existsSync(nested)) walk(nested)
  }
}
walk(modules)
function licenseFor(pkg, dir) {
  if (typeof pkg.license === 'string') return pkg.license
  if (pkg.license?.type) return pkg.license.type
  for (const name of fs.readdirSync(dir).filter((item) => /^(LICENSE|LICENCE|COPYING)/i.test(item))) {
    try {
      const text = fs.readFileSync(path.join(dir, name), 'utf8').slice(0, 8000)
      if (/Apache License\s+Version 2\.0/i.test(text)) return 'Apache-2.0'
      if (/Permission is hereby granted, free of charge/i.test(text)) return 'MIT'
      if (/Redistribution and use in source and binary forms/i.test(text)) return 'BSD'
    } catch {}
  }
  return 'NOASSERTION'
}
const components = [...seen.values()].map(({ __dir, ...pkg }) => ({
  type: 'library',
  ecosystem: 'npm',
  name: pkg.name,
  version: pkg.version,
  purl: `pkg:npm/${pkg.name.startsWith('@') ? pkg.name.replace('/', '%2f') : pkg.name}@${pkg.version}`,
  license: licenseFor(pkg, __dir),
  description: pkg.description || null,
})).sort((a, b) => a.name.localeCompare(b.name) || a.version.localeCompare(b.version))
const missing = components.filter((item) => item.license === 'NOASSERTION')
const sbom = {
  bomFormat: 'pids-nexus-sbom',
  specVersion: '1.1',
  schema: 'pids-nexus/runtime-sbom/v1',
  generated_at: new Date().toISOString(),
  metadata: {
    candidate: lock.candidate.channel,
    runtime: { name: lock.engine.name, version: lock.engine.version, upstream_commit: lock.engine.upstreamCommit },
    toolchain: { node: lock.toolchain.node.version, pnpm: lock.toolchain.pnpm.version, cordis: lock.toolchain.cordis, schemastery: lock.toolchain.schemastery },
    source_lock: 'templates/runtime/runtime-web.pnpm-lock.yaml',
  },
  component_count: components.length,
  missing_license_count: missing.length,
  components,
}
fs.writeFileSync(path.join(root, 'manifests/runtime-sbom.json'), `${JSON.stringify(sbom, null, 2)}\n`)
console.log(`RUNTIME_SBOM components=${components.length} missing_license=${missing.length}`)