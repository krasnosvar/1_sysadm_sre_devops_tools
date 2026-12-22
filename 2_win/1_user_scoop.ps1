#Requires -Version 5.1
<#
.SYNOPSIS
Rootless user-space Windows 11 setup using Scoop, npm, and icacls.
Run as a normal non-admin user; elevated drivers live in choco.ps1.
#>
[CmdletBinding()]
param(
    [switch]$WhatIf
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

function Update-UserPath {
    $machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    $scoopShims = Join-Path $HOME 'scoop\shims'
    $npmGlobal = if ($env:APPDATA) { Join-Path $env:APPDATA 'npm' } else { '' }
    $localBin = Join-Path $HOME '.local\bin'
    $candidates = @(
        $scoopShims, $npmGlobal, $localBin, $userPath, $machinePath
    )
    $seen = [System.Collections.Generic.HashSet[string]]::new(
        [System.StringComparer]::OrdinalIgnoreCase
    )
    $merged = [System.Collections.Generic.List[string]]::new()
    foreach ($entry in $candidates) {
        if (-not $entry) { continue }
        foreach ($segment in ($entry -split ';')) {
            if ($segment -and $seen.Add($segment)) {
                $merged.Add($segment)
            }
        }
    }
    $env:Path = $merged -join ';'
}

function Install-Scoop {
    $scoopShims = Join-Path $HOME 'scoop\shims\scoop.cmd'
    if ((Get-Command scoop -ErrorAction SilentlyContinue) -or
        (Test-Path -LiteralPath $scoopShims)) {
        Update-UserPath
        return
    }
    if ($WhatIf) {
        Write-Host '+ install Scoop into $HOME\scoop from https://get.scoop.sh'
        return
    }

    $installer = Join-Path ([IO.Path]::GetTempPath()) 'install-scoop.ps1'
    try {
        Invoke-WebRequest -UseBasicParsing `
            -Uri 'https://get.scoop.sh' `
            -OutFile $installer
        & powershell.exe -NoProfile -ExecutionPolicy Bypass `
            -File $installer
        if ($LASTEXITCODE -ne 0) {
            throw "Scoop installer exited $LASTEXITCODE"
        }
    }
    finally {
        Remove-Item -LiteralPath $installer -Force -ErrorAction SilentlyContinue
    }

    Update-UserPath
    if (-not (Get-Command scoop -ErrorAction SilentlyContinue)) {
        throw 'Scoop was installed but scoop is not available in PATH.'
    }
}

function Get-InstalledScoopApps {
    $set = [System.Collections.Generic.HashSet[string]]::new(
        [System.StringComparer]::OrdinalIgnoreCase
    )
    $appsDir = Join-Path $HOME 'scoop\apps'
    if (-not (Test-Path -LiteralPath $appsDir)) {
        return $set
    }
    foreach ($dir in (Get-ChildItem -LiteralPath $appsDir -Directory)) {
        if ($dir.Name -ne 'scoop') {
            [void]$set.Add($dir.Name)
        }
    }
    return $set
}

function Ensure-ScoopBucket([string]$Name) {
    $bucketDir = Join-Path $HOME "scoop\buckets\$Name"
    if (Test-Path -LiteralPath $bucketDir) {
        Write-Host "OK: bucket $Name"
        return
    }
    if ($WhatIf) {
        Write-Host "+ scoop bucket add $Name"
        return
    }
    & scoop bucket add $Name
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "Failed to add Scoop bucket: $Name"
        $Failures.Add("Scoop bucket failed: $Name")
    }
}

function Install-ScoopPackage {
    param(
        [string]$Name,
        [System.Collections.Generic.HashSet[string]]$InstalledApps
    )
    if ($WhatIf) {
        Write-Host "+ scoop install $Name"
        return
    }
    if ($InstalledApps.Contains($Name)) {
        Write-Host "OK: $Name"
        return
    }
    & scoop install $Name
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "Unavailable or failed: $Name (exit $LASTEXITCODE)"
        $Failures.Add("Scoop package failed or unavailable: $Name")
        return
    }
    [void]$InstalledApps.Add($Name)
}

function Install-EditorExtensions {
    param(
        [string[]]$Editors,
        [string[]]$Extensions
    )

    foreach ($editor in $Editors) {
        if ($WhatIf) {
            foreach ($extension in $Extensions) {
                Write-Host "+ $editor --install-extension $extension --force"
            }
            continue
        }

        $command = Get-Command $editor -ErrorAction SilentlyContinue
        if (-not $command) {
            Write-Host "SKIP: editor command not found: $editor"
            continue
        }
        foreach ($extension in $Extensions) {
            & $editor --install-extension $extension --force
            if ($LASTEXITCODE -ne 0) {
                Write-Warning "Extension failed: $extension ($editor)"
                $Failures.Add(
                    "Editor extension failed: $extension ($editor)"
                )
            }
        }
    }
}

function Install-AITools([string[]]$Packages) {
    if ($WhatIf) {
        foreach ($package in $Packages) {
            Write-Host "+ npm install --global $package"
        }
        return
    }

    $npm = Get-Command npm -ErrorAction SilentlyContinue
    if (-not $npm) {
        Write-Warning 'npm not found; AI CLI tools were not installed.'
        $Failures.Add('npm not found for AI CLI tools')
        return
    }
    foreach ($package in $Packages) {
        & npm install --global $package
        if ($LASTEXITCODE -ne 0) {
            Write-Warning "npm package failed: $package"
            $Failures.Add("npm package failed: $package")
        }
    }
}

function Write-Utf8NoBom([string]$Path, [string]$Content) {
    $utf8NoBom = [System.Text.UTF8Encoding]::new($false)
    [IO.File]::WriteAllText($Path, $Content, $utf8NoBom)
}

function Write-AgentRules {
    $agentsFile = Join-Path $HOME 'AGENTS.md'
    $content = @'
# AI Agent General Rules
# Strict minimal-edit discipline & professional coding standards

## 1. Core Principles
- Use asserted inputs exactly as provided; never normalize, auto-correct,
  or invent defaults.
- Reject missing prerequisites immediately with explicit errors.
- Limit edits to in-scope targets; preserve existing style, design, and
  behavior elsewhere.
- Address only the requested scenario; skip speculative implementations or
  "just in case" branches.
- Fail fast in both logic and process - propagate clear, actionable errors
  at the first sign of invalid state.

## 2. Golang Development Standards
- **Error Handling:** Never swallow errors. Always check `if err != nil`
  and return explicitly. Use `fmt.Errorf("...: %w", err)` to wrap errors.
- **Panics:** Avoid `panic()` in production code. Return errors instead.
- **Concurrency:** Avoid goroutine leaks. Pass `context.Context` as the
  first argument in async/blocking functions and coordinate with `errgroup`
  or `sync.WaitGroup`.
- **Testing:** Write table-driven tests (`[]struct{ name string ... }`)
  for new logic.
- **Formatting:** Format with `gofumpt` and pass `golangci-lint`.
- **Pointers:** Be explicit with pointer vs value semantics.

## 3. Kubernetes & DevOps
- **Immutability:** Treat infrastructure as immutable; use IaC
  (Terraform/OpenTofu/Ansible) rather than ad-hoc host edits.
- **Terraform/Terragrunt:** Format with `tofu fmt` / `terraform fmt` and
  `terragrunt hclfmt`. Never hardcode secrets; use SOPS or Vault.
- **Kubernetes Resources:** Always define CPU/Memory `requests` and
  `limits`, explicit `readinessProbe` and `livenessProbe`, and pinned image
  tags instead of `latest`.
- **Helm:** Quote string template expansions `{{ .Values.val | quote }}`
  to prevent YAML injection.

## 4. Troubleshooting
- Revert experimental changes once diagnosis is complete.
- Apply a single clean fix after establishing the root cause and document
  why in commit messages.
- Rely on logs, metrics, and `strace` rather than guessing.
'@
    if ($WhatIf) {
        Write-Host "+ write $agentsFile"
        return
    }
    Write-Utf8NoBom -Path $agentsFile -Content ($content + "`n")
    Write-Host "OK: $agentsFile"
}

function Protect-McpConfig {
    $cursorDir = Join-Path $HOME '.cursor'
    $mcpFile = Join-Path $cursorDir 'mcp.json'
    $userGrant = "$($env:USERNAME):(R,W)"
    $dirGrant = "$($env:USERNAME):(OI)(CI)F"

    if ($WhatIf) {
        Write-Host "+ ensure directory $cursorDir"
        Write-Host "+ write $mcpFile (if missing)"
        Write-Host "+ icacls `"$mcpFile`" /inheritance:r /grant:r `"$userGrant`""
        return
    }

    if (-not (Test-Path -LiteralPath $cursorDir)) {
        New-Item -ItemType Directory -Path $cursorDir -Force | Out-Null
    }
    & icacls $cursorDir /inheritance:r /grant:r $dirGrant | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "Failed to lock ACLs on $cursorDir"
        $Failures.Add("icacls failed on $cursorDir")
    }

    if (Test-Path -LiteralPath $mcpFile) {
        Write-Host "OK: preserving existing $mcpFile"
    }
    else {
        $mcpTemplate = @'
{
  "mcpServers": {
    "context7": {
      "url": "https://mcp.context7.com/mcp",
      "headers": {
        "CONTEXT7_API_KEY": "YOUR_API_KEY"
      }
    },
    "fetch": {
      "command": "npx",
      "args": ["-y", "@modelcontextprotocol/server-fetch"]
    },
    "memory": {
      "command": "npx",
      "args": ["-y", "@modelcontextprotocol/server-memory"]
    },
    "github": {
      "command": "npx",
      "args": ["-y", "@modelcontextprotocol/server-github"],
      "env": {
        "GITHUB_PERSONAL_ACCESS_TOKEN": "<YOUR_GITHUB_TOKEN>"
      }
    },
    "kubernetes": {
      "command": "npx",
      "args": ["-y", "@modelcontextprotocol/server-kubernetes"]
    }
  }
}
'@
        Write-Utf8NoBom -Path $mcpFile -Content ($mcpTemplate + "`n")
        Write-Host "OK: created $mcpFile"
    }

    & icacls $mcpFile /inheritance:r /grant:r $userGrant | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "Failed to lock ACLs on $mcpFile"
        $Failures.Add("icacls failed on $mcpFile")
    }
}

