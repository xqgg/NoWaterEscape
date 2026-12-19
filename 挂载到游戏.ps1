# 将 D:\work 下的功能型模组以目录联接方式挂载到游戏 Modules\<ModId>。
# 约定：根目录名 = 发布单元目录名 = SubModule.xml 的 <Id> = 程序集名。
# 本脚本不含项目专属硬编码；复制到任意符合约定的模组根目录即可。
# 不会创建游戏目录、不会改 SubModule.xml 或源码；已正确挂载时重复运行不会改动联接。

[CmdletBinding()]
param(
    [string]$GameRoot = 'E:\SteamLibrary\steamapps\common\Mount & Blade II Bannerlord'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$root  = $PSScriptRoot
$modId = Split-Path -Leaf $root
$unit  = Join-Path $root $modId
$sub   = Join-Path $unit 'SubModule.xml'
$dll   = Join-Path $unit ("bin\Win64_Shipping_Client\$modId.dll")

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

# 2. 校验暂存 DLL（由 生成发布包.ps1 暂存，缺失直接报错）
if (-not (Test-Path -LiteralPath $dll)) {
    throw "暂存 DLL 不存在：$dll`n请先编译，再运行 生成发布包.ps1。"
}

# 3. 校验游戏目录（不自动新建游戏目录）
$modulesDir = Join-Path $GameRoot 'Modules'
if (-not [IO.Directory]::Exists($modulesDir)) {
    throw "游戏 Modules 目录不存在：$modulesDir`n请检查游戏安装路径（可用 -GameRoot 指定）。"
}
$link = Join-Path $modulesDir $modId

# 读取强制/可选依赖，用于启用提示
$depList = @()
foreach ($n in $xml.SelectNodes('/Module/DependedModules/DependedModule')) {
    $dep = $n.GetAttribute('Id')
    if (-not $dep) { continue }
    if ($n.GetAttribute('Optional') -eq 'true') { $depList += "$dep（可选）" }
    else { $depList += $dep }
}

function Show-EnableHint {
    Write-Host ("模组：{0} {1}" -f $modId, $version)
    if ($depList.Count -gt 0) {
        Write-Host ("依赖：{0}（以上模块须先于本模组加载并启用）" -f ($depList -join '、'))
    }
    Write-Host "在启动器里启用 $modId，并排在上述依赖之后。"
}

# 4. 处理已有目录/联接
if ([IO.Directory]::Exists($link)) {
    $item = Get-Item -LiteralPath $link -Force
    if ($item.LinkType -eq 'Junction' -or $item.LinkType -eq 'SymbolicLink') {
        $currentTarget = ''
        $targets = @($item.Target)
        if ($targets.Count -gt 0 -and $null -ne $targets[0]) {
            $currentTarget = ([string]$targets[0]).TrimEnd('\')
        }
        if ($currentTarget -ieq $unit.TrimEnd('\')) {
            Write-Host "已挂载，无需重复操作：$link"
            Write-Host "                   -> $unit"
            Show-EnableHint
            exit 0
        }
        [IO.Directory]::Delete($link, $false)
        Write-Host "已移除旧联接：$link（原指向 $currentTarget）"
    }
    else {
        $bakRoot = Join-Path $root '_backup'
        New-Item -ItemType Directory -Force -Path $bakRoot | Out-Null
        $bak = Join-Path $bakRoot ('Module_' + (Get-Date -Format 'yyyyMMdd_HHmmss'))
        Move-Item -LiteralPath $link -Destination $bak
        Write-Host "已把原有同名文件夹备份到：$bak"
    }
}

# 5. 创建联接
New-Item -ItemType Junction -Path $link -Target $unit | Out-Null
Write-Host "挂载完成：$link"
Write-Host "         -> $unit"
Write-Host "源码保存在 $root，游戏通过目录联接直接读取；改代码后重新编译并运行 生成发布包.ps1，再重启游戏生效。"
Show-EnableHint
