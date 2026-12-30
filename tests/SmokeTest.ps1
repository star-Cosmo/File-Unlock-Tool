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
$resolved = $shortcut.Resolve($true)
if (-not $resolved) {
    throw 'Windows Shell could not resolve the packaged shortcut.'
}
$target = [string]$shortcut.TargetPath
$expectedTarget = [IO.Path]::GetFullPath((Join-Path $root 'Start_File_Unlock.bat'))
if ([string]::IsNullOrWhiteSpace($target) -or
    [IO.Path]::GetFullPath($target) -ine $expectedTarget) {
    throw "Packaged shortcut resolved to an unexpected target: $target"
}
Write-Host "Packaged shortcut resolves to: $target"
Write-Host 'PowerShell smoke test passed.' -ForegroundColor Green
