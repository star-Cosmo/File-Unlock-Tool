$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$required = @(
    'File Unlock Tool.lnk', 'Start_File_Unlock.bat', 'Start_PDF_Unlock.bat', 'file_unlock.ps1', 'file_unlock.py',
    'pdf_unlock_key.ico', 'README.md', 'LICENSE', 'requirements.txt'
)
foreach ($name in $required) {
    $path = Join-Path $root $name
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Required project file missing: $name" }
}
$scriptPath = Join-Path $root 'file_unlock.ps1'
$tokens = $null
$errors = $null
[System.Management.Automation.Language.Parser]::ParseFile($scriptPath, [ref]$tokens, [ref]$errors) | Out-Null
if ($errors.Count -gt 0) {
    $errors | ForEach-Object { Write-Host ("Parser error at line {0}, column {1}: {2} [token: {3}]" -f $_.Extent.StartLineNumber, $_.Extent.StartColumnNumber, $_.Message, $_.Extent.Text) -ForegroundColor Red }
    throw 'PowerShell syntax validation failed.'
}
$scriptText = Get-Content -LiteralPath $scriptPath -Raw
foreach ($marker in @('New-KeyShortcut','Python.Python.3.12','msoffcrypto-tool','File-Unlock-Tool','Start_File_Unlock.bat')) {
    if ($scriptText -notlike "*$marker*") { throw "Expected bootstrap feature is missing: $marker" }
}
$shortcutPath = Join-Path $root 'File Unlock Tool.lnk'
$shell = New-Object -ComObject WScript.Shell
$shortcut = $shell.CreateShortcut($shortcutPath)
$target = [string]$shortcut.TargetPath
if (-not [IO.Path]::IsPathRooted($target)) { $target = Join-Path $root $target }
$expectedTarget = [IO.Path]::GetFullPath((Join-Path $root 'Start_File_Unlock.bat'))
if ([IO.Path]::GetFullPath($target) -ine $expectedTarget) {
    throw "Packaged shortcut target is incorrect: $($shortcut.TargetPath)"
}
if (-not (Test-Path -LiteralPath $expectedTarget -PathType Leaf)) {
    throw 'Packaged shortcut target file is missing.'
}
Write-Host 'PowerShell smoke test passed.' -ForegroundColor Green
