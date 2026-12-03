[CmdletBinding()]
param(
    [string]$HostDirectory = 'C:\Siege-Relay',
    [string]$CaddyDirectory = 'C:\GGPrix-HTTPS-win-x64',
    [ValidatePattern('^v\d+\.\d+\.\d+(?:-[a-z0-9.]+)?$')]
    [string]$ReleaseTag = 'v0.4.0',
    [switch]$Browser,
    [ValidatePattern('^[A-Za-z0-9][A-Za-z0-9_-]{2,19}$')]
    [string]$AdminAccount
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$repo = 'derpymcgavn/siege-of-dereth'
$tag = $ReleaseTag
$taskName = 'Siege of Dereth Relay'
$caddy = Join-Path $CaddyDirectory 'caddy.exe'
$config = Join-Path $CaddyDirectory 'Caddyfile'
$oldPaths = '@relay path /health /duel'
$portalPaths = '@relay path / /health /duel /atlas /site.css /site.js /card-back.png /api/*'
$newPaths = if ($Browser) { "$portalPaths /play /play/*" } else { $portalPaths }
$id = [Guid]::NewGuid().ToString('N')
$candidate = Join-Path $CaddyDirectory "Caddyfile.portal.pending-$id"
$backup = Join-Path $CaddyDirectory "Caddyfile.before-portal-$id"
$stage = Join-Path $HostDirectory "$tag-$id"
$data = Join-Path $HostDirectory 'data'
$assetName = "Siege-of-Dereth-$tag-Relay-Windows-x64.zip"
$assetUrl = "https://github.com/$repo/releases/download/$tag/$assetName"

if ($AdminAccount) {
    $scoreboard = Join-Path $data 'scoreboard.json'
    if (-not (Test-Path -LiteralPath $scoreboard -PathType Leaf)) { throw 'Create the Siege player account before granting admin access.' }
    $profiles = [IO.File]::ReadAllText($scoreboard) | ConvertFrom-Json
    $match = @($profiles | Where-Object { $_.Name -ieq $AdminAccount })
    if ($match.Count -ne 1) { throw "The Siege player account '$AdminAccount' must already exist." }
    $AdminAccount = $match[0].Name
}

$task = Get-ScheduledTask -TaskName $taskName
if ($task.Principal.UserId -notin @('LOCALSERVICE','LOCAL SERVICE','NT AUTHORITY\LOCAL SERVICE','S-1-5-19')) {
    throw 'Review the existing relay task account before migrating it.'
}
$previousAction = @($task.Actions)
if ($previousAction.Count -ne 1 -or [IO.Path]::GetFileName($previousAction[0].Execute) -ne 'SiegeRelay.exe') {
    throw 'The existing scheduled task does not run the Siege relay.'
}
$current = [IO.File]::ReadAllText($config)
$originalHash = (Get-FileHash -LiteralPath $config -Algorithm SHA256).Hash
$site = [regex]::Matches($current, '(?ms)^siege\.derptide\.net\s*\{.*?^\}')
if ($site.Count -ne 1) { throw 'Expected one existing Siege Caddy site block.' }
$updatedConfig = $current
if (-not $site[0].Value.Contains($newPaths)) {
    $priorPaths = if ($site[0].Value.Contains($portalPaths)) { $portalPaths } else { $oldPaths }
    if (-not $site[0].Value.Contains($priorPaths)) { throw 'Review the custom Siege Caddy routes before upgrading.' }
    $updatedConfig = $current.Remove($site[0].Index, $site[0].Length).Insert($site[0].Index, $site[0].Value.Replace($priorPaths, $newPaths))
}
[IO.File]::WriteAllText($candidate, $updatedConfig)
& $caddy validate --config $candidate --adapter caddyfile
if ($LASTEXITCODE) { throw 'The candidate Caddyfile did not validate.' }

$release = Invoke-RestMethod "https://api.github.com/repos/$repo/releases/tags/$tag" -UseBasicParsing
$asset = @($release.assets | Where-Object name -eq $assetName)
if ($release.draft -or $asset.Count -ne 1 -or $asset[0].browser_download_url -ne $assetUrl -or
    $asset[0].digest -notmatch '^sha256:[0-9a-f]{64}$') { throw 'The published relay asset could not be verified.' }
$zip = Join-Path ([IO.Path]::GetTempPath()) "siege-portal-$id.zip"
Invoke-WebRequest $assetUrl -UseBasicParsing -OutFile $zip
if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ine $asset[0].digest.Substring(7)) {
    throw 'The relay download differed from its published SHA-256.'
}
Expand-Archive -LiteralPath $zip -DestinationPath $stage
if ($Browser) {
    foreach ($name in 'index.pck','index.wasm') {
        $target = Join-Path $stage "wwwroot/play/$name"
        if (Test-Path -LiteralPath $target -PathType Leaf) { continue }
        $source = [IO.File]::OpenRead("$target.gz")
        try {
            $gzip = [IO.Compression.GZipStream]::new($source, [IO.Compression.CompressionMode]::Decompress)
            try {
                $raw = [IO.File]::Create($target)
                try { $gzip.CopyTo($raw) } finally { $raw.Dispose() }
            } finally { $gzip.Dispose() }
        } finally { $source.Dispose() }
    }
}
$relay = Join-Path $stage 'SiegeRelay.exe'
$required = @('SiegeRelay.exe','wwwroot/index.html','wwwroot/atlas.html')
if ($Browser) { $required += @('wwwroot/play/index.html','wwwroot/play/index.pck','wwwroot/play/index.wasm','wwwroot/play/native-art.js','wwwroot/play/native-art.pck') }
foreach ($relative in $required) {
    if (-not (Test-Path -LiteralPath (Join-Path $stage $relative) -PathType Leaf)) { throw "Missing deployment file $relative" }
}
New-Item -ItemType Directory -Path $data -Force | Out-Null
$data = (Resolve-Path -LiteralPath $data).Path
if ((Split-Path -Parent $data) -ne (Resolve-Path -LiteralPath $HostDirectory).Path -or
    (Get-Item -LiteralPath $data -Force).Attributes.HasFlag([IO.FileAttributes]::ReparsePoint)) { throw 'Invalid account data directory.' }
