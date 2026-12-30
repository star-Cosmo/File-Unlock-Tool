#requires -Version 5.1
<#
.SYNOPSIS
  Interactive PDF unlock helper for Windows.
.AUTHOR
  star white
.DESCRIPTION
  First-run setup copies the tool to LocalAppData, optionally creates a
  desktop shortcut with a key icon, and offers to install qpdf via WinGet.
#>

param(
    [switch]$SelfTest,
    [string]$TestRoot
)

$ErrorActionPreference = 'Stop'
$script:Author = 'star white'
$script:InstallDir = Join-Path $env:LOCALAPPDATA 'Programs\PDF-Unlock-Tool'
$script:AppRoot = $PSScriptRoot


try {
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    [Console]::OutputEncoding = $utf8
    [Console]::InputEncoding = $utf8
    $OutputEncoding = $utf8
} catch {}

function Show-Banner {
    Clear-Host
    try { $Host.UI.RawUI.WindowTitle = 'PDF Unlock Tool - star white' } catch {}
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host '                    PDF 解锁工具' -ForegroundColor Cyan
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host ('作者：{0}    版本：v1.1.0' -f $script:Author) -ForegroundColor DarkCyan
    Write-Host '使用你已知的密码生成解锁副本；原始 PDF 不会被覆盖。' -ForegroundColor Gray
    Write-Host ''
}

function Get-FullPathSafe([string]$Path) {
    return [System.IO.Path]::GetFullPath($Path).TrimEnd('\')
}

function New-DesktopShortcut {
    param([string]$DesktopOverride)
    $launcherPath = Join-Path $script:AppRoot 'Start_PDF_Unlock.bat'
    $iconPath = Join-Path $script:AppRoot 'pdf_unlock_key.ico'
    if (-not (Test-Path -LiteralPath $launcherPath -PathType Leaf)) {
        throw '启动文件 Start_PDF_Unlock.bat 不存在，无法创建快捷方式。'
    }

    $desktop = $DesktopOverride
    if ([string]::IsNullOrWhiteSpace($desktop)) {
        $desktop = [Environment]::GetFolderPath('DesktopDirectory')
    }
    if ([string]::IsNullOrWhiteSpace($desktop) -or -not (Test-Path -LiteralPath $desktop -PathType Container)) {
        throw '无法定位当前用户的桌面文件夹。'
    }

    $shortcutPath = Join-Path $desktop 'PDF Unlock Tool.lnk'
    $shell = New-Object -ComObject WScript.Shell
    $shortcut = $shell.CreateShortcut($shortcutPath)
    $shortcut.TargetPath = Join-Path $env:SystemRoot 'System32\cmd.exe'
    $shortcut.Arguments = '/c ""' + $launcherPath + '""'
    $shortcut.WorkingDirectory = $script:AppRoot
    $shortcut.Description = 'PDF Unlock Tool - by star white'
    $shortcut.WindowStyle = 1
    if (Test-Path -LiteralPath $iconPath -PathType Leaf) {
        $shortcut.IconLocation = $iconPath + ',0'
    }
    $shortcut.Save()
    return $shortcutPath
}

function Initialize-Application {
    param(
        [switch]$SelfTestMode,
        [string]$TestRoot,
        [string]$DesktopOverride
    )
    if ($SelfTestMode) {
        $script:InstallDir = Join-Path $TestRoot 'app'
    }
    $sourceRoot = Get-FullPathSafe $PSScriptRoot
    $installRoot = Get-FullPathSafe $script:InstallDir

    # A first launch from an extracted ZIP installs a stable per-user copy.
    if ($sourceRoot -ine $installRoot) {
        try {
            New-Item -ItemType Directory -Path $installRoot -Force | Out-Null
            $filesToCopy = @(
                'Start_PDF_Unlock.bat',
                'unlock_pdf.ps1',
                'pdf_unlock_key.ico',
                'README.md',
                'LICENSE'
            )
            foreach ($fileName in $filesToCopy) {
                $sourceFile = Join-Path $sourceRoot $fileName
                if (Test-Path -LiteralPath $sourceFile -PathType Leaf) {
                    Copy-Item -LiteralPath $sourceFile -Destination (Join-Path $installRoot $fileName) -Force
                }
            }
            $script:AppRoot = $installRoot
            Write-Host ('程序已初始化到：{0}' -f $script:AppRoot) -ForegroundColor Green
        }
        catch {
            Write-Host '无法复制到用户程序目录，将从当前解压目录运行。' -ForegroundColor Yellow
            Write-Host $_.Exception.Message -ForegroundColor Yellow
            $script:AppRoot = $sourceRoot
        }
    }
    else {
        $script:AppRoot = $installRoot
    }

    $markerPath = Join-Path $script:AppRoot '.first-run-complete'
    if (-not (Test-Path -LiteralPath $markerPath -PathType Leaf)) {
        Write-Host ''
        Write-Host '首次运行初始化' -ForegroundColor Cyan
        Write-Host '程序已准备好。桌面快捷方式会使用钥匙图标，并指向本机安装目录。'
        if ($SelfTestMode) {
            $choice = 'Y'
        }
        else {
            $choice = Read-Host '是否需要在桌面创建快捷方式？(Y/N)'
        }
        if ($choice -match '^(Y|YES)$') {
            try {
                $created = New-DesktopShortcut -DesktopOverride $DesktopOverride
                Write-Host ('桌面快捷方式已创建：{0}' -f $created) -ForegroundColor Green
            }
            catch {
                Write-Host '快捷方式创建失败，但程序仍可正常使用。' -ForegroundColor Yellow
                Write-Host $_.Exception.Message -ForegroundColor Yellow
                Write-Host ('你可以手动打开程序目录：{0}' -f $script:AppRoot) -ForegroundColor Yellow
            }
        }
        else {
            Write-Host '已跳过桌面快捷方式。以后仍可双击程序目录中的启动文件运行。' -ForegroundColor Gray
        }

        try {
            Set-Content -LiteralPath $markerPath -Value ('Initialized: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')) -Encoding UTF8
        }
        catch {
            Write-Host '无法写入初始化标记；下次启动时可能再次询问快捷方式。' -ForegroundColor Yellow
        }
        Write-Host ''
    }
}

