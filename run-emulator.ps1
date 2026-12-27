# 一键构建 -> 安装到模拟器 -> 启动（模拟器接受未签名 HAP，无需华为账号自动签名）
# 用法：先在 DevEco Studio 的 Device Manager 里启动模拟器，然后在 PowerShell 里运行本脚本。
$ErrorActionPreference = 'Stop'

$deveco = 'D:\DevEco Studio'
$env:DEVECO_SDK_HOME = "$deveco\sdk"
$env:JAVA_HOME = "$deveco\jbr"
$env:PATH = "$deveco\tools\node;$deveco\tools\ohpm\bin;$deveco\tools\hvigor\bin;$env:PATH"

Set-Location -LiteralPath $PSScriptRoot

Write-Host '[1/3] 正在构建 HAP...'
& "$deveco\tools\hvigor\bin\hvigorw.bat" --mode module -p product=default -p module=entry@default -p buildMode=debug assembleHap --no-daemon
if ($LASTEXITCODE -ne 0) { throw '构建失败，请查看上方报错' }

$hdc = "$deveco\sdk\default\openharmony\toolchains\hdc.exe"
$targets = & $hdc list targets
$target = ($targets | Where-Object { $_ -match '\S' -and $_ -notmatch 'Empty' } | Select-Object -First 1)
if (-not $target) { throw '未检测到模拟器/设备，请先在 DevEco Studio -> Device Manager 启动模拟器' }
Write-Host "[2/3] 正在安装到 $target ..."

$hap = Join-Path $PSScriptRoot 'entry\build\default\outputs\default\entry-default-unsigned.hap'
& $hdc -t $target install -r $hap
if ($LASTEXITCODE -ne 0) { throw '安装失败' }

Write-Host '[3/3] 正在启动 枝间 ...'
& $hdc -t $target shell aa start -a EntryAbility -b com.jiaxuanrushi.zhijian
if ($LASTEXITCODE -ne 0) { throw '启动失败' }
Write-Host '完成，请查看模拟器窗口（首次启动约需几秒到十几秒）。'