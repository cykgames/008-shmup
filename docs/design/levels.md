# 500-Level Progression Design — 008-shmup Raiden Rebuild

Worker: LVL-design. Date: 2026-12-25.
Contract: `docs/RAIDEN_REBUILD_CONTRACT.md` v1 (all W6 clamps respected:
`spawn_interval >= 1.0`, `meteor_cap <= 50`, grunt speed `<= 5.0 px/tick`).
Audience: worker LVL (implements `Scripts/levels/LevelDefs.gd`), worker ENM
(enemy ids), worker SUP (LevelSelect UX), parent (integration).

Design pillars (kids/family phone game):
- **Short levels**: 60–120 s each. 500 levels is a journey, not a grind.
- **Difficulty comes from composition, never from reaction time.** Spawn
  interval only ever *decreases toward* the 1.0 s floor, never below it.
- **Every 10th level is a boss** — a rhythm the player can feel and plan for.
- **Replay is rewarded** (stars, best score), never required to progress.

---

## 1. Chapter structure (10 chapters × 50 levels)

Chapter `c` (1-based) owns levels `(c-1)*50 + 1 .. c*50`. Theme index is the
index into `BackgroundThemes.THEMES` after the VFX worker extends it to 10
entries (existing 0–4 kept; 5–9 are the new structurally-unique themes).

| Ch | Name | Levels | Theme idx | Theme name (existing / proposed) | Hazard | Mood |
|----|------|--------|-----------|----------------------------------|--------|------|
| 1 | **Dawn Patrol** | 1–50 | 0 | Deep Field | `""` (none) | Calm tutorial space; learn the ropes |
| 2 | **Rim Runners** | 51–100 | 1 | Outer Rim | `meteors` | First hazards; rocky planet borders |
| 3 | **Dust Tempest** | 101–150 | 2 | Dust Belt | `debris` | Flying junkyard; debris fields |
| 4 | **Ember Storm** | 151–200 | 3 | Storm Front | `fire_rain` | Burning nebula; falling embers |
| 5 | **Titan's Shadow** | 201–250 | 4 | Giant's Court | `meteors` | Gas-giant moons; heavy gravity feel |
| 6 | **Frost Rift** | 251–300 | 5 | (new) ice_cracks | `ice_shards` | Frozen wasteland; slow, slippery shards |
| 7 | **Magma Foundry** | 301–350 | 6 | (new) lava_flow | `fire_rain` | Volcanic forge; dense fire rain |
| 8 | **Neon Sprawl** | 351–400 | 7 | (new) city_grid | `debris` | Cyber-city canyon; vertical traffic |
| 9 | **Hive Depths** | 401–450 | 8 | (new) hive_cells | `mines` | Alien hive; minefields and swarms |
| 10 | **Solar Crucible** | 451–500 | 9 | (new) solar_flare | `meteors` | Final run into the sun; everything |

Hazard rules:
- Chapter 1 has **no hazard** — pure teaching chapter.
- Hazard intensity scales with `t` (see §3) *within* a chapter, then resets
  partially at each chapter boundary (a new biome re-introduces its hazard
  at medium intensity, so hazards never feel like pure accumulation).
- Hazard entities (meteors/debris/etc.) use the existing MeteorManager-style
  spawner; they count against `meteor_cap` and are **not** grunts, so the
  1.0 s grunt floor is unaffected. Hazard speeds `<= 5.0 px/tick`.

---

## 2. Level naming scheme (deterministic)

Two-part naming: a **sector code** (always available, used in HUD and save
keys) and a **display name** (chapter flavor + sector code).

```gdscript
# Exact algorithm — implement verbatim in LevelDefs.gd
const CHAPTER_CODES := ["DP", "RR", "DT", "ES", "TS", "FR", "MF", "NS", "HD", "SC"]
const CHAPTER_NAMES := [
    "Dawn Patrol", "Rim Runners", "Dust Tempest", "Ember Storm",
    "Titan's Shadow", "Frost Rift", "Magma Foundry", "Neon Sprawl",
    "Hive Depths", "Solar Crucible",
]

static func sector_code(level: int) -> String:
    # level is 1-based, 1..500
    var ch := (level - 1) / 50 + 1          # 1..10
    var idx := (level - 1) % 50 + 1         # 1..50 within chapter
    return "%s-%02d" % [CHAPTER_CODES[ch - 1], idx]   # e.g. "DP-01", "SC-50"

static func level_name(level: int) -> String:
    var ch := (level - 1) / 50 + 1
    var idx := (level - 1) % 50 + 1
    var code := sector_code(level)
    if idx % 10 == 0:
        # Boss level: append the chapter boss title
        return "%s  %s" % [code, BOSS_TITLES[ch - 1]]
    return "%s  %s" % [code, CHAPTER_NAMES[ch - 1]]
```

