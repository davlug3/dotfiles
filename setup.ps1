param([switch]$Plain)
$ErrorActionPreference = 'Stop'
$previous = $env:DOTFILES_SETUP_FEATURES
$previousSelection = $env:DOTFILES_SETUP_SELECTION
$previousState = $env:DOTFILES_PREVIOUS_SELECTION
try {
    $env:DOTFILES_SETUP_FEATURES = '1'
    $env:DOTFILES_SETUP_SELECTION = $null
    if (-not $Plain -and -not [Console]::IsInputRedirected -and -not [Console]::IsOutputRedirected) {
        $chosen = & (Join-Path $PSScriptRoot 'setup-ui/menu.ps1')
        if ($null -eq $chosen) { Write-Host 'Setup cancelled; no changes applied.'; exit 130 }
        $env:DOTFILES_SETUP_SELECTION = $chosen
    }
    $env:DOTFILES_PREVIOUS_SELECTION = $null
    if (Get-Command chezmoi -ErrorAction SilentlyContinue) {
        $prior = & chezmoi execute-template '{{ if hasKey . "install_nvim" }}{{ if dig "install_nvim" true . }}install_nvim,{{ end }}{{ if dig "install_lilypond" false . }}install_lilypond,{{ end }}{{ if dig "ide_flutter" false . }}ide_flutter,{{ end }}{{ if dig "ide_web" false . }}ide_web,{{ end }}{{ if dig "ide_python" false . }}ide_python,{{ end }}{{ if dig "ide_php" false . }}ide_php,{{ end }}{{ if dig "ide_go" false . }}ide_go,{{ end }}{{ if dig "ide_rust" false . }}ide_rust,{{ end }}{{ if dig "ide_cpp" false . }}ide_cpp,{{ end }}{{ if dig "ide_devops" false . }}ide_devops,{{ end }}{{ end }}'
        if ($LASTEXITCODE -ne 0) { throw 'Cannot read previous feature settings' }
        $env:DOTFILES_PREVIOUS_SELECTION = $prior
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
    $env:DOTFILES_PREVIOUS_SELECTION = $previousState
}
