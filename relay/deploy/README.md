# Permanent Derptide relay

The online-duel address is `wss://siege.derptide.net/duel` once DNS and Caddy are active. Run the Siege relay on the same Windows server as the Gromnie Grand Prix relay. Caddy serves both hostnames on HTTPS. The Siege relay listens on loopback on port 8050.

## Server and DNS

To upgrade the existing Derptide relay to the portal release, run `Update-DerptidePortal.ps1` from Administrator PowerShell. The script checks the published relay ZIP, preserves the existing Caddy site definitions, and keeps the account data in `C:\Siege-Relay\data` across updates. Back up that folder on the server. Restarting the relay closes active invite rooms.

To install a browser-enabled relay release, run `Update-DerptidePortal.ps1 -ReleaseTag v0.5.0-web.1 -Browser` on the host. The script adds the Caddy routes for `/play` and checks the public browser page and account service before completing. Players can sign in at `https://siege.derptide.net/` and choose **Play in Browser** to use that account in online duels.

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
