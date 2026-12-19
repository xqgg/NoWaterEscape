# Mount the standalone NoWaterEscape DLL module from D:\work into the game via a directory junction.
# Current game path is the Steam install (old G:\GOG Games path is obsolete).
# The publish unit holds SubModule.xml at its root and the compiled DLL at
# bin\Win64_Shipping_Client\NoWaterEscape.dll (staged by 生成发布包.ps1).
# Game reads D:\work directly - no duplicate copy. Does not touch Vortex files.
# NOTE: this mod is not currently installed anywhere; running this creates the junction.

$ErrorActionPreference = 'Stop'
$link   = 'E:\SteamLibrary\steamapps\common\Mount & Blade II Bannerlord\Modules\NoWaterEscape'
$target = 'D:\work\NoWaterEscape\NoWaterEscape'
$dll    = Join-Path $target 'bin\Win64_Shipping_Client\NoWaterEscape.dll'

if (-not [IO.Directory]::Exists($target)) { throw "Source not found: $target" }
if (-not (Test-Path (Join-Path $target 'SubModule.xml'))) { throw "SubModule.xml missing in: $target" }
if (-not (Test-Path $dll)) {
    Write-Warning "NoWaterEscape.dll not staged at $dll - run 生成发布包.ps1 after building. Mounting anyway."
}

if ([IO.Directory]::Exists($link)) {
    $item = Get-Item -LiteralPath $link -Force
    if ($item.LinkType -eq 'Junction') {
        [IO.Directory]::Delete($link, $false)
    } else {
        $bak = 'D:\work\NoWaterEscape\_backup\Module_' + (Get-Date -Format 'yyyyMMdd_HHmmss')
        New-Item -ItemType Directory -Force -Path (Split-Path $bak -Parent) | Out-Null
        Move-Item -LiteralPath $link -Destination $bak
        Write-Host "Existing folder backed up to: $bak"
    }
}
$parent = [IO.Path]::GetDirectoryName($link)
if (-not [IO.Directory]::Exists($parent)) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
New-Item -ItemType Junction -Path $link -Target $target | Out-Null
Write-Host "Mounted: $link"
Write-Host "     -> $target"
Write-Host "Enable 'NoWaterEscape' in the launcher; it depends on Bannerlord.Harmony (LoadBeforeThis)."
Write-Host "Edit sources in D:\work - the game reads them via junction. Rebuild + re-stage DLL, then restart game to apply."
