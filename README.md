# PDF 解锁工具 | PDF Unlock Tool

**作者 / Author：star white**  
**版本 / Version：v1.1.0**  
**平台 / Platform：Windows 10 / Windows 11**

一个面向 Windows 用户的轻量 PDF 解锁工具。输入 PDF 文件路径和你已知的打开密码，即可在原文件旁生成无需密码打开的副本。程序基于 qpdf，提供中文交互、首次初始化、qpdf 自动安装，以及带钥匙图标的桌面快捷方式。

A lightweight Windows utility that creates an unlocked copy of a PDF when you already know its open password. Powered by qpdf, with first-run setup, optional qpdf installation, and a desktop shortcut with a key icon.

> **授权使用：** 本工具不会破解、猜测或恢复未知密码。请只处理你拥有或已获授权处理的 PDF。  
> **Authorized use only:** This tool does not crack, guess, or recover unknown passwords. Use it only with PDFs you own or are authorized to process.

---

## 中文说明

### 功能特点

- **双击启动：** 解压项目后，双击 Start_PDF_Unlock.bat，不需要手动输入命令。
- **首次初始化：** 第一次运行时，程序会把自身复制到 %LOCALAPPDATA%\Programs\PDF-Unlock-Tool。快捷方式指向这个稳定目录，不依赖 Downloads 或临时解压目录。
- **钥匙图标快捷方式：** 首次运行时询问是否在桌面创建“PDF Unlock Tool”桌面快捷方式；输入 Y 后使用项目自带的 pdf_unlock_key.ico。
- **自动检测 / 安装 qpdf：** 已安装则直接使用；未安装时可选择通过 WinGet 安装 QPDF.QPDF。
- **支持中文路径：** 支持空格、中文字符，以及从资源管理器复制的带双引号路径。
- **密码隐藏输入：** 输入密码时窗口不显示字符。
- **避免覆盖：** 默认生成 _unlocked.pdf；若重名则自动使用 _unlocked_2.pdf、_unlocked_3.pdf 等名称。
- **连续处理：** 一次运行可以连续解锁多个 PDF。
- **本地处理：** PDF 文件不会被上传到网络。

### 第一次使用（电脑小白）

1. 在 GitHub 仓库页面点击 **Code → Download ZIP**。
2. 右键下载的 ZIP，选择“全部解压缩”。不要在 ZIP 预览窗口内直接运行。
3. 打开解压后的文件夹，双击 Start_PDF_Unlock.bat。
4. 首次运行时，程序会初始化到 %LOCALAPPDATA%\Programs\PDF-Unlock-Tool，并询问是否在桌面创建快捷方式。输入 Y 创建钥匙图标快捷方式，输入 N 跳过。此问题只在首次初始化时询问一次。
5. 程序检查 qpdf。如果没有安装，会询问是否自动安装；输入 Y，等待 WinGet 完成。安装需要网络，部分电脑可能出现 Windows 安全或安装确认窗口。
6. 按提示粘贴 PDF 完整路径并回车。路径两侧带双引号也可以识别。
7. 输入 PDF 打开密码并回车。输入字符不会显示，这是正常现象。
8. 成功后，程序会显示新 PDF 的保存位置。新文件与原文件在同一目录，原文件保持不变。

**初始化之后：**

- 创建了快捷方式：以后双击桌面上的 **PDF Unlock Tool**（钥匙图标）即可运行。
- 没有创建快捷方式：打开 %LOCALAPPDATA%\Programs\PDF-Unlock-Tool，双击其中的 Start_PDF_Unlock.bat。
- 确认本地程序目录已生成后，可以删除最初下载的 ZIP 和解压目录；若要更新程序，请保留或重新下载新版 ZIP。

### 后续使用与批量处理

启动后粘贴 PDF 路径、输入对应密码即可。完成后输入 Y 继续处理下一个 PDF，输入 N 结束；在路径提示处输入 Q 可以退出。

输出文件示例：

- 原文件：IMX742_Datasheet.pdf
- 第一次输出：IMX742_Datasheet_unlocked.pdf
- 如果文件已存在：IMX742_Datasheet_unlocked_2.pdf

### 更新程序

下载新版 ZIP 并解压，然后从新版目录双击 Start_PDF_Unlock.bat。程序会把新版文件复制到同一个用户程序目录，已有桌面快捷方式无需重新创建。确认新版可以正常运行后，再删除新版解压目录。

### qpdf 安装

