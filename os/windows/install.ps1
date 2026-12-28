<#
.SYNOPSIS
  Windows host setup for stildeeneca17-dots.

.DESCRIPTION
  Prepares the Windows side only: checks WSL 2 and Ubuntu, installs WezTerm, the MesloLGS Nerd Font,
  win32yank (Neovim clipboard) and, with -WithDocker / -WithOrca, Docker Desktop and Orca Desktop.
  Copies wezterm.lua to %USERPROFILE%\.config\wezterm\. Fish, tmux, Neovim, OpenCode and the rest are
  installed inside Ubuntu with ./install.sh.

  Runs on Windows PowerShell 5.1 and PowerShell 7. Does not need to run as administrator: installers
  that need it (WezTerm, Docker Desktop, Orca, wsl --update) ask for elevation themselves.

.PARAMETER DryRun
  Show every action without downloading, installing or copying anything.

.PARAMETER WithDocker
  Also install Docker Desktop (WSL 2 engine). Without it, Docker is only checked.

.PARAMETER WithOrca
  Also install Orca Desktop (https://github.com/stablyai/orca). Without it, Orca is only checked.

.PARAMETER Help
  Show this help.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File os\windows\install.ps1 -DryRun

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File os\windows\install.ps1 -WithDocker -WithOrca
#>
[CmdletBinding()]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '', Justification = 'Interactive installer output')]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', 'WithDocker', Justification = 'Read inside Install-DockerDesktop; the rule does not follow script-scope parameters into functions')]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', 'WithOrca', Justification = 'Read inside Install-Orca; the rule does not follow script-scope parameters into functions')]
param(
  [switch]$DryRun,
  [switch]$WithDocker,
  [switch]$WithOrca,
  [switch]$Help
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'   # Invoke-WebRequest is very slow with the progress bar
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

if ($Help) {
  Get-Help -Detailed $PSCommandPath
  exit 0
}

$RepoDir = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$BackupDir = Join-Path $env:USERPROFILE (".stildeeneca_backup_" + (Get-Date -Format 'yyyyMMdd_HHmmss'))
$script:Changes = 0
$script:Warnings = New-Object System.Collections.Generic.List[string]
$script:ActionsRequired = New-Object System.Collections.Generic.List[string]
$script:BackupCreated = $false

# Pinned Nerd Fonts release. Hashes come from the release's Meslo.tar.xz (checked against its SHA-256).
$FontTag = 'v3.5.1'
$FontFiles = [ordered]@{
  'MesloLGSNerdFontMono-Regular.ttf'    = @{ Name = 'MesloLGS Nerd Font Mono (TrueType)'; Sha256 = 'd14fdc035e41392917b9d665f91af5570b717191b63875532b5bb1b5d5aafcf8' }
  'MesloLGSNerdFontMono-Bold.ttf'       = @{ Name = 'MesloLGS Nerd Font Mono Bold (TrueType)'; Sha256 = '640778cf27cf13d44f29d8d7cfddfdbd2979d6fce30732295d9ee5d610b000c4' }
  'MesloLGSNerdFontMono-Italic.ttf'     = @{ Name = 'MesloLGS Nerd Font Mono Italic (TrueType)'; Sha256 = '11d958b5b54017a9e896f8a159b37a24b8998b1937577160a56f2ec2fb2a3f8b' }
  'MesloLGSNerdFontMono-BoldItalic.ttf' = @{ Name = 'MesloLGS Nerd Font Mono Bold Italic (TrueType)'; Sha256 = 'f6f421d599ab25cac00f88eb9a7ed5ff56bc8f618dfe0642a59ca6d033798648' }
}

# ============================================================
#   OUTPUT
# ============================================================

function Write-Step([string]$Text) { Write-Host ''; Write-Host "  $Text" -ForegroundColor Cyan }
function Write-Ok([string]$Text) { Write-Host "  [ok]   $Text" -ForegroundColor Green }
function Write-Skip([string]$Text) { Write-Host "  [skip] $Text" -ForegroundColor DarkGray }
function Write-Info([string]$Text) { Write-Host "  >      $Text" }
function Add-Warning([string]$Text) {
  Write-Host "  [warn] $Text" -ForegroundColor Yellow
  $script:Warnings.Add($Text)
}
function Add-ActionRequired([string]$Text) { $script:ActionsRequired.Add($Text) }
function Exit-Installer([string]$Text) {
  Write-Host "  [fail] $Text" -ForegroundColor Red
  exit 1
}

# Count one change (or one change that -DryRun would make). Returns $true when it should be applied.
function Register-Change([string]$DryRunText) {
  $script:Changes++
  if ($DryRun) {
    Write-Info "[dry-run] $DryRunText"
    return $false
  }
  return $true
}

# ============================================================
#   HELPERS
# ============================================================

# Run a native command without PowerShell 5.1 turning its stderr into terminating errors.
function Invoke-Native([string]$FilePath, [string[]]$Arguments) {
  $previous = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  try {
    $output = & $FilePath @Arguments 2>&1 | ForEach-Object { "$_" }
    return [pscustomobject]@{ ExitCode = $LASTEXITCODE; Output = @($output) }
  } finally {
    $ErrorActionPreference = $previous
  }
}

function Test-Command([string]$Name) {
  return [bool](Get-Command $Name -ErrorAction SilentlyContinue)
}

function Test-AnyPath([string[]]$Paths) {
  foreach ($p in $Paths) { if ($p -and (Test-Path -LiteralPath $p)) { return $true } }
  return $false
}

function Backup-File([string]$Path) {
  $relative = $Path.Substring($env:USERPROFILE.Length).TrimStart('\')
  $dest = Join-Path $BackupDir $relative
  New-Item -ItemType Directory -Force -Path (Split-Path $dest) | Out-Null
  Move-Item -LiteralPath $Path -Destination $dest
  Add-Content -LiteralPath (Join-Path $BackupDir 'MANIFEST') -Value "$Path`t$dest"
  $script:BackupCreated = $true
  Write-Info "Backed up ~\$relative"
}

$script:HasWinget = Test-Command 'winget.exe'

# Install-WingetPackage <id> <label>; returns $true on success
function Install-WingetPackage([string]$Id, [string]$Label) {
  if (-not $script:HasWinget) {
    Add-Warning "$Label not installed: winget is missing. Install 'App Installer' from the Microsoft Store, then rerun"
    return $false
  }
  if (-not (Register-Change "Would run: winget install --id $Id -e")) { return $false }
  Write-Info "Installing $Label with winget (it may ask for administrator rights)..."
  $result = Invoke-Native 'winget.exe' @('install', '--id', $Id, '-e', '--source', 'winget',
    '--accept-package-agreements', '--accept-source-agreements', '--disable-interactivity')
  if ($result.ExitCode -eq 0) {
    Write-Ok "$Label installed"
    return $true
  }
  Add-Warning "$Label install failed (winget exit $($result.ExitCode)). Run: winget install --id $Id -e"
  return $false
}

# ============================================================
#   CHECKS
# ============================================================

function Test-WindowsVersion {
  Write-Step 'Windows'
  $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
  $build = [int]$cv.CurrentBuildNumber
  if ($build -lt 19041) {
    Exit-Installer "Windows build $build is too old for WSL 2. Needs Windows 10 version 2004 (build 19041) or Windows 11."
  }
  $edition = if ($build -ge 22000) { 'Windows 11' } else { 'Windows 10' }   # ProductName says "Windows 10" on 11 too
  $release = if ($cv.PSObject.Properties.Name -contains 'DisplayVersion') { " $($cv.DisplayVersion)" } else { '' }
  Write-Ok "$edition$release, build $build, $env:PROCESSOR_ARCHITECTURE"

  $cs = Get-CimInstance Win32_ComputerSystem
  if (-not $cs.HypervisorPresent) {
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    if (-not $cpu.VirtualizationFirmwareEnabled) {
      Add-Warning 'CPU virtualization looks disabled. Enable it in the BIOS/UEFI (Intel VT-x / AMD-V); WSL 2 and Docker Desktop need it'
    }
  }
}

function Get-WslDistro {
  $root = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss'
  if (-not (Test-Path $root)) { return @() }
  $distros = foreach ($key in Get-ChildItem $root) {
    $p = Get-ItemProperty $key.PSPath
    if ($p.PSObject.Properties.Name -contains 'DistributionName') {
      $version = 2
      if ($p.PSObject.Properties.Name -contains 'Version') { $version = [int]$p.Version }
      [pscustomobject]@{ Name = $p.DistributionName; Version = $version }
    }
  }
  # Docker Desktop registers internal distros; they are not workspaces
  return @($distros | Where-Object { $_.Name -notlike 'docker-desktop*' })
}

function Get-WslVersion {
  $env:WSL_UTF8 = '1'   # otherwise wsl.exe prints UTF-16
  $result = Invoke-Native 'wsl.exe' @('--version')
  if ($result.ExitCode -ne 0) { return $null }   # inbox WSL (pre-Store) has no --version
  foreach ($line in $result.Output) {
    if ($line -match '(\d+\.\d+\.\d+)') { return [version]$Matches[1] }
  }
  return $null
}

function Test-Wsl {
  Write-Step 'WSL 2 + Ubuntu'
  if (-not (Test-Command 'wsl.exe')) {
    Exit-Installer 'wsl.exe not found. This Windows edition does not include WSL.'
  }

  $distros = @(Get-WslDistro)   # @() keeps it an array when there is only one distro
  $ubuntu = @($distros | Where-Object { $_.Name -like 'Ubuntu*' })
  $script:Distro = $null
  $script:DistroVersion = 0

  if ($distros.Count -eq 0) {
    Add-Warning 'No WSL distribution installed'
    Add-ActionRequired 'Install WSL + Ubuntu: open PowerShell as Administrator and run  wsl --install -d Ubuntu  then restart Windows, open Ubuntu from the Start menu, create your Linux user and rerun this script'
    return
  }
  if ($ubuntu.Count -eq 0) {
    Add-Warning ("No Ubuntu distribution (found: " + (($distros | ForEach-Object { $_.Name }) -join ', ') + '). The dotfiles support Ubuntu and Debian; WezTerm will open the first one')
  }
  $chosen = if ($ubuntu.Count -gt 0) { $ubuntu[0] } else { $distros[0] }
  $script:Distro = $chosen.Name
  $script:DistroVersion = $chosen.Version
  if ($chosen.Version -ne 2) {
    Add-Warning "$($chosen.Name) runs on WSL 1. Convert it (keeps your files) with: wsl --set-version $($chosen.Name) 2  - see https://learn.microsoft.com/windows/wsl/install"
  } else {
    Write-Ok "$($chosen.Name) on WSL 2"
  }

  $version = Get-WslVersion
  $minimum = [version]'2.1.5'   # Docker Desktop minimum
  if ($version -and $version -ge $minimum) {
    Write-Ok "WSL $version"
  } else {
    $shown = if ($version) { "$version" } else { 'unknown (inbox WSL)' }
    if (Register-Change "Would run: wsl --update (WSL $shown, needs $minimum or later)") {
      Write-Info "Updating WSL ($shown)..."
      $result = Invoke-Native 'wsl.exe' @('--update')
      if ($result.ExitCode -eq 0) {
        Write-Ok 'WSL updated'
        Add-ActionRequired 'Restart WSL so the update applies: wsl --shutdown'
      } else {
        Add-Warning 'wsl --update failed. Run it from PowerShell as Administrator'
      }
    }
  }
}

# ============================================================
#   INSTALL STEPS
# ============================================================

function Install-WezTerm {
  Write-Step 'WezTerm'
  $paths = @(
    (Join-Path $env:ProgramFiles 'WezTerm\wezterm.exe'),
    (Join-Path $env:LOCALAPPDATA 'Programs\WezTerm\wezterm.exe')
  )
  if ((Test-Command 'wezterm.exe') -or (Test-AnyPath $paths)) {
    Write-Skip 'WezTerm already installed'
    return
  }
  Install-WingetPackage 'wez.wezterm' 'WezTerm' | Out-Null
}

function Install-Win32Yank {
  Write-Step 'win32yank (Neovim clipboard in WSL)'
  $link = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links\win32yank.exe'
  if ((Test-Command 'win32yank.exe') -or (Test-Path -LiteralPath $link)) {
    Write-Skip 'win32yank already installed'
    return
  }
  if (Install-WingetPackage 'equalsraf.win32yank' 'win32yank') {
    Add-ActionRequired 'Restart WSL so it sees win32yank on PATH: wsl --shutdown'
  }
}

function Install-NerdFont {
  Write-Step 'MesloLGS Nerd Font'
  $userFonts = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
  $systemFonts = Join-Path $env:windir 'Fonts'
  $regPath = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'

  $missing = @($FontFiles.Keys | Where-Object {
      -not (Test-AnyPath @((Join-Path $userFonts $_), (Join-Path $systemFonts $_)))
    })
  if ($missing.Count -eq 0) {
    Write-Skip 'MesloLGS Nerd Font Mono already installed'
    return
  }
  if (-not (Register-Change "Would install $($missing.Count) font file(s) for the current user (Nerd Fonts $FontTag)")) { return }

  New-Item -ItemType Directory -Force -Path $userFonts | Out-Null
  if (-not (Test-Path $regPath)) { New-Item -Path $regPath -Force | Out-Null }
  $tmp = Join-Path ([IO.Path]::GetTempPath()) ("dots-fonts-" + [guid]::NewGuid())
  New-Item -ItemType Directory -Path $tmp | Out-Null
  try {
    foreach ($file in $missing) {
      $url = "https://raw.githubusercontent.com/ryanoasis/nerd-fonts/$FontTag/patched-fonts/Meslo/S/$file"
      $download = Join-Path $tmp $file
      Invoke-WebRequest -Uri $url -OutFile $download -UseBasicParsing
      $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $download).Hash.ToLowerInvariant()
      if ($hash -ne $FontFiles[$file].Sha256) {
        Add-Warning "Checksum mismatch for $file - not installed"
        continue
      }
      $target = Join-Path $userFonts $file
      Copy-Item -LiteralPath $download -Destination $target -Force
      New-ItemProperty -Path $regPath -Name $FontFiles[$file].Name -Value $target -PropertyType String -Force | Out-Null
    }
    Write-Ok 'MesloLGS Nerd Font Mono installed (restart WezTerm if it was open)'
  } catch {
    Add-Warning "Font install failed: $($_.Exception.Message). Download it from https://github.com/ryanoasis/nerd-fonts/releases"
  } finally {
    Remove-Item -Recurse -Force -LiteralPath $tmp -ErrorAction SilentlyContinue
  }
}

function Copy-WezTermConfig {
  Write-Step 'wezterm.lua'
  $source = Join-Path $RepoDir 'home\.config\wezterm\wezterm.lua'
  $target = Join-Path $env:USERPROFILE '.config\wezterm\wezterm.lua'
  if (-not (Test-Path -LiteralPath $source)) { Exit-Installer "Missing in repo: $source" }

  if ($env:WEZTERM_CONFIG_FILE) {
    Add-Warning "WEZTERM_CONFIG_FILE is set ($env:WEZTERM_CONFIG_FILE), so WezTerm ignores ~\.config\wezterm\wezterm.lua"
  }
  # WezTerm prefers ~\.config\wezterm\wezterm.lua, so an old ~\.wezterm.lua would be silently ignored
  $legacy = Join-Path $env:USERPROFILE '.wezterm.lua'
  if (Test-Path -LiteralPath $legacy) {
    if (Register-Change 'Would move ~\.wezterm.lua to the backup (WezTerm would ignore it)') {
      Backup-File $legacy
      Add-Warning "Your previous ~\.wezterm.lua was moved to $BackupDir. Merge anything you need into home\.config\wezterm\wezterm.lua"
    }
  }

  if (Test-Path -LiteralPath $target) {
    $same = (Get-FileHash -LiteralPath $source).Hash -eq (Get-FileHash -LiteralPath $target).Hash
    if ($same) {
      Write-Skip '~\.config\wezterm\wezterm.lua is up to date'
      return
    }
    if (-not (Register-Change 'Would back up and replace ~\.config\wezterm\wezterm.lua')) { return }
    Backup-File $target
  } elseif (-not (Register-Change 'Would copy wezterm.lua to ~\.config\wezterm\wezterm.lua')) {
    return
  }
  New-Item -ItemType Directory -Force -Path (Split-Path $target) | Out-Null
  Copy-Item -LiteralPath $source -Destination $target
  Write-Ok 'wezterm.lua copied (WezTerm reloads it automatically)'
}

function Install-DockerDesktop {
  Write-Step 'Docker Desktop'
  $paths = @(
    (Join-Path $env:ProgramFiles 'Docker\Docker\Docker Desktop.exe'),
    (Join-Path $env:LOCALAPPDATA 'Programs\DockerDesktop\Docker Desktop.exe')
  )
  if (Test-AnyPath $paths) {
    Write-Skip 'Docker Desktop already installed'
  } elseif (-not $WithDocker) {
    Write-Skip 'Docker Desktop not installed (add -WithDocker to install it)'
    return
  } elseif (-not (Install-WingetPackage 'Docker.DockerDesktop' 'Docker Desktop')) {
    return
  }

  # Ask the distro itself whether it can reach the engine through the WSL integration
  if ($script:Distro) {   # read-only probe, also useful in -DryRun
    $probe = Invoke-Native 'wsl.exe' @('-d', $script:Distro, '--exec', 'sh', '-c', 'docker info >/dev/null 2>&1 && [ $(command -v docker) = /usr/bin/docker ]')
    if ($probe.ExitCode -eq 0) {
      Write-Ok "Docker works inside $($script:Distro) (WSL 2 engine)"
      return
    }
  }
  $distroName = if ($script:Distro) { $script:Distro } else { 'your Ubuntu distro' }
  Add-ActionRequired ("Docker Desktop: open it, check Settings > General > 'Use WSL 2 based engine', then Settings > Resources > WSL Integration > enable $distroName > Apply & restart. Test inside Ubuntu: docker run --rm hello-world")
}

function Install-Orca {
  Write-Step 'Orca Desktop'
  $paths = @(
    (Join-Path $env:LOCALAPPDATA 'Programs\orca\Orca.exe'),
    (Join-Path $env:ProgramFiles 'Orca\Orca.exe')
  )
  $script:OrcaReady = $false
  if (Test-AnyPath $paths) {
    Write-Skip 'Orca Desktop already installed'
    $script:OrcaReady = $true
  } elseif (-not $WithOrca) {
    Write-Skip 'Orca Desktop not installed (add -WithOrca to install it)'
    return
  } elseif (Install-WingetPackage 'StablyAI.Orca' 'Orca Desktop') {
    $script:OrcaReady = $true
  } elseif ($DryRun) {
    $script:OrcaReady = $true   # so the dry run also shows the WSL host step
  } else {
    return
  }
  if ($script:Distro -and $script:DistroVersion -ne 2) {
    Add-Warning "Orca can only use WSL 2 distros as hosts; convert $($script:Distro) first (see above)"
  }
}

# ============================================================
#   RUN
# ============================================================

Write-Host ''
Write-Host '  ------------------------------------------------------' -ForegroundColor Cyan
Write-Host '    stildeeneca17-dots - Windows host' -ForegroundColor White
Write-Host '  ------------------------------------------------------' -ForegroundColor Cyan
if ($DryRun) { Write-Host '  DRY RUN - no changes will be made' -ForegroundColor Yellow }

Test-WindowsVersion
Test-Wsl
Install-WezTerm
Install-NerdFont
Install-Win32Yank
Copy-WezTermConfig
Install-DockerDesktop
Install-Orca

Write-Host ''
Write-Host '  ------------------------------------------------------' -ForegroundColor Green
if ($DryRun) {
  Write-Host "    Dry run complete - $script:Changes change(s) would be made" -ForegroundColor White
} else {
  Write-Host "    Done - $script:Changes change(s)" -ForegroundColor White
}
Write-Host '  ------------------------------------------------------' -ForegroundColor Green
if ($script:BackupCreated) {
  Write-Host "  Replaced files were moved to: $BackupDir (see MANIFEST)" -ForegroundColor DarkGray
}
if ($script:Warnings.Count -gt 0) {
  Write-Host ''
  Write-Host '  Warnings:' -ForegroundColor Yellow
  foreach ($w in $script:Warnings) { Write-Host "  - $w" }
}

Write-Host ''
Write-Host '  Next steps:' -ForegroundColor White
$n = 1
foreach ($a in $script:ActionsRequired) { Write-Host "  $n. $a"; $n++ }
Write-Host "  $n. Open WezTerm (it starts in Ubuntu) and install the dotfiles inside Linux:"
Write-Host '       sudo apt update && sudo apt install -y git'
Write-Host '       git clone https://github.com/stildeeneca17/stildeeneca17-dots.git ~/dotfiles'
Write-Host '       cd ~/dotfiles && ./install.sh --dry-run --profile core,ai'
$n++
if ($script:OrcaReady) {
  $hostName = if ($script:Distro) { $script:Distro } else { 'Ubuntu' }
  Write-Host "  $n. Orca: add $hostName as a WSL host, so git, terminals and agents run inside Linux:"
  Write-Host '       open Orca > Settings > Remote hosts > WSL hosts > Add WSL distro'
  Write-Host "       pick $hostName > Add host (first setup takes about a minute), keep 'Connect on launch' on."
  Write-Host "       It should show '$hostName (WSL)' as Connected. Then add your projects from that host."
}
Write-Host ''
