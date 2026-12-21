[CmdletBinding()]
param([switch]$Force,[switch]$SplitSupport)
$ErrorActionPreference='Stop'
$Root=(Get-Item $PSScriptRoot).Parent.FullName
Set-Location $Root
$Lock=Get-Content -Raw -LiteralPath (Join-Path $Root 'manifests/runtime-upgrade.lock.json')|ConvertFrom-Json
$Version=$Lock.candidate.channel
$Release=Join-Path $Root "releases\$Version"
$Node=Join-Path $Root (Join-Path $Lock.toolchain.node.directory 'node.exe')
Add-Type -AssemblyName System.IO.Compression.FileSystem
function Full-UnderRoot([string]$Path){$full=[IO.Path]::GetFullPath($Path);$prefix=[IO.Path]::GetFullPath($Root+[IO.Path]::DirectorySeparatorChar);if(-not $full.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase)){throw "路径越出项目根：$full"};return $full}
function Remove-Safe([string]$Path){$full=[IO.Path]::GetFullPath($Path);$rootPrefix=[IO.Path]::GetFullPath($Root+[IO.Path]::DirectorySeparatorChar);$tempPrefix=[IO.Path]::GetFullPath($env:TEMP+[IO.Path]::DirectorySeparatorChar);if(-not($full.StartsWith($rootPrefix,[StringComparison]::OrdinalIgnoreCase)-or $full.StartsWith($tempPrefix,[StringComparison]::OrdinalIgnoreCase))){throw "拒绝清理非工作区/临时目录：$full"};if(Test-Path -LiteralPath $full){Get-ChildItem -LiteralPath $full -Recurse -Force -ErrorAction SilentlyContinue|ForEach-Object{if($_.Attributes -band [IO.FileAttributes]::ReadOnly){$_.Attributes=$_.Attributes -bxor [IO.FileAttributes]::ReadOnly}};Remove-Item -LiteralPath $full -Recurse -Force}}
function Sha256([string]$Path){(Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant()}
function Copy-Relative([string]$Relative,[string]$DestinationRoot){$source=Full-UnderRoot (Join-Path $Root $Relative);if(-not(Test-Path -LiteralPath $source)){return $false};$target=Join-Path $DestinationRoot $Relative;New-Item -ItemType Directory -Force -Path (Split-Path $target)|Out-Null;Copy-Item -LiteralPath $source -Destination $target -Force;return $true}
if((Test-Path -LiteralPath $Release)-and -not $Force){throw "Release 目录已存在：$Release；确认后使用 -Force"}
Remove-Safe $Release
New-Item -ItemType Directory -Force -Path $Release|Out-Null
& $Node (Join-Path $Root 'scripts/4.0-generate-runtime-sbom.mjs');if($LASTEXITCODE-ne 0){throw 'runtime SBOM 生成失败'}
& $Node (Join-Path $Root 'scripts/4.0-generate-runtime-notices.mjs');if($LASTEXITCODE-ne 0){throw 'runtime notices 生成失败'}
& $Node (Join-Path $Root 'scripts/4.0-dev12-summary.mjs');if($LASTEXITCODE-ne 0){throw 'dev12 验收汇总失败'}
& $Node (Join-Path $Root 'scripts/sanitize-evidence.mjs') 'reports/4.0' 'reports/shell-audit' 'reports/r12-runtime-capabilities.json' 'reports/r12-workflow-contracts.json' 'reports/r12-workflow-delivery-matrix.json' 'reports/delivery-matrix.json' 'reports/platform-verification.json' 'reports/domain-work-design-validation.json';if($LASTEXITCODE-ne 0){throw '证据脱敏失败'}
$installerSource=Full-UnderRoot (Join-Path $Root 'installer-output/UniversalWorkbench-Setup-4.0.0-dev12.exe')
$runtimeSource=Full-UnderRoot (Join-Path $Root $Lock.runtime.archive)
if(-not(Test-Path -LiteralPath $installerSource)){throw "缺少最终安装器：$installerSource"}
if(-not(Test-Path -LiteralPath $runtimeSource)){throw "缺少最终 runtime：$runtimeSource"}
$installerName='UniversalWorkbench-Setup-4.0.0-dev12.exe'
$runtimeName='PiDSH-Nexus-4.0.0-dev12-runtime-web.zip'
$evidenceName='PiDSH-Nexus-4.0.0-dev12-evidence.zip'
Copy-Item -LiteralPath $installerSource -Destination (Join-Path $Release $installerName) -Force
Copy-Item -LiteralPath $runtimeSource -Destination (Join-Path $Release $runtimeName) -Force
$evidenceStage=Join-Path $env:TEMP "pids-nexus-dev12-evidence-$PID"
Remove-Safe $evidenceStage
New-Item -ItemType Directory -Force -Path $evidenceStage|Out-Null
$evidenceFiles=@('reports/4.0/dev12-acceptance.json','reports/4.0/runtime-lock-verification.json','reports/4.0/security-scan.json','reports/4.0/source-reproduction.json','reports/4.0/init.json','reports/4.0/runtime-ui.json','reports/4.0/action-response-verification.json','reports/4.0/app-qa-rc4-20261221.json','reports/4.0/workbench-ui-v4-rc4-20261221.json','reports/4.0/dsh-rc4-behavior.json','reports/4.0/delivery-ui-rc4-20261221.json','reports/4.0/tauri-native.json','reports/shell-audit/qa-rc4-20261221.json','reports/shell-audit/write-qa-rc4-20261221.json','reports/r12-runtime-capabilities.json','reports/r12-workflow-contracts.json','reports/r12-workflow-delivery-matrix.json','reports/delivery-matrix.json','reports/platform-verification.json','reports/domain-work-design-validation.json','docs/4.0/DSH-0.3.0-rc.4-UPGRADE.md','CURRENT-RELEASE.md')
foreach($relative in $evidenceFiles){[void](Copy-Relative $relative $evidenceStage)}
$static=Join-Path $Root '.work/verify-logs/static-results.json';if(Test-Path -LiteralPath $static){$target=Join-Path $evidenceStage 'reports/4.0/static-suite-exit-codes.json';New-Item -ItemType Directory -Force -Path (Split-Path $target)|Out-Null;Copy-Item -LiteralPath $static -Destination $target -Force}
[IO.File]::WriteAllText((Join-Path $evidenceStage 'README.md'), ('# PiDSH Nexus 4.0.0-dev12 evidence' + [Environment]::NewLine + [Environment]::NewLine + 'Structured reports exclude tokens, cookies, personal paths and temporary QA paths. dev12-acceptance.json is the aggregate; clean-VM and physical CUA gates remain explicit release blockers.' + [Environment]::NewLine), (New-Object Text.UTF8Encoding($false)))
$evidenceZip=Join-Path $Release $evidenceName
[IO.Compression.ZipFile]::CreateFromDirectory($evidenceStage,$evidenceZip,[IO.Compression.CompressionLevel]::Optimal,$false)
Remove-Safe $evidenceStage
foreach($pair in @(@('manifests/runtime-sbom.json','SBOM.json'),@('THIRD_PARTY_NOTICES-runtime.md','THIRD_PARTY_NOTICES-runtime.md'),@('THIRD_PARTY_NOTICES.md','THIRD_PARTY_NOTICES.md'),@('THIRD-PARTY-NOTICES.md','THIRD-PARTY-NOTICES.md'),@('LICENSE','LICENSE'),@('NOTICE','NOTICE'),@('README.md','README.md'),@('CURRENT-RELEASE.md','CURRENT-RELEASE.md'))){Copy-Item -LiteralPath (Join-Path $Root $pair[0]) -Destination (Join-Path $Release $pair[1]) -Force}if($SplitSupport){
  $support=Full-UnderRoot (Join-Path $Root 'packs/support-source-pack/support-source-pack.7z')
  if(-not(Test-Path -LiteralPath $support)){throw "缺少 support 归档：$support"}
  $chunkSize=[int64](1536*1024*1024)
  $input=[IO.File]::OpenRead($support);$buffer=New-Object byte[] (4*1024*1024);$partIndex=1;$remaining=[int64]$chunkSize;$output=$null;$partFiles=@()
  try{
    while(($read=$input.Read($buffer,0,$buffer.Length))-gt 0){
      if($null-eq $output-or $remaining-le 0){if($null-ne $output){$output.Dispose()};$partName=('support-source-pack.7z.part{0:D3}'-f $partIndex);$partPath=Join-Path $Release $partName;$partFiles+=$partPath;$partIndex++;$remaining=[int64]$chunkSize;$output=[IO.File]::Open($partPath,[IO.FileMode]::Create,[IO.FileAccess]::Write,[IO.FileShare]::None);$output.SetLength(0)}
      $toWrite=[int][Math]::Min([int64]$read,$remaining);$output.Write($buffer,0,$toWrite);$remaining-=$toWrite
      if($toWrite-lt $read){$partName=('support-source-pack.7z.part{0:D3}'-f $partIndex);$partPath=Join-Path $Release $partName;$partFiles+=$partPath;$partIndex++;$output.Dispose();$output=[IO.File]::Open($partPath,[IO.FileMode]::Create,[IO.FileAccess]::Write,[IO.FileShare]::None);$output.Write($buffer,$toWrite,$read-$toWrite);$remaining=[int64]$chunkSize-($read-$toWrite)}
    }
  }finally{if($null-ne $output){$output.Dispose()};$input.Dispose()}
  $finalHash=Sha256 $support;$partRows=@();foreach($part in $partFiles){$partRows+=[ordered]@{file=(Split-Path $part -Leaf);bytes=(Get-Item $part).Length;sha256=(Sha256 $part)}}
  $template=Get-Content -Raw -LiteralPath (Join-Path $Root 'templates/release/join-support-pack.template.ps1')
  $partsText=(($partRows|ForEach-Object{"  '$($_.file)' = '$($_.sha256)'"})-join "`n")
  $joinText=$template.Replace('__PARTS__',$partsText).Replace('__FINAL__',$finalHash)
  [IO.File]::WriteAllText((Join-Path $Release 'JOIN-SUPPORT-PACK.ps1'),$joinText,(New-Object Text.UTF8Encoding($false)))
  [IO.File]::WriteAllText((Join-Path $Release 'support-parts.json'),(($partRows|ConvertTo-Json -Depth 5)+"`n"),(New-Object Text.UTF8Encoding($false)))
}$coreStage=Join-Path $env:TEMP "pids-nexus-dev12-core-$PID"
Remove-Safe $coreStage
New-Item -ItemType Directory -Force -Path $coreStage|Out-Null
foreach($file in @($installerName,$runtimeName,$evidenceName,'SBOM.json','THIRD_PARTY_NOTICES-runtime.md','THIRD_PARTY_NOTICES.md','THIRD-PARTY-NOTICES.md','LICENSE','NOTICE','README.md','CURRENT-RELEASE.md','JOIN-SUPPORT-PACK.ps1','support-parts.json')){$source=Join-Path $Release $file;if(Test-Path -LiteralPath $source){Copy-Item -LiteralPath $source -Destination (Join-Path $coreStage $file) -Force}}
[void](Copy-Relative 'docs/4.0/DSH-0.3.0-rc.4-UPGRADE.md' $coreStage)
$coreFiles=Get-ChildItem -LiteralPath $coreStage -File|Sort-Object Name|ForEach-Object{[ordered]@{file=$_.Name;bytes=$_.Length;sha256=(Sha256 $_.FullName)}}
$bom=[ordered]@{schema='pids-nexus/delivery-bom/v1';candidate=$Lock.candidate.channel;engine=$Lock.engine.version;upstream_commit=$Lock.engine.upstreamCommit;generated_at=(Get-Date).ToUniversalTime().ToString('o');release_gate_complete=$false;files=$coreFiles}
[IO.File]::WriteAllText((Join-Path $coreStage 'BOM.json'),($bom|ConvertTo-Json -Depth 8),(New-Object Text.UTF8Encoding($false)))
$sumLines=Get-ChildItem -LiteralPath $coreStage -File|Sort-Object Name|ForEach-Object{"{0} *{1}" -f (Sha256 $_.FullName),$_.Name}
[IO.File]::WriteAllText((Join-Path $coreStage 'SHA256SUMS.txt'),(($sumLines-join "`n")+"`n"),(New-Object Text.UTF8Encoding($false)))
Copy-Item -LiteralPath (Join-Path $coreStage 'BOM.json') -Destination (Join-Path $Release 'BOM.json') -Force
Copy-Item -LiteralPath (Join-Path $coreStage 'SHA256SUMS.txt') -Destination (Join-Path $Release 'core-SHA256SUMS.txt') -Force
$coreZip=Join-Path $Release 'PiDSH-Nexus-4.0.0-dev12-full-delivery-core.zip'
[IO.Compression.ZipFile]::CreateFromDirectory($coreStage,$coreZip,[IO.Compression.CompressionLevel]::NoCompression,$false)
Remove-Safe $coreStage
$readmeLines=@('# PiDSH Nexus 4.0.0-dev12 release assets','','This pre-release contains source, evidence, a complete offline Windows delivery core and optional split support source volumes when present.','',"- Installer: $installerName","- Runtime: $runtimeName",'- Complete offline core: PiDSH-Nexus-4.0.0-dev12-full-delivery-core.zip',"- Evidence: $evidenceName",'- SBOM/notices/hashes: SBOM.json, THIRD_PARTY_NOTICES-runtime.md, SHA256SUMS.txt','- Source archive: PiDSH-Nexus-4.0.0-dev12-source.zip when present in this Release','','Verify assets against SHA256SUMS.txt. Clean-VM and physical CUA gates remain pending; this is not stable.')
[IO.File]::WriteAllText((Join-Path $Release 'RELEASE-README.md'),(($readmeLines-join "`n")+"`n"),(New-Object Text.UTF8Encoding($false)))
$assets=Get-ChildItem -LiteralPath $Release -File|Where-Object{$_.Name-notin @('SHA256SUMS.txt','release-manifest.json')}|Sort-Object Name|ForEach-Object{[ordered]@{file=$_.Name;bytes=$_.Length;sha256=(Sha256 $_.FullName)}}
[IO.File]::WriteAllText((Join-Path $Release 'SHA256SUMS.txt'),((($assets|ForEach-Object{"$($_.sha256) *$($_.file)"})-join "`n")+"`n"),(New-Object Text.UTF8Encoding($false)))
$manifest=[ordered]@{schema='pids-nexus/release-manifest/v1';candidate=$Lock.candidate.channel;generated_at=(Get-Date).ToUniversalTime().ToString('o');assets=$assets}
[IO.File]::WriteAllText((Join-Path $Release 'release-manifest.json'),(($manifest|ConvertTo-Json -Depth 8)+"`n"),(New-Object Text.UTF8Encoding($false)))
$manifest|ConvertTo-Json -Depth 5
