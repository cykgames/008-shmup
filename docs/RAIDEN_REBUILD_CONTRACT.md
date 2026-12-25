# 008-shmup Raiden-style Rebuild — Architecture Contract (v1, 2026-12-25)

Authoritative interface document for all design/implementation workers.
Repo: `C:\Users\chunyin.kung\projects\008-shmup` (Godot 4.7.2, `gl_compatibility`).

## Hard constraints (every worker, no exceptions)

1. **Renderer stays `gl_compatibility`.** No Vulkan features, no SDFGI, no new
   projection lights beyond what exists.
2. **No new art bytes.** All sprites/textures are generated procedurally at
   runtime (pure pixel math, like `tools/gen_enemy_textures.py`) or drawn with
   `_draw()`/shader. Reuse `fx/glow.png`, `fx/shadow.png`, `fx/detail_*.png`.
3. **60 fps on a mid-range phone.** Pool everything through `PoolUtil` /
   `PoolManager`. Particle counts must not exceed current budgets. The W6
   difficulty contract still holds: no spawn interval < 1.0 s baseline for
   *grunts* (boss patterns and bombs are exempt), enemy speed <= 5.0 px/tick
   for grunts (boss bullets may be faster but must be dodgeable: <= 9 px/tick).
4. **Headless-safe.** Every new script must run under
   `godot --headless` without errors (guard autoloads with
   `get_node_or_null("/root/...")`, no texture creation in `_init` that needs
   a rendering server — build textures lazily in `_ready`).
5. **No git commands.** Workers never commit/pull/push. The parent integrates.
6. **Do not edit shared files** (listed in §Ownership) unless your task says
   you own them. Create NEW files; the parent wires them.
7. GDScript style: English comments, `class_name` for new global classes,
   tabs for indent (match repo), 4-space-free.

## Target feature set (user request)

- 500 levels (Raiden-style progression, level select, saved progress).
- Multiple firing modes / weapon system with power levels (Raiden-style).
- Many enemy types + multi-phase bosses.
- Many scenes/biomes (themes) with hazards.
- Health + lives + continue mechanics (補血補命).
- Quality/VFX uplift on top of the existing `fx/` kit.

## File layout (new files; parent owns wiring)

```
Scripts/levels/LevelDefs.gd      # class_name LevelDefs — 500-level generator (pure data)
Scripts/levels/LevelRunner.gd    # drives a level: waves -> boss -> clear; signals
Scripts/levels/SaveData.gd       # class_name SaveData — user://shmup_save.json
Scripts/weapons/WeaponDefs.gd    # class_name WeaponDefs — weapon table (pure data)
Scripts/weapons/WeaponSystem.gd  # Node, child of player; owns firing
Scripts/weapons/BulletPattern.gd # RefCounted helpers for pattern math
Scripts/enemies/EnemyBase.gd     # shared base (extends current Enemy.gd behavior)
Scripts/enemies/<type>.gd        # one file per new enemy type
Scripts/enemies/bosses/BossBase.gd
Scripts/enemies/bosses/<boss>.gd # one file per chapter boss
Scripts/pickups/PowerPickup.gd   # P / W / B / S / H / L pickups
Scripts/gui/LevelSelect.gd       # level select UI (CanvasLayer)
tools/test_levels.gd/.tscn       # headless tests per module (worker-owned)
docs/design/*.md                 # design docs (wave 1 output)
```

## Ownership map (who may edit what)

| Area | Owner |
|---|---|
| `Scripts/levels/*`, `tools/test_levels*` | worker LVL |
| `Scripts/weapons/*` | worker WPN |
| `Scripts/enemies/*` (incl. bosses) | worker ENM |
| `Scripts/pickups/*`, `Scripts/gui/LevelSelect.gd` | worker SUP |
| `Scripts/BackgroundThemes.gd`, `Scripts/BackgroundDirector.gd`, `Scripts/effects/*`, `fx/*` | worker VFX |
| `Scripts/Player.gd`, `Scenes/main.tscn`, `Scripts/gui/HUD.gd`, `Scripts/GameManager.gd`, `Scripts/WaveDirector.gd`, `project.godot`, `export_presets.cfg` | **PARENT ONLY** |

## Core interfaces (frozen — workers code against these)

### LevelDefs (pure data, deterministic)

```gdscript
class_name LevelDefs
static func level_count() -> int: return 500
static func chapter_count() -> int: return 10
static func levels_per_chapter() -> int: return 50
static func chapter_of(level: int) -> int          # 1-based level -> 1-based chapter
static func is_boss_level(level: int) -> bool      # every 10th level
static func level_config(level: int) -> Dictionary # see schema below
static func level_name(level: int) -> String
```

`level_config(level)` schema (all fields required):

```gdscript
{
  "level": int,            # 1..500
  "chapter": int,          # 1..10
  "theme": int,            # 0..9 index into BackgroundThemes.THEMES (extended to 10)
  "hazard": String,        # "" | "meteors" | "mines" | "debris" | "ice_shards" | "fire_rain"
  "waves": Array,          # 3..6 entries, each:
                           #   {"formations": [formation_dict, ...], "gap": float}
                           # formation_dict: {"enemy": String, "count": int,
                           #   "pattern": String, "entry": String, "hp_mul": float}
                           #   pattern: "line"|"vee"|"column"|"pincer"|"swarm"|"orbit"
                           #   entry: "top"|"left"|"right"|"bottom"
  "boss": String,          # "" for normal levels, boss id for boss levels
  "difficulty": float,     # 1.0 .. 5.0 monotonic-ish curve
  "spawn_interval": float, # >= 1.0 (W6 contract)
  "meteor_cap": int,       # <= 50 (W6 contract)
}
```

