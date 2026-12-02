[CmdletBinding()]
param(
    [ValidatePattern('^v\d+\.\d+\.\d+$')][string]$Tag = 'v0.4.0',
    [string]$HostDirectory = 'C:\Siege-Relay',
    [string]$RelayUrl = 'http://127.0.0.1:8050'
)

$ErrorActionPreference = 'Stop'
$repo = 'derpymcgavn/siege-of-dereth'
$release = Invoke-RestMethod "https://api.github.com/repos/$repo/releases/tags/$Tag" -UseBasicParsing
$assetName = "Siege-of-Dereth-$Tag-Relay-Windows-x64.zip"
$assetUrl = "https://github.com/$repo/releases/download/$Tag/$assetName"
$assets = @($release.assets | Where-Object name -eq $assetName)
if ($release.draft -or $assets.Count -ne 1 -or $assets[0].browser_download_url -ne $assetUrl -or
    $assets[0].digest -notmatch '^sha256:[0-9a-f]{64}$') { throw 'Could not verify the published relay archive.' }

$root = (Resolve-Path -LiteralPath $HostDirectory).Path.TrimEnd('\')
$task = Get-ScheduledTask -TaskName 'Siege of Dereth Relay'
$actions = @($task.Actions)
if ($actions.Count -ne 1 -or [IO.Path]::GetFileName($actions[0].Execute) -ne 'SiegeRelay.exe') {
    throw 'The scheduled task does not identify a Siege relay.'
}
$relay = (Resolve-Path -LiteralPath $actions[0].Execute).Path
$active = Split-Path -Parent $relay
if ($active -ine $root -and -not $active.StartsWith("$root\", [StringComparison]::OrdinalIgnoreCase)) {
    throw 'The running relay is outside the Siege host directory.'
}
$web = Join-Path $active 'wwwroot'
$liveAtlas = Join-Path $web 'atlas.html'
if (-not (Test-Path -LiteralPath $liveAtlas -PathType Leaf)) { throw 'The running relay has no Atlas page.' }

$id = [Guid]::NewGuid().ToString('N')
$stage = Join-Path $root "atlas-staging-$id"
New-Item -Path $stage -ItemType Directory | Out-Null
$zip = Join-Path $stage $assetName
Invoke-WebRequest $assetUrl -UseBasicParsing -OutFile $zip
if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ine $assets[0].digest.Substring(7)) {
    throw 'The downloaded relay archive did not match its published digest.'
}
Expand-Archive -LiteralPath $zip -DestinationPath $stage
$atlas = Join-Path $stage 'wwwroot/atlas.html'
$html = [IO.File]::ReadAllText($atlas)
$match = [regex]::Match($html, '(?s)<script type="application/json" id="atlas-data">(.*?)</script>')
if (-not $match.Success) { throw 'The release Atlas has no card catalog.' }
$catalog = $match.Groups[1].Value | ConvertFrom-Json
$version = $catalog.artVersion
if ($version -notmatch '^[a-f0-9]{16}$' -or $catalog.cards.Count -eq 0) { throw 'Invalid Atlas art version or catalog.' }

$art = Join-Path $web 'atlas-art'
$versionPath = Join-Path $art $version
$source = Join-Path $stage "wwwroot/atlas-art/$version"
foreach ($card in $catalog.cards) {
    if ($card.key -notmatch '^[A-Za-z0-9_]{1,100}$') { throw 'Invalid Atlas card key.' }
    foreach ($size in 'thumb','detail') {
        if (-not (Test-Path -LiteralPath (Join-Path $source "$size/$($card.key).webp") -PathType Leaf)) {
            throw "Missing $size art for $($card.key)."
        }
    }
}
New-Item -Path $art -ItemType Directory -Force | Out-Null
if (-not (Test-Path -LiteralPath $versionPath)) {
    $pendingArt = Join-Path $art "pending-$id"
    Copy-Item -LiteralPath $source -Destination $pendingArt -Recurse
    Move-Item -LiteralPath $pendingArt -Destination $versionPath
}
$first = $catalog.cards[0].key
foreach ($size in 'thumb','detail') {
    $response = Invoke-WebRequest "$RelayUrl/api/atlas/art/$version/$size/$first.webp" -UseBasicParsing -TimeoutSec 8
    if ($response.StatusCode -ne 200) { throw 'The running relay could not serve the new artwork.' }
}

$backup = Join-Path $web "atlas-before-$id.html"
$pendingAtlas = Join-Path $web "atlas-pending-$id.html"
Copy-Item -LiteralPath $atlas -Destination $pendingAtlas
[IO.File]::Replace($pendingAtlas, $liveAtlas, $backup)
try {
    $response = Invoke-WebRequest "$RelayUrl/atlas" -UseBasicParsing -TimeoutSec 8
    if ($response.StatusCode -ne 200 -or -not $response.Content.Contains($version)) {
        throw 'The running relay did not serve the new Atlas.'
    }
} catch {
    [IO.File]::Replace($backup, $liveAtlas, $null)
    throw
}
$installed = 'Installed Card Atlas {0} with {1} cards and {2} presets.' -f $version, $catalog.cards.Count, $catalog.decks.Count
$resolvedStage = (Resolve-Path -LiteralPath $stage).Path
if ((Split-Path -Parent $resolvedStage) -ieq $root -and (Split-Path -Leaf $resolvedStage) -ceq "atlas-staging-$id") {
    Remove-Item -LiteralPath $resolvedStage -Recurse -Force
}
Write-Host $installed
