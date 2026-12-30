#!/usr/bin/env python3
"""File Unlock Tool - local PDF and Excel file processing. Author: star white."""
from __future__ import annotations
import base64, getpass, hashlib, hmac, io, os, re, struct, subprocess, tempfile, zipfile
from pathlib import Path
import xml.etree.ElementTree as ET

APP = 'File Unlock Tool'
AUTHOR = 'star white'
VERSION = '2.0.0-dev'
EXCEL_EXT = {'.xlsx', '.xlsm'}
OLE = bytes.fromhex('D0CF11E0A1B11AE1')

class UnlockError(Exception):
    pass

class WrongPasswordError(UnlockError):
    pass

def path_from_text(raw: str) -> Path:
    value = os.path.expandvars(os.path.expanduser(raw.strip().strip('"').strip("'")))
    path = Path(value)
    if not path.is_file():
        raise UnlockError(f'找不到文件：{path}')
    return path.resolve()

def output_path(source: Path) -> Path:
    candidate = source.with_name(source.stem + '_unlocked' + source.suffix)
    index = 2
    while candidate.exists():
        candidate = source.with_name(f'{source.stem}_unlocked_{index}{source.suffix}')
        index += 1
    return candidate

def find_qpdf() -> str | None:
    from shutil import which
    found = which('qpdf.exe') or which('qpdf')
    if found:
        return found
    roots = [os.environ.get('ProgramFiles'), os.environ.get('ProgramFiles(x86)')]
    roots = [Path(p) / 'qpdf' / 'bin' / 'qpdf.exe' for p in roots if p]
    local = os.environ.get('LOCALAPPDATA')
    if local:
        roots += [Path(local) / 'Programs' / 'qpdf' / 'bin' / 'qpdf.exe', Path(local) / 'Microsoft' / 'WinGet' / 'Links' / 'qpdf.exe']
    return next((str(p) for p in roots if p.is_file()), None)

def ensure_qpdf() -> str:
    qpdf = find_qpdf()
    if qpdf:
        return qpdf
    if input('尚未检测到 qpdf。是否通过 WinGet 自动安装？(Y/N)：').strip().upper() not in {'Y', 'YES'}:
        raise UnlockError('已跳过 qpdf 安装，当前无法处理 PDF。')
    from shutil import which
    winget = which('winget.exe') or which('winget')
    local = os.environ.get('LOCALAPPDATA')
    if not winget and local:
        candidate = Path(local) / 'Microsoft' / 'WindowsApps' / 'winget.exe'
        if candidate.is_file():
            winget = str(candidate)
    if not winget:
        raise UnlockError('没有找到 WinGet。请通过 Microsoft Store 安装/更新“应用安装程序”。')
    print('正在安装 qpdf，请保持网络连接……')
    result = subprocess.run([winget, 'install', '-e', '--id', 'QPDF.QPDF', '--accept-package-agreements', '--accept-source-agreements'], check=False)
    if result.returncode != 0 or not find_qpdf():
        raise UnlockError('qpdf 安装失败或当前窗口尚未找到 qpdf.exe。请重新启动工具后再试。')
    return find_qpdf() or ''

def unlock_pdf(source: Path, password: str) -> Path:
    if '\n' in password or '\r' in password:
        raise UnlockError('PDF 密码不能包含换行符。')
    qpdf = ensure_qpdf()
    target = output_path(source)
    # qpdf argument file is read from stdin, avoiding a password in the process command line.
    args = '\n'.join([str(source), '--password=' + password, '--decrypt', str(target)]) + '\n'
    result = subprocess.run([qpdf, '@-'], input=args.encode('utf-8'), stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=False)
    if result.returncode not in (0, 3) or not target.is_file() or target.stat().st_size == 0:
        target.unlink(missing_ok=True)
        details = (result.stderr or result.stdout).decode('utf-8', errors='replace').strip()
        raise UnlockError(f'PDF 解锁失败（qpdf {result.returncode}）：{details}')
    return target

def legacy_hash(password: str) -> str:
    # Excel's legacy sheet/workbook protection verifier uses only the first 15 characters.
    password = password[:15]
    value = 0
    for index, char in enumerate(password, 1):
        shifted = ord(char) << index
        value ^= (shifted & 0x7fff) | (shifted >> 15)
    value ^= len(password)
    value ^= 0xCE4B
    return f'{value & 0xffff:04X}'

