# Creates the "PORO JUMP.lnk" shortcut next to this script.
$dir = $PSScriptRoot
$tools = Join-Path $dir 'tools'
$exe = Get-ChildItem $tools -Filter 'godot.exe' -File -ErrorAction SilentlyContinue
if (-not $exe) {
    $exe = Get-ChildItem $tools -Filter 'Godot*.exe' -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -notlike '*console*' } | Select-Object -First 1
}
if (-not $exe) {
    Write-Host 'Godot not found. Put godot.exe into tools\ (see README).'
    exit 1
}
$shell = New-Object -ComObject WScript.Shell
$shortcut = $shell.CreateShortcut((Join-Path $dir 'PORO JUMP.lnk'))
$shortcut.TargetPath = $exe.FullName
$shortcut.Arguments = '--path "' + $dir + '"'
$shortcut.WorkingDirectory = $dir
$shortcut.Save()
Write-Host ('Shortcut created: ' + (Join-Path $dir 'PORO JUMP.lnk'))
