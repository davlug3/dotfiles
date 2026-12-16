param([switch]$Plain)
$ErrorActionPreference = 'Stop'
$previous = $env:DOTFILES_SETUP_FEATURES
$previousSelection = $env:DOTFILES_SETUP_SELECTION
try {
    $env:DOTFILES_SETUP_FEATURES = '1'
    $env:DOTFILES_SETUP_SELECTION = $null
    if (-not $Plain -and -not [Console]::IsInputRedirected -and -not [Console]::IsOutputRedirected) {
        $chosen = & (Join-Path $PSScriptRoot 'setup-ui/menu.ps1')
        if ($null -eq $chosen) { Write-Host 'Setup cancelled; no changes applied.'; exit 130 }
        $env:DOTFILES_SETUP_SELECTION = $chosen
    }
    if ((Get-Command chezmoi -ErrorAction SilentlyContinue) -and ((chezmoi source-path) -eq $PSScriptRoot)) {
        chezmoi init --apply
    } else {
        & (Join-Path $PSScriptRoot 'install.ps1')
    }
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
} finally {
    $env:DOTFILES_SETUP_FEATURES = $previous
    $env:DOTFILES_SETUP_SELECTION = $previousSelection
}
