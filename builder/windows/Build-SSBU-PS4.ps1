# The Windows side of the builder: sets up WSL 2 with Ubuntu 24.04, asks where your dump is, and runs
# builder/build.sh inside WSL. Started by "Build SSBU for PS4.bat".
#
#   Build-SSBU-PS4.ps1 [-Game <folder>] [-Keys <folder>] [-Firmware <folder>] [-Distro Ubuntu-24.04]
#                      [-Version 01.06] [-Jobs <n>] [-From <stage>]
#
# Your answers are remembered in builder\windows\last-run.json (paths only; delete it to be asked again).
# Nothing of your game leaves this PC.
param(
    [string]$Game = "",
    [string]$Keys = "",
    [string]$Firmware = "",
    [string]$Distro = "Ubuntu-24.04",
    [string]$Version = "",
    [int]$Jobs = 0,
    [string]$From = "",
    [string]$RepoUrl = "https://github.com/brendongl/ssbu-ps4-pro.git"
)
$ErrorActionPreference = "Stop"
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
$Saved = Join-Path $Here "last-run.json"

function Say($text) { Write-Host ""; Write-Host "== $text" -ForegroundColor Cyan }
function Stop-With($text) { Write-Host ""; Write-Host "STOPPED: $text" -ForegroundColor Yellow; exit 1 }

Write-Host "SSBU for PS4 Pro - builder" -ForegroundColor Green
Write-Host "Builds an installable PS4 package from YOUR OWN dump of Super Smash Bros. Ultimate."
Write-Host "No game files, keys or firmware come with this tool, and none are uploaded anywhere."
Write-Host "The package it makes contains code from your copy of the game: it is for your own console only."

# --- 1. WSL 2 -------------------------------------------------------------------------------------------------
Say "Checking WSL 2"
$build = [Environment]::OSVersion.Version.Build
if ($build -lt 19041) { Stop-With "Windows 10 version 2004 (build 19041) or newer is needed for WSL 2. This PC has build $build." }
$wsl = Get-Command wsl.exe -ErrorAction SilentlyContinue
if (-not $wsl) { Stop-With "wsl.exe was not found. Open PowerShell as Administrator, run:  wsl --install -d $Distro  then restart the PC and start this again." }

# wsl.exe prints UTF-16; ask for UTF-8 so the list can be read
$env:WSL_UTF8 = "1"
$distros = @()
try { $distros = @(& wsl.exe --list --quiet 2>$null | ForEach-Object { $_.Trim() } | Where-Object { $_ }) } catch { $distros = @() }
if ($distros -notcontains $Distro) {
    Write-Host "The Linux system '$Distro' is not installed yet."
    Write-Host "Windows will now install it (about 1 GB). It may ask for administrator rights, and it will ask you"
    Write-Host "to choose a Linux user name and password: remember the password, the builder asks for it once."
    $answer = Read-Host "Install $Distro now? (Y/N)"
    if ($answer -notmatch '^[Yy]') { Stop-With "WSL with $Distro is needed. Nothing was changed." }
    & wsl.exe --install -d $Distro
    Write-Host ""
    Write-Host "When Ubuntu has finished setting up (and after a restart, if Windows asked for one),"
    Write-Host "start 'Build SSBU for PS4.bat' again."
    exit 0
}
& wsl.exe -d $Distro -- true
if ($LASTEXITCODE -ne 0) { Stop-With "'$Distro' did not start. Open it once from the Start menu to finish its setup, then start this again." }

