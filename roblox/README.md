# Skyfall maces (Roblox)

A mace PvP arena on a floating sky island at dusk, made for Roblox. It plays on
PC, phone and tablet, console and VR.

- **Swing** your mace, or get high and **slam** down: the longer the fall, the harder the hit.
- **Launch pads** and **Updraft** get you into the air. **Dash** dodges hits.
- **Shield** blocks swings from the front. Slams break it.
- **Wind burst**: a slam that hits throws you back up for another one.
- **Breach**: swings go through shields and break them.
- **Finishers** for your knockouts: Shatter, Lightning, Firework or Ghost.
- **Knight bots** fill the arena until enough people join.
- Free-for-all, with Kills and Deaths on the scoreboard.

## Open it in Roblox Studio (easiest)

1. Get **SkyfallMaces.rbxlx**: download it from the latest **Roblox checks** run on the
   repo's Actions tab (under Artifacts), or build it with `rojo build -o SkyfallMaces.rbxlx`.
   Open it in Roblox Studio (File > Open from File).
2. Press **Play** to try it, or **Test > Start** with 2+ players to test PvP.
3. To put it on Roblox: **File > Publish to Roblox**, then in **Game Settings**:
   - **Avatar**: set it to R15.
   - **Permissions**: make the game public when you are ready.
   - **Places > VR**: turn on VR support if you want headsets to join.

Everything (island, maces, shields, effects) is built by scripts, so there are
no models or images to upload.

## Controls

| Device | Swing / slam | Shield | Dash | Updraft | Gear menu |
| --- | --- | --- | --- | --- | --- |
| Keyboard and mouse | Click | F (hold) | Q | E | G or the Gear button |
| Phone / tablet | Tap, or the Swing button | Block (hold) | Dash | Up | Gear button |
| Gamepad (Xbox, PlayStation) | RT or RB | LT (hold) | B | Y | Back/View |
| VR | Trigger, or swing your right hand down fast | Left trigger (hold) | B | Y | Point at the Gear button |

Jump to slam from high up: the "SLAM READY" banner shows how far you would fall
and the most damage it could do.

## Working on the code

This is a [Rojo](https://rojo.space) project in strict Luau.

```text
src/shared   Config (all tuning numbers), Remotes, Types, SlamMath
src/server   Fighters registry, Equipment (mace + shield), Systems:
             Arena, PlayerSetup, Combat, Bots
src/client   Actions (what you can do), Controllers:
             Input, Hud, Fx, VR
```

Install the tools with [Rokit](https://github.com/rojo-rbx/rokit):

```bash
rokit install
```

Then live-sync into Studio with the Rojo plugin:

```bash
rojo serve
```

Build a place file:

```bash
rojo build -o SkyfallMaces.rbxlx
```

Checks (CI runs StyLua and Selene on every push):

```bash
stylua --check src && selene src
```

Change the feel of the game in `src/shared/Config.luau`: gravity, slam damage,
cooldowns, how many bots, and so on.

### How combat stays fair

The server decides all damage. Clients only ask to swing, slam, block, dash or
updraft; the server checks cooldowns, range, facing and real height above the
ground, and rate-limits every request. Your own client moves your character
straight away so it feels instant, and the server sends knockback back to you.
