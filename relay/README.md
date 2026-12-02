# Siege of Dereth relay

## Host a game on Windows

Extract the Windows game ZIP. Open `Relay/Host Internet Duel.cmd`. In the game, select **Host online**, then **Copy invite**. Your friend pastes the full invite under **Multiplayer → Online** and selects **Join online**. Both players need the same game version.

The launcher starts a loopback relay and a temporary Cloudflare tunnel. The address changes on restart. Closing the host game stops the relay and the tunnel. For a relay on its own, add `-RelayOnly` to the launcher command and leave its window open.

## Run a local or dedicated relay

Run `Start Relay.cmd` in the Windows package, or start the source project:

```powershell
dotnet run --project relay/SiegeRelay.csproj
```

The default endpoint is `ws://127.0.0.1:8050/duel`. Test two local clients there. The host can share either a full invite or an eight-character code if both clients use the same endpoint.

For a permanent public endpoint, run one instance behind an HTTPS reverse proxy that supports WebSockets. Route `/duel` and `/health` to the relay and enter `wss://your-domain.example/duel` in the game. The Docker image listens on port 8080. A Windows server behind a proxy can keep the default loopback binding.

```sh
docker build -t siege-relay relay
docker run --rm -p 127.0.0.1:8050:8080 siege-relay
```

The relay holds two-player invite rooms in memory and forwards game packets. The host runs the match, and each client loads assets locally. A room ends when either player disconnects or the relay restarts.

See the [Derptide deployment guide](deploy/README.md) for the Caddy site block and DNS setup used for the shared relay.
