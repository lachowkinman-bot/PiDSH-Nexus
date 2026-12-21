[CmdletBinding()]
param(
  [Parameter(Mandatory=$true)][string]$InstallDir,
  [int]$Port = 3080,
  [int]$TimeoutSeconds = 150
)
$ErrorActionPreference = 'Stop'
$Root = (Get-Item $PSScriptRoot).Parent.FullName
$InstallDir = [IO.Path]::GetFullPath($InstallDir)
$exe = Join-Path $InstallDir 'UniversalWorkbench.exe'
if (-not (Test-Path -LiteralPath $exe)) { throw "缺少 Tauri 可执行文件：$exe" }
if (Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue) { throw "端口已占用：$Port" }
$lock = Get-Content -Raw -LiteralPath (Join-Path $Root 'manifests/runtime-upgrade.lock.json') | ConvertFrom-Json
Get-ChildItem Env: | Where-Object { $_.Name -match '(?i)(API_KEY|AUTH_TOKEN|ACCESS_TOKEN|SECRET_KEY|PASSWORD|COOKIE)$' } | ForEach-Object { Remove-Item "Env:$($_.Name)" -ErrorAction SilentlyContinue }
foreach ($name in @('DSH_HOME','UNIVERSAL_WORKBENCH_ROOT','UNIVERSAL_WORKBENCH_DATA_ROOT')) { Remove-Item "Env:$name" -ErrorAction SilentlyContinue }
$env:WORKBENCH_ALLOW_MODEL_STUB = '1'
$env:UNIVERSAL_WORKBENCH_OFFLINE_ONLY = '1'
$started = (Get-Date).ToUniversalTime()
$process = Start-Process -FilePath $exe -WorkingDirectory $InstallDir -WindowStyle Hidden -PassThru
$ready = $false
$status = 0
$marker = Join-Path $InstallDir '.dsh-home\logs\server-runtime.json'
$exitLog = Join-Path $InstallDir '.dsh-home\logs\server-exit.log'
$healthLog = Join-Path $InstallDir '.dsh-home\logs\server-health.log'
$webLog = Join-Path $InstallDir '.dsh-home\logs\tauri-web.log'
try {
  $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
  while ((Get-Date) -lt $deadline -and -not $process.HasExited) {
    Start-Sleep -Seconds 2
    $listener = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($listener -and (Test-Path -LiteralPath $webLog) -and (Select-String -LiteralPath $webLog -SimpleMatch 'dsh web: ' -Quiet)) {
      $ready = $true
      break
    }
  }
  if ($ready) {
    try { $status = [int](Invoke-WebRequest -Uri "http://127.0.0.1:$Port/workbench/api/runtime-status" -SkipHttpErrorCheck -MaximumRedirection 0 -UseBasicParsing -TimeoutSec 10).StatusCode }
    catch { $status = [int]$_.Exception.Response.StatusCode.value__ }
  }
  $markerData = if (Test-Path -LiteralPath $marker) { Get-Content -Raw -LiteralPath $marker | ConvertFrom-Json } else { $null }
  $closed = $false
  if (-not $process.HasExited) { $closed = $process.CloseMainWindow(); if ($closed) { $process.WaitForExit(15000) | Out-Null } }
} finally {
  if (-not $process.HasExited) { Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue }
  Start-Sleep -Seconds 3
  $remaining = Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object { $_.ExecutablePath -and $_.ExecutablePath.StartsWith($InstallDir,[StringComparison]::OrdinalIgnoreCase) }
  foreach ($item in @($remaining)) { Stop-Process -Id $item.ProcessId -Force -ErrorAction SilentlyContinue }
}
$listenerAfter = [bool](Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue)
$checks = @(
  [pscustomobject]@{ id='tauri.ready'; pass=$ready; detail="timeout=$TimeoutSeconds" },
  [pscustomobject]@{ id='runtime.unauth-401'; pass=($status -eq 401); detail="http=$status" },
  [pscustomobject]@{ id='runtime.marker'; pass=($null -ne $markerData -and $markerData.port -eq $Port -and -not $markerData.exhausted); detail="port=$($markerData.port) exhausted=$($markerData.exhausted)" },
  [pscustomobject]@{ id='watchdog.no-false-restart'; pass=(-not (Test-Path -LiteralPath $exitLog)) -and (-not (Test-Path -LiteralPath $healthLog)); detail='no server-exit or health-event log during idle launch' },
  [pscustomobject]@{ id='window.close-cleanup'; pass=($closed -and -not $listenerAfter); detail="closeSent=$closed listenerAfter=$listenerAfter" }
)
$report = [pscustomobject]@{
  schema = 'pids-nexus/tauri-native-verification/v1'
  generated_at = (Get-Date).ToUniversalTime().ToString('o')
  candidate = $lock.candidate.channel
  dsh = $lock.engine.version
  os = [Environment]::OSVersion.VersionString
  port = $Port
  elapsed_seconds = [math]::Round(((Get-Date).ToUniversalTime() - $started).TotalSeconds, 2)
  pass = -not ($checks | Where-Object { -not $_.pass })
  checks = $checks
}
$out = Join-Path $Root 'reports\4.0\tauri-native.json'
[IO.File]::WriteAllText($out, ($report | ConvertTo-Json -Depth 10), (New-Object Text.UTF8Encoding($false)))
$report | ConvertTo-Json -Depth 10
if (-not $report.pass) { exit 2 }