function Find-Qpdf {
    $cmd = Get-Command 'qpdf.exe' -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandType -eq 'Application' } |
        Select-Object -First 1
    if ($cmd -and (Test-Path -LiteralPath $cmd.Source -PathType Leaf)) {
        return $cmd.Source
    }

    $candidates = @()
    if ($env:ProgramFiles) { $candidates += (Join-Path $env:ProgramFiles 'qpdf\bin\qpdf.exe') }
    $programFilesX86 = [Environment]::GetEnvironmentVariable('ProgramFiles(x86)')
    if ($programFilesX86) { $candidates += (Join-Path $programFilesX86 'qpdf\bin\qpdf.exe') }
    if ($env:LOCALAPPDATA) {
        $candidates += (Join-Path $env:LOCALAPPDATA 'Programs\qpdf\bin\qpdf.exe')
        $candidates += (Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links\qpdf.exe')
    }

    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath $candidate -PathType Leaf) { return $candidate }
    }
    return $null
}

function Install-Qpdf {
    $winget = Get-Command 'winget.exe' -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandType -eq 'Application' } |
        Select-Object -First 1
    if (-not $winget) {
        Write-Host '没有检测到 WinGet，无法自动安装 qpdf。' -ForegroundColor Yellow
        Write-Host '请先通过 Microsoft Store 安装“应用安装程序”，或访问：'
        Write-Host 'https://github.com/qpdf/qpdf/releases/latest' -ForegroundColor Cyan
        return $null
    }

    Write-Host '正在通过 WinGet 安装 qpdf。安装器可能需要联网或显示确认窗口……' -ForegroundColor Cyan
    $installOutput = & $winget.Source install --exact --id QPDF.QPDF --accept-package-agreements --accept-source-agreements 2>&1
    $code = $LASTEXITCODE
    $installOutput | ForEach-Object { Write-Host $_ }
    $installOutput = $null
    if ($code -ne 0) {
        Write-Host ("WinGet 安装失败，退出代码：{0}" -f $code) -ForegroundColor Yellow
        return $null
    }

    $machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = (@($machinePath, $userPath) | Where-Object { $_ }) -join ';'
    return (Find-Qpdf)
}

