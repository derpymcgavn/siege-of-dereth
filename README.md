# Siege of Dereth

Siege of Dereth is an Asheron's Call fan card battler built in Godot. Tap towns and landmarks for mana, send summons into 3D combat, and fit them with artifacts. Play the story campaign, practice with preset decks, or duel another player online or over LAN.

## Play on Windows

Download the Windows ZIP from [Releases](https://github.com/derpymcgavn/siege-of-dereth/releases). Extract it and run `Play/Siege of Dereth.exe`, keeping its `.pck` beside it. If your system has trouble with the Vulkan renderer, use `Play/Play with Compatibility.cmd`.

Version 0.7.0 adds account decks, shared preferences, friends, and signed-in duel chat to the 664-card catalog and 47 preset decks. [Play in a browser](https://siege.derptide.net/play/) or use the Windows client to join the same online rooms. When the website enables CAPTCHA, desktop players sign in using a one-time code generated in their website account.

## Play online

Choose **Host online** and share the friend code, or opt in to list your room under **Browse games**. Your opponent can paste the code under **Multiplayer → Online** and select **Join online**. [Create a player account or view the scoreboard and card atlas](https://siege.derptide.net/). Sign in from the game if you want both players to confirm a scoreboard result.

When both players sign in, **Chat** lets them message each other during an online duel. You can mute incoming messages, and the conversation clears when you leave. Sign in and select **Friends** in the online lobby to send and manage friend requests.

The Duel screen shows how many players are online and opens **General chat** for signed-in players. Messages show the sender’s account name and are kept in memory for the current session. The count includes each signed-in account once and counts each guest game separately.

Use **Account decks** in the Deck Builder to save a deck to your account or load a copy on another device. Decks use the cards unlocked on the device you play on. **Account settings** saves your chat and default battle sound preferences across browser and Windows.

The Windows game checks GitHub at startup and offers to download and install updates. Choose **Later** to keep playing your current build. See [the relay guide](relay/README.md) for custom relay hosting.

## Open the project

Import `project.godot` in Godot 4.7 and press **F5**. The checked-in art and resource files let the game run from the checkout. See [DAT art sources](dat-art-sources.json) for asset provenance and [the play guide](README.txt) for rules, controls, and LAN setup.

The `Windows Desktop` export preset creates an executable and its companion `.pck`. For a command-line rules check, run `godot --headless --path . --script verify_native.gd -- rules`.

## Browser build

Use the standard Godot editor and its single-threaded Web export template. With Pillow installed, run `python web/build.py --godot PATH_TO_GODOT --output PATH_TO_RELAY_WWWROOT/play`. The initial download includes the whole card catalogue, native battlefields, and the core combat models. **Load more 3D models** downloads the separate model pack for the rest of the collection. Keep the files together and serve them through the relay’s `/play/` route. A public Caddy installation also needs `/play /play/*` on its Siege reverse-proxy matcher. Desktop and browser players can share an online room when their game protocol versions match.
