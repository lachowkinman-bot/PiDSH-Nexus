#!/usr/bin/env node
// Hydrate/verify the finite set of tarballs referenced by the pinned runtime lock.
// Public registry downloads are verified byte-for-byte before pnpm is allowed to run.
import { createHash } from 'node:crypto'
import { existsSync, mkdirSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs'
import { dirname, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..')
const manifestPath = resolve(root, 'manifests/runtime-offline-dependencies.json')
const manifest = JSON.parse(readFileSync(manifestPath, 'utf8'))
const verifyOnly = process.argv.includes('--verify-only')
const failures = []
let downloaded = 0
let verified = 0

function digest(algorithm, buffer, encoding = 'hex') {
  return createHash(algorithm).update(buffer).digest(encoding)
}

function validate(item, buffer) {
  const sha256 = digest('sha256', buffer)
  if (sha256 !== item.sha256) return `sha256 expected=${item.sha256} actual=${sha256}`
  const [algorithm, expected] = String(item.integrity).split('-', 2)
  if (!['sha256', 'sha384', 'sha512'].includes(algorithm)) return `unsupported integrity=${item.integrity}`
  const actual = digest(algorithm, buffer, 'base64')
  if (actual !== expected) return `integrity expected=${expected} actual=${actual}`
  return null
}

for (const item of manifest.items) {
  const destination = resolve(root, item.path)
  if (existsSync(destination)) {
    const error = validate(item, readFileSync(destination))
    if (error) failures.push(`${item.name}@${item.version}: ${error}`)
    else verified += 1
    continue
  }
  if (verifyOnly) {
    failures.push(`${item.name}@${item.version}: missing ${item.path}`)
    continue
  }
  try {
    const response = await fetch(item.url, { redirect: 'follow' })
    if (!response.ok) throw new Error(`HTTP ${response.status}`)
    const buffer = Buffer.from(await response.arrayBuffer())
    const error = validate(item, buffer)
    if (error) throw new Error(error)
    mkdirSync(dirname(destination), { recursive: true })
    const temporary = `${destination}.download-${process.pid}.tmp`
    writeFileSync(temporary, buffer)
    rmSync(destination, { force: true })
    renameSync(temporary, destination)
    downloaded += 1
  } catch (error) {
    failures.push(`${item.name}@${item.version}: ${error instanceof Error ? error.message : String(error)}`)
  }
}

const summary = { schema: 'pids-nexus/offline-hydration/v1', count: manifest.items.length, verified, downloaded, failures }
writeFileSync(resolve(root, 'reports/4.0/offline-hydration.json'), `${JSON.stringify(summary, null, 2)}\n`, 'utf8')
console.log(`OFFLINE_HYDRATE count=${summary.count} verified=${verified} downloaded=${downloaded} failed=${failures.length}`)
if (failures.length) {
  for (const failure of failures) console.error(`OFFLINE_HYDRATE_FAIL ${failure}`)
  process.exit(1)
}