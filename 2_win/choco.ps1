#Requires -Version 5.1
<#
.SYNOPSIS
Elevated Chocolatey setup for Windows OS services, drivers, and WSL2.
Run 1_user_scoop.ps1 as a normal user for CLI tools, IDEs, and AI CLIs.
#>
[CmdletBinding()]
param(
    [switch]$WhatIf,
    [switch]$IncludeUserApps
)

$ErrorActionPreference = 'Stop'
$Failures = [System.Collections.Generic.List[string]]::new()

function Test-IsAdmin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    return $principal.IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator
    )
}

function Install-Chocolatey {
    if (Get-Command choco -ErrorAction SilentlyContinue) { return }
    if ($WhatIf) {
        Write-Host '+ install Chocolatey from the official installer'
        return
    }

    $installer = Join-Path ([IO.Path]::GetTempPath()) 'install-chocolatey.ps1'
    try {
        Invoke-WebRequest -UseBasicParsing `
            -Uri 'https://community.chocolatey.org/install.ps1' `
            -OutFile $installer
        & powershell.exe -NoProfile -ExecutionPolicy Bypass `
            -File $installer
        if ($LASTEXITCODE -ne 0) {
            throw "Chocolatey installer exited $LASTEXITCODE"
        }
    }
    finally {
        Remove-Item -LiteralPath $installer -Force -ErrorAction SilentlyContinue
    }

    if (-not (Get-Command choco -ErrorAction SilentlyContinue)) {
        throw 'Chocolatey was installed but choco is not available in PATH.'
    }
}

function Test-ChocoPackageInstalled([string]$Name) {
    $escaped = [regex]::Escape($Name)
    $result = & choco list $Name --exact --limit-output 2>$null
    return $LASTEXITCODE -eq 0 -and $result -match "^$escaped\|"
}

function Install-ChocoPackage([string]$Name) {
    if ($WhatIf) {
        Write-Host "+ choco install $Name --yes --no-progress"
        return
    }
    if (Test-ChocoPackageInstalled $Name) {
        Write-Host "OK: $Name"
        return
    }

    $escaped = [regex]::Escape($Name)
    $available = & choco search $Name --exact --limit-output 2>$null
    if ($LASTEXITCODE -ne 0 -or $available -notmatch "^$escaped\|") {
        Write-Warning "Unavailable: $Name"
        $Failures.Add("Chocolatey package unavailable: $Name")
        return
    }

    & choco install $Name --yes --no-progress
    if ($LASTEXITCODE -notin 0, 1641, 3010) {
        Write-Warning "Failed: $Name (exit $LASTEXITCODE)"
        $Failures.Add("Chocolatey package failed: $Name")
    }
}

function Update-ProcessPath {
    $machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    $paths = @($machinePath, $userPath) | Where-Object { $_ }
    $env:Path = $paths -join ';'
}

function Configure-WSL {
    if ($WhatIf) {
        Write-Host '+ wsl --update'
        Write-Host '+ wsl --set-default-version 2'
        Write-Host '+ wsl --install --no-launch -d Ubuntu (when missing)'
        Write-Host '+ wsl --set-default Ubuntu'
        return
    }
    if (-not (Get-Command wsl -ErrorAction SilentlyContinue)) {
        Write-Host 'SKIP: wsl command not found.'
        return
    }

    & wsl --update
    if ($LASTEXITCODE -ne 0) { $Failures.Add('wsl --update failed') }

    & wsl --set-default-version 2
    if ($LASTEXITCODE -ne 0) {
        $Failures.Add('wsl --set-default-version failed')
    }

    $installedDistributions = @(
        & wsl --list --quiet 2>$null
    ) -replace "`0", ''
    if ($LASTEXITCODE -ne 0) {
        $Failures.Add('wsl --list --quiet failed')
        return
    }
    if ($installedDistributions -notcontains 'Ubuntu') {
        # Ubuntu tracks the default Store release; pick a pinned one if needed.
        & wsl --install --no-launch -d Ubuntu
        if ($LASTEXITCODE -ne 0) {
            $Failures.Add('Ubuntu WSL install failed')
        }
    }

    & wsl --set-default Ubuntu
    if ($LASTEXITCODE -ne 0) { $Failures.Add('wsl --set-default Ubuntu failed') }
}

if (-not (Test-IsAdmin) -and -not $WhatIf) {
    throw 'Run this script from an elevated PowerShell session.'
}

Install-Chocolatey

if ($WhatIf) {
    Write-Host '+ choco feature enable --name allowGlobalConfirmation'
}
else {
    & choco feature enable --name allowGlobalConfirmation
    if ($LASTEXITCODE -ne 0) {
        $Failures.Add('Chocolatey allowGlobalConfirmation feature failed')
    }
}

# Minimal elevated OS, driver, VPN, and service layer requiring Admin rights.
# User-space CLI tools, editors, and npm AI CLIs belong in 1_user_scoop.ps1.
$ElevatedBasePackages = @(
    'microsoft-windows-terminal',
    'powershell-core',
    'openssh',
    'sysinternals',
    'veracrypt',
    'docker-desktop',
    'wireguard',
    'openvpn',
    'wireshark',
    'nmap'
)

# Optional legacy desktop/GUI packages enabled only with -IncludeUserApps.
$LegacyUserPackages = @(
    # OS utilities / maintenance
    'rufus',
    'linux-reader',
    'bleachbit',
    'copyq',
    'greenshot',
    'flameshot',
    'sharex',
    'smartmontools',

    # Office, multimedia, CAD, notes
    'libreoffice-fresh',
    'sumatrapdf',
    'fbreader',
    'gimp',
    'inkscape',
    'audacity',
    'vlc',
    'mpv',
    'ffmpeg',
    'k-litecodecpackfull',
    'blender',
    'obs-studio',
    'shotcut',
    'openshot',
    'davinci-resolve',
    'kdenlive',
    'krita',
    'figma',
    'drawio',
    'kicad',
    'freecad',
    'openscad',
    'sweethome3d',
    'calibre',
    'steam',
    'qbittorrent',

    # Communication and extra browsers
    'telegram',
    'rocketchat',
    'slack',
    'zoom',
    'vivaldi',
    'brave',
    'librewolf',
    'floorp',
    'tor-browser',
    'opera',

    # VPN clients, remote access, and GUI DB/API tools
    'forticlientvpn',
    'amneziavpn',
    'v2rayn',
    'winmtr-redux',
    'iperf3',
    'windump',
    'bind-toolsonly',
    'termius',
    'filezilla',
    'winscp',
    'putty',
    'kitty',
    'teraterm',
    'mobaxterm',
    'tigervnc',
    'rustdesk',

    # IDEs, hardware, and desktop AI forks
    'pycharm-community',
    'intellijidea-community',
    'notepadplusplus',
    'datagrip',
    'mongodb-compass',
    'redisinsight',
    'beekeeper-studio',
    'sqlitebrowser',
    'postman',
    'lens',
    'podman-desktop',
    'rancher-desktop',
    'virtualbox',
    'arduino-ide',
    'arduino-cli',
    'esptool',
    'cursoride',
    'windsurf',
    'antigravity',
    'warp',
    'lm-studio'
)

$SelectedPackages = @($ElevatedBasePackages)
if ($IncludeUserApps) {
    $SelectedPackages += $LegacyUserPackages
}

foreach ($package in $SelectedPackages) {
    Install-ChocoPackage $package
}

Update-ProcessPath
Configure-WSL

if ($Failures.Count -gt 0) {
    Write-Error "Completed with failures:`n- $($Failures -join "`n- ")" `
        -ErrorAction Continue
    exit 1
}

Write-Host (
    "Completed: $($SelectedPackages.Count) Chocolatey packages and WSL2. " +
    'Run 1_user_scoop.ps1 as a normal user for CLI tools and AI CLIs.'
)
