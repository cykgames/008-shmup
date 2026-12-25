# Variety & Composition Design — 500 Levels, 50 Scenes, 500 Names

Design doc responding to user feedback: "關卡和造型重複性太高，構圖可以再精緻點"
(levels/sprites too repetitive; scene composition needs refinement).
All proposals obey `docs/RAIDEN_REBUILD_CONTRACT.md`: gl_compatibility, no new
art bytes (pure procedural pixel math), 60 fps, headless-safe, grunt speed
<= 5 px/tick, spawn interval >= 1.0 s, meteor_cap <= 50.

Research sources (fetched 2026-12-25):
- Raiden Fighters — https://hardcoregaming101.net/raiden-fighters/
  (randomized stage order; stage 3/6 = roving multi-part capital-ship fights
  over architecture; distinct stage identities: airfield, forest, trainyard,
  arctic sea, naval fleet, aerial fleet)
- Raiden IV — https://hardcoregaming101.net/raiden-iv/
  (7 stages each a different set-piece: farmland, dark valley, ocean base,
  ruins->underground, asteroid field, armada, giant missile; medals + hidden
  fairies reward exploration; bosses re-skin classic archetypes with a
  second-phase twist)
- DoDonPachi — https://hardcoregaming101.net/dodonpachi/
  (13 hidden BEEs per stage; stage identity through choreography density,
  not just backdrop)
- Ikaruga — https://hardcoregaming101.net/ikaruga/
  (5 short stages, each a focused mechanic set-piece; stage names/poems give
  identity; polarity forces re-reading the same sprite in a new way)
- Gradius — https://hardcoregaming101.net/gradius/
  (every stage has a theme + recurring motif — Moai, Zub rushes; "shoot the
  core" bosses with barrier layers; stage = theme + gimmick + boss)

Key lesson across all five: **a stage is theme + gimmick + choreography +
boss**, and identity comes from the *sequence of set-pieces*, not from
random draws out of one pool.

---

## 1. Diagnosis — why the game feels repetitive (file/line evidence)

| # | Cause | Evidence |
|---|-------|----------|
| D1 | **One backdrop for 50 levels.** `theme = ch - 1` — the backdrop only changes every 50 levels; 49 consecutive levels are pixel-identical scenery. | `LevelDefs.gd:236`; `BackgroundThemes.gd` (10 themes total) |
| D2 | **Level names repeat 49/50 times.** Non-boss levels are `"{code}  {CHAPTER_NAME}"` — e.g. DP-01..DP-09 all read "Dawn Patrol"; only the code digits differ. | `LevelDefs.gd:90-96` |
| D3 | **Waves are noise, not choreography.** Each formation independently rolls pattern + enemy from one chapter-weighted table; no scripted sequences, no arcs, no difficulty-shaped pacing inside a level. | `LevelDefs.gd:174-186` (`_pick_enemy`), `188-233` (`_build_waves`) |
| D4 | **Only 6 formations, all plain rows.** line/vee/column/pincer/swarm/orbit; every top-entry formation spawns on a flat row at y=-60 with fixed 90 px spacing and fixed 25° vee angle. No arcs, staggered diagonals, serpentine, funnels, or offset waves. | `LevelDefs.gd:47`; `LevelRunner.gd:153-211` (`_formation_positions`) |
| D5 | **Everything enters from the top.** left/right/bottom entries are gated behind level 101/251 with low probability; 90%+ of spawns are top rows. | `LevelDefs.gd:158-172` (`_pick_entry`) |
| D6 | **Enemy sprites are flat, single-tone, chapter-blind.** Each enemy kind has one hardcoded palette used in all 10 chapters; hull is 2-3 flat fills, no faction recolor, no per-chapter variant, no elite silhouette. | `EnemyArt.gd:112-176` (per-kind `var pal := [...]`) |
| D7 | **Hazards are frozen per chapter.** One hazard string for 50 levels; hazards never shape a set-piece (no "mine lane" moment, no surge windows). | `LevelDefs.gd:26-29` (`CHAPTER_HAZARDS`), `237` |
| D8 | **Backdrops have no composition.** All layers are uniform full-screen tiles (stars/dust/nebula); no horizon, no landmark, no rule-of-thirds focal point, no foreground silhouette layer — scenes read as wallpaper. | `BackgroundThemes.gd` (all layers `scale 1.0` tiles); `BackgroundDirector.gd` tile builders |
| D9 | **Same boss 5x per chapter.** `boss_id_for` returns the chapter boss for every 10th level; levels 10/20/.../50 are the identical fight with more HP. | `LevelDefs.gd:30-35`, `boss_hp_mul` scales only HP/phases |
| D10 | **No per-level identity hooks.** No stage name card, no per-level modifier (wind/crosscurrent/dim light), uniform gap curve — nothing tells the player "this level is special". | `LevelDefs.gd:188-233` (single `gap` formula), no name/modifier fields in `level_config` |

---

## 2. Sub-biome model — 10 chapters x 5 sub-biomes = 50 scenes

Scene index: `scene = (chapter-1)*5 + sub`, `sub = ((level-1) % 50) / 10` (0-based).
Each sub-biome covers 10 levels and ends with that sub-biome's boss (levels
10/20/30/40/50 of the chapter). Backdrop = chapter theme base + sub-biome
landmark layer + sub-biome tint shift (see §5).

