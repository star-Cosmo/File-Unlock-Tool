# File Unlock Tool bootstrapper | Author: star white | Windows PowerShell 5.1
$ErrorActionPreference = 'Stop'
$script:InstallRoot = Join-Path $env:LOCALAPPDATA 'Programs\File-Unlock-Tool'
$script:AppRoot = $PSScriptRoot
$script:Required = @('Start_File_Unlock.bat','Start_PDF_Unlock.bat','file_unlock.ps1','file_unlock.py','pdf_unlock_key.ico','requirements.txt','README.md','LICENSE')
try {
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    [Console]::InputEncoding = $utf8
    [Console]::OutputEncoding = $utf8
    $OutputEncoding = $utf8
} catch {}

function Show-Header {
    try { $Host.UI.RawUI.WindowTitle = 'File Unlock Tool - star white' } catch {}
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host '                 文件解锁工具 File Unlock Tool' -ForegroundColor Cyan
    Write-Host '                   作者：star white' -ForegroundColor DarkCyan
    Write-Host '============================================================' -ForegroundColor Cyan
}
function New-KeyShortcut {
    $launcher = Join-Path $script:AppRoot 'Start_File_Unlock.bat'
    $icon = Join-Path $script:AppRoot 'pdf_unlock_key.ico'
    $desktop = [Environment]::GetFolderPath('DesktopDirectory')
    if (-not (Test-Path -LiteralPath $desktop -PathType Container)) { throw '无法定位桌面目录。' }
    $path = Join-Path $desktop 'File Unlock Tool.lnk'
    $shell = New-Object -ComObject WScript.Shell
    $link = $shell.CreateShortcut($path)
    $link.TargetPath = Join-Path $env:SystemRoot 'System32\cmd.exe'
    $link.Arguments = '/c ""' + $launcher + '""'
    $link.WorkingDirectory = $script:AppRoot
    $link.Description = 'File Unlock Tool - by star white'
    if (Test-Path -LiteralPath $icon) { $link.IconLocation = $icon + ',0' }
    $link.Save()
    return $path
}
function Initialize-App {
    $install = [IO.Path]::GetFullPath($script:InstallRoot).TrimEnd('\')
    $source = [IO.Path]::GetFullPath($PSScriptRoot).TrimEnd('\')
    if ($source -ine $install) {
        New-Item -ItemType Directory -Path $install -Force | Out-Null
        foreach ($name in $script:Required) {
            $from = Join-Path $source $name
            if (-not (Test-Path -LiteralPath $from -PathType Leaf)) { throw "项目文件缺失：$name。请完整解压 ZIP。" }
            Copy-Item -LiteralPath $from -Destination (Join-Path $install $name) -Force
        }
        $script:AppRoot = $install
        Write-Host "程序已初始化到：$install" -ForegroundColor Green
    } else { $script:AppRoot = $install }
    $marker = Join-Path $script:AppRoot '.first-run-complete'
    if (-not (Test-Path -LiteralPath $marker)) {
        Write-Host ''
        $choice = Read-Host '首次运行：是否在桌面创建钥匙图标快捷方式？(Y/N)'
        if ($choice -match '^(Y|YES)$') {
            try { Write-Host ("快捷方式已创建：{0}" -f (New-KeyShortcut)) -ForegroundColor Green }
            catch { Write-Host ("快捷方式创建失败：{0}" -f $_.Exception.Message) -ForegroundColor Yellow }
        } else { Write-Host '已跳过桌面快捷方式。' -ForegroundColor Gray }
        Set-Content -LiteralPath $marker -Value (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') -Encoding UTF8
    }
}
function Find-WinGet {
    $cmd = Get-Command winget.exe -ErrorAction SilentlyContinue | Where-Object { $_.CommandType -eq 'Application' } | Select-Object -First 1
    if ($cmd) { return $cmd.Source }
    $candidate = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\winget.exe'
    if (Test-Path -LiteralPath $candidate) { return $candidate }
    return $null
}
function Install-Package {
    param([string]$Id,[string]$Name)
    $winget = Find-WinGet
    if (-not $winget) { Write-Host '未找到 WinGet。请在 Microsoft Store 安装/更新“应用安装程序”。' -ForegroundColor Yellow; return $false }
    Write-Host "正在安装 $Name，请保持网络连接……" -ForegroundColor Cyan
    & $winget install -e --id $Id --accept-package-agreements --accept-source-agreements
    if ($LASTEXITCODE -ne 0) { Write-Host "$Name 安装失败，退出代码：$LASTEXITCODE" -ForegroundColor Red; return $false }
    return $true
}
function Find-Python {
    $py = Get-Command py.exe -ErrorAction SilentlyContinue | Where-Object { $_.CommandType -eq 'Application' } | Select-Object -First 1
    if ($py) {
        & $py.Source -3 -c 'import sys; raise SystemExit(0 if sys.version_info >= (3,11) else 1)' *> $null
        if ($LASTEXITCODE -eq 0) { return @{ Exe=$py.Source; Prefix=@('-3') } }
    }
    $cmd = Get-Command python.exe -ErrorAction SilentlyContinue | Where-Object { $_.CommandType -eq 'Application' } | Select-Object -First 1
    if ($cmd) {
        & $cmd.Source -c 'import sys; raise SystemExit(0 if sys.version_info >= (3,11) else 1)' *> $null
        if ($LASTEXITCODE -eq 0) { return @{ Exe=$cmd.Source; Prefix=@() } }
    }
    return $null
}
function Ensure-Python {
    $python = Find-Python
    if (-not $python) {
        Write-Host '需要 Python 3.11 或更高版本（仅用于 Excel 模块）。' -ForegroundColor Yellow
        if ((Read-Host '是否通过 WinGet 自动安装 Python 3.12？(Y/N)') -notmatch '^(Y|YES)$') { throw '未安装 Python，无法启动程序。' }
        if (-not (Install-Package 'Python.Python.3.12' 'Python 3.12')) { throw 'Python 安装失败。' }
        $env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User') + ';' + (Join-Path $env:LOCALAPPDATA 'Programs\Python\Python312') + ';' + (Join-Path $env:LOCALAPPDATA 'Programs\Python\Python312\Scripts')
        $python = Find-Python
        if (-not $python) { throw 'Python 已安装，但当前窗口尚未识别。请重新双击启动程序。' }
    }
    $check = @(); $check += $python.Prefix
    $check += @('-c',"import importlib.metadata as m; raise SystemExit(0 if m.version('msoffcrypto-tool') == '6.1.2' else 1)")
    & $python.Exe @check *> $null
    if ($LASTEXITCODE -ne 0) {
        Write-Host '正在安装 Excel 处理组件……' -ForegroundColor Cyan
        $args = @(); $args += $python.Prefix
        $args += @('-m','pip','install','--disable-pip-version-check','-r',(Join-Path $script:AppRoot 'requirements.txt'))
        & $python.Exe @args
        if ($LASTEXITCODE -ne 0) { throw 'Python 依赖安装失败，请检查网络后重新运行。' }
    }
    return $python
}

try {
    Clear-Host
    Show-Header
    Initialize-App
    $python = Ensure-Python
    $engine = Join-Path $script:AppRoot 'file_unlock.py'
    if (-not (Test-Path -LiteralPath $engine -PathType Leaf)) { throw '找不到 file_unlock.py。' }
    Write-Host '环境检查完成，正在启动文件处理引擎……' -ForegroundColor Green
    $run = @(); $run += $python.Prefix; $run += @($engine)
    & $python.Exe @run
    if ($LASTEXITCODE -ne 0) { throw "文件处理引擎退出代码：$LASTEXITCODE" }
} catch {
    Write-Host ''
    Write-Host '启动过程中发生错误：' -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}
