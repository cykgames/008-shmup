# 008-shmup — Enemy & Boss Roster Design (worker ENM, wave 1)

Date: 2026-12-25. Contract: `docs/RAIDEN_REBUILD_CONTRACT.md` v1.
Units: **speed in px/tick @ 60 fps** (matches `Enemy.gd` `move_local_y(-speed)`
per physics tick). Grunt speed cap **5.0**, boss bullet cap **9.0**, grunt
spawn interval floor **1.0 s** (W6 contract). All sprites procedural —
64×64 canvas, center (32,32), sprite faces **-Y** (up) like existing enemies;
side-entering enemies rotate at spawn. Palettes follow the
`gen_enemy_textures.py` convention: `(outline, hull, panel, trim)` RGBA.

Existing baselines (kept, from `Scenes/enemies/*.tscn`):
simple = HP1/10P/spd5.0, weaver = HP1/15P/spd4.0 (amp 110, period 2.4 s),
tank = HP3/30P/spd2.0.

---

## 1. Enemy roster (14 types: 3 existing + 11 new)

### 1.1 `simple` — Grunt chaser (existing)
- **Role**: baseline pressure. **HP 1, points 10, speed 5.0.**
- **Movement**: `Enemy.gd` default — faces player, `move_local_y(-5.0)`
  (straight-line homing each tick).
- **Drops**: base table only (§1.16).
- **Visual**: existing `enemyBlack1.png`. Procedural fallback: 36 px dark
  dart — polygon `[(32,10),(44,44),(32,36),(20,44)]`, palette
  `(0,0,0,255),(40,40,48,255),(70,70,80,255),(200,60,60,255)` nose dot.

### 1.2 `weaver` — Lateral interceptor (existing)
- **Role**: hard-to-hit chip damage. **HP 1, points 15, speed 4.0.**
- **Movement**: `x += cos(age·2π/2.4)·110·dt`, `move_local_y(-2.4)`
  (0.6×speed forward + sine lateral).
- **Drops**: base table.
- **Visual**: existing `enemyWeaver.png` (teal swept dart, 3-tone
  `(18,96,100)/(38,176,168)/(120,230,220)`).

### 1.3 `tank` — Armored hulk (existing)
- **Role**: HP sponge / wave anchor. **HP 3, points 30, speed 2.0.**
- **Movement**: `Enemy.gd` `hold` family — slow straight descent.
- **Drops**: elite multiplier ×1.5 (§1.16).
- **Visual**: existing `enemyTank.png` (gunmetal hexagon,
  `(62,66,82)/(112,116,134)/(168,172,190)`, orange trim `240,150,48`).

### 1.4 `diver` — Suicide arrow
- **Role**: punish camping; forces lateral movement.
- **HP 2, points 20, entry speed 3.0, cruise cap 5.0.**
- **Movement (exact)**: descends at 3.0 px/tick. At `age ≥ 1.5 s` **or** when
  `y > 0.55·H`, sample player position once → `P_lock`. Then each tick:
  `vel += normalize(P_lock - pos) · 0.12` (px/tick²), clamp
  `|vel| ≤ 5.0`. Flies straight through `P_lock` and off-screen; no re-lock.
- **Drops**: base table.
- **Visual**: crimson arrowhead, 44 px tall. Polygon
  `[(32,4),(46,40),(38,34),(32,52),(26,34),(18,40)]`, palette
  `(40,0,8,255),(178,34,52,255),(110,16,30,255),(255,196,120,255)`;
  2 px white-hot edge line along leading edges (32,4)→(46,40) and mirror.

### 1.5 `sniper` — Held marksman
- **Role**: zone denial from above; rewards aggressive repositioning.
- **HP 2, points 40, entry speed 3.0.**
- **Movement (exact)**: descends until `y ≤ H/3`, then holds. Lateral drift
  `x += sin(age·2π/3.0)·0.7` px/tick (≈ ±40 px swing, 3 s period).
  Fires an aimed enemy bullet (speed 6.0, dmg 8) **every 2.5 s**; 0.6 s
  telegraph = trim color flashes + 1 px charge line toward player.
