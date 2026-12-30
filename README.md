# File Unlock Tool（文件解锁工具）

**作者 / Author：star white**  
**当前开发版本 / Development version：2.0.0-dev**  
**平台 / Platform：Windows 10 / Windows 11**

> 中文为主，English follows the Chinese documentation.

File Unlock Tool 是一个面向 Windows 用户的本地文件解锁工具。用户提供自己拥有或已获授权处理的文件及已知密码，程序在原文件旁生成新的 `_unlocked` 副本。当前版本保留 PDF 解锁功能，并新增 `.xlsx` / `.xlsm` Excel 文件打开密码解密、工作表保护与工作簿结构保护处理，以及同一密码的文件夹批量处理。

File Unlock Tool is a local Windows utility. It uses passwords already known to the user and creates unlocked copies without overwriting source files. The current development build retains PDF support and adds Excel `.xlsx` / `.xlsm` open-password decryption, worksheet/workbook-structure protection removal, and folder batch processing with one shared password.

**授权范围 / Authorized use only:** 本工具不会猜测、破解或恢复未知密码。请仅处理你拥有或已获授权处理的文件。/ This tool does not guess, crack, or recover unknown passwords. Use it only on files you own or are authorized to process.

---

## 中文使用说明

### 当前支持范围

| 文件类型 | 功能 | 当前状态 |
|---|---|---|
| PDF (`.pdf`) | 使用已知打开密码生成无密码副本 | 保留原有功能 |
| Excel (`.xlsx`) | 文件打开密码解密 | 新增 |
| Excel (`.xlsx`) | 工作表保护密码验证与解除 | 新增 |
| Excel (`.xlsx`) | 工作簿结构/窗口保护密码验证与解除 | 新增 |
| Excel (`.xlsm`) | 上述 OOXML 功能，并保留 ZIP 包中的 VBA 项目文件 | 新增，需用实际宏文件进一步验证 |
| Excel (`.xls`) | 旧版二进制格式 | 暂不支持 |
| Excel (`.xlsb`) | 二进制工作簿 | 暂不支持 |
| Word / PowerPoint | 文件解锁 | 后续版本规划 |

### 重要区别：Excel 的两种“密码”

1. **文件打开密码**：文件本身经过加密，必须输入密码才能打开。程序使用 `msoffcrypto-tool` 对已知密码进行解密。
2. **工作表/工作簿保护密码**：文件可以打开，但编辑单元格或修改工作表结构受到限制。这类保护信息存放在 OOXML XML 部件中，不等同于文件加密。程序先验证输入密码，再移除对应保护标记。

两种保护可能同时存在。程序会先处理文件级加密，再检查并处理解密后的工作表/工作簿保护。当前同一次任务使用同一个密码；如果同一文件的不同保护层使用不同密码，本版本会提示验证失败，不会擅自移除未验证的保护。

### 第一次使用（电脑小白）

1. 打开 GitHub 仓库，选择 **Code → Download ZIP**。
2. 右键 ZIP，选择“全部解压缩”。不要直接在 ZIP 预览窗口运行。
3. 进入解压目录，直接双击根目录中的 **`File Unlock Tool.lnk`（钥匙图标快捷方式）**，不需要手动寻找脚本。快捷方式使用相对路径，整个文件夹移动位置后仍可启动。若快捷方式因系统安全策略无法打开，可使用 `Start_File_Unlock.bat` 作为备用入口。
4. 第一次运行时，程序会复制到 `%LOCALAPPDATA%\Programs\File-Unlock-Tool`，并询问是否在桌面创建 **File Unlock Tool** 钥匙图标快捷方式。输入 `Y` 创建，输入 `N` 跳过。
5. 程序检查 Python 3.11+。如果没有，会询问是否通过 WinGet 安装 Python 3.12。
6. 程序自动安装 `requirements.txt` 中的 Excel 处理依赖。
7. 首次使用 PDF 功能时，如果找不到 qpdf，程序会询问是否通过 WinGet 自动安装。
8. 初始化完成后进入主菜单。