def salted_hash(password: str, algorithm: str, salt_b64: str, spins: int) -> bytes:
    names = {'SHA-1':'sha1', 'SHA-256':'sha256', 'SHA-384':'sha384', 'SHA-512':'sha512'}
    name = algorithm.upper().replace('_', '-')
    if name not in names:
        raise UnlockError(f'暂不支持 Excel 保护哈希算法：{algorithm}')
    if spins < 0 or spins > 2_000_000:
        raise UnlockError(f'Excel 保护迭代次数异常：{spins}')
    salt = base64.b64decode(salt_b64, validate=True)
    digest = hashlib.new(names[name], salt + password.encode('utf-16le')).digest()
    for i in range(spins):
        digest = hashlib.new(names[name], digest + struct.pack('<I', i)).digest()
    return digest

def verify_password(node: ET.Element, password: str, prefix: str = '') -> bool:
    attrs = node.attrib
    algorithm = attrs.get(prefix + 'AlgorithmName')
    hash_value = attrs.get(prefix + 'HashValue')
    salt = attrs.get(prefix + 'SaltValue')
    spins = attrs.get(prefix + 'SpinCount')
    if any(v is not None for v in (algorithm, hash_value, salt, spins)):
        if not all(v is not None for v in (algorithm, hash_value, salt, spins)):
            raise UnlockError('Excel 文件的高级密码校验信息不完整，已停止处理。')
        expected = base64.b64decode(hash_value, validate=True)
        candidates = [password]
        # MS-XLSX also defines a legacy-verifier pre-processing path for some producers.
        try:
            candidates.append(chr(int(legacy_hash(password), 16)))
        except (ValueError, OverflowError):
            pass
        for candidate in candidates:
            actual = salted_hash(candidate, algorithm, salt, int(spins))
            if hmac.compare_digest(actual, expected):
                return True
        return False
    old = attrs.get(prefix + 'Password' if prefix else 'password')
    return True if not old else hmac.compare_digest(legacy_hash(password), old.upper())

def active(node: ET.Element, names: tuple[str, ...]) -> bool:
    return any((node.attrib.get(name, '').lower() in {'1', 'true', 'on'}) for name in names)

def remove_xml_element(data: bytes, local_name: str) -> bytes:
    tag = re.escape(local_name.encode('ascii'))
    prefix = rb'(?:[A-Za-z_][A-Za-z0-9_.-]*:)?'
    pattern = re.compile(rb'<'+prefix+tag+rb'\b[^>]*/\s*>|<'+prefix+tag+rb'\b[^>]*>.*?</'+prefix+tag+rb'\s*>', re.DOTALL)
    updated, count = pattern.subn(b'', data)
    if not count:
        raise UnlockError(f'无法安全定位 {local_name} XML 节点。')
    return updated

def workbook_password_ok(node: ET.Element, password: str) -> bool:
    checks = []
    if active(node, ('lockStructure', 'lockWindows')):
        checks.append(verify_password(node, password, 'workbook'))
    if active(node, ('lockRevision',)):
        checks.append(verify_password(node, password, 'revisions'))
    return all(checks) if checks else True

def inspect_ooxml(archive: zipfile.ZipFile, password: str) -> tuple[list[str], dict[str, bytes]]:
    names = set(archive.namelist())
    if 'xl/workbook.xml' not in names:
        raise UnlockError('文件不是有效的 XLSX/XLSM 工作簿。')
    if any(n.startswith('_xmlsignatures/') for n in names):
        raise UnlockError('文件包含数字签名。修改内容会使签名失效，因此已停止处理。')
    descriptions: list[str] = []
    modified: dict[str, bytes] = {}
    book_data = archive.read('xl/workbook.xml')
    book = ET.fromstring(book_data)
    protection = next((n for n in book.iter() if n.tag.rsplit('}',1)[-1] == 'workbookProtection'), None)
    if protection is not None and active(protection, ('lockStructure','lockWindows','lockRevision')):
        if not workbook_password_ok(protection, password):
            raise WrongPasswordError('工作簿结构保护密码不正确。')
        modified['xl/workbook.xml'] = remove_xml_element(book_data, 'workbookProtection')
        descriptions.append('工作簿结构/窗口保护')
    sheets = sorted(n for n in names if re.fullmatch(r'xl/(?:worksheets|chartsheets)/[^/]+\.xml', n, re.I))
    for member in sheets:
        data = archive.read(member)
        root = ET.fromstring(data)
        nodes = [n for n in list(root) if n.tag.rsplit('}',1)[-1] == 'sheetProtection' and active(n, ('sheet','objects','scenarios'))]
        if not nodes:
            continue
        for node in nodes:
            if not verify_password(node, password):
                raise WrongPasswordError(f'工作表保护密码不正确：{member}')
        modified[member] = remove_xml_element(data, 'sheetProtection')
        descriptions.append(f'工作表保护（{member}）')
    return descriptions, modified