- **Drops**: base table, +10% chance of `S` (shield).
- **Visual**: violet tripod eye, 48 px. Body: ellipse 28×20 centered (32,30),
  palette `(20,4,40,255),(112,48,190,255),(66,26,120,255),(230,200,255,255)`;
  iris = 8 px circle trim color at (32,30); 3 legs: lines (20,38)→(12,54),
  (32,40)→(32,58), (44,38)→(52,54), width 3, panel color.

### 1.6 `kamikaze` — Buzzer
- **Role**: homing pressure that must be shot early.
- **HP 1, points 25, speed 4.5 (constant).**
- **Movement (exact)**: homes with **turn-rate limit 2.5°/tick**: heading
  rotates toward player at most 2.5° per tick; velocity = heading × 4.5.
  If player invalid/despawned-radius, keeps last heading. Contact = 10 dmg
  (player hurt path) + self-destroy.
- **Drops**: base table.
- **Visual**: pulsing orange spike-ball, 40 px. Core circle r=10 at (32,32),
  palette `(60,16,0,255),(255,120,20,255),(200,70,10,255),(255,240,160,255)`;
  8 spikes: lines from r=10 to r=18 every 45°, width 3. Pulse: scale
  1.0→1.15 sine, period 0.5 s (implies danger).

### 1.7 `orbiter` — Circle-and-dash
- **Role**: unpredictable angle attacks.
- **HP 2, points 35, orbit speed 2.0 px/tick tangential, dash 5.0.**
- **Movement (exact)**: enters to anchor `A = (spawn_x, 120)` at 3.0. Phase
  orbit (3.0 s): `pos = A + R·(cos θ, sin θ)`, `R = 70`, `θ += 2.0/R·dt·60`
  (tangential 2.0 px/tick), CCW. Phase dash: lock player pos, `vel` toward it
  at 5.0 px/tick straight (no turn) until off-screen or 2.0 s elapsed, then
  re-anchor at `A = (player.x, player.y - 200)` and repeat.
- **Drops**: base table.
- **Visual**: green ring drone, 44 px. Outer ring: circle r=18 stroke 4 px,
  palette `(0,30,10,255),(52,168,84,255),(24,96,48,255),(190,255,210,255)`;
  inner hub circle r=6 trim color; 3 orbiting dots r=3 on the ring at 120°
  spacing (rotate with movement for life).

### 1.8 `splitter` — Mitosis pod
- **Role**: forces ammo economy; punishes single-target clears.
- **HP 3, points 20** (children: `splitter_shard` HP 1, 10 pts, 20 px).
- **Movement**: straight descent 2.5 px/tick with slight sine (amp 30,
  period 2.0 s). **On death**: spawn 2 shards via `call_deferred` at
  `pos ± 30 px` perpendicular to travel, shard velocity = parent heading
  rotated ±60°, speed 3.5, then normal `simple`-style descent.
- **Drops**: shards drop nothing; parent uses base table.
- **Visual**: amber blob, 48 px parent / 20 px shard. Parent: circle r=20
  with 3 lobes (circles r=9 at 90°/210°/330° on r=10), palette
  `(50,26,0,255),(222,158,36,255),(150,96,16,255),(255,236,170,255)`;
  dark seam lines between lobes (panel color, width 2) hint the split.

### 1.9 `bomber` — Mine layer
- **Role**: field control; makes the floor dangerous.
- **HP 4, points 50, speed 1.5.** Mine: HP 1, 5 pts, drift 1.2 px/tick down
  + `x += sin(age·2π/1.6)·0.5`.
- **Movement (exact)**: straight descent 1.5. While on-screen, drops 1 mine
  every **2.0 s** (max 6 per bomber). Mine detonates if player within 40 px
  (AoE 30 px radius, 5 dmg) or when shot (same AoE). Mines despawn below
  screen.
- **Drops**: elite ×1.5.
- **Visual**: wide dark-purple transport, 60 px. Hull: rounded rect
  [8,20]–[56,40] r=8, palette `(16,4,28,255),(84,44,130,255),(48,22,80,255)`,
  trim `(255,120,220,255)`; 2 belly bays: rects [18,40]–[26,46] and
  [38,40]–[46,46] panel color; mine sprite = 12 px dark sphere with red
  blinking dot (blink 1 Hz).