自动安装需要网络连接和 WinGet。WinGet 通常由 Microsoft Store 中的“应用安装程序”提供；安装过程中可能出现 Windows 安装确认窗口。

### 日常使用

双击桌面钥匙图标 **File Unlock Tool**，或者打开 `%LOCALAPPDATA%\Programs\File-Unlock-Tool` 后双击 `Start_File_Unlock.bat`。

主菜单：

```text
1. PDF 解锁（单文件，可连续处理）
2. Excel 解锁（单文件，自动识别保护类型）
3. Excel 批量解锁（同一密码）
0. 退出
```

### Excel 单文件处理

1. 选择 `2`。
2. 粘贴 `.xlsx` 或 `.xlsm` 文件完整路径并回车。
3. 输入已知密码。输入时会显示 `*` 作为遮挡反馈，不会显示实际密码；按退格键可以删除输入。
4. 程序自动识别文件打开加密、工作表保护和工作簿结构保护。
5. 成功后在原文件旁生成 `_unlocked.xlsx` 或 `_unlocked.xlsm`。

### Excel 批量处理

1. 选择 `3`。
2. 粘贴包含 Excel 文件的文件夹路径。
3. 选择是否扫描子文件夹（默认不扫描）。
4. 输入本批文件使用的同一个密码。
5. 程序逐个检测、处理和验证文件；单个文件失败不会中断整批任务。
6. 完成后在所选文件夹生成 `File-Unlock-Tool-处理报告.txt`。

批量模式只扫描 `.xlsx` 和 `.xlsm`，会跳过 Excel 临时文件（`~$`）及文件名已包含 `_unlocked` 的文件。输出文件不会覆盖原文件；若输出名称已存在，会自动增加 `_unlocked_2`、`_unlocked_3` 等后缀。

### 文件保护与兼容性说明

- `.xlsx` / `.xlsm` 的文件级加密由 `msoffcrypto-tool` 处理。其密码校验能力取决于 Office 加密类型；不支持或校验失败时会停止处理。
- 工作表/工作簿保护使用 XML 中存储的密码校验值进行验证。支持常见的 Legacy Password Hash，以及带 salt / spinCount 的 SHA-1、SHA-256、SHA-384、SHA-512 校验形式。
- `.xlsm` 通过 ZIP 部件级修改保护 XML，不使用 openpyxl 重新保存工作簿，目的是避免重写整个 VBA 项目或其他未修改的 ZIP 部件；仍建议在 Excel 中检查重要宏文件。
- 带数字签名的 Office 包会被拒绝修改，因为改变包内 XML 会使签名失效。
- `.xls`、`.xlsb`、IRM / AIP / 企业权限管理、证书加密、数字签名移除等暂不支持。
- 对损坏、格式异常或包含不受支持加密方式的文件，程序会显示失败原因，不会覆盖原件。

### 输出规则

例如：

- 输入：`IMX742_Register.xlsx`
- 输出：`IMX742_Register_unlocked.xlsx`
- 如果目标已存在：`IMX742_Register_unlocked_2.xlsx`

原文件保持不变。输出文件在写入完成后会执行 ZIP 完整性检查，并确认活动的工作表/工作簿保护标记已移除。

### 隐私与安全

- 文件处理在本机进行，不会把文件上传到网络。
- 密码通过隐藏输入读取；不会主动写入日志或处理报告。
- PDF 密码通过 qpdf 的标准输入参数文件机制传递，避免直接写入进程命令行。
- Office 解密库需要在本机进程内短暂使用密码。任何本机工具都无法保证抵御具有本机管理员权限的恶意软件或内存检查。
- 请保留原始文件备份。批量处理前建议先用少量副本测试。

### 依赖与许可

- Windows PowerShell 5.1
- Python 3.11 或更高版本（程序可通过 WinGet 安装 Python 3.12）
- `msoffcrypto-tool==6.1.2`（用于 Office 文件打开密码解密）
- qpdf（PDF 引擎；由用户选择是否通过 WinGet 安装）

