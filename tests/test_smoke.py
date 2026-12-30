import ast
import unittest
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
class SmokeTests(unittest.TestCase):
    def test_project_files_exist(self):
        for name in ('Start_File_Unlock.bat','Start_PDF_Unlock.bat','file_unlock.ps1','file_unlock.py','pdf_unlock_key.ico','README.md','LICENSE','requirements.txt'):
            self.assertTrue((ROOT / name).is_file(), name)
    def test_python_syntax(self):
        ast.parse((ROOT / 'file_unlock.py').read_text(encoding='utf-8'))
    def test_requirements_pin(self):
        self.assertIn('msoffcrypto-tool==6.1.2', (ROOT / 'requirements.txt').read_text(encoding='utf-8'))
if __name__ == '__main__':
    unittest.main(verbosity=2)
