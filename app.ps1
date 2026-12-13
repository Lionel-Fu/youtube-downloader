#requires -version 5.1
<#
    app.ps1 - YouTube 视频下载器（PowerShell 主程序）

    放在 .bat 里跑中文界面会被 cmd.exe 的 UTF-8 解析 bug 搞乱，
    所以界面逻辑全部搬到这里，.bat 只留一个纯 ASCII 的启动器。

    用法：
      双击 下载YouTube视频.bat          交互式
      powershell -File app.ps1 <链接>    带参数直接下
      参数：-Url -Quality 1080|best|720|audio  -Subs embed|srt|none
            -Browser chrome|edge|firefox       -OutDir <目录>  -Update
#>

[CmdletBinding()]
param(
    [string] $Url,
    [ValidateSet('1080', 'best', '720', 'audio')] [string] $Quality,
    [ValidateSet('embed', 'srt', 'none')]         [string] $Subs,
    [ValidateSet('chrome', 'edge', 'firefox')]    [string] $Browser,
    [string] $OutDir,
    [switch] $Update
)

$ErrorActionPreference = 'Stop'

$root      = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
$tools     = Join-Path $root 'tools'
$ytdlp     = Join-Path $tools 'yt-dlp.exe'
$ffbin     = Join-Path $tools 'ffmpeg\bin'
$proxyFile = Join-Path $root 'proxy.txt'
$outdirFile = Join-Path $root 'outdir.txt'

# 输出目录优先级：-OutDir 参数 > outdir.txt > 桌面\YouTube视频
if (-not $OutDir) {
    if (Test-Path $outdirFile) {
        $cfg = Get-Content $outdirFile -Raw -ErrorAction SilentlyContinue
        if ($cfg) { $cfg = $cfg.Trim() }
        if ($cfg) { $OutDir = [Environment]::ExpandEnvironmentVariables($cfg) }
    }
}
if (-not $OutDir) {
    $OutDir = Join-Path ([Environment]::GetFolderPath('Desktop')) 'YouTube视频'
}

function Write-Line { param([string]$Text = '', [string]$Color = 'Gray')
    if ($Text) { Write-Host $Text -ForegroundColor $Color } else { Write-Host '' }
}

function Read-Choice {
    param([string]$Prompt, [string]$Default)
    $v = Read-Host $Prompt
    if ([string]::IsNullOrWhiteSpace($v)) { return $Default }
    return $v.Trim()
}

# ---------------------------------------------------------------- 依赖
function Install-Dependencies {
    Write-Line ''
    Write-Line '    首次运行：需要下载 yt-dlp 和 ffmpeg，合计约 200 MB，只需一次。' 'Yellow'
    Write-Line '    下载源是两个项目的官方 GitHub Release，本仓库不打包二进制文件。'
    Write-Line ''

    $ans = Read-Choice '    现在开始下载？[Y/N] ' 'Y'
    if ($ans -notmatch '^(y|Y)') {
        Write-Line ''
        Write-Line '    已取消。也可以稍后手动运行 fetch-tools.ps1'
        exit 1
    }

    Write-Line ''
    & (Join-Path $root 'fetch-tools.ps1')

    if (-not (Test-Path $ytdlp)) { throw '依赖下载失败：找不到 tools\yt-dlp.exe' }
    if (-not (Test-Path (Join-Path $ffbin 'ffmpeg.exe'))) { throw '依赖下载失败：找不到 ffmpeg' }
    Write-Line ''
}

if (-not (Test-Path $ytdlp) -or -not (Test-Path (Join-Path $ffbin 'ffmpeg.exe'))) {
    Install-Dependencies
}

# ---------------------------------------------------------------- 环境
$version = 'unknown'
try {
    $v = & $ytdlp --version 2>$null | Select-Object -First 1
    if ($v) { $version = $v.Trim() }
} catch { }

$hasNode = $null -ne (Get-Command node -ErrorAction SilentlyContinue)

