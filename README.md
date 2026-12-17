<p align="center"><img src="build/icon.png" width="120" alt=""></p>

# Skyfall maces

A 3D mace PvP arena on a floating sky island at sunset. Get high on launch pads
or an updraft, then slam down: the longer the fall, the harder the hit.

- **Duel** a bot (Squire, Knight, Warlord) or try to survive the unkillable **Immortal**.
- **Ladder**: beat five bots in a row.
- **2 players** on one screen (split screen, keyboard or touch).
- **Online**: fight a friend on another computer or phone.
- **Wind burst** and **Breach** maces, shields, dash, finishing effects.

## Play

| How | What to do |
| --- | --- |
| **In a browser** | Play at **https://alexanderle00-crypto.github.io/skyfall-maces/**, or download `index.html` and double-click it. |
| **Windows** | From [Releases](../../releases), download `SkyfallMaces-…-portable.exe` and run it. No install. Or use the Setup installer. |
| **Mac** | Download the `.dmg` from Releases. The app isn't signed, so the first time: right-click it, choose **Open**, then **Open** again. |
| **Linux** | Download the `.AppImage`, make it executable, run it. |
| **Roblox** | See [`roblox/`](roblox). Open the place file in Roblox Studio. |

Windows may show "Windows protected your PC" because the app isn't signed:
choose **More info**, then **Run anyway**.

### Online

1. Both players open the game (any version above, even different ones) and pick **Online**.
2. One presses **Create match** and tells the other the 4-letter code.
3. The other types it and presses **Join**. The match starts when you're both in.

It needs internet. The free PeerJS server introduces the two players, then the
game data goes straight between them. On a few school, office or hotel networks
direct links are blocked; it then tries a relay, and if that fails too, try
other Wi-Fi or mobile data.

### Controls

**Keyboard:** WASD move · Space jump · J or click swing · E updraft · Shift dash ·
hold F or right-click block · drag to look · L lock on · Esc pause.
Jump high and swing on the way down to slam.

**2 players:** Player 1 uses WASD, Space, J, E, left Shift, F. Player 2 uses the
arrows, Enter, period, ', right Shift, /.

**Touch:** on-screen controls appear on phones and tablets.

## Build it yourself

You need [Node.js](https://nodejs.org) 20 or newer.

```bash
npm install
```

Run the desktop app:

```bash
npm start
```

Build installers for your system into `dist/`:

```bash
npm run dist
```

GitHub Actions builds every system whenever the game changes on `main`, and puts
the apps on the release for the version in `package.json`. Raise that version
to start a new release.

The **Web version** workflow publishes `index.html` to GitHub Pages. Turn it on
once in **Settings > Pages > Source: GitHub Actions**.

## Files

```text
index.html          the whole game (three.js and PeerJS are built in)
electron/main.js    desktop app window
build/icon.png      app icon
roblox/             Roblox version (Rojo project, strict Luau)
```

See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for the libraries used.
