param([Parameter(Mandatory)][ValidateSet('install','uninstall')][string]$Action)
$ErrorActionPreference = 'Stop'
$msi = Join-Path $env:RUNNER_TEMP "installer\MarginsReader-$env:READER_VERSION-windows-x64.msi"
$folder = Join-Path $env:ProgramFiles 'MarginsReader'
$link = Join-Path ([Environment]::GetFolderPath('CommonPrograms')) '여백 (MSI).lnk'
$log = Join-Path $env:RUNNER_TEMP "msi-$Action.log"
$operation = if ($Action -eq 'install') { '/i' } else { '/x' }
$result = Start-Process msiexec.exe -ArgumentList "$operation `"$msi`" /qn /norestart /l*v `"$log`"" -Wait -PassThru
if ($result.ExitCode -ne 0) {
  Select-String -LiteralPath $log -Pattern 'Return value 3|Error [0-9]{4}' -Context 3,1
  throw "msiexec $Action failed with $($result.ExitCode)"
}
$entries = @(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' |
  Where-Object { $_.DisplayName -eq '여백 (MSI)' })
if ($Action -eq 'uninstall') {
  if ($entries.Count -or (Test-Path $link) -or (Test-Path $folder)) { throw 'MSI uninstall left a registration, shortcut or app folder' }
  if (!(Test-Path "$env:APPDATA\MarginsReader\IndexedDB")) { throw 'User library removed' }
  return
}
if ($entries.Count -ne 1 -or $entries[0].DisplayVersion -ne $env:READER_VERSION -or $entries[0].WindowsInstaller -ne 1) { throw 'Invalid MSI registration' }
if (!(Test-Path -LiteralPath $link)) { throw 'Missing all-users Start menu shortcut' }
$installer = New-Object -ComObject WindowsInstaller.Installer
$shortcut = $installer.ShortcutTarget($link)
$target = $installer.ComponentPath($shortcut.StringData(1), $shortcut.StringData(3))
if ($target -ne "$folder\MarginsReader.exe") { throw "Unexpected MSI Start menu target: $target" }
foreach ($file in @('MarginsReader.exe','resources\app.asar','THIRD-PARTY-LICENSES.zip')) {
  if ((Get-FileHash "$folder\$file").Hash -ne (Get-FileHash "$env:RUNNER_TEMP\reader\MarginsReader\$file").Hash) { throw "Installed payload mismatch: $file" }
}
