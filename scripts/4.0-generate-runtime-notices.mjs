#!/usr/bin/env node
import fs from 'node:fs'
import path from 'node:path'

const root = process.cwd()
const sbom = JSON.parse(fs.readFileSync(path.join(root, 'manifests/runtime-sbom.json'), 'utf8'))
const counts = new Map()
for (const item of sbom.components) counts.set(item.license, (counts.get(item.license) || 0) + 1)
const unknown = sbom.components.filter((item) => item.license === 'NOASSERTION')
const lines = [
  '# Runtime Third-Party Notices · DSH 0.3.0-rc.4 / 4.0.0-dev12',
  '',
  `Generated from \`manifests/runtime-sbom.json\` on ${sbom.generated_at}.`,
  '',
  `- Runtime components: **${sbom.component_count}**`,
  `- Components without an SPDX license declaration or recognizable license file: **${unknown.length}**`,
  '- Full component/version inventory: `SBOM.json` / `manifests/runtime-sbom.json`.',
  '',
  '## License declaration counts',
  '',
  '| Declaration | Components |',
  '|---|---:|',
  ...[...counts.entries()].sort((a, b) => b[1] - a[1]).map(([license, count]) => `| ${license.replace(/\|/g, '\\|')} | ${count} |`),
  '',
  '## Components requiring manual license review',
  '',
  ...unknown.map((item) => `- \`${item.name}@${item.version}\``),
  '',
  'These entries are intentionally recorded as `NOASSERTION`; they must not be represented as license-cleared. Review upstream license files and commercial terms before redistribution or commercial use.',
  '',
  '## Preservation',
  '',
  'This notice supplements, and does not replace, the repository `LICENSE`, `NOTICE`, `THIRD_PARTY_NOTICES.md`, `THIRD-PARTY-NOTICES.md`, package licenses inside the runtime tree, or upstream DeepSeek Harness notices.',
  '',
]
fs.writeFileSync(path.join(root, 'THIRD_PARTY_NOTICES-runtime.md'), `${lines.join('\n')}\n`)
console.log(`RUNTIME_NOTICES components=${sbom.component_count} unknown=${unknown.length}`)