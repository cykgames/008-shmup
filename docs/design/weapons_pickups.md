# Weapons / Pickups / Lives / VFX — Design Spec (v1, 2026-12-25)

Worker: design_wpn_03. Scope: weapon system (6 weapons x 5 power levels),
pickups, lives/health/continue, VFX uplift, energy/overheat costs.
All numbers below are exact and final. Renderer `gl_compatibility`, no new
art bytes, everything pools through `PoolUtil` / `PoolManager`
(`fx_particle_budget = 900`).

Source facts this design builds on (verified in repo):

- `Scripts/Player.gd`: HP 100, energy 100, `fire_interval = 0.2`, current
  shot cost 5 energy, overheat when energy < cost, reload = +1 energy per
  physics frame (60/s) started by `energy_timer` on the consume edge
  (1 s idle delay). Meteor crash damage = `floor(lerp(0, 30, crash_velocity * mass))`.
- `Scripts/Bullet.gd`: RigidBody2D, `speed = 10.0` px/tick (600 px/s),
  `setup(pos, rot, dist)`, pooled, despawn on hit/timeout. Contract allows an
  optional 4th arg (`damage`) and `var pierce := 0` without breaking callers.
- `Scripts/Enemy.gd`: currently `_hp_left -= 1` per bullet hit; grunt `hp = 1`,
  `points = 10`. This design moves enemies to an HP scale (see §1.7).
- `fx/glow_fx.gd`: `GlowFx.halo2d(color, size_px)` = additive `fx/glow.png`
  sprite (the shared 2D glow treatment), `GlowFx.blob_shadow_2d`, cached mats.
- `fx/VisualFx.gd`: autoload, `VisualFx.flash(color, strength, decay)`,
  adaptive quality (full/lite/off), headless no-op.
- `Scripts/ScreenShake.gd`: trauma shake, `request(amount)` clamped to 26,
  budget 45/s.
- `Scripts/pickups/PickUp.gd`: pooled StaticBody2D base, `glow_color` export,
  `pickup_specific(player)` hook, `signal`-free (parent wires `collected`).
- `Scripts/PickUpManager.gd`: ambient drop every 4 s near player.
- `Scripts/fx/MuzzleFlash.gd`: pooled, `setup(pos, rot)`, 0.14 s lifetime.

---

## 1. Weapons

### 1.1 Structure

`WeaponDefs.WEAPONS` (per contract) — each entry:

```gdscript
"id": {"name": String, "desc": String, "color": Color,
       "fire_interval": float,          # base cadence (P1)
       "energy_cost": [c1..c5],         # energy per volley, per power
       "power_table": [ {shots, damage, interval, speed, spread_deg,
                         pierce, aoe_radius, range_px, turn_dps, ...} x5 ]}
```

`WeaponSystem.try_fire()` is called by the player's fire timer; the player's
own `fire_interval` export is replaced by the active weapon's per-level
`interval`. Bullets spawn via `PoolUtil.spawn(self, "bullet", bullet_scene)`
(laser/missile may use pooled keys `"bullet_laser"` / `"bullet_missile"` with
`player_bullet.tscn` fallback, per contract).

### 1.2 Damage scale (migration note for parent)

`Enemy.gd` moves from "1 HP per hit" to integer HP:

| Tier | HP | Notes |
|---|---|---|
| grunt | 6–15 | dies to 1–3 vulcan P1 hits |
| weave/hold variant | 10–20 | |
| elite/tank | 60–150 | spark burst on non-lethal hits (existing) |
| boss (BossBase) | 400 (L10) … 1200 (L500) | `max_hp` scales with level |

Bullet carries `damage` (optional 4th arg of `setup`); `Enemy.gd` hit handler
becomes `_hp_left -= bullet.damage` (default 1 when arg omitted — keeps every
existing call site working). Meteor HP: small 8, big 25.

### 1.3 Per-weapon shot specs

Speeds are px/s (px/tick at 60 fps in parentheses). "Spread" = total fan
angle; side shots are symmetric around the aim axis. Muzzle offsets: side
shots spawn at the listed lateral offset from the nose.

#### Vulcan — fast forward stream (reliable single-target)

