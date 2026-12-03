# Permanent Derptide relay

The online-duel address is `wss://siege.derptide.net/duel` once DNS and Caddy are active. Run the Siege relay on the same Windows server as the Gromnie Grand Prix relay. Caddy serves both hostnames on HTTPS. The Siege relay listens on loopback on port 8050.

## Server and DNS

To upgrade the existing Derptide relay to the portal release, run `Update-DerptidePortal.ps1` from Administrator PowerShell. The script checks the published relay ZIP, preserves the existing Caddy site definitions, and keeps the account data in `C:\Siege-Relay\data` across updates. Back up that folder on the server. Restarting the relay closes active invite rooms.

To install the browser relay release, run `Update-DerptidePortal.ps1 -ReleaseTag v0.5.0-web.2 -Browser` on the host. The script adds the Caddy routes for `/play` and checks the public browser page and account service before completing. Players can sign in at `https://siege.derptide.net/` and choose **Play in Browser** to use that account in online duels.

Starting with v0.7.0, an optional `-AdminAccount USERNAME` assigns the admin collection to an existing player account. The relay reads the assignment from the protected data directory. While signed in, that account can build decks with every collectible card.

## Browser caching and account services

Versioned browser builds expose **Preload game data** on the homepage. Preloading is opt-in, and ordinary play also fills the same cache. The cache contains only the game runtime and boot data. The optional 3D model pack downloads separately.

For free hosting of the account services, create a Managed Cloudflare Turnstile widget for `siege.derptide.net` and verify a transactional sender in Brevo. With the relay updated, run `Set-DerptideAccountServices.ps1 -Turnstile -RecoveryEmail` from Administrator PowerShell on the Derptide server. You can also set up either service separately. Enter the Turnstile secret and Brevo SMTP key directly at the masked prompts. The script keeps settings in the protected account data directory, restarts the relay, and checks that the live site loaded the settings. Sign in and verify an email address to check actual delivery. [Cloudflare free plan](https://developers.cloudflare.com/turnstile/plans/) · [Brevo free plan](https://help.brevo.com/hc/en-us/articles/208580669-FAQs-What-are-the-limits-of-the-Free-plan) · [Brevo SMTP setup](https://help.brevo.com/hc/en-us/articles/7924908994450-Send-transactional-emails-using-Brevo-SMTP)

For custom providers, the following environment variables for the relay service take precedence over the settings file.

| Variables | Purpose |
| --- | --- |
| `SIEGE_TURNSTILE_SITE_KEY`, `SIEGE_TURNSTILE_SECRET` | Cloudflare Turnstile widget keys for `siege.derptide.net`. Both are needed to enable sign-in, registration, and reset-request challenges. The secret stays on the relay. |
| `SIEGE_SMTP_HOST`, `SIEGE_SMTP_FROM`, `SIEGE_SMTP_PORT` | SMTP server, verified sender address, and STARTTLS port (defaults to 587). |
| `SIEGE_SMTP_USER`, `SIEGE_SMTP_PASSWORD` | SMTP credentials, if required by the server. Keep them out of Git and deployment ZIPs. |

Players add a recovery email after signing in and entering their current password. Verification and reset links expire after 30 minutes and can be used once. A password reset ends all active sessions for that account. With Turnstile enabled, desktop players use a one-time desktop sign-in code from their account on the website.

Confirmed duels unlock one rating per opponent. The scoreboard shows the aggregate rating. Written feedback is visible inside the recipient's account. The relay does not store gameplay chat.

If the running relay already serves versioned Atlas artwork, run `Update-CardAtlas.ps1` from Administrator PowerShell to update only the Atlas. It verifies the published release archive, stages the new artwork before replacing the page, and leaves existing relay rooms open.

On the existing Derptide Windows server, keep `Install-DerptideRelay.ps1` and `Caddyfile.siege` together and run the installer from Administrator PowerShell. It verifies the relay download, registers the relay to start with Windows, and validates the existing and new Caddy routes before reloading. Its defaults match the Gromnie server's Caddy directory and admin address.

For manual setup:

1. On the server, extract the [standalone Windows relay](https://github.com/derpymcgavn/siege-of-dereth/releases/download/v0.2.0/Siege-of-Dereth-v0.2.0-Relay-Windows-x64.zip) into its own folder. Launch `Start Relay.cmd` and check `http://127.0.0.1:8050/health`. For unattended hosting, run `SiegeRelay.exe` at startup under the server's usual service or task setup.
2. Back up the active Caddyfile, then append the [Siege site block](Caddyfile.siege). Validate and reload the complete Caddyfile using the existing Caddy executable. [Caddy reload documentation](https://caddyserver.com/docs/command-line#caddy-reload)
3. In IONOS DNS for `derptide.net`, add an **A** record with host `siege` and the same public IPv4 as the existing `ggprix` record. Caddy handles certificate issuance for the new hostname. [IONOS DNS settings](https://www.ionos.com/help/domains/general-information-about-dns-settings/managing-dns-settings-in-control-center/) · [Caddy Automatic HTTPS](https://caddyserver.com/docs/automatic-https)

```powershell
.\caddy.exe validate --config .\Caddyfile --adapter caddyfile
.\caddy.exe reload --config .\Caddyfile --adapter caddyfile
```

Check `https://siege.derptide.net/health` for `ready: true` and `relay: siege-of-dereth`, then verify `https://ggprix.derptide.net/health` for the existing racing relay. In Siege, enter `wss://siege.derptide.net/duel` in **Multiplayer → Online**, host a room, and share its invite with the second player.
