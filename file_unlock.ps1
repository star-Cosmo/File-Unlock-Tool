# File Unlock Tool bootstrapper | Author: star white | Windows PowerShell 5.1
$ErrorActionPreference = 'Stop'
$script:InstallRoot = Join-Path $env:LOCALAPPDATA 'Programs\File-Unlock-Tool'
$script:AppRoot = $PSScriptRoot
$script:Required = @(
    'File Unlock Tool.lnk',
    'Start_File_Unlock.bat',
    'Start_PDF_Unlock.bat',
    'file_unlock.ps1',
    'file_unlock.py',
    'pdf_unlock_key.ico',
    'requirements.txt',
    'README.md',
    'LICENSE'
)

try {
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    [Console]::InputEncoding = $utf8
    [Console]::OutputEncoding = $utf8
    $OutputEncoding = $utf8
} catch { }

function Show-Header {
    try {
        $Host.UI.RawUI.WindowTitle = 'File Unlock Tool - star white'
    } catch { }
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host '                 文件解锁工具 File Unlock Tool' -ForegroundColor Cyan
    Write-Host '                   作者：star white' -ForegroundColor DarkCyan
    Write-Host '============================================================' -ForegroundColor Cyan
}

function New-KeyShortcut {
    $launcher = Join-Path $script:AppRoot 'Start_File_Unlock.bat'
    $icon = Join-Path $script:AppRoot 'pdf_unlock_key.ico'
    $desktop = [Environment]::GetFolderPath('DesktopDirectory')
    if (-not (Test-Path -LiteralPath $desktop -PathType Container)) {
        throw '无法定位桌面目录。'
    }
    $shortcutPath = Join-Path $desktop 'File Unlock Tool.lnk'
    $shell = New-Object -ComObject WScript.Shell
    $shortcut = $shell.CreateShortcut($shortcutPath)
    $shortcut.TargetPath = Join-Path $env:SystemRoot 'System32\cmd.exe'
    $shortcut.Arguments = '/c ""' + $launcher + '""'
    $shortcut.WorkingDirectory = $script:AppRoot
    $shortcut.Description = 'File Unlock Tool - by star white'
    if (Test-Path -LiteralPath $icon -PathType Leaf) {
        $shortcut.IconLocation = $icon + ',0'
    }
    $shortcut.Save()
    return $shortcutPath
}

function Initialize-App {
    $installPath = [IO.Path]::GetFullPath($script:InstallRoot).TrimEnd('\')
    $sourcePath = [IO.Path]::GetFullPath($PSScriptRoot).TrimEnd('\')

    if ($sourcePath -ine $installPath) {
        New-Item -ItemType Directory -Path $installPath -Force | Out-Null
        foreach ($fileName in $script:Required) {
            $sourceFile = Join-Path $sourcePath $fileName
            if (-not (Test-Path -LiteralPath $sourceFile -PathType Leaf)) {
                throw "项目文件缺失：$fileName。请完整解压 ZIP。"
            }
            Copy-Item -LiteralPath $sourceFile -Destination (Join-Path $installPath $fileName) -Force
        }
        $script:AppRoot = $installPath
        Write-Host "程序已初始化到：$installPath" -ForegroundColor Green
    }
    else {
        $script:AppRoot = $installPath
    }

    $marker = Join-Path $script:AppRoot '.first-run-complete'
    if (-not (Test-Path -LiteralPath $marker -PathType Leaf)) {
        Write-Host ''
        $choice = Read-Host '首次运行：是否在桌面创建钥匙图标快捷方式？(Y/N)'
        if ($choice -match '^(Y|YES)$') {
            try {
                $createdShortcut = New-KeyShortcut
                Write-Host "快捷方式已创建：$createdShortcut" -ForegroundColor Green
            }
            catch {
                Write-Host "快捷方式创建失败：$($_.Exception.Message)" -ForegroundColor Yellow
            }
        }
        else {
            Write-Host '已跳过桌面快捷方式。' -ForegroundColor Gray
        }
        Set-Content -LiteralPath $marker -Value (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') -Encoding UTF8
    }
}

function Find-WinGet {
    $command = Get-Command winget.exe -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandType -eq 'Application' } |
        Select-Object -First 1
    if ($command) {
        return $command.Source
    }
    $candidate = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\winget.exe'
    if (Test-Path -LiteralPath $candidate -PathType Leaf) {
        return $candidate
    }
    return $null
}

function Install-ToolPackage {
    param(
        [Parameter(Mandatory = $true)][string]$PackageId,
        [Parameter(Mandatory = $true)][string]$DisplayName
    )
    $wingetPath = Find-WinGet
    if (-not $wingetPath) {
        Write-Host '未找到 WinGet。请在 Microsoft Store 安装/更新“应用安装程序”。' -ForegroundColor Yellow
        return $false
    }
    Write-Host "正在安装 $DisplayName，请保持网络连接……" -ForegroundColor Cyan
    $savedErrorAction = $ErrorActionPreference
    try {
        # PowerShell 5.1 may surface native stderr as NativeCommandError.
        # Keep it non-terminating and rely on the process exit code.
        $ErrorActionPreference = 'Continue'
        & $wingetPath install -e --id $PackageId --accept-package-agreements --accept-source-agreements
        $packageExitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $savedErrorAction
    }
    if ($packageExitCode -ne 0) {
        Write-Host "$DisplayName 安装失败，退出代码：$packageExitCode" -ForegroundColor Red
        return $false
    }
    return $true
}

function Find-Python {
    $pyCommand = Get-Command py.exe -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandType -eq 'Application' } |
        Select-Object -First 1
    if ($pyCommand) {
        $savedErrorAction = $ErrorActionPreference
        try {
            $ErrorActionPreference = 'Continue'
            & $pyCommand.Source -3 -c 'import sys; raise SystemExit(0 if sys.version_info >= (3,11) else 1)' 2>$null
            $pythonExitCode = $LASTEXITCODE
        }
        finally {
            $ErrorActionPreference = $savedErrorAction
        }
        if ($pythonExitCode -eq 0) {
            $result = [pscustomobject]@{ Exe = $pyCommand.Source; Prefix = @('-3') }
            return $result
        }
    }

    $pythonCommand = Get-Command python.exe -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandType -eq 'Application' } |
        Select-Object -First 1
    if ($pythonCommand) {
        $savedErrorAction = $ErrorActionPreference
        try {
            $ErrorActionPreference = 'Continue'
            & $pythonCommand.Source -c 'import sys; raise SystemExit(0 if sys.version_info >= (3,11) else 1)' 2>$null
            $pythonExitCode = $LASTEXITCODE
        }
        finally {
            $ErrorActionPreference = $savedErrorAction
        }
        if ($pythonExitCode -eq 0) {
            $result = [pscustomobject]@{ Exe = $pythonCommand.Source; Prefix = @() }
            return $result
        }
    }
    return $null
}