function Read-PdfPath {
    while ($true) {
        $value = Read-Host '请粘贴 PDF 文件完整路径，然后按回车（输入 Q 可退出）'
        if ($value -match '^(Q|QUIT)$') { return $null }
        if ([string]::IsNullOrWhiteSpace($value)) {
            Write-Host '路径不能为空，请重新输入。' -ForegroundColor Yellow
            continue
        }
        $value = $value.Trim()
        if (($value.StartsWith('"') -and $value.EndsWith('"')) -or
            ($value.StartsWith("'") -and $value.EndsWith("'"))) {
            $value = $value.Substring(1, $value.Length - 2)
        }
        $value = [Environment]::ExpandEnvironmentVariables($value)
        if (-not (Test-Path -LiteralPath $value -PathType Leaf)) {
            Write-Host '找不到文件，请检查路径。' -ForegroundColor Yellow
            continue
        }
        if ([IO.Path]::GetExtension($value) -ine '.pdf') {
            Write-Host '请选择 .pdf 文件。' -ForegroundColor Yellow
            continue
        }
        return (Resolve-Path -LiteralPath $value).Path
    }
}

function Get-OutputPath([string]$InputPath) {
    $directory = [IO.Path]::GetDirectoryName($InputPath)
    $name = [IO.Path]::GetFileNameWithoutExtension($InputPath)
    $target = Join-Path $directory ($name + '_unlocked.pdf')
    $index = 2
    while (Test-Path -LiteralPath $target) {
        $target = Join-Path $directory ($name + "_unlocked_$index.pdf")
        $index++
    }
    return $target
}

function Invoke-Qpdf {
    param(
        [string]$QpdfPath,
        [string]$InputPath,
        [string]$OutputPath,
        [string]$Password
    )

    $startInfo = New-Object System.Diagnostics.ProcessStartInfo
    $startInfo.FileName = $QpdfPath
    $startInfo.Arguments = '@-'
    $startInfo.UseShellExecute = $false
    $startInfo.RedirectStandardInput = $true
    $startInfo.CreateNoWindow = $false

    $process = New-Object System.Diagnostics.Process
    $process.StartInfo = $startInfo
    $started = $false
    $payload = $null
    $bytes = $null
    try {
        if (-not $process.Start()) { throw '无法启动 qpdf.exe。' }
        $started = $true

        # qpdf @- reads one argument per line from stdin. This avoids putting
        # the password directly in the process command line or shell history.
        $arguments = @($InputPath, ('--password=' + $Password), '--decrypt', $OutputPath)
        $newline = [string][char]10
        $payload = [string]::Join($newline, $arguments) + $newline
        $bytes = (New-Object System.Text.UTF8Encoding($false)).GetBytes($payload)
        $process.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length)
        $process.StandardInput.BaseStream.Flush()
        $process.StandardInput.Close()
        $process.WaitForExit()
        return [int]$process.ExitCode
    }
    finally {
        if ($started -and -not $process.HasExited) {
            try { $process.Kill(); $process.WaitForExit() } catch {}
        }
        $process.Dispose()
        $payload = $null
        $bytes = $null
        $arguments = $null
    }
}

