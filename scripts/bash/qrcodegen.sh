#!/usr/bin/env bash
# ==============================================================================
# .SYNOPSIS
#   QR Code Generator - General (URL/text) and WiFi join-network QR codes with
#   colour customisation.
#
# .DESCRIPTION
#   Generates and downloads QR codes using the api.qrserver.com API. This is a
#   TUI menu-driven program - run it and select options from within the program.
#   No command-line flags are required for normal use.
#
#   Supports:
#   - General QR: URL or plain text, custom foreground/background colours,
#     error resistance (L/M/Q/H)
#   - WiFi QR: Creates scannable codes that join phones to WiFi networks
#     (WPA/WPA2/WEP/open networks)
#
#   For scripting and automation, use the 'general' or 'wifi' subcommands to
#   bypass the interactive menu.
#
# .NOTES
#   Author: Oscar Edwards
#
#   Requirements:
#   - Bash 4.0+
#   - curl
#   - Internet connection for QR generation
#   - Uses api.qrserver.com (free, no API key required)
# ==============================================================================

set -euo pipefail

readonly VERSION="1.0.0"
readonly API_BASE="https://api.qrserver.com/v1/create-qr-code/"
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Terminal colour codes for output formatting
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly CYAN='\033[0;36m'
readonly GRAY='\033[0;90m'
readonly NC='\033[0m' # No Colour

# Default values for QR code generation
DEFAULT_FG_COLOUR="000000"
DEFAULT_BG_COLOUR="ffffff"
DEFAULT_ECC="M"
DEFAULT_SIZE=300

#######################################
# Print coloured message to stdout
# Arguments:
#   $1 - Colour code
#   $2 - Message
#######################################
print_colour() {
    local colour="$1"
    local message="$2"
    echo -e "${colour}${message}${NC}"
}

#######################################
# Validate and normalise hex colour
# Takes a colour string (with or without #, 3 or 6 digits) and outputs
# a normalised 6-digit hex colour. Returns non-zero if invalid.
# Arguments:
#   $1 - Colour input
# Outputs:
#   Normalised 6-digit hex colour (lowercase)
#######################################
normalise_hex_colour() {
    local input="${1:-}"
    input="${input#\#}"  # Remove leading # if present

    # Match 6-digit hex (with optional alpha channel)
    if [[ "$input" =~ ^([0-9a-fA-F]{6})([0-9a-fA-F]{2})?$ ]]; then
        echo "${BASH_REMATCH[1],,}"  # Convert to lowercase
        return 0
    fi

    # Match 3-digit hex shorthand (e.g. fff becomes ffffff)
    if [[ "$input" =~ ^([0-9a-fA-F]{3})$ ]]; then
        local h="${BASH_REMATCH[1]}"
        echo "${h:0:1}${h:0:1}${h:1:1}${h:1:1}${h:2:1}${h:2:1}" | tr '[:upper:]' '[:lower:]'
        return 0
    fi

    echo ""
    return 1
}

