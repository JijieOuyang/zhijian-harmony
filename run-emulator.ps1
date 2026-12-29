# 默认重新构建。已有调试包可用 -InstallOnly，未启动的本地设备可用 -StartEmulator。
[CmdletBinding()]
param(
  [switch]$InstallOnly,
  [switch]$StartEmulator,
  [string]$DeviceName = 'Mate 90 Pro',
  [string]$Target,
  [string]$DevEco = 'D:\DevEco Studio'
)
$ErrorActionPreference = 'Stop'
$hdc = Join-Path $DevEco 'sdk\default\openharmony\toolchains\hdc.exe'
$hap = Join-Path $PSScriptRoot 'entry\build\default\outputs\default\entry-default-unsigned.hap'
$bundle = 'com.jiaxuanrushi.zhijian'
function Get-LocalHarmonyEmulator {
  $connected = & $hdc list targets
  if ($LASTEXITCODE -ne 0) { throw '无法读取 HDC 设备列表' }
  foreach ($line in $connected) {
    $id = $line.Trim()
    if ($id -match '^(127\.0\.0\.1|localhost):\d+$' -and (!$Target -or $Target -eq $id)) { $id }
  }
}
if (!$InstallOnly) {
  $env:DEVECO_SDK_HOME = "$DevEco\sdk"
  $env:JAVA_HOME = "$DevEco\jbr"
  $env:PATH = "$DevEco\jbr\bin;$DevEco\tools\node;$DevEco\tools\ohpm\bin;$DevEco\tools\hvigor\bin;$env:PATH"
  Push-Location -LiteralPath $PSScriptRoot
  try {
    & "$DevEco\tools\hvigor\bin\hvigorw.bat" --mode module -p product=default -p module=entry@default -p buildMode=debug assembleHap --no-daemon
    if ($LASTEXITCODE -ne 0) { throw '构建失败，请查看上方报错' }
  } finally { Pop-Location }
}
if (!(Test-Path -LiteralPath $hap)) { throw '未找到 HAP，请先构建调试包' }
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = [IO.Compression.ZipFile]::OpenRead($hap)
try {
  $reader = [IO.StreamReader]::new($archive.GetEntry('module.json').Open())
  try { $app = ($reader.ReadToEnd() | ConvertFrom-Json).app } finally { $reader.Dispose() }
} finally { $archive.Dispose() }
$expected = (Get-Content -Raw -Encoding UTF8 -LiteralPath "$PSScriptRoot\AppScope\app.json5" | ConvertFrom-Json).app
if ($app.bundleName -ne $bundle -or $app.versionCode -ne $expected.versionCode -or $app.versionName -ne $expected.versionName) {
  throw '调试包与项目的包名或版本不符，请重新构建'
}
Write-Host "枝间 v$($app.versionName) ($($app.versionCode))"
$devices = @(Get-LocalHarmonyEmulator)
if (!$devices.Count -and $StartEmulator) {
  & "$DevEco\tools\emulator\Emulator.exe" -start $DeviceName
  if ($LASTEXITCODE -ne 0) { throw '启动失败，请检查 DevEco Studio 设备管理器' }
  for ($i=0; $i -lt 45 -and !$devices.Count; $i++) {
    Start-Sleep -Seconds 2
    $devices = @(Get-LocalHarmonyEmulator)
  }
}
if (!$devices.Count) { throw '未检测到本地模拟器，请先在 Device Manager 启动设备' }
if ($devices.Count -gt 1) { throw "检测到多台模拟器，请用 -Target 指定其中一台 $devices" }
$id = $devices[0]
$model = & $hdc -t $id shell param get const.product.model
if ($LASTEXITCODE -ne 0 -or "$model" -notmatch 'emulator|PHEMU') { throw "无法确认 $id 为模拟器，未安装" }
Write-Host "覆盖安装到 $id"
$result = & $hdc -t $id install -r $hap
if ($LASTEXITCODE -ne 0 -or "$result" -notmatch 'success') { throw "安装失败 $result" }
$info = & $hdc -t $id shell bm dump -n $bundle
$pattern = '"versionCode"\s*:\s*' + $app.versionCode + '\b'
if ($LASTEXITCODE -ne 0 -or "$info" -notmatch $pattern) { throw '安装后的版本号未通过检查' }
& $hdc -t $id shell power-shell wakeup | Out-Null
Start-Sleep -Milliseconds 500
$started = & $hdc -t $id shell aa start -a EntryAbility -b $bundle
if ($LASTEXITCODE -ne 0 -or "$started" -notmatch 'success|succeed') { throw "启动失败 $started" }
Write-Host "已启动枝间 v$($app.versionName)，请在「我 → 设置 → 关于」核对版本。"
