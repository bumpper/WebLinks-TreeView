# WebLinks installer for Windows (PowerShell 5.1 or later).
# macOS and Linux users: run INSTALL.sh instead.
#
# What it does:
#   1. Checks the pre-requirements: Git and a web server (IIS, Windows' built-in server).
#      WebLinks is a static HTML/JavaScript app, so it needs NO Node.js, PHP or database.
#   2. Offers to install anything missing, and offers an optional upgrade when a
#      newer stable Git is available.
#   3. Downloads the latest WebLinks from GitHub into <web root>\weblinks.
#
# Usage (run PowerShell as Administrator so IIS and C:\inetpub can be written):
#   powershell -ExecutionPolicy Bypass -File .\INSTALL.ps1 [-Yes] [-DryRun] [-WebRoot DIR]
#
#   -Yes      accept all install/upgrade prompts non-interactively
#   -DryRun   show what would happen without changing anything
#   -WebRoot  override the web document root (default: C:\inetpub\wwwroot)
param(
  [switch]$Yes,
  [switch]$DryRun,
  [string]$WebRoot = "",
  [switch]$Help
)

$ErrorActionPreference = 'Continue'
$RepoUrl = 'https://github.com/bumpper/WebLinks-TreeView.git'
$AppName = 'WebLinks'
$AppSlug = 'weblinks'

function Show-Usage {
  Get-Content -LiteralPath $PSCommandPath | Select-Object -Skip 1 -First 17 | ForEach-Object { $_ -replace '^# ?', '' }
}

if ($Help) { Show-Usage; exit 0 }

function Write-Step([string]$msg) { Write-Host ""; Write-Host ("== " + $msg + " ==") -ForegroundColor Cyan }
function Write-Ok([string]$msg) { Write-Host $msg -ForegroundColor Green }
function Write-Warn([string]$msg) { Write-Host ("WARNING: " + $msg) -ForegroundColor Yellow }
function Write-Fail([string]$msg) { Write-Host ("ERROR: " + $msg) -ForegroundColor Red }

function Ask-YesNo {
  param([string]$Question, [bool]$DefaultYes = $true)
  if ($Yes) { return $true }
  $defaultText = if ($DefaultYes) { 'Y' } else { 'N' }
  if ($DryRun) {
    Write-Host ("  [dry-run] would ask: " + $Question + " (default " + $defaultText + ")")
    return $DefaultYes
  }
  while ($true) {
    $hint = if ($DefaultYes) { '[Y/n]' } else { '[y/N]' }
    $ans = Read-Host ($Question + ' ' + $hint)
    if ([string]::IsNullOrWhiteSpace($ans)) { return $DefaultYes }
    switch ($ans.Trim().ToLowerInvariant()) {
      'y' { return $true }
      'yes' { return $true }
      'n' { return $false }
      'no' { return $false }
      default { Write-Host 'Please answer y or n.' }
    }
  }
}

