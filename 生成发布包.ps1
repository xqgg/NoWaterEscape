# 将已编译的 <ModId>.dll 暂存到发布单元的 bin\Win64_Shipping_Client，并打包发布 zip。
# 约定：根目录名 = 发布单元目录名 = SubModule.xml 的 <Id> = 程序集名。
# 本脚本不含项目专属硬编码；复制到任意符合约定的模组根目录即可。
# zip 采用白名单组装：SubModule.xml + bin\Win64_Shipping_Client\*.dll，存在时附带 ModuleData\。

[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$root   = $PSScriptRoot
$modId  = Split-Path -Leaf $root
$unit   = Join-Path $root $modId
$sub    = Join-Path $unit 'SubModule.xml'
$out    = Join-Path $root ($modId + '.zip')
$binDir = Join-Path $unit 'bin\Win64_Shipping_Client'
$staged = Join-Path $binDir ($modId + '.dll')

# 1. 校验模组结构与 SubModule.xml
if (-not [IO.Directory]::Exists($unit)) { throw "发布单元不存在：$unit" }
if (-not (Test-Path -LiteralPath $sub)) { throw "缺少 SubModule.xml：$sub" }
[xml]$xml = Get-Content -Raw -Encoding UTF8 -LiteralPath $sub

$idNode = $xml.SelectSingleNode('/Module/Id')
if ($null -eq $idNode -or $idNode.GetAttribute('value') -ne $modId) {
    $actual = '(空)'
    if ($null -ne $idNode) { $actual = $idNode.GetAttribute('value') }
    throw "SubModule.xml 的 Id（$actual）与目录名（$modId）不一致"
}
$verNode = $xml.SelectSingleNode('/Module/Version')
$version = '未知'
if ($null -ne $verNode) { $version = $verNode.GetAttribute('value') }

# 2. 选择编译产物（Release|x64 优先，依次回退）
$candidatePaths = @(
    (Join-Path $unit ("bin\x64\Release\$modId.dll")),
    (Join-Path $unit ("bin\Release\$modId.dll")),
    (Join-Path $unit ("bin\x64\Debug\$modId.dll")),
    (Join-Path $unit ("bin\Debug\$modId.dll"))
)
$candidates = @($candidatePaths | Where-Object { Test-Path -LiteralPath $_ })
if ($candidates.Count -eq 0) {
    throw "未找到编译产物 $modId.dll；请先用 Visual Studio 编译（Release|x64）。"
}
$dll = $candidates[0]
if ($dll -match '\\Debug\\') {
    Write-Warning "未找到 Release 产物，回退使用 Debug 版本：$dll"
}
$src = Get-Item -LiteralPath $dll
Write-Host ("选用 DLL：{0}（修改时间 {1}）" -f $dll, $src.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'))

# 3. 暂存到游戏实际加载路径
New-Item -ItemType Directory -Force -Path $binDir | Out-Null
Copy-Item -LiteralPath $dll -Destination $staged -Force
Write-Host "已暂存：$staged"

# 4. 在干净临时目录按白名单组装发布单元，成功后再替换正式 zip
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('publish_' + $modId + '_' + (Get-Date -Format 'yyyyMMdd_HHmmss'))
$stageUnit = Join-Path $tmp $modId
$stageBin  = Join-Path $stageUnit 'bin\Win64_Shipping_Client'
$tmpZip    = Join-Path $tmp ($modId + '.zip')
try {
    New-Item -ItemType Directory -Force -Path $stageBin | Out-Null
    Copy-Item -LiteralPath $sub    -Destination (Join-Path $stageUnit 'SubModule.xml') -Force
    Copy-Item -LiteralPath $staged -Destination (Join-Path $stageBin ($modId + '.dll')) -Force

    $moduleData = Join-Path $unit 'ModuleData'
    if ([IO.Directory]::Exists($moduleData)) {
        Copy-Item -LiteralPath $moduleData -Destination (Join-Path $stageUnit 'ModuleData') -Recurse -Force
    }

    Compress-Archive -Path $stageUnit -DestinationPath $tmpZip -CompressionLevel Optimal

    if (Test-Path -LiteralPath $out) { Remove-Item -LiteralPath $out -Force }
    Move-Item -LiteralPath $tmpZip -Destination $out -Force

    Write-Host "打包内容（$modId $version）："
    Get-ChildItem -LiteralPath $stageUnit -Recurse -File | ForEach-Object {
        $rel = $_.FullName.Substring($stageUnit.Length + 1)
        Write-Host ("  {0}  ({1} 字节)" -f $rel, $_.Length)
    }
    $size = (Get-Item -LiteralPath $out).Length
    Write-Host ("发布包已生成：{0}（{1} 字节）" -f $out, $size) -ForegroundColor Green
}
finally {
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
}
