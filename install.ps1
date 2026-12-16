# Bootstrap script for Windows (PowerShell).
# Mirrors install.sh: ensure chezmoi, then pull the dotfiles and apply.

$ErrorActionPreference = 'Stop'

Write-Host @"

▄▄▄▄   ▄▄▄  ▄▄ ▄▄ ▄▄    ▄▄ ▄▄  ▄▄▄▄ ████▄ ██▀██ ██▀██ ██▄██ ██    ██ ██ ██ ▄▄  ▄▄██ 
████▀ ██▀██  ▀█▀  ██▄▄▄ ▀███▀ ▀███▀ ▄▄▄█▀ 
                                          
  installing dotfiles...
"@

$DOTFILES_REF = if ($env:DOTFILES_REF) { $env:DOTFILES_REF } else { "main" }
$REPO_RAW = "https://raw.githubusercontent.com/davlug3/dotfiles/$DOTFILES_REF/installers"

function Update-SessionPath {
    $machine = [System.Environment]::GetEnvironmentVariable('Path', 'Machine')
    $user = [System.Environment]::GetEnvironmentVariable('Path', 'User')
    if ($machine -and $user) { $env:Path = "$machine;$user" }
    elseif ($machine) { $env:Path = $machine }
    elseif ($user) { $env:Path = "$env:Path;$user" }
}

# Single source of truth for package installs lives in installers/.
# Runs installers/<name>.ps1 from the local clone when present,
# otherwise fetches it from GitHub (remote bootstrap mode).
function Invoke-PackageInstaller {
    param([string]$Name)
    if ($PSScriptRoot) {
        $local = Join-Path (Join-Path $PSScriptRoot "installers") "$Name.ps1"
        if (Test-Path $local) {
            & $local
            return
        }
    }
    Write-Host "fetching $Name installer from GitHub (ref $DOTFILES_REF)..."
    $script = Invoke-RestMethod -UseBasicParsing "$REPO_RAW/$Name.ps1"
    # Run fetched script via temp file so $ErrorActionPreference=Stop applies
    $tempDir = $env:TEMP
    if (-not $tempDir) { $tempDir = $env:TMP }
    if (-not $tempDir) { $tempDir = [System.IO.Path]::GetTempPath() }
    $tmp = Join-Path $tempDir "chezmoi-$Name-$([guid]::NewGuid().ToString('N')).ps1"
    Set-Content -Path $tmp -Value $script
    try {
        & $tmp
    } finally {
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
    }
}

function Install-Starship {
    if (Get-Command starship -ErrorAction SilentlyContinue) {
        Write-Host ">>> starship already installed; skipping"
        return
    }
    Write-Host ">>> ensuring starship..."
    Invoke-PackageInstaller "install-starship"
}

function Install-Chezmoi {
    if (Get-Command chezmoi -ErrorAction SilentlyContinue) {
        Write-Host "chezmoi already installed"
        return
    }
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        try {
            Write-Host "installing chezmoi via winget..."
            winget install --id twpayne.chezmoi --exact --source winget --accept-source-agreements --accept-package-agreements
            Update-SessionPath
            if (Get-Command chezmoi -ErrorAction SilentlyContinue) { return }
            Write-Warning "winget did not leave chezmoi on PATH (exit=$LASTEXITCODE), trying official installer..."
        } catch {
            Write-Warning "winget failed: $($_.Exception.Message), trying official installer..."
        }
    }
    Write-Host "installing chezmoi via official installer..."
    Invoke-Expression (Invoke-RestMethod -UseBasicParsing https://get.chezmoi.io/ps1)
    Update-SessionPath
    if (-not (Get-Command chezmoi -ErrorAction SilentlyContinue)) {
        throw "chezmoi installation failed"
    }
}

Install-Starship
Install-Chezmoi

$localRepo = $false
if ($PSScriptRoot) {
    $localRepo = (Test-Path (Join-Path $PSScriptRoot 'install.ps1'))
}

$sourceDir = Join-Path $HOME '.local\share\chezmoi'
$isOurRepo = $false
if (Test-Path (Join-Path $sourceDir '.git')) {
    $remote = (& git -C $sourceDir remote get-url origin 2>$null | Out-String).Trim()
    $isOurRepo = $remote -like '*davlug3/dotfiles*'
}

if ($localRepo) {
    Write-Host "applying dotfiles from local repo..."
    if (-not (Test-Path (Join-Path $sourceDir '.git'))) {
        chezmoi init --apply $PSScriptRoot
    } elseif ($isOurRepo) {
        if ($env:DOTFILES_SETUP_FEATURES -eq "1") { chezmoi update --init } else { chezmoi update }
        if ($LASTEXITCODE -ne 0) { throw "chezmoi update failed" }
    } else {
        if ($env:DOTFILES_SETUP_FEATURES -eq "1") { throw "Existing chezmoi source is not davlug3/dotfiles." }
        chezmoi apply
    }
} else {
    Write-Host "pulling dotfiles from GitHub..."
    if (-not (Test-Path (Join-Path $sourceDir '.git'))) {
        chezmoi init --apply davlug3/dotfiles
    } elseif ($isOurRepo) {
        if ($env:DOTFILES_SETUP_FEATURES -eq "1") { chezmoi update --init } else { chezmoi update }
        if ($LASTEXITCODE -ne 0) { throw "chezmoi update failed" }
    } else {
        if ($env:DOTFILES_SETUP_FEATURES -eq "1") { throw "Existing chezmoi source is not davlug3/dotfiles." }
        chezmoi apply
    }
}

Write-Host ""
Write-Host "done! dotfiles applied."
