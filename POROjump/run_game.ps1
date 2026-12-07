# Imports assets on first run, then launches the game with the local Godot.
$dir = $PSScriptRoot
$godot = Get-ChildItem (Join-Path $dir 'tools') -Filter 'godot.exe' -File -ErrorAction SilentlyContinue
if (-not $godot) {
    $godot = Get-ChildItem (Join-Path $dir 'tools') -Filter 'Godot*.exe' -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -notlike '*console*' } | Select-Object -First 1
}
if (-not $godot) {
    Add-Type -AssemblyName System.Windows.Forms
    [System.Windows.Forms.MessageBox]::Show('Godot not found. Put godot.exe into tools\ - see README.') | Out-Null
    exit 1
}
if (-not (Test-Path (Join-Path $dir '.godot\imported'))) {
    & $godot.FullName --headless --path $dir --import
}
& $godot.FullName --path $dir
