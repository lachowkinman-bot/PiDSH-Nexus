[CmdletBinding()]
param(
  [switch]$HydrateOnly,
  [switch]$Offline
)

$ErrorActionPreference = 'Stop'
$root = (Get-Item $PSScriptRoot).Parent.FullName
Set-Location $root
$lock = Get-Content -Raw -LiteralPath (Join-Path $root 'manifests/runtime-upgrade.lock.json') | ConvertFrom-Json

function Assert-UnderRoot([string]$Path) {
  $resolved = [IO.Path]::GetFullPath($Path)
  $prefix = [IO.Path]::GetFullPath($root + [IO.Path]::DirectorySeparatorChar)
  if (-not $resolved.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) { throw "路径越出项目根：$resolved" }
  return $resolved
}
function Get-VerifiedDownload([string]$Url, [string]$Destination, [string]$Sha256, [string]$Label) {
  $destinationPath = Assert-UnderRoot $Destination
  if (Test-Path -LiteralPath $destinationPath) {
    $existing = (Get-FileHash -Algorithm SHA256 -LiteralPath $destinationPath).Hash.ToLowerInvariant()
    if ($existing -ne $Sha256) { throw "$Label 校验失败：$existing" }
    return
  }
  if ($Offline) { throw "$Label 缺失且已指定 -Offline：$destinationPath" }
  New-Item -ItemType Directory -Force -Path (Split-Path $destinationPath) | Out-Null
  $temporary = "$destinationPath.download-$PID.tmp"
  Invoke-WebRequest -Uri $Url -OutFile $temporary -UseBasicParsing
  $actual = (Get-FileHash -Algorithm SHA256 -LiteralPath $temporary).Hash.ToLowerInvariant()
  if ($actual -ne $Sha256) {
    Remove-Item -LiteralPath $temporary -Force -ErrorAction SilentlyContinue
    throw "$Label 校验失败：expected=$Sha256 actual=$actual"
  }
  Move-Item -LiteralPath $temporary -Destination $destinationPath -Force
}

$nodeDir = Assert-UnderRoot (Join-Path $root $lock.toolchain.node.directory)
$node = Join-Path $nodeDir 'node.exe'
if (-not (Test-Path -LiteralPath $node)) {
  $archive = Join-Path $root ".work/downloads/node-v$($lock.toolchain.node.version)-win-x64.zip"
  Get-VerifiedDownload $lock.toolchain.node.archiveUrl $archive $lock.toolchain.node.archiveSha256 'Node 便携包'
  $nodeParent = Assert-UnderRoot (Join-Path $root 'offline/node')
  New-Item -ItemType Directory -Force -Path $nodeParent | Out-Null
  Expand-Archive -LiteralPath $archive -DestinationPath $nodeParent -Force
}
$actualNode = (& $node --version).Trim().TrimStart('v')
if ($actualNode -ne $lock.toolchain.node.version) { throw "Node 版本不符：expected=$($lock.toolchain.node.version) actual=$actualNode" }

$pnpm = Join-Path $nodeDir 'node_modules/pnpm/bin/pnpm.cjs'
if (-not (Test-Path -LiteralPath $pnpm)) {
  $pnpmTarball = Assert-UnderRoot (Join-Path $root $lock.toolchain.pnpm.tarball)
  Get-VerifiedDownload $lock.toolchain.pnpm.url $pnpmTarball $lock.toolchain.pnpm.sha256 'pnpm'
  $extract = Join-Path $nodeDir ".pnpm-bootstrap-$PID"
  if (Test-Path -LiteralPath $extract) { Remove-Item -LiteralPath $extract -Recurse -Force }
  New-Item -ItemType Directory -Force -Path $extract | Out-Null
  & tar.exe -xzf $pnpmTarball -C $extract
  if ($LASTEXITCODE -ne 0) { throw "解包锁定 pnpm 失败 exit=$LASTEXITCODE" }
  $pnpmTarget = Join-Path $nodeDir 'node_modules/pnpm'
  if (Test-Path -LiteralPath $pnpmTarget) { Remove-Item -LiteralPath $pnpmTarget -Recurse -Force }
  New-Item -ItemType Directory -Force -Path (Split-Path $pnpmTarget) | Out-Null
  Move-Item -LiteralPath (Join-Path $extract 'package') -Destination $pnpmTarget
  Remove-Item -LiteralPath $extract -Recurse -Force
}
$actualPnpm = (& $node $pnpm --version).Trim()
if ($actualPnpm -ne $lock.toolchain.pnpm.version) { throw "pnpm 版本不符：expected=$($lock.toolchain.pnpm.version) actual=$actualPnpm" }

$env:PATH = "$nodeDir;$env:PATH"
& $node (Join-Path $root 'scripts/hydrate-offline-dependencies.mjs')
if ($LASTEXITCODE -ne 0) { throw "离线依赖获取/校验失败 exit=$LASTEXITCODE" }
Write-Host "SOURCE_BOOTSTRAP_OK node=$actualNode pnpm=$actualPnpm dsh=$($lock.engine.version)"
if ($HydrateOnly) { exit 0 }
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'scripts/build-runtime-bundle.ps1')
$buildExit = $LASTEXITCODE
if ($buildExit -eq 0) {
  $archive = Join-Path $root $lock.runtime.archive
  $buildIdFile = Join-Path $root 'offline-3.0/runtime-web.build-id'
  $evidence = [ordered]@{
    schema = 'pids-nexus/source-reproduction/v1'
    generated_at = (Get-Date).ToUniversalTime().ToString('o')
    pass = $true
    source_root = '[SOURCE_ROOT]'
    node = $actualNode
    pnpm = $actualPnpm
    dsh = $lock.engine.version
    upstream_commit = $lock.engine.upstreamCommit
    offline_dependencies = ((Get-Content -Raw -LiteralPath (Join-Path $root 'manifests/runtime-offline-dependencies.json')) | ConvertFrom-Json).count
    build_id = if (Test-Path -LiteralPath $buildIdFile) { (Get-Content -Raw -LiteralPath $buildIdFile).Trim() } else { $null }
    runtime_archive_bytes = if (Test-Path -LiteralPath $archive) { (Get-Item -LiteralPath $archive).Length } else { 0 }
    runtime_archive_sha256 = if (Test-Path -LiteralPath $archive) { (Get-FileHash -Algorithm SHA256 -LiteralPath $archive).Hash.ToLowerInvariant() } else { $null }
  }
  $outDir = Join-Path $root 'reports/4.0'
  New-Item -ItemType Directory -Force -Path $outDir | Out-Null
  [IO.File]::WriteAllText((Join-Path $outDir 'source-reproduction.json'), ($evidence | ConvertTo-Json -Depth 8), (New-Object Text.UTF8Encoding($false)))
}
exit $buildExit