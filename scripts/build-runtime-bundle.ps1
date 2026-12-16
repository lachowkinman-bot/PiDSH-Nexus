$ErrorActionPreference = 'Stop'
$root = (Get-Item $PSScriptRoot).Parent.FullName
Set-Location $root
function Write-Utf8NoBom([string]$Path, [string]$Text) {
  $encoding = New-Object System.Text.UTF8Encoding($false)
  [IO.File]::WriteAllText($Path, $Text, $encoding)
}

# Use bundled portable Node (elevated/minimal PATH sessions may lack node; measured 2026-09-30)
$portable = Join-Path $root 'offline/node/node-v24.21.0-win-x64'
if (Test-Path (Join-Path $portable 'node.exe')) { $env:PATH = "$portable;$env:PATH" }

# 0) 由固定清单生成 package.json（缺离线 tar 包即失败，不静默降级）
node scripts/gen-runtime-manifest.mjs
if ($LASTEXITCODE -ne 0) { throw "生成 runtime 清单失败 exit=$LASTEXITCODE" }

function Assert-UnderRoot([string]$Path, [string]$Label) {
  $resolved = [IO.Path]::GetFullPath($Path)
  $prefix = [IO.Path]::GetFullPath($root + [IO.Path]::DirectorySeparatorChar)
  if (-not $resolved.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) {
    throw "$Label 越出项目根：$resolved"
  }
  return $resolved
}

$runtime = Assert-UnderRoot (Join-Path $root '.work/runtime-web') 'runtime-web'
$stage = Assert-UnderRoot (Join-Path $root '.work/runtime-stage') 'runtime-stage'
$archive = Assert-UnderRoot (Join-Path $root 'offline-3.0/runtime-web.zip') 'runtime archive'

if (-not (Test-Path (Join-Path $runtime 'package.json'))) {
  throw "缺少 runtime package.json：$runtime"
}
Copy-Item -LiteralPath (Join-Path $root 'manifests/runtime-web.package.json') -Destination (Join-Path $runtime 'package.json') -Force
Copy-Item -LiteralPath (Join-Path $root 'templates/runtime/npmrc') -Destination (Join-Path $runtime '.npmrc') -Force
$runtimePackageLock = Join-Path $runtime 'package-lock.json'
if (Test-Path -LiteralPath $runtimePackageLock) {
  Remove-Item -LiteralPath $runtimePackageLock -Force
}

Push-Location $runtime
try {
  $runtimeNodeModules = Join-Path $runtime 'node_modules'
  if (Test-Path -LiteralPath $runtimeNodeModules) {
    Remove-Item -LiteralPath $runtimeNodeModules -Recurse -Force
  }
  $pnpm = Join-Path $portable 'pnpm.cmd'
  if (-not (Test-Path -LiteralPath $pnpm)) { throw "缺少便携 pnpm：$pnpm" }
  & $pnpm install --prod --ignore-scripts --no-frozen-lockfile --config.auto-install-peers=false --config.strict-peer-dependencies=false --registry=https://registry.npmjs.org
  $pnpmExit = $LASTEXITCODE
} finally {
  Pop-Location
}
if ($pnpmExit -ne 0) { throw "pnpm install 失败 exit=$pnpmExit" }

$pluginSource = Join-Path $root 'workbench-ui-plugin'
$pluginTarget = Join-Path $runtime 'node_modules/@workbench/client-ui'
New-Item -ItemType Directory -Force -Path $pluginTarget | Out-Null
& robocopy $pluginSource $pluginTarget /MIR /XD node_modules /NFL /NDL /NJH /NJS /NP | Out-Null
$copyExit = $LASTEXITCODE
if ($copyExit -ge 8) { throw "复制工作台插件失败 robocopy=$copyExit" }

