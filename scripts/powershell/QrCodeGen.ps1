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
#   For scripting and automation, use the -Mode parameter to bypass the
#   interactive menu.
#
# .NOTES
#   Author: Oscar Edwards
#
#   Requirements:
#   - PowerShell 5.1+ or PowerShell Core 7+
#   - Internet connection for QR generation
#   - Uses api.qrserver.com (free, no API key required)
#
# .EXAMPLE
#   .\QrCodeGen.ps1
#   Runs in interactive TUI menu mode.
#
# .EXAMPLE
#   .\QrCodeGen.ps1 -Mode general -Text "https://github.com" -ForegroundColor "0000ff"
#   Generates a blue QR code for a GitHub URL (non-interactive mode).
# ==============================================================================

[CmdletBinding()]
param(
    [ValidateSet('general', 'wifi', '')]
    [string]$Mode = '',

    [string]$Text = '',
    [string]$SSID = '',
    [string]$Password = '',

    [ValidateSet('WPA', 'WEP', 'nopass')]
    [string]$Encryption = 'WPA',

    [string]$ForegroundColor = '000000',
    [string]$BackgroundColor = 'ffffff',

    [ValidateSet('L', 'M', 'Q', 'H')]
    [string]$ErrorCorrection = 'M',

    [string]$OutputPath = '',

    [ValidateRange(100, 1000)]
    [int]$Size = 300,

    [switch]$Hidden
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$Script:ApiBase = "https://api.qrserver.com/v1/create-qr-code/"
$Script:Version = "1.0.0"

function ConvertTo-HexColor {
    <#
    .SYNOPSIS
        Validates and normalises hex colour input.
    .DESCRIPTION
        Takes a colour string (with or without #, 3 or 6 digits) and returns
        a normalised 6-digit hex colour. Returns null if the input is invalid.
    #>
    param([string]$InputColor)

    $colour = $InputColor.Trim()

    # Match 6-digit hex (with optional # and optional alpha channel)
    if ($colour -match '^#?([0-9a-fA-F]{6})([0-9a-fA-F]{2})?$') {
        return $Matches[1].ToLower()
    }

    # Match 3-digit hex shorthand (e.g. #fff becomes ffffff)
    if ($colour -match '^#?([0-9a-fA-F]{3})$') {
        $h = $Matches[1]
        return "$($h[0])$($h[0])$($h[1])$($h[1])$($h[2])$($h[2])".ToLower()
    }

    return $null
}

function Invoke-QrApi {
    <#
    .SYNOPSIS
        Calls the QR code generation API.
    .DESCRIPTION
        Sends a request to api.qrserver.com with the specified parameters
        and returns the PNG image data as a byte array.
    #>
    param(
        [Parameter(Mandatory)]
        [string]$Data,

        [string]$Color = "000000",
        [string]$BgColor = "ffffff",
        [string]$Ecc = "M",
        [int]$Size = 300
    )

    # URL-encode the data to handle special characters
    $encodedData = [Uri]::EscapeDataString($Data)
    $sizeStr = "${Size}x${Size}"
    $uri = "${Script:ApiBase}?data=$encodedData&size=$sizeStr&color=$Color&bgcolor=$BgColor&ecc=$Ecc&format=png"

    try {
        $webClient = New-Object System.Net.WebClient
        $webClient.Headers.Add("User-Agent", "QrCodeGen/$Script:Version PowerShell")
        return $webClient.DownloadData($uri)
    }
    catch {
        Write-Error "API request failed: $_"
        return $null
    }
    finally {
        if ($webClient) {
            $webClient.Dispose()
        }
    }
}

function Save-QrImage {
    <#
    .SYNOPSIS
        Saves QR code image to disk with conflict resolution.
    .DESCRIPTION
        Writes the byte array to a file. If a file with the same name exists,
        appends a counter (e.g. filename_1.png, filename_2.png) to avoid
        overwriting existing files.
    #>
    param(
        [Parameter(Mandatory)]
        [byte[]]$Bytes,

        [Parameter(Mandatory)]
        [string]$SuggestedName,

        [string]$Directory = ''
    )

    if (-not $Directory) {
        $Directory = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
    }

    $path = Join-Path $Directory $SuggestedName
    $counter = 1

    # Keep incrementing counter until we find a filename that does not exist
    while (Test-Path -LiteralPath $path -ErrorAction SilentlyContinue) {
        $baseName = [System.IO.Path]::GetFileNameWithoutExtension($SuggestedName)
        $extension = [System.IO.Path]::GetExtension($SuggestedName)
        $path = Join-Path $Directory "${baseName}_$counter$extension"
        $counter++
    }

    [System.IO.File]::WriteAllBytes($path, $Bytes)
    return $path
}

function Get-SafeFileName {
    <#
    .SYNOPSIS
        Creates a safe filename from arbitrary text.
    .DESCRIPTION
        Replaces characters that are not allowed in filenames with underscores.
        Truncates to the specified maximum length.
    #>
    param([string]$Text, [int]$MaxLength = 50)

    $safe = $Text -replace '[^\w\-\.]', '_'
    if ($safe.Length -gt $MaxLength) {
        $safe = $safe.Substring(0, $MaxLength)
    }
    if (-not $safe) {
        $safe = "qrcode"
    }
    return $safe
}

function New-GeneralQrCode {
    <#
    .SYNOPSIS
        Generates a general-purpose QR code (URL/text).
    .DESCRIPTION
        Creates a QR code from the specified text or URL with customisable
        colours and error correction level. Saves the result as a PNG file.
    #>
    param(
        [Parameter(Mandatory)]
        [string]$Text,

        [string]$FgColor = "000000",
        [string]$BgColor = "ffffff",
        [string]$Ecc = "M",
        [int]$Size = 300,
        [string]$OutputPath = ''
    )

    # Normalise colours, falling back to defaults if invalid
    $fgHex = ConvertTo-HexColor $FgColor
    if (-not $fgHex) { $fgHex = "000000" }

    $bgHex = ConvertTo-HexColor $BgColor
    if (-not $bgHex) { $bgHex = "ffffff" }

    $png = Invoke-QrApi -Data $Text -Color $fgHex -BgColor $bgHex -Ecc $Ecc -Size $Size

    if ($png) {
        $safeName = Get-SafeFileName -Text $Text
        $fileName = "qr_$safeName.png"

        $dir = ''
        if ($OutputPath) {
            if (Test-Path -LiteralPath $OutputPath -PathType Container) {
                $dir = $OutputPath
            }
            else {
                $dir = Split-Path -Parent $OutputPath
                $fileName = Split-Path -Leaf $OutputPath
            }
        }

        $savedPath = Save-QrImage -Bytes $png -SuggestedName $fileName -Directory $dir
        return $savedPath
    }

    return $null
}

function New-WifiQrCode {
    <#
    .SYNOPSIS
        Generates a WiFi QR code for network joining.
    .DESCRIPTION
        Creates a QR code that, when scanned by a phone, automatically connects
        to the specified WiFi network. Supports WPA/WPA2, WEP, and open networks.
    #>
    param(
        [Parameter(Mandatory)]
        [string]$SSID,

        [string]$Password = '',
        [string]$EncryptionType = 'WPA',
        [switch]$IsHidden,
        [string]$FgColor = "000000",
        [string]$BgColor = "ffffff",
        [int]$Size = 300,
        [string]$OutputPath = ''
    )

    # Normalise colours
    $fgHex = ConvertTo-HexColor $FgColor
    if (-not $fgHex) { $fgHex = "000000" }

    $bgHex = ConvertTo-HexColor $BgColor
    if (-not $bgHex) { $bgHex = "ffffff" }

    # Escape special characters for WiFi QR format
    # The WiFi QR format uses semicolons and colons as delimiters
    $ssidEsc = $SSID -replace '\\', '\\' -replace ';', '\;' -replace ':', '\:' -replace '"', '\"'
    $pwdEsc = $Password -replace '\\', '\\' -replace ';', '\;' -replace ':', '\:' -replace '"', '\"'

    $hiddenStr = if ($IsHidden) { "H:true;" } else { "" }
    $wifiData = "WIFI:T:$EncryptionType;S:$ssidEsc;P:$pwdEsc;$hiddenStr;;"

    $png = Invoke-QrApi -Data $wifiData -Color $fgHex -BgColor $bgHex -Ecc "M" -Size $Size

    if ($png) {
        $safeSsid = Get-SafeFileName -Text $SSID
        $fileName = "qr_wifi_$safeSsid.png"

        $dir = ''
        if ($OutputPath) {
            if (Test-Path -LiteralPath $OutputPath -PathType Container) {
                $dir = $OutputPath
            }
            else {
                $dir = Split-Path -Parent $OutputPath
                $fileName = Split-Path -Leaf $OutputPath
            }
        }

        $savedPath = Save-QrImage -Bytes $png -SuggestedName $fileName -Directory $dir
        return $savedPath
    }

    return $null
}

function Show-InteractiveGeneralQr {
    <#
    .SYNOPSIS
        Interactive TUI for general QR code generation.
    #>
    Write-Host ""
    Write-Host "--- General QR Code Generator ---" -ForegroundColor Cyan
    Write-Host "Enter URL or text. Blank to go back." -ForegroundColor DarkGray

    $text = (Read-Host "Text/URL").Trim()
    if (-not $text) { return }

    $fg = (Read-Host "Foreground colour (hex, e.g. #000000) [default: 000000]").Trim()
    if (-not $fg) { $fg = "000000" }

    $bg = (Read-Host "Background colour (hex) [default: ffffff]").Trim()
    if (-not $bg) { $bg = "ffffff" }

    $eccChoice = (Read-Host "Error resistance: L(ow) M(edium) Q(uality) H(igh) [default: M]").Trim().ToUpper()
    if (-not $eccChoice) { $eccChoice = "M" }
    $ecc = switch -Regex ($eccChoice.Substring(0, 1)) {
        'L' { 'L' }
        'M' { 'M' }
        'Q' { 'Q' }
        'H' { 'H' }
        default { 'M' }
    }

    Write-Host ""
    Write-Host "Generating..." -ForegroundColor Gray

    $path = New-GeneralQrCode -Text $text -FgColor $fg -BgColor $bg -Ecc $ecc

    if ($path) {
        Write-Host "Saved: $path" -ForegroundColor Green
    }

    Write-Host ""
    Read-Host "Press Enter to return to menu"
}

function Show-InteractiveWifiQr {
    <#
    .SYNOPSIS
        Interactive TUI for WiFi QR code generation.
    #>
    Write-Host ""
    Write-Host "--- WiFi QR Code Generator ---" -ForegroundColor Cyan
    Write-Host "Creates a QR code that phones can scan to connect to your WiFi." -ForegroundColor DarkGray

    $encChoice = (Read-Host "Encryption: WPA/WPA2, WEP, or nopass (open) [default: WPA]").Trim().ToLower()
    if (-not $encChoice) { $encChoice = "wpa" }

    $encType = "WPA"
    if ($encChoice -match '^wep') { $encType = "WEP" }
    elseif ($encChoice -match 'nopass|open') { $encType = "nopass" }

    $ssid = (Read-Host "SSID (network name)").Trim()
    if (-not $ssid) {
        Write-Host "SSID required." -ForegroundColor Yellow
        return
    }

    $password = ""
    if ($encType -ne "nopass") {
        $securePassword = Read-Host "Password" -AsSecureString
        $password = [Runtime.InteropServices.Marshal]::PtrToStringAuto(
            [Runtime.InteropServices.Marshal]::SecureStringToBSTR($securePassword)
        )
    }

    $hiddenInput = (Read-Host "Hidden network? (y/n) [default: n]").Trim().ToLower()
    $isHidden = $hiddenInput -match '^y'

    $fg = (Read-Host "Foreground colour (hex) [default: 000000]").Trim()
    if (-not $fg) { $fg = "000000" }

    $bg = (Read-Host "Background colour (hex) [default: ffffff]").Trim()
    if (-not $bg) { $bg = "ffffff" }

    Write-Host ""
    Write-Host "Generating WiFi QR code..." -ForegroundColor Gray

    $path = New-WifiQrCode -SSID $ssid -Password $password -EncryptionType $encType -IsHidden:$isHidden -FgColor $fg -BgColor $bg

    if ($path) {
        Write-Host "Saved: $path" -ForegroundColor Green
        Write-Host "Scan with your phone's camera to join the network." -ForegroundColor Cyan
    }

    Write-Host ""
    Read-Host "Press Enter to return to menu"
}

function Show-InteractiveMenu {
    <#
    .SYNOPSIS
        Main TUI menu loop.
    .DESCRIPTION
        Displays the main menu and handles user selection. After each action
        completes (except Exit), returns to this menu.
    #>
    Write-Host ""
    Write-Host "=== QrCodeGen v$Script:Version ===" -ForegroundColor Cyan
    Write-Host ""

    # Main menu loop - keeps running until user selects Exit
    while ($true) {
        Write-Host "  [1] General QR Code (URL/text, colours, error resistance)"
        Write-Host "  [2] WiFi QR Code (scan to join network)"
        Write-Host "  [0] Exit"
        Write-Host ""

        $choice = Read-Host "Select option (0-2)"

        switch ($choice) {
            '0' {
                Write-Host "Goodbye." -ForegroundColor Cyan
                return
            }
            '1' { Show-InteractiveGeneralQr }
            '2' { Show-InteractiveWifiQr }
            default { Write-Host "Invalid choice." -ForegroundColor Yellow }
        }
    }
}

# Main execution - determine whether to run in interactive or scripted mode
if ($Mode -eq 'general') {
    # Non-interactive general QR mode
    if (-not $Text) {
        Write-Error "Text parameter is required for general mode"
        exit 1
    }
    $path = New-GeneralQrCode -Text $Text -FgColor $ForegroundColor -BgColor $BackgroundColor -Ecc $ErrorCorrection -Size $Size -OutputPath $OutputPath
    if ($path) {
        Write-Host "QR code saved: $path"
    }
}
elseif ($Mode -eq 'wifi') {
    # Non-interactive WiFi QR mode
    if (-not $SSID) {
        Write-Error "SSID parameter is required for wifi mode"
        exit 1
    }
    $path = New-WifiQrCode -SSID $SSID -Password $Password -EncryptionType $Encryption -IsHidden:$Hidden -FgColor $ForegroundColor -BgColor $BackgroundColor -Size $Size -OutputPath $OutputPath
    if ($path) {
        Write-Host "WiFi QR code saved: $path"
        Write-Host "Scan with your phone's camera to join the network."
    }
}
else {
    # Interactive TUI menu mode (default)
    Show-InteractiveMenu
}