### 2.1 The 50 sub-biome names

| Ch | Sub 0 | Sub 1 | Sub 2 | Sub 3 | Sub 4 |
|----|-------|-------|-------|-------|-------|
| 1 Dawn Patrol | Coral Verge | Morningtide Shelf | Cloudspire Reach | Gullwing Straits | Aurora Landing |
| 2 Rim Runners | Scrapline Orbit | Halo Relay | Cargo Moon Verge | Ringbreak Crossing | Terminal Drift |
| 3 Dust Tempest | Dune Sea Approach | Sirocco Wall | Buried Colossus | Glasswind Flats | Eye of the Tempest |
| 4 Ember Storm | Cinderfront Coast | Ashfall Terraces | Pyre Vents | Thunderhead Ridge | Emberfall Caldera |
| 5 Titan's Shadow | Titan Umbra | Ringshadow Trench | Gravity Well Gate | Moonrise Corridor | Eclipse Bastion |
| 6 Frost Rift | Glacier Gate | Shatterfjord | Snowblind Pass | Aurora Mirror Lake | Zero Point Rift |
| 7 Magma Foundry | Sluice Works | Crucible Span | Forgeheart Gallery | Slagfall Terrace | Anvil Core |
| 8 Neon Sprawl | Overpass Nine | Hologram Row | Transit Spine | Blackout District | Skytower Crown |
| 9 Hive Depths | Spore Shallows | Chitin Causeway | Glowgarden Trench | Broodvault Approach | Queen's Gate |
| 10 Solar Crucible | Promenade of Flares | Corona Shelf | Sunspot Arch | Photosphere Run | Crucible Zenith |

### 2.2 The 10 stage descriptors

`DESCRIPTORS = ["Shallows", "Ascent", "Crossfire", "Gauntlet", "Descent",
"Ambush", "Stormfront", "Verge", "Deep Run", "Last Stand"]`

### 2.3 The 500-name formula

```
k  = (level-1) % 10                      # descriptor slot within sub-biome
sub = ((level-1) % 50) / 10              # sub-biome index 0..4
name = "%s-%02d  %s — %s" % [CODE, idx, SUBBIOME[scene], DESCRIPTORS[k]]
# boss levels (idx % 10 == 0):
name = "%s-%02d  %s — %s" % [CODE, idx, SUBBIOME[scene], BOSS_TITLE]
```

Examples: `DP-01  Coral Verge — Shallows`, `DP-04  Coral Verge — Gauntlet`,
`DP-10  Coral Verge — Hornet Queen`, `FR-37  Snowblind Pass — Deep Run`.
50 sub-biomes x 10 descriptors = 500 unique display names; deterministic,
pure data, headless-safe.

---

## 3. Set-piece encounter archetypes (16+)

A level is a **scripted sequence of 3-6 archetypes** drawn from a
chapter-affinity pool, seeded by level number (deterministic). Each
archetype = ordered list of formations with timing offsets. New patterns
needed are marked `*` (pure layout math in `_formation_positions`, no new
enemy code).

