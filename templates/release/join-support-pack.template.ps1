$ErrorActionPreference = 'Stop'
$expected = @{
__PARTS__
}
$finalExpected = '__FINAL__'
$output = Join-Path $PSScriptRoot 'support-source-pack.7z'
if (Test-Path -LiteralPath $output) { Remove-Item -LiteralPath $output -Force }
$stream = [IO.File]::Open($output,[IO.FileMode]::Create,[IO.FileAccess]::Write,[IO.FileShare]::None)
try {
  foreach ($name in ($expected.Keys | Sort-Object)) {
    $file = Join-Path $PSScriptRoot $name
    $actual = (Get-FileHash -Algorithm SHA256 -LiteralPath $file).Hash.ToLowerInvariant()
    if ($actual -ne $expected[$name]) { throw "分卷校验失败：$name" }
    $part = [IO.File]::OpenRead($file)
    try { $part.CopyTo($stream) } finally { $part.Dispose() }
  }
} finally { $stream.Dispose() }
$finalActual = (Get-FileHash -Algorithm SHA256 -LiteralPath $output).Hash.ToLowerInvariant()
if ($finalActual -ne $finalExpected) { Remove-Item -LiteralPath $output -Force; throw '重组后的 support-source-pack.7z 校验失败' }
Write-Host "SUPPORT_REASSEMBLED_OK $output"