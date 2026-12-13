param(
  [Parameter(Mandatory)][string]$Payload,
  [Parameter(Mandatory)][version]$ReaderVersion,
  [Parameter(Mandatory)][string]$OutputDirectory
)
$ErrorActionPreference = 'Stop'
$Payload = (Resolve-Path -LiteralPath $Payload).Path
$out = [IO.Directory]::CreateDirectory($OutputDirectory).FullName
$work = [IO.Directory]::CreateTempSubdirectory('margins-wix-').FullName
$tools = Join-Path $env:WIX 'bin'
function Invoke-Wix($tool, [string[]]$arguments) {
  & (Join-Path $tools "$tool.exe") @arguments
  if ($LASTEXITCODE -ne 0) { throw "$tool exited with $LASTEXITCODE" }
}
try {
  # The main executable owns the advertised Start menu shortcut. The ZIP-only
  # quick start is not part of the installed app.
  $files = New-Item -ItemType Directory (Join-Path $work files)
  Get-ChildItem -LiteralPath $Payload | Where-Object { $_.Name -notin @('MarginsReader.exe','시작하기.txt') } |
    Copy-Item -Destination $files -Recurse
  $fragment = Join-Path $work 'payload.wxs'
  Invoke-Wix heat @('dir', $files.FullName, '-cg', 'ReaderFiles', '-dr', 'INSTALLFOLDER', '-ag',
                    '-sfrag', '-srd', '-scom', '-sreg', '-var', 'var.FileRoot', '-out', $fragment)
  $icon = (Resolve-Path "$PSScriptRoot/../reader.ico").Path
  Invoke-Wix candle @('-arch', 'x64', "-dPayload=$Payload", "-dFileRoot=$files", "-dIconPath=$icon",
                      "-dReaderVersion=$ReaderVersion", '-out', "$work\", "$PSScriptRoot\reader.wxs", $fragment)
  $msi = Join-Path $out "MarginsReader-$ReaderVersion-windows-x64.msi"
  Invoke-Wix light @('-ext', 'WixUIExtension', '-cultures:ko-KR', '-spdb', '-out', $msi,
                     "$work\reader.wixobj", "$work\payload.wixobj")
  $sha = (Get-FileHash $msi -Algorithm SHA256).Hash.ToLowerInvariant()
  [IO.File]::WriteAllText("$msi.sha256", "$sha  $([IO.Path]::GetFileName($msi))`n", [Text.Encoding]::ASCII)
} finally {
  Remove-Item -LiteralPath $work -Force -Recurse
}