if ((Test-IsAdmin) -and -not $WhatIf) {
    throw 'Run 1_user_scoop.ps1 as a normal non-admin user.'
}

Install-Scoop
$InstalledApps = Get-InstalledScoopApps

# Scoop requires git before adding third-party buckets on a clean host.
Install-ScoopPackage -Name 'git' -InstalledApps $InstalledApps
Update-UserPath

Ensure-ScoopBucket 'extras'
Ensure-ScoopBucket 'versions'

# Categorized user-space applications installed under $HOME\scoop
$SystemCliPackages = @(
    'git',
    '7zip',
    'ripgrep',
    'fd',
    'fzf',
    'bat',
    'eza',
    'zoxide',
    'delta',
    'tealdeer',
    'lazygit',
    'jq',
    'yq',
    'age',
    'sops',
    'curl',
    'rclone',
    'restic',
    'keepassxc'
)

$LanguageEditorPackages = @(
    'python',
    'uv',
    'nodejs-lts',
    'go',
    'golangci-lint',
    'rustup',
    'openjdk',
    'neovim',
    'vscodium',
    'vscode',
    'zed'
)

$DatabaseApiPackages = @(
    'postgresql',
    'sqlite',
    'dbeaver',
    'insomnia',
    'k6',
    'grpcurl',
    'httpie'
)

