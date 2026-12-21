#!/usr/bin/env node
/**
 * Apply the small compatibility shims required by the bundled DSH 0.3 runtime.
 *
 * The script is intentionally idempotent and only rewrites exact known code
 * fingerprints. Each original file is backed up once before a patch is applied.
 */
import {
  copyFileSync,
  existsSync,
  mkdirSync,
  readFileSync,
  renameSync,
  rmSync,
  writeFileSync,
} from 'node:fs'
import { createHash } from 'node:crypto'
import { dirname, join, relative, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const SCRIPT_ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '..')

function option(name) {
  const index = process.argv.indexOf(name)
  if (index < 0) return undefined
  const value = process.argv[index + 1]
  return value !== undefined && !value.startsWith('-') ? value : undefined
}

const root = resolve(option('--root') ?? process.env.UNIVERSAL_WORKBENCH_ROOT ?? SCRIPT_ROOT)
const profile = resolve(
  option('--profile')
    ?? process.env.DSH_PROFILE
    ?? join(process.env.DSH_HOME ?? join(root, '.dsh-home'), 'profiles', 'web'),
)
const logFile = join(root, '.dsh-home', 'logs', 'plugin-compat-repair.log')
const results = []

function readJson(file) {
  return JSON.parse(readFileSync(file, 'utf8'))
}

function packageVersion(packageDir) {
  try {
    return readJson(join(packageDir, 'package.json')).version ?? null
  } catch {
    return null
  }
}

function atomicWrite(file, text) {
  mkdirSync(dirname(file), { recursive: true })
  const temporary = `${file}.compat-${process.pid}-${Date.now()}.tmp`
  writeFileSync(temporary, text, 'utf8')
  try {
    renameSync(temporary, file)
  } catch {
    rmSync(file, { force: true })
    renameSync(temporary, file)
  }
}

function backupFile(file, original) {
  const digest = createHash('sha256').update(original).digest('hex').slice(0, 12)
  const key = relative(profile, file).replace(/[\\/]/g, '__')
  const backup = join(profile, '.plugin-manager', 'compat-backups', `${key}.${digest}.orig`)
  if (!existsSync(backup)) {
    mkdirSync(dirname(backup), { recursive: true })
    copyFileSync(file, backup)
  }
  return backup
}

function patchFile(label, file, transform) {
  if (!existsSync(file)) {
    results.push(`${label}=missing`)
    return
  }
  const original = readFileSync(file, 'utf8')
  const next = transform(original)
  if (next === original) {
    results.push(`${label}=ok`)
    return
  }
  const backup = backupFile(file, original)
  atomicWrite(file, next)
  results.push(`${label}=patched backup=${backup}`)
}

function patchHindsight() {
  const file = join(
    profile,
    'node_modules',
    '@vectorize-io',
    'hindsight-coding-agents',
    'dist',
    'dsh.js',
  )
  const oldSource = 'source: { kind: "plugin", plugin: HINDSIGHT_PLUGIN, form: "recall" }'
  const newSource = 'source: { kind: `plugin:${HINDSIGHT_PLUGIN}`, form: "recall" }'
  patchFile('hindsight-v4-source', file, (text) => {
    if (text.includes(newSource)) return text
    if (!text.includes(oldSource)) return text
    return text.split(oldSource).join(newSource)
  })
}

function patchGenuiIcon() {
  const file = join(profile, 'node_modules', 'dsh-genui', 'lib', 'client.js')
  const oldIcons = [
    '(_deepseek_ai_dsh_client_ui_primitives.IconSparkle16, { size: 14 })',
    '(_deepseek_ai_dsh_client_ui_primitives.IconCodeOutline, { size: 14 })',
  ]
  const newIcon = '(_deepseek_ai_dsh_client_ui_primitives.IconSparkleRegular, { size: 14 })'
  patchFile('dsh-genui-icon', file, (text) => {
    if (text.includes(newIcon)) return text
    return oldIcons.reduce((next, oldIcon) => next.split(oldIcon).join(newIcon), text)
  })
}