### 1.10 `shielded` — Front-arc bulwark
- **Role**: teaches flanking; blocks naive face-tanking.
- **HP 4, points 60, speed 2.5.**
- **Movement**: descent 2.5 with gentle weave (amp 50, period 3.0 s).
- **Shield rule (exact)**: hits whose impact direction lies within **±60° of
  the shield normal** (shield faces the player, i.e. front 120° arc) deal
  **0 damage** + gray ricochet spark; hits from sides/rear deal full damage.
  Implementation: `angle_between(bullet_dir, self.facing) > 120°` → damage.
- **Drops**: elite ×1.5.
- **Visual**: blue bulwark, 52 px. Hull: hexagon w=36 h=44, palette
  `(2,10,40,255),(36,84,200,255),(18,44,120,255),(160,210,255,255)`;
  shield arc: 120° arc stroke 5 px, radius 26, centered on facing, color
  `(140,220,255,180)` additive (draw over hull, flickers on blocked hit).

### 1.11 `turret` — Anchored spread gun
- **Role**: static hazard that shapes flight corridors.
- **HP 5, points 45, speed 3.0 entry, then anchored.**
- **Movement (exact)**: enters from top at 3.0, stops at first random
  `y ∈ [80, 200]` (seeded per spawn), then immobile (0.1 s recoil kick on
  fire only). Fires **3-shot spread** (angles −15°, 0°, +15° around aim at
  player, bullet speed 5.5, dmg 6) **every 3.0 s**.
- **Drops**: elite ×1.5.
- **Visual**: gunmetal octagon base + barrel, 48 px. Base: octagon r=20,
  palette `(10,10,14,255),(96,100,110,255),(52,54,62,255),(255,80,80,255)`;
  barrel: rect 6×22 from center toward player (rotate node), red trim muzzle
  dot r=3 flashes 0.3 s before firing.

### 1.12 `carrier` — Drone mothership
- **Role**: sustained adds; priority target.
- **HP 6, points 80, speed 1.2.** Drones = `simple` stats (HP1/10P/spd5.0).
- **Movement (exact)**: descends to `y ≈ 100`, holds; lateral
  `x += sin(age·2π/5.0)·0.53` px/tick (≈ ±80 px, 5 s period). Spawns
  **2 drones every 6.0 s** (staggered 0.3 s apart) from wing tips, each with
  initial velocity (±2.0, 1.0). Max 4 live drones per carrier.
- **Drops**: elite ×1.5, guaranteed 1 `P` on first death of the level.
- **Visual**: olive mothership, 72 px. Hull: elongated hexagon
  `[(32,2),(58,26),(52,58),(12,58),(6,26)]`, palette `(14,16,4,255),(108,116,52,255)`,
  panel `(60,66,28,255)`, trim `(220,255,120,255)`; 2 hangar slots (dark
  rects 10×6 at wing tips) flash open 0.4 s before drone release.

### 1.13 `stealth` — Blink stalker
- **Role**: anti-camping assassin; breaks target lock.
- **HP 2, points 55, speed 2.0.**
- **Movement (exact)**: 3.0 s blink cycle = **visible 1.8 s / blinked 1.2 s**.
  While visible: moves toward player at 2.0. On blink-out: remove from
  `aim_targets` group + disable collision (untargetable, passes through
  player). On blink-in: reappear at `player.pos + random offset ≤ 150 px`
  (clamped on-screen). Blink telegraph: 0.3 s alpha fade + cyan shimmer.
- **Drops**: base table, +25% `W` chance.
- **Visual**: angular dark wedge, 46 px. Polygon
  `[(32,6),(50,44),(32,34),(14,44)]`, palette `(6,8,12,255),(38,44,56,255)`,
  panel `(20,24,32,255)`, trim `(80,240,255,255)` edge glow: 2 px trim line
  along both leading edges. Blinked state: draw only trim outline at alpha
  0.15 (shimmer), no hull.

### 1.14 `lancer` — Side dasher
- **Role**: horizontal threat; forces vertical spacing.
- **HP 2, points 30, dash speed 5.0.**
- **Movement (exact)**: enters from left or right edge at
  `y = rand(100, 0.6·H)`, decelerates to stop over **0.8 s** (telegraph:
  body flashes red 3 Hz + thin aim line). Then dashes horizontally at 5.0
  px/tick across the screen; despawns off opposite edge. No second dash.
