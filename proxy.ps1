# proxy.ps1 - proxy discovery shared by app.ps1 and fetch-tools.ps1
# Kept ASCII-only on purpose (loaded by both scripts).

function Test-TcpPort {
    param([int]$Port, [string]$Computer = '127.0.0.1', [int]$TimeoutMs = 400)
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $async = $client.BeginConnect($Computer, $Port, $null, $null)
        if ($async.AsyncWaitHandle.WaitOne($TimeoutMs, $false) -and $client.Connected) { return $true }
        return $false
    } catch {
        return $false
    } finally {
        $client.Close()
    }
}

function Get-ProxyRoutes {
    param([string]$Root)
    # Ordered candidates. Address '__system__' = let .NET use the Windows proxy
    # settings; $null = explicitly bypass proxy.
    $routes = @()

    $file = Join-Path $Root 'proxy.txt'
    if (Test-Path $file) {
        $line = Get-Content $file -Raw
        if ($line) { $line = $line.Trim() }
        if ($line -match '^(https?|socks5?)://\S+$') {
            $routes += [pscustomobject]@{ Address = $line; Label = 'proxy.txt' }
        }
    }

    foreach ($name in @('HTTPS_PROXY', 'https_proxy', 'ALL_PROXY', 'all_proxy', 'HTTP_PROXY', 'http_proxy')) {
        $v = [Environment]::GetEnvironmentVariable($name)
        if ($v -and $v -match '^(https?|socks5?)://\S+$') {
            $routes += [pscustomobject]@{ Address = $v; Label = "env $name" }
            break
        }
    }

    $routes += [pscustomobject]@{ Address = '__system__'; Label = 'system proxy' }

    foreach ($port in @(7897, 7890, 10809, 10808, 1080, 2080)) {
        if (Test-TcpPort -Port $port) {
            $routes += [pscustomobject]@{ Address = "http://127.0.0.1:$port"; Label = "local port $port" }
            break
        }
    }

    $routes += [pscustomobject]@{ Address = $null; Label = 'direct' }
    return $routes
}

function New-RequestFor {
    param([string]$Url, [string]$Address, [int]$TimeoutMs = 12000)
    $req = [System.Net.HttpWebRequest]::Create($Url)
    $req.Method = 'HEAD'
    $req.Timeout = $TimeoutMs
    $req.AllowAutoRedirect = $true
    $req.UserAgent = 'youtube-downloader-setup/1.0'
    if ($Address -eq '__system__') {
        # leave Proxy untouched so the Windows settings apply
    } elseif ($Address) {
        $req.Proxy = New-Object System.Net.WebProxy($Address)
    } else {
        $req.Proxy = $null
    }
    return $req
}

function Select-WorkingRoute {
    param([object[]]$Routes, [string]$TestUrl)
    foreach ($r in $Routes) {
        try {
            $req = New-RequestFor -Url $TestUrl -Address $r.Address
            $resp = $req.GetResponse()
            $resp.Close()
            return $r
        } catch {
            Write-Host ("  {0} unavailable" -f $r.Label)
        }
    }
    return $null
}

function New-WebClientFor {
    param([string]$Address)
    $wc = New-Object System.Net.WebClient
    $wc.Headers.Add('User-Agent', 'youtube-downloader-setup/1.0')
    if ($Address -eq '__system__') {
        # keep default
    } elseif ($Address) {
        $wc.Proxy = New-Object System.Net.WebProxy($Address)
    } else {
        $wc.Proxy = $null
    }
    return $wc
}
