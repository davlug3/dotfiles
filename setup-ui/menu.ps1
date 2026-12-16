# Return IDs to the caller; draw directly to the console.
$ErrorActionPreference = 'Stop'
$catalog = Join-Path (Split-Path $PSScriptRoot -Parent) 'manifest/features.tsv'
$items = @(Get-Content $catalog | ForEach-Object {
    $fields = $_ -split "\t", 4
    [pscustomobject]@{ Key = $fields[0]; Checked = $fields[1] -eq 'true'; Label = $fields[2]; Description = $fields[3] }
})
if (Get-Command chezmoi -ErrorAction SilentlyContinue) {
    $template = ($items | ForEach-Object {
        $default = $_.Checked.ToString().ToLowerInvariant()
        '{{ if dig "' + $_.Key + '" ' + $default + ' . }}' + $_.Key + ',{{ end }}'
    }) -join ''
    $saved = & chezmoi execute-template $template
    if ($LASTEXITCODE -ne 0) { throw 'Unable to read existing chezmoi selections.' }
    $savedIds = @("$saved" -split ',')
    foreach ($item in $items) { $item.Checked = $savedIds -contains $item.Key }
}
$cursor = 0; $top = 0
$oldCursor = [Console]::CursorVisible
function Write-MenuLine($Text, $color = [ConsoleColor]::Gray) {
    $width = [Math]::Max(1, [Console]::WindowWidth - 1)
    if ($Text.Length -gt $width) { $Text = $Text.Substring(0, $width) }
    $old = [Console]::ForegroundColor
    try { [Console]::ForegroundColor = $color; [Console]::WriteLine($Text) }
    finally { [Console]::ForegroundColor = $old }
}
try {
    [Console]::CursorVisible = $false
    while ($true) {
        [Console]::Clear()
        Write-MenuLine 'Dotfiles setup' Cyan
        Write-MenuLine 'Select features for this machine.'
        Write-MenuLine ''
        $visible = [Math]::Max(1, [Math]::Min($items.Count, [Console]::WindowHeight - 7))
        if ($cursor -lt $top) { $top = $cursor }
        if ($cursor -ge $top + $visible) { $top = $cursor - $visible + 1 }
        for ($i = $top; $i -lt [Math]::Min($top + $visible, $items.Count); $i++) {
            $item = $items[$i]
            $mark = if ($item.Checked) { 'x' } else { ' ' }
            $pointer = if ($i -eq $cursor) { '> ' } else { '  ' }
            $disabled = $i -ge 2 -and -not $items[0].Checked
            $note = if ($disabled) { ' (Neovim off)' } else { '' }
            $color = if ($i -eq $cursor) { 'Cyan' } elseif ($disabled) { 'DarkGray' } else { 'Gray' }
            Write-MenuLine "$pointer[$mark] $($item.Label)$note" $color
        }
        Write-MenuLine ''
        Write-MenuLine $items[$cursor].Description
        Write-MenuLine 'Up/Down or j/k: move | Space: toggle'
        Write-MenuLine 'Enter: apply | Esc/q: cancel'
        $key = [Console]::ReadKey($true)
        if ($key.Key -eq 'Enter') { break }
        if ($key.Key -eq 'Escape' -or $key.KeyChar -eq 'q') { return $null }
        if ($key.Key -eq 'DownArrow' -or $key.KeyChar -eq 'j') { $cursor = ($cursor + 1) % $items.Count }
        elseif ($key.Key -eq 'UpArrow' -or $key.KeyChar -eq 'k') { $cursor = ($cursor + $items.Count - 1) % $items.Count }
        elseif ($key.Key -eq 'Spacebar' -and ($cursor -lt 2 -or $items[0].Checked)) { $items[$cursor].Checked = -not $items[$cursor].Checked }
    }
    $selected = @($items | Where-Object Checked | ForEach-Object Key) -join ','
    if ($selected) { return $selected }
    return 'none'
} finally {
    [Console]::CursorVisible = $oldCursor
    [Console]::Clear()
}