#######################################
# URL encode a string
# Converts special characters to percent-encoded equivalents for use in URLs.
# Arguments:
#   $1 - String to encode
# Outputs:
#   URL-encoded string
#######################################
url_encode() {
    local string="$1"
    local encoded=""
    local i char

    for ((i = 0; i < ${#string}; i++)); do
        char="${string:$i:1}"
        case "$char" in
            [a-zA-Z0-9.~_-])
                encoded+="$char"
                ;;
            *)
                encoded+=$(printf '%%%02X' "'$char")
                ;;
        esac
    done
    echo "$encoded"
}

#######################################
# Create safe filename from text
# Replaces characters that are not allowed in filenames with underscores.
# Arguments:
#   $1 - Text to convert
#   $2 - Max length (default: 50)
# Outputs:
#   Safe filename string
#######################################
safe_filename() {
    local text="$1"
    local max_length="${2:-50}"

    # Replace non-alphanumeric chars (except . _ -) with underscore
    local safe
    safe=$(echo "$text" | tr -cs '[:alnum:]._-' '_')

    # Truncate if needed
    if [[ ${#safe} -gt $max_length ]]; then
        safe="${safe:0:$max_length}"
    fi

    # Default if empty
    if [[ -z "$safe" ]]; then
        safe="qrcode"
    fi

    echo "$safe"
}

#######################################
# Generate unique filename to avoid overwriting existing files
# If the file already exists, appends a counter (e.g. file_1.png, file_2.png).
# Arguments:
#   $1 - Base filename
#   $2 - Directory (optional, defaults to script directory)
# Outputs:
#   Full path to unique filename
#######################################
unique_filename() {
    local filename="$1"
    local dir="${2:-$SCRIPT_DIR}"
    local path="${dir}/${filename}"
    local counter=1
    local base ext

    while [[ -e "$path" ]]; do
        base="${filename%.*}"
        ext="${filename##*.}"
        path="${dir}/${base}_${counter}.${ext}"
        ((counter++))
    done

    echo "$path"
}

#######################################
# Call QR code API and save to temp file
# Sends a request to api.qrserver.com and saves the PNG response.
# Arguments:
#   $1 - Data to encode
#   $2 - Foreground colour (hex)
#   $3 - Background colour (hex)
#   $4 - Error correction level
#   $5 - Size in pixels
# Outputs:
#   Path to temporary file containing PNG data
# Returns:
#   0 on success, 1 on failure
#######################################
call_qr_api() {
    local data="$1"
    local fg_colour="${2:-$DEFAULT_FG_COLOUR}"
    local bg_colour="${3:-$DEFAULT_BG_COLOUR}"
    local ecc="${4:-$DEFAULT_ECC}"
    local size="${5:-$DEFAULT_SIZE}"

    local encoded_data
    encoded_data=$(url_encode "$data")

    local url="${API_BASE}?data=${encoded_data}&size=${size}x${size}&color=${fg_colour}&bgcolor=${bg_colour}&ecc=${ecc}&format=png"

    # Create temp file for the response
    local temp_file
    temp_file=$(mktemp)

    local http_code
    http_code=$(curl -s -w "%{http_code}" -o "$temp_file" \
        -H "User-Agent: QrCodeGen/${VERSION} Bash" \
        "$url")

    if [[ "$http_code" -ne 200 ]]; then
        rm -f "$temp_file"
        print_colour "$RED" "API error: HTTP $http_code"
        return 1
    fi

    echo "$temp_file"
    return 0
}

#######################################
# Generate general QR code
# Creates a QR code from text/URL and saves it as a PNG file.
# Arguments:
#   $1 - Text/URL to encode
#   $2 - Foreground colour (optional)
#   $3 - Background colour (optional)
#   $4 - Error correction level (optional)
#   $5 - Output path (optional)
# Outputs:
#   Path to saved file
#######################################
generate_general_qr() {
    local text="$1"
    local fg_colour="${2:-$DEFAULT_FG_COLOUR}"
    local bg_colour="${3:-$DEFAULT_BG_COLOUR}"
    local ecc="${4:-$DEFAULT_ECC}"
    local output="${5:-}"

    # Normalise colours, falling back to defaults if invalid
    fg_colour=$(normalise_hex_colour "$fg_colour") || fg_colour="$DEFAULT_FG_COLOUR"
    bg_colour=$(normalise_hex_colour "$bg_colour") || bg_colour="$DEFAULT_BG_COLOUR"

    local temp_file
    temp_file=$(call_qr_api "$text" "$fg_colour" "$bg_colour" "$ecc") || return 1

    # Determine output path
    local final_path
    if [[ -n "$output" ]]; then
        if [[ -d "$output" ]]; then
            local safe_name
            safe_name=$(safe_filename "$text")
            final_path=$(unique_filename "qr_${safe_name}.png" "$output")
        else
            final_path="$output"
        fi
    else
        local safe_name
        safe_name=$(safe_filename "$text")
        final_path=$(unique_filename "qr_${safe_name}.png")
    fi

    mv "$temp_file" "$final_path"
    chmod 644 "$final_path"

    echo "$final_path"
    return 0
}

#######################################
# Generate WiFi QR code
# Creates a QR code that, when scanned, connects to the specified WiFi network.
# Arguments:
#   $1 - SSID
#   $2 - Password
#   $3 - Encryption type (WPA/WEP/nopass)
#   $4 - Hidden network (true/false)
#   $5 - Foreground colour (optional)
#   $6 - Background colour (optional)
#   $7 - Output path (optional)
# Outputs:
#   Path to saved file
#######################################
generate_wifi_qr() {
    local ssid="$1"
    local password="${2:-}"
    local encryption="${3:-WPA}"
    local hidden="${4:-false}"
    local fg_colour="${5:-$DEFAULT_FG_COLOUR}"
    local bg_colour="${6:-$DEFAULT_BG_COLOUR}"
    local output="${7:-}"

    # Normalise colours
    fg_colour=$(normalise_hex_colour "$fg_colour") || fg_colour="$DEFAULT_FG_COLOUR"
    bg_colour=$(normalise_hex_colour "$bg_colour") || bg_colour="$DEFAULT_BG_COLOUR"

    # Escape special characters for WiFi QR format
    # The WiFi QR format uses semicolons and colons as delimiters
    local ssid_esc password_esc
    ssid_esc=$(echo "$ssid" | sed 's/\\/\\\\/g; s/;/\\;/g; s/:/\\:/g; s/"/\\"/g')
    password_esc=$(echo "$password" | sed 's/\\/\\\\/g; s/;/\\;/g; s/:/\\:/g; s/"/\\"/g')

    local hidden_str=""
    if [[ "$hidden" == "true" ]]; then
        hidden_str="H:true;"
    fi

    local wifi_data="WIFI:T:${encryption};S:${ssid_esc};P:${password_esc};${hidden_str};;"

    local temp_file
    temp_file=$(call_qr_api "$wifi_data" "$fg_colour" "$bg_colour" "M") || return 1

    # Determine output path
    local final_path
    if [[ -n "$output" ]]; then
        if [[ -d "$output" ]]; then
            local safe_ssid
            safe_ssid=$(safe_filename "$ssid")
            final_path=$(unique_filename "qr_wifi_${safe_ssid}.png" "$output")
        else
            final_path="$output"
        fi
    else
        local safe_ssid
        safe_ssid=$(safe_filename "$ssid")
        final_path=$(unique_filename "qr_wifi_${safe_ssid}.png")
    fi

    mv "$temp_file" "$final_path"
    chmod 644 "$final_path"

    echo "$final_path"
    return 0
}

#######################################
# Interactive TUI for general QR code generation
# Prompts user for input and generates a QR code, then returns to menu.
#######################################
interactive_general_qr() {
    echo ""
    print_colour "$CYAN" "--- General QR Code Generator ---"
    print_colour "$GRAY" "Enter URL or text. Blank to go back."

    read -rp "Text/URL: " text
    [[ -z "$text" ]] && return

    read -rp "Foreground colour (hex) [default: 000000]: " fg_colour
    [[ -z "$fg_colour" ]] && fg_colour="000000"

    read -rp "Background colour (hex) [default: ffffff]: " bg_colour
    [[ -z "$bg_colour" ]] && bg_colour="ffffff"

    read -rp "Error resistance (L/M/Q/H) [default: M]: " ecc
    [[ -z "$ecc" ]] && ecc="M"
    ecc="${ecc^^}"  # Convert to uppercase
    [[ ! "$ecc" =~ ^[LMQH]$ ]] && ecc="M"

    echo ""
    print_colour "$GRAY" "Generating..."

    local path
    if path=$(generate_general_qr "$text" "$fg_colour" "$bg_colour" "$ecc"); then
        print_colour "$GREEN" "Saved: $path"
    fi

    echo ""
    read -rp "Press Enter to return to menu"
}

#######################################
# Interactive TUI for WiFi QR code generation
# Prompts user for network details and generates a WiFi QR code.
#######################################
interactive_wifi_qr() {
    echo ""
    print_colour "$CYAN" "--- WiFi QR Code Generator ---"
    print_colour "$GRAY" "Creates a QR code that phones can scan to connect to your WiFi."

    read -rp "Encryption (WPA/WEP/nopass) [default: WPA]: " encryption
    [[ -z "$encryption" ]] && encryption="WPA"

    case "${encryption,,}" in
        wep) encryption="WEP" ;;
        nopass|open|none) encryption="nopass" ;;
        *) encryption="WPA" ;;
    esac

    read -rp "SSID (network name): " ssid
    if [[ -z "$ssid" ]]; then
        print_colour "$YELLOW" "SSID required."
        return
    fi

    local password=""
    if [[ "$encryption" != "nopass" ]]; then
        # -s flag hides password input
        read -rsp "Password: " password
        echo ""
    fi

    read -rp "Hidden network? (y/n) [default: n]: " hidden_input
    local hidden="false"
    [[ "${hidden_input,,}" =~ ^y ]] && hidden="true"

    read -rp "Foreground colour (hex) [default: 000000]: " fg_colour
    [[ -z "$fg_colour" ]] && fg_colour="000000"

    read -rp "Background colour (hex) [default: ffffff]: " bg_colour
    [[ -z "$bg_colour" ]] && bg_colour="ffffff"

    echo ""
    print_colour "$GRAY" "Generating WiFi QR code..."

    local path
    if path=$(generate_wifi_qr "$ssid" "$password" "$encryption" "$hidden" "$fg_colour" "$bg_colour"); then
        print_colour "$GREEN" "Saved: $path"
        print_colour "$CYAN" "Scan with your phone's camera to join the network."
    fi

    echo ""
    read -rp "Press Enter to return to menu"
}

#######################################
# Main TUI menu loop
# Displays the main menu and handles user selection. After each action
# completes (except Exit), returns to this menu.
#######################################
interactive_menu() {
    echo ""
    print_colour "$CYAN" "=== QrCodeGen v${VERSION} ==="
    echo ""

    while true; do
        echo "  [1] General QR Code (URL/text, colours, error resistance)"
        echo "  [2] WiFi QR Code (scan to join network)"
        echo "  [0] Exit"
        echo ""

        read -rp "Select option (0-2): " choice

        case "$choice" in
            0)
                print_colour "$CYAN" "Goodbye."
                return
                ;;
            1)
                interactive_general_qr
                ;;
            2)
                interactive_wifi_qr
                ;;
            *)
                print_colour "$YELLOW" "Invalid choice."
                ;;
        esac
    done
}