| # | Archetype | Formation recipe | Why it's fun | Chapter affinity |
|---|-----------|------------------|--------------|------------------|
| A1 | Vanguard Wedge | vee(5) top -> staggered line* x2 | Classic Raiden opener; readable, rewarding first clear | all |
| A2 | Side Ambush | line top + delayed column left + column right | Teaches side awareness; "look both ways" tension | 2, 8 |
| A3 | Pincer Snap | pincer(L/R) closing + vee through the middle gap | Decision moment: follow or split | 3, 7 |
| A4 | Escort Convoy | tank x1 center + 4 lights (simple) diamond escort | Priority target puzzle; escort kill = relief beat | 5, 7 |
| A5 | Orbit Guard Ring | orbit ring of 6 around 1 shielded core | Ring breaks open when core dies; spatial puzzle | 9, 10 |
| A6 | Staircase Stream* | 3 staggered columns, each offset 120 px x and 0.6 s | Rhythmic "dance" pattern; flows around player | 1, 6 |
| A7 | Double Wedge | vee(4) + vee(4) offset 1.2 s, mirrored x | Overlapping threat windows; combo scoring bait | all |
| A8 | Mine Lane | slow swarm weaving between 2 hazard columns | Hazard becomes geometry, not weather | 3, 9 |
| A9 | Hazard Surge | meteor/debris burst with 2 s calm windows | Breather-then-spike pacing (Raiden IV rhythm) | 4, 6, 10 |
| A10 | Relay Ring | orbit ring CW, then CCW ring 1 s later | Alternating spin reads as "relay"; hypnotic | 8, 10 |
| A11 | Hammer & Anvil | line presses from top while pincer closes from sides | Three-sided squeeze with one safe lane | 5, 7 |
| A12 | Inverted Funnel* | wide line(10) narrowing to point(3) per row | Visual spectacle; funnel tip = focus target | 1, 6 |
| A13 | Twin Columns | column left + column right, mirrored timing | Symmetry puzzle; crossfire lanes | 2, 8 |
| A14 | Kamikaze Rush | 3 waves of kamikaze from alternating sides, 0.8 s stagger | Panic-but-fair pressure; bomb or thread | 4, 9 |
| A15 | Sniper Gallery | sniper arc* (5 in shallow arc) + weaver screen in front | Screen-then-punish; rewards positioning | 5, 8 |
| A16 | Splitter Bloom | splitter x3 center; children scatter as weavers | Area-control payoff; bloom reads visually | 9 |
| A17 | Shield Wall | shielded line front + bomber x2 behind | Must flank or bomb; formation-as-fortress | 7, 10 |
| A18 | Carrier Strike | carrier top-center launches 2 orbiters per side | Mini-boss feel mid-level; destroy the source | 2, 5 |
| A19 | Stealth Flank | frontal line as decoy + stealth x2 from sides | Trust-but-verify; silhouette pop on busy bg | 8, 9 |
| A20 | Crossfire Lattice* | alternating left/right columns, 0.5 s offset | Weaving rhythm game; high score chase | 3, 8 |
| A21 | Serpentine Train* | column following a sine path* (layout-only) | Organic movement breaks the "straight line" feel | 1, 6, 9 |
| A22 | Boss Prelude | gauntlet: A1 + A3 + A7 compressed, then boss | Raises stakes before every boss (Raiden pattern) | all (boss levels) |

Rules: no archetype repeats within a level; consecutive levels must differ in
lead (first) archetype; boss levels always open with A22.

---

## 4. Chapter faction palettes (enemy recolor per chapter)

Apply as a **tint pass over the existing procedural palettes** in
`EnemyArt.make_texture` (hull/trim swap, glow kept) — same silhouette, new
faction identity. Cache key becomes `kind + chapter`.

| Ch | Faction | Hull | Trim | Glow | Motif |
|----|---------|------|------|------|-------|
| 1 | Dawn Patrol | `#B8C4CC` silver | `#4E8F8C` teal | `#9FF2E8` | clean patrol wedge, teal nav lights |
| 2 | Rim Runners | `#8A8F98` gunmetal | `#C9A24B` brass | `#FFD97A` | scavenger plates, cargo straps |
| 3 | Dust Tempest | `#C2A878` sand | `#7A5C3E` umber | `#FFE9B0` | sun-bleached, wrapped vents |
| 4 | Ember Storm | `#5A3A34` charred | `#E06428` ember | `#FFB35C` | cracked-glow seams |
| 5 | Titan's Shadow | `#6E7CA0` slate blue | `#3A4468` deep | `#A8C4FF` | heavy orbital plating |
| 6 | Frost Rift | `#DCE9F2` ice white | `#5FA8CC` glacier | `#BFEFFF` | faceted frost armor |
| 7 | Magma Foundry | `#4A3A38` slag iron | `#FF6A1E` molten | `#FFC46B` | foundry rivets, pour-gates |
| 8 | Neon Sprawl | `#23233A` night shell | `#FF2E88` magenta | `#2EE8FF` | graffiti trim, LED strips |
| 9 | Hive Depths | `#3A2E1E` chitin brown | `#8CC24A` spore green | `#D6FF7A` | carapace ridges, glow sacs |
| 10 | Solar Crucible | `#F2E8D8` white-gold | `#E8A828` solar | `#FFF2B8` | radiant halo fins |

