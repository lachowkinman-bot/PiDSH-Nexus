$ErrorActionPreference = 'Stop'
$root = (Get-Item $PSScriptRoot).Parent.FullName
Set-Location $root

function Write-Utf8NoBom([string]$Path, [string]$Text) {
  [IO.File]::WriteAllText($Path, $Text, (New-Object Text.UTF8Encoding($false)))
}
function Assert-UnderRoot([string]$Path, [string]$Label) {
  $resolved = [IO.Path]::GetFullPath($Path)
  $prefix = [IO.Path]::GetFullPath($root + [IO.Path]::DirectorySeparatorChar)
  if (-not $resolved.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) {
    throw "$Label 越出项目根：$resolved"
  }
  return $resolved
}
function Remove-WorkDirectory([string]$Path, [string]$Label) {
  $resolved = Assert-UnderRoot $Path $Label
  $work = Assert-UnderRoot (Join-Path $root '.work') '.work'
  if (-not $resolved.StartsWith($work + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
    throw "拒绝清理非 .work 目录：$resolved"
  }
  if (Test-Path -LiteralPath $resolved) {
    Get-ChildItem -LiteralPath $resolved -Recurse -Force -ErrorAction SilentlyContinue | ForEach-Object {
      if ($_.Attributes -band [IO.FileAttributes]::ReadOnly) { $_.Attributes = $_.Attributes -bxor [IO.FileAttributes]::ReadOnly }
    }
    Remove-Item -LiteralPath $resolved -Recurse -Force
  }
  New-Item -ItemType Directory -Force -Path $resolved | Out-Null
  return $resolved
}

$lock = Get-Content -Raw -LiteralPath (Join-Path $root 'manifests/runtime-upgrade.lock.json') | ConvertFrom-Json
$nodeDir = Assert-UnderRoot (Join-Path $root $lock.toolchain.node.directory) '便携 Node'
$node = Join-Path $nodeDir 'node.exe'
$pnpm = Join-Path $nodeDir 'node_modules/pnpm/bin/pnpm.cjs'
if (-not (Test-Path -LiteralPath $node)) { throw "缺少锁定 Node $($lock.toolchain.node.version)：$node" }
if (-not (Test-Path -LiteralPath $pnpm)) { throw "缺少锁定 pnpm $($lock.toolchain.pnpm.version)：$pnpm" }
$actualNode = (& $node --version).Trim().TrimStart('v')
if ($actualNode -ne $lock.toolchain.node.version) { throw "Node 版本不符：expected=$($lock.toolchain.node.version) actual=$actualNode" }
$actualPnpm = (& $node $pnpm --version).Trim()
if ($actualPnpm -ne $lock.toolchain.pnpm.version) { throw "pnpm 版本不符：expected=$($lock.toolchain.pnpm.version) actual=$actualPnpm" }
$env:PATH = "$nodeDir;$env:PATH"

$engine = Assert-UnderRoot (Join-Path $root $lock.engine.tarball) 'DSH 引擎'
if (-not (Test-Path -LiteralPath $engine)) { throw "缺少锁定 DSH 引擎：$engine" }
$engineHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $engine).Hash.ToLowerInvariant()
if ($engineHash -ne $lock.engine.sha256) { throw "DSH 引擎 SHA256 不符：$engineHash" }

& $node (Join-Path $root 'scripts/hydrate-offline-dependencies.mjs') --verify-only
if ($LASTEXITCODE -ne 0) { throw "离线依赖校验失败 exit=$LASTEXITCODE" }