Examples: level 1 → `DP-01  Dawn Patrol`; level 10 → `DP-10  IRON WARDEN`;
level 237 → `TS-37  Titan's Shadow`; level 500 → `SC-50  SOLAR SERAPH`.

The sector code is the stable save key (`SaveData.best` dict keys are ints
1..500; the code is display-only and derived, never stored).

---

## 3. Difficulty curve (levels 1 → 500)

Global progress `t = (level - 1) / 499.0` (0.0 .. 1.0).
Chapter-local progress `u = ((level - 1) % 50) / 49.0` (0.0 .. 1.0).

All formulas are pure functions of `level` — no RNG needed for the scalars.
A seeded `RandomNumberGenerator` (seed = level) is used **only** for the
discrete choices in §4 (wave count jitter, entry-side picks, swarm offsets).

```gdscript
static func difficulty_of(level: int) -> float:
    # 1.0 -> 5.0, monotonic, slight front-load (early chapters climb faster
    # so new players feel growth; late chapters plateau into mastery checks)
    var t := float(level - 1) / 499.0
    var d := 1.0 + 4.0 * pow(t, 0.85)
    return clampf(d, 1.0, 5.0)

static func spawn_interval_of(level: int) -> float:
    # Starts generous (2.0 s) for chapter 1, tightens toward the W6 floor.
    # NEVER below 1.0. Difficulty past the floor comes from composition.
    var t := float(level - 1) / 499.0
    return clampf(2.0 - 1.0 * t, 1.0, 2.0)

static func meteor_cap_of(level: int) -> float:  # returns int after round
    # Hazard density: ramps within chapter (u), resets to 40% at chapter start.
    var ch := (level - 1) / 50 + 1
    var u := float((level - 1) % 50) / 49.0
    var base := 0.0 if ch == 1 else 0.4          # ch1: no hazard at all
    var cap := 50.0 * (base + (1.0 - base) * u) * (0.5 + 0.5 * float(ch - 1) / 9.0)
    return clampi(int(round(cap)), 0, 50)        # NEVER above 50

static func hp_mul_of(level: int) -> float:
    # Enemy toughness 1.0 -> 3.0. Bosses get their own escalation (§5).
    var t := float(level - 1) / 499.0
    return 1.0 + 2.0 * t
```

Formation complexity (feeds §4 wave generation):

| Quantity | Level 1 | Level 500 | Formula |
|---|---|---|---|
| Waves per normal level | 3 | 6 | `3 + floor(t * 3.0 + jitter)` clamped 3..6, jitter ∈ {0, 0.4} seeded |
| Waves per boss level | 2 | 3 | `2 + floor(t * 1.0 + jitter)` clamped 2..3 |
| Formations per wave | 1 | 3 | `1 + floor(t * 2.0 + jitter)` clamped 1..3 |
| Enemies per formation | 3 | 12 | `3 + floor(t * 9.0 + jitter)` clamped 3..12 |
| Wave gap (s between waves) | 3.0 | 1.5 | `3.0 - 1.5 * t` |
| Enemy `hp_mul` (per formation) | 1.0 | 3.0 | `hp_mul_of(level)` |

Sanity check at level 500: spawn_interval = 1.0 (floor, legal), meteor_cap =
50 (ceiling, legal), grunt speeds unchanged (composition-only difficulty),
max simultaneous grunts ≈ 3 formations × 12 enemies + hazard cap — within
the existing pool budgets (W6 perf review).

---

## 4. Wave / formation design

### 4.1 The six patterns

All patterns are pure math over `(count, spacing, entry, seed)`; positions
are computed at spawn time relative to the entry edge. Screen is portrait
phone (design reference 720×1280 logical px).