$DevOpsK8sPackages = @(
    'opentofu',
    'terragrunt',
    'tflint',
    'go-task',
    'kubectl',
    'helm',
    'helmfile',
    'kustomize',
    'k9s',
    'stern',
    'dive',
    'lazydocker',
    'kind',
    'trivy',
    'istioctl',
    'aws',
    'cosign'
)

# If a browser manifest is unavailable in Scoop, fallback manually with:
# winget install --scope user <PackageId>
$BrowserProductivityPackages = @(
    'obsidian',
    'firefox',
    'googlechrome'
)

$AllPackages = @(
    $SystemCliPackages +
    $LanguageEditorPackages +
    $DatabaseApiPackages +
    $DevOpsK8sPackages +
    $BrowserProductivityPackages
)

foreach ($package in $AllPackages) {
    Install-ScoopPackage -Name $package -InstalledApps $InstalledApps
}

Update-UserPath

$Extensions = @(
    'ms-python.python',
    'golang.Go',
    'redhat.java',
    'redhat.vscode-yaml',
    'ms-azuretools.vscode-docker',
    'ms-kubernetes-tools.vscode-kubernetes-tools',
    'hashicorp.terraform',
    'ms-vscode-remote.remote-containers',
    'eamodio.gitlens',
    'gitlab.gitlab-workflow',
    'mtxr.sqltools',
    'davidanson.vscode-markdownlint',
    'tomoki1207.pdf',
    'Codeium.codeium',
    'github.copilot-chat',
    'usernamehw.errorlens',
    'Gruntfuggly.todo-tree',
    'alefragnani.Bookmarks',
    'humao.rest-client',
    'esbenp.prettier-vscode'
)

$EditorCommands = @(
    'code',
    'codium',
    'cursor',
    'antigravity',
    'windsurf',
    'windsurf-next'
)

$AITools = @(
    '@anthropic-ai/claude-code',
    '@openai/codex',
    '@google/gemini-cli'
)

Install-EditorExtensions -Editors $EditorCommands -Extensions $Extensions
Install-AITools -Packages $AITools
Write-AgentRules
Protect-McpConfig

if ($Failures.Count -gt 0) {
    Write-Error "Completed with failures:`n- $($Failures -join "`n- ")" `
        -ErrorAction Continue
    exit 1
}

Write-Host (
    "Completed user-space setup: $($AllPackages.Count) Scoop packages, " +
    'editor extensions, npm AI CLIs, AGENTS.md, and locked mcp.json.'
)
