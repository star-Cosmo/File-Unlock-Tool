import base64
import hashlib
import struct
import tempfile
import unittest
import zipfile
from pathlib import Path
from file_unlock import legacy_hash, salted_hash, unlock_excel, WrongPasswordError, find_excel_files

NS = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main'

def make_book(path: Path, workbook: str, sheet: str, extra: dict | None = None):
    with zipfile.ZipFile(path, 'w', compression=zipfile.ZIP_DEFLATED) as z:
        z.writestr('[Content_Types].xml', '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"/>')
        z.writestr('xl/workbook.xml', workbook)
        z.writestr('xl/worksheets/sheet1.xml', sheet)
        for name, value in (extra or {}).items():
            z.writestr(name, value)

def modern(password, salt, spins=30):
    value = hashlib.sha512(salt + password.encode('utf-16le')).digest()
    for i in range(spins):
        value = hashlib.sha512(value + struct.pack('<I', i)).digest()
    return base64.b64encode(value).decode()

class ExcelTests(unittest.TestCase):
    def test_legacy_hash_reference(self):
        self.assertEqual(legacy_hash('password'), '83AF')

    def test_legacy_hash_uses_first_15_characters(self):
        self.assertEqual(legacy_hash('123456789012345A'), legacy_hash('123456789012345B'))

    def test_workbook_protection_with_password_longer_than_15_characters(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / 'long-password.xlsx'
            first_15 = '123456789012345'
            h = legacy_hash(first_15)
            wb = f'<workbook xmlns="{NS}"><workbookProtection lockStructure="1" workbookPassword="{h}"/><sheets/></workbook>'
            sh = f'<worksheet xmlns="{NS}"><sheetData/></worksheet>'
            make_book(p, wb, sh)
            out, labels = unlock_excel(p, first_15 + '-suffix')
            self.assertIsNotNone(out)
            self.assertIn('工作簿结构/窗口保护', labels)

    def test_salted_hash_sha512(self):
        salt = b'excel-salt'
        expected = modern('Secret123', salt)
        actual = salted_hash('Secret123', 'SHA-512', base64.b64encode(salt).decode(), 30)
        self.assertEqual(base64.b64encode(actual).decode(), expected)

    def test_unprotect_sheet_and_workbook(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / 'protected.xlsx'
            old = legacy_hash('abc')
            wb = f'<workbook xmlns="{NS}"><workbookProtection lockStructure="1" workbookPassword="{old}"/><sheets/></workbook>'
            sh = f'<worksheet xmlns="{NS}"><sheetProtection sheet="1" password="{old}"/><sheetData/></worksheet>'
            make_book(p, wb, sh)
            out, labels = unlock_excel(p, 'abc')
            self.assertTrue(out and out.exists())
            self.assertEqual(len(labels), 2)
            with zipfile.ZipFile(out) as z:
                self.assertNotIn(b'workbookProtection', z.read('xl/workbook.xml'))
                self.assertNotIn(b'sheetProtection', z.read('xl/worksheets/sheet1.xml'))
                self.assertIsNone(z.testzip())

    def test_wrong_password_does_not_write_output(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / 'protected.xlsx'
            h = legacy_hash('abc')
            make_book(p, f'<workbook xmlns="{NS}"><sheets/></workbook>', f'<worksheet xmlns="{NS}"><sheetProtection sheet="1" password="{h}"/><sheetData/></worksheet>')
            with self.assertRaises(WrongPasswordError):
                unlock_excel(p, 'wrong')
            self.assertFalse((Path(d) / 'protected_unlocked.xlsx').exists())

    def test_modern_sheet_hash(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / 'modern.xlsx'
            salt = b'salt-123'
            h = modern('Secret123', salt)
            wb = f'<workbook xmlns="{NS}"><sheets/></workbook>'
            sh = f'<worksheet xmlns="{NS}"><sheetProtection sheet="1" algorithmName="SHA-512" hashValue="{h}" saltValue="{base64.b64encode(salt).decode()}" spinCount="30"/><sheetData/></worksheet>'
            make_book(p, wb, sh)
            out, _ = unlock_excel(p, 'Secret123')
            self.assertIsNotNone(out)

    def test_preserves_vba_part(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / 'macro.xlsm'
            h = legacy_hash('abc')
            make_book(p, f'<workbook xmlns="{NS}"><sheets/></workbook>', f'<worksheet xmlns="{NS}"><sheetProtection sheet="1" password="{h}"/><sheetData/></worksheet>', {'xl/vbaProject.bin': b'vba-bytes'})
            out, _ = unlock_excel(p, 'abc')
            with zipfile.ZipFile(out) as z:
                self.assertEqual(z.read('xl/vbaProject.bin'), b'vba-bytes')

    def test_refuses_signed_packages(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / 'signed.xlsx'
            h = legacy_hash('abc')
            make_book(p, f'<workbook xmlns="{NS}"><sheets/></workbook>', f'<worksheet xmlns="{NS}"><sheetProtection sheet="1" password="{h}"/></worksheet>', {'_xmlsignatures/sig1.xml': '<Signature/>'})
            with self.assertRaisesRegex(Exception, '数字签名'):
                unlock_excel(p, 'abc')

    def test_batch_finder_skips_outputs_and_temp(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            for name in ('a.xlsx', 'b.xlsm', '~$open.xlsx', 'c_unlocked.xlsx', 'old.xls'):
                (root / name).touch()
            nested = root / 'nested'; nested.mkdir(); (nested / 'd.xlsx').touch()
            self.assertEqual([p.name for p in find_excel_files(root)], ['a.xlsx', 'b.xlsm'])
            self.assertEqual([p.relative_to(root).as_posix() for p in find_excel_files(root, True)], ['a.xlsx', 'b.xlsm', 'nested/d.xlsx'])

if __name__ == '__main__':
    unittest.main(verbosity=2)