Determinism: same level number -> identical config on every run (use
`RandomNumberGenerator` seeded with the level number; never global `randi()`).

### WeaponDefs / WeaponSystem

```gdscript
class_name WeaponDefs
const WEAPONS := {
  "vulcan": {...}, "spread": {...}, "laser": {...},
  "homing": {...}, "plasma": {...}, "wave": {...},
}
static func weapon_ids() -> Array
static func def(id: String) -> Dictionary   # {name, desc, color, fire_interval,
                                            #  power_table: [p1..p5 shot specs]}
```

`WeaponSystem` (Node child of player, added by parent):

```gdscript
signal fired(weapon_id: String, power: int)
var weapon_id := "vulcan"
var power := 1            # 1..5
func upgrade_power() -> void          # power = min(5, power+1)
func downgrade_power() -> void        # on death: power = max(1, power-1)
func set_weapon(id: String) -> void
func try_fire() -> bool               # called by player's fire timer; spawns
                                      # bullets via PoolUtil key "bullet" or
                                      # pooled keys "bullet_laser"/"bullet_missile"
                                      # (fallback: instantiate player_bullet.tscn)
func use_bomb() -> bool               # screen-clear: damages all "enemies" group
                                      # + meteors, big VFX, returns false if none
var bombs := 3
```

Bullet contract: player bullets are `Scripts/Bullet.gd` (RigidBody2D,
`setup(pos, rot, damage)`). New bullet visuals may subclass or restyle via
`modulate`/scale; do not change `Bullet.gd` signal surface. Laser pierces:
add `var pierce := 0` to bullet via setup extension **without breaking**
existing `setup(pos, rot, dmg)` calls (optional 4th arg).

### Enemies

Every enemy script extends `Scripts/Enemy.gd` behavior contract:
- `setup(pos: Vector2, dist := 1000)` entry point (parent calls via PoolUtil).
- Adds self to groups `aim_targets`, `enemies`; removes in `_exit_tree`.
- `destroy()` spawns explosion via `PoolUtil.spawn_fx` then `PoolUtil.despawn`.
- On bullet hit: `_hp_left -= 1`, spark if alive, score + info text if dead.
- Enemy bullets (sniper/boss): spawn pooled key `"enemy_bullet"`; create
  `Scenes/enemies/enemy_bullet.tscn` + `Scripts/enemies/EnemyBullet.gd`
  (moves straight, damages player on contact via `body_entered`, despawns
  off-screen). Player collision layers must already allow this (check
  `project.godot` layers; reuse player hurt path `player.add_health(-n)`).

Boss contract (`BossBase.gd`):

```gdscript
# extends Enemy.gd; big HP bar reported to HUD via signal
signal boss_phase_changed(phase: int)
signal boss_defeated(boss_id: String)
var boss_id := ""
var max_hp := 100
func setup(pos, dist) # override; enters phase 0
# phases: array of {hp_threshold: float, pattern: Callable-ish String}
# patterns implemented in-script: "fan", "spiral", "aimed_burst",
# "wall_with_gap", "laser_sweep", "summon"
```

### Pickups

`PickUp.gd` base exists (`Scripts/pickups/PickUp.gd`). New pickups extend it:
- `PowerPickup` kinds: `"P"` (weapon power +1), `"W"` (random weapon change),
  `"B"` (bomb +1), `"S"` (shield 8 s: invulnerable), `"H"` (health +30),
  `"L"` (extra life, rare), `"E"` (energy refill).
- Each kind: distinct procedural sprite (color + glyph drawn via `_draw` or
  generated texture), gentle drift + glow halo (reuse `fx/glow.png`).
- Effect application goes through signals to the player/WeaponSystem:
  `signal collected(kind: String)` — parent wires to player.

### SaveData

```gdscript
class_name SaveData
# user://shmup_save.json
static func load_save() -> Dictionary   # {"unlocked": int, "best": {}, "lives_bonus": int}
static func save(data: Dictionary) -> void
static func is_unlocked(level: int) -> bool
static func mark_cleared(level: int, score: int) -> void
```

### Themes (worker VFX extends BackgroundThemes.THEMES to 10 entries)

Keep the 5 existing; add 5 new structurally-unique themes (unique kind
fingerprint rule from W6 test still applies — new kinds allowed, e.g.
`ice_cracks`, `lava_flow`, `bubble_columns`, `city_grid`, `hive_cells`,
`solar_flare`). Each new theme: name + layers with kinds/speeds/tints.
Procedural textures only.

## Testing contract

- Each worker writes `tools/test_<module>.gd` + `.tscn` runnable via
  `godot --headless --path . res://tools/test_<module>.tscn`, printing
  `RESULT=PASS` / `RESULT=FAIL` lines. No rendering required.
- Existing tests must keep passing: `tools/headless_test.tscn`,
  `tools/w6_polish_test.tscn` (run with `--fixed-fps 60`),
  `tools/audio_assets_test.tscn`.
- New tests assert: determinism (same seed -> same config), 500 levels
  generated, boss every 10th, W6 difficulty clamps, weapon power tables
  complete (6 weapons x 5 powers), pickup kinds complete, save round-trip.

## Integration order (parent)

1. Extend `BackgroundThemes` to 10 (VFX worker output).
2. `LevelRunner` replaces `WaveDirector` as level driver (WaveDirector kept
   for endless mode / fallback).
3. `WeaponSystem` child node on player; player's `shoot()` delegates.
4. Lives/HP/respawn/continue in `Player.gd` + `GameManager.gd`.
5. `LevelSelect` scene from main menu; progress via `SaveData`.
6. HUD: lives icons, HP bar, weapon+power, bomb count, boss HP bar.
