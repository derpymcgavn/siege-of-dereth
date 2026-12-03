# Siege of Dereth

Siege of Dereth is an Asheron's Call fan card battler built in Godot. Tap towns and landmarks for mana, send summons into 3D combat, and fit them with artifacts. Play the story campaign, practice with preset decks, or duel another player online or over LAN.

## Play on Windows

Download the Windows ZIP from [Releases](https://github.com/derpymcgavn/siege-of-dereth/releases). Extract it and run `Play/Siege of Dereth.exe`, keeping its `.pck` beside it. If your system has trouble with the Vulkan renderer, use `Play/Play with Compatibility.cmd`.

Version 0.6.0 includes 664 cards and 47 preset decks. The update adds Dereth alchemy and Chorizite, rebalances Olthoi Hive and Golem Sanctum, and lets player healing exceed the starting 20 health. [Play in a browser](https://siege.derptide.net/play/) or use the Windows client to join the same online rooms. When the website enables CAPTCHA, desktop players sign in using a one-time code generated in their website account.

## Play online

Choose **Host online** and share the friend code, or opt in to list your room under **Browse games**. Your opponent can paste the code under **Multiplayer → Online** and select **Join online**. [Create a player account or view the scoreboard and card atlas](https://siege.derptide.net/). Sign in from the game if you want both players to confirm a scoreboard result.

The Windows game checks GitHub at startup and offers to download and install updates. Choose **Later** to keep playing your current build. See [the relay guide](relay/README.md) for custom relay hosting.

## Open the project

Import `project.godot` in Godot 4.7 and press **F5**. The checked-in art and resource files let the game run from the checkout. See [DAT art sources](dat-art-sources.json) for asset provenance and [the play guide](README.txt) for rules, controls, and LAN setup.

The `Windows Desktop` export preset creates an executable and its companion `.pck`. For a command-line rules check, run `godot --headless --path . --script verify_native.gd -- rules`.

## Browser build

Use the standard Godot editor and its single-threaded Web export template. With Pillow installed, run `python web/build.py --godot PATH_TO_GODOT --output PATH_TO_RELAY_WWWROOT/play`. The initial download includes the whole card catalogue, native battlefields, and the core combat models. **Load more 3D models** downloads the separate model pack for the rest of the collection. Keep the files together and serve them through the relay’s `/play/` route. A public Caddy installation also needs `/play /play/*` on its Siege reverse-proxy matcher. Desktop and browser players can share an online room when their game protocol versions match.
