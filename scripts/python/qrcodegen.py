#!/usr/bin/env python3
"""
QrCodeGen - QR Code Generator

.SYNOPSIS
    Generates general (URL/text) and WiFi join-network QR codes with colour
    customisation.

.DESCRIPTION
    Generates and downloads QR codes using the api.qrserver.com API. This is a
    TUI menu-driven program - run it and select options from within the program.
    No command-line flags are required for normal use.

    Supports:
    - General QR: URL or plain text, custom foreground/background colours,
      error resistance (L/M/Q/H)
    - WiFi QR: Creates scannable codes that join phones to WiFi networks
      (WPA/WPA2/WEP/open networks)

    For scripting and automation, use the 'general' or 'wifi' subcommands to
    bypass the interactive menu.

.NOTES
    Author: Oscar Edwards

    Requirements:
    - Python 3.7+ (no external dependencies)
    - Internet connection for QR generation
    - Uses api.qrserver.com (free, no API key required)
"""

import argparse
import getpass
import re
import sys
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Optional

__version__ = "1.0.0"
__author__ = "Oscar Edwards"

API_BASE = "https://api.qrserver.com/v1/create-qr-code/"


class Colours:
    """
    ANSI colour codes for terminal output.

    Provides coloured output for the TUI menu and status messages.
    Automatically detects whether the terminal supports colours.
    """

    RED = "\033[0;31m"
    GREEN = "\033[0;32m"
    YELLOW = "\033[1;33m"
    CYAN = "\033[0;36m"
    GRAY = "\033[0;90m"
    RESET = "\033[0m"

    @classmethod
    def is_supported(cls) -> bool:
        """Check if terminal supports colours."""
        return sys.stdout.isatty()

    @classmethod
    def print(cls, colour: str, message: str) -> None:
        """Print coloured message to stdout."""
        if cls.is_supported():
            print(f"{colour}{message}{cls.RESET}")
        else:
            print(message)


def normalise_hex_colour(colour: str) -> Optional[str]:
    """
    Validate and normalise hex colour input.

    Takes a colour string (with or without #, 3 or 6 digits) and returns
    a normalised 6-digit hex colour (lowercase). Returns None if invalid.

    Args:
        colour: Colour string to normalise

    Returns:
        Normalised 6-digit hex colour, or None if invalid
    """
    colour = colour.strip().lstrip("#")

    # Match 6-digit hex (with optional alpha channel)
    match = re.match(r"^([0-9a-fA-F]{6})([0-9a-fA-F]{2})?$", colour)
    if match:
        return match.group(1).lower()

    # Match 3-digit hex shorthand (e.g. fff becomes ffffff)
    match = re.match(r"^([0-9a-fA-F]{3})$", colour)
    if match:
        h = match.group(1)
        return f"{h[0]}{h[0]}{h[1]}{h[1]}{h[2]}{h[2]}".lower()

    return None


def safe_filename(text: str, max_length: int = 50) -> str:
    """
    Create a safe filename from arbitrary text.

    Replaces characters that are not allowed in filenames with underscores
    and truncates to the specified maximum length.

    Args:
        text: Text to convert
        max_length: Maximum filename length

    Returns:
        Safe filename string
    """
    safe = re.sub(r"[^\w\-.]", "_", text)
    if len(safe) > max_length:
        safe = safe[:max_length]
    return safe if safe else "qrcode"


def unique_filepath(filepath: Path) -> Path:
    """
    Generate unique filepath by appending counter if file exists.

    If the file already exists, appends a counter (e.g. file_1.png, file_2.png)
    to avoid overwriting existing files.

    Args:
        filepath: Desired file path

    Returns:
        Unique file path that does not exist
    """
    if not filepath.exists():
        return filepath

    counter = 1
    stem = filepath.stem
    suffix = filepath.suffix
    parent = filepath.parent

    while True:
        new_path = parent / f"{stem}_{counter}{suffix}"
        if not new_path.exists():
            return new_path
        counter += 1