$runtimePackage = Get-Content -LiteralPath (Join-Path $runtime 'package.json') -Raw | ConvertFrom-Json
$missingDependencies = foreach ($name in $runtimePackage.dependencies.PSObject.Properties.Name) {
  $packageJson = Join-Path $runtime "node_modules/$name/package.json"
  if (-not (Test-Path -LiteralPath $packageJson)) { $name }
}
if ($missingDependencies) {
  throw "runtime 缺已声明依赖：$($missingDependencies -join ', ')"
}
$modulesYaml = Get-Content -LiteralPath (Join-Path $runtime 'node_modules/.modules.yaml') -Raw
$modulesState = $modulesYaml | ConvertFrom-Json
if ($modulesState.nodeLinker -ne 'hoisted') {
  throw "runtime nodeLinker 不是 hoisted"
}

if (Test-Path $stage) {
  $resolved = [IO.Path]::GetFullPath($stage)
  if ($resolved -ne [IO.Path]::GetFullPath((Join-Path $root '.work/runtime-stage'))) {
    throw "拒绝清理非预期目录：$resolved"
  }
  Remove-Item -LiteralPath $stage -Recurse -Force
}
$profileStage = Join-Path $stage 'profiles/web'
New-Item -ItemType Directory -Force -Path $profileStage | Out-Null

Copy-Item -LiteralPath (Join-Path $runtime 'package.json') -Destination $profileStage -Force
if (Test-Path (Join-Path $runtime 'pnpm-lock.yaml')) {
  Copy-Item -LiteralPath (Join-Path $runtime 'pnpm-lock.yaml') -Destination $profileStage -Force
}
# 出厂 profile patch：预置「内测声明已确认」（升级时由 ensure_runtime 合并保留）
Copy-Item -LiteralPath (Join-Path $root 'templates/runtime/cordis.patch.yml') -Destination (Join-Path $profileStage 'cordis.patch.yml') -Force
Copy-Item -LiteralPath (Join-Path $root 'templates/runtime/npmrc') -Destination (Join-Path $profileStage '.npmrc') -Force
# 出厂版本豁免：@shaoshi/dshscan 在 0.1.7-rc.2 上按 R6 实测结论放行（否则启动时被版本护栏跳过）
Copy-Item -LiteralPath (Join-Path $root 'templates/runtime/compatibility.json') -Destination (Join-Path $profileStage 'compatibility.json') -Force
& robocopy (Join-Path $runtime 'node_modules') (Join-Path $profileStage 'node_modules') /E /NFL /NDL /NJH /NJS /NP | Out-Null
$copyExit = $LASTEXITCODE
if ($copyExit -ge 8) { throw "复制 runtime node_modules 失败 robocopy=$copyExit" }

$offlineStage = Join-Path $stage 'offline'
foreach ($name in @('npm', 'catalog', 'engines')) {
  $source = Join-Path $root "offline/$name"
  $target = Join-Path $offlineStage $name
  if (-not (Test-Path -LiteralPath $source)) { throw "缺少离线依赖目录：$source" }
  New-Item -ItemType Directory -Force -Path $target | Out-Null
  & robocopy $source $target /E /NFL /NDL /NJH /NJS /NP | Out-Null
  if ($LASTEXITCODE -ge 8) { throw "复制 offline/$name 失败 robocopy=$LASTEXITCODE" }
}

