#!/usr/bin/env node
import fs from 'node:fs'
import path from 'node:path'

const root = process.cwd()
const targets = process.argv.slice(2).map((item) => path.resolve(root, item))
if (!targets.length) targets.push(path.join(root, 'reports/4.0'), path.join(root, 'reports/shell-audit'))

function clean(value) {
  if (typeof value === 'string') {
    return value
      .replace(/[A-Za-z]:[\\/]+Users[\\/]+[^\\/\s"\r\n]+(?:[\\/]+AppData[\\/]+Local[\\/]+Temp[\\/]+[^\\/\s"\r\n]+)?/g, '[USER_PATH]')
      .replace(/[A-Za-z]:[\\/]+Pi_DSH_workplace[\\/]+universal-workbench-[^\\/\s"\r\n]+/g, '[SOURCE_ROOT]')
      .replace(/cookie:\s*[^\r\n]+/gi, 'cookie: [REDACTED]')
      .replace(/dsh-auth-[A-Za-z0-9._-]+=[^;\s"']+/g, 'dsh-auth=[REDACTED]')
      .replace(/token=(?!\*\*\*)[^&\s"']+/gi, 'token=***')
      .replace(/Bearer\s+[A-Za-z0-9._~-]+/gi, 'Bearer ***')
  }
  if (Array.isArray(value)) return value.map(clean)
  if (value && typeof value === 'object') {
    for (const [key, child] of Object.entries(value)) value[key] = clean(child)
  }
  return value
}

let changed = 0
for (const target of targets) {
  if (!fs.existsSync(target)) continue
  const stat = fs.statSync(target)
  const files = stat.isDirectory()
    ? fs.readdirSync(target).filter((name) => name.endsWith('.json')).map((name) => path.join(target, name))
    : [target]
  for (const file of files) {
    if (!file.endsWith('.json')) continue
    const before = fs.readFileSync(file, 'utf8')
    try {
      const parsed = clean(JSON.parse(before))
      const after = `${JSON.stringify(parsed, null, 2)}\n`
      if (after !== before) {
        fs.writeFileSync(file, after)
        changed += 1
      }
    } catch {
      // Non-JSON artifacts are never rewritten.
    }
  }
}
console.log(`EVIDENCE_SANITIZE changed=${changed}`)