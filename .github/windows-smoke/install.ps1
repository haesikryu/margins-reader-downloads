param([ValidateSet('install','uninstall')][string]$Action)
$ErrorActionPreference = 'Stop'
$folder = Join-Path $env:LOCALAPPDATA 'Programs\MarginsReader'
$setup = Join-Path $env:RUNNER_TEMP "installer\MarginsReader-$env:READER_VERSION-windows-x64-setup.exe"
$key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\MarginsReader.Desktop_is1'
$link = Join-Path ([Environment]::GetFolderPath('Programs')) '여백.lnk'

if ($Action -eq 'uninstall') {
  $setup = (Get-ItemProperty -LiteralPath $key).UninstallString.Trim('"')
}
$process = Start-Process -FilePath $setup -ArgumentList '/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART' -Wait -PassThru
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
$shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($link)
if ($shortcut.TargetPath -ne "$folder\MarginsReader.exe") { throw 'Invalid Start menu shortcut' }
foreach ($file in @('MarginsReader.exe','resources\app.asar','THIRD-PARTY-LICENSES.zip')) {
  if ((Get-FileHash "$folder\$file").Hash -ne (Get-FileHash "$env:RUNNER_TEMP\reader\MarginsReader\$file").Hash) { throw "Installed file differs: $file" }
}
