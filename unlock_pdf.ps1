#requires -Version 5.1
<#
.SYNOPSIS
  Interactive PDF unlock helper for Windows.
.AUTHOR
  star white
.DESCRIPTION
  Detects or installs qpdf through WinGet, then creates an unlocked copy
  using a password supplied by the user. The source PDF is not modified.
#>

$ErrorActionPreference = 'Stop'
$script:Author = 'star white'

try {
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    [Console]::OutputEncoding = $utf8
    [Console]::InputEncoding = $utf8
    $OutputEncoding = $utf8
} catch {}

function Show-Banner {
    Clear-Host
    try { $Host.UI.RawUI.WindowTitle = 'PDF Unlock Tool - star white' } catch {}
    Write-Host '====================================================' -ForegroundColor Cyan
    Write-Host '                  PDF 解锁工具' -ForegroundColor Cyan
    Write-Host '====================================================' -ForegroundColor Cyan
    Write-Host ('作者：{0}' -f $script:Author) -ForegroundColor DarkCyan
    Write-Host '本工具使用已知密码生成解锁副本，不会修改原始 PDF。'
    Write-Host ''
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
    if (${env:ProgramFiles(x86)}) { $candidates += (Join-Path ${env:ProgramFiles(x86)} 'qpdf\bin\qpdf.exe') }
    if ($env:LOCALAPPDATA) { $candidates += (Join-Path $env:LOCALAPPDATA 'Programs\qpdf\bin\qpdf.exe') }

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
        Write-Host '请安装 Microsoft Store 中的“应用安装程序”，或访问：'
        Write-Host 'https://github.com/qpdf/qpdf/releases/latest' -ForegroundColor Cyan
        return $null
    }

    Write-Host '正在通过 WinGet 安装 qpdf，请稍候……' -ForegroundColor Cyan
    & $winget.Source install --exact --id QPDF.QPDF --accept-package-agreements --accept-source-agreements
    $code = $LASTEXITCODE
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
        $value = Read-Host '请粘贴 PDF 文件完整路径，然后按回车'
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
    $dir = [IO.Path]::GetDirectoryName($InputPath)
    $name = [IO.Path]::GetFileNameWithoutExtension($InputPath)
    $target = Join-Path $dir ($name + '_unlocked.pdf')
    $i = 2
    while (Test-Path -LiteralPath $target) {
        $target = Join-Path $dir ($name + "_unlocked_$i.pdf")
        $i++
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

    $info = New-Object System.Diagnostics.ProcessStartInfo
    $info.FileName = $QpdfPath
    $info.Arguments = '@-'
    $info.UseShellExecute = $false
    $info.RedirectStandardInput = $true
    $info.CreateNoWindow = $false

    $process = New-Object System.Diagnostics.Process
    $process.StartInfo = $info
    $started = $false
    $bytes = $null
    try {
        if (-not $process.Start()) { throw '无法启动 qpdf.exe。' }
        $started = $true

        # qpdf @- reads one complete command-line argument per line.
        # This keeps passwords out of the process command line and shell history.
        $args = @($InputPath, ('--password=' + $Password), '--decrypt', $OutputPath)
        $payload = [string]::Join("`n", $args) + "`n"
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
        $args = $null
    }
}

try {
    Show-Banner
    $qpdf = Find-Qpdf
    if (-not $qpdf) {
        Write-Host '未检测到 qpdf。' -ForegroundColor Yellow
        $choice = Read-Host '是否现在通过 WinGet 自动安装 qpdf？(Y/N)'
        if ($choice -match '^(Y|YES)$') {
            $qpdf = Install-Qpdf
        } else {
            Write-Host '已取消。安装 qpdf 后可重新运行本工具。' -ForegroundColor Yellow
            exit 0
        }
    }
    if (-not $qpdf) { throw '未能找到 qpdf.exe。请查看 README.md 中的手动安装说明。' }

    Write-Host ("已找到 qpdf：{0}" -f $qpdf) -ForegroundColor Green
    & $qpdf --version
    if ($LASTEXITCODE -ne 0) { throw 'qpdf 版本检查失败。' }

    $inputPath = Read-PdfPath
    $outputPath = Get-OutputPath $inputPath

    Write-Host ''
    Write-Host '请输入 PDF 打开密码，然后按回车。' -ForegroundColor Cyan
    Write-Host '输入时不会显示字符，这是正常现象。' -ForegroundColor Yellow
    $secure = Read-Host -Prompt '密码' -AsSecureString
    if ($secure.Length -eq 0) {
        $secure.Dispose()
        throw '密码不能为空。'
    }

    $bstr = [IntPtr]::Zero
    $password = $null
    try {
        $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
        $password = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
    }
    finally {
        if ($bstr -ne [IntPtr]::Zero) {
            [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
        }
        $secure.Dispose()
    }

    Write-Host '正在解锁，请稍候……' -ForegroundColor Cyan
    $exitCode = Invoke-Qpdf -QpdfPath $qpdf -InputPath $inputPath -OutputPath $outputPath -Password $password
    $password = $null

    $valid = (Test-Path -LiteralPath $outputPath -PathType Leaf)
    if ($valid) { $valid = ((Get-Item -LiteralPath $outputPath).Length -gt 0) }

    if (($exitCode -eq 0 -or $exitCode -eq 3) -and $valid) {
        Write-Host ''
        Write-Host '解锁完成！' -ForegroundColor Green
        if ($exitCode -eq 3) {
            Write-Host 'qpdf 报告警告，请检查生成的 PDF。' -ForegroundColor Yellow
        }
        Write-Host ("新文件位置：{0}" -f $outputPath) -ForegroundColor Green
        Write-Host '原始 PDF 已保留，没有被覆盖。' -ForegroundColor Green
        exit 0
    }

    if (Test-Path -LiteralPath $outputPath -PathType Leaf) {
        Remove-Item -LiteralPath $outputPath -Force -ErrorAction SilentlyContinue
    }
    throw ("解锁失败，qpdf 退出代码：{0}。请检查密码和 PDF 文件。" -f $exitCode)
}
catch {
    $password = $null
    Write-Host ''
    Write-Host '运行过程中发生错误：' -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}
