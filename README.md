# PDF Unlock Tool

**Author:** star white  
**Version:** v1.0.0  
**Platform:** Windows 10 / Windows 11

A small Windows utility built with Batch and PowerShell, powered by [qpdf](https://github.com/qpdf/qpdf). Enter a PDF path and its known open password to create an unencrypted copy next to the original file.

> Use this tool only for PDF files you own or are authorized to process. It does not guess, crack, or recover unknown passwords.

## Features

- Detects an existing qpdf installation.
- Offers to install qpdf through WinGet when it is missing.
- Accepts paths with spaces, Chinese characters, and surrounding quotes.
- Hides password input.
- Passes qpdf arguments through standard input using qpdf's `@-` response-argument feature.
- Creates `<filename>_unlocked.pdf` beside the original.
- Avoids overwriting existing files by adding numbered suffixes.
- Keeps the original PDF unchanged.
- Keeps the console open and displays errors.

## Files

```text
PDF-Unlock-Tool/
├── Start_PDF_Unlock.bat
├── unlock_pdf.ps1
├── README.md
├── LICENSE
└── .gitignore
```

## Usage

1. Download the repository as a ZIP and extract all files to a folder.
2. Double-click `Start_PDF_Unlock.bat`.
3. If qpdf is missing, enter `Y` to install it through WinGet. Enter `N` to quit.
4. Paste the full PDF path and press Enter. Paths copied with surrounding quotes are supported.
5. Enter the PDF open password. The characters are hidden while typing.
6. The unlocked copy will be saved in the same folder as the source PDF.

## Requirements

- Windows 10 or Windows 11.
- Windows PowerShell 5.1 (included with supported Windows versions).
- qpdf. The tool can offer to install it through WinGet.
- Internet access is required for automatic installation.

Manual installation:

```powershell
winget install -e --id QPDF.QPDF
```

If WinGet is unavailable, install qpdf from the [official releases page](https://github.com/qpdf/qpdf/releases/latest).

## Privacy and security

- PDF files and passwords are processed locally. This tool does not upload them.
- Password input is hidden and passed to qpdf through standard input, not placed directly in the process command line.
- Local administrators, malware, or debugging tools may still inspect processes on your computer. Do not enter sensitive passwords on an untrusted device.
- The original PDF is never intentionally overwritten.
- Some damaged, unusual, or unsupported PDFs may fail to process.

## Third-party dependency

This project does not bundle qpdf. qpdf is a separate open-source project distributed under its own license. See the [qpdf project](https://github.com/qpdf/qpdf) and [command-line documentation](https://qpdf.readthedocs.io/en/stable/cli.html).

## License

The scripts in this repository are released under the MIT License. See [LICENSE](LICENSE). qpdf is not part of this project's code and remains subject to its own copyright and license.

---

Made by **star white**.
