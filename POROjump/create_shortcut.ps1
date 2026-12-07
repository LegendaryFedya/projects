# Creates the "PORO JUMP.lnk" shortcut next to this script.
$dir = $PSScriptRoot
$powershell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$shell = New-Object -ComObject WScript.Shell
$shortcut = $shell.CreateShortcut((Join-Path $dir 'PORO JUMP.lnk'))
$shortcut.TargetPath = $powershell
$shortcut.Arguments = '-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "' + (Join-Path $dir 'run_game.ps1') + '"'
$shortcut.WorkingDirectory = $dir
$shortcut.Save()
Write-Host ('Shortcut created: ' + (Join-Path $dir 'PORO JUMP.lnk'))