# 代理：proxy.txt 优先，其次环境变量，最后探测常见本地端口
. (Join-Path $root 'proxy.ps1')
$proxy = ''
$proxySource = ''
foreach ($r in (Get-ProxyRoutes -Root $root)) {
    if ($r.Address -and $r.Address -ne '__system__') {
        $proxy = $r.Address
        $proxySource = $r.Label
        break
    }
}

function New-CommonArgs {
    $a = @()
    if ($proxy)   { $a += @('--proxy', $proxy) }
    if ($hasNode) { $a += @('--js-runtimes', 'node') }
    if ($Browser) { $a += @('--cookies-from-browser', $Browser) }
    return $a
}

# ---------------------------------------------------------------- 更新
if ($Update) {
    $common = New-CommonArgs
    Write-Line ''
    Write-Line '    正在更新 yt-dlp ...' 'Cyan'
    & $ytdlp @common -U
    exit $LASTEXITCODE
}

# ---------------------------------------------------------------- 链接
if (-not $Url) {
    Write-Line ''
    Write-Line '  ============================================' 'Cyan'
    Write-Line '     YouTube 视频下载器' 'Cyan'
    Write-Line "     yt-dlp $version" 'DarkGray'
    Write-Line '  ============================================' 'Cyan'
    Write-Line ''
    Write-Line '     把视频链接粘贴到下面，回车开始。'
    Write-Line '     也可以直接把链接拖到这个 bat 文件上。'
    Write-Line ''
    $Url = (Read-Host '    链接').Trim().Trim('"')
}

if (-not $Url) {
    Write-Line ''
    Write-Line '    没有输入链接，退出。' 'Yellow'
    exit 1
}

# ---------------------------------------------------------------- 画质
if (-not $PSBoundParameters.ContainsKey('Quality')) {
    Write-Line ''
    Write-Line "    保存位置 : $OutDir"
    if ($proxy) {
        if ($proxySource -eq 'proxy.txt') {
            Write-Line "    代理     : $proxy"
        } else {
            Write-Line "    代理     : $proxy  (自动检测，写进 proxy.txt 可固定)"
        }
    } else {
        Write-Line '    代理     : 未配置，直连'
    }
    if (-not $hasNode) { Write-Line '    提示     : 未检测到 Node.js，部分高画质格式可能拿不到' 'DarkYellow' }
    Write-Line ''
    Write-Line '    选择下载方式:'
    Write-Line '      [1] 1080p MP4  H.264     推荐，兼容性最好'
    Write-Line '      [2] 最高画质               可能是 4K / AV1，老设备放不了'
    Write-Line '      [3] 720p 以内              省空间'
    Write-Line '      [4] 只要音频 MP3'
    Write-Line '      [5] 带浏览器登录信息       提示"确认你不是机器人"时用'
    Write-Line '      [6] 更新 yt-dlp            YouTube 改接口后必做'
    Write-Line '      [7] 更新 yt-dlp 和 ffmpeg'
    Write-Line ''

    $mode = Read-Choice '    输入数字后回车 [默认 1]: ' '1'

    switch ($mode) {
        '6' {
            $common = New-CommonArgs
            Write-Line ''
            Write-Line '    正在更新 yt-dlp ...' 'Cyan'
            & $ytdlp @common -U
            exit $LASTEXITCODE
        }
        '7' {
            $common = New-CommonArgs
            Write-Line ''
            Write-Line '    [1/2] 更新 yt-dlp ...' 'Cyan'
            & $ytdlp @common -U
            Write-Line ''
            Write-Line '    [2/2] 重新下载 ffmpeg ...' 'Cyan'
            foreach ($f in @('ffmpeg.exe', 'ffprobe.exe')) {
                $p = Join-Path $ffbin $f
                if (Test-Path $p) { Remove-Item $p -Force }
            }
            & (Join-Path $root 'fetch-tools.ps1')
            Write-Line ''
            Write-Line '    更新完成。' 'Green'
            exit 0
        }
        '2' { $Quality = 'best' }
        '3' { $Quality = '720' }
        '4' { $Quality = 'audio' }
        '5' {
            $Quality = '1080'
            Write-Line ''
            Write-Line '    读取哪个浏览器的登录信息?'
            Write-Line '      [1] Chrome    [2] Edge    [3] Firefox'
            $br = Read-Choice '    输入数字 [默认 1]: ' '1'
            $Browser = switch ($br) { '2' { 'edge' } '3' { 'firefox' } default { 'chrome' } }
            Write-Line ''
            Write-Line '    注意: 下载前请先完全退出该浏览器，否则读不到 Cookie。' 'DarkYellow'
        }
        default { $Quality = '1080' }
    }
}

