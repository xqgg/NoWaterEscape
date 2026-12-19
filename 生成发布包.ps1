# Prerequisite: build the DLL in Visual Studio (Release|x64).
# Bannerlord requires every DLL mod under Modules\<ModName> to use this layout:
#   <ModName>\SubModule.xml
#   <ModName>\bin\Win64_Shipping_Client\<ModName>.dll
# This script stages the compiled DLL into that layout inside the publish unit
# (so a junction mount reads it), then zips the unit with the same layout.
$ErrorActionPreference = 'Stop'

$root = $PSScriptRoot
$unit = Join-Path $root 'NoWaterEscape'
$out  = Join-Path $root 'NoWaterEscape.zip'
$binDir = Join-Path $unit 'bin\Win64_Shipping_Client'
$sub = Join-Path $unit 'SubModule.xml'

# Prefer Release|x64, fall back to other build outputs.
$candidates = @(
    (Join-Path $unit 'bin\x64\Release\NoWaterEscape.dll'),
    (Join-Path $unit 'bin\Release\NoWaterEscape.dll'),
    (Join-Path $unit 'bin\x64\Debug\NoWaterEscape.dll'),
    (Join-Path $unit 'bin\Debug\NoWaterEscape.dll')
) | Where-Object { Test-Path $_ }

if (-not $candidates) { throw "Compiled NoWaterEscape.dll not found. Build the project first (Release|x64)." }
$dll = @($candidates)[0]
if (-not (Test-Path $sub)) { throw "SubModule.xml missing in: $unit" }

# Stage into bin\Win64_Shipping_Client (the path the game actually loads from).
New-Item -ItemType Directory -Force -Path $binDir | Out-Null
$staged = Join-Path $binDir 'NoWaterEscape.dll'
Copy-Item -LiteralPath $dll -Destination $staged -Force
Write-Host "Staged DLL: $dll`n        -> $staged"

# Build the zip from a clean temp folder, keeping the exact Modules layout.
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('nwe_publish_' + (Get-Date -Format 'yyyyMMdd_HHmmss'))
$stageUnit = Join-Path $tmp 'NoWaterEscape'
$stageBin  = Join-Path $stageUnit 'bin\Win64_Shipping_Client'
New-Item -ItemType Directory -Force -Path $stageBin | Out-Null
try {
    Copy-Item -LiteralPath $sub    -Destination (Join-Path $stageUnit 'SubModule.xml') -Force
    Copy-Item -LiteralPath $staged -Destination (Join-Path $stageBin 'NoWaterEscape.dll') -Force

    if (Test-Path $out) { Remove-Item $out -Force }
    Compress-Archive -Path $stageUnit -DestinationPath $out -CompressionLevel Optimal
    Write-Host "Release zip created:`n$out" -ForegroundColor Green
}
finally {
    if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
}