- **Drops**: base table.
- **Visual**: silver needle, 56×16 px. Hull: elongated diamond
  `[(2,8),(40,2),(54,8),(40,14)]` on 64-canvas rotated to face travel,
  palette `(12,14,18,255),(168,176,190,255),(90,96,110,255),(255,60,60,255)`;
  red trim = charge glow along the nose during telegraph.

### 1.15 (reserved) — none. Roster is exactly 14.

### 1.16 Drop table (global, per enemy death roll)
Base rates: `P` 8%, `W` 3%, `B` 4%, `S` 3%, `H` 5%, `E` 6%, `L` 0.5%.
Elite types (`tank`, `bomber`, `shielded`, `turret`, `carrier`) roll the
table with **×1.5 chance** (capped 100%). Bosses: guaranteed 1 pickup —
`P` if player power < 5 else `H`. Meteors/mines/shards drop nothing.
(Actual application is SUP worker's `PowerPickup`; ENM only emits the roll
request signal `signal drop_roll(pos: Vector2, elite: bool)`.)

---

## 2. Chapter bosses (10, one per biome)

Biomes = `BackgroundThemes.THEMES` 0–9: 1 Deep Field, 2 Outer Rim,
3 Dust Belt, 4 Storm Front, 5 Giant's Court, 6 Ice Rift (`ice_cracks`),
7 Lava Foundry (`lava_flow`), 8 Bubble Abyss (`bubble_columns`),
9 Neon City (`city_grid`), 10 Solar Hive (`hive_cells`+`solar_flare`).

**HP scale**: base HP below is for appearance k=1 inside the chapter.
Boss levels are every 10th level → each chapter has 5 boss appearances
(k=1..5): `max_hp = base · (1 + 0.35·(k−1))` → k5 = ×2.4. Bullet speed
scales `+0.25·(k−1)`, hard-capped at **9.0 px/tick**.

**Dodgeability rules (all bosses)**: every `wall_with_gap` gap ≥ **96 px**
(player hitbox ≈ 8 px, move ≈ 5 px/tick → 96 px is ~19 ticks of slack);
every `fan` at typical range 400 px leaves ≥ 60 px between bullets
(spacing = 400·spread_rad/(N−1)); every `laser_sweep` has a **1.0 s
telegraph line** before damage; `spiral` arms never exceed 6 so gaps between
arms stay > 50 px at all radii; no pattern fires while a laser is charging.

### B1 `boss_hornet` — "Hornet Queen" (Ch1, Deep Field) — base HP 100
- **Visual**: wasp gunship, 96×72. Abdomen: ellipse 60×36 at (32,40),
  yellow/black stripes (bands every 8 px, `#F2C230`/`#1A1408`); thorax:
  circle r=14 `#3A3220`; head: circle r=8 `#F2C230` with red eye dots;
  wings: 2 translucent quads each side (`#CFE8FF` alpha 90), flap ±20° at
  8 Hz; stinger: triangle 40 px below, `#C8C8D0`.
- **Phases**:
  - P1 (100%→70% HP): `fan` — 5 bullets, 40° spread, speed 4.0, aimed at
    player, every 1.8 s. Hovers, drifts ±60 px sine (4 s).
  - P2 (70%→35%): `aimed_burst` — 3 shots, 0.15 s between, speed 5.5, every
    2.2 s; drift speed ×1.5.
  - P3 (<35%): `fan` 7 bullets / 60° / speed 4.5 / 1.6 s **plus** `summon`
    2 `kamikaze` every 8 s (max 4 live).

### B2 `boss_warden` — "Rim Warden" (Ch2, Outer Rim) — base HP 140
- **Visual**: ring station, 120 px. Outer ring: circle r=52 stroke 8 px
  `#5A78A8`, rotates 20°/s; 4 spokes width 4 `#38507A`; core: circle r=18
  `#9AD2FF` with pulsing white center (1 Hz); 2 dock clamps on ring.
