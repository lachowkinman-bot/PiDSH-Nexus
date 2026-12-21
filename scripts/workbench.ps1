# scripts/workbench.ps1 — Universal Workbench 总控脚本（Windows PowerShell 7 优先，兼容 Windows PowerShell 5.1）
# 子命令：fetch | install | verify | repair | report | package   （015 §5）
# 硬规则：native 命令成败只认 $LASTEXITCODE（禁 try/catch 判定）；curl.exe；显式 UTF-8；空哈希=失败
[CmdletBinding()]
param(
  [ValidateSet('fetch','install','verify','repair','report','package')][string]$Cmd = 'fetch',
  [ValidateSet('P0','P1','P2','ALL')][string]$Tier = 'ALL',
  [ValidateSet('official','npmmirror','tencent')][string]$Mirror = 'official',
  [string]$Manifest = 'manifests/packages.manifest.csv',
  [string]$OutDir = 'offline', [string]$Reports = 'reports', [int]$Retry = 3,
  [string]$Package = ''
)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -ge 7) { $PSNativeCommandUseErrorActionPreference = $false }
# 3.0 修订（2026-09-29）：脚本自带 Set-Location 到项目根。postinstall（Inno [Run]）的 cwd 不保证是 {app}，
# 而 reports/ offline/ manifests/ 都是相对路径 → 此前安装器路径上日志会写错位置甚至直接抛错终止。
$Root = (Get-Item $PSScriptRoot).Parent.FullName
Set-Location $Root
$RuntimeLock = Get-Content -Raw -LiteralPath (Join-Path $Root 'manifests/runtime-upgrade.lock.json') | ConvertFrom-Json
$EngineTar = Split-Path $RuntimeLock.engine.tarball -Leaf
function Write-Utf8NoBom([string]$Path, [string]$Text) {
  $encoding = New-Object System.Text.UTF8Encoding($false)
  [IO.File]::WriteAllText($Path, $Text, $encoding)
}
$REG = @{ official='https://registry.npmjs.org'; npmmirror='https://registry.npmmirror.com'; tencent='https://mirrors.tencent.com/npm' }
$ALLOWED = @('registry.npmjs.org','registry.npmmirror.com','mirrors.tencent.com','github.com','codeload.github.com','objects.githubusercontent.com','nodejs.org')

function Test-AllowedHost([string]$Url){
  if ($Url -notmatch '^https?://') { return $false }
  $h = ([uri]$Url).Host
  if ($ALLOWED -notcontains $h) { return $false }
  if ($h -match '^(localhost|127\.|10\.|192\.168\.|169\.254\.|172\.(1[6-9]|2\d|3[01])\.|0\.|\[?::1\]?)') { return $false }
  return $true
}
function Get-FileSha([string]$Path){
  $h = Get-FileHash -Algorithm SHA256 -LiteralPath $Path
  if (-not $h -or -not $h.Hash) { throw "EMPTY_HASH: $Path" }   # 空哈希=失败（014 P0-4）
  return $h.Hash.ToLower()
}
function Get-Rows {
  $lines = [IO.File]::ReadAllLines((Join-Path (Get-Location) $Manifest), (New-Object Text.UTF8Encoding($false))) |
           Where-Object { $_ -and $_ -notmatch '^tier,' }
  foreach($r in $lines){
    $c = $r -split ',(?=(?:[^"]*"[^"]*")*[^"]*$)', 17
    [pscustomobject]@{ tier=$c[0]; rank=$c[1]; name=$c[2]; npm=$c[3]; src=$c[4]; repo=$c[5]; ver=$c[6];
      role=$c[7]; ind=$c[9]; install=$c[10]; test=$c[11]; rver=$c[12]; tar=$c[13]; sha=$c[14]; status=$c[15]; note=$c[16] }
  }
}
function Write-Gap([string]$pkg,[string]$tier,[string]$reason,[string]$elem,[string]$alt){
  $p = Join-Path $Reports 'capability-gap.md'
  if (-not (Test-Path $p)) { "| 包名/能力 | 档 | 失败原因 | 影响要素 | 替代方案 |" | Set-Content -Encoding UTF8 $p }
  $line = (Get-Content $p -Raw) + "| $pkg | $tier | $reason | $elem | $alt |`n"
  Set-Content -Encoding UTF8 -Path $p -Value $line
}

# --- Guard: recursive delete/move must stay inside DSH_HOME (discipline after 2026-09-30 incident) ---
function Assert-UnderDshHome([string]$Path,[string]$DshHome){
  $p = [IO.Path]::GetFullPath($Path)
  $h = [IO.Path]::GetFullPath($DshHome)
  if (-not $p.StartsWith($h, [StringComparison]::OrdinalIgnoreCase)) { throw "拒绝操作 DSH_HOME 之外的路径：$p" }
  return $p
}

