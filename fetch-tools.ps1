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

# Optional proxy from proxy.txt, so this works in regions where GitHub is slow/blocked
$proxy = $null
$proxyFile = Join-Path $root 'proxy.txt'
if (Test-Path $proxyFile) {
    $line = (Get-Content $proxyFile -Raw)
    if ($line) { $line = $line.Trim() }
    if ($line -match '^(https?|socks5?)://') { $proxy = $line }
}

function Save-File {
    param([string]$Url, [string]$OutFile)
    Write-Host "  GET $Url"
    $wc = New-Object System.Net.WebClient
    $wc.Headers.Add('User-Agent', 'youtube-downloader-setup/1.0')
    if ($proxy) {
        $wc.Proxy = New-Object System.Net.WebProxy($proxy)
        Write-Host "  using proxy $proxy"
    }
    $wc.DownloadFile($Url, $OutFile)
    $wc.Dispose()
}

Write-Host ''
Write-Host '=== yt-dlp ==='
$ytdlp = Join-Path $tools 'yt-dlp.exe'
if (Test-Path $ytdlp) {
    Write-Host '  already present, skipped'
} else {
    Save-File 'https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp.exe' $ytdlp
    if (-not (Test-Path $ytdlp)) { throw 'yt-dlp download failed' }
    Write-Host '  done'
}

Write-Host ''
Write-Host '=== ffmpeg (GPL build from BtbN/FFmpeg-Builds, ~180 MB) ==='
$ffmpeg  = Join-Path $ffbin 'ffmpeg.exe'
$ffprobe = Join-Path $ffbin 'ffprobe.exe'
if ((Test-Path $ffmpeg) -and (Test-Path $ffprobe)) {
    Write-Host '  already present, skipped'
} else {
    $zip = Join-Path $env:TEMP ('ffmpeg-win64-gpl-' + [guid]::NewGuid().ToString('N') + '.zip')
    $tmp = Join-Path $env:TEMP ('ffmpeg-extract-' + [guid]::NewGuid().ToString('N'))
    try {
        Save-File 'https://github.com/BtbN/FFmpeg-Builds/releases/latest/download/ffmpeg-master-latest-win64-gpl.zip' $zip
        Write-Host '  extracting...'
        Expand-Archive -Path $zip -DestinationPath $tmp -Force
        $binDir = Get-ChildItem -Path $tmp -Filter 'bin' -Recurse -Directory | Select-Object -First 1
        if (-not $binDir) { throw 'unexpected archive layout: no bin/ folder' }
        Copy-Item (Join-Path $binDir.FullName 'ffmpeg.exe')  $ffbin -Force
        Copy-Item (Join-Path $binDir.FullName 'ffprobe.exe') $ffbin -Force
        Write-Host '  done'
    } finally {
        if (Test-Path $zip) { Remove-Item $zip -Force -ErrorAction SilentlyContinue }
        if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }
    }
}

Write-Host ''
Write-Host 'All set. Run the .bat file to start downloading.'
Write-Host ''
