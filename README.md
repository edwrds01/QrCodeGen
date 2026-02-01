# QrCodeGen

A cross-platform QR code generator supporting general (URL/text) and WiFi join-network QR codes with colour customisation.

Available in **PowerShell**, **Bash**, and **Python** - choose the version that fits your workflow.

## Features

- **General QR Codes**: Encode URLs, text, or any data
- **WiFi QR Codes**: Generate scannable codes that let phones join your network instantly
- **Colour Customisation**: Custom foreground and background colours (hex)
- **Error Correction**: Configurable error resistance levels (L/M/Q/H)
- **Interactive TUI**: Menu-driven interface, no flags required for normal use
- **CLI Mode**: Scriptable with command-line arguments for automation
- **Cross-Platform**: Works on Windows, macOS, and Linux
- **No API Key Required**: Uses the free api.qrserver.com service

## Quick Start

### PowerShell (Windows/macOS/Linux)

```powershell
# Interactive TUI mode (recommended)
.\scripts\powershell\QrCodeGen.ps1

# CLI mode - General QR
.\scripts\powershell\QrCodeGen.ps1 -Mode general -Text "https://github.com"

# CLI mode - WiFi QR
.\scripts\powershell\QrCodeGen.ps1 -Mode wifi -SSID "MyNetwork" -Password "secret123"
```

### Bash (macOS/Linux)

```bash
# Interactive TUI mode (recommended)
./scripts/bash/qrcodegen.sh

# CLI mode - General QR
./scripts/bash/qrcodegen.sh general "https://github.com"

# CLI mode - WiFi QR
./scripts/bash/qrcodegen.sh wifi "MyNetwork" "secret123"
```

### Python (Any Platform)

```bash
# Interactive TUI mode (recommended)
python scripts/python/qrcodegen.py

# CLI mode - General QR
python scripts/python/qrcodegen.py general "https://github.com"

# CLI mode - WiFi QR
python scripts/python/qrcodegen.py wifi "MyNetwork" "secret123"
```

## Installation

### Option 1: Clone the Repository

```bash
git clone https://github.com/edwrds01/QrCodeGen.git
cd QrCodeGen
```

### Option 2: Download Individual Scripts

Download just the script for your preferred language from the `scripts/` directory.

## Requirements

| Version | Requirements |
|---------|--------------|
| PowerShell | PowerShell 5.1+ or PowerShell Core 7+ |
| Bash | Bash 4.0+, curl |
| Python | Python 3.7+ (no external dependencies) |

All versions require an internet connection to generate QR codes.

## Usage Examples

### General QR Code with Custom Colours

```bash
# Blue QR code on white background
./scripts/bash/qrcodegen.sh general "https://example.com" -f 0000ff -b ffffff

# PowerShell equivalent
.\scripts\powershell\QrCodeGen.ps1 -Mode general -Text "https://example.com" -ForegroundColor "0000ff"

# Python equivalent
python scripts/python/qrcodegen.py general "https://example.com" -f 0000ff
```

### WiFi QR Code (WPA2 Network)

```bash
# Bash
./scripts/bash/qrcodegen.sh wifi "HomeNetwork" "MyPassword123" -t WPA

# PowerShell
.\scripts\powershell\QrCodeGen.ps1 -Mode wifi -SSID "HomeNetwork" -Password "MyPassword123" -Encryption WPA

# Python
python scripts/python/qrcodegen.py wifi "HomeNetwork" "MyPassword123" --type WPA
```

### WiFi QR Code (Open Network)

```bash
# Bash
./scripts/bash/qrcodegen.sh wifi "GuestNetwork" "" -t nopass

# PowerShell
.\scripts\powershell\QrCodeGen.ps1 -Mode wifi -SSID "GuestNetwork" -Encryption nopass

# Python
python scripts/python/qrcodegen.py wifi "GuestNetwork" "" --type nopass
```

### Hidden Network

```bash
# Bash
./scripts/bash/qrcodegen.sh wifi "SecretNetwork" "password" -t WPA -H

# PowerShell
.\scripts\powershell\QrCodeGen.ps1 -Mode wifi -SSID "SecretNetwork" -Password "password" -Hidden

# Python
python scripts/python/qrcodegen.py wifi "SecretNetwork" "password" --type WPA --hidden
```

## Command Reference

### General Mode Options

| Option | Bash | PowerShell | Python | Description |
|--------|------|------------|--------|-------------|
| Text | `general "text"` | `-Text "text"` | `general "text"` | Text/URL to encode |
| Foreground | `-f`, `--foreground` | `-ForegroundColor` | `-f`, `--foreground` | Hex colour (default: 000000) |
| Background | `-b`, `--background` | `-BackgroundColor` | `-b`, `--background` | Hex colour (default: ffffff) |
| Error Correction | `-e`, `--ecc` | `-ErrorCorrection` | `-e`, `--ecc` | L/M/Q/H (default: M) |
| Output | `-o`, `--output` | `-OutputPath` | `-o`, `--output` | Output file path |
| Size | N/A | `-Size` | `-s`, `--size` | Size in pixels (default: 300) |

### WiFi Mode Options

| Option | Bash | PowerShell | Python | Description |
|--------|------|------------|--------|-------------|
| SSID | `wifi "ssid"` | `-SSID "ssid"` | `wifi "ssid"` | Network name |
| Password | `wifi "ssid" "pass"` | `-Password "pass"` | `wifi "ssid" "pass"` | Network password |
| Encryption | `-t`, `--type` | `-Encryption` | `-t`, `--type` | WPA/WEP/nopass |
| Hidden | `-H`, `--hidden` | `-Hidden` | `-H`, `--hidden` | Mark as hidden network |

## Error Correction Levels

| Level | Recovery Capacity | Best For |
|-------|-------------------|----------|
| L (Low) | ~7% | Clean environments, larger data |
| M (Medium) | ~15% | General use (default) |
| Q (Quality) | ~25% | Some damage expected |
| H (High) | ~30% | Harsh environments, logos overlay |

## Project Structure

```
QrCodeGen/
├── scripts/
│   ├── powershell/
│   │   └── QrCodeGen.ps1
│   ├── bash/
│   │   └── qrcodegen.sh
│   └── python/
│       └── qrcodegen.py
├── .github/
│   ├── workflows/
│   │   └── ci.yml
│   └── ISSUE_TEMPLATE/
│       ├── bug_report.md
│       └── feature_request.md
├── LICENSE
├── README.md
└── CONTRIBUTING.md
```

## API Information

This tool uses the free [goQR.me API](https://goqr.me/api/) (api.qrserver.com):

- No API key required
- No rate limits for reasonable use
- Supports PNG output up to 1000x1000 pixels

## Contributing

Contributions are welcome. Please see [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

## Author

Oscar Edwards

## Licence

This project is licensed under the MIT Licence - see the [LICENSE](LICENSE) file for details.

## Acknowledgements

- QR code generation powered by [goQR.me API](https://goqr.me/api/)
- WiFi QR code format based on the [ZXing](https://github.com/zxing/zxing) specification
