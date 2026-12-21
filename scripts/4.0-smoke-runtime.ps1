[CmdletBinding()]
param(
  [string]$DataRoot = $env:UNIVERSAL_WORKBENCH_DATA_ROOT,
  [int]$Port = 3098
)

$ErrorActionPreference = 'Stop'
$Root = (Get-Item $PSScriptRoot).Parent.FullName
$Lock = Get-Content -Raw -LiteralPath (Join-Path $Root 'manifests/runtime-upgrade.lock.json') | ConvertFrom-Json
if (-not $DataRoot) { $DataRoot = Join-Path $env:LOCALAPPDATA 'UniversalWorkbench\4.0' }
$DataRoot = [IO.Path]::GetFullPath($DataRoot)
$ReportDir = Join-Path $Root 'reports\4.0'
New-Item -ItemType Directory -Force -Path $ReportDir | Out-Null
$portable = Join-Path $Root $Lock.toolchain.node.directory
$node = Join-Path $portable 'node.exe'
$dshHome = Join-Path $DataRoot 'dsh-home'
$profileDsh = Join-Path $dshHome 'profiles\web\node_modules\@deepseek-ai\dsh\lib\bin.js'
if (-not (Test-Path -LiteralPath $node)) { throw "锁定 Node 缺失：$node" }
if (-not (Test-Path -LiteralPath $profileDsh)) { throw "隔离 profile 未初始化：$profileDsh" }
if (Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue) { throw "端口已占用：$Port" }

$env:PATH = "$portable;$env:PATH"
$env:DSH_HOME = $dshHome
$env:UNIVERSAL_WORKBENCH_DATA_ROOT = $DataRoot
$env:UNIVERSAL_WORKBENCH_WORKSPACE = Join-Path $DataRoot 'workspace'
$env:UNIVERSAL_WORKBENCH_ROOT = $Root
$env:NODE_OPTIONS = '--unhandled-rejections=warn'
$env:WORKBENCH_ALLOW_MODEL_STUB = '1'
$env:UNIVERSAL_WORKBENCH_OFFLINE_ONLY = '1'
Get-ChildItem Env: | Where-Object { $_.Name -match '(?i)(API_KEY|AUTH_TOKEN|ACCESS_TOKEN|SECRET_KEY|PASSWORD|COOKIE)$' } | ForEach-Object { Remove-Item "Env:$($_.Name)" -ErrorAction SilentlyContinue }
$logs = Join-Path $DataRoot 'logs'
New-Item -ItemType Directory -Force -Path $logs | Out-Null
$stdout = Join-Path $logs 'runtime-smoke.stdout.log'
$stderr = Join-Path $logs 'runtime-smoke.stderr.log'
$started = (Get-Date).ToUniversalTime()
$process = Start-Process -FilePath $node -ArgumentList @($profileDsh,'--profile','web','--no-open','--port',"$Port") -WorkingDirectory $Root -WindowStyle Hidden -RedirectStandardOutput $stdout -RedirectStandardError $stderr -PassThru
$ok = $false
$status = 0
$size = 0
$auth = $null
try {
  $deadline = (Get-Date).AddSeconds(120)
  while ((Get-Date) -lt $deadline -and -not $process.HasExited) {
    Start-Sleep -Milliseconds 500
    if (Test-Path -LiteralPath $stdout) {
      foreach ($line in (Get-Content -LiteralPath $stdout)) {
        $index = $line.IndexOf('dsh web: ')
        if ($index -ge 0) { $auth = ($line.Substring($index + 9) -split '\s+')[0]; break }
      }
    }
    if ($auth) { break }
  }
  if ($auth) {
    try { $null = Invoke-WebRequest -Uri $auth -SessionVariable session -MaximumRedirection 8 -UseBasicParsing -TimeoutSec 20 } catch {}
    for ($attempt = 0; $attempt -lt 30; $attempt++) {
      try {
        $response = Invoke-WebRequest -Uri "http://127.0.0.1:$Port/workbench/api/app-page" -WebSession $session -MaximumRedirection 0 -UseBasicParsing -TimeoutSec 10
        $status = [int]$response.StatusCode
        $size = [int]$response.RawContentLength
        if ($status -eq 200 -and $size -gt 100000) { $ok = $true; break }
      } catch { $status = 0 }
      Start-Sleep -Milliseconds 500
    }
  }
} finally {
  if ($process -and -not $process.HasExited) { Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue }
  $listener = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($listener) { Stop-Process -Id $listener.OwningProcess -Force -ErrorAction SilentlyContinue }
}
$report = [pscustomobject]@{
  schemaVersion = '2.0'
  gate = 'runtime-ui'
  startedAt = $started.ToString('o')
  finishedAt = (Get-Date).ToUniversalTime().ToString('o')
  dataRoot = $DataRoot
  port = $Port
  dshVersion = $Lock.engine.version
  authChallengeAccepted = [bool]$auth
  appPageStatus = $status
  appPageBytes = $size
  ok = $ok
}
$out = Join-Path $ReportDir 'runtime-ui.json'
[IO.File]::WriteAllText($out, ($report | ConvertTo-Json -Depth 8), (New-Object Text.UTF8Encoding($false)))
$report | ConvertTo-Json -Depth 8
if (-not $ok) { exit 2 }