def remaining_protections(archive: zipfile.ZipFile) -> list[str]:
    """Check active flags without requiring a password, for output validation."""
    remaining = []
    book = ET.fromstring(archive.read('xl/workbook.xml'))
    node = next((n for n in book.iter() if n.tag.rsplit('}',1)[-1] == 'workbookProtection'), None)
    if node is not None and active(node, ('lockStructure','lockWindows','lockRevision')):
        remaining.append('workbookProtection')
    for member in archive.namelist():
        if re.fullmatch(r'xl/(?:worksheets|chartsheets)/[^/]+\.xml', member, re.I):
            root = ET.fromstring(archive.read(member))
            if any(n.tag.rsplit('}',1)[-1] == 'sheetProtection' and active(n, ('sheet','objects','scenarios')) for n in list(root)):
                remaining.append(member)
    return remaining

def decrypt_excel_stream(source: Path, password: str) -> tuple[io.BytesIO | None, bool]:
    with source.open('rb') as f:
        sig = f.read(8)
    if sig != OLE:
        if not zipfile.is_zipfile(source):
            raise UnlockError('文件不是可识别的 XLSX/XLSM 或 Office 加密容器。')
        return None, False
    try:
        import msoffcrypto
    except ImportError as exc:
        raise UnlockError('缺少 msoffcrypto-tool。请重新运行启动器安装依赖。') from exc
    output = io.BytesIO()
    try:
        with source.open('rb') as f:
            office = msoffcrypto.OfficeFile(f)
            office.load_key(password=password, verify_password=True)
            office.decrypt(output, verify_integrity=True)
    except Exception as exc:
        raise WrongPasswordError('Excel 打开密码错误，或当前文件加密类型不受支持。') from exc
    output.seek(0)
    if not zipfile.is_zipfile(output):
        raise UnlockError('解密后未得到有效 XLSX/XLSM 内容。')
    output.seek(0)
    return output, True

def write_archive(source: zipfile.ZipFile, target: Path, modified: dict[str, bytes]) -> None:
    temp = None
    try:
        with tempfile.NamedTemporaryFile(prefix='.file_unlock_', suffix=target.suffix, dir=target.parent, delete=False) as f:
            temp = Path(f.name)
        with zipfile.ZipFile(temp, 'w') as out:
            for info in source.infolist():
                data = modified.get(info.filename, source.read(info.filename))
                out.writestr(info, data)
        with zipfile.ZipFile(temp) as check:
            bad = check.testzip()
            if bad:
                raise UnlockError(f'输出文件完整性检查失败：{bad}')
            if 'xl/workbook.xml' not in check.namelist():
                raise UnlockError('输出文件缺少 Excel 主工作簿。')
        os.replace(temp, target)
        temp = None
    finally:
        if temp:
            temp.unlink(missing_ok=True)

def unlock_excel(source: Path, password: str) -> tuple[Path | None, list[str]]:
    if source.suffix.lower() not in EXCEL_EXT:
        raise UnlockError('当前版本支持 .xlsx 和 .xlsm；.xls / .xlsb 暂不支持。')
    stream, encrypted = decrypt_excel_stream(source, password)
    archive_source = stream if stream is not None else source
    try:
        with zipfile.ZipFile(archive_source) as archive:
            descriptions, modified = inspect_ooxml(archive, password)
            if not encrypted and not modified:
                return None, []
            target = output_path(source)
            write_archive(archive, target, modified)
            with zipfile.ZipFile(target) as check:
                remaining = remaining_protections(check)
                if remaining:
                    target.unlink(missing_ok=True)
                    raise UnlockError('输出文件仍检测到保护标记，已删除不完整输出。')
            if encrypted:
                descriptions.insert(0, '文件打开密码加密')
            return target, descriptions
    finally:
        if stream is not None:
            stream.close()

def password_prompt() -> str:
    prompt = '请输入已知密码（输入时显示 *，密码不会明文显示）：'
    try:
        import msvcrt
    except ImportError:
        # Non-Windows fallback. The packaged application targets Windows.
        value = getpass.getpass('请输入已知密码（输入时不会显示字符）：')
    else:
        print(prompt, end='', flush=True)
        chars: list[str] = []
        while True:
            char = msvcrt.getwch()
            if char in ('\\r', '\\n'):
                print()
                break
            if char == '\\003':
                print()
                raise KeyboardInterrupt
            if char in ('\\x00', '\\xe0'):
                # Consume the scan code for function/navigation keys.
                msvcrt.getwch()
                continue
            if char == '\\b':
                if chars:
                    chars.pop()
                    print('\\b \\b', end='', flush=True)
                continue
            if char.isprintable():
                chars.append(char)
                print('*', end='', flush=True)
    if not value if 'value' in locals() else False:
        raise UnlockError('密码不能为空。')
    if 'value' not in locals():
        value = ''.join(chars)
    if not value:
        raise UnlockError('密码不能为空。')
    return value