function Invoke-UnlockLoop([string]$QpdfPath) {
    while ($true) {
        $inputPath = Read-PdfPath
        if ($null -eq $inputPath) { break }
        $outputPath = Get-OutputPath $inputPath

        Write-Host ''
        Write-Host '请输入 PDF 打开密码，然后按回车。输入时不会显示字符。' -ForegroundColor Cyan
        $securePassword = Read-Host -Prompt '密码' -AsSecureString
        if ($securePassword.Length -eq 0) {
            $securePassword.Dispose()
            Write-Host '密码不能为空。' -ForegroundColor Yellow
            continue
        }

        $bstr = [IntPtr]::Zero
        $plainPassword = $null
        try {
            $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($securePassword)
            $plainPassword = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
        }
        finally {
            if ($bstr -ne [IntPtr]::Zero) {
                [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
            }
            $securePassword.Dispose()
        }

        try {
            Write-Host '正在解锁，请稍候……' -ForegroundColor Cyan
            $exitCode = Invoke-Qpdf -QpdfPath $QpdfPath -InputPath $inputPath -OutputPath $outputPath -Password $plainPassword
            $validOutput = (Test-Path -LiteralPath $outputPath -PathType Leaf)
            if ($validOutput) { $validOutput = ((Get-Item -LiteralPath $outputPath).Length -gt 0) }

            if (($exitCode -eq 0 -or $exitCode -eq 3) -and $validOutput) {
                Write-Host ''
                Write-Host '解锁完成！' -ForegroundColor Green
                if ($exitCode -eq 3) {
                    Write-Host 'qpdf 报告了警告，但已生成文件；请打开新 PDF 检查内容。' -ForegroundColor Yellow
                }
                Write-Host ('新文件位置：{0}' -f $outputPath) -ForegroundColor Green
                Write-Host '原始 PDF 已保留，没有被覆盖。' -ForegroundColor Green
            }
            else {
                if (Test-Path -LiteralPath $outputPath -PathType Leaf) {
                    Remove-Item -LiteralPath $outputPath -Force -ErrorAction SilentlyContinue
                }
                Write-Host ("解锁失败，qpdf 退出代码：{0}。请检查密码、文件是否损坏或文件权限。" -f $exitCode) -ForegroundColor Red
            }
        }
        catch {
            if (Test-Path -LiteralPath $outputPath -PathType Leaf) {
                Remove-Item -LiteralPath $outputPath -Force -ErrorAction SilentlyContinue
            }
            Write-Host ('处理失败：{0}' -f $_.Exception.Message) -ForegroundColor Red
        }
        finally {
            $plainPassword = $null
        }

        Write-Host ''
        $again = Read-Host '是否继续解锁另一个 PDF？(Y/N)'
        if ($again -notmatch '^(Y|YES)$') { break }
        Write-Host ''
    }
}

if ($SelfTest) {
    try {
        if ([string]::IsNullOrWhiteSpace($TestRoot)) {
            throw 'SelfTest requires -TestRoot.'
        }
        $testRootFull = [System.IO.Path]::GetFullPath($TestRoot)
        $testDesktop = Join-Path $testRootFull 'desktop'
        New-Item -ItemType Directory -Path $testDesktop -Force | Out-Null
        Initialize-Application -SelfTestMode -TestRoot $testRootFull -DesktopOverride $testDesktop

        $expectedFiles = @('Start_PDF_Unlock.bat', 'unlock_pdf.ps1', 'pdf_unlock_key.ico', 'README.md', 'LICENSE', '.first-run-complete')
        foreach ($expectedFile in $expectedFiles) {
            $expectedPath = Join-Path $script:AppRoot $expectedFile
            if (-not (Test-Path -LiteralPath $expectedPath -PathType Leaf)) {
                throw ("First-run initialization did not create: {0}" -f $expectedFile)
            }
        }

        $testLink = Join-Path $testDesktop 'PDF Unlock Tool.lnk'
        if (-not (Test-Path -LiteralPath $testLink -PathType Leaf)) {
            throw 'First-run initialization did not create the desktop shortcut.'
        }
        $shell = New-Object -ComObject WScript.Shell
        $link = $shell.CreateShortcut($testLink)
        if ($link.Arguments -notlike '*Start_PDF_Unlock.bat*') {
            throw 'Desktop shortcut does not target the installed launcher.'
        }
        if ($link.IconLocation -notlike '*pdf_unlock_key.ico*') {
            throw 'Desktop shortcut does not reference the key icon.'
        }

        # A second launch must not repeat first-run prompts or remove the shortcut.
        $markerFile = Join-Path $script:AppRoot '.first-run-complete'
        Set-Content -LiteralPath $markerFile -Value 'SELFTEST-MARKER' -Encoding UTF8
        Initialize-Application -SelfTestMode -TestRoot $testRootFull -DesktopOverride $testDesktop
        if ((Get-Content -LiteralPath $markerFile -Raw).Trim() -ne 'SELFTEST-MARKER') {
            throw 'Second launch changed the first-run marker; setup may be repeating.'
        }
        if (-not (Test-Path -LiteralPath $testLink -PathType Leaf)) {
            throw 'Desktop shortcut was not preserved on the second launch.'
        }

        # Verify qpdf discovery/installation and exercise the real decrypt routine.
        $testQpdf = Find-Qpdf
        if (-not $testQpdf) {
            $testQpdf = Install-Qpdf
        }
        if (-not $testQpdf) {
            throw 'Self-test could not find or install qpdf.'
        }

        $plainPdf = Join-Path $testRootFull 'sample-source.pdf'
        $encryptedPdf = Join-Path $testRootFull 'sample-encrypted.pdf'
        $unlockedPdf = Get-OutputPath $encryptedPdf

        # Generate a minimal one-page PDF with correct xref offsets.
        $ascii = [System.Text.Encoding]::ASCII
        $newline = [string][char]10
        $builder = New-Object System.Text.StringBuilder
        [void]$builder.Append("%PDF-1.4" + $newline)
        $objects = @(
            ("1 0 obj" + $newline + "<< /Type /Catalog /Pages 2 0 R >>" + $newline + "endobj" + $newline),
            ("2 0 obj" + $newline + "<< /Type /Pages /Kids [3 0 R] /Count 1 >>" + $newline + "endobj" + $newline),
            ("3 0 obj" + $newline + "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 300 300] /Resources << /ProcSet [/PDF] >> >>" + $newline + "endobj" + $newline)
        )
        $offsets = New-Object System.Collections.Generic.List[int]
        foreach ($objectText in $objects) {
            $offsets.Add($ascii.GetByteCount($builder.ToString()))
            [void]$builder.Append($objectText)
        }
        $xrefOffset = $ascii.GetByteCount($builder.ToString())
        [void]$builder.Append(("xref" + $newline + "0 4" + $newline + "0000000000 65535 f " + $newline))
        foreach ($offset in $offsets) {
            [void]$builder.Append(("{0:D10} 00000 n " -f $offset) + $newline)
        }
        [void]$builder.Append(("trailer" + $newline + "<< /Size 4 /Root 1 0 R >>" + $newline + "startxref" + $newline + $xrefOffset + $newline + "%%EOF" + $newline))
        [System.IO.File]::WriteAllBytes($plainPdf, $ascii.GetBytes($builder.ToString()))

        & $testQpdf --encrypt 'test-user-password' 'test-owner-password' 256 -- $plainPdf $encryptedPdf
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $encryptedPdf -PathType Leaf)) {
            throw 'Self-test could not create the encrypted sample PDF.'
        }

        $decryptCode = Invoke-Qpdf -QpdfPath $testQpdf -InputPath $encryptedPdf -OutputPath $unlockedPdf -Password 'test-user-password'
        if (($decryptCode -ne 0 -and $decryptCode -ne 3) -or -not (Test-Path -LiteralPath $unlockedPdf -PathType Leaf)) {
            throw ("The qpdf decrypt integration test failed. Exit code: {0}" -f $decryptCode)
        }

        & $testQpdf --check $unlockedPdf
        if ($LASTEXITCODE -ne 0) {
            throw 'The unlocked sample PDF did not pass qpdf --check.'
        }

        $collisionOutput = Get-OutputPath $encryptedPdf
        if ($collisionOutput -notlike '*_unlocked_2.pdf') {
            throw 'The output-name collision test did not select the numbered suffix.'
        }

        Write-Host 'Self-test passed: first-run setup, key-icon shortcut, qpdf setup, PDF encryption/decryption, and output naming.' -ForegroundColor Green
        exit 0
    }
    catch {
        Write-Host $_.Exception.Message -ForegroundColor Red
        exit 1
    }
}

