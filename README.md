# Secondary Hotkeys for HOOD

A client mod for [HOOD](https://store.steampowered.com/app/5165390/HOOD/) that gives every action a **second key**, including hotkeys from other mods.

![Setting second keys, then jumping with either one](docs/demo.gif)

## Use it

Open **Settings > KEYBINDS**. There's a new **SECOND KEY** column:

- **Click** a cell, then press a key or mouse button. Both keys work from then on.
- **Right-click** clears it. **Esc** cancels.
- **Reset to default** clears every second key and link too.

If something else already uses the key, the game asks first.

![The SECOND KEY column in Settings](docs/keybinds.png)

## Other mods

![Mod hotkeys and key links](docs/mod-hotkeys.png)

| How the mod handles its hotkey | What you do |
| --- | --- |
| It's in the game's keybind list | Set a second key there, like any other action |
| It registers an input action | It shows up by itself at the bottom of KEYBINDS, under the mod's name |
| It reads a key directly | Add a **key link**: pick the key the mod uses, then your second key |

A key link presses the first key for you, so anything else on that key reacts too. Links pause while you type in a text box.

Links work with key combos too: if a mod uses Shift+F6, hold Shift and press your second key.

<details>
<summary>Mods a second key was tested with</summary>

Better Movement & Combat, Bullet Time, Crew House, CTM Portals, Dubz Emotes, Dubz Flashlight, Dubz Freecam, Dubz Mod Menu, Dubz Third Person & Crosshairs, GamesOMG Teleport, Garage Remote, Gun Overhaul, HOOD-Builder, HOOD MOD MENU, Instant Replay & Gun Cam, Kastel Crew, Land Cruiser 79, Plate Carriers, Police and SWAT Pack, Street Hop, Street Nitro, Street Ramps, Street Shots, The Fixer, Toyota Hilux, Vlone Shirts.

The Settings column was also checked next to Better UI, Reshape UI, Better Immersion & Fixes and WAF.

</details>

**Mod authors:** you don't need to do anything. Register your hotkey with `InputMap.add_action("mymod_dance")` and it's listed as "Mymod Dance". To show a nicer name, translate that text in your mod's `lang/en.json`: `{"Mymod Dance": "Dance"}`.

## Install

**Workshop**: [subscribe](https://steamcommunity.com/sharedfiles/filedetails/?id=3864132706) once the HOOD team approves it, then turn it on in the game's MODS window.

**By hand**:

1. **Code > Download ZIP**, then extract it.
2. Copy the `secondary_hotkeys` folder into `%APPDATA%\Godot\app_userdata\HOOD\mods`.
3. Start HOOD, turn it on in **MODS**, and approve it once (it runs code).

Co-op players don't need to match. Second keys live in their own file and are taken out of the game's settings when you quit or turn the mod off.

## Limits

- One second key per action, keyboard or mouse only. No controller buttons or combos like Ctrl+K.
- Escape always means pause or cancel, so it can't be a second key.

Built for game 0.14.38, mod API 1, with no script patches. Unofficial fan mod, not affiliated with AOZ.

## License

[MIT](LICENSE)