| P | Shots | Dmg/shot | Interval | Speed | Spread | Lateral offsets (px) | Energy | DPS |
|---|---|---|---|---|---|---|---|---|
| 1 | 1 | 7 | 0.100 s | 900 (15.0) | 0° | 0 | 2 | 70.0 |
| 2 | 2 | 5 | 0.100 s | 900 (15.0) | 0° | ±5 | 3 | 100.0 |
| 3 | 3 | 5 | 0.110 s | 900 (15.0) | 0° | 0, ±9 | 3 | 136.4 |
| 4 | 4 | 5 | 0.120 s | 950 (15.8) | 0° | ±5, ±13 | 4 | 166.7 |
| 5 | 5 | 5 | 0.125 s | 950 (15.8) | 0° | 0, ±9, ±18 | 5 | 200.0 |

Special: none (pure stream). Cadence slows slightly with power so the volley
reads as heavier, not faster.

#### Spread — fan (coverage, close-range)

| P | Shots | Dmg/shot | Interval | Speed | Spread | Energy | DPS |
|---|---|---|---|---|---|---|---|
| 1 | 3 | 4 | 0.160 s | 780 (13.0) | 16° (−8/0/+8) | 3 | 75.0 |
| 2 | 5 | 3 | 0.150 s | 780 (13.0) | 28° (−14/−7/0/+7/+14) | 4 | 100.0 |
| 3 | 7 | 3 | 0.155 s | 780 (13.0) | 36° (step 6°) | 5 | 135.5 |
| 4 | 9 | 3 | 0.160 s | 800 (13.3) | 44° (step 5.5°) | 6 | 168.8 |
| 5 | 11 | 3 | 0.165 s | 800 (13.3) | 52° (step 5.2°) | 7 | 200.0 |

Special: none. Low per-shot damage; DPS assumes most shots connect at close
range — at long range effective DPS drops (trade-off vs vulcan/laser).

#### Laser — piercing beam (column pierce, energy-hungry)

| P | Beams | Dmg/beam | Interval | Speed | Lateral offsets (px) | Pierce (enemies) | Energy | DPS |
|---|---|---|---|---|---|---|---|---|
| 1 | 1 | 8 | 0.120 s | 1400 (23.3) | 0 | 1 | 2 | 66.7 |
| 2 | 1 | 12 | 0.120 s | 1400 (23.3) | 0 | 2 | 3 | 100.0 |
| 3 | 2 | 8 | 0.120 s | 1400 (23.3) | ±6 | 2 | 4 | 133.3 |
| 4 | 2 | 10 | 0.120 s | 1400 (23.3) | ±6 | 3 | 5 | 166.7 |
| 5 | 3 | 8 | 0.120 s | 1400 (23.3) | 0, ±10 | 4 | 6 | 200.0 |

Special: beam is a stretched additive glow quad (not a dot). On each enemy
hit, `pierce -= 1`; despawn at 0. Implementation: `var pierce := 0` on the
bullet, set via optional 4th arg; hit handler decrements instead of
despawning while `pierce > 0` (per-enemy re-hit guard: store last-hit body
id, ignore the same body twice).

#### Homing — seeking missiles (convenience, target-dependent)

| P | Missiles | Dmg | Interval | Speed (start→max) | Turn rate | Energy | DPS |
|---|---|---|---|---|---|---|---|
| 1 | 1 | 14 | 0.220 s | 520→760 (8.7→12.7) | 200°/s | 4 | 63.6 |
| 2 | 2 | 11 | 0.220 s | 520→760 | 240°/s | 5 | 100.0 |
| 3 | 3 | 10 | 0.220 s | 520→760 | 280°/s | 6 | 136.4 |
| 4 | 4 | 9 | 0.215 s | 540→780 | 320°/s | 7 | 167.4 |
| 5 | 6 | 7 | 0.210 s | 540→780 | 360°/s | 8 | 200.0 |

Special: launch straight forward, then steer toward nearest `aim_targets`
member within 900 px (reuse the player's auto-aim scan, capped at 1 scan per
volley). Accelerate +240 px/s² up to max. If no target: fly straight 0.4 s,
then despawn. Multi-shot launch offsets: volley k fires missiles at
lateral offsets ±8, ±16, ±24 px with a ±0.03 s stagger (spread the seek
locks). Missiles are pooled key `"bullet_missile"` (fallback
`player_bullet.tscn` restyled).