# --- 2. Where your dump is ------------------------------------------------------------------------------------
if (Test-Path $Saved) {
    try {
        $last = Get-Content $Saved -Raw | ConvertFrom-Json
        if (-not $Game) { $Game = $last.Game }
        if (-not $Keys) { $Keys = $last.Keys }
        if (-not $Firmware) { $Firmware = $last.Firmware }
    } catch { }
}
Add-Type -AssemblyName System.Windows.Forms
function Ask-Folder($title, $current) {
    if ($current -and (Test-Path $current)) { return $current }
    $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
    $dialog.Description = $title
    $dialog.ShowNewFolderButton = $false
    if ($dialog.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { Stop-With "No folder chosen." }
    return $dialog.SelectedPath
}
Say "Your game files (from your own Switch)"
$Game = Ask-Folder "Your SSBU dump: the folder with the base game (.xci or .nsp), the update and your DLC" $Game
$Keys = Ask-Folder "The folder with your prod.keys and title.keys" $Keys
$Firmware = Ask-Folder "Your Switch firmware dump (the folder of .nca files)" $Firmware
foreach ($name in "prod.keys", "title.keys") {
    if (-not (Test-Path (Join-Path $Keys $name))) { Stop-With "$name is not in $Keys" }
}
@{ Game = $Game; Keys = $Keys; Firmware = $Firmware } | ConvertTo-Json | Set-Content -Encoding UTF8 $Saved
Write-Host "  game:     $Game"
Write-Host "  keys:     $Keys"
Write-Host "  firmware: $Firmware"

# Windows paths as WSL sees them (C:\a\b -> /mnt/c/a/b), and commands handed to WSL as a script file in its own
# /tmp: nothing with spaces or quotes ever goes on wsl.exe's command line.
function To-Wsl($path) {
    $full = [System.IO.Path]::GetFullPath($path)
    if ($full -match '^([A-Za-z]):\\(.*)$') {
        return "/mnt/" + $Matches[1].ToLower() + "/" + ($Matches[2] -replace '\\', '/').TrimEnd('/')
    }
    Stop-With "$path is not on a local drive (a network share cannot be read from WSL): copy it to a local drive first."
}
function Sh-Quote($text) { return "'" + ($text -replace "'", "'\''") + "'" }
function Run-InWsl($name, $body) {
    $unc = "\\wsl$\$Distro\tmp\$name"
    $text = ($body -replace "`r", "")
    [System.IO.File]::WriteAllText($unc, $text, (New-Object System.Text.UTF8Encoding($false)))
    & wsl.exe -d $Distro -- bash "/tmp/$name"
}
$gameW = Sh-Quote (To-Wsl $Game)
$keysW = Sh-Quote (To-Wsl $Keys)
$firmW = Sh-Quote (To-Wsl $Firmware)

# --- 3. Room ----------------------------------------------------------------------------------------------------
Say "Checking space and memory"
$probe = @"
for d in $gameW $keysW $firmW; do [ -d "`$d" ] || echo "MISSING=`$d"; done
echo "FREE_KB=`$(df -Pk "`$HOME" | awk 'NR==2{print `$4}')"
echo "MEM_KB=`$(awk '/MemTotal/{print `$2}' /proc/meminfo)"
echo "LINUX_USER=`$(whoami)"
"@
$info = @{}
foreach ($line in @(Run-InWsl "ssbu-probe.sh" $probe)) {
    if ($line -match '^([A-Z_]+)=(.*)$') { $info[$Matches[1]] = $Matches[2].Trim() }
}
if ($info.ContainsKey("MISSING")) { Stop-With "WSL cannot see $($info['MISSING']). Put your game files on an internal drive (C:, D:) and start again." }
if (-not $info.ContainsKey("FREE_KB")) { Stop-With "WSL did not answer. Open '$Distro' once from the Start menu, then start this again." }
$freeGb = [math]::Floor([double]$info["FREE_KB"] / 1048576)
$memGb = [math]::Floor([double]$info["MEM_KB"] / 1048576)
Write-Host "  $freeGb GB free inside WSL, $memGb GB of memory for WSL"
if ($freeGb -lt 120) {
    Write-Host "  The build needs about 150 GB inside WSL (on the drive Windows keeps WSL on, usually C:)." -ForegroundColor Yellow
    $answer = Read-Host "Carry on anyway? (Y/N)"
    if ($answer -notmatch '^[Yy]') { exit 1 }
}
if ($memGb -lt 12) {
    Write-Host "  WSL has little memory: the build will use fewer jobs and take longer." -ForegroundColor Yellow
    Write-Host "  (WSL uses half of the PC's memory by default; the file .wslconfig in your user folder can raise it.)"
}

# --- 4. The build -------------------------------------------------------------------------------------------------
Say "Building inside WSL (the first run takes several hours; it can be stopped and started again)"
Write-Host "Ubuntu asks for your Linux password once, to install the compilers."
$extra = ""
if ($Version) { $extra += " --version " + (Sh-Quote $Version) }
if ($Jobs -gt 0) { $extra += " --jobs $Jobs" }
if ($From) { $extra += " --from " + (Sh-Quote $From) }
$repoQ = Sh-Quote $RepoUrl
$run = @"
set -e
command -v git >/dev/null || sudo apt-get install -y -qq git
if [ -d "`$HOME/ssbu-ps4-pro/.git" ]; then
    git -C "`$HOME/ssbu-ps4-pro" pull -q --ff-only || echo "(could not update the builder: using the copy already here)"
else
    git clone -q $repoQ "`$HOME/ssbu-ps4-pro"
fi
exec bash "`$HOME/ssbu-ps4-pro/builder/build.sh" --game $gameW --keys $keysW --firmware $firmW$extra
"@
Run-InWsl "ssbu-run-build.sh" $run
if ($LASTEXITCODE -ne 0) {
    Write-Host ""
    Write-Host "The build stopped with an error (see the lines above; the logs are in ~/ssbu-ps4-work/logs inside WSL)." -ForegroundColor Yellow
    Write-Host "Start 'Build SSBU for PS4.bat' again to carry on from the step that failed."
    exit 1
}

# --- 5. Where the result is ---------------------------------------------------------------------------------------
$user = $info["LINUX_USER"]
$outDir = "\\wsl$\$Distro\home\$user\ssbu-ps4-work\out"
Say "Done"
Write-Host "Your package and game data are in:"
Write-Host "  $outDir" -ForegroundColor Green
Write-Host ""
Write-Host "On the PS4 (GoldHEN, FTP server on, port 2121), with an FTP program such as FileZilla:"
Write-Host "  1. copy the CONTENTS of  data\SSBU  to  /data/SSBU   (about 18 GB)"
Write-Host "  2. copy  SSBU-vXX.YY.pkg  to  /data/pkg  and install it with GoldHEN's Package Installer"
Write-Host "  3. turn Boost Mode on (Settings > System) and start SSBU"
Write-Host ""
Write-Host "These files are made from YOUR copy of the game. They are for your own console only. Never share them." -ForegroundColor Yellow
try { Start-Process explorer.exe $outDir } catch { }