$buildFiles = @(
  (Join-Path $root 'workbench-ui-plugin/package.json'),
  (Join-Path $root 'workbench-ui-plugin/lib/index.js'),
  (Join-Path $root 'workbench-ui-plugin/lib/client.js'),
  (Join-Path $root 'workbench-ui-plugin/lib/client-v4.js'),
  (Join-Path $root 'workbench-ui-plugin/lib/platform.mjs'),
  (Join-Path $root 'workbench-ui-plugin/lib/delivery-service.cjs'),
  (Join-Path $root 'manifests/strategy-model.json'),
  (Join-Path $root 'manifests/shell-module-actions.json'),
  (Join-Path $root 'manifests/runtime-web.package.json'),
  (Join-Path $root 'manifests/runtime-bundles.json'),
  (Join-Path $root 'manifests/runtime-capabilities.json'),
  (Join-Path $root 'manifests/business-rules.json'),
  (Join-Path $root 'manifests/benchmark-mapping.json'),
  (Join-Path $root 'manifests/lineage.json'),
  (Join-Path $root 'manifests/cross-domain-events.json'),
  (Join-Path $root 'manifests/dictionaries/term-dictionary.json'),
  (Join-Path $root 'manifests/workflow-tests/index.json'),
  (Join-Path $root 'templates/runtime/cordis.patch.yml'),
  (Join-Path $root 'templates/runtime/npmrc'),
  (Join-Path $root 'templates/runtime/compatibility.json'),
  (Join-Path $root 'offline/npm/SHA256SUMS.txt'),
  (Join-Path $root 'offline/engines/SHA256SUMS.txt')
)
$buildFiles += Get-ChildItem -LiteralPath (Join-Path $root 'manifests/domain-work-design') -File | Select-Object -ExpandProperty FullName
$buildFiles += Get-ChildItem -LiteralPath (Join-Path $root 'manifests/workflow-contracts') -File | Select-Object -ExpandProperty FullName
$buildFiles += Get-ChildItem -LiteralPath (Join-Path $root 'manifests/typedict') -File | Select-Object -ExpandProperty FullName
$buildFiles += Get-ChildItem -LiteralPath (Join-Path $root 'manifests/schema') -File | Select-Object -ExpandProperty FullName
$buildFiles += (Join-Path $root 'manifests/benchmark-sources.json')
$fingerprint = ($buildFiles | ForEach-Object {
  "$_`n$((Get-FileHash -Algorithm SHA256 -LiteralPath $_).Hash)"
}) -join "`n"
$sha = [System.Security.Cryptography.SHA256]::Create()
$buildId = ([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($fingerprint)))).Replace('-','').ToLowerInvariant()
$marker = [ordered]@{
  build_id = $buildId
  built_at = (Get-Date).ToUniversalTime().ToString('o')
  plugin_version = ([IO.File]::ReadAllText((Join-Path $root 'workbench-ui-plugin/package.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json).version
  dsh_version = ([IO.File]::ReadAllText((Join-Path $runtime 'node_modules/@deepseek-ai/dsh/package.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json).version
}
Write-Utf8NoBom (Join-Path $profileStage 'runtime-build.json') ($marker | ConvertTo-Json)
Set-Content -Encoding ASCII (Join-Path $root 'offline-3.0/runtime-web.build-id') $buildId

New-Item -ItemType Directory -Force -Path (Split-Path $archive) | Out-Null
if (Test-Path $archive) { Remove-Item -LiteralPath $archive -Force }
& tar.exe -a -c -f $archive -C $stage profiles offline
if ($LASTEXITCODE -ne 0) { throw "runtime zip 构建失败 exit=$LASTEXITCODE" }

$entry = Join-Path $stage 'profiles/web/node_modules/@deepseek-ai/dsh/lib/bin.js'
$plugin = Join-Path $stage 'profiles/web/node_modules/@workbench/client-ui/package.json'
$bootPeer = Join-Path $stage 'profiles/web/node_modules/@deepseek-ai/cordis-plugin-group/package.json'
if (-not (Test-Path $entry)) { throw "runtime 缺 DSH 引擎：$entry" }
if (-not (Test-Path $bootPeer)) { throw "runtime 缺 DSH 引导 peer：$bootPeer" }
if (-not (Test-Path $plugin)) { throw "runtime 缺工作台插件：$plugin" }
$engine = Join-Path $stage 'offline/engines/deepseek-ai-dsh-0.2.0-rc.2.tgz'
if (-not (Test-Path $engine)) { throw "runtime 缺离线 DSH 引擎：$engine" }

$hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $archive).Hash
$bytes = (Get-Item -LiteralPath $archive).Length
Write-Host "RUNTIME_BUNDLE_OK $archive bytes=$bytes sha256=$hash"
Write-Host "RUNTIME_BUILD_ID $buildId"