#### Plasma — slow AoE orbs (crowd control)

| P | Orbs | Dmg direct | Interval | Speed | AoE radius | AoE dmg (50%) | Energy | DPS (direct) |
|---|---|---|---|---|---|---|---|---|
| 1 | 1 | 22 | 0.340 s | 380 (6.3) | 48 px | 11 | 5 | 64.7 |
| 2 | 2 | 17 | 0.340 s | 380 (6.3) | 54 px | 8 | 6 | 100.0 |
| 3 | 3 | 15 | 0.335 s | 380 (6.3) | 60 px | 7 | 7 | 134.3 |
| 4 | 3 | 19 | 0.340 s | 400 (6.7) | 66 px | 9 | 8 | 167.6 |
| 5 | 4 | 17 | 0.340 s | 400 (6.7) | 72 px | 8 | 9 | 200.0 |

Special: orb detonates on first enemy contact, on 1.6 s fuse, or off-screen.
Detonation = distance check over `enemies` + meteor groups (≤ 40 nodes, no
spatial hash needed), radial impulse 120 px/s on survivors (cosmetic
knockback via `linear_velocity`, clamped by existing damp). AoE damage does
not chain. Orb visual pulses (scale 1.0→1.15, 6 Hz).

#### Wave — close flame (infinite pierce, short range)

| P | Flames | Dmg | Interval | Speed (start→0) | Range | Energy | DPS |
|---|---|---|---|---|---|---|---|
| 1 | 1 | 6 | 0.090 s | 700→0 | 180 px | 2 | 66.7 |
| 2 | 2 | 5 | 0.100 s | 700→0 | 200 px | 3 | 100.0 |
| 3 | 3 | 5 | 0.110 s | 700→0 | 220 px | 4 | 136.4 |
| 4 | 4 | 5 | 0.120 s | 700→0 | 240 px | 5 | 166.7 |
| 5 | 5 | 5 | 0.125 s | 700→0 | 260 px | 6 | 200.0 |

Special: flame decelerates linearly to 0 over its range, then fades 0.15 s.
Pierces everything within range but hits each enemy at most once per flame
(per-flame `Dictionary` of hit body ids, cleared on despawn). Lateral
offsets: 0, ±8, ±16, ±24, ±32 px (P1..P5). Flame = stretched glow quad +
alpha flicker (no particles — budget).

### 1.4 DPS balance table (direct damage, all shots connecting)

| Power | Vulcan | Spread | Laser | Homing | Plasma | Wave |
|---|---|---|---|---|---|---|
| 1 | 70.0 | 75.0 | 66.7 | 63.6 | 64.7 | 66.7 |
| 2 | 100.0 | 100.0 | 100.0 | 100.0 | 100.0 | 100.0 |
| 3 | 136.4 | 135.5 | 133.3 | 136.4 | 134.3 | 136.4 |
| 4 | 166.7 | 168.8 | 166.7 | 167.4 | 167.6 | 166.7 |
| 5 | 200.0 | 200.0 | 200.0 | 200.0 | 200.0 | 200.0 |

Balance intent: every weapon lands within ±9% of its row at every power.
Differentiation is qualitative, not raw DPS: vulcan = always-on reliability;
spread = wide coverage / weak at range; laser = pierce columns, highest
energy draw; homing = zero-aim convenience, weak vs fast movers; plasma =
AoE + knockback, slow cadence; wave = max close-range, dies at distance.

### 1.5 Bullet visuals (all via existing `fx/glow.png`, additive)

Shared treatment: each bullet is a `Sprite2D` with `fx/glow.png`,
`CanvasItemMaterial` blend-add (reuse `GlowFx._mat2d_get()` pattern), tinted
by `modulate`, plus one `GlowFx.halo2d(color, halo_px)` child for the soft
halo. No new textures, no per-bullet particles.