function Test-IsAdmin {
  $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
  $principal = New-Object Security.Principal.WindowsPrincipal($identity)
  return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Assert-Admin([string]$action) {
  if ($DryRun) { return }
  if (-not (Test-IsAdmin)) {
    Write-Fail ("Administrator rights are required to " + $action + ". Close this window, open PowerShell as Administrator, and run INSTALL.ps1 again.")
    exit 1
  }
}

function Invoke-Dry([string]$desc, [scriptblock]$action) {
  if ($DryRun) {
    Write-Host ("  [dry-run] would run: " + $desc)
    return $true
  }
  try {
    & $action
    return $true
  } catch {
    Write-Warn ("Command failed: " + $_.Exception.Message)
    return $false
  }
}

function Get-GitExe {
  $cmd = Get-Command git -ErrorAction SilentlyContinue
  if ($cmd) { return $cmd.Source }
  $candidates = @(
    (Join-Path $env:ProgramFiles 'Git\cmd\git.exe'),
    (Join-Path ${env:ProgramFiles(x86)} 'Git\cmd\git.exe'),
    (Join-Path $env:LOCALAPPDATA 'Programs\Git\cmd\git.exe')
  )
  foreach ($c in $candidates) {
    if ($c -and (Test-Path -LiteralPath $c)) { return $c }
  }
  return $null
}

function Get-GitVersion {
  $exe = Get-GitExe
  if (-not $exe) { return $null }
  $out = & $exe --version 2>$null
  if ($LASTEXITCODE -eq 0 -and $out -match 'git version (\d+)\.(\d+)(?:\.(\d+))?') {
    $patch = if ($Matches[3]) { $Matches[3] } else { '0' }
    return ($Matches[1] + '.' + $Matches[2] + '.' + $patch)
  }
  return $null
}

function Get-LatestGitVersion {
  try {
    $release = Invoke-RestMethod -Uri 'https://api.github.com/repos/git-for-windows/git/releases/latest' `
      -Headers @{ 'User-Agent' = 'weblinks-installer' } -TimeoutSec 15 -ErrorAction Stop
    if ($release.tag_name -match '(\d+\.\d+\.\d+)') { return $Matches[1] }
  } catch {
    return $null
  }
  return $null
}

function Compare-Versions([string]$a, [string]$b) {
  try {
    $va = [version]$a
    $vb = [version]$b
    return $va.CompareTo($vb)
  } catch {
    return 0
  }
}

function Install-Git {
  $winget = Get-Command winget -ErrorAction SilentlyContinue
  if ($winget) {
    return (Invoke-Dry "winget install --id Git.Git --exact --source winget --accept-package-agreements --accept-source-agreements --silent" {
      & winget install --id Git.Git --exact --source winget --accept-package-agreements --accept-source-agreements --silent
    })
  }
  $choco = Get-Command choco -ErrorAction SilentlyContinue
  if ($choco) {
    return (Invoke-Dry "choco install git -y" { & choco install git -y })
  }
  Write-Fail "Neither winget (App Installer) nor Chocolatey was found. Install Git from https://git-scm.com/download/win and rerun this installer."
  return $false
}

function Upgrade-Git {
  $winget = Get-Command winget -ErrorAction SilentlyContinue
  if ($winget) {
    return (Invoke-Dry "winget upgrade --id Git.Git --exact --source winget --accept-package-agreements --accept-source-agreements --silent" {
      & winget upgrade --id Git.Git --exact --source winget --accept-package-agreements --accept-source-agreements --silent
    })
  }
  $choco = Get-Command choco -ErrorAction SilentlyContinue
  if ($choco) {
    return (Invoke-Dry "choco upgrade git -y" { & choco upgrade git -y })
  }
  Write-Warn "No package manager (winget or Chocolatey) is available to perform the upgrade."
  return $false
}

function Test-IIS {
  $appcmd = Join-Path $env:SystemRoot 'System32\inetsrv\appcmd.exe'
  return (Test-Path -LiteralPath $appcmd)
}

# ------------------------------------------------------------------- main
Write-Host ("$AppName installer (Windows)")
Write-Host ("Package manager: " + $(if (Get-Command winget -ErrorAction SilentlyContinue) { 'winget' } elseif (Get-Command choco -ErrorAction SilentlyContinue) { 'Chocolatey' } else { 'none' }) + $(if ($DryRun) { '  (dry run)' } else { '' }))
Write-Host "WebLinks is a static HTML/JavaScript app: it needs a web server to serve it, but no Node.js, PHP or database."

# --- Git ---------------------------------------------------------------
Write-Step "Checking Git"
$gitVersion = Get-GitVersion
if ($gitVersion) {
  Write-Ok ("Git is installed: " + $gitVersion)
  $latest = Get-LatestGitVersion
  if ($latest) {
    if ((Compare-Versions $latest $gitVersion) -gt 0) {
      Write-Host ("A newer stable Git is available: " + $latest + " (installed: " + $gitVersion + ").")
      if (Ask-YesNo "Would you like to upgrade Git? This is optional." $false) {
        $upgraded = Upgrade-Git
        if ($upgraded -and -not $DryRun) {
          $newVersion = Get-GitVersion
          if ($newVersion) { Write-Ok ("Git is now: " + $newVersion) }
        }
      } else {
        Write-Host "Keeping the installed Git version."
      }
    } else {
      Write-Ok ("Git is at the latest stable version (" + $latest + ").")
    }
  } else {
    Write-Host "Could not reach GitHub to check for a newer Git release; keeping the installed version."
  }
} else {
  Write-Host "Git is not installed. It is required to download WebLinks from GitHub."
  if (Ask-YesNo "Would you like to install the latest stable Git now?" $true) {
    Assert-Admin "install Git"
    $installed = Install-Git
    if ($installed) {
      $newVersion = Get-GitVersion
      if ($newVersion) {
        Write-Ok ("Git installed: " + $newVersion)
      } elseif (-not $DryRun) {
        Write-Fail "Git was installed but is not available yet. Close this window, open a new PowerShell window, and run INSTALL.ps1 again."
        exit 1
      }
    } elseif (-not $DryRun) {
      Write-Fail "Git installation failed. Install Git from https://git-scm.com/download/win and rerun this installer."
      exit 1
    }
  } else {
    Write-Fail "Git is required to continue. Install Git and rerun this installer."
    exit 1
  }
}

# --- Web server (IIS) --------------------------------------------------
Write-Step "Checking web server"
if (Test-IIS) {
  Write-Ok "IIS (Windows' built-in web server) is installed."
  Write-Host "IIS is a Windows feature and receives updates through Windows Update; there is no separate version to upgrade here."
} else {
  Write-Host "IIS is not installed. WebLinks needs a web server so it can be opened at http://localhost/weblinks/."
  if (Ask-YesNo "Would you like to install IIS (Windows' built-in web server) now?" $true) {
    Assert-Admin "install IIS"
    $ok = Invoke-Dry "Enable-WindowsOptionalFeature -Online -FeatureName IIS-WebServerRole -All -NoRestart" {
      Enable-WindowsOptionalFeature -Online -FeatureName IIS-WebServerRole -All -NoRestart | Out-Null
    }
    if ($ok -and -not $DryRun) {
      if (Test-IIS) {
        Write-Ok "IIS installed."
      } else {
        Write-Fail "IIS could not be enabled automatically. Enable it from 'Turn Windows features on or off', then rerun this installer."
        exit 1
      }
    }
  } else {
    Write-Fail "A web server is required to host WebLinks. Install IIS and rerun this installer."
    exit 1
  }
}

if ($WebRoot) {
  $docroot = $WebRoot
} else {
  $docroot = Join-Path ($env:SystemDrive + '\') 'inetpub\wwwroot'
}

# --- Download and install ---------------------------------------------
Write-Step "Downloading the latest $AppName from GitHub"
$tmp = Join-Path $env:TEMP ("weblinks-install-" + [guid]::NewGuid().ToString('N'))
$cloneDir = Join-Path $tmp 'WebLinks'
$version = "(latest from GitHub)"

if ($DryRun) {
  Write-Host ("  [dry-run] would run: git clone --depth 1 " + $RepoUrl + " " + $cloneDir)
  Write-Host "  [dry-run] would read VERSION from the clone"
} else {
  Assert-Admin ("write the web folder " + $docroot)
  try {
    & git clone --depth 1 $RepoUrl $cloneDir
    if ($LASTEXITCODE -ne 0) {
      Write-Fail ("Could not download " + $AppName + " from " + $RepoUrl + ". Check your internet connection and try again.")
      exit 1
    }
    $versionFile = Join-Path $cloneDir 'VERSION'
    if (Test-Path -LiteralPath $versionFile) {
      $version = (Get-Content -LiteralPath $versionFile -TotalCount 1).Trim()
    }
  } catch {
    Write-Fail ("Could not download " + $AppName + " from " + $RepoUrl + ": " + $_.Exception.Message)
    exit 1
  }
}

$target = Join-Path $docroot $AppSlug
Write-Step "Installing $AppName $version into $target"
if ($DryRun) {
  Write-Host ("  [dry-run] would create " + $target + " and copy the app files there (without .git/.vs)")
  Write-Host ""
  Write-Ok "Dry run complete - no changes were made."
  Write-Host (" Version : " + $version)
  Write-Host (" Folder  : " + $target)
  Write-Host (" Web URL : http://localhost/" + $AppSlug + "/")
  Write-Host (" Help    : http://localhost/" + $AppSlug + "/help.html")
  Write-Host (" Android : http://localhost/" + $AppSlug + "/weblinks.apk")
  exit 0
}

try {
  if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Recurse -Force }
  New-Item -ItemType Directory -Path $target -Force | Out-Null
  Get-ChildItem -LiteralPath $cloneDir -Force | Where-Object { $_.Name -ne '.git' -and $_.Name -ne '.vs' } | ForEach-Object {
    Copy-Item -LiteralPath $_.FullName -Destination $target -Recurse -Force
  }
  $installedVersionFile = Join-Path $target 'VERSION'
  if (Test-Path -LiteralPath $installedVersionFile) {
    $version = (Get-Content -LiteralPath $installedVersionFile -TotalCount 1).Trim()
  }
  Write-Ok ("Installed " + $AppName + " " + $version + " into " + $target)
} catch {
  Write-Fail ("Could not copy the app files into " + $target + ": " + $_.Exception.Message)
  exit 1
} finally {
  if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
}

# --- Make sure IIS is running -----------------------------------------
$svcNote = "If the page does not load, make sure the IIS service (W3SVC) is running."
$w3 = Get-Service -Name W3SVC -ErrorAction SilentlyContinue
if ($w3) {
  if ($w3.Status -ne 'Running') {
    try {
      Start-Service -Name W3SVC -ErrorAction Stop
      $w3.Refresh()
    } catch {
      Write-Warn "IIS is stopped and could not be started automatically. Start it from Services or with: Start-Service W3SVC"
    }
  }
  if ($w3.Status -eq 'Running') {
    $svcNote = "IIS is running."
  }
}

Write-Host ""
Write-Ok "=================================================="
Write-Ok " $AppName installation is complete!"
Write-Ok "=================================================="
Write-Host (" Version : " + $version)
Write-Host (" Folder  : " + $target)
Write-Host (" Web URL : http://localhost/" + $AppSlug + "/")
Write-Host (" Help    : http://localhost/" + $AppSlug + "/help.html")
Write-Host (" Android : http://localhost/" + $AppSlug + "/weblinks.apk")
Write-Host (" " + $svcNote)
Write-Host " Future web updates are live automatically; re-run this installer to update a local copy."