try {
    Show-Banner
    Initialize-Application
    $qpdf = Find-Qpdf
    if (-not $qpdf) {
        Write-Host '尚未检测到 qpdf（PDF 解锁引擎）。' -ForegroundColor Yellow
        $choice = Read-Host '是否现在自动安装 qpdf？(Y/N)'
        if ($choice -match '^(Y|YES)$') {
            $qpdf = Install-Qpdf
        }
        else {
            Write-Host '已跳过安装。下次可重新运行本工具，或按 README 手动安装 qpdf。' -ForegroundColor Yellow
            exit 0
        }
    }
    if (-not $qpdf) { throw '仍未找到 qpdf.exe。请检查 WinGet 安装结果，或参考 README 手动安装。' }

    Write-Host ("已找到 qpdf：{0}" -f $qpdf) -ForegroundColor Green
    & $qpdf --version
    if ($LASTEXITCODE -ne 0) { throw 'qpdf 版本检查失败。' }
    Write-Host ''
    Write-Host '提示：可以直接从资源管理器复制 PDF 文件路径并粘贴到窗口。' -ForegroundColor Gray
    Invoke-UnlockLoop -QpdfPath $qpdf
    Write-Host ''
    Write-Host '感谢使用 PDF 解锁工具！' -ForegroundColor Cyan
}
catch {
    Write-Host ''
    Write-Host '运行过程中发生错误：' -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}
