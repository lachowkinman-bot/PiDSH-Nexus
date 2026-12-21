#!/usr/bin/env node
// Derive the exact set of file tarballs referenced by the pinned pnpm lock.
// The resulting manifest lets a clean source checkout hydrate public npm
// packages by integrity before running an offline/frozen pnpm install.
import { createHash } from 'node:crypto'
import { existsSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..')
const lockPath = resolve(root, process.argv[2] ?? 'templates/runtime/runtime-web.pnpm-lock.yaml')
const outPath = resolve(root, process.argv[3] ?? 'manifests/runtime-offline-dependencies.json')
const lock = readFileSync(lockPath, 'utf8')
const lines = lock.split(/\r?\n/)
const found = new Map()

for (let index = 0; index < lines.length; index += 1) {
  const header = /^  '?([^\s].*?@file:[^\s]+\.tgz)'?:$/.exec(lines[index])
  if (!header) continue
  const key = header[1]
  const name = key.slice(0, key.indexOf('@file:'))
  const block = []
  let cursor = index + 1
  while (cursor < lines.length && !/^  \S/.test(lines[cursor])) {
    block.push(lines[cursor])
    cursor += 1
  }
  const text = block.join('\n')
  const resolution = /resolution: \{integrity: ([^,]+), tarball: ([^}]+)\}/.exec(text)
  const version = /^\s+version:\s+([^\s]+)/m.exec(text)?.[1]
  if (!resolution || !version) continue
  const localPath = resolution[2].replace(/^file:/, '').replace(/^(\.\.\/)+/, '').replace(/\\/g, '/')
  if (found.has(localPath)) continue
  const base = name.split('/').pop()
  const url = `https://registry.npmjs.org/${name}/-/${base}-${version}.tgz`
  const diskCandidates = [resolve(root, localPath), resolve(dirname(lockPath), localPath)]
  const disk = diskCandidates.find(existsSync)
  const sha256 = disk
    ? createHash('sha256').update(readFileSync(disk)).digest('hex')
    : null
  found.set(localPath, {
    name,
    version,
    path: localPath,
    url,
    integrity: resolution[1].trim(),
    sha256,
  })
}

const items = [...found.values()].sort((left, right) => left.path.localeCompare(right.path))
const result = {
  schema: 'pids-nexus/runtime-offline-dependencies/v1',
  lockfile: 'templates/runtime/runtime-web.pnpm-lock.yaml',
  count: items.length,
  items,
}
writeFileSync(outPath, `${JSON.stringify(result, null, 2)}\n`, 'utf8')
console.log(`OFFLINE_DEPENDENCIES count=${items.length} out=${outPath}`)