| Weapon | Core color | Core size (px) | Halo (glow.png, additive) | Trail treatment |
|---|---|---|---|---|
| vulcan | `#FFD24A` amber | 4×12 capsule (glow.png scaled) | 10 px, alpha 0.55 | none (speed reads) |
| spread | `#7FD4FF` cyan | 5×5 dot | 12 px, alpha 0.5 | none |
| laser | `#B26BFF` violet core + white 2 px center stripe | 6×46 stretched quad | 14 px, alpha 0.6 | motion-stretch: scale.y ×(1 + speed/2000) |
| homing | `#FF8A3D` orange | 5×10 | 12 px, alpha 0.55 | 2nd halo child at −8 px local-y, alpha 0.25 (fake trail, zero particles) |
| plasma | `#58FF9B` green | 12 px orb | 26 px, alpha 0.45, pulse ±15% @6 Hz | none |
| wave | `#FF5C5C` red-orange | 14×30 stretched quad | 20 px, alpha 0.4 | alpha flicker 0.75↔1.0 @30 Hz while alive |

Muzzle flash: reuse pooled `muzzle_flash` for all weapons; `MuzzleFlash.setup`
gains an optional 3rd arg `color := Color(1.0, 0.86, 0.55)` applied to
`flash_quad.modulate` (vulcan amber, spread cyan, laser violet, homing orange,
plasma green, wave red-orange). Laser muzzle = 0.06 s beam stub (scale.y 0.5);
wave muzzle = wide low-alpha puff (scale.x ×1.8, alpha ×0.6).

### 1.6 Firing integration

- Player keeps autofire; `WeaponSystem` owns cadence. `Player.shoot()`
  delegates to `WeaponSystem.try_fire()`; on success the player applies the
  weapon's energy cost (replacing the hardcoded 5) and spawns the muzzle FX.
- Auto-aim unchanged (nearest `aim_targets` within 1600 px); homing reuses
  the same scan result.
- `WeaponSystem.use_bomb()`: damages every `enemies` group member 60 and
  every meteor 40 (kills regardless of remaining HP if ≤ that), plus §4.1 VFX.
  Returns false (no bomb spent) when no hostile targets exist.

### 1.7 Enemy HP migration

`Enemy.gd`: `hp` export stays; grunt scenes set `hp = 6..15`, elites
`60..150`. Hit handler: `_hp_left -= damage` (damage defaults to 1). Score
`points` unchanged (10 base). This keeps the existing spark/explosion/info
flow identical.

---

## 2. Pickups

### 2.1 Kinds, weights, effects

Base class `Scripts/pickups/PickUp.gd` (pooled, `glow_color`, `pickup_specific`).
New kinds extend it; each emits `signal collected(kind: String)` — parent
wires to player/WeaponSystem.

| Kind | Name | Drop weight | Effect | Cap / rule |
|---|---|---|---|---|
| P | Power | 30 | weapon power +1 | max 5; at 5 converts to +500 score |
| W | Weapon | 12 | random *other* weapon (uniform over the 5 non-current ids), power kept | — |
| B | Bomb | 14 | bombs +1 | max 5; at 5 converts to +500 score |
| S | Shield | 8 | invulnerable 8 s, visual ring (§2.3) | refreshes duration, no stack |
| H | Health | 20 | HP +30 (existing `HealthPickup`) | clamp 0..100 |
| L | Life | 1 | extra life +1 | very rare; see §2.2 sources |
| E | Energy | 15 | energy refill to 100 (existing `EnergyPickUp`) | clears overheat |

### 2.2 Drop sources

1. **Enemy kill**: 8% chance per kill, roll on the §2.1 weight table
   (L included at weight 1 → ~0.08% per kill, genuinely rare).
2. **Boss kill**: guaranteed 3 drops at the boss position (triangular
   spread ±40 px):
   - slot 1: P (or W if power == 5);
   - slot 2: B (or H if bombs == 5);
   - slot 3: weighted {H 40, S 25, E 25, **L 10**} — the main L source.
3. **Wave clear bonus**: 1 drop, weighted {H 35, E 35, P 20, B 10}.
4. **Ambient timer** (existing `PickUpManager`, every 4 s near player):
   §2.1 table **excluding L** (weight renormalized to 99).

### 2.3 Visual spec (procedural, `_draw` + existing glow)

Each pickup node (24×24 px collision box):

- **Body**: 22×22 px rounded square, corner radius 5 px, drawn in `_draw()`:
  fill = kind color, 2 px border = kind color darkened ×0.55, subtle top
  highlight line (alpha 0.35 white, 2 px, inset 3 px).
