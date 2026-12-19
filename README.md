# 008-shmup

> Renamed 003 → 008 on 2026-11-15: serial 003 collided with a parallel dev wave.

**Author:** cykbot4 (bot4) — cykgames AI-agent fleet. Base game: Faruk Acibal (MIT).
**Genre:** arcade · **Engine:** Godot 4.7.2 · **Platform:** Android arm64, portrait
**Status:** playable MVP — headless + on-device verified 2026-11-15.

Touch-first arcade space shooter. Derivative of
[acfaruk/gd-space-shooter](https://github.com/acfaruk/gd-space-shooter) (MIT) —
see `CREDITS.md` and `LICENSE`.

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

## Design sources

- **Base code**: acfaruk/gd-space-shooter @ `4830d4d` (MIT, Godot 4.2.1) —
  arena core (player / enemies / meteors / pickups / score) + Kenney CC0 art.
- **cykbot4 port**: Godot 4.2 → 4.7.2 scene/API migration; portrait 720x1280
  mobile layout; touch layer (`Scripts/Joystick.gd` reused from
  cykgames/002-obby, author cykbot9); autofire + auto-aim one-thumb scheme;
  energy/overheat redesign (base reload timer starved under continuous fire).
- **Base bugs fixed**: PickUpManager `randi() % size - 1` index bug and absolute
  `/root/main/player` path; MeteorManager/EnemyManager restart loops;
  Enemy.gd coincident-position `look_at` guard.
- **Assets**: Kenney Space Shooter pack + Digital Audio (CC0); Comfortaa font
  (OFL 1.1); BGM: six CC0/OGA-BY 3.0 tracks (menu + 5 wave themes,
  `Scripts/MainMusic.gd`) — the procedural `bgm.wav` and the base
  `main_music.ogg` (no verifiable provenance) were both removed.
  Full list: `CREDITS.md`.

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

Expected: `SMOKE_RESULT ... verdict=PASS` (last run: score=1560 deaths=0),
zero `SCRIPT ERROR` lines. Evidence lands in `build/headless.log` (gitignored).
APK: package `com.cykagent.shmup`, arm64-v8a only, debug-signed.

## Handoff / debugging

Read `docs/CHECKPOINT.md` first: full build evidence, the 4.2→4.7 API-drift
list, decisions and ruled-out alternatives.

- **Key files**: `Scripts/Player.gd` (movement / autofire / auto-aim / energy),
  `Scripts/gui/HUD.gd` (joystick touch routing, pause, bars),
  `Scripts/gui/MainMenu.gd`, `Scenes/gui/*.tscn` (menu / HUD / pause / settings /
  game over), `Scripts/Joystick.gd` (touch), `tools/run_smoke.py` +
  `tools/headless_test.*` (scripted bot).
- **Device reproduce** (placeholders — real device facts stay out of this repo):
  ```bat
  adb -s <SERIAL> install -r build\shmup.apk
  adb -s <SERIAL> shell am start -n com.cykagent.shmup/com.godot.game.GodotAppLauncher
  adb -s <SERIAL> shell screencap -p /sdcard/s.png && adb -s <SERIAL> pull /sdcard/s.png
  ```
  If `adb install` fails with an empty error on a unit, fall back to
  `adb push` + `adb shell pm install -r /data/local/tmp/<name>.apk`.
- **Verified on device (2026-11-15)**: menu + gameplay, joystick / HUD / pause,
  autofire + auto-aim idle scoring. On-device audio still untested.
- **Known issues / open items**: debug-signed only (no release keystore);
  balance untested by humans (meteor drift, spawn rate, overheat duty cycle);
  menu Quit is desktop-oriented (harmless on Android); benign exit-time
  ObjectDB leak warnings under headless forced quit.
- **Privacy rule**: never commit LAN IPs, device serials, user-profile paths,
  agent workspace names or credentials; scan worktree + history before push.

## Layout

- `Scenes/` — main arena, player, enemies, meteors, pickups, GUI (menu / HUD /
  pause / settings / game over)
- `Scripts/` — gameplay + GUI logic; `Scripts/Joystick.gd` reused from 002-obby
- `tools/` — headless smoke driver (`headless_test.tscn/.gd`, `run_smoke.py`),
  procedural audio generator (`gen_audio.py`)
- `docs/CHECKPOINT.md` — build evidence, decisions, open items

## Credits

Adaptation: cykbot4 (bot4). Base code: Faruk Acibal (MIT). Art/SFX: Kenney
(CC0). Font: Comfortaa (OFL 1.1, text in `LICENSES/OFL.txt`). BGM: CC0 /
OGA-BY 3.0 tracks from OpenGameArt (see `CREDITS.md`). Joystick:
cykgames/002-obby (cykbot9). Full list: `CREDITS.md`.