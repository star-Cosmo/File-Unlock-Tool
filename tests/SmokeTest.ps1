$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$required = @(
    'Start_PDF_Unlock.bat',
    'unlock_pdf.ps1',
    'pdf_unlock_key.ico',
    'README.md',
    'LICENSE'
)
foreach ($file in $required) {
    $path = Join-Path $root $file
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        throw "Required project file is missing: $file"
    }
}

$tokens = $null
$parseErrors = $null
[System.Management.Automation.Language.Parser]::ParseFile(
    (Join-Path $root 'unlock_pdf.ps1'),
    [ref]$tokens,
    [ref]$parseErrors
) | Out-Null
if ($parseErrors.Count -gt 0) {
    $parseErrors | ForEach-Object { Write-Error $_.Message }
    throw 'PowerShell syntax validation failed.'
}

$scriptText = Get-Content -LiteralPath (Join-Path $root 'unlock_pdf.ps1') -Raw
foreach ($marker in @('New-DesktopShortcut', 'QPDF.QPDF', 'Read-Host', '_unlocked.pdf', 'Initialize-Application', '@-')) {
    if ($scriptText -notlike "*$marker*") {
        throw "Expected feature marker is missing: $marker"
    }
}

# Exercise the Windows Script Host shortcut COM object on a temporary path.
$iconPath = Join-Path $root 'pdf_unlock_key.ico'
$tempShortcut = Join-Path $env:TEMP 'PDF-Unlock-Tool-SmokeTest.lnk'
$shell = New-Object -ComObject WScript.Shell
$shortcut = $shell.CreateShortcut($tempShortcut)
$shortcut.TargetPath = $env:ComSpec
$shortcut.Arguments = '/c exit 0'
$shortcut.WorkingDirectory = $env:TEMP
$shortcut.IconLocation = $iconPath + ',0'
$shortcut.Save()
if (-not (Test-Path -LiteralPath $tempShortcut -PathType Leaf)) {
    throw 'Windows shortcut creation test failed.'
}
$null = Remove-Item -LiteralPath $tempShortcut -Force

Write-Host 'Smoke test passed: files exist, PowerShell syntax parses, required features are present, and Windows shortcut creation works.' -ForegroundColor Green