def call_qr_api(
    data: str,
    fg_colour: str = "000000",
    bg_colour: str = "ffffff",
    ecc: str = "M",
    size: int = 300,
) -> Optional[bytes]:
    """
    Call QR code generation API.

    Sends a request to api.qrserver.com with the specified parameters
    and returns the PNG image data as bytes.

    Args:
        data: Data to encode in QR code
        fg_colour: Foreground colour (hex)
        bg_colour: Background colour (hex)
        ecc: Error correction level (L/M/Q/H)
        size: QR code size in pixels

    Returns:
        PNG image data as bytes, or None on error
    """
    encoded_data = urllib.parse.quote(data, safe="")
    url = (
        f"{API_BASE}?data={encoded_data}&size={size}x{size}"
        f"&color={fg_colour}&bgcolor={bg_colour}&ecc={ecc}&format=png"
    )

    request = urllib.request.Request(
        url, headers={"User-Agent": f"QrCodeGen/{__version__} Python"}
    )

    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            return response.read()
    except urllib.error.URLError as e:
        Colours.print(Colours.RED, f"API error: {e}")
        return None
    except TimeoutError:
        Colours.print(Colours.RED, "API request timed out")
        return None


def generate_general_qr(
    text: str,
    fg_colour: str = "000000",
    bg_colour: str = "ffffff",
    ecc: str = "M",
    size: int = 300,
    output: Optional[str] = None,
) -> Optional[Path]:
    """
    Generate a general-purpose QR code (URL/text).

    Creates a QR code from the specified text or URL with customisable
    colours and error correction level. Saves the result as a PNG file.

    Args:
        text: Text or URL to encode
        fg_colour: Foreground colour (hex)
        bg_colour: Background colour (hex)
        ecc: Error correction level
        size: QR code size in pixels
        output: Output path (optional)

    Returns:
        Path to saved file, or None on error
    """
    # Normalise colours, falling back to defaults if invalid
    fg = normalise_hex_colour(fg_colour) or "000000"
    bg = normalise_hex_colour(bg_colour) or "ffffff"

    png_data = call_qr_api(text, fg, bg, ecc, size)
    if not png_data:
        return None

    # Determine output path
    if output:
        output_path = Path(output)
        if output_path.is_dir():
            filename = f"qr_{safe_filename(text)}.png"
            output_path = unique_filepath(output_path / filename)
        else:
            output_path.parent.mkdir(parents=True, exist_ok=True)
    else:
        filename = f"qr_{safe_filename(text)}.png"
        output_path = unique_filepath(Path.cwd() / filename)

    output_path.write_bytes(png_data)
    return output_path


def generate_wifi_qr(
    ssid: str,
    password: str = "",
    encryption: str = "WPA",
    hidden: bool = False,
    fg_colour: str = "000000",
    bg_colour: str = "ffffff",
    size: int = 300,
    output: Optional[str] = None,
) -> Optional[Path]:
    """
    Generate a WiFi QR code for network joining.

    Creates a QR code that, when scanned by a phone, automatically connects
    to the specified WiFi network. Supports WPA/WPA2, WEP, and open networks.

    Args:
        ssid: Network name
        password: Network password
        encryption: Encryption type (WPA/WEP/nopass)
        hidden: Whether network is hidden
        fg_colour: Foreground colour (hex)
        bg_colour: Background colour (hex)
        size: QR code size in pixels
        output: Output path (optional)

    Returns:
        Path to saved file, or None on error
    """
    # Normalise colours
    fg = normalise_hex_colour(fg_colour) or "000000"
    bg = normalise_hex_colour(bg_colour) or "ffffff"

    # Escape special characters for WiFi QR format
    # The WiFi QR format uses semicolons and colons as delimiters
    def escape_wifi_field(s: str) -> str:
        return s.replace("\\", "\\\\").replace(";", "\\;").replace(":", "\\:").replace('"', '\\"')

    ssid_esc = escape_wifi_field(ssid)
    pwd_esc = escape_wifi_field(password)

    hidden_str = "H:true;" if hidden else ""
    wifi_data = f"WIFI:T:{encryption};S:{ssid_esc};P:{pwd_esc};{hidden_str};;"

    png_data = call_qr_api(wifi_data, fg, bg, "M", size)
    if not png_data:
        return None

    # Determine output path
    if output:
        output_path = Path(output)
        if output_path.is_dir():
            filename = f"qr_wifi_{safe_filename(ssid)}.png"
            output_path = unique_filepath(output_path / filename)
        else:
            output_path.parent.mkdir(parents=True, exist_ok=True)
    else:
        filename = f"qr_wifi_{safe_filename(ssid)}.png"
        output_path = unique_filepath(Path.cwd() / filename)

    output_path.write_bytes(png_data)
    return output_path


