$ErrorActionPreference = 'Stop'
$host.UI.RawUI.WindowTitle = 'Rattana POS Hardware Bridge'

$BridgeVersion = '1.2.0'
$Port = 8765

Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;

public static class RattanaRawPrinter
{
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct DOC_INFO_1
    {
        [MarshalAs(UnmanagedType.LPWStr)] public string pDocName;
        [MarshalAs(UnmanagedType.LPWStr)] public string pOutputFile;
        [MarshalAs(UnmanagedType.LPWStr)] public string pDataType;
    }

    [DllImport("winspool.Drv", EntryPoint = "OpenPrinterW", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern bool OpenPrinter(string printerName, out IntPtr printerHandle, IntPtr defaults);

    [DllImport("winspool.Drv", SetLastError = true)]
    private static extern bool ClosePrinter(IntPtr printerHandle);

    [DllImport("winspool.Drv", EntryPoint = "StartDocPrinterW", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern int StartDocPrinter(IntPtr printerHandle, int level, ref DOC_INFO_1 docInfo);

    [DllImport("winspool.Drv", SetLastError = true)]
    private static extern bool EndDocPrinter(IntPtr printerHandle);

    [DllImport("winspool.Drv", SetLastError = true)]
    private static extern bool StartPagePrinter(IntPtr printerHandle);

    [DllImport("winspool.Drv", SetLastError = true)]
    private static extern bool EndPagePrinter(IntPtr printerHandle);

    [DllImport("winspool.Drv", SetLastError = true)]
    private static extern bool WritePrinter(IntPtr printerHandle, byte[] bytes, int count, out int written);

    public static string SendDrawerPulse(string printerName, int pin)
    {
        if (String.IsNullOrWhiteSpace(printerName)) return "Printer name is empty";
        byte m = pin == 5 ? (byte)1 : (byte)0;
        byte[] command = new byte[] { 0x1B, 0x70, m, 0x19, 0xFA };
        IntPtr handle = IntPtr.Zero;
        bool docStarted = false;
        bool pageStarted = false;
        try
        {
            if (!OpenPrinter(printerName, out handle, IntPtr.Zero))
                return new Win32Exception(Marshal.GetLastWin32Error()).Message;

            DOC_INFO_1 doc = new DOC_INFO_1();
            doc.pDocName = "Rattana POS Cash Drawer";
            doc.pDataType = "RAW";
            doc.pOutputFile = null;

            if (StartDocPrinter(handle, 1, ref doc) == 0)
                return new Win32Exception(Marshal.GetLastWin32Error()).Message;
            docStarted = true;

            if (!StartPagePrinter(handle))
                return new Win32Exception(Marshal.GetLastWin32Error()).Message;
            pageStarted = true;

            int written;
            if (!WritePrinter(handle, command, command.Length, out written))
                return new Win32Exception(Marshal.GetLastWin32Error()).Message;
            if (written != command.Length)
                return "Printer accepted only part of the drawer command";

            return null;
        }
        catch (Exception ex)
        {
            return ex.Message;
        }
        finally
        {
            try { if (pageStarted) EndPagePrinter(handle); } catch { }
            try { if (docStarted) EndDocPrinter(handle); } catch { }
            try { if (handle != IntPtr.Zero) ClosePrinter(handle); } catch { }
        }
    }

    public static string SendPrinterTest(string printerName)
    {
        if (String.IsNullOrWhiteSpace(printerName)) return "Printer name is empty";
        byte[] command = new byte[] {
            0x1B, 0x40,
            0x1B, 0x61, 0x01,
            0x1B, 0x45, 0x01,
            0x52,0x41,0x54,0x54,0x41,0x4E,0x41,0x20,0x50,0x4F,0x53,0x0A,
            0x1B, 0x45, 0x00,
            0x50,0x52,0x49,0x4E,0x54,0x45,0x52,0x20,0x54,0x45,0x53,0x54,0x0A,
            0x2D,0x2D,0x2D,0x2D,0x2D,0x2D,0x2D,0x2D,0x2D,0x2D,0x2D,0x2D,0x2D,0x2D,0x2D,0x2D,0x0A,
            0x1B, 0x61, 0x00,
            0x0A,0x0A,0x0A
        };
        IntPtr handle = IntPtr.Zero;
        bool docStarted = false;
        bool pageStarted = false;
        try
        {
            if (!OpenPrinter(printerName, out handle, IntPtr.Zero))
                return new Win32Exception(Marshal.GetLastWin32Error()).Message;

            DOC_INFO_1 doc = new DOC_INFO_1();
            doc.pDocName = "Rattana POS Printer Test";
            doc.pDataType = "RAW";
            doc.pOutputFile = null;

            if (StartDocPrinter(handle, 1, ref doc) == 0)
                return new Win32Exception(Marshal.GetLastWin32Error()).Message;
            docStarted = true;

            if (!StartPagePrinter(handle))
                return new Win32Exception(Marshal.GetLastWin32Error()).Message;
            pageStarted = true;

            int written;
            if (!WritePrinter(handle, command, command.Length, out written))
                return new Win32Exception(Marshal.GetLastWin32Error()).Message;
            if (written != command.Length)
                return "Printer accepted only part of the test command";

            return null;
        }
        catch (Exception ex)
        {
            return ex.Message;
        }
        finally
        {
            try { if (pageStarted) EndPagePrinter(handle); } catch { }
            try { if (docStarted) EndDocPrinter(handle); } catch { }
            try { if (handle != IntPtr.Zero) ClosePrinter(handle); } catch { }
        }
    }
}
'@

function Write-Log([string]$Text) {
    $stamp = Get-Date -Format 'HH:mm:ss'
    Write-Host "[$stamp] $Text"
}

function Get-PrinterInfo {
    try {
        Add-Type -AssemblyName System.Drawing
        $names = @([System.Drawing.Printing.PrinterSettings]::InstalledPrinters | ForEach-Object { [string]$_ } | Sort-Object)
        $settings = New-Object System.Drawing.Printing.PrinterSettings
        $default = if ($settings.IsValid) { [string]$settings.PrinterName } else { '' }
        return @{ ok = $true; printers = $names; defaultPrinter = $default }
    } catch {
        try {
            $rows = @(Get-CimInstance Win32_Printer -ErrorAction Stop | Sort-Object Name)
            $names = @($rows | ForEach-Object { [string]$_.Name })
            $default = [string](($rows | Where-Object { $_.Default } | Select-Object -First 1).Name)
            return @{ ok = $true; printers = $names; defaultPrinter = $default }
        } catch {
            return @{ ok = $false; printers = @(); defaultPrinter = ''; error = $_.Exception.Message }
        }
    }
}

# Only the hosted Rattana POS and explicit localhost web apps may make cross-origin requests.
# Direct health checks opened in a browser do not need an Origin header.
function Test-AllowedOrigin([string]$Origin) {
    return ($Origin -eq 'https://nattawutsuwansopa-afk.github.io' -or
        $Origin -match '^http(s)?://(localhost|127\.0\.0\.1)(:[0-9]{1,5})?$')
}

function Parse-Query([string]$Target) {
    $result = @{}
    $q = $Target.IndexOf('?')
    if ($q -lt 0) { return $result }
    $raw = $Target.Substring($q + 1)
    foreach ($pair in $raw -split '&') {
        if ([string]::IsNullOrWhiteSpace($pair)) { continue }
        $parts = $pair -split '=', 2
        $key = [Uri]::UnescapeDataString(($parts[0] -replace '\+', ' '))
        $value = if ($parts.Length -gt 1) { [Uri]::UnescapeDataString(($parts[1] -replace '\+', ' ')) } else { '' }
        $result[$key] = $value
    }
    return $result
}

function Send-Response($Stream, [int]$Status, $Object, [bool]$NoBody = $false) {
    $reasons = @{ 200='OK'; 204='No Content'; 400='Bad Request'; 403='Forbidden'; 404='Not Found'; 405='Method Not Allowed'; 500='Internal Server Error' }
    $reason = if ($reasons.ContainsKey($Status)) { $reasons[$Status] } else { 'OK' }
    $bodyBytes = if ($NoBody) { [byte[]]@() } else { [Text.Encoding]::UTF8.GetBytes(($Object | ConvertTo-Json -Compress -Depth 6)) }
    $cors = if ($script:requestOrigin -and (Test-AllowedOrigin $script:requestOrigin)) {
        "Access-Control-Allow-Origin: $($script:requestOrigin)`r`n" +
        "Vary: Origin`r`n" +
        "Access-Control-Allow-Methods: GET, POST, OPTIONS`r`n" +
        "Access-Control-Allow-Headers: Content-Type`r`n" +
        "Access-Control-Allow-Private-Network: true`r`n"
    } else { "" }
    $header = "HTTP/1.1 $Status $reason`r`n" +
              "Content-Type: application/json; charset=utf-8`r`n" +
              "Content-Length: $($bodyBytes.Length)`r`n" +
              $cors +
              "Cache-Control: no-store`r`n" +
              "Connection: close`r`n`r`n"
    $headerBytes = [Text.Encoding]::ASCII.GetBytes($header)
    $Stream.Write($headerBytes, 0, $headerBytes.Length)
    if ($bodyBytes.Length -gt 0) { $Stream.Write($bodyBytes, 0, $bodyBytes.Length) }
    $Stream.Flush()
}

$listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, $Port)
try {
    $listener.Start()
} catch {
    Write-Host ''
    Write-Host "Cannot start Rattana Drawer Bridge on port $Port." -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    Write-Host 'If a bridge is already running, check http://127.0.0.1:8765/health. Otherwise close the older bridge and try again.' -ForegroundColor Yellow
    Read-Host 'Press Enter to exit'
    exit 1
}

Write-Host '=============================================' -ForegroundColor Cyan
Write-Host ' Rattana POS Hardware Bridge' -ForegroundColor Cyan
Write-Host " Version $BridgeVersion" -ForegroundColor Cyan
Write-Host " Listening only on this PC: 127.0.0.1:$Port" -ForegroundColor Green
Write-Host ' Keep this window open while using the POS.' -ForegroundColor Yellow
Write-Host ' Close this window to stop the bridge.' -ForegroundColor Yellow
Write-Host '=============================================' -ForegroundColor Cyan
$pi = Get-PrinterInfo
if ($pi.defaultPrinter) { Write-Log "Default printer: $($pi.defaultPrinter)" }

try {
    while ($true) {
        $client = $listener.AcceptTcpClient()
        $script:requestOrigin = ''
        try {
            $client.ReceiveTimeout = 5000
            $client.SendTimeout = 5000
            $stream = $client.GetStream()
            $reader = New-Object System.IO.StreamReader($stream, [Text.Encoding]::UTF8, $false, 4096, $true)
            $requestLine = $reader.ReadLine()
            if ([string]::IsNullOrWhiteSpace($requestLine)) { continue }
            while ($true) {
                $line = $reader.ReadLine()
                if ($null -eq $line -or $line -eq '') { break }
                if ($line -match '^Origin:\s*(.*?)\s*$') { $script:requestOrigin = $matches[1] }
            }
            if ($requestLine -notmatch '^([A-Z]+)\s+(\S+)\s+HTTP/') {
                Send-Response $stream 400 @{ ok=$false; error='Bad request' }
                continue
            }
            $method = $matches[1]
            $target = $matches[2]
            $path = ($target -split '\?', 2)[0]

            if ($script:requestOrigin -and -not (Test-AllowedOrigin $script:requestOrigin)) {
                Send-Response $stream 403 @{ ok=$false; error='Origin not allowed' }
                continue
            }
            if ($method -eq 'POST' -and -not (Test-AllowedOrigin $script:requestOrigin)) {
                Send-Response $stream 403 @{ ok=$false; error='Open Rattana POS to send hardware commands' }
                continue
            }
            if ($method -eq 'OPTIONS') {
                Send-Response $stream 204 @{} $true
                continue
            }

            if ($method -eq 'GET' -and $path -eq '/health') {
                $info = Get-PrinterInfo
                Send-Response $stream 200 @{ ok=$true; bridge='Rattana Drawer Bridge'; version=$BridgeVersion; defaultPrinter=$info.defaultPrinter; printerCount=@($info.printers).Count; printerQueryOk=$info.ok }
                continue
            }

            if ($method -eq 'GET' -and $path -eq '/printers') {
                $info = Get-PrinterInfo
                Send-Response $stream 200 $info
                continue
            }

            if ($method -eq 'POST' -and $path -eq '/printer/test') {
                $query = Parse-Query $target
                $printerName = [string]$query['printer']
                if ([string]::IsNullOrWhiteSpace($printerName)) {
                    $info = Get-PrinterInfo
                    $printerName = [string]$info.defaultPrinter
                }
                if ([string]::IsNullOrWhiteSpace($printerName)) {
                    Send-Response $stream 400 @{ ok=$false; error='No printer selected and no Windows default printer found' }
                    continue
                }
                $sendError = [RattanaRawPrinter]::SendPrinterTest($printerName)
                if ($null -ne $sendError) {
                    Write-Log "Printer TEST FAILED: $printerName / $sendError"
                    Send-Response $stream 500 @{ ok=$false; error=$sendError; printer=$printerName }
                } else {
                    Write-Log "Printer TEST: $printerName"
                    Send-Response $stream 200 @{ ok=$true; printer=$printerName }
                }
                continue
            }

            if ($method -eq 'POST' -and $path -eq '/drawer/open') {
                $query = Parse-Query $target
                $printerName = [string]$query['printer']
                $pin = if ([string]$query['pulse'] -eq 'pin5') { 5 } else { 2 }
                if ([string]::IsNullOrWhiteSpace($printerName)) {
                    $info = Get-PrinterInfo
                    $printerName = [string]$info.defaultPrinter
                }
                if ([string]::IsNullOrWhiteSpace($printerName)) {
                    Send-Response $stream 400 @{ ok=$false; error='No printer selected and no Windows default printer found' }
                    continue
                }
                $sendError = [RattanaRawPrinter]::SendDrawerPulse($printerName, $pin)
                if ($null -ne $sendError) {
                    Write-Log "Drawer FAILED: $printerName / pin $pin / $sendError"
                    Send-Response $stream 500 @{ ok=$false; error=$sendError; printer=$printerName; pin=$pin }
                } else {
                    Write-Log "Drawer OPEN: $printerName / pin $pin"
                    Send-Response $stream 200 @{ ok=$true; printer=$printerName; pin=$pin }
                }
                continue
            }

            Send-Response $stream 404 @{ ok=$false; error='Not found' }
        } catch {
            try { Send-Response $stream 500 @{ ok=$false; error=$_.Exception.Message } } catch { }
            Write-Log "Request error: $($_.Exception.Message)"
        } finally {
            try { $client.Close() } catch { }
        }
    }
} finally {
    try { $listener.Stop() } catch { }
}