| Pattern | Geometry | Spacing | Entry choice | Curve appearance |
|---|---|---|---|---|
| **line** | Horizontal row, all enemies same y, fly straight down | 90 px between centers, row centered on x | `top` always | Levels 1+ — the bread and butter |
| **vee** | Leader at front, pairs trailing back in a V (±25°) | 70 px along each arm | `top` (or `bottom` for dive variants, ch 6+) | Levels 5+; more arms at higher t (max 7 wide) |
| **column** | Vertical file, staggered timing (each enemy spawns 0.4 s after the last) | 110 px between, single x lane | `top`, or `left`/`right` for side-lane columns (ch 3+) | Levels 10+ |
| **pincer** | Two mirrored groups (half count each) enter from opposite sides, converge on player x | group gap 200 px, inner spacing 80 px | `left` + `right` pair (seeded swap) | Levels 25+; both sides simultaneously from ch 5+ |
| **swarm** | Scattered cloud, seeded random offsets within a 300×200 px box, slight weave | random, min separation 55 px | `top` (seeded) | Levels 40+; density grows with t |
| **orbit** | Ring of `count` enemies around a center point that drifts down slowly; ring rotates 20°/s | ring radius = `count * 14` px, clamped 60..160 | `top`, center seeded in middle third | Levels 80+; pairs of orbits from ch 7+ |

Entry-side selection (deterministic): `rng = RandomNumberGenerator.new();
rng.seed = level * 7919 + wave_index * 31 + formation_index`. Use
`rng.randi()` only for: swarm offsets, pincer side swap, orbit center x, and
the wave-count jitter. Everything else is table-driven.

Pattern unlock summary (which patterns may appear at which level):

- 1–4: line
- 5–9: line, vee
- 10–24: line, vee, column
- 25–39: + pincer
- 40–79: + swarm
- 80+: + orbit (all six live)

Late-game waves mix 2–3 formations simultaneously (e.g. vee from top +
pincer from sides) — this is the main difficulty lever after the spawn floor.

### 4.2 Enemy roster and level ranges

Existing ids: `simple`, `weaver`, `tank` (EnemyManager). New ids below are a
**request to worker ENM**; LevelDefs only emits the id strings, so unknown
ids must degrade gracefully (fallback to `simple`) until ENM lands.

| Enemy id | Behavior sketch | Speed (px/tick) | First appears | Weight trend |
|---|---|---|---|---|
| `simple` | Straight chaser toward player x | 4.0 | 1 | Dominant ch 1–2, fades to ~20% |
| `weaver` | Sine-weave descent | 4.0 | 1 | Rises ch 1–3, plateaus ~25% |
| `tank` | Slow, 3 HP, straight | 2.0 | 15 | Rises steadily to ~25% |
| `dart` | Fast straight diver, 1 HP, no shots | 5.0 (cap) | 30 | Ch 2+; arrives in columns/lines |
| `sniper` | Holds at top third, fires aimed `enemy_bullet` every 2.5 s | 1.5 | 60 | Ch 2+; pairs with tanks |
| `splitter` | On death splits into 2 `simple` (half-size) | 3.5 | 100 | Ch 3+; swarm filler |
| `shielder` | Frontal shield (bullets spark), weak from behind/side | 2.5 | 150 | Ch 4+; teaches bombing |
| `bomber` | Crosses top, drops `mines` hazard pickups | 3.0 | 200 | Ch 5+; ch 9 signature |
| `orbiter` | Joins orbit rings, detaches when close to player | 4.5 | 250 | Ch 6+ |
| `sentinel` | Mini-elite, 6 HP, fires fan of 3; boss-escort only | 3.0 | 460 | Ch 10 boss waves only |

Enemy mix per level is a weighted table indexed by chapter (deterministic,
no RNG): e.g. ch 1 `{simple: 0.8, weaver: 0.2}`, ch 5
`{simple: 0.25, weaver: 0.25, tank: 0.2, dart: 0.15, sniper: 0.1, splitter: 0.05}`,
ch 10 adds `orbiter`/`sentinel`. Exact weights live in a `CHAPTER_MIXES`
const table in LevelDefs.gd (10 entries, weights normalized at read time).

### 4.3 Wave assembly (pseudocode)

```
func build_waves(level):
    t = (level-1)/499.0
    n_waves = clamp(3 + floor(t*3 + jitter(level)), 3, 6)   # boss: 2..3
    waves = []
    for w in 0..n_waves-1:
        n_forms = clamp(1 + floor(t*2 + jitter(level,w)), 1, 3)
        forms = []
        for f in 0..n_forms-1:
            pattern = pick_unlocked_pattern(level, rng(level,w,f))
            enemy   = pick_from_chapter_mix(chapter_of(level), rng)
            count   = clamp(3 + floor(t*9 + jitter), 3, 12)
            entry   = pick_entry(pattern, rng)      # table in 4.1
            forms.append({enemy, count, pattern, entry, hp_mul: hp_mul_of(level)})
        waves.append({formations: forms, gap: 3.0 - 1.5*t})
    return waves
```

