# Secondary Hotkeys (HOOD mod)

A client mod for HOOD (Steam app 5165390, Godot 4.7, by AOZ). User-facing docs: [README.md](README.md).

## Layout

- `secondary_hotkeys/main.gd`: the keys. Second events in the InputMap, key links, saving.
- `secondary_hotkeys/panel.gd`: the UI, a child of the game's settings block. It owns no keys.
- `secondary_hotkeys/mod.json`: the manifest. Never rename the `id` or folder: players' approval is keyed to it.

## Rules that keep it working

- `seconds` and `links` are the truth. The InputMap is a copy that `sync()` repairs, because the game's rebind and reset wipe an action's other keys, and mods add actions late.
- The game saves every InputMap event to its own settings. `_exit_tree` takes ours out and saves again. Keep that, or second keys outlive the mod.
- `sync()` never replaces or removes an event that already has the right key. Better UI's free camera parks an action's events on another device and restores them only if nothing else was added; swapping ours back in cost players W/A/S/D in 1.0.0.
- The three key columns share the width the game's two had. Better UI shows Settings on a narrow laptop screen.
- No key may be on both sides of the links. That is what stops loops.
- A held link ends by asking whether the key is still down, never by waiting for the release event, which another window can swallow.
- Prefer the `hood` API and public game methods. The few private names used on the settings block (`_hover_rows`, `_refresh_bind_rows`) are optional: the mod still works without them.
- Keep `kind: client`. No script patches.

## The game's code is the spec

Extract the scripts from `HOOD.pck` into a git-ignored `reference/` folder and read them first. Never commit them. Most relevant, under `scripts/`: `ui/settings_block.gd`, `autoload/game_config.gd` (binds), `modding/api/ui.gd`, `autoload/mod_loader.gd`.

## Test in the game

Back up `settings.cfg` and `mods.cfg` in the user data folder first: rebinding tests write to them. Then check:

1. Set, press, right-click clear, Esc, the ALREADY BOUND card, Reset to default.
2. Rebind a main key: the second key stays. Rebind it to the second key: the second key goes.
3. Better UI: Settings on its laptop, and `_capture_controls()` / `_release_controls()` in its `build_camera.gd` with a second key on Move forward.
4. A mod with an input action, one that reads a raw key (through a link), and one loaded from a zip.
5. Restart: keys are back. Quit: `settings.cfg` has no second keys.
6. Turn the mod off and on in MODS while the game runs.

Workshop publishing is public. Ask the maintainer first.
