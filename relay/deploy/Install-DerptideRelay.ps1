[CmdletBinding()]
param(
    [string]$CaddyDirectory = 'C:\GGPrix-HTTPS-win-x64',
    [string]$RelayDirectory = 'C:\Siege-Relay'
)

$ErrorActionPreference = 'Stop'
$caddy = Join-Path $CaddyDirectory 'caddy.exe'
$config = Join-Path $CaddyDirectory 'Caddyfile'
$site = Join-Path $PSScriptRoot 'Caddyfile.siege'
$relay = Join-Path $RelayDirectory 'SiegeRelay.exe'
$taskName = 'Siege of Dereth Relay'
$admin = '127.0.0.1:2019'
$healthUrl = 'http://127.0.0.1:8050/health'
$zipUrl = 'https://github.com/derpymcgavn/siege-of-dereth/releases/download/v0.2.0/Siege-of-Dereth-v0.2.0-Relay-Windows-x64.zip'
$zipSha256 = 'A757646EDD8400B638674185A5006D67B496CE3EE06903DD43DC59AF2CDE1283'

foreach ($path in @($caddy, $config, $site)) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Missing $path" }
}

function Get-CaddyJson($path) {
    $json = & $caddy adapt --config $path --adapter caddyfile
    if ($LASTEXITCODE -ne 0) { throw "Caddy could not read $path" }
    return ($json -join "`n")
}

function ConvertTo-ComparableJson($value) {
    if ($value -is [pscustomobject]) {
        $ordered = [ordered]@{}
        foreach ($key in ($value.PSObject.Properties.Name | Sort-Object -CaseSensitive)) {
            $ordered[$key] = ConvertTo-ComparableJson $value.$key
        }
        return $ordered
    }
    if ($value -is [array]) {
        return ,@($value | ForEach-Object { ConvertTo-ComparableJson $_ })
    }
    return $value
}

function Get-RelayHealth {
    try {
        $response = Invoke-RestMethod $healthUrl -TimeoutSec 2 -UseBasicParsing
        return [bool]($response.ready -and $response.relay -eq 'siege-of-dereth' -and $response.protocol -eq 1)
    } catch { return $false }
}

$current = [IO.File]::ReadAllText($config)
$block = [IO.File]::ReadAllText($site).Trim()
$needsRoute = -not $current.Contains($block)
$originalHash = (Get-FileHash -LiteralPath $config -Algorithm SHA256).Hash
$id = [Guid]::NewGuid().ToString('N')
$candidate = Join-Path $CaddyDirectory "Caddyfile.siege.pending-$id"
$backup = Join-Path $CaddyDirectory "Caddyfile.before-siege-$id"

if ($needsRoute) {
    $live = Invoke-RestMethod "http://$admin/config/" -UseBasicParsing -TimeoutSec 5
    $disk = Get-CaddyJson $config | ConvertFrom-Json
    $liveJson = ConvertTo-Json (ConvertTo-ComparableJson $live) -Depth 80 -Compress
    $diskJson = ConvertTo-Json (ConvertTo-ComparableJson $disk) -Depth 80 -Compress
    if ($liveJson -cne $diskJson) { throw 'The running Caddy configuration differs from its Caddyfile.' }
    if ($diskJson.Contains('siege.derptide.net')) { throw 'Caddy already has a different Siege route.' }
    [IO.File]::WriteAllText($candidate, $current.TrimEnd() + "`n`n" + $block + "`n")
    & $caddy validate --config $candidate --adapter caddyfile
    if ($LASTEXITCODE -ne 0) { throw 'The candidate Caddyfile did not validate.' }
}
else {
    $live = Invoke-RestMethod "http://$admin/config/" -UseBasicParsing -TimeoutSec 5
    if (-not (ConvertTo-Json $live -Depth 80 -Compress).Contains('siege.derptide.net')) {
        throw 'The Caddyfile contains the Siege route, but Caddy has not loaded it.'
    }
}

$task = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
if ($task -and $task.Actions.Execute.Trim('"') -ne $relay) { throw 'A different task already uses the relay name.' }
if (-not (Test-Path -LiteralPath $relay -PathType Leaf)) {
    $zip = Join-Path ([IO.Path]::GetTempPath()) "siege-relay-v0.2.0-$id.zip"
    Invoke-WebRequest $zipUrl -OutFile $zip -UseBasicParsing
    if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -cne $zipSha256) {
        throw 'The downloaded relay ZIP did not match the published SHA-256.'
    }
    Expand-Archive -LiteralPath $zip -DestinationPath $RelayDirectory
}
if (-not $task) {
    if (Get-RelayHealth) { throw 'An unmanaged Siege relay is already using port 8050. Stop it before installing the startup task.' }
    $action = New-ScheduledTaskAction -Execute $relay -Argument '--urls http://127.0.0.1:8050' -WorkingDirectory $RelayDirectory
    $trigger = New-ScheduledTaskTrigger -AtStartup
    $principal = New-ScheduledTaskPrincipal -UserId 'NT AUTHORITY\LOCAL SERVICE' -LogonType ServiceAccount -RunLevel Limited
    $settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1)
    Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Principal $principal -Settings $settings | Out-Null
}
if (-not (Get-RelayHealth)) { Start-ScheduledTask -TaskName $taskName }
for ($attempt = 0; $attempt -lt 24 -and -not (Get-RelayHealth); $attempt++) {
    Start-Sleep -Milliseconds 350
}
if (-not (Get-RelayHealth)) { throw 'The installed relay did not become healthy on port 8050.' }

if ($needsRoute) {
    if ((Get-FileHash -LiteralPath $config -Algorithm SHA256).Hash -cne $originalHash) {
        throw 'The Caddyfile changed while the relay was being installed.'
    }
    [IO.File]::Replace($candidate, $config, $backup)
    try {
        & $caddy reload --config $config --adapter caddyfile --address $admin
        if ($LASTEXITCODE -ne 0) { throw 'Caddy declined the new route.' }
    } catch {
        [IO.File]::Copy($backup, $candidate)
        [IO.File]::Replace($candidate, $config, $null)
        throw
    }
    Write-Host "Original Caddyfile saved to $backup"
}
Write-Host 'Siege relay installed. Public game address: wss://siege.derptide.net/duel'
