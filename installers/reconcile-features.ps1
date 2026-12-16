$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
. (Join-Path $repo 'handlers/package_handler.ps1')
$state = Join-Path $env:LOCALAPPDATA 'dotfiles/state/features'
New-Item -ItemType Directory -Force -Path $state | Out-Null
$selectionFile = Join-Path $state 'selection'
$desired = if ($env:DOTFILES_DESIRED) { $env:DOTFILES_DESIRED } else { 'none' }
$previous = if (Test-Path $selectionFile) { (Get-Content $selectionFile -Raw).Trim() } elseif ($env:DOTFILES_PREVIOUS_SELECTION) { $env:DOTFILES_PREVIOUS_SELECTION } else { $desired }
$desired = $desired.TrimEnd(',')
$previous = $previous.TrimEnd(',')
if (-not $desired) { $desired = 'none' }
if (-not $previous) { $previous = 'none' }
$env:DOTFILES_RECONCILE_ROOT = $repo
$env:DOTFILES_PREVIOUS_APPLIED = $previous
$env:DOTFILES_DESIRED = $desired
Set-Content $selectionFile $previous
function Enabled($Key) { return ($desired -split ',') -contains $Key }
function PackageId($Name) {
    switch ($Name) { 'neovim' { 'Neovim.Neovim' }; 'lilypond' { 'LilyPond.LilyPond' } }
}
function WingetPresent($Id) {
    if (-not $Id -or -not (Get-Command winget -ErrorAction SilentlyContinue)) { return $null }
    $output = winget list --id $Id --exact --accept-source-agreements --disable-interactivity 2>&1 | Out-String
    if ($LASTEXITCODE -eq 0 -and $output -match [regex]::Escape($Id)) { return $true }
    # This HRESULT is winget's explicit "no applications found" result.
    if ($LASTEXITCODE -eq -1978335212) { return $false }
    return $null
}
function ArchiveRoot {
    $wrapper = Join-Path $HOME '.local/bin/nvim.cmd'
    if (-not (Test-Path -LiteralPath $wrapper -PathType Leaf)) { return $null }
    $item = Get-Item -LiteralPath $wrapper -Force
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { return $null }
    $content = (Get-Content -LiteralPath $wrapper -Raw).Trim()
    if ($content -notmatch 'nvim-v([0-9]+\.[0-9]+\.[0-9]+)[\\/]bin[\\/]nvim\.exe') { return $null }
    $root = Join-Path $HOME ".local\opt\nvim-v$($Matches[1])"
    $expected = '@echo off' + [Environment]::NewLine + '"' + (Join-Path $root 'bin\nvim.exe') + '" %*'
    if ($content -eq $expected) { return $root }
    return $null
}
function Install-Owned($Name, $Binary) {
    if (Get-Command $Binary -ErrorAction SilentlyContinue) {
        Write-Host "$Name already available; retaining existing installation"
        return
    }
    $id = PackageId $Name
    $before = WingetPresent $id
    $npmBefore = $null
    if ($Name -eq 'tree-sitter-cli' -and (Get-Command npm -ErrorAction SilentlyContinue)) {
        npm list -g --depth=0 tree-sitter-cli 2>$null | Out-Null
        $npmBefore = $LASTEXITCODE -eq 0
    }
    if (-not (Process-Manifest -ManifestPath (Join-Path $repo 'manifest/dependencies.yaml') -PackageName $Name)) { throw "Unable to install $Name" }
    Update-SessionPath
    if (-not (Get-Command $Binary -ErrorAction SilentlyContinue)) { throw "Unable to install $Name" }
    $record = Join-Path $state $Name
    $tree = Join-Path $HOME '.local/bin/tree-sitter.exe'
    if ($Name -eq 'neovim' -and (ArchiveRoot)) { Set-Content $record 'archive' }
    elseif ($Name -eq 'tree-sitter-cli' -and (Test-Path -LiteralPath $tree -PathType Leaf)) {
        Set-Content $record ("file " + (Get-FileHash -LiteralPath $tree).Hash)
    } elseif ($before -eq $false -and (WingetPresent $id) -eq $true) { Set-Content $record "winget $id" }
    elseif ($Name -eq 'tree-sitter-cli' -and $npmBefore -eq $false) {
        npm list -g --depth=0 tree-sitter-cli 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) { Set-Content $record 'npm tree-sitter-cli' }
    }
}
function Remove-Owned($Name) {
    if ($Name -eq 'neovim') {
        $root = ArchiveRoot
        if ($root) {
            if ((Test-Path -LiteralPath $root) -and ((Get-Item -LiteralPath $root -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "Refusing linked install directory $root" }
            Remove-Item -LiteralPath (Join-Path $HOME '.local/bin/nvim.cmd') -Force
            if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
        }
    }
    $record = Join-Path $state $Name
    if (-not (Test-Path -LiteralPath $record)) { return }
    $backend, $arg = (Get-Content $record -Raw).Trim() -split ' ', 2
    switch ($backend) {
        'archive' {}
        'file' {
            $tree = Join-Path $HOME '.local/bin/tree-sitter.exe'
            if ((Test-Path -LiteralPath $tree -PathType Leaf) -and $Name -eq 'tree-sitter-cli') {
                if ((Get-FileHash -LiteralPath $tree).Hash -eq $arg) { Remove-Item -LiteralPath $tree -Force }
                else { Write-Warning 'Preserving changed tree-sitter executable' }
            }
        }
        'winget' {
            if ($arg -ne (PackageId $Name)) { throw "Invalid package ownership record for $Name" }
            $exists = WingetPresent $arg
            if ($exists -eq $true) {
                winget uninstall --id $arg --exact --disable-interactivity
                if ($LASTEXITCODE -ne 0) { throw "Failed to uninstall $Name" }
            } elseif ($null -eq $exists) { throw "Unable to verify $Name via winget" }
        }
        'npm' {
            if ($Name -ne 'tree-sitter-cli' -or $arg -ne 'tree-sitter-cli') { throw 'Invalid npm ownership record' }
            npm uninstall -g tree-sitter-cli
            if ($LASTEXITCODE -ne 0) { throw 'npm uninstall failed' }
        }
        default { throw "Unknown ownership record for $Name" }
    }
    Remove-Item -LiteralPath $record -Force
}
if ($previous -ne $desired -and (($previous -split ',') -contains 'install_nvim')) {
    if (-not (Get-Command nvim -ErrorAction SilentlyContinue)) { throw 'Neovim unavailable; reinstall and retry IDE cleanup' }
    nvim --headless -u NONE -i NONE -l (Join-Path $repo 'installers/reconcile-nvim.lua')
    if ($LASTEXITCODE -ne 0) { throw 'IDE cleanup failed' }
}
# IDE cleanup completed; record that fact before any executable is uninstalled.
Set-Content $selectionFile $desired
if (Enabled 'install_nvim') {
    Install-Owned neovim nvim
    Install-Owned tree-sitter-cli tree-sitter
} else {
    Remove-Owned tree-sitter-cli
    Remove-Owned neovim
}
if (Enabled 'install_lilypond') { Install-Owned lilypond lilypond }
else { Remove-Owned lilypond }
Write-Host 'Feature reconciliation complete.'