def process_excel(path: Path, password: str) -> tuple[str, str]:
    out, features = unlock_excel(path, password)
    if out is None:
        return 'skip', '未检测到支持的保护，无需生成副本。'
    return 'ok', f'已解除：{"、".join(features)}\n输出：{out}'

def single_excel() -> None:
    source = path_from_text(input('请粘贴 Excel 文件完整路径，然后按回车：'))
    password = password_prompt()
    status, message = process_excel(source, password)
    print(('[完成] ' if status == 'ok' else '[跳过] ') + message)

def find_excel_files(folder: Path, recursive: bool = False) -> list[Path]:
    items = folder.rglob('*') if recursive else folder.iterdir()
    return sorted(p for p in items if p.is_file() and p.suffix.lower() in EXCEL_EXT and not p.name.startswith('~$') and '_unlocked' not in p.stem.lower())

def batch_excel() -> None:
    raw = input('请粘贴 Excel 文件夹路径，然后按回车：').strip().strip('"').strip("'")
    folder = Path(os.path.expandvars(os.path.expanduser(raw))).resolve()
    if not folder.is_dir():
        raise UnlockError(f'找不到文件夹：{folder}')
    recursive = input('是否扫描子文件夹？(Y/N，默认 N)：').strip().upper() in {'Y','YES'}
    files = find_excel_files(folder, recursive)
    if not files:
        print('没有找到 .xlsx 或 .xlsm 文件。')
        return
    print(f'扫描到 {len(files)} 个文件，本批使用同一个密码。')
    password = password_prompt()
    ok = skip = fail = 0
    report = [APP + ' 批量处理报告', '目录：' + str(folder), '']
    for i, source in enumerate(files, 1):
        print(f'\n[{i}/{len(files)}] {source.name}')
        try:
            status, message = process_excel(source, password)
            print(message)
            if status == 'ok':
                ok += 1; report.append(f'[成功] {source} -> {message.split("输出：",1)[-1]}')
            else:
                skip += 1; report.append(f'[跳过] {source}：无支持的保护')
        except Exception as exc:
            fail += 1; print('[失败] ' + str(exc)); report.append(f'[失败] {source}：{exc}')
    report += ['', f'汇总：成功 {ok}，跳过 {skip}，失败 {fail}']
    path = folder / 'File-Unlock-Tool-处理报告.txt'
    i = 2
    while path.exists():
        path = folder / f'File-Unlock-Tool-处理报告_{i}.txt'; i += 1
    path.write_text('\n'.join(report), encoding='utf-8-sig')
    print(f'\n处理完成：成功 {ok}，跳过 {skip}，失败 {fail}\n报告：{path}')

def pdf_flow() -> None:
    while True:
        raw = input('请粘贴 PDF 文件完整路径（输入 Q 返回）：')
        if raw.strip().upper() == 'Q':
            return
        source = path_from_text(raw)
        if source.suffix.lower() != '.pdf':
            raise UnlockError('请选择 PDF 文件。')
        target = unlock_pdf(source, password_prompt())
        print(f'[完成] {target}\n原始文件未修改。')
        if input('是否继续处理 PDF？(Y/N)：').strip().upper() not in {'Y','YES'}:
            return

def main() -> int:
    print('=' * 58 + f'\n文件解锁工具 {APP}\n作者：{AUTHOR}  版本：{VERSION}\n仅处理你拥有或已获授权且已知密码的文件。')
    while True:
        print('\n1. PDF 解锁\n2. Excel 解锁（自动识别保护）\n3. Excel 批量解锁（同一密码）\n0. 退出')
        choice = input('请选择：').strip()
        try:
            if choice == '1': pdf_flow()
            elif choice == '2': single_excel()
            elif choice == '3': batch_excel()
            elif choice == '0': print('感谢使用！'); return 0
            else: print('无效选项。')
        except (UnlockError, OSError, zipfile.BadZipFile, ET.ParseError) as exc:
            print('[错误] ' + str(exc))
        except KeyboardInterrupt:
            print('\n当前操作已取消。')

if __name__ == '__main__':
    try:
        raise SystemExit(main())
    except KeyboardInterrupt:
        raise SystemExit(130)