- **Phases**:
  - P1: `spiral` — 2 arms, 1 bullet/arm every 0.25 s, arm angle += 4°/shot,
    speed 3.5.
  - P2: `wall_with_gap` — bullets every 24 px across full width, speed 4.0,
    every 4.0 s; gap 110 px, gap center drifts sine ±120 px (6 s period).
  - P3: `spiral` 3 arms (same cadence) + `aimed_burst` 2 shots / 0.2 s /
    speed 5.0 every 3.0 s.

### B3 `boss_goliath` — "Dust Goliath" (Ch3, Dust Belt) — base HP 180
- **Visual**: rock hulk, 128×104. Irregular 10-gon (radii jitter 44–58,
  seeded), `#6E5A46` hull / `#4A3B2E` panel / `#8A7460` highlight; glowing
  cracks: 5 jagged polylines `#FF8A3C` width 3, brightness pulses with
  phase (dim P1 → bright P3).
- **Phases**:
  - P1: `fan` — 9 bullets, 80°, speed 4.0, every 2.5 s. Slow descent to
    y=160, then hold.
  - P2: `wall_with_gap` gap 96 px, speed 4.0, every 3.5 s + `summon` 3
    `weaver` every 10 s.
  - P3: `laser_sweep` — beam width 24 px from core, telegraph 1.0 s, sweeps
    50° over 2.5 s (starts aimed 25° left of player, ends 25° right) +
    `fan` 5 bullets / 40° / speed 4.5 / 2.0 s between sweeps.

### B4 `boss_tempest` — "Tempest Core" (Ch4, Storm Front) — base HP 220
- **Visual**: storm sphere, 100 px. Core circle r=30 `#2E4A6E`; swirl: 3
  arc strokes r=38/44/50 `#7FB4E8` rotating opposite directions; electric
  arcs: 4 random jagged polylines r=30→55, `#DFF2FF` width 2, redrawn every
  0.15 s (P3: every 0.08 s).
- **Phases**:
  - P1: `aimed_burst` — 4 shots, 0.12 s between, speed 6.0, every 2.0 s.
  - P2: `spiral` — 4 arms, 5°/shot, 0.2 s cadence, speed 4.5.
  - P3: `wall_with_gap` gap 100 px / speed 4.5 / every 4.5 s + `laser_sweep`
    40° over 2.0 s, telegraph 1.0 s, alternating (laser only between walls).

### B5 `boss_tyrant` — "Court Tyrant" (Ch5, Giant's Court) — base HP 260
- **Visual**: crown battleship, 150×90. Hull: trapezoid
  `[(10,70),(140,70),(120,30),(110,10),(95,30),(80,6),(65,30),(50,10),(35,30),(25,30)]`
  (crown spikes up), `#7A6A9E`/`#4E4270`/`#A99AC8`, gemstones: 3 circles
  r=6 `#FF4E6E` on spikes (glow when firing).
- **Phases**:
  - P1: `fan` — 11 bullets, 100°, speed 4.5, every 2.2 s.
  - P2: `summon` 2 `tank` + 2 `weaver` every 9 s (max 6 live) + `aimed_burst`
    3 shots / 0.15 s / speed 5.5 every 2.5 s.
  - P3: `spiral` 5 arms (4°/shot, 0.2 s, speed 5.0) + `wall_with_gap` gap
    96 px / speed 4.5 / every 5.0 s.

### B6 `boss_frost` — "Frost Monarch" (Ch6, Ice Rift) — base HP 300
- **Visual**: crystal prism, 110 px. Hexagonal prism: hexagon r=40 `#BFE8F4`
  with facet lines `#7FC4DC`; crown of 5 ice spikes (triangles, longest 30 px)
  `#E8FBFF`; inner glow circle r=16 `#4E9EC8` pulsing 0.5 Hz.
- **Phases**:
  - P1: `fan` — 7 bullets, 70°, speed 5.0, every 2.0 s, alternating mirror
    offset (even shots shifted +10°, odd −10°) to widen the weave.
  - P2: `wall_with_gap` gap 96 px / speed 4.5 / every 3.5 s + `summon` 2
    `icicle` variants of `simple` (HP1, straight, speed 4.0, drawn as pale
    shard) every 8 s.
  - P3: `laser_sweep` 60° over 3.0 s (telegraph 1.0 s, beam 20 px,
    `#CFF4FF`) + `spiral` 3 arms / speed 5.5 / 0.25 s cadence between sweeps.