---

## 5. Boss schedule

**Every 10th level is a boss level** → 50 boss levels total. Each chapter
contains exactly 5 boss levels (idx 10, 20, 30, 40, 50), and each chapter
reuses its own chapter boss for all 5 — so the player meets each boss 5
times, escalating within the chapter.

| Ch | Boss id | Title | Signature pattern set |
|----|---------|-------|----------------------|
| 1 | `boss_warden` | IRON WARDEN | fan, aimed_burst |
| 2 | `boss_herald` | RIM HERALD | fan, wall_with_gap |
| 3 | `boss_golem` | DUST GOLEM | wall_with_gap, summon |
| 4 | `boss_phoenix` | EMBER PHOENIX | spiral, aimed_burst |
| 5 | `boss_colossus` | TITAN COLOSSUS | fan, spiral, laser_sweep |
| 6 | `boss_sovereign` | RIME SOVEREIGN | spiral, wall_with_gap, summon |
| 7 | `boss_forge` | MAGMA FORGE-LORD | aimed_burst, laser_sweep, summon |
| 8 | `boss_shogun` | NEON SHOGUN | fan, laser_sweep, wall_with_gap |
| 9 | `boss_matriarch` | HIVE MATRIARCH | summon, spiral, fan |
| 10 | `boss_seraph` | SOLAR SERAPH | all six patterns |

### Escalation rules (appearance `k` = 1..5 within the chapter)

```gdscript
static func boss_hp_mul(level: int) -> float:
    # base HP grows with chapter, appearance multiplies within chapter
    var ch := chapter_of(level)
    var k := ((level - 1) % 50) / 10          # 1..5
    var base := 100.0 + 60.0 * float(ch - 1)  # 100 .. 640
    return base * (1.0 + 0.5 * float(k - 1))  # x1.0 .. x3.0

static func boss_phases(level: int) -> int:
    var k := ((level - 1) % 50) / 10
    # k=1: 2 phases | k=2: 3 | k=3: 3 + extra attack swap | k=4: 4 | k=5: 4 + enrage
    return clampi(1 + k, 2, 4)
```

- **k=1** (level x0): introduction — 2 phases, telegraphed patterns, no
  summons. Boss bullets `<= 9 px/tick` (contract).
- **k=2**: 3 phases; adds one signature pattern from the boss's set.
- **k=3**: 3 phases but phase-2 pattern is swapped to the boss's *second*
  signature (fresh feel on revisit); drops a `B` (bomb) pickup on phase 2 end.
- **k=4**: 4 phases; adds `summon` (2 grunts per summon, respecting the
  1.0 s grunt spawn floor).
- **k=5** (chapter finale): 4 phases + enrage — below 20% HP, pattern rate
  ×1.25 (still dodgeable: bullet speed unchanged, only cadence), guaranteed
  `L` (extra life) drop, and a chapter-clear fanfare.
- Boss levels use 2–3 short waves first (§3), then the boss enters. During
  boss fights, hazard spawner is paused (boss is the hazard).

---

## 6. Level flow

### Normal level
1. Intro card (0.8 s): sector code + chapter name, hazard warning icon if any.
2. 3–6 waves (§4.3), wave gap 3.0→1.5 s, HUD shows "WAVE 2/5".
3. All enemies of the last wave destroyed (or fled off-screen) → **CLEAR**.

### Boss level
1. Intro card + red "WARNING" banner (1.2 s) + audio sting.
2. 2–3 waves (lighter mix — boss level waves use 70% of normal counts).
3. Boss enters from top-center; HP bar appears; phases per §5.
4. Boss defeated → **CLEAR** with victory jingle and slow-mo 0.5 s.

### Clear rewards

```gdscript
# Score bonus on clear (added via player.add_score + HUD announce)
static func clear_bonus(level: int, deaths: int, bombs_used: int) -> Dictionary:
    var ch := chapter_of(level)
    var base := 500 + 100 * ch                       # 600 .. 1500
    var no_death := 1000 if deaths == 0 else 0
    var no_bomb := 500 if bombs_used == 0 else 0
    var boss_mult := 2 if is_boss_level(level) else 1
    var total := int((base + no_death + no_bomb) * boss_mult)
    return {total = total, stars = stars_for(level, deaths, bombs_used)}

static func stars_for(level, deaths, bombs_used) -> int:
    # 1 star: clear.  2 stars: clear with no deaths.
    # 3 stars: no deaths AND no bombs AND score >= par (par = 200*level).
    if deaths > 0: return 1
    if bombs_used > 0: return 2
    return 3
```