#######################################
# Show usage information
#######################################
show_help() {
    cat << EOF
QrCodeGen v${VERSION} - QR Code Generator

Author: Oscar Edwards

Usage:
  $(basename "$0") [COMMAND] [OPTIONS]

Commands:
  general TEXT [OPTIONS]        Generate a general QR code
  wifi SSID PASSWORD [OPTIONS]  Generate a WiFi QR code
  (no command)                  Run in interactive TUI mode

General Options:
  -f, --foreground COLOUR   Foreground colour (hex, default: 000000)
  -b, --background COLOUR   Background colour (hex, default: ffffff)
  -e, --ecc LEVEL           Error correction: L, M, Q, H (default: M)
  -o, --output PATH         Output file path
  -h, --help                Show this help message
  -v, --version             Show version

WiFi Options:
  -t, --type TYPE           Encryption: WPA, WEP, nopass (default: WPA)
  -H, --hidden              Mark as hidden network

Examples:
  $(basename "$0")
  $(basename "$0") general "https://github.com" -f 0000ff
  $(basename "$0") wifi "MyNetwork" "secret123" -t WPA
  $(basename "$0") wifi "OpenNetwork" "" -t nopass
EOF
}

#######################################
# Main entry point
# Handles command-line arguments and routes to appropriate mode.
#######################################
main() {
    # Check dependencies
    # curl: Required for making HTTP requests to the QR API
    if ! command -v curl &> /dev/null; then
        print_colour "$RED" "Error: curl is required but not installed."
        exit 1
    fi

    # No arguments - run interactive TUI menu
    if [[ $# -eq 0 ]]; then
        interactive_menu
        exit 0
    fi

    # Parse command
    local command="$1"
    shift

    case "$command" in
        -h|--help|help)
            show_help
            exit 0
            ;;
        -v|--version|version)
            echo "QrCodeGen v${VERSION}"
            exit 0
            ;;
        general)
            # Parse general command options
            local text="" fg_colour="$DEFAULT_FG_COLOUR" bg_colour="$DEFAULT_BG_COLOUR" ecc="$DEFAULT_ECC" output=""

            while [[ $# -gt 0 ]]; do
                case "$1" in
                    -f|--foreground) fg_colour="$2"; shift 2 ;;
                    -b|--background) bg_colour="$2"; shift 2 ;;
                    -e|--ecc) ecc="$2"; shift 2 ;;
                    -o|--output) output="$2"; shift 2 ;;
                    -*) print_colour "$RED" "Unknown option: $1"; exit 1 ;;
                    *)
                        if [[ -z "$text" ]]; then
                            text="$1"
                        fi
                        shift
                        ;;
                esac
            done

            if [[ -z "$text" ]]; then
                print_colour "$RED" "Error: Text is required for general mode"
                exit 1
            fi

            local path
            if path=$(generate_general_qr "$text" "$fg_colour" "$bg_colour" "$ecc" "$output"); then
                echo "QR code saved: $path"
            fi
            ;;
        wifi)
            # Parse wifi command options
            local ssid="" password="" encryption="WPA" hidden="false"
            local fg_colour="$DEFAULT_FG_COLOUR" bg_colour="$DEFAULT_BG_COLOUR" output=""

            while [[ $# -gt 0 ]]; do
                case "$1" in
                    -f|--foreground) fg_colour="$2"; shift 2 ;;
                    -b|--background) bg_colour="$2"; shift 2 ;;
                    -t|--type) encryption="$2"; shift 2 ;;
                    -H|--hidden) hidden="true"; shift ;;
                    -o|--output) output="$2"; shift 2 ;;
                    -*) print_colour "$RED" "Unknown option: $1"; exit 1 ;;
                    *)
                        if [[ -z "$ssid" ]]; then
                            ssid="$1"
                        elif [[ -z "$password" ]]; then
                            password="$1"
                        fi
                        shift
                        ;;
                esac
            done

            if [[ -z "$ssid" ]]; then
                print_colour "$RED" "Error: SSID is required for wifi mode"
                exit 1
            fi

            local path
            if path=$(generate_wifi_qr "$ssid" "$password" "$encryption" "$hidden" "$fg_colour" "$bg_colour" "$output"); then
                echo "WiFi QR code saved: $path"
                echo "Scan with your phone's camera to join the network."
            fi
            ;;
        *)
            print_colour "$RED" "Unknown command: $command"
            show_help
            exit 1
            ;;
    esac
}

main "$@"