- **Glyph**: kind letter drawn with `_draw()` `draw_string()` using the
  default theme font, size 14, white, centered (offset +1 px y for optical
  centering). Letters: `P W B S H L E`.
- **Halo**: `GlowFx.halo2d(glow_color, 40)` child behind the body, additive,
  alpha pulses 0.35↔0.60 at 1.2 Hz (sin).
- **Motion**: gentle bob ±3 px at 2 Hz (vertical, local); no rotation.
- **Lifetime**: existing `life_timer` 10 s; last 2 s blink (alpha 1↔0.2 @4 Hz)
  before despawn.
- **Shield ring (S effect on player)**: additive `glow.png` ring — two
  stacked halo sprites (outer 64 px alpha 0.35, inner 52 px alpha 0.55),
  color `#AEE9FF`, rotating slowly (20°/s) + 1 Hz alpha pulse; player sprite
  alpha modulated 0.75 while active. Last 1.5 s: blink at 6 Hz as expiry cue.

Kind colors (also the `glow_color`):

| Kind | Color |
|---|---|
| P | `#FFC93C` gold |
| W | `#6FC3FF` blue |
| B | `#FF6B5E` red |
| S | `#AEE9FF` ice |
| H | `#6BFF8E` green |
| L | `#FF9BE8` pink |
| E | `#5CFFD2` teal |

Collect feedback: `VisualFx.flash(kind_color, 0.18, 6.0)` (subtle), existing
collect jingle, pooled `info_text` showing the effect (e.g. "+30HP", "POWER UP").

---

## 3. Lives / Health / Continue

### 3.1 Core rules

- Start: **3 lives, 100 HP**, 3 bombs, power 1, weapon vulcan.
- Damage per source (applied via existing `add_health(-n)`):

| Source | Damage |
|---|---|
| enemy bullet (sniper/boss bullet) | −10 |
| enemy body contact (grunt) | −15 |
| meteor contact | −10..−25 (existing crash formula `floor(lerp(0, 30, crash_velocity * mass))`, clamped into [10, 25] when > 0; graze = 0 stays 0) |
| boss body contact | −25 |
| boss bullet | −15 |

- **HP 0** → lose 1 life (same path as death).
- **Fatal contact** → lose 1 life immediately regardless of HP: boss body
  contact, or meteor_big body contact. (Grunt/meteor-small contact only
  damages, never instakills.)
- **Respawn**: bottom-center of screen, HP reset to 100, energy reset to 100,
  **3 s blink invulnerability** (sprite alpha 1↔0.15 @8 Hz, no collision
  damage taken; bullets pass through), weapon **power −1 (min 1)**, weapon
  id kept, **bombs kept**. 0.5 s spawn-in pause (no fire) then autofire.
- **0 lives** → game over screen:
  - **Continue**: retry the *same level*, lives reset to 3, **score kept**,
    power reset to 1, bombs reset to 3, HP/energy full. Unlimited continues.
  - **Quit**: back to level select; score submitted to best-score as usual.

### 3.2 Extra lives

- Score thresholds: **+1 life every 100,000 points** (100k, 200k, 300k, …).
  Tracked as `next_extra_life = 100000`; on crossing, +1 life (cap 5 shown in
  HUD, internal cap 9), `next_extra_life += 100000`, HUD life icon pops
  (scale 1.4→1.0 over 0.2 s) + `VisualFx.flash(#FF9BE8, 0.25, 5.0)`.
- Rare **L pickup** (§2): +1 life, same cap.

### 3.3 HUD additions

Layout (portrait, safe-area aware; all procedural — no new art):

- **Lives icons** — top-left, below score: up to 5 mini ship glyphs
  (12×12 px, drawn as a 2-triangle ship silhouette in `_draw`, color
  `#9BE8FF`), 16 px spacing; beyond 5 show "×N".
- **HP bar** — top-left under lives: 120×8 px, border 1 px `#FFFFFF` alpha
  0.6; fill color green `#6BFF8E` (>50), amber `#FFD24A` (26–50), red
  `#FF5C5C` (≤25, pulses 2 Hz). Damage flash: white 0.1 s overlay on hit.