### B7 `boss_magma` — "Magma Forge" (Ch7, Lava Foundry) — base HP 340
- **Visual**: iron furnace, 130×110. Box hull `#2E2224` with rivet dots;
  lava seams: 4 horizontal rects 8 px `#FF6A1E` glow (brightness = phase
  intensity); chimney stacks 2× (rect 16×24) puffing ember particles;
  door: rect 30×36 `#FFB03C` center, opens in P3 (reveals bright core).
- **Phases**:
  - P1: `fan` — 9 bullets, 90°, speed 5.0, every 2.0 s.
  - P2: `aimed_burst` 5 shots / 0.12 s / speed 6.5 every 2.5 s + drops 3
    `bomber`-style mines every 4 s (mine drift 1.5, detonate radius 40 px).
  - P3: `wall_with_gap` gap 96 px / speed 5.0 / every 4.0 s + `spiral` 4
    arms / speed 5.0 / 0.2 s cadence.

### B8 `boss_leviathan` — "Abyss Leviathan" (Ch8, Bubble Abyss) — base HP 380
- **Visual**: sea-serpent, head 70 px + 6 body segments r=24→12 following in
  a chain (each segment = position 0.35 s behind the previous, distance
  constraint 34 px). Head: `#1E5E6E` with `#63D8C8` jaw line + 2 fin quads;
  segments: circles with darker top half; bioluminescent dots `#A8FFF2`
  every segment (pulse travels head→tail).
- **Phases**:
  - P1: head swims sine path (amp 180 px, 5 s); `fan` 5 bullets / 40° /
    speed 5.0 from head, every 1.5 s.
  - P2: `aimed_burst` 3 / 0.15 s / speed 6.0 every 2.2 s + `summon` 6 slow
    bubbles every 5 s (speed 2.5, HP 1, 5 pts, drift toward player weakly:
    turn-rate 1°/tick).
  - P3: `wall_with_gap` gap 100 px / speed 5.0 / every 4.0 s + `laser_sweep`
    45° over 2.2 s from head (beam 22 px, `#7FFFE8`, telegraph 1.0 s).

### B9 `boss_neon` — "Neon Overlord" (Ch9, Neon City) — base HP 420
- **Visual**: cyber-jet, 120×80. Angular delta hull `#141428` with neon
  edge lines: magenta `#FF2E88` leading edges, cyan `#2EE8FF` trailing;
  cockpit slit `#FFFFFF`; 2 wing pods with rotating hex rings r=10
  `#2EE8FF`; engine glow rects `#FF2E88` (additive).
- **Phases**:
  - P1: `aimed_burst` — 5 shots, 0.1 s between, speed 7.0, every 2.0 s.
  - P2: `spiral` — 6 arms, 3°/shot, 0.15 s cadence, speed 5.5 (max arm
    density; gaps stay > 50 px per dodge rule).
  - P3: `wall_with_gap` gap 96 px / speed 5.5 / every 3.0 s + `fan` 9 / 80° /
    speed 5.5 / 2.0 s + `summon` 2 `stealth` every 10 s (max 2 live).

### B10 `boss_hivemind` — "Solar Hive Mind" (Ch10, Solar Hive) — base HP 500
- **Visual**: solar core, 140 px. Core: circle r=34 `#FFB03C` with white-hot
  center r=14 `#FFF4D8`, corona flicker (r 34→38, 6 Hz noise); hive ring:
  8 hex cells (r=12) orbiting at r=58, `#3A2A18` with `#FFD869` cell
  windows — cells pop off one per phase lost (visual HP feedback).
- **Phases**:
  - P1: `fan` — 13 bullets, 120°, speed 5.5, every 2.0 s.
  - P2: `spiral` 5 arms (4°/shot, 0.18 s, speed 5.5) + `summon` 3
    `kamikaze` every 7 s (max 5 live).
  - P3: `wall_with_gap` gap 96 px / speed 5.5 / every 3.5 s + `laser_sweep`
    70° over 3.0 s (beam 26 px, `#FFE9A8`, telegraph 1.0 s).
  - P4 (<15% HP, enrage): all P1–P3 patterns at **+20% bullet speed**
    (cap 9.0), alternating every 2.0 s; hive ring fully detached, orbits at
    r=70 spinning fast (cosmetic).