自动安装需要 WinGet（通常由 Microsoft Store 的“应用安装程序”提供）。如果没有 WinGet，请先从 Microsoft Store 安装或更新“应用安装程序”，也可以从 [qpdf 官方 Releases](https://github.com/qpdf/qpdf/releases/latest) 手动安装。

手动安装命令：

    winget install -e --id QPDF.QPDF

### 常见问题

| 问题 | 处理方法 |
|---|---|
| 提示找不到 unlock_pdf.ps1 | 请完整解压 ZIP，并确认 BAT、PS1、ICO 文件位于同一目录。 |
| 找不到 WinGet | 安装/更新 Microsoft Store 中的“应用安装程序”，或手动安装 qpdf。 |
| 安装后仍检测不到 qpdf | 关闭工具重新打开；若仍失败，检查 qpdf 默认安装目录或 PATH。 |
| 密码错误 / 解锁失败 | 核对密码（区分大小写）；文件损坏、权限不足或特殊加密也可能导致失败。 |
| 桌面快捷方式创建失败 | 程序仍可运行。检查当前用户桌面是否可写，或直接进入本地程序目录运行 BAT。 |
| 之后想补建快捷方式 | 在本地程序目录右键 Start_PDF_Unlock.bat，选择“发送到 → 桌面快捷方式”；再到快捷方式属性中指定 pdf_unlock_key.ico。 |

### 隐私与安全

- PDF 文件和密码只在本机处理，程序不会上传 PDF。
- 密码通过 qpdf 的 @- 标准输入响应参数传递，不会直接出现在 qpdf 进程命令行或 PowerShell 命令历史中。
- 密码在调用 qpdf 时会短暂存在于 PowerShell 进程内存中；本工具无法保证抵御本机管理员、恶意软件或内存检查。
- 不要在不可信电脑上输入敏感密码。重要文件请自行保留备份。

### 技术与许可

本项目使用 Windows Batch、Windows PowerShell 5.1 和 qpdf。qpdf 不随本项目打包，属于独立第三方软件并遵循其自身许可。qpdf 的 @- 功能允许从标准输入读取逐行参数，可避免将密码直接放在进程命令行中。详见 [qpdf 命令行文档](https://qpdf.readthedocs.io/en/stable/cli.html)。

本仓库脚本按 MIT License 发布，见 LICENSE。qpdf 不属于本仓库代码。

---

## English

### Overview

PDF Unlock Tool is a small Windows utility by **star white**. It uses qpdf to create an unlocked copy of a PDF when you already know the document's open password.

### Features

- Double-click launcher: Start_PDF_Unlock.bat.
- First-run setup copies the app to %LOCALAPPDATA%\Programs\PDF-Unlock-Tool.
- Optionally creates a desktop shortcut named **PDF解锁工具**, using the bundled key icon.
- Detects qpdf and offers to install QPDF.QPDF through WinGet when missing.
- Accepts paths with spaces, Chinese characters, and surrounding quotes.
- Hides password entry and passes qpdf arguments through standard input.
- Creates a filename ending in _unlocked.pdf beside the original; numbered suffixes prevent overwrites.
- Allows multiple PDFs to be processed in one session.
- Processes files locally. No PDF upload is performed.

### Quick Start

1. On GitHub, choose **Code → Download ZIP**.
2. Extract the ZIP completely. Do not run files from inside the ZIP preview.
3. Double-click Start_PDF_Unlock.bat.
4. On first launch, the app copies itself to %LOCALAPPDATA%\Programs\PDF-Unlock-Tool and asks whether to create a desktop shortcut. Enter Y or N.
5. If qpdf is missing, enter Y to install it with WinGet. Internet access is required.
6. Paste the full PDF path, press Enter, and enter the known PDF open password.
7. The unlocked copy is saved beside the source file. The source PDF is not intentionally modified.

After setup, use the desktop shortcut (if created), or run Start_PDF_Unlock.bat from the local application folder. To update, extract a newer ZIP and run its launcher; the files will be copied to the same local folder.

### Requirements

- Windows 10 or Windows 11.
- Windows PowerShell 5.1.
- qpdf. The tool can offer installation through WinGet.
- Internet access for automatic qpdf installation.

Manual qpdf installation:

    winget install -e --id QPDF.QPDF

If WinGet is unavailable, install qpdf from the [official qpdf releases](https://github.com/qpdf/qpdf/releases/latest).

### Security and Limitations

This utility does not crack or recover unknown passwords. Use it only for PDFs you own or are authorized to process. PDF files are processed locally. The password is not placed directly in qpdf's process command line, but it exists briefly in PowerShell process memory while qpdf runs. Do not use the tool on an untrusted computer.

### Third-party Dependency and License

This repository does not bundle qpdf. qpdf is a separate project with its own license; see the [qpdf project](https://github.com/qpdf/qpdf). The scripts in this repository are released under the MIT License. See LICENSE.

---

Made by **star white**.