Readability rule: hull luminance must stay >= 25% away from the sub-biome
backdrop's mean luminance at that scene (testable, see §7).

---

## 5. New procedural landmark layer kinds (no art bytes)

All are seeded tile or single-sprite layers built with the existing
`_disc/_fill_poly/_line` helpers in `BackgroundDirector.gd`. Speed bands:
far 0.04-0.12, mid 0.15-0.35, near 0.4-0.7. Anchors: **horizon** (bottom
third), **rule-of-thirds** (focal mass on a third line, alternating left /
right per sub-biome), **foreground silhouette** (near-black, speed 0.7+,
drawn under HUD, alpha 0.85).

| # | Kind | Sketch (tile) | Band / anchor |
|---|------|---------------|---------------|
| L1 | `mountain_ridge` | `/\  /\`<br>`/  \/  \` | far 0.06, horizon; 2-tone (lit face + shadow) |
| L2 | `city_skyline` | `▯▯ ▯▯▯ ▯`<br>`▯▬▯▬▬▯▬` | mid 0.18, horizon; window dots as glow px |
| L3 | `arch_gate` | ` ┌──┐ `<br>` │  │ ` | mid 0.22, thirds; enemies fly "through" it |
| L4 | `pillar_rock` | ` ▮  ▮`<br>`▮▮  ▮▮` | mid 0.20, horizon; sea-stack spacing by seed |
| L5 | `bridge_span` | `━━━━━━━━`<br>` ╱│╲│╱ ` | near 0.45, lower third; truss silhouette |
| L6 | `tower_spire` | `  ▲`<br>` ███`<br>` ███ ` | mid 0.16, thirds; beacon blink px |
| L7 | `crystal_cluster` | ` /|\ `<br>`/| |\` | mid 0.20, thirds; translucent facets (alpha 0.6) |
| L8 | `wreck_hulk` | ` ▄▄▄__`<br>`(▀▀▀▀` | near 0.40, lower third; broken spine line |
| L9 | `ring_station` | ` ◯—◯ ` | far 0.08, thirds; slow rotate via offset drift |
| L10 | `dune_wave` | `~~~∿~~`<br>`∿~~~~∿` | mid 0.15, horizon; crest highlight line |
| L11 | `forge_gantry` | `┃━━┳━━┃`<br>`┃  ┃  ┃` | near 0.5, upper-mid; hanging chains px |
| L12 | `coral_fronds` | `ψ  ψ`<br>`ψψ ψψ` | near 0.55, bottom; sway via offset sine |
| L13 | `aurora_curtain` | `∿∿∿∿`<br>`∿∿∿∿` (vertical fade) | far 0.05, top third; additive alpha 0.3 |
| L14 | `cloud_bank` | `☁☁  ☁`<br>` ☁☁☁ ` | mid 0.25, thirds; soft _disc clusters |
| L15 | `comet_accent` | single `•~` sprite | near 0.65, sparse (1 per 3 tiles); streak tail |
| L16 | `hive_cells` | `⬡⬡ ⬡`<br>` ⬡⬡ ` | mid 0.18, full-field low alpha 0.25 |

### Per-chapter landmark sets + framing (5 sub-biomes each)

Each sub-biome picks: **different landmark, different tint, different focal
side** (L/R alternating) so 10 levels of the same chapter still read apart.

| Ch | Landmarks (sub 0→4) | Focal side | Lighting note |
|----|--------------------|------------|---------------|
| 1 | L14, L4, L6, L12, L13 | L,R,L,R,L | warm dawn rim-light from top-left; low contrast |
| 2 | L9, L8, L4, L3, L15 | R,L,R,L,R | cold fill + brass practicals; high star density |
| 3 | L10, L1, L8, L4, L13 | L,R,L,R,L | hazy amber fog band at horizon (alpha ramp) |
| 4 | L1, L11, L8, L13, L15 | R,L,R,L,R | ember under-glow from bottom; storm darkens mid |
| 5 | L9, L1, L3, L14, L6 | L,R,L,R,L | giant planet limb as light source; long shadows |
| 6 | L4, L7, L1, L13, L3 | R,L,R,L,R | pale blue key, white specular on ice facets |
| 7 | L11, L5, L6, L8, L3 | L,R,L,R,L | molten under-light; gantry silhouettes near-black |
| 8 | L2, L6, L5, L2, L6 | R,L,R,L,R | magenta/cyan split lighting; window-dot density varies |
| 9 | L16, L12, L7, L8, L3 | L,R,L,R,L | bioluminescent green key; deep vignette edges |
| 10 | L13, L15, L9, L14, L6 | R,L,R,L,R | white-gold blowout at focal third; lens-flare px |

---

## 6. Top 10 fun & wow ideas (impact vs effort/risk)

| Rank | Idea | Impact | Effort | Risk | Class |
|------|------|--------|--------|------|-------|
| 1 | **500 unique level names** (§2.3 formula) — instant perceived variety in level select + HUD | High | Trivial (pure data) | none | SAFE data-only |
| 2 | **Sub-biome backdrop variants** (§2 + §5): landmark layer + tint per 10-level scene | High | Medium (new tile kinds) | low (tile builders already exist) | SAFE visual-only |
| 3 | **Chapter faction palettes** (§4): tint pass on EnemyArt, cache key + chapter | High | Low | low | SAFE visual-only |
| 4 | **Set-piece archetypes** (§3): scripted formation sequences replace random draws | High | Medium (layout math + sequencing data) | medium — changes spawn timing; must keep grunt speed/interval clamps | GAMEPLAY (data-driven, testable) |
| 5 | **New formation layouts** (stagger, arc, funnel, serpentine, sine path) in `_formation_positions` | Medium-High | Low-Medium | low (pure position math) | SAFE-ish (touch-test recommended) |
| 6 | **Boss variants per sub-biome**: same boss id, different accent color + phase order permutation | Medium | Low | low | SAFE visual/data |
| 7 | **Hazard set-pieces**: surge windows / mine lanes as timed hazard bursts instead of constant rain | Medium | Medium | medium (hazard spawner timing) | GAMEPLAY |
| 8 | **Side/bottom entry rebalance**: raise left/right odds from level 41+ (not 101/251) | Medium | Trivial | low | SAFE data-only |
| 9 | **Stage name card**: 1.5 s intro banner "DP-04 Coral Verge — Gauntlet" on level start | Medium | Low | low (UI overlay) | SAFE visual-only |
| 10 | **Per-level modifier tag** (crosswind drift, dim light, fast current) applied as backdrop tint + gentle enemy x-drift <= 1 px/tick | Medium | Medium | medium (touch feel) | GAMEPLAY |

Recommended order: 1 → 3 → 2 → 9 → 5 → 4 → 6 → 8 → 7 → 10.
Items 1/2/3/5/6/8/9 are a data/visual-only pass that can ship without
touch-test rebalancing; 4/7/10 change gameplay and need a play pass.

---

## 7. Acceptance checklist (headless-assertable)

1. `level_name(l)` for l in 1..500 → **500 unique strings**.
2. Scene fingerprint `(theme, landmark_kind, tint, focal_side)` for the 50
   scenes → **50 unique tuples**; no two adjacent scenes identical.
3. Every level's wave list maps to archetype ids; **no duplicate archetype
   within a level**; **lead archetype differs between consecutive levels**.
4. Boss levels (l % 10 == 0) always contain archetype A22 (Boss Prelude) as
   the first wave group.
5. Determinism: `level_config(l)` called twice → identical dictionaries
   (existing contract, extended to new fields).
6. Contract clamps still hold: `spawn_interval >= 1.0`, `meteor_cap <= 50`,
   all formation counts <= 12, no formation spawns > 12 enemies in one tick.
7. Faction palette test: for each chapter, hull color luminance differs from
   that chapter's 5 scene backdrop mean luminance by >= 0.25 (readability).
8. `BackgroundThemes` unique-kind-fingerprint test (existing W6 rule) still
   passes with landmark layers added; every new landmark kind has a seeded
   builder and a headless texture-build smoke test.
9. Entry distribution: over levels 41..500, >= 20% of formations use a
   non-top entry.
10. Name formula test: `SUBBIOME` table has 50 entries, `DESCRIPTORS` has
    10, all names match regex `^[A-Z]{2}-\d{2}  .+ — .+$`.

---

*Doc ends. ~330 lines. Owner: design worker; implementation is parent's call.*