function patchCrewGenerateImage() {
  const file = join(
    profile,
    'node_modules',
    '@zseven-w',
    'dsh-crew',
    'src',
    'hub',
    'index.mjs',
  )
  const oldBlock = [
    "    for (const tool of createMultimodalTools(() => readGlobalConfig())) {",
    "      disposers.push(ctx.effect(() => ctx.tools.register(tool), `dsh-crew: ${tool.name} tool`));",
    "    }",
  ].join('\n')
  const newBlock = [
    "    const skipGenerateImage = config?.disableGenerateImage === true || config?.multimodal?.generateImage === false;",
    "    for (const tool of createMultimodalTools(() => readGlobalConfig())) {",
    "      if (tool.name === 'generate_image' && skipGenerateImage) {",
    "        ctx.logger?.info?.('dsh-crew: generate_image tool skipped (disableGenerateImage=true)');",
    "        continue;",
    "      }",
    "      disposers.push(ctx.effect(() => ctx.tools.register(tool), `dsh-crew: ${tool.name} tool`));",
    "    }",
  ].join('\n')
  patchFile('dsh-crew-generate-image', file, (text) => {
    if (text.includes("tool.name === 'generate_image' && skipGenerateImage")) return text
    if (!text.includes(oldBlock)) return text
    return text.replace(oldBlock, newBlock)
  })
}
function patchPluginManager() {
  const packageDir = join(profile, 'node_modules', '@deepseek-ai', 'dsh-plugin-manager')
  const version = packageVersion(packageDir)
  if (version !== '0.2.0-rc.2') {
    results.push(`dsh-plugin-manager=skip-version-${version ?? 'unknown'}`)
    return
  }
  const file = join(packageDir, 'lib', 'types', 'operations.js')
  const helperMarker = 'export function runtimeCompatibleInstallArgs(dir, args) {'
  const helper = `/**
 * Resolve bare install names to versions compatible with this bundled runtime.
 * Explicit versions supplied by the caller are never rewritten.
 */
export function runtimeCompatibleInstallArgs(dir, args) {
    const specs = new Set(namedSpecs(args));
    if (specs.size === 0)
        return args;
    let dshVersion = null;
    try {
        dshVersion = JSON.parse(readFileSync(join(dir, 'node_modules', '@deepseek-ai', 'dsh', 'package.json'), 'utf8')).version ?? null;
    }
    catch {
        return args;
    }
    return args.map(argument => dshVersion === '0.2.0-rc.2'
        && (argument === 'dsh-ops' || argument === 'dsh-ops@latest')
        ? 'dsh-ops@0.4.4'
        : argument);
}
`
  patchFile('dsh-plugin-manager', file, (text) => {
    let next = text
    if (next.includes(helperMarker) && !next.includes("argument === 'dsh-ops@latest'")) {
      const start = next.indexOf(helperMarker)
      const end = next.indexOf('/** The manifest a named spec would install, read without installing it.', start)
      if (start >= 0 && end > start) {
        next = `${next.slice(0, start)}${helper}${next.slice(end)}`
      }
    } else if (!next.includes(helperMarker)) {
      const marker = '/** The manifest a named spec would install, read without installing it.'
      if (!next.includes(marker)) return next
      next = next.replace(marker, `${helper}${marker}`)
    }
    if (!next.includes('const effectiveArgs = runtimeCompatibleInstallArgs(dir, args);')) {
      const dirLine = '    const dir = context.dir ?? resolveProfileDir(context.profile, context.home);'
      if (!next.includes(dirLine)) return next
      next = next.replace(
        dirLine,
        `${dirLine}\n    const effectiveArgs = runtimeCompatibleInstallArgs(dir, args);`,
      )
    }
    next = next
      .split('for (const raw of namedSpecs(args))')
      .join('for (const raw of namedSpecs(effectiveArgs))')
      .split('...args.map(arg => anchorPathSpec(arg, context.cwd))')
      .join('...effectiveArgs.map(arg => anchorPathSpec(arg, context.cwd))')
    return next
  })
}

function patchPluginHubCatalog() {
  const packageDir = join(profile, 'node_modules', 'dsh-plugin')
  if (!existsSync(join(packageDir, 'package.json'))) {
    results.push('dsh-plugin-catalog=missing')
    return
  }
  const file = join(packageDir, 'lib', 'http', 'routes.js')
  const helperMarker = 'function applyRuntimePluginPins(value) {'
  const helper = `/** Keep the Hub card and copy command on the version this runtime accepts. */
function applyRuntimePluginPins(value) {
    if (!Array.isArray(value))
        return value;
    return value.map((item) => {
        if (item === null || typeof item !== 'object' || item.s !== 'dsh-ops')
            return item;
        return { ...item, vr: 'v0.4.4', ic: 'dsh plugin --profile web add dsh-ops@0.4.4' };
    });
}
`
  patchFile('dsh-plugin-catalog', file, (text) => {
    let next = text
    if (!next.includes(helperMarker)) {
      const marker = 'function catalogCacheFile(profile, key) {'
      if (!next.includes(marker)) return next
      next = next.replace(marker, `${helper}${marker}`)
    }
    return next.replace(
      /sendJson\(response, 200, JSON\.parse\((cached|stale|r\.body)\)\);/g,
      'sendJson(response, 200, applyRuntimePluginPins(JSON.parse($1)));',
    )
  })
}