function Get-MissingRuntimeDependencies([string]$ProfileRoot,[string]$RuntimeManifest){
  $liveFile = Join-Path $ProfileRoot 'package.json'
  if (-not (Test-Path -LiteralPath $liveFile)) { return @('__profile-package.json-missing__') }
  $engineEntry = Join-Path $ProfileRoot 'node_modules/@deepseek-ai/dsh/lib/bin.js'
  if (-not (Test-Path -LiteralPath $engineEntry)) { return @('@deepseek-ai/dsh/lib/bin.js') }
  if (-not (Test-Path -LiteralPath $RuntimeManifest)) { return @('__runtime-manifest-missing__') }
  try {
    $live = [IO.File]::ReadAllText($liveFile, (New-Object Text.UTF8Encoding($false))) | ConvertFrom-Json
    $expected = [IO.File]::ReadAllText($RuntimeManifest, (New-Object Text.UTF8Encoding($false))) | ConvertFrom-Json
    $compatFile = Join-Path $ProfileRoot 'compatibility.json'
    if (Test-Path -LiteralPath $compatFile) {
      [IO.File]::ReadAllText($compatFile, (New-Object Text.UTF8Encoding($false))) | ConvertFrom-Json | Out-Null
    }
    $liveDeps = @($live.dependencies.PSObject.Properties.Name)
    $missing = @()
    foreach ($dep in $expected.dependencies.PSObject.Properties) {
      # 用户主动卸载的插件会从 live dependencies 移除；只修复“仍声明但目录缺失”的半损坏状态。
      if ($liveDeps -notcontains $dep.Name) { continue }
      $pkgFile = Join-Path (Join-Path $ProfileRoot ('node_modules\' + ($dep.Name -replace '/', '\'))) 'package.json'
      if (-not (Test-Path -LiteralPath $pkgFile)) { $missing += $dep.Name }
    }
    return $missing
  } catch {
    return @('__profile-json-invalid__')
  }
}

function Repair-ProfilePatch([string]$Root,[string]$DshHome){
  $profile = Assert-UnderDshHome (Join-Path $DshHome 'profiles/web') $DshHome
  $node = Join-Path (Join-Path $Root $RuntimeLock.toolchain.node.directory) 'node.exe'
  $script = Join-Path $Root 'scripts/repair-profile-patch.mjs'
  $factory = Join-Path $Root 'templates/runtime/cordis.patch.yml'
  if (-not (Test-Path $node) -or -not (Test-Path $script) -or -not (Test-Path $factory)) { return 0 }
  if (-not (Test-Path (Join-Path $profile 'package.json'))) { return 0 }
  $output = & $node $script --profile $profile --factory $factory 2>&1
  $rc = $LASTEXITCODE
  if ($output) { Write-Host "[install] profile overlay: $output" }
  return $rc
}

function Repair-ProfilePlugins([string]$Root,[string]$DshHome){
  $profile = Assert-UnderDshHome (Join-Path $DshHome 'profiles/web') $DshHome
  $node = Join-Path (Join-Path $Root $RuntimeLock.toolchain.node.directory) 'node.exe'
  $script = Join-Path $Root 'scripts/repair-profile-plugins.mjs'
  if (-not (Test-Path -LiteralPath $node) -or -not (Test-Path -LiteralPath $script)) { return 1 }
  if (-not (Test-Path -LiteralPath (Join-Path $profile 'package.json'))) { return 0 }
  $output = & $node $script --root $Root --profile $profile 2>&1
  $rc = $LASTEXITCODE
  if ($output) {
    foreach ($line in @($output)) { Write-Host "[install] plugin compatibility: $line" }
  }
  return $rc
}

function Ensure-DirectoryJunction([string]$Source,[string]$Destination,[string]$Label){
  $sourcePath = [IO.Path]::GetFullPath($Source)
  $destinationPath = [IO.Path]::GetFullPath($Destination)
  if (-not (Test-Path -LiteralPath $sourcePath)) { throw "缺少${Label}源目录：$sourcePath" }
  if (Test-Path -LiteralPath $destinationPath) {
    $item = Get-Item -LiteralPath $destinationPath -Force
    $target = if ($item.LinkType -eq 'Junction' -and $item.Target) { [IO.Path]::GetFullPath("$($item.Target)") } else { '' }
    if ($target -ieq $sourcePath) { return }
    $backup = "$destinationPath.pre-link-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
    Move-Item -LiteralPath $destinationPath -Destination $backup
  }
  New-Item -ItemType Directory -Force -Path (Split-Path -Parent $destinationPath) | Out-Null
  New-Item -ItemType Junction -Path $destinationPath -Target $sourcePath | Out-Null
  $created = Get-Item -LiteralPath $destinationPath -Force
  if ($created.LinkType -ne 'Junction' -or ([IO.Path]::GetFullPath("$($created.Target)")) -ine $sourcePath) {
    throw "${Label} junction 创建失败：$destinationPath"
  }
}

function Remove-DirectoryEntry([string]$Path){
  $item = Get-Item -LiteralPath $Path -Force
  # Windows PowerShell expands -Recurse through junctions and can delete the link target.
  # Remove a link itself without recursion; only a real copied directory is recursive.
  if ($item.LinkType) {
    Remove-Item -LiteralPath $Path -Force
  } else {
    Remove-Item -LiteralPath $Path -Recurse -Force
  }
}

function Repair-PnpmState([string]$DshHome){
  $profile = Assert-UnderDshHome (Join-Path $DshHome 'profiles/web') $DshHome
  if (-not (Test-Path -LiteralPath (Join-Path $profile 'package.json'))) { return }
  $npmrc = Join-Path $profile '.npmrc'
  $lines = if (Test-Path -LiteralPath $npmrc) { @(Get-Content -LiteralPath $npmrc) } else { @() }
  $lines = @($lines | Where-Object { $_ -notmatch '^\s*store-dir=' })
  $lines += 'store-dir=../../.pnpm-store'
  [IO.File]::WriteAllText($npmrc, (($lines -join "`n") + "`n"), (New-Object Text.UTF8Encoding($false)))

  $modulesPath = Join-Path $profile 'node_modules/.modules.yaml'
  if (-not (Test-Path -LiteralPath $modulesPath)) { return }
  $state = Get-Content -LiteralPath $modulesPath -Raw | ConvertFrom-Json
  if ($state.nodeLinker -ne 'hoisted') { throw 'pnpm nodeLinker 不是 hoisted' }
  $state.storeDir = Join-Path $DshHome '.pnpm-store/v10'
  $state.virtualStoreDir = Join-Path $profile 'node_modules/.pnpm'
  [IO.File]::WriteAllText($modulesPath, ($state | ConvertTo-Json -Depth 20), (New-Object Text.UTF8Encoding($false)))
}

function Repair-ProfileDependencies([string]$Root,[string]$DshHome){
  $profile = Assert-UnderDshHome (Join-Path $DshHome 'profiles/web') $DshHome
  if (-not (Test-Path -LiteralPath (Join-Path $profile 'package.json'))) { return 1 }
  Repair-PnpmState $DshHome
  $dshDir = Join-Path $profile 'node_modules/@deepseek-ai/dsh'
  $dshEntry = Join-Path $dshDir 'lib/bin.js'
  if ((Test-Path -LiteralPath $dshDir) -and -not (Test-Path -LiteralPath $dshEntry)) {
    Remove-Item -LiteralPath $dshDir -Recurse -Force
  }
  $bootDir = Join-Path $profile 'node_modules/@deepseek-ai/dsh-app-boot'
  $bootEntry = Join-Path $bootDir 'lib/index.js'
  if ((Test-Path -LiteralPath $bootDir) -and -not (Test-Path -LiteralPath $bootEntry)) {
    Remove-Item -LiteralPath $bootDir -Recurse -Force
  }
  $portable = Join-Path $Root $RuntimeLock.toolchain.node.directory
  $pnpm = Join-Path $portable 'pnpm.cmd'
  if (-not (Test-Path -LiteralPath $pnpm)) { return 1 }
  $logDir = Join-Path $DshHome 'logs'
  New-Item -ItemType Directory -Force -Path $logDir | Out-Null
  $log = Join-Path $logDir 'profile-repair.log'
  $store = Join-Path $DshHome '.pnpm-store/v10'
  $oldCi = $env:CI
  $env:CI = 'true'
  Push-Location $profile
  try {
    & $pnpm install --prod --ignore-scripts --no-frozen-lockfile --prefer-offline `
      --config.node-linker=hoisted --config.auto-install-peers=false `
      --config.strict-peer-dependencies=false "--config.store-dir=$store" *> $log
    $rc = $LASTEXITCODE
  } finally {
    Pop-Location
    if ($null -eq $oldCi) { Remove-Item Env:CI -ErrorAction SilentlyContinue } else { $env:CI = $oldCi }
  }
  Repair-PnpmState $DshHome
  $entry = Join-Path $profile 'node_modules/@deepseek-ai/dsh/lib/bin.js'
  if ($rc -eq 0 -and (Test-Path -LiteralPath $entry)) { return 0 }
  if ($rc -eq 0) { return 2 }
  return $rc
}

function Repair-RuntimeLinks([string]$Root,[string]$DshHome){
  $dshRoot = [IO.Path]::GetFullPath($DshHome)
  $pluginSource = [IO.Path]::GetFullPath((Join-Path $Root 'workbench-ui-plugin'))
  $offline = Join-Path $dshRoot 'offline'
  if (-not (Test-Path -LiteralPath (Join-Path $offline ("engines/$EngineTar")))) {
    Ensure-DirectoryJunction (Join-Path $Root 'offline') $offline 'offline 资源'
  }
  Ensure-DirectoryJunction $pluginSource (Join-Path $dshRoot 'workbench-ui-plugin') 'workbench-ui-plugin 资源'
  $profile = Assert-UnderDshHome (Join-Path $dshRoot 'profiles/web') $dshRoot
  if (Test-Path -LiteralPath (Join-Path $profile 'package.json')) {
    Ensure-DirectoryJunction $pluginSource (Join-Path $profile 'node_modules/@workbench/client-ui') 'profile 工作台插件'
  }
}

# --- Runtime refresh: backup old profile -> extract to stage -> atomic swap -> merge preset patch (R9) ---
function Invoke-RuntimeRefresh([string]$Archive,[string]$BuildId,[string]$DshHome,[string]$Root){
  $ErrorActionPreference = 'Continue'
  $profile = Assert-UnderDshHome (Join-Path $DshHome 'profiles/web') $DshHome
  $stage = Assert-UnderDshHome (Join-Path $DshHome '.runtime-stage') $DshHome
  if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
  New-Item -ItemType Directory -Force -Path $stage | Out-Null
  & tar.exe -xf $Archive -C $stage
  if ($LASTEXITCODE -ne 0) { Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue; return $LASTEXITCODE }
  $staged = Join-Path $stage 'profiles/web'
  $stagedOffline = Join-Path $stage 'offline'
  if (-not (Test-Path (Join-Path $staged 'package.json')) -or
      -not (Test-Path (Join-Path $stagedOffline ("engines/$EngineTar")))) {
    Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue
    return 2
  }
  $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
  $backup = Join-Path $Root ('.dsh-home.pre-r9-' + $stamp)
  $offline = Assert-UnderDshHome (Join-Path $DshHome 'offline') $DshHome
  $offlineBackup = Join-Path $Root ('.dsh-home.offline.pre-r9-' + $stamp)
  $hadProfile = Test-Path -LiteralPath $profile
  $hadOffline = Test-Path -LiteralPath $offline
  if ($hadProfile) { Move-Item -LiteralPath $profile -Destination $backup }
  if ($hadOffline) { Move-Item -LiteralPath $offline -Destination $offlineBackup }
  try {
    New-Item -ItemType Directory -Force -Path (Split-Path $profile) | Out-Null
    Move-Item -LiteralPath $staged -Destination $profile
    Move-Item -LiteralPath $stagedOffline -Destination $offline
    $live = Join-Path $profile 'cordis.patch.yml'
    # 注：PS 5.1 的 Get-Content 对无 BOM UTF-8 中文会按 ANSI 读成乱码，Set-Content -Encoding UTF8 会写 BOM；
    # 本块统一用显式 UTF-8 无 BOM 读写（2026-10-11 实测：乱码+bom 会让 loader 报 "must be a top-level YAML array"）。
    $presetText = if (Test-Path $live) { [IO.File]::ReadAllText($live, (New-Object Text.UTF8Encoding($false))) } else { '' }
    if ($hadProfile) {
      $oldPatch = Join-Path $backup 'cordis.patch.yml'
      if (Test-Path -LiteralPath $oldPatch) { Copy-Item -LiteralPath $oldPatch -Destination $live -Force }
    }
    $existing = if (Test-Path -LiteralPath $live) { [IO.File]::ReadAllText($live, (New-Object Text.UTF8Encoding($false))) } else { '' }
    if ($existing -notmatch 'welcomeNoticeVersion') {
      $merged = if ([string]::IsNullOrWhiteSpace($existing)) { $presetText } else { $existing.TrimEnd() + "`n" + $presetText }
      Write-Utf8NoBom $live $merged
    } else {
      # 0.2 升级：出厂补丁的 welcomeNoticeVersion 需随上游通知版本更新；
      # 旧值残留会让「预览版说明」弹窗在每次启动时重复出现。
      # 只认 YAML 行（`^\s*welcomeNoticeVersion:`），避免命中注释中同名字样
      $presetLine = ($presetText -split "`n" | Where-Object { $_ -match '^\s*welcomeNoticeVersion:' } | Select-Object -First 1)
      $presetValue = if ($presetLine -and ($presetLine -match '^\s*welcomeNoticeVersion:\s*"?([^"\s]+)"?')) { $Matches[1] } else { '' }
      if ($presetValue) {
        $updated = [regex]::Replace($existing, 'welcomeNoticeVersion:\s*"?[^"\r\n]*"?', "welcomeNoticeVersion: `"$presetValue`"")
        if ($updated -ne $existing) { Write-Utf8NoBom $live $updated }
      }
    }
    # Version exemption table (compatibility.json): union of factory preset and user entries.
    $compatLive = Join-Path $profile 'compatibility.json'
    $presetCompat = if (Test-Path -LiteralPath $compatLive) { ([IO.File]::ReadAllText($compatLive, (New-Object Text.UTF8Encoding($false)))) | ConvertFrom-Json } else { $null }
    $userCompat = if ($hadProfile -and (Test-Path -LiteralPath (Join-Path $backup 'compatibility.json'))) { ([IO.File]::ReadAllText((Join-Path $backup 'compatibility.json'), (New-Object Text.UTF8Encoding($false)))) | ConvertFrom-Json } else { $null }
    if ($null -ne $presetCompat -or $null -ne $userCompat) {
      $map = @{}
      foreach ($src in @($userCompat, $presetCompat)) {
        if ($null -eq $src) { continue }
        foreach ($prop in $src.PSObject.Properties) {
          if (-not $map.ContainsKey($prop.Name)) { $map[$prop.Name] = @($prop.Value); continue }
          # 豁免表按 key 做数组并集：用户已有条目保留，出厂新增的 dsh 版本并入（0.2 升级需要）
          $values = @($map[$prop.Name])
          foreach ($item in @($prop.Value)) { if ($values -notcontains $item) { $values += $item } }
          $map[$prop.Name] = $values
        }
      }
      Write-Utf8NoBom $compatLive ($map | ConvertTo-Json -Depth 8)
    }
    $marker = @{ build_id = $BuildId; refreshed_at = (Get-Date).ToUniversalTime().ToString('o') } | ConvertTo-Json
    Write-Utf8NoBom (Join-Path $profile 'runtime-build.json') $marker
  } catch {
    if (Test-Path -LiteralPath $profile) { Remove-Item -LiteralPath $profile -Recurse -Force -ErrorAction SilentlyContinue }
    if (Test-Path -LiteralPath $offline) { Remove-Item -LiteralPath $offline -Recurse -Force -ErrorAction SilentlyContinue }
    if ($hadProfile) { Move-Item -LiteralPath $backup -Destination $profile }
    if ($hadOffline) { Move-Item -LiteralPath $offlineBackup -Destination $offline }
    Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue
    return 3
  }
  Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue
  return 0
}

switch ($Cmd) {

'fetch' {
  $work = Get-Rows | Where-Object { $_.src -in 'npm','github-source' }
  if ($Tier -ne 'ALL') { $work = $work | Where-Object tier -eq $Tier }
  $resolved = @(); $okCount = 0
  foreach($p in ($work | Sort-Object rank)){
    if ($p.src -eq 'github-source'){
      Write-Gap $p.name $p.tier 'npm E404（设计如此）；dev 分支 zip 实测 452MB→git clone --depth 1' '要素1' 'git clone https://github.com/zhu1090093659/dsh-web 后本地构建（人工可选）'
      $resolved += "$($p.npm),SKIP_GITHUB_SOURCE,,"; continue }
    $t = Join-Path $OutDir "npm/$($p.tar)"
    if ($p.status -eq 'PRESET_OK' -and (Test-Path $t)) {          # 预置层：只校验不联网
      $actual = Get-FileSha $t
      if ($actual -ne $p.sha.ToLower()) { Write-Gap $p.npm $p.tier "SHA256 不符（期望 $($p.sha.Substring(0,12))…）" '—' '重跑 download-all 或换镜像'; $resolved += "$($p.npm),HASH_MISMATCH,"; continue }
      $resolved += "$($p.npm),PRESET_OK,$actual"; $okCount++; continue }
    $ver = $null                                                   # 缺口层：允许联网
    for($i=0; $i -lt $Retry; $i++){
      $out = npm view "$($p.npm)@latest" version --registry $REG[$Mirror] 2>$null
      if ($LASTEXITCODE -eq 0 -and $out) { $ver = ("$out").Trim(); break }
    }
    if (-not $ver) { Write-Gap $p.npm $p.tier 'npm view 失败' '十要素映射待评' '登记降级'; $resolved += "$($p.npm),FAILED,"; continue }
    $url = "$($REG[$Mirror])/$($p.npm)/-/$(($p.npm -split '/')[-1])-$ver.tgz"
    if (-not (Test-AllowedHost $url)) { Write-Gap $p.npm $p.tier 'host 校验拒绝' '—' '换镜像'; $resolved += "$($p.npm),REJECTED_HOST,"; continue }
    $dest = Join-Path $OutDir ("npm/" + ($p.npm -replace '@','').Replace('/','-') + "-$ver.tgz")
    New-Item -ItemType Directory -Force -Path (Split-Path $dest) | Out-Null
    $dl = $false
    for($i=0; $i -lt $Retry -and -not $dl; $i++){
      & curl.exe -L --fail --retry 2 -sS -o $dest $url
      if ($LASTEXITCODE -eq 0 -and (Test-Path $dest) -and (Get-Item $dest).Length -gt 0) { $dl = $true }
    }
    if (-not $dl) { Write-Gap $p.npm $p.tier '下载失败' '十要素映射待评' '重试/换镜像'; $resolved += "$($p.npm),FAILED,"; continue }
    $resolved += "$($p.npm),$ver,$(Get-FileSha $dest)"; $okCount++
  }
  $resolved | Set-Content -Encoding UTF8 'manifests/packages.manifest.resolved.csv'
  Get-ChildItem (Join-Path $OutDir 'npm') -Filter *.tgz | ForEach-Object { "$($_.Name)  $(Get-FileSha $_.FullName)" } |
    Set-Content -Encoding UTF8 (Join-Path $OutDir 'npm/SHA256SUMS.txt')
  "FETCH_DONE tier=$Tier ok=$okCount"
}

'install' {
  # 3.0 修复（2026-09-29 实装实测）：本分支内必须用 Continue。
  # Windows PowerShell 5.1 下，native 命令往 stderr 写一个字符（npm/pnpm 的 deprecation/进度警告）就会在
  # $ErrorActionPreference='Stop' 时升级为终止性 NativeCommandError（"npm warn deprec ... came from Write-Error"），
  # 脚本在安装第一步（npm i -g 引擎）即退出，profile 一个包都装不上。
  # 本文件顶部硬规则即"native 命令成败只认 $LASTEXITCODE"，故此处按该规则执行；关键结果另有显式断言。
  $ErrorActionPreference = 'Continue'
  $portable = Join-Path $Root $RuntimeLock.toolchain.node.directory
  if (Test-Path (Join-Path $portable 'node.exe')) { $env:PATH = "$portable;$env:PATH" }   # 项目便携 Node（≥24.19）优先
  if (-not $env:UNIVERSAL_WORKBENCH_DATA_ROOT) {
    $env:UNIVERSAL_WORKBENCH_DATA_ROOT = Join-Path $env:LOCALAPPDATA 'UniversalWorkbench\4.0'
  }
  if (-not $env:DSH_HOME) { $env:DSH_HOME = Join-Path $Root '.dsh-home' }
  $profileWeb = Join-Path $env:DSH_HOME 'profiles/web'
  # 原生 3.0：优先解压构建期已解析的 runtime profile，目标机不再访问 npm/pnpm registry。
  $runtimeArchive = Join-Path $Root 'offline-3.0/runtime-web.zip'
  $runtimeBuildFile = Join-Path $Root 'offline-3.0/runtime-web.build-id'
  $runtimeMarker = Join-Path $profileWeb 'runtime-build.json'
  $runtimeEntry = Join-Path $profileWeb 'node_modules/@deepseek-ai/dsh/lib/bin.js'
  $runtimeManifest = Join-Path $Root 'manifests/runtime-web.package.json'
  $expectedBuild = if (Test-Path $runtimeBuildFile) { (Get-Content -Raw $runtimeBuildFile).Trim() } else { '' }
  $installedBuild = if (Test-Path $runtimeMarker) {
    try { (Get-Content -Raw $runtimeMarker | ConvertFrom-Json).build_id } catch { '' }
  } else { '' }
  $missingRuntimeDeps = @(Get-MissingRuntimeDependencies $profileWeb $runtimeManifest)
  if (($missingRuntimeDeps.Count -gt 0 -or -not (Test-Path $runtimeEntry)) -and
      $expectedBuild -and $expectedBuild -eq $installedBuild -and
      (Test-Path (Join-Path $profileWeb 'package.json'))) {
    Write-Host "[install] profile 依赖入口不完整，尝试保留插件并修复"
    Repair-RuntimeLinks $Root $env:DSH_HOME
    $repairExit = Repair-ProfileDependencies $Root $env:DSH_HOME
    if ($repairExit -ne 0) { Write-Host "[install] 依赖修复失败 exit=$repairExit，执行 runtime 原子回退" }
    $missingRuntimeDeps = @(Get-MissingRuntimeDependencies $profileWeb $runtimeManifest)
  }
  $runtimeNeedsExtract = (-not (Test-Path $runtimeEntry)) -or
    ($expectedBuild -and $expectedBuild -ne $installedBuild) -or
    ($missingRuntimeDeps.Count -gt 0)
  if ($runtimeNeedsExtract -and (Test-Path $runtimeArchive)) {
    if ($missingRuntimeDeps.Count -gt 0) {
      Write-Host "[install] runtime profile 缺少 $($missingRuntimeDeps.Count) 个已声明依赖，执行原子恢复"
    }
    New-Item -ItemType Directory -Force -Path $env:DSH_HOME | Out-Null
    # R9: no longer extract over the live profile; backup + stage + atomic swap + merge, with rollback on failure
    $runtimeExtractExit = Invoke-RuntimeRefresh $runtimeArchive $expectedBuild $env:DSH_HOME $Root
  } else { $runtimeExtractExit = 0 }
  $installedBuild = if (Test-Path $runtimeMarker) {
    try { (Get-Content -Raw $runtimeMarker | ConvertFrom-Json).build_id } catch { '' }
  } else { '' }
  Repair-RuntimeLinks $Root $env:DSH_HOME
  Repair-PnpmState $env:DSH_HOME
  $pluginCompatExit = Repair-ProfilePlugins $Root $env:DSH_HOME
  if ($pluginCompatExit -ne 0) {
    # Compatibility shims are best-effort: keep installation state intact and
    # let the app log the exact reason rather than failing the whole install.
    Write-Host "[install] plugin compatibility repair failed exit=$pluginCompatExit"
  }
  $patchRepairExit = Repair-ProfilePatch $Root $env:DSH_HOME
  if ($patchRepairExit -ne 0) { throw "profile overlay 健康检查失败 exit=$patchRepairExit" }
  $runtimeMode = (Test-Path $runtimeEntry) -and ((-not $expectedBuild) -or ($expectedBuild -eq $installedBuild))
  $log = @(); $work = if ($runtimeMode) { @() } else { Get-Rows | Where-Object { $_.tier -in @('P0','P1') -and $_.src -eq 'npm' } }
  if ($Tier -in 'P0','P1') { $work = $work | Where-Object tier -eq $Tier }
  # 3.0 补（2026-09-29）：装出的产品里没有 reports/（不入安装包），而本分支要写 install-log.csv / capability-gap.md
  # → 缺目录时 Set-Content 直接抛错终止（$ErrorActionPreference='Stop'），安装会在第一步静默失败。
  New-Item -ItemType Directory -Force -Path $Reports | Out-Null
  $csv = Join-Path $Reports 'install-log.csv'
  Set-Content -Encoding UTF8 -Path $csv -Value "name,npm,method,exit,timestamp"

  # —— 第 0 步（3.0 补齐，2026-09-29）：pnpm 自举 ——
  # dsh plugin add/remove 是【转发给 PATH 上的 pnpm】的（engine lib/bin.js → execa('pnpm')）。
  # 此前离线包不含 pnpm（只有 corepack shims，离线不可用）→ 干净机 postinstall 全部 exit 127：
  #   "dsh: pnpm was not found; install pnpm and make it available on PATH."
  # 随包 offline/npm/pnpm-<ver>.tgz 离线装入便携 Node 全局前缀（{app}\offline\node\...），无需网络。
  if ($runtimeMode) {
    $log += 'runtime-web,RUNTIME_BUNDLE'
    Add-Content -Encoding UTF8 $csv "runtime-web,runtime-web.zip,tar-extract,$runtimeExtractExit,$(Get-Date -Format s)"
  } elseif (-not (Get-Command pnpm -ErrorAction SilentlyContinue) -and -not (Test-Path (Join-Path $portable 'pnpm.cmd'))) {
    $pnpmTgz = Get-ChildItem (Join-Path $Root "$OutDir/npm") -Filter 'pnpm-*.tgz' -ErrorAction SilentlyContinue |
               Sort-Object Name -Descending | Select-Object -First 1
    if ($pnpmTgz) {
      & cmd /c ("npm i -g " + "`"$($pnpmTgz.FullName)`"") 2>&1 | Out-Null
      $rcPnpm = $LASTEXITCODE
      $pnpmOk = (Test-Path (Join-Path $portable 'pnpm.cmd'))     # 不依赖 Get-Command 缓存（同会话新建文件它看不到）
      Add-Content -Encoding UTF8 $csv "pnpm,$($pnpmTgz.Name),npm-i-g-offline-tgz,$rcPnpm,$(Get-Date -Format s)"
      $log += "pnpm,$(if ($pnpmOk) { 'PASS' } else { "FAIL(exit=$rcPnpm)" })"
      if (-not $pnpmOk) { Write-Gap 'pnpm' 'P0' "自举失败 exit=$rcPnpm" '—' '检查 offline/npm/pnpm-*.tgz 与便携 Node 的 npm' }
    } else {
      $log += 'pnpm,MISSING'; Add-Content -Encoding UTF8 $csv "pnpm,none,missing-tarball,127,$(Get-Date -Format s)"
      Write-Gap 'pnpm' 'P0' 'offline/npm 缺 pnpm-*.tgz' '—' '补入 pnpm tarball 并更新 SHA256SUMS.txt'
    }
  } else { $log += 'pnpm,PRESENT' }
  foreach($p in ($work | Sort-Object rank)){
    $t = Join-Path $Root "$OutDir/npm/$($p.tar)"   # 绝对路径：相对路径会被 pnpm 解析到 profiles/web/ 下 → ENOENT（3.0 实测根因）
    $method = 'dsh-plugin-add-web'; $rc = 0
    if (-not (Test-Path $t)) { Write-Gap $p.npm $p.tier 'tarball 缺失' '—' '先跑 fetch'; $log += "$($p.name),GAP"; Add-Content -Encoding UTF8 $csv "$($p.name),$($p.npm),none,127,$(Get-Date -Format s)"; continue }
    if ($p.npm -eq '@deepseek-ai/dsh') {
      # runtime 锁唯一真源：引擎只从离线 tarball 安装，装后必须精确等于锁定版本。
      $method = 'npm-i-g-offline-tgz'
      & cmd /c ("npm i -g " + "`"$t`"") 2>&1 | Out-Null; $rc = $LASTEXITCODE
      if ($rc -eq 0) { $v = ((& dsh --version 2>$null | Select-Object -First 1) -replace '^v','').Trim()
        $ok = ($v -eq $RuntimeLock.engine.version)
        if (-not $ok) { $rc = 9 } }
    } else {
      Get-ChildItem $profileWeb -Filter 'package.json.lock' -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
      Get-ChildItem $profileWeb -Filter '.lock.takeover-*' -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue   # 陈旧写者锁 → add 超时 exit 1（3.0 实测根因）
      & cmd /c ("dsh plugin --profile web add " + "`"$t`"") 2>&1 | Out-Null; $rc = $LASTEXITCODE
    }
    if ($rc -eq 0) { $log += "$($p.name),PASS"; Add-Content -Encoding UTF8 $csv "$($p.name),$($p.npm),$method,0,$(Get-Date -Format s)"
      if (Get-Command git -ErrorAction SilentlyContinue) { git tag "v1.$($p.rank)-$($p.name)-ok" 2>$null } }   # 无 git 时由哈希链兜底（§4.3）；且不因 git 缺失在安装日志里刷 CommandNotFound
    else { $log += "$($p.name),FAIL(exit=$rc)"; Add-Content -Encoding UTF8 $csv "$($p.name),$($p.npm),$method,$rc,$(Get-Date -Format s)"; Write-Gap $p.npm $p.tier "install exit=$rc" '—' 'workbench repair 或登记降级' }
  }

  # —— 第 9 步（3.0 补齐，2026-09-29）：工作台插件 @workbench/client-ui 装入 profile ——
  # 该插件此前只存在于开发机的手工 link（.dsh-home/profiles/web），安装包与安装流程都不含它 →
  # 装出的产品没有 ⟡ 工作台 面板、/workbench/api/app-page 404、launch.ps1 退化成壳首页。
  # 随包目录 {app}\workbench-ui-plugin，以 link: 装载（改 lib/*.js 后重启壳即生效）。
  $wbPlugin = Join-Path $Root 'workbench-ui-plugin'
  if ($runtimeMode) {
    # 4.0.0-dev8 修复：runtime bundle 里的 @workbench/client-ui 是构建期快照副本；产品契约是
    # {app}\workbench-ui-plugin 以 junction 装载（"改 lib/*.js 后重启壳即生效"）。此前 runtimeMode 直接接受副本，
    # 导致升级后的安装态永远加载旧插件（实测：新入口/新路由不出现）。这里把非指向 {app} 的副本替换为 junction。
    $linkedDir = Join-Path $profileWeb 'node_modules/@workbench/client-ui'
    $linked = Test-Path (Join-Path $linkedDir 'package.json')
    $pkgJson = Join-Path $profileWeb 'package.json'
    $inBundles = (Test-Path $pkgJson) -and ((Get-Content -Raw $pkgJson) -match '@workbench/client-ui')
    $linkTarget = ''
    if ($linked) { try { $linkTarget = "$((Get-Item -LiteralPath $linkedDir -Force).Target)" } catch { $linkTarget = '' } }
    $pointsToApp = ($linkTarget -ne '') -and ($linkTarget.Replace('/', '\').TrimEnd('\') -ieq $wbPlugin.TrimEnd('\'))
    if ($pointsToApp -and $inBundles) {
      $log += 'workbench-client-ui,RUNTIME_BUNDLE'
      Add-Content -Encoding UTF8 $csv "@workbench/client-ui,runtime-bundle-junction,link-ok,0,$(Get-Date -Format s)"
    } elseif (Test-Path (Join-Path $wbPlugin 'package.json')) {
      if ($linked) { Remove-DirectoryEntry $linkedDir }
      New-Item -ItemType Junction -Path $linkedDir -Target $wbPlugin | Out-Null
      $relinked = Test-Path (Join-Path $linkedDir 'package.json')
      $relinkTarget = ''
      if ($relinked) { try { $relinkTarget = "$((Get-Item -LiteralPath $linkedDir -Force).Target)" } catch { $relinkTarget = '' } }
      $relinkPointsToApp = ($relinkTarget.Replace('/', '\').TrimEnd('\') -ieq $wbPlugin.TrimEnd('\'))
      if ($relinked -and $relinkPointsToApp -and $inBundles) {
        $log += 'workbench-client-ui,RUNTIME_BUNDLE(relinked-to-app)'
        Add-Content -Encoding UTF8 $csv "@workbench/client-ui,runtime-bundle-relink,junction-to-app,0,$(Get-Date -Format s)"
      } else {
        $log += "workbench-client-ui,FAIL(relinked=$relinked pointsToApp=$relinkPointsToApp bundles=$inBundles)"
        Write-Gap '@workbench/client-ui' 'P0' "runtime bundle 插件副本无法替换为 {app} junction relinked=$relinked pointsToApp=$relinkPointsToApp bundles=$inBundles" 'F1/U15' '手工删除 profile 内 @workbench/client-ui 后重跑安装脚本'
      }
    } else {
      $log += "workbench-client-ui,FAIL(runtime-linked=$linked bundles=$inBundles)"
      Write-Gap '@workbench/client-ui' 'P0' "runtime bundle 缺插件或激活清单 linked=$linked bundles=$inBundles" 'F1/U15' '重建 offline-3.0/runtime-web.zip'
    }
  } elseif (-not (Test-Path (Join-Path $wbPlugin 'package.json'))) {
    $log += 'workbench-client-ui,MISSING'
    Add-Content -Encoding UTF8 $csv "@workbench/client-ui,link,missing-source,127,$(Get-Date -Format s)"
    Write-Gap '@workbench/client-ui' 'P0' '安装目录缺 workbench-ui-plugin/' 'F1/U15' '检查安装包 [Files] 是否含插件目录'
  } else {
    if (-not (Test-Path $profileWeb)) { New-Item -ItemType Directory -Force -Path $profileWeb | Out-Null }
    Get-ChildItem $profileWeb -Filter 'package.json.lock' -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
    Get-ChildItem $profileWeb -Filter '.lock.takeover-*' -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
    & cmd /c ("dsh plugin --profile web add " + "`"$wbPlugin`"") 2>&1 | Out-Null; $rcw = $LASTEXITCODE
    # 硬断言（禁止静默成功）：link 必须真实落在 node_modules，且已登记进 profile 激活清单 dsh.profile.bundles
    $linked  = Test-Path (Join-Path $profileWeb 'node_modules/@workbench/client-ui/package.json')
    $pkgJson = Join-Path $profileWeb 'package.json'
    $inBundles = (Test-Path $pkgJson) -and ((Get-Content -Raw $pkgJson) -match '@workbench/client-ui')
    if ($rcw -eq 0 -and $linked -and $inBundles) {
      $log += 'workbench-client-ui,PASS'
      Add-Content -Encoding UTF8 $csv "@workbench/client-ui,link,dsh-plugin-add-web,0,$(Get-Date -Format s)"
    } else {
      $log += "workbench-client-ui,FAIL(exit=$rcw linked=$linked bundles=$inBundles)"
      Add-Content -Encoding UTF8 $csv "@workbench/client-ui,link,dsh-plugin-add-web,$rcw,$(Get-Date -Format s)"
      Write-Gap '@workbench/client-ui' 'P0' "install exit=$rcw linked=$linked bundles=$inBundles" 'F1/U15' '手工 dsh plugin --profile web add <插件目录>'
    }
  }
  $log | Set-Content -Encoding UTF8 (Join-Path $Reports 'install-log.md')
  "INSTALL_DONE"
}

'verify' {
  $ErrorActionPreference = 'Continue'   # runner-probe 是 native 调用：同 install 的 5.1 stderr 陷阱
  New-Item -ItemType Directory -Force -Path $Reports | Out-Null   # 装出的产品无 reports/（3.0 补）
  $lines = @('# 十要素机械检查矩阵','','| # | 要素 | 判定 | 证据 |','|---|---|---|---|')
  $elem = @(
    @('工作空间','workspace/ 16 子目录存在'), @('Agent OS','dsh --version 通过'), @('专业 Skills','templates/skills-domain 数量=13'),
    @('工具连接器','excel/docs panel tarball 就位'), @('数据/知识','Type-Dict 行数>40'),
    @('任务编排','workflows YAML 数量≥24'), @('人机审批','approval 包 PRESET_OK'), @('产物管理','reports/ 可写'),
    @('工作记忆','memory 包 PRESET_OK'), @('审计追踪','tag-manifest.csv 存在'))
  for($i=0; $i -lt 10; $i++){ $lines += "| $($i+1) | $($elem[$i][0]) | TODO-实测 | $($elem[$i][1]) |" }
  $lines += '', '> 注：本命令生成矩阵骨架；每格 TODO 由 install/冒烟实测后改为 PASS/FAIL（010-02 口径：不接受部分通过）。'
  $lines | Set-Content -Encoding UTF8 (Join-Path $Reports 'ten-elements-matrix.md')
  # 3.0 补（2026-09-29）：合约 §10.1 ⑥ 要求首启自检含 runner-probe → 产出 runner-profile.json（F11 报告的一部分）。
  # 此前 verify 只写矩阵骨架，runner-profile.json 从不出现在装出的产品里。best-effort：探针失败不影响自检产物。
  $probe = Join-Path $Root 'scripts/runner-probe.ps1'
  if (Test-Path $probe) {
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $probe 2>&1 | Out-Null
    if (Test-Path (Join-Path $Root 'runner-profile.json')) { "RUNNER_PROBE_DONE → runner-profile.json" }
    else { "RUNNER_PROBE_SKIPPED（探针未产出 runner-profile.json，不阻断自检）" }
  }
  "VERIFY_SKELETON_DONE（实测项由 S6 冒烟回填）"
}

'repair' {
  if (-not $Package) { throw 'repair 需要 -Package <name>' }
  $ErrorActionPreference = 'Continue'   # 同 install：native stderr 不得升级为终止错误（5.1 陷阱）
  $portable = Join-Path $Root $RuntimeLock.toolchain.node.directory
  if (Test-Path (Join-Path $portable 'node.exe')) { $env:PATH = "$portable;$env:PATH" }
  if (-not $env:DSH_HOME) { $env:DSH_HOME = Join-Path $Root '.dsh-home' }
  $profileWeb = Join-Path $env:DSH_HOME 'profiles/web'
  & cmd /c "npm cache clean --force" 2>$null
  # 工作台插件（@workbench/client-ui）不在 packages.manifest.csv 里：它是随包目录，不是 npm tarball 行
  if ($Package -eq '@workbench/client-ui') {
    $t = Join-Path $Root 'workbench-ui-plugin'
    if (-not (Test-Path (Join-Path $t 'package.json'))) { throw "缺少 $t" }
  } else {
    $p = Get-Rows | Where-Object npm -eq $Package
    if (-not $p) { throw "manifest 中找不到 $Package" }
    $t = Join-Path $Root "$OutDir/npm/$($p.tar)"   # 绝对路径（3.0 实测根因修复）
  }
  Get-ChildItem $profileWeb -Filter 'package.json.lock' -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
  Get-ChildItem $profileWeb -Filter '.lock.takeover-*' -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
  & cmd /c ("dsh plugin --profile web add " + "`"$t`"") 2>&1 | Out-Null
  "REPAIR_DONE exit=$LASTEXITCODE（结果入 reports/repair-log.md，复测走 verify）"
  "$Package,repair,exit=$LASTEXITCODE,$(Get-Date -Format s)" | Add-Content -Encoding UTF8 (Join-Path $Reports 'repair-log.md')
}

'report' {
  New-Item -ItemType Directory -Force -Path $Reports | Out-Null   # 装出的产品无 reports/（3.0 补）
  $rep = Join-Path $Reports 'workbench-report.md'
  @('# Universal Workbench 交付自评报告','',"- 生成时间：$(Get-Date -Format s)",
    "- 预置层校验：见 offline/npm/SHA256SUMS.txt","- 安装日志：reports/install-log.md",
    "- 十要素矩阵：reports/ten-elements-matrix.md","- 能力缺口：reports/capability-gap.md",
    "- Runner 档案：runner-profile.json（由 runner-probe 产出）",
    '', '## 评分（015 §11.2）','', '五维百分制自评 + 22 类缺陷清零表 + 一票否决 V1-V8 + CR 覆盖率 100%。',
    '每行必须引用证据文件路径；无证据按 0 分。','') | Set-Content -Encoding UTF8 $rep
  "REPORT_DONE → $rep"
}

'package' {
  $ErrorActionPreference = 'Continue'   # ISCC 往 stderr 写编译进度；同 install 的 5.1 陷阱
  $tauriBuilder = Join-Path $Root 'scripts/build-tauri.ps1'
  if (Test-Path $tauriBuilder) {
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $tauriBuilder
    if ($LASTEXITCODE -ne 0) { Write-Error "TAURI_BUILD_FAILED exit=$LASTEXITCODE"; exit $LASTEXITCODE }
  }
  $iscc = (Get-Command iscc.exe -ErrorAction SilentlyContinue).Source
  if (-not $iscc) {
    $iscc = @(
      (Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6\ISCC.exe'),
      (Join-Path $env:ProgramFiles 'Inno Setup 6\ISCC.exe'),
      (Join-Path $env:LOCALAPPDATA 'Programs\Inno Setup 6\ISCC.exe')
    ) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
  }
  if (-not $iscc) { Write-Error 'ISCC_MISSING：未找到 Inno Setup 6'; exit 1 }
  & $iscc 'scripts\installer\win\setup.iss' 2>&1 | Out-Null
  "PACKAGE_WIN exit=$LASTEXITCODE（macOS 侧：bash scripts/installer/mac/build_dmg.sh，见 015 §10）"
}

default { throw "unknown cmd $Cmd" }
}