def interactive_general_qr() -> None:
    """
    Interactive TUI for general QR code generation.

    Prompts user for input and generates a QR code, then returns to menu.
    """
    print()
    Colours.print(Colours.CYAN, "--- General QR Code Generator ---")
    Colours.print(Colours.GRAY, "Enter URL or text. Blank to go back.")

    try:
        text = input("Text/URL: ").strip()
    except (EOFError, KeyboardInterrupt):
        print()
        return

    if not text:
        return

    fg_colour = input("Foreground colour (hex) [default: 000000]: ").strip() or "000000"
    bg_colour = input("Background colour (hex) [default: ffffff]: ").strip() or "ffffff"

    ecc_input = input("Error resistance (L/M/Q/H) [default: M]: ").strip().upper()
    ecc = ecc_input[0] if ecc_input and ecc_input[0] in "LMQH" else "M"

    print()
    Colours.print(Colours.GRAY, "Generating...")

    path = generate_general_qr(text, fg_colour, bg_colour, ecc)
    if path:
        Colours.print(Colours.GREEN, f"Saved: {path}")

    print()
    input("Press Enter to return to menu")


def interactive_wifi_qr() -> None:
    """
    Interactive TUI for WiFi QR code generation.

    Prompts user for network details and generates a WiFi QR code.
    """
    print()
    Colours.print(Colours.CYAN, "--- WiFi QR Code Generator ---")
    Colours.print(Colours.GRAY, "Creates a QR code that phones can scan to connect to your WiFi.")

    try:
        enc_input = input("Encryption (WPA/WEP/nopass) [default: WPA]: ").strip().lower()
    except (EOFError, KeyboardInterrupt):
        print()
        return

    if enc_input.startswith("wep"):
        encryption = "WEP"
    elif enc_input in ("nopass", "open", "none"):
        encryption = "nopass"
    else:
        encryption = "WPA"

    ssid = input("SSID (network name): ").strip()
    if not ssid:
        Colours.print(Colours.YELLOW, "SSID required.")
        return

    password = ""
    if encryption != "nopass":
        # getpass hides the password input
        password = getpass.getpass("Password: ")

    hidden_input = input("Hidden network? (y/n) [default: n]: ").strip().lower()
    hidden = hidden_input.startswith("y")

    fg_colour = input("Foreground colour (hex) [default: 000000]: ").strip() or "000000"
    bg_colour = input("Background colour (hex) [default: ffffff]: ").strip() or "ffffff"

    print()
    Colours.print(Colours.GRAY, "Generating WiFi QR code...")

    path = generate_wifi_qr(ssid, password, encryption, hidden, fg_colour, bg_colour)
    if path:
        Colours.print(Colours.GREEN, f"Saved: {path}")
        Colours.print(Colours.CYAN, "Scan with your phone's camera to join the network.")

    print()
    input("Press Enter to return to menu")