& icacls.exe $data /inheritance:r /grant:r '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-18:(OI)(CI)F' '*S-1-5-19:(OI)(CI)M'
if ($LASTEXITCODE) { throw 'Could not protect the account data directory.' }
$action = New-ScheduledTaskAction -Execute $relay -WorkingDirectory $stage -Argument ('--urls http://127.0.0.1:8050 --siege_data "{0}"' -f $data)
$changedTask = $false
$changedConfig = $false
$changedAdmin = $false
$adminFile = Join-Path $data 'admin-account.txt'
$adminPending = "$adminFile.pending-$id"
$adminBackup = "$adminFile.before-$id"
if ($AdminAccount) {
    if (Test-Path -LiteralPath $adminFile) {
        $item = Get-Item -LiteralPath $adminFile -Force
        if ($item.PSIsContainer -or $item.Attributes.HasFlag([IO.FileAttributes]::ReparsePoint)) {
            throw 'Invalid admin assignment file.'
        }
    }
    [IO.File]::WriteAllText($adminPending, $AdminAccount)
}
try {
    if ((Get-FileHash -LiteralPath $config -Algorithm SHA256).Hash -cne $originalHash) {
        throw 'The Caddyfile changed during staging.'
    }
    Stop-ScheduledTask -TaskName $taskName
    $changedTask = $true
    if ($AdminAccount) {
        if (Test-Path -LiteralPath $adminFile -PathType Leaf) { [IO.File]::Replace($adminPending, $adminFile, $adminBackup) }
        else { [IO.File]::Move($adminPending, $adminFile) }
        $changedAdmin = $true
    }
    Set-ScheduledTask -TaskName $taskName -Action $action | Out-Null
    Start-ScheduledTask -TaskName $taskName
    $started = $false
    for ($attempt = 0; $attempt -lt 25; $attempt++) {
        try {
            $health = Invoke-WebRequest 'http://127.0.0.1:8050/api/scoreboard' -UseBasicParsing -TimeoutSec 2
            if ($health.StatusCode -eq 200) { $started = $true; break }
        } catch {}
        Start-Sleep -Milliseconds 350
    }
    if (-not $started) { throw 'The updated relay did not serve the scoreboard on loopback.' }
    if ($Browser -and -not (Invoke-RestMethod 'http://127.0.0.1:8050/api/play' -TimeoutSec 5).ready) {
        throw 'The updated relay did not find the browser game.'
    }
    if ($updatedConfig -cne $current) {
        [IO.File]::Replace($candidate, $config, $backup)
        $changedConfig = $true
        & $caddy reload --config $config --adapter caddyfile --address 127.0.0.1:2019
        if ($LASTEXITCODE) { throw 'Caddy could not load the updated routes.' }
    }
    if ($Browser) {
        $public = 'https://siege.derptide.net'
        $ready = Invoke-RestMethod "$public/api/play" -UseBasicParsing -TimeoutSec 15
        $page = Invoke-WebRequest "$public/play/" -UseBasicParsing -TimeoutSec 15
        $identity = Invoke-RestMethod "$public/api/me" -UseBasicParsing -TimeoutSec 15
        if (-not $ready.ready -or $page.StatusCode -ne 200 -or -not $identity.PSObject.Properties['username']) {
            throw 'The public browser game or account endpoint did not respond.'
        }
        $build = Join-Path $stage 'wwwroot/play/build-version.txt'
        if ((Test-Path -LiteralPath $build -PathType Leaf) -and $ready.version -cne [IO.File]::ReadAllText($build).Trim()) {
            throw 'The public site is serving a different browser build.'
        }
        if ($AdminAccount -and -not $identity.PSObject.Properties['admin']) {
            throw 'The public relay does not support account roles.'
        }
    }
} catch {
    if ($changedConfig) {
        [IO.File]::Copy($backup, $config, $true)
        & $caddy reload --config $config --adapter caddyfile --address 127.0.0.1:2019
    }
    if ($changedTask) {
        Stop-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
        if ($changedAdmin) {
            if (Test-Path -LiteralPath $adminBackup -PathType Leaf) { [IO.File]::Copy($adminBackup, $adminFile, $true) }
            else { Remove-Item -LiteralPath $adminFile }
        }
        Set-ScheduledTask -TaskName $taskName -Action $previousAction | Out-Null
        Start-ScheduledTask -TaskName $taskName
    }
    throw
}
Write-Host 'Siege portal installed. Verify https://siege.derptide.net/'
if ($Browser) { Write-Host 'Browser play is live at https://siege.derptide.net/play/' }
if ($AdminAccount) { Write-Host "Admin collection assigned to $AdminAccount. Sign in to use every collectible card." }
