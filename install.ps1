# Installs the official openVaim 1.6.2 if it is missing, then puts the modded app.asar into it. The original is kept as app.asar.original.
# Places, SetupUrl and SetupSha are only for testing.
param([string]$Folder, [switch]$Restore, [string[]]$Places,
  [string]$SetupUrl = 'https://github.com/unkwsr/open-aim/releases/download/v1.6.2/openVaim-Setup.exe',
  [string]$SetupSha = 'A878805B718EC83E0F07F015D59B6FE3E9FD32EC88F98A751CDDBA4AD0B7153A')
$ErrorActionPreference = 'Stop'
$original = '798AA294576184030F279C588D7F4A1E1B8362517D19E50708E6D12B2D6105A3'
$modded = 'D19E7D90211FB7D59C7E954DDCD4F52619A2E1EA5C53D9DB7FBBA646672D2C41'
function Get-Sha([string]$file) { (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash }
function Test-App([string]$dir) { $dir -and (Test-Path -LiteralPath (Join-Path $dir 'openVaim.exe')) -and (Test-Path -LiteralPath (Join-Path $dir 'resources\app.asar')) }

# 2.0 and newer have no app.asar, so the mod can't go into them
function Test-New([string]$dir) { $dir -and (Test-Path -LiteralPath (Join-Path $dir 'openVaim.exe')) -and -not (Test-Path -LiteralPath (Join-Path $dir 'resources/app.asar')) -and (Test-Path -LiteralPath (Join-Path $dir 'resources/app/package.json')) }
$tooNew = 'This is openVaim 2.0 or newer, and the mod only fits 1.6.2. Uninstall openVaim in Windows Settings > Apps (choose "Keep my settings"), then run INSTALL.bat again: it gets 1.6.2 for you. Nothing was changed.'

function Find-App {
  if ($Places) { $all = $Places } else {
  $all = @(Get-Process openVaim -ErrorAction SilentlyContinue | Where-Object { $_.Path } | ForEach-Object { Split-Path $_.Path })
  $all += Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue |
    Where-Object { $_.DisplayName -like 'openVaim*' -and $_.DisplayIcon } | ForEach-Object { Split-Path ($_.DisplayIcon -replace ',\d+$', '').Trim('"') }
  $all += Get-PSDrive -PSProvider FileSystem | ForEach-Object { Join-Path $_.Root 'openVaim' }
  $all += (Join-Path $env:LOCALAPPDATA 'Programs\openVaim'), (Join-Path $env:ProgramFiles 'openVaim')
  }
  $hit = $all | Where-Object { Test-App $_ } | Select-Object -First 1
  if (-not $hit -and ($all | Where-Object { Test-New $_ })) { throw $tooNew }
  $hit
}
function Select-App {
  Add-Type -AssemblyName System.Windows.Forms
  $pick = New-Object System.Windows.Forms.FolderBrowserDialog
  $pick.Description = 'Choose the folder that has openVaim.exe in it'
  $ok = $pick.ShowDialog() -eq 'OK'
  if ($ok -and (Test-New $pick.SelectedPath)) { throw $tooNew }
  if (-not $ok -or -not (Test-App $pick.SelectedPath)) { throw 'No folder with openVaim.exe was chosen. Nothing was changed.' }
  $pick.SelectedPath
}
function Install-App {
  $file = Join-Path $env:TEMP 'openVaim-Setup.exe'
  if (-not ((Test-Path -LiteralPath $file) -and (Get-Sha $file) -eq $SetupSha)) {
    'Downloading the official openVaim 1.6.2 (332 MB)...' | Out-Host
    & curl.exe -L --fail --retry 3 -o $file $SetupUrl | Out-Host
    if ($LASTEXITCODE -ne 0) { throw 'The download failed. Check your internet connection and try again.' }
  }
  if ((Get-Sha $file) -ne $SetupSha) { throw 'The downloaded setup is not the official file, so it was not started. Try again.' }
  'Starting the official setup. Follow its steps.' | Out-Host
  Start-Process -FilePath $file -Wait
  '' | Out-Host
  'If openVaim opened by itself, CLOSE it now. If it offers an update, press Cancel: the update would leave the mod out.' | Out-Host
  [void](Read-Host 'When openVaim is closed, press Enter here to put the mod in')
}

if ($Folder) { if (Test-New $Folder) { throw $tooNew }; if (-not (Test-App $Folder)) { throw "openVaim.exe was not found in $Folder" } }
else {
  $Folder = Find-App
  if (-not $Folder -and -not $Restore) {
    $answer = Read-Host 'openVaim was not found on this PC. Install it now? (Y = yes, N = I have it, let me choose the folder)'
    if ($answer -match '^\s*(y|yes)?\s*$') { Install-App; $Folder = Find-App }
  }
  if (-not $Folder) { $Folder = Select-App }
}
"openVaim folder: $Folder"
$exe = (Join-Path $Folder 'openVaim.exe')
if (Get-Process openVaim -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $exe }) { throw 'openVaim is running. Close it and start this again.' }

$target = Join-Path $Folder 'resources\app.asar'
$backup = "$target.original"
if ($Restore) {
  if (-not (Test-Path -LiteralPath $backup)) { throw 'There is no backup (app.asar.original) to put back.' }
  if ((Get-Sha $backup) -ne $original) { throw 'The backup is not the original 1.6.2 file. Nothing was changed.' }
  Copy-Item -LiteralPath $backup $target -Force
  if ((Get-Sha $target) -ne $original) { throw 'The copy failed. Try again.' }
  'The original openVaim is back.'; return
}

$source = Join-Path $PSScriptRoot 'app.asar'
if ((Get-Sha $source) -ne $modded) { throw 'app.asar in this folder is damaged or incomplete. Download it again.' }
$now = Get-Sha $target
if ($now -eq $modded) { 'This version is already installed.'; return }
if ($now -eq $original) { Copy-Item -LiteralPath $target $backup -Force }
elseif (-not ((Test-Path -LiteralPath $backup) -and (Get-Sha $backup) -eq $original)) { throw 'This is not openVaim 1.6.2, so the mod does not fit it. Nothing was changed.' }
if ((Get-Sha $backup) -ne $original) { throw 'The backup failed. Nothing was changed.' }
Copy-Item -LiteralPath $source $target -Force
if ((Get-Sha $target) -ne $modded) { Copy-Item -LiteralPath $backup $target -Force; throw 'The copy failed, the original was put back.' }
'The mod is installed. Start openVaim as usual; on a new PC it first downloads the game (about 20 GB).'
'Check: the training lobby has a BOTS button at the top, and Esc in a round shows the playlist and the drill settings. If not, the mod is not running.'
