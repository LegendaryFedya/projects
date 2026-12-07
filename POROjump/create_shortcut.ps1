# Creates the "PORO JUMP.lnk" shortcut next to this script.
$dir = $PSScriptRoot
$shell = New-Object -ComObject WScript.Shell
$shortcut = $shell.CreateShortcut((Join-Path $dir 'PORO JUMP.lnk'))
$shortcut.TargetPath = Join-Path $dir 'run_game.bat'
$shortcut.WorkingDirectory = $dir
$shortcut.Save()
Write-Host ('Shortcut created: ' + (Join-Path $dir 'PORO JUMP.lnk'))