本仓库脚本按 MIT License 发布。qpdf、msoffcrypto-tool 是独立第三方项目，分别遵循它们自己的许可协议；它们不会被复制进本仓库。

### 故障排查

| 情况 | 建议 |
|---|---|
| BAT 一闪而过 | 确认已完整解压，并双击 `Start_File_Unlock.bat`；不要从 ZIP 预览中运行。 |
| 找不到 Python | 安装/更新 WinGet，重新运行启动器并选择安装 Python 3.12。 |
| Excel 依赖安装失败 | 检查网络、代理和 pip 访问 PyPI 的情况，再重新运行启动器。 |
| qpdf 未找到 | 选择自动安装；或手动执行 `winget install -e --id QPDF.QPDF`。 |
| 密码不正确 | 检查大小写、空格和密码是否对应当前保护层。不同保护层使用不同密码时，本版本不会尝试猜测。 |
| 工作表保护仍在 | 确认 Excel 文件确实属于 `.xlsx` / `.xlsm`，且保护类型/密码算法在支持范围内。 |
| `.xls` / `.xlsb` 无法处理 | 当前版本尚未支持这两种格式。 |

---

## English

### Overview

File Unlock Tool is a local Windows utility by **star white**. It creates unlocked copies using passwords already known to the user and never intentionally overwrites the source file.

### Current support

- PDF: qpdf-based decryption with a known open password.
- Excel `.xlsx` and `.xlsm`: file-open password decryption.
- Excel `.xlsx` and `.xlsm`: password verification and removal of worksheet protection and workbook structure/window protection.
- Excel folder batch mode: one shared password, per-file status, and a text report.
- `.xls` and `.xlsb` are not supported in this development build.

### Quick Start

1. Download the repository ZIP from **Code → Download ZIP** and extract it completely.
2. Double-click the **`File Unlock Tool.lnk`** key-icon shortcut in the extracted folder. It uses a relative path, so the extracted folder can be moved without editing the shortcut. `Start_File_Unlock.bat` remains available as a fallback.
3. On first launch, the app installs a per-user copy under `%LOCALAPPDATA%\Programs\File-Unlock-Tool` and asks whether to create a desktop key-icon shortcut.
4. The launcher checks Python 3.11+. If missing, it can offer to install Python 3.12 through WinGet.
5. It installs the pinned dependency in `requirements.txt`.
6. qpdf is offered only when you choose the PDF feature and qpdf is missing.
7. Use the menu to process one PDF, one Excel workbook, or a folder of Excel workbooks.

### Excel workflow

For a single workbook, choose option `2`, paste the full `.xlsx` / `.xlsm` path, and enter the known password. The program detects file-level encryption and supported worksheet/workbook protection metadata.

For batch processing, choose option `3`, paste a folder path, choose whether to include subfolders, and enter the shared password. Each file is handled independently; failures do not stop the remaining files. A text report is written to the selected folder.

### Compatibility and limitations

- File-open encryption is handled by `msoffcrypto-tool`. Password verification depends on the Office encryption method supported by that library.
- Worksheet/workbook protection is different from file encryption. The tool validates the stored legacy or supported salted hash before removing protection metadata.
- `.xlsm` packages are edited at the XML-part level instead of being loaded and re-saved as a workbook, helping preserve untouched VBA and other package parts. Always verify important macro-enabled workbooks in Excel.
- Digitally signed OOXML packages are not modified because changing package XML invalidates signatures.
- `.xls`, `.xlsb`, IRM/AIP, certificate-based encryption, and signature removal are not supported in this build.

### Privacy and authorization

Files are processed locally. Passwords are not intentionally written to reports or logs. This application does not crack or recover unknown passwords. Use it only for files you own or are authorized to process, and keep backups of important originals.

### Dependencies and License

- Windows PowerShell 5.1
- Python 3.11+
- `msoffcrypto-tool==6.1.2`
- qpdf for PDF operations

The repository scripts are licensed under MIT. qpdf and msoffcrypto-tool are separate third-party projects with their own licenses.

---

Made by **star white**.
