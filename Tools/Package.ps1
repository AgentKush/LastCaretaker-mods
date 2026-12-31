# Builds Release\<Mod>-<version>.zip, laid out to be extracted into Voyage\Binaries\Win64
# (it lands in ue4ss\Mods\<Mod>). The version is read from the mod's main.cpp.
param([string]$Mod = 'CaretakerPatch', [string]$Out = (Join-Path $PSScriptRoot '..\Release'))
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if ((Get-Content "$root\src\$Mod\connector\main.cpp" -Raw) -notmatch 'ModVersion = L"([\d.]+)"') { throw 'no version in main.cpp' }
$zip = "$Mod-$($Matches[1]).zip"
New-Item -ItemType Directory -Force $Out | Out-Null
$stage = Join-Path (Resolve-Path $Out) 'stage'
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
$dest = "$stage\ue4ss\Mods\$Mod"
New-Item -ItemType Directory -Force $dest | Out-Null
Copy-Item "$root\$Mod\*" $dest -Recurse
Copy-Item "$root\LICENSE", "$root\THIRD-PARTY.md" $dest
$zip = Join-Path (Resolve-Path $Out) $zip
if (Test-Path $zip) { Remove-Item $zip }
Compress-Archive -Path "$stage\ue4ss" -DestinationPath $zip
Remove-Item $stage -Recurse -Force
"built $zip"