$runtime = Remove-WorkDirectory (Join-Path $root '.work/runtime-web') 'runtime-web'
Copy-Item -LiteralPath (Join-Path $root $lock.runtime.manifest) -Destination (Join-Path $runtime 'package.json') -Force
Copy-Item -LiteralPath (Join-Path $root $lock.runtime.lockfile) -Destination (Join-Path $runtime 'pnpm-lock.yaml') -Force
Copy-Item -LiteralPath (Join-Path $root 'templates/runtime/npmrc') -Destination (Join-Path $runtime '.npmrc') -Force
Copy-Item -LiteralPath (Join-Path $root 'templates/runtime/pnpmfile.cjs') -Destination (Join-Path $runtime '.pnpmfile.cjs') -Force
Push-Location $runtime
try {
  & $node $pnpm install --prod --ignore-scripts --frozen-lockfile --prefer-offline --config.node-linker=hoisted --config.auto-install-peers=false --config.strict-peer-dependencies=false --registry=https://registry.npmjs.org/
  $pnpmExit = $LASTEXITCODE
} finally { Pop-Location }
if ($pnpmExit -ne 0) { throw "pnpm 冻结安装失败 exit=$pnpmExit" }

$runtimePackage = Get-Content -Raw -LiteralPath (Join-Path $runtime 'package.json') | ConvertFrom-Json
$missing = @()
foreach ($name in $runtimePackage.dependencies.PSObject.Properties.Name) {
  $packageJson = Join-Path $runtime ("node_modules/" + ($name.Replace('/', '\')) + '/package.json')
  if (-not (Test-Path -LiteralPath $packageJson)) { $missing += $name }
}
if ($missing.Count) { throw "runtime 缺声明依赖：$($missing -join ', ')" }
$modulesText = Get-Content -Raw -LiteralPath (Join-Path $runtime 'node_modules/.modules.yaml')
$modulesState = $modulesText | ConvertFrom-Json
if ($modulesState.nodeLinker -ne 'hoisted') { throw 'runtime nodeLinker 不是 hoisted' }
$dshPackage = Get-Content -Raw -LiteralPath (Join-Path $runtime 'node_modules/@deepseek-ai/dsh/package.json') | ConvertFrom-Json
if ($dshPackage.version -ne $lock.engine.version) { throw "runtime DSH 版本不符：$($dshPackage.version)" }
$cuaPackage = Join-Path $runtime 'node_modules/@deepseek-ai/dsh-cua/package.json'
if (-not (Test-Path -LiteralPath $cuaPackage)) { throw 'runtime 缺少 DSH rc.4 内置 CUA' }

$stage = Remove-WorkDirectory (Join-Path $root '.work/runtime-stage') 'runtime-stage'
$profileStage = Join-Path $stage 'profiles/web'
New-Item -ItemType Directory -Force -Path $profileStage | Out-Null
Copy-Item -LiteralPath (Join-Path $runtime 'package.json') -Destination $profileStage -Force
Copy-Item -LiteralPath (Join-Path $runtime 'pnpm-lock.yaml') -Destination $profileStage -Force
Copy-Item -LiteralPath (Join-Path $root 'templates/runtime/cordis.patch.yml') -Destination (Join-Path $profileStage 'cordis.patch.yml') -Force
Copy-Item -LiteralPath (Join-Path $root 'templates/runtime/npmrc') -Destination (Join-Path $profileStage '.npmrc') -Force
Copy-Item -LiteralPath (Join-Path $root 'templates/runtime/pnpmfile.cjs') -Destination (Join-Path $profileStage '.pnpmfile.cjs') -Force
Copy-Item -LiteralPath (Join-Path $root 'templates/runtime/compatibility.json') -Destination (Join-Path $profileStage 'compatibility.json') -Force
& robocopy (Join-Path $runtime 'node_modules') (Join-Path $profileStage 'node_modules') /E /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { throw "复制 runtime node_modules 失败 robocopy=$LASTEXITCODE" }
$offlineManifest = Get-Content -Raw -LiteralPath (Join-Path $root $lock.runtime.offlineDependencies) | ConvertFrom-Json
foreach ($item in $offlineManifest.items) {
  $source = Assert-UnderRoot (Join-Path $root $item.path) $item.path
  if (-not (Test-Path -LiteralPath $source)) { throw "缺少离线依赖：$source" }
  $target = Join-Path $stage $item.path
  New-Item -ItemType Directory -Force -Path (Split-Path $target) | Out-Null
  Copy-Item -LiteralPath $source -Destination $target -Force
}

& $node (Join-Path $root 'scripts/repair-profile-plugins.mjs') --root $root --profile $profileStage
if ($LASTEXITCODE -ne 0) { throw "应用插件兼容补丁失败 exit=$LASTEXITCODE" }

$fingerprintFiles = @(
  'manifests/runtime-upgrade.lock.json',
  $lock.runtime.manifest,
  $lock.runtime.lockfile,
  'templates/runtime/cordis.patch.yml',
  'templates/runtime/compatibility.json',
  'templates/runtime/npmrc',
  'templates/runtime/pnpmfile.cjs',
  'workbench-ui-plugin/package.json',
  'workbench-ui-plugin/lib/index.js',
  'workbench-ui-plugin/lib/client-v4.js',
  'workbench-ui-plugin/lib/platform.mjs',
  'workbench-ui-plugin/lib/delivery-service.cjs',
  'scripts/repair-profile-plugins.mjs'
)
$fingerprint = ($fingerprintFiles | ForEach-Object {
  "$_`n$((Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $root $_)).Hash)"
}) -join "`n"
$sha = [Security.Cryptography.SHA256]::Create()
$buildId = ([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($fingerprint)))).Replace('-','').ToLowerInvariant()
$marker = [ordered]@{
  schema = 'pids-nexus/runtime-build/v2'
  build_id = $buildId
  built_at = (Get-Date).ToUniversalTime().ToString('o')
  plugin_version = ([IO.File]::ReadAllText((Join-Path $root 'workbench-ui-plugin/package.json')) | ConvertFrom-Json).version
  dsh_version = $lock.engine.version
  cordis_version = $lock.toolchain.cordis
  node_version = $lock.toolchain.node.version
  upstream_commit = $lock.engine.upstreamCommit
}
Write-Utf8NoBom (Join-Path $profileStage 'runtime-build.json') ($marker | ConvertTo-Json)
New-Item -ItemType Directory -Force -Path (Join-Path $root 'offline-3.0') | Out-Null
Set-Content -Encoding ASCII (Join-Path $root 'offline-3.0/runtime-web.build-id') $buildId

$archive = Assert-UnderRoot (Join-Path $root $lock.runtime.archive) 'runtime archive'
New-Item -ItemType Directory -Force -Path (Split-Path $archive) | Out-Null
if (Test-Path -LiteralPath $archive) { Remove-Item -LiteralPath $archive -Force }
& tar.exe -a -c -f $archive -C $stage profiles offline
if ($LASTEXITCODE -ne 0) { throw "runtime zip 构建失败 exit=$LASTEXITCODE" }

$checks = @(
  'profiles/web/node_modules/@deepseek-ai/dsh/lib/bin.js',
  'profiles/web/node_modules/@deepseek-ai/dsh-cua/package.json',
  'profiles/web/node_modules/@workbench/client-ui/package.json',
  'profiles/web/node_modules/@deepseek-ai/cordis-plugin-group/package.json',
  'profiles/web/runtime-build.json',
  'offline/engines/deepseek-ai-dsh-0.3.0-rc.4.tgz'
)
foreach ($relative in $checks) {
  if (-not (Test-Path -LiteralPath (Join-Path $stage $relative))) { throw "runtime 缺少关键文件：$relative" }
}
$hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $archive).Hash
$bytes = (Get-Item -LiteralPath $archive).Length
Write-Host "RUNTIME_BUNDLE_OK $archive bytes=$bytes sha256=$hash"
Write-Host "RUNTIME_BUILD_ID $buildId DSH=$($lock.engine.version) NODE=$($lock.toolchain.node.version)"