def interactive_menu() -> None:
    """
    Main TUI menu loop.

    Displays the main menu and handles user selection. After each action
    completes (except Exit), returns to this menu.
    """
    print()
    Colours.print(Colours.CYAN, f"=== QrCodeGen v{__version__} ===")
    print()

    while True:
        print("  [1] General QR Code (URL/text, colours, error resistance)")
        print("  [2] WiFi QR Code (scan to join network)")
        print("  [0] Exit")
        print()

        try:
            choice = input("Select option (0-2): ").strip()
        except (EOFError, KeyboardInterrupt):
            print()
            Colours.print(Colours.CYAN, "Goodbye.")
            break

        if choice == "0":
            Colours.print(Colours.CYAN, "Goodbye.")
            break
        elif choice == "1":
            interactive_general_qr()
        elif choice == "2":
            interactive_wifi_qr()
        else:
            Colours.print(Colours.YELLOW, "Invalid choice.")


def main() -> int:
    """
    Main entry point.

    Handles command-line arguments and routes to appropriate mode.
    """
    parser = argparse.ArgumentParser(
        description="QR Code Generator - Generate general and WiFi QR codes",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog=f"""
Author: {__author__}

Examples:
  %(prog)s                               Interactive TUI mode
  %(prog)s general "https://github.com"  Generate URL QR code
  %(prog)s wifi "MyNetwork" "secret123"  Generate WiFi QR code
  %(prog)s wifi "OpenNet" "" --type nopass  Open network
""",
    )

    parser.add_argument(
        "-v", "--version", action="version", version=f"QrCodeGen {__version__}"
    )

    subparsers = parser.add_subparsers(dest="command", help="Commands")

    # General QR command
    general_parser = subparsers.add_parser("general", help="Generate general QR code")
    general_parser.add_argument("text", help="Text or URL to encode")
    general_parser.add_argument(
        "-f", "--foreground", default="000000", help="Foreground colour (hex)"
    )
    general_parser.add_argument(
        "-b", "--background", default="ffffff", help="Background colour (hex)"
    )
    general_parser.add_argument(
        "-e",
        "--ecc",
        choices=["L", "M", "Q", "H"],
        default="M",
        help="Error correction level",
    )
    general_parser.add_argument(
        "-s", "--size", type=int, default=300, help="Size in pixels (100-1000)"
    )
    general_parser.add_argument("-o", "--output", help="Output file path")

    # WiFi QR command
    wifi_parser = subparsers.add_parser("wifi", help="Generate WiFi QR code")
    wifi_parser.add_argument("ssid", help="Network name (SSID)")
    wifi_parser.add_argument("password", nargs="?", default="", help="Network password")
    wifi_parser.add_argument(
        "-t",
        "--type",
        dest="encryption",
        choices=["WPA", "WEP", "nopass"],
        default="WPA",
        help="Encryption type",
    )
    wifi_parser.add_argument(
        "-H", "--hidden", action="store_true", help="Hidden network"
    )
    wifi_parser.add_argument(
        "-f", "--foreground", default="000000", help="Foreground colour (hex)"
    )
    wifi_parser.add_argument(
        "-b", "--background", default="ffffff", help="Background colour (hex)"
    )
    wifi_parser.add_argument(
        "-s", "--size", type=int, default=300, help="Size in pixels (100-1000)"
    )
    wifi_parser.add_argument("-o", "--output", help="Output file path")

    args = parser.parse_args()

    if args.command is None:
        # Interactive TUI mode (default)
        try:
            interactive_menu()
        except KeyboardInterrupt:
            print()
            Colours.print(Colours.CYAN, "Goodbye.")
        return 0

    if args.command == "general":
        # Non-interactive general QR mode
        path = generate_general_qr(
            args.text,
            args.foreground,
            args.background,
            args.ecc,
            args.size,
            args.output,
        )
        if path:
            print(f"QR code saved: {path}")
            return 0
        return 1

    if args.command == "wifi":
        # Non-interactive WiFi QR mode
        path = generate_wifi_qr(
            args.ssid,
            args.password,
            args.encryption,
            args.hidden,
            args.foreground,
            args.background,
            args.size,
            args.output,
        )
        if path:
            print(f"WiFi QR code saved: {path}")
            print("Scan with your phone's camera to join the network.")
            return 0
        return 1

    return 0


if __name__ == "__main__":
    sys.exit(main())
