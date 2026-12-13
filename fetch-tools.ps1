# fetch-tools.ps1
# Downloads the runtime dependencies (yt-dlp + ffmpeg) into .\tools
# Binaries are NOT bundled in this repository - see README for why.
#
# Usage:  powershell -NoProfile -ExecutionPolicy Bypass -File .\fetch-tools.ps1

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$root  = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
$tools = Join-Path $root 'tools'
$ffbin = Join-Path $tools 'ffmpeg\bin'

New-Item -ItemType Directory -Force -Path $tools | Out-Null
New-Item -ItemType Directory -Force -Path $ffbin | Out-Null

. (Join-Path $root 'proxy.ps1')

$urlYtdlp  = 'https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp.exe'
$urlFfmpeg = 'https://github.com/BtbN/FFmpeg-Builds/releases/latest/download/ffmpeg-master-latest-win64-gpl.zip'

$ytdlp   = Join-Path $tools 'yt-dlp.exe'
$ffmpeg  = Join-Path $ffbin 'ffmpeg.exe'
$ffprobe = Join-Path $ffbin 'ffprobe.exe'

function Save-File {
    param([string]$Url, [string]$OutFile, [string]$Address)
    Write-Host ("  GET {0}" -f $Url)
    $wc = New-WebClientFor -Address $Address
    $part = "$OutFile.part"
    try {
        $wc.DownloadFile($Url, $part)
        $wc.Dispose()
        Move-Item -LiteralPath $part -Destination $OutFile -Force
    } catch {
        $wc.Dispose()
        if (Test-Path $part) { Remove-Item $part -Force -ErrorAction SilentlyContinue }
        throw
    }
}

function Install-Ffmpeg {
    param([string]$Address)
    $zip = Join-Path $env:TEMP ('ffmpeg-win64-gpl-' + [guid]::NewGuid().ToString('N') + '.zip')
    $tmp = Join-Path $env:TEMP ('ffmpeg-extract-' + [guid]::NewGuid().ToString('N'))
    try {
        Save-File -Url $urlFfmpeg -OutFile $zip -Address $Address
        Write-Host '  extracting...'
        Expand-Archive -Path $zip -DestinationPath $tmp -Force
        $binDir = Get-ChildItem -Path $tmp -Filter 'bin' -Recurse -Directory | Select-Object -First 1
        if (-not $binDir) { throw 'unexpected archive layout: no bin/ folder' }
        Copy-Item (Join-Path $binDir.FullName 'ffmpeg.exe')  $ffbin -Force
        Copy-Item (Join-Path $binDir.FullName 'ffprobe.exe') $ffbin -Force
    } finally {
        if (Test-Path $zip) { Remove-Item $zip -Force -ErrorAction SilentlyContinue }
        if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }
    }
}

$needYt = -not (Test-Path $ytdlp)
$needFf = -not ((Test-Path $ffmpeg) -and (Test-Path $ffprobe))

if (-not ($needYt -or $needFf)) {
    Write-Host 'Everything is already installed, nothing to do.'
    return
}

Write-Host ''
Write-Host 'Looking for a working network route...'
$routes = Get-ProxyRoutes -Root $root
$route  = Select-WorkingRoute -Routes $routes -TestUrl $urlYtdlp

if (-not $route) {
    Write-Host ''
    Write-Host 'ERROR: cannot reach GitHub, with or without a proxy.' -ForegroundColor Red
    Write-Host ''
    Write-Host 'If GitHub needs a proxy on your network, create a file named proxy.txt'
    Write-Host 'next to this script containing exactly one line, for example:'
    Write-Host ''
    Write-Host '    http://127.0.0.1:7897'
    Write-Host ''
    Write-Host 'Then run this script again.'
    throw 'no working network route'
}

Write-Host ''
Write-Host ("Using route: {0}" -f $route.Label) -ForegroundColor Cyan

try {
    if ($needYt) {
        Write-Host ''
        Write-Host '=== yt-dlp ==='
        Save-File -Url $urlYtdlp -OutFile $ytdlp -Address $route.Address
        Write-Host '  done'
    }

    if ($needFf) {
        Write-Host ''
        Write-Host '=== ffmpeg (GPL build from BtbN/FFmpeg-Builds, ~180 MB) ==='
        Install-Ffmpeg -Address $route.Address
        Write-Host '  done'
    }
} catch {
    Write-Host ''
    Write-Host ('ERROR: download failed - {0}' -f $_.Exception.Message) -ForegroundColor Red
    Write-Host 'Check your proxy, then run this script again.'
    throw
}

Write-Host ''
Write-Host 'All set. Run the .bat file to start downloading.'
Write-Host ''