- **Weapon icon + power pips** — top-right: 20×20 px weapon glyph (colored
  square + letter, same style as pickups) + 5 pips (6×6 px rounded squares,
  filled = weapon color, empty = alpha 0.25). Power-up: pips pop in sequence
  (0.05 s stagger).
- **Bomb count** — top-right under weapon: bomb glyph (8 px circle + fuse
  dot, `#FF6B5E`) × count, max 5 shown then "×N".
- **Boss HP bar** — top-center, appears on boss entrance: 300×10 px, border
  1 px white alpha 0.7, fill `#FF5C5C`→`#B26BFF` gradient by phase; segment
  ticks at each phase threshold (`boss_phase_changed` signal); boss name
  label 10 px above, fades in 0.3 s. Drains with a 0.15 s trailing ghost bar
  (white alpha 0.4) for hit readability.
- **Energy bar** — existing, unchanged position; add overheat state: bar
  flashes red + "OVERHEAT" label while `_overheated`.

---

## 4. VFX uplift (cheap, gl_compatibility-safe)

All effects use the existing kit: `VisualFx.flash`, `ScreenShake.request`
(budget 45/s, single ≤26), `PoolUtil.spawn_fx` (particle budget 900),
`GlowFx.halo2d`, `Engine.time_scale` tweens. No new heavy systems, no new
textures.

### 4.1 Bomb screen-clear

1. `Engine.time_scale = 0.35`; tween back to 1.0 over 0.25 s (total slow-mo
   ≈ 0.3 s at reduced rate + 0.25 s ramp).
2. `VisualFx.flash(Color(1,1,1), 0.8, 3.0)`.
3. Expanding ring: 2 additive `glow.png` quads at player position — ring A
   white, ring B weapon color; scale 0 → screen diagonal (≈1.4× diagonal)
   over 0.5 s, ease-out, alpha 0.9→0. Ring quad = `GlowFx.halo2d` scaled,
   z-index above enemies.
4. `PoolUtil.shake(player, 26.0)` (max single request).
5. Damage pass: all `enemies` −60, all meteors −40 (kills below threshold).
Cost: 0 particles, 2 quads, 1 flash. Headless: all no-ops.

### 4.2 Boss entrance / defeat

**Entrance** (on `setup`):
1. HUD warning banner: "WARNING" label, red, blinks 3× @2 Hz over 1.5 s.
2. Boss slides from top edge to entry point over 2.0 s (tween, ease-out);
   invulnerable during slide (`_hp_left` frozen).
3. `VisualFx.flash(Color(1, 0.3, 0.25), 0.3, 4.0)` + `PoolUtil.shake(boss, 10.0)`
   on arrival; boss HP bar fades in.

**Defeat** (on HP ≤ 0):
1. Hit-stop: `Engine.time_scale = 0.05` for 0.12 s → tween to 1.0 over 0.1 s.
2. Chain explosions: 6 × `PoolUtil.spawn_fx(self, "explosion", ...)` at
   random offsets ±30 px over 1.2 s (staggered 0.2 s — each charges 96
   particles, ≤ 2 live at once = 192 ≪ 900 budget).
3. Final: `VisualFx.flash(Color(1,1,1), 0.9, 2.5)`, `PoolUtil.shake(boss, 26.0)`,
   slow-mo `time_scale = 0.3` for 0.4 s → 1.0.
4. Spawn the 3 boss-kill pickups (§2.2) + score info text.

### 4.3 Weapon muzzle variations

Per §1.5: `MuzzleFlash.setup(pos, rot, color)` — one optional arg, tint
`flash_quad.modulate`. Laser stub and wave puff are scale/alpha variants of
the same pooled node (no new scenes). Cost: zero additional allocations
(existing `muzzle_flash` pool).

### 4.4 Hit-stop on boss phase change

On `boss_phase_changed(phase)`:
1. `Engine.time_scale = 0.05` for 0.12 s → tween to 1.0 over 0.15 s.
2. `VisualFx.flash(weapon-neutral white, 0.35, 5.0)`.
3. `PoolUtil.shake(boss, 18.0)`.
4. Boss sprite: 0.1 s scale punch 1.0→1.08→1.0.
Cost: none (time + flash + shake only). Note: `time_scale` affects the whole
tree — 0.12 s is short enough to read as impact, not lag; guard with a
`_hitstop_active` flag so overlapping triggers don't stack (ignore new
requests while active).

