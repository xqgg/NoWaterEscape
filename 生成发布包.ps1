# 发布时使用：自动以 Release|x64 重新编译一次，取最新 DLL 暂存到发布单元并打包 zip。
# 约定：根目录名 = 发布单元目录名 = SubModule.xml 的 <Id> = 程序集名。
# 编译优先用 Visual Studio 的 MSBuild（经 vswhere 定位），找不到时回退 dotnet build。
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
$proj   = Join-Path $unit ($modId + '.csproj')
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
if (-not (Test-Path -LiteralPath $proj)) { throw "缺少项目文件，无法自动编译：$proj" }

# 2. 定位 MSBuild（Visual Studio 安装器 vswhere 查询，兼容 VS 装在非默认盘）
function Find-MsBuildPath {
    $cmd = Get-Command msbuild -ErrorAction SilentlyContinue
    if ($null -ne $cmd) { return $cmd.Source }
    $pf86 = ${env:ProgramFiles(x86)}
    if ($pf86) {
        $vswhere = Join-Path $pf86 'Microsoft Visual Studio\Installer\vswhere.exe'
        if (Test-Path -LiteralPath $vswhere) {
            $found = @(& $vswhere -latest -products * -requires Microsoft.Component.MSBuild -find 'MSBuild\**\Bin\amd64\MSBuild.exe' 2>$null)
            if ($found.Count -gt 0 -and $found[0]) { return [string]$found[0] }
            $found = @(& $vswhere -latest -products * -requires Microsoft.Component.MSBuild -find 'MSBuild\**\Bin\MSBuild.exe' 2>$null)
            if ($found.Count -gt 0 -and $found[0]) { return [string]$found[0] }
        }
    }
    return $null
}

# 3. 以 Release|x64 编译
$msbuildPath = Find-MsBuildPath
$dotnetCmd = Get-Command dotnet -ErrorAction SilentlyContinue
if ($msbuildPath) {
    Write-Host "正在编译（Release|x64）：$proj"
    & $msbuildPath $proj /nologo /t:Build /p:Configuration=Release /p:Platform=x64 /v:minimal
}
elseif ($null -ne $dotnetCmd) {
    Write-Host "正在编译（Release|x64，dotnet）：$proj"
    & $dotnetCmd.Source build $proj -c Release -p:Platform=x64 --nologo -v minimal
}
else {
    throw "未找到 MSBuild 或 dotnet，无法自动编译；请安装 Visual Studio 构建工具或 .NET SDK。"
}
if ($LASTEXITCODE -ne 0) { throw "编译失败（退出码 $LASTEXITCODE），未生成发布包。" }

# 4. 取 Release|x64 产物并暂存
$dll = Join-Path $unit ("bin\x64\Release\$modId.dll")
if (-not (Test-Path -LiteralPath $dll)) { throw "编译完成但未找到 Release|x64 产物：$dll" }
$src = Get-Item -LiteralPath $dll
Write-Host ("选用 DLL：{0}（修改时间 {1}）" -f $dll, $src.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'))

New-Item -ItemType Directory -Force -Path $binDir | Out-Null
Copy-Item -LiteralPath $dll -Destination $staged -Force
Write-Host "已暂存：$staged"

# 5. 在干净临时目录按白名单组装发布单元，成功后再替换正式 zip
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
