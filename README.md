# 008-shmup

> Renamed 003 → 008 on 2026-11-15: serial 003 collided with a parallel dev wave.

Touch-first arcade space shooter (Godot 4.7.2, portrait, Android arm64).
Derivative of [acfaruk/gd-space-shooter](https://github.com/acfaruk/gd-space-shooter)
(MIT) — see `CREDITS.md` and `LICENSE`.

**Status: prototype / playable MVP** (headless-verified; on-device check pending).

## Gameplay

Top-down arena shooter: survive drifting meteors and homing enemies, collect
health/energy pills, rack up score.

## Controls (mobile-first)

- **Left virtual joystick** (bottom-left): move. The finger is tracked anywhere
  on screen once grabbed (002-obby proven scheme).
- **Autofire: always ON** — no fire button.
- **Auto-aim**: the ship automatically faces the nearest hostile (enemy or
  meteor) within 1600 px; with no target it keeps its heading. Chosen over a
  second aim-stick as the simplest reliable one-thumb scheme.
- **Energy / overheat**: each shot costs 5 energy; at 0 the weapon locks until
  the reload cycle refills it (~2.4 s), then autofire resumes.
- **Pause**: `II` button top-right (Esc on desktop). Menu: Play / Settings
  (music + sfx volume) / Quit. Game over: Restart / Quit.
- No mouse-look or keyboard movement paths remain.

## Build & test

Requires Godot 4.7.2 (console exe) and, for APK export, the Android SDK +
export templates configured in the Godot editor settings.

```bat
:: set GODOT_BIN to your Godot 4.7.2 console executable, e.g.
:: set GODOT_BIN=%USERPROFILE%\tools\godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe

%GODOT_BIN% --headless --path . --import
python tools\run_smoke.py            :: 62 s scripted bot, gates score>0 + no script errors
%GODOT_BIN% --headless --path . --export-debug "Android" build/shmup.apk
```

Smoke evidence lands in `build/headless.log` (gitignored). APK: package
`com.cykagent.shmup`, arm64-v8a only, debug-signed.

## Layout

- `Scenes/` — main arena, player, enemies, meteors, pickups, GUI (menu / HUD /
  pause / settings / game over)
- `Scripts/` — gameplay + GUI logic; `Scripts/Joystick.gd` reused from 002-obby
- `tools/` — headless smoke driver (`headless_test.tscn/.gd`, `run_smoke.py`),
  procedural audio generator (`gen_audio.py`)
- `docs/CHECKPOINT.md` — build evidence, decisions, open items

## Credits

Code: Faruk Acibal (MIT). Art/SFX: Kenney (CC0). Font: Comfortaa (OFL 1.1,
text in `LICENSES/OFL.txt`). BGM: procedural (this project). Full list:
`CREDITS.md`.