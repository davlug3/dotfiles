$ErrorActionPreference = 'Stop'
$previous = $env:DOTFILES_SETUP_FEATURES
try {
    $env:DOTFILES_SETUP_FEATURES = '1'
    if ((Get-Command chezmoi -ErrorAction SilentlyContinue) -and ((chezmoi source-path) -eq $PSScriptRoot)) {
        chezmoi init --apply
    } else {
        & (Join-Path $PSScriptRoot 'install.ps1')
    }
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
} finally {
    $env:DOTFILES_SETUP_FEATURES = $previous
}