---

## 3. Enemy bullet spec (`Scripts/enemies/EnemyBullet.gd`)

- **Visual**: 8 px orb — 2 px white core `#FFFFFF`, 4 px mid ring = source
  color, additive halo = `fx/glow.png` tinted source color at scale 0.5,
  alpha 0.8. One shared texture per source color (cache by color, lazy in
  `_ready`, headless-safe).
- **Source colors**: sniper `#B46EE8`, turret `#FF6464`, mine `#FF9E5E`,
  boss bullets = boss accent color (B1 `#F2C230`, B2 `#9AD2FF`,
  B3 `#FF8A3C`, B4 `#7FB4E8`, B5 `#FF4E6E`, B6 `#CFF4FF`, B7 `#FF6A1E`,
  B8 `#7FFFE8`, B9 `#FF2E88`, B10 `#FFD869`).
- **Speed**: grunt shooters 5.5–6.5 px/tick; boss bullets 3.5–7.0 px/tick
  (per-phase values above), hard cap **9.0** incl. loop scaling.
- **Damage to player**: sniper 8, turret 6, mine AoE 5, boss bullets 5
  (ch1–3) / 7 (ch4–6) / 8 (ch7–9) / 10 (ch10 + enrage). All via
  `player.add_health(-n)`; player i-frames after any hit apply (existing
  hurt path).
- **Lifetime / despawn**: despawn when > 40 px outside viewport on any side,
  or after **8 s** age, whichever first. Pooled key `"enemy_bullet"`;
  removed from `aim_targets`-style groups on `_exit_tree` (bullets are not
  aim targets — do not add).
- **Collision**: `body_entered` → if `body is Player` and player not in
  i-frames: apply damage, despawn bullet. Bullets pass through enemies and
  terrain.

---

## 4. Level-range appearance table (10 chapters × 50 levels)

| Ch | Levels | Biome | Enemy mix (new this chapter in **bold**) | Escalation |
|----|--------|-------|------------------------------------------|------------|
| 1 | 1–50 | Deep Field | simple, weaver; **diver** from lv 25 | spawn 2.5→2.0 s, hp_mul 1.0 |
| 2 | 51–100 | Outer Rim | + **sniper**, **kamikaze** | spawn 2.0→1.8 s, hp_mul 1.0–1.1 |
| 3 | 101–150 | Dust Belt | + **splitter**, **orbiter**; hazard `meteors` | spawn 1.8→1.6 s, hp_mul 1.1–1.2 |
| 4 | 151–200 | Storm Front | + **shielded**, **lancer** | spawn 1.6→1.5 s, hp_mul 1.2–1.3 |
| 5 | 201–250 | Giant's Court | + **bomber**; tank-heavy waves | spawn 1.5→1.4 s, hp_mul 1.3 |
| 6 | 251–300 | Ice Rift | + **turret**, **stealth** | spawn 1.4→1.3 s, hp_mul 1.3–1.4 |
| 7 | 301–350 | Lava Foundry | + **carrier**; bomber-dense waves | spawn 1.3→1.2 s, hp_mul 1.4 |
| 8 | 351–400 | Bubble Abyss | all 14; stealth+orbiter packs | spawn 1.2→1.1 s, hp_mul 1.4–1.5 |
| 9 | 401–450 | Neon City | all 14, mixed-arms waves | spawn 1.1→1.0 s, hp_mul 1.5 |
| 10 | 451–500 | Solar Hive | all 14, max density | spawn 1.0 s, hp_mul 1.5, difficulty 5.0 |

Escalation notes:
- `spawn_interval` floor is 1.0 s everywhere (W6 contract); the table only
  tightens toward it.
- `hp_mul` applies per formation (`hp_mul` field in level config); tanks and
  carriers get it doubled in ch9–10.
- Boss levels (every 10th) use the chapter's boss with appearance index
  k = (level mod 50)/10 + 1 → HP ×(1+0.35(k−1)), bullet speed +0.25(k−1)
  capped 9.0.
- Hazard column feeds `level_config.hazard`; hazards do not change the enemy
  table, only wave gaps (hazard levels get `gap` +0.5 s).

DESIGN_DONE