- Stars are stored per level (`SaveData.best[level] = {score, stars}`),
  max kept. Replaying a cleared level can only improve it.
- **Drop table hints** (LevelRunner requests, SUP implements pickups):
  - Every 5th wave completion: one random pickup from `{P: 40%, H: 25%, B: 15%, W: 15%, S: 5%}`.
  - Tank/sentinel kills: 10% chance `B`.
  - Boss phase transitions: guaranteed `H`; k>=3 bosses also `B`; k=5 guaranteed `L`.
  - No `L` drops outside k=5 bosses and a 1% wave-drop pity roll.
- Death is never a dead end: lives/continue per contract; a failed level
  simply retries (no star, no unlock change).

### Anti-grind pacing
- Average level length target: ch 1 ≈ 60 s, ch 10 ≈ 120 s → full 500-level
  campaign ≈ 11–13 h of play, but stars/best-score give short-term goals.
- Chapter transition (levels ending in 50): 3 s "chapter clear" interstitial
  with the chapter boss silhouette + next-chapter teaser. Free `H` pickup on
  entering the next chapter's level 1.

---

## 7. Level select UX spec (worker SUP)

### Layout
- Entry: main menu → "CAMPAIGN" → LevelSelect scene (`Scripts/gui/LevelSelect.gd`).
- **Chapter pager**: 10 chapter tabs across the top (scrollable horizontally),
  each tab shows chapter code + name + progress `23/50`. Locked chapters
  (start of chapter > `unlocked`) show a lock glyph and are dimmed.
- **Level grid**: 50 levels per chapter in a 5×10 grid (5 columns, 10 rows),
  scrollable vertically. Each cell ≈ 120×120 px touch target:
  - Sector code (e.g. `DP-23`) centered.
  - Boss levels (idx %10==0) get a skull/boss glyph + boss title on the cell.
  - Hazard levels get a small hazard icon (meteor/debris/ice/fire/mine).
  - Bottom of cell: up to 3 stars (filled/outline) + best score (small text,
    abbreviated `12.4k`).

### States
| State | Visual | Tap behavior |
|---|---|---|
| Locked (`level > unlocked`) | 40% dim + lock glyph | Shake + tooltip "Clear DP-22 first" |
| Unlocked, not cleared | Full color, pulsing border | Start level |
| Cleared, < 3 stars | Full color + stars earned | Start level (replay for stars) |
| Cleared, 3 stars | Gold border + 3 gold stars | Start level (replay for score) |
| Current (`== unlocked`) | Brightest, gentle glow, "NEXT" ribbon | Start level |

### Progression rules
- `SaveData.unlocked` = highest unlocked level (starts at 1).
- On clear of level L: `unlocked = max(unlocked, L + 1)`; if L was a chapter
  finale (L % 50 == 0), the chapter-clear interstitial plays first.
- **Next level after clear**: result screen shows [RETRY] [NEXT LEVEL]
  [LEVEL SELECT]; NEXT is the default (auto-focus, 5 s auto-advance only if
  the player idle-taps nothing — never auto-start, kids may want to sit).
- After clearing level 500: "CAMPAIGN COMPLETE" screen with total stars
  `/1500`, then endless mode (WaveDirector fallback) unlocked as bonus.
- All UI text via existing font assets; no new art bytes (glyphs drawn with
  `_draw()` or existing sprite kit).

---

## Implementation notes for worker LVL

- `level_config(level)` must return the full contract schema dict; every
  scalar from §3, waves from §4.3, boss fields from §5.
- Determinism test: `level_config(n)` called twice for n ∈ {1, 7, 50, 237,
  500} must be deep-equal; RNG seeded per contract (`seed = level`).
- Clamp assertions in the generator itself (defense in depth, mirrors
  WaveDirector's clamp-in-goto_wave lesson): `spawn_interval >= 1.0`,
  `meteor_cap <= 50`, `difficulty ∈ [1,5]`, waves 3..6 (2..3 boss),
  counts 3..12, patterns/entries from the allowed sets.
- Unknown enemy ids (before ENM lands) fall back to `simple` at spawn time
  in LevelRunner, not in LevelDefs (keep LevelDefs pure data).

DESIGN_DONE