if (-not $Quality) { $Quality = '1080' }

# ---------------------------------------------------------------- 字幕
if (-not $PSBoundParameters.ContainsKey('Subs')) {
    if ($Quality -eq 'audio') {
        $Subs = 'none'
    } else {
        Write-Line ''
        Write-Line '    字幕处理:'
        Write-Line '      [1] 内嵌字幕轨   默认，播放器里可开关，不留额外文件'
        Write-Line '      [2] 单独存 .srt  方便自己改或做笔记'
        Write-Line '      [3] 不要字幕'
        $s = Read-Choice '    输入数字 [默认 1]: ' '1'
        $Subs = switch ($s) { '2' { 'srt' } '3' { 'none' } default { 'embed' } }
    }
}

if (-not $Subs) { $Subs = if ($Quality -eq 'audio') { 'none' } else { 'embed' } }

# ---------------------------------------------------------------- 组装
$fmtArgs = switch ($Quality) {
    'best'  { @('-S', 'res,ext:mp4:m4a', '--merge-output-format', 'mp4') }
    '720'   { @('-S', 'res:720,vcodec:h264,ext:mp4:m4a', '--merge-output-format', 'mp4') }
    'audio' { @('-x', '--audio-format', 'mp3', '--audio-quality', '0') }
    default { @('-S', 'res:1080,vcodec:h264,ext:mp4:m4a', '--merge-output-format', 'mp4') }
}

$subArgs = if ($Quality -eq 'audio') { @() } else {
    switch ($Subs) {
        'srt'   { @('--sub-langs', 'zh-Hans,zh,en', '--convert-subs', 'srt', '--write-subs') }
        'none'  { @() }
        default { @('--sub-langs', 'zh-Hans,zh,en', '--convert-subs', 'srt', '--embed-subs') }
    }
}

if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory -Path $OutDir -Force | Out-Null }

$cliArgs  = @(New-CommonArgs) + $fmtArgs + $subArgs
$cliArgs += @(
    '--ffmpeg-location', $ffbin,
    '-P', $OutDir,
    '-o', '%(title).150B [%(id)s].%(ext)s',
    '--windows-filenames',
    '--no-mtime',
    '--embed-metadata',
    $Url
)

# ---------------------------------------------------------------- 执行
Write-Line ''
Write-Line '    --------------------------------------------'
Write-Line ''

& $ytdlp @cliArgs
$rc = $LASTEXITCODE

Write-Line ''
if ($rc -eq 0) {
    Write-Line '    [完成] 文件已保存到:' 'Green'
    Write-Line "    $OutDir" 'Green'
} else {
    Write-Line "    [失败] 退出码 $rc" 'Red'
    Write-Line ''
    Write-Line '    常见原因:'
    Write-Line '      - 连不上 YouTube       : 代理没开，或 proxy.txt 里地址不对'
    Write-Line '      - 提示确认不是机器人   : 重新运行选 5'
    Write-Line '      - 提示需要更新         : 重新运行选 6'
    Write-Line '      - 链接失效 / 地区限制'
}
Write-Line ''

exit $rc
