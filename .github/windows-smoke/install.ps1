param([ValidateSet('install','uninstall')][string]$Action)
$ErrorActionPreference = 'Stop'
$folder = Join-Path $env:LOCALAPPDATA 'Programs\MarginsReader'
$setup = Join-Path $env:RUNNER_TEMP "installer\MarginsReader-$env:READER_VERSION-windows-x64-setup.exe"
$key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\MarginsReader.Desktop_is1'
$link = Join-Path ([Environment]::GetFolderPath('Programs')) '여백.lnk'

if ($Action -eq 'uninstall') {
  $setup = (Get-ItemProperty -LiteralPath $key).UninstallString.Trim('"')
}
$log = Join-Path $env:RUNNER_TEMP "margins-$Action.log"
$process = Start-Process -FilePath $setup -ArgumentList '/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART',("/LOG=`"{0}`"" -f $log) -Wait -PassThru
if ($process.ExitCode -ne 0) { throw "$Action failed ($($process.ExitCode))" }
if ($Action -eq 'uninstall') {
  foreach ($path in @($key, $link, $folder)) {
    if (Test-Path -LiteralPath $path) { throw "Uninstall left $path" }
  }
  if (!(Test-Path "$env:APPDATA\MarginsReader\IndexedDB")) { throw 'Library profile removed' }
  return
}
$registration = Get-ItemProperty -LiteralPath $key
if ($registration.DisplayName -notlike '여백*' -or $registration.DisplayVersion -ne $env:READER_VERSION) { throw 'Missing installed apps entry' }
if (!(Test-Path -LiteralPath $link)) {
  Select-String -LiteralPath $log -Pattern 'shortcut|\.lnk|directory:'
  throw "Start menu shortcut missing at $link"
}
# Explorer understands Unicode link names on every Windows display language.
$shell = New-Object -ComObject Shell.Application
$item = $shell.NameSpace((Split-Path $link)).ParseName((Split-Path $link -Leaf))
$target = [Environment]::ExpandEnvironmentVariables($item.ExtendedProperty('System.Link.TargetParsingPath'))
Write-Host "Start menu target: $target; installed executable: $folder\MarginsReader.exe"
node -e "const fs=require('node:fs'); const [target,expected]=process.argv.slice(1); require('node:assert/strict').equal(fs.realpathSync.native(target).toLowerCase(), fs.realpathSync.native(expected).toLowerCase());" $target "$folder\MarginsReader.exe"
if ($LASTEXITCODE -ne 0) { throw 'Start menu does not point to installed reader' }
foreach ($file in @('MarginsReader.exe','resources\app.asar','THIRD-PARTY-LICENSES.zip')) {
  if ((Get-FileHash "$folder\$file").Hash -ne (Get-FileHash "$env:RUNNER_TEMP\reader\MarginsReader\$file").Hash) { throw "Installed file differs: $file" }
}
