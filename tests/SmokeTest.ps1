$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$launcherPath = Join-Path $root 'Start_PDF_Unlock.bat'
$scriptPath = Join-Path $root 'unlock_pdf.ps1'
$iconPath = Join-Path $root 'pdf_unlock_key.ico'

$required = @($launcherPath, $scriptPath, $iconPath, (Join-Path $root 'README.md'), (Join-Path $root 'LICENSE'))
foreach ($path in $required) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        throw "Required project file is missing: $path"
    }
}

$tokens = $null
$parseErrors = $null
[System.Management.Automation.Language.Parser]::ParseFile(
    $scriptPath,
    [ref]$tokens,
    [ref]$parseErrors
) | Out-Null
if ($parseErrors.Count -gt 0) {
    $parseErrors | ForEach-Object { Write-Error $_.Message }
    throw 'PowerShell syntax validation failed.'
}

$scriptText = Get-Content -LiteralPath $scriptPath -Raw
foreach ($marker in @('New-DesktopShortcut', 'QPDF.QPDF', 'Read-Host', '_unlocked.pdf', 'Initialize-Application', '@-', '[switch]$SelfTest')) {
    if ($scriptText -notlike "*$marker*") {
        throw "Expected feature marker is missing: $marker"
    }
}

# Run the application's actual first-run initialization in an isolated temp folder.
$testRoot = Join-Path $env:TEMP ('PDF-Unlock-Tool-FirstRun-' + [guid]::NewGuid().ToString('N'))
$powerShellExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$arguments = '-NoLogo -NoProfile -ExecutionPolicy Bypass -File "' + $scriptPath + '" -SelfTest -TestRoot "' + $testRoot + '"'
$processInfo = New-Object System.Diagnostics.ProcessStartInfo
$processInfo.FileName = $powerShellExe
$processInfo.Arguments = $arguments
$processInfo.UseShellExecute = $false
$processInfo.RedirectStandardOutput = $true
$processInfo.RedirectStandardError = $true
$processInfo.CreateNoWindow = $true

$process = New-Object System.Diagnostics.Process
$process.StartInfo = $processInfo
try {
    if (-not $process.Start()) {
        throw 'Could not start the first-run self-test process.'
    }
    $stdoutTask = $process.StandardOutput.ReadToEndAsync()
    $stderrTask = $process.StandardError.ReadToEndAsync()
    $process.WaitForExit()
    $stdout = $stdoutTask.Result
    $stderr = $stderrTask.Result
    if ($process.ExitCode -ne 0) {
        $nl = [Environment]::NewLine
        throw ("First-run self-test failed (exit {0}).{1}{2}{1}{3}" -f $process.ExitCode, $nl, $stdout, $stderr)
    }
    Write-Host $stdout
}
finally {
    $process.Dispose()
    if (Test-Path -LiteralPath $testRoot) {
        Remove-Item -LiteralPath $testRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Write-Host 'Smoke test passed: project files exist, PowerShell syntax parses, and real first-run initialization created the installed copy and key-icon shortcut.' -ForegroundColor Green
