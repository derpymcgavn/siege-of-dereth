[CmdletBinding()]
param(
    [string]$DataDirectory = 'C:\Siege-Relay\data',
    [switch]$Turnstile,
    [switch]$RecoveryEmail
)

$ErrorActionPreference = 'Stop'
$taskName = 'Siege of Dereth Relay'
$public = 'https://siege.derptide.net/api/account-options'
if (-not ($Turnstile -or $RecoveryEmail)) { throw 'Select -Turnstile, -RecoveryEmail, or both.' }
$task = Get-ScheduledTask -TaskName $taskName
$actions = @($task.Actions)
$data = (Resolve-Path -LiteralPath $DataDirectory).Path
if ($task.Principal.UserId -notin @('LOCALSERVICE','LOCAL SERVICE','NT AUTHORITY\LOCAL SERVICE','S-1-5-19') -or
    $actions.Count -ne 1 -or [IO.Path]::GetFileName($actions[0].Execute) -ne 'SiegeRelay.exe' -or
    $actions[0].Arguments -notmatch ('(?:^|\s)--siege_data\s+"?' + [regex]::Escape($data) + '"?(?:\s|$)') -or
    (Get-Item -LiteralPath $data -Force).Attributes.HasFlag([IO.FileAttributes]::ReparsePoint)) {
    throw 'The Siege scheduled task or account data directory did not match.'
}
$available = Invoke-RestMethod $public -UseBasicParsing -TimeoutSec 10
if (-not $available.PSObject.Properties['captchaRequired'] -or -not $available.PSObject.Properties['recoveryEnabled']) {
    throw 'Install the new Siege browser relay first.'
}

function Read-RequiredInput([string]$Prompt) {
    $inputValue = (Read-Host $Prompt).Trim()
    if (-not $inputValue) { throw "$Prompt is required." }
    return $inputValue
}

function Read-RequiredSecret([string]$Prompt) {
    $secure = Read-Host $Prompt -AsSecureString
    try {
        if (-not $secure.Length) { throw "$Prompt is required." }
        return ([pscredential]::new('credential', $secure)).GetNetworkCredential().Password
    } finally { $secure.Dispose() }
}

$config = Join-Path $data 'account-services.json'
$settings = @{}
if (Test-Path -LiteralPath $config) {
    if ((Get-Item -LiteralPath $config -Force).Attributes.HasFlag([IO.FileAttributes]::ReparsePoint)) {
        throw 'The account services configuration is redirected.'
    }
    foreach ($setting in ([IO.File]::ReadAllText($config) | ConvertFrom-Json).PSObject.Properties) {
        $settings[$setting.Name] = $setting.Value
    }
}
if ($Turnstile) {
    $settings['siege_turnstile_site_key'] = Read-RequiredInput 'Cloudflare Turnstile site key'
    $settings['siege_turnstile_secret'] = Read-RequiredSecret 'Cloudflare Turnstile secret'
    if ($settings['siege_turnstile_site_key'] -notmatch '^0x[A-Za-z0-9_-]+$' -or
        $settings['siege_turnstile_secret'] -notmatch '^0x[A-Za-z0-9_-]+$') {
        throw 'Enter the live Cloudflare widget key pair for siege.derptide.net.'
    }
}
if ($RecoveryEmail) {
    $settings['siege_smtp_host'] = 'smtp-relay.brevo.com'
    $settings['siege_smtp_port'] = '587'
    $settings['siege_smtp_from'] = Read-RequiredInput 'Verified Brevo sender email'
    $settings['siege_smtp_user'] = Read-RequiredInput 'Brevo SMTP login'
    $settings['siege_smtp_password'] = Read-RequiredSecret 'Brevo SMTP key'
    $address = [Net.Mail.MailAddress]::new($settings['siege_smtp_from'])
    if ($address.Address -ne $settings['siege_smtp_from']) { throw 'Enter the sender email address only.' }
}

$id = [Guid]::NewGuid().ToString('N')
$pending = "$config.pending-$id"
$backup = "$config.backup-$id"
$installed = $false
$stopped = $false
try {
    # Protect the file before writing secrets. The relay only needs read access.
    New-Item -ItemType File -Path $pending | Out-Null
    & icacls.exe $pending /inheritance:r /grant:r '*S-1-5-32-544:F' '*S-1-5-18:F' '*S-1-5-19:R' | Out-Null
    if ($LASTEXITCODE) { throw 'Could not protect the settings file.' }
    [IO.File]::WriteAllText($pending, ($settings | ConvertTo-Json), [Text.UTF8Encoding]::new($false))
    Stop-ScheduledTask -TaskName $taskName
    $stopped = $true
    if (Test-Path -LiteralPath $config) { [IO.File]::Replace($pending, $config, $backup) }
    else { [IO.File]::Move($pending, $config) }
    $installed = $true
    Start-ScheduledTask -TaskName $taskName
    $ready = $false
    for ($attempt = 0; $attempt -lt 18; $attempt++) {
        try {
            $state = Invoke-RestMethod $public -UseBasicParsing -TimeoutSec 3
            $ready = (-not $Turnstile -or ($state.captchaRequired -and $state.captchaSiteKey -ceq $settings['siege_turnstile_site_key'])) -and
                (-not $RecoveryEmail -or $state.recoveryEnabled)
            if ($ready) { break }
        } catch {}
        Start-Sleep -Milliseconds 500
    }
    if (-not $ready) { throw 'The live relay did not load the new settings.' }
} catch {
    if ($stopped) {
        Stop-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
        if ($installed) {
            if (Test-Path -LiteralPath $backup) { [IO.File]::Replace($backup, $config, $null) }
            else { Remove-Item -LiteralPath $config }
        }
        Start-ScheduledTask -TaskName $taskName
    }
    throw
} finally {
    if (Test-Path -LiteralPath $pending) { Remove-Item -LiteralPath $pending }
}
if (Test-Path -LiteralPath $backup) { Remove-Item -LiteralPath $backup }
Write-Host 'The live relay loaded the account services. Sign in and verify a recovery email to test delivery.'
