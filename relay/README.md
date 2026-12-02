# Siege of Dereth relay

## Host a game on Windows

Siege uses `wss://siege.derptide.net/duel` by default. Open the game, choose **Host online**, and share the eight-character friend code or the full invite. Select **List room publicly** before hosting to appear in **Browse games**. [Player accounts, the scoreboard, and the card atlas](https://siege.derptide.net/).

The optional `Relay/Host Internet Duel.cmd` in the Windows game ZIP starts a loopback relay and a temporary Cloudflare tunnel for a separate playtest. The address changes on restart. Closing the host game stops those processes. For a temporary relay on its own, pass `-RelayOnly`.

## Run a local or dedicated relay

Run `Start Relay.cmd` in the Windows package, or start the source project:

```powershell
dotnet run --project relay/SiegeRelay.csproj
```

The default endpoint is `ws://127.0.0.1:8050/duel`. Test two local clients there. The host can share either a full invite or an eight-character code if both clients use the same endpoint.

For a permanent public endpoint, run one instance behind an HTTPS reverse proxy that supports WebSockets. Route `/duel` and `/health` to the relay and enter `wss://your-domain.example/duel` in the game. The Docker image listens on port 8080. A Windows server behind a proxy can keep the default loopback binding.

```sh
docker build -f relay/Dockerfile -t siege-relay .
docker run --rm -p 127.0.0.1:8050:8080 -v siege-data:/app/data siege-relay
```

The relay holds two-player invite rooms in memory and forwards game packets. The host runs the match, and each client loads assets locally. A room ends when either player disconnects or the relay restarts.

Accounts and standings live in the server's private data folder. The official game only sends account tokens to the Derptide relay. Both signed-in players must report the same winner for a result to count, and the host still runs the rules. The scoreboard is for casual play.

See the [Derptide deployment guide](deploy/README.md) for the Caddy site block and DNS setup used for the shared relay.

## Build the hosted Card Atlas

With Pillow installed, run `python relay/atlas/build.py <capture-directory>` from the project root. The capture directory needs the Godot card capture `manifest.json` and one `<card-key>.webp` file per card. Build the Atlas before publishing the relay. The generated page and its versioned artwork are published together from `relay/wwwroot`. Keep any previously deployed art revision available while its Atlas page may still be open.