### 4.5 Thruster upgrade

Existing: `turbine_particles` (amount 300) + `thruster_core` (amount 40) +
`thruster_glow` quad. Upgrade **without new particles** (budget):
1. Add a 2nd additive glow quad (`thruster_glow_outer`, 1.6× the inner quad,
   alpha 0.35 × stick magnitude) — flickers ±10% alpha @24 Hz while thrusting.
2. Color shift by magnitude: inner quad modulate lerps `#7FD4FF` (low) →
   `#FFD24A` (full stick).
3. On full magnitude (>0.95) for >0.5 s: 1 extra halo sprite (18 px, alpha
   0.3) at the nozzle tip. Still zero particle allocation.

### 4.6 Starfield warp on level clear

On final wave clear (before level-complete panel):
1. `BackgroundDirector` star layers: tween layer scroll speed ×8 over 0.8 s
   (ease-in), star sprites `scale.y` 1→6 (stretch), alpha 0.8.
2. `VisualFx.flash(Color(1,1,1), 0.5, 2.0)` at warp start.
3. Hold 0.6 s, then show level-clear panel; warp state resets on next level
   load (no persistence).
Cost: transform-only on existing background nodes; no new nodes.

---

## 5. Energy / overheat

Existing system kept verbatim: energy 100, consume on fire, overheat when
energy < shot cost (`_enter_overheat`, no-fire until reload), reload = +1
energy per physics frame (60/s) starting 1 s after the last shot
(`energy_timer` on the consume edge), E pickup refills to 100 and clears
overheat.

Per-weapon energy cost per volley (from §1.3) and the resulting pressure:

| Weapon | P1 | P2 | P3 | P4 | P5 | Drain rate P1→P5 (energy/s) | Time-to-overheat from full (P5) |
|---|---|---|---|---|---|---|---|
| vulcan | 2 | 3 | 3 | 4 | 5 | 20.0 → 40.0 | 2.5 s |
| spread | 3 | 4 | 5 | 6 | 7 | 18.8 → 42.4 | 2.4 s |
| laser | 2 | 3 | 4 | 5 | 6 | 16.7 → 50.0 | 2.0 s |
| homing | 4 | 5 | 6 | 7 | 8 | 18.2 → 38.1 | 2.6 s |
| plasma | 5 | 6 | 7 | 8 | 9 | 14.7 → 26.5 | 3.8 s |
| wave | 2 | 3 | 4 | 5 | 6 | 22.2 → 48.0 | 2.1 s |

Design intent: regen (60/s) always exceeds drain, so overheat only comes
from *continuous* fire — burst discipline still matters, matching the current
game. Laser/wave are the highest-draw weapons at P5 (they buy DPS with
energy); plasma is the most efficient (slow cadence). Reference: current
baseline (5 energy / 0.2 s = 25/s, 4 s to overheat) sits mid-table.

Overheat feedback (unchanged mechanics, added read): HUD energy bar flashes
red + "OVERHEAT" label (§3.3); on recovery, bar flashes green once.

---

## 6. Implementation notes for parent (non-binding)

- `WeaponDefs` + `WeaponSystem` are new files; player's `shoot()` delegates.
  Bullet damage via optional 4th `setup` arg; `pierce` via optional 5th or
  post-setup assignment. No changes to `Bullet.gd` signal surface.
- Pickup kinds: 5 new scripts extending `PickUp.gd` (P/W/B/S/L); H/E exist.
  `PickUpManager` gains the weighted roll + source hooks (kill/boss/wave).
- Lives/HP/respawn/continue live in `Player.gd` + `GameManager.gd` per
  contract integration order step 4.
- All VFX items are script-only tweaks on existing scenes/nodes; the only
  new nodes are the bomb ring quads, shield ring sprites, and
  `thruster_glow_outer` — all pooled or singletons.
- Headless safety: every new script guards autoloads with
  `get_node_or_null("/root/...")`; `VisualFx.flash` is already a headless
  no-op; `Engine.time_scale` tweens must be skipped when
  `DisplayServer.get_name() == "headless"`.

DESIGN_DONE