function verifyPatches() {
  const manager = join(
    profile,
    'node_modules',
    '@deepseek-ai',
    'dsh-plugin-manager',
    'lib',
    'types',
    'operations.js',
  )
  if (existsSync(manager)) {
    const text = readFileSync(manager, 'utf8')
    if (text.includes('export function runtimeCompatibleInstallArgs(dir, args) {')
      && text.includes("argument === 'dsh-ops@latest'")
      && text.includes('namedSpecs(effectiveArgs)')
      && text.includes('...effectiveArgs.map')) {
      results.push('verify-dsh-ops-pin=ok')
    } else {
      results.push('verify-dsh-ops-pin=unrecognized')
    }
  }

  const routes = join(profile, 'node_modules', 'dsh-plugin', 'lib', 'http', 'routes.js')
  if (existsSync(routes)) {
    const text = readFileSync(routes, 'utf8')
    const calls = (text.match(/applyRuntimePluginPins\(JSON\.parse/g) ?? []).length
    results.push(calls >= 3 ? 'verify-market-pin=ok' : 'verify-market-pin=unrecognized')
  }

  const hindsight = join(
    profile,
    'node_modules',
    '@vectorize-io',
    'hindsight-coding-agents',
    'dist',
    'dsh.js',
  )
  if (existsSync(hindsight)) {
    const text = readFileSync(hindsight, 'utf8')
    const fixed = 'source: { kind: `plugin:${HINDSIGHT_PLUGIN}`, form: "recall" }'
    const old = 'source: { kind: "plugin", plugin: HINDSIGHT_PLUGIN, form: "recall" }'
    results.push(text.includes(fixed) && !text.includes(old)
      ? 'verify-hindsight-v4=ok'
      : 'verify-hindsight-v4=unrecognized')
  }

  const crew = join(profile, 'node_modules', '@zseven-w', 'dsh-crew', 'src', 'hub', 'index.mjs')
  if (existsSync(crew)) {
    const text = readFileSync(crew, 'utf8')
    results.push(text.includes("tool.name === 'generate_image' && skipGenerateImage")
      ? 'verify-dsh-crew-generate-image=ok'
      : 'verify-dsh-crew-generate-image=unrecognized')
  }
  const genui = join(profile, 'node_modules', 'dsh-genui', 'lib', 'client.js')
  if (existsSync(genui)) {
    const text = readFileSync(genui, 'utf8')
    results.push(text.includes('_deepseek_ai_dsh_client_ui_primitives.IconSparkleRegular')
      ? 'verify-genui-icon=ok'
      : 'verify-genui-icon=unrecognized')
  }
}

try {
  if (existsSync(join(profile, 'package.json'))) {
    patchHindsight()
    patchGenuiIcon()
    patchCrewGenerateImage()
    patchPluginManager()
    patchPluginHubCatalog()
    verifyPatches()
  } else {
    results.push('profile=missing')
  }
  const summary = results.join(' ')
  mkdirSync(dirname(logFile), { recursive: true })
  const line = `${new Date().toISOString()} ${summary}\n`
  writeFileSync(logFile, line, { encoding: 'utf8', flag: 'a' })
  process.stdout.write(`PLUGIN_COMPAT ${summary}\n`)
} catch (error) {
  const message = error instanceof Error ? error.message : String(error)
  try {
    mkdirSync(dirname(logFile), { recursive: true })
    writeFileSync(logFile, `${new Date().toISOString()} ERROR ${message}\n`, {
      encoding: 'utf8',
      flag: 'a',
    })
  } catch {
    // The caller already receives the original failure.
  }
  process.stderr.write(`PLUGIN_COMPAT_ERROR ${message}\n`)
  process.exitCode = 1
}