function Ensure-Python {
    $pythonInfo = Find-Python
    if (-not $pythonInfo) {
        Write-Host '需要 Python 3.11 或更高版本（用于 Excel 文件处理）。' -ForegroundColor Yellow
        $installChoice = Read-Host '是否通过 WinGet 自动安装 Python 3.12？(Y/N)'
        if ($installChoice -notmatch '^(Y|YES)$') {
            throw '未安装 Python，无法启动文件处理程序。'
        }
        if (-not (Install-ToolPackage -PackageId 'Python.Python.3.12' -DisplayName 'Python 3.12')) {
            throw 'Python 安装失败。'
        }
        $machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
        $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
        $pythonPath = Join-Path $env:LOCALAPPDATA 'Programs\Python\Python312'
        $pythonScripts = Join-Path $pythonPath 'Scripts'
        $env:Path = "$machinePath;$userPath;$pythonPath;$pythonScripts"
        $pythonInfo = Find-Python
        if (-not $pythonInfo) {
            throw 'Python 已安装，但当前窗口尚未识别。请关闭窗口后重新双击启动程序。'
        }
    }

    $checkArgs = @()
    $checkArgs += $pythonInfo.Prefix
    $checkArgs += @('-c', "import importlib.metadata as m; raise SystemExit(0 if m.version('msoffcrypto-tool') == '6.1.2' else 1)")
    $savedErrorAction = $ErrorActionPreference
    try {
        # A missing distribution normally makes importlib.metadata print a
        # Python traceback to stderr. That is an expected "not installed" result.
        $ErrorActionPreference = 'Continue'
        & $pythonInfo.Exe @checkArgs 2>$null
        $dependencyCheckExitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $savedErrorAction
    }

    if ($dependencyCheckExitCode -ne 0) {
        Write-Host '正在安装 Excel 处理组件……' -ForegroundColor Cyan
        $installArgs = @()
        $installArgs += $pythonInfo.Prefix
        $installArgs += @('-m', 'pip', 'install', '--disable-pip-version-check', '-r', (Join-Path $script:AppRoot 'requirements.txt'))
        $savedErrorAction = $ErrorActionPreference
        try {
            $ErrorActionPreference = 'Continue'
            & $pythonInfo.Exe @installArgs
            $pipExitCode = $LASTEXITCODE
        }
        finally {
            $ErrorActionPreference = $savedErrorAction
        }
        if ($pipExitCode -ne 0) {
            throw "Python 依赖安装失败，pip 退出代码：$pipExitCode。请检查网络后重新运行。"
        }
    }
    return $pythonInfo
}

try {
    Clear-Host
    Show-Header
    Initialize-App
    $pythonInfo = Ensure-Python
    $enginePath = Join-Path $script:AppRoot 'file_unlock.py'
    if (-not (Test-Path -LiteralPath $enginePath -PathType Leaf)) {
        throw '找不到 file_unlock.py。'
    }
    Write-Host '环境检查完成，正在启动文件处理引擎……' -ForegroundColor Green
    $runArgs = @()
    $runArgs += $pythonInfo.Prefix
    $runArgs += @($enginePath)
    & $pythonInfo.Exe @runArgs
    if ($LASTEXITCODE -ne 0) {
        throw "文件处理引擎退出代码：$LASTEXITCODE"
    }
}
catch {
    Write-Host ''
    Write-Host '启动过程中发生错误：' -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}
