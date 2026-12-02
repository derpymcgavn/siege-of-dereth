param(
    [ValidateRange(1024, 65535)][int]$Port = 8050,
    [string]$Cloudflared,
    [string]$Game,
    [switch]$RelayOnly
)

$ErrorActionPreference = 'Stop'
$relayPath = Join-Path $PSScriptRoot 'SiegeRelay.exe'
if (-not $Cloudflared) {
    $Cloudflared = Join-Path $PSScriptRoot 'cloudflared.exe'
    if (-not (Test-Path -LiteralPath $Cloudflared -PathType Leaf)) {
        $Cloudflared = (Get-Command cloudflared -ErrorAction SilentlyContinue).Source
    }
}
if (-not $Game) { $Game = Join-Path $PSScriptRoot '../Play/Siege of Dereth.exe' }
if (-not $Cloudflared -or -not (Test-Path -LiteralPath $Cloudflared -PathType Leaf)) {
    throw 'Install cloudflared or pass the path to cloudflared.exe with -Cloudflared.'
}
if (-not (Test-Path -LiteralPath $relayPath -PathType Leaf)) {
    throw 'Extract the relay package or publish SiegeRelay.exe beside this script.'
}
if (-not $RelayOnly -and -not (Test-Path -LiteralPath $Game -PathType Leaf)) {
    throw 'Extract the game and keep its Play and Relay folders together, or run with -RelayOnly.'
}

$local = "http://127.0.0.1:$Port"
$logs = Join-Path ([IO.Path]::GetTempPath()) ('siege-relay-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $logs | Out-Null
$relay = $null
$tunnel = $null
$lastRelay = $env:SIEGE_RELAY
$lastInvite = $env:SIEGE_INVITE_RELAY
$gameExit = 0
$healthFailure = ''

function Wait-RelayHealth($address, $process, $seconds, [switch]$Public) {
    $deadline = (Get-Date).AddSeconds($seconds)
    $hostname = ([Uri]$address).Host
    $curl = (Get-Command curl.exe -ErrorAction SilentlyContinue).Source
    $publicIp = $null
    while ((Get-Date) -lt $deadline -and -not $process.HasExited) {
        try {
            if ($publicIp) {
                $body = & $curl --silent --fail --max-time 4 --resolve "${hostname}:443:$publicIp" "$address/health"
                $health = if ($LASTEXITCODE -eq 0) { $body | ConvertFrom-Json }
            } else {
                $health = Invoke-RestMethod -Uri "$address/health" -TimeoutSec 2
            }
            if ($health.ready -and $health.relay -eq 'siege-of-dereth' -and $health.protocol -eq 1) { return $true }
            $script:healthFailure = 'The endpoint did not report a ready Siege relay.'
        } catch {
            $script:healthFailure = $_.Exception.Message
            if ($Public -and $curl -and -not $publicIp) {
                try {
                    $dns = Invoke-RestMethod -Uri "https://cloudflare-dns.com/dns-query?name=$hostname&type=A" -Headers @{Accept='application/dns-json'} -TimeoutSec 3
                    $publicIp = ($dns.Answer | Where-Object type -eq 1 | Select-Object -First 1).data
                } catch {}
            }
        }
        Start-Sleep -Milliseconds 350
    }
    return $false
}

try {
    $relay = Start-Process -FilePath $relayPath -WindowStyle Hidden -ArgumentList @('--urls', $local) -PassThru -RedirectStandardOutput (Join-Path $logs 'relay.log') -RedirectStandardError (Join-Path $logs 'relay-error.log')
    if (-not (Wait-RelayHealth $local $relay 8) -or $relay.HasExited) { throw "Relay did not start on port ${Port}. $healthFailure Logs are in $logs" }

    $tunnelLog = Join-Path $logs 'tunnel.log'
    $tunnel = Start-Process -FilePath $Cloudflared -WindowStyle Hidden -ArgumentList @('tunnel', '--no-autoupdate', '--protocol', 'http2', '--url', $local) -PassThru -RedirectStandardOutput (Join-Path $logs 'tunnel-output.log') -RedirectStandardError $tunnelLog
    $address = $null
    $deadline = (Get-Date).AddSeconds(25)
    while ((Get-Date) -lt $deadline -and -not $tunnel.HasExited) {
        $text = Get-Content -LiteralPath $tunnelLog -Raw -ErrorAction SilentlyContinue
        if ($text -match '(https://[a-z0-9-]+\.trycloudflare\.com)') {
            $address = $Matches[1]
            break
        }
        Start-Sleep -Milliseconds 300
    }
    if (-not $address -or -not (Wait-RelayHealth $address $tunnel 50 -Public)) {
        throw "The public relay could not be reached. $healthFailure Logs are in $logs"
    }
    $env:SIEGE_RELAY = "ws://127.0.0.1:$Port/duel"
    $env:SIEGE_INVITE_RELAY = "wss://$(([Uri]$address).Host)/duel"
    Write-Host "Public relay: $env:SIEGE_INVITE_RELAY"
    if ($RelayOnly) {
        Write-Host 'Leave this window open while players are connected. Press Ctrl+C to stop.'
        while (-not $tunnel.HasExited -and -not $relay.HasExited) { Start-Sleep -Seconds 1 }
        throw "The relay or tunnel stopped. Logs are in $logs"
    }
    Write-Host 'In the game, choose Host online and use Copy invite.'
    $gameProcess = Start-Process -FilePath $Game -Wait -PassThru
    $gameExit = $gameProcess.ExitCode
} finally {
    $env:SIEGE_RELAY = $lastRelay
    $env:SIEGE_INVITE_RELAY = $lastInvite
    foreach ($process in @($tunnel, $relay)) {
        if ($null -ne $process -and -not $process.HasExited) { Stop-Process -Id $process.Id }
    }
}
exit $gameExit
