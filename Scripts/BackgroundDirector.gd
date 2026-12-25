extends ParallaxBackground
## Layered parallax backdrop driver (008-shmup W6 visual pass).
##
## Replaces the base game's single ParallaxLayer + back.png with a themed
## stack: each theme is a list of structurally different layer kinds (see
## BackgroundThemes) at different motion_scale speeds. Textures are generated
## once into a static cache on first use, so switching themes costs node
## surgery only, and no image bytes are added to the APK.
##
## The old node was named parallax_back with layer = -1 and
## scroll_ignore_camera_zoom = true; both are kept so the backdrop still
## renders behind everything and still ignores the 1.8x camera zoom.
##
## W6 review fixes folded into this file:
##  * SCENE DEFECT-1 / VISUAL F-01 -- KIND_NEBULA used to `load()` the base
##    game's back.png and ignore its seed, so themes 0/3/4 shared ONE bitmap and
##    differed only by modulate (a hue swap), at 1.0% of white luminance. The
##    kind is now a seeded procedural sheet: distinct pixels per seed and a
##    floor on composite luminance.
##  * SCENE DEFECT-3 / VISUAL F-04 -- the dust grid's defining lines were
##    authored at 5.5% alpha, which the theme tint dropped to 2.5-3.0% on a 1-px
##    line: invisible. Raised above the visibility threshold.
##  * VISUAL F-10 -- _disc() accumulated alpha while overwriting RGB, destroying
##    the shading the helpers exist to build. Now a real source-over blend.
##  * VISUAL F-05 / F-06 -- offset_x/offset_y were read but never authored, and
##    the planet/debris mirror spacing ignored `scale`, so "bigger" planets were
##    not rarer. Both honoured now.
##  * SCENE DEFECT-6 -- the menu has no camera movement, so the backdrop was a
##    frozen plate; ambient_drift gives it slow parallax life everywhere.
##  * SCENE DEFECT-2 -- layer_signatures() exposes per-layer *pixel* statistics
##    (texture identity, pixel hash, mean alpha, mean luminance) so the W6 gate
##    can assert on what is rendered instead of on the kind-label bookkeeping.
##  * W6 review N-01 -- the first nebula build cost 54-74 ms of GDScript and
##    landed mid-game at the wave banner. Every texture used by any theme is
##    now prewarmed from _ready() in frame slices (the menu carries this node),
##    so apply_theme() on a wave change only pays node surgery.

class_name BackgroundDirector

const GlowFx = preload("res://fx/glow_fx.gd")

const TILE := 512
const NEBULA_GEN_SIZE := 128
const PLANET_MIRROR := Vector2(1180, 1560)
const DEBRIS_MIRROR := Vector2(760, 980)
## Rows of the nebula FBM loop paid per frame during the menu prewarm. The
## full 128-row build costs ~50 ms in GDScript; 8 rows keeps each slice near
## 3 ms (W6 review N-01).
const PREWARM_ROWS_PER_FRAME := 8

## VFX2: deep-space base colour. The themed layers are sparse sheets over a
## transparent background, so without an opaque base the viewport clear colour
## (flat grey) showed through wherever the nebula tile was thin -- the pass-1
## screenshot's dead lower half. A flat full-viewport fill on a CanvasLayer
## below the game canvas fixes that for every theme at zero per-frame cost.
const BASE_GRADIENT_BOTTOM := Color(0.012, 0.014, 0.035)

## VFX2: twinkling star field. A handful of additive glow sprites whose alpha
## pulses on per-star phases; cheap (<= 12 sprites, no particles, no texture
## generation) and it gives the static starfield sheets visible life. The
## texture is a generated 4-point star cross (NOT the shared glow blob, which
## the W6 pixel gate would flag as a duplicate of the ambient glow layer).
const TWINKLE_COUNT := 10
const TWINKLE_MIN_PERIOD := 1.6
const TWINKLE_MAX_PERIOD := 4.2

## VFX2: shooting stars. One reusable additive streak sprite; a timer fires a
## diagonal streak every few seconds that fades in/out along its path.
const SHOOTING_STAR_MIN := 3.5
const SHOOTING_STAR_MAX := 8.0
const SHOOTING_STAR_SPEED := 900.0
const SHOOTING_STAR_LIFE := 0.9

static var _tex_cache: Dictionary = {}
static var _streak_tex: Texture2D = null
static var _twinkle_tex: Texture2D = null

var _theme_index := 0
var _kinds: Array[String] = []
var _speeds: Array[float] = []

## VFX2: ambient life state (twinkle sprites + shooting star).
var _twinkles: Array = []          # [{sprite, base_a, period, phase}]
var _twinkle_t := 0.0
var _shoot_timer := 2.0
var _shoot_active := false
var _shoot_t := 0.0
var _shoot_pos := Vector2.ZERO
var _shoot_dir := Vector2.RIGHT
var _shoot_len := 220.0
var _shoot_sprite: Sprite2D = null
var _base_canvas: CanvasLayer = null

## Frame-sliced prewarm state (W6 review N-01). _prewarm_queue holds the
## "kind:seed" cache keys not yet built; _prewarm_job is the nebula job
## currently being sliced row-band by row-band.
var _prewarm_queue: Array[String] = []
var _prewarm_job: Dictionary = {}

## Slow constant scroll (world px/s). The menu runs this node with no camera
## movement at all, so without a drift the title backdrop is a still image.
@export var ambient_drift := Vector2(-6.0, 3.5)

## Accumulated ambient scroll, added to each layer's authored motion_offset.
var _drift := Vector2.ZERO

func _ready() -> void:
	layer = -1
	scroll_ignore_camera_zoom = true
	apply_theme(0)
	_queue_prewarm()

func _process(delta: float) -> void:
	# Drift is applied to each layer's motion_offset rather than the background's
	# scroll_offset: ParallaxBackground recomputes scroll_offset from the camera
	# every internal frame, so writing it from a script is not observable (the
	# menu has no camera at all, and the gate measured 0.00 px of movement).
	_drift += ambient_drift * delta
	for child in get_children():
		if child is ParallaxLayer and child.has_meta("base_offset"):
			(child as ParallaxLayer).motion_offset = child.get_meta("base_offset") + _drift
	_step_prewarm()
	_step_twinkles(delta)
	_step_shooting_star(delta)

# ------------------------------------------------------- VFX2: ambient life

## Twinkling star field: additive glow sprites with per-star sine alpha. The
## sprites live in a plain parallax layer (not in _kinds/_speeds, so the W6
## fingerprint / speed-uniqueness gates keep measuring the themed layers only).
func _add_twinkles() -> void:
	var layer := ParallaxLayer.new()
	layer.name = "layer_twinkle"
	layer.motion_scale = Vector2(0.22, 0.22)
	layer.motion_mirroring = Vector2(1400, 1400)
	layer.motion_offset = Vector2.ZERO
	layer.set_meta("base_offset", Vector2.ZERO)
	var rng := _rng(9001 + _theme_index * 17)
	for i in TWINKLE_COUNT:
		var s := Sprite2D.new()
		s.texture = _twinkle_texture()
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		s.material = mat
		var size := rng.randf_range(0.05, 0.13)
		s.scale = Vector2(size, size)
		s.position = Vector2(rng.randf_range(0.0, 1400.0), rng.randf_range(0.0, 1400.0))
		var warm := rng.randf()
		s.modulate = Color(1.0, 0.92 + warm * 0.08, 0.8 + warm * 0.2, 0.0)
		layer.add_child(s)
		_twinkles.append({
			"sprite": s,
			"base_a": rng.randf_range(0.35, 0.8),
			"period": rng.randf_range(TWINKLE_MIN_PERIOD, TWINKLE_MAX_PERIOD),
			"phase": rng.randf() * TAU,
		})
	add_child(layer)

func _step_twinkles(delta: float) -> void:
	if _twinkles.is_empty():
		return
	_twinkle_t += delta
	for rec in _twinkles:
		var s: Sprite2D = rec["sprite"]
		if not is_instance_valid(s):
			continue
		var pulse := 0.5 + 0.5 * sin(_twinkle_t * TAU / float(rec["period"]) + float(rec["phase"]))
		var a := float(rec["base_a"]) * (0.15 + 0.85 * pulse * pulse)
		var m := s.modulate
		m.a = a
		s.modulate = m

## Generated 4-point star cross (additive-friendly): a bright core with four
## thin diffraction spikes. Distinct pixels from every other backdrop texture,
## so the W6 per-layer pixel-hash gate sees it as its own kind.
func _twinkle_texture() -> Texture2D:
	if _twinkle_tex != null and is_instance_valid(_twinkle_tex):
		return _twinkle_tex
	var n := 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := (n - 1) * 0.5
	for y in n:
		for x in n:
			var dx := absf(float(x) - c)
			var dy := absf(float(y) - c)
			# Core glow.
			var d := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - d / 4.0, 0.0, 1.0)
			a = a * a
			# Horizontal + vertical spikes, fading with distance.
			var spike := 0.0
			if dy < 1.0:
				spike = maxf(spike, clampf(1.0 - dx / (c - 1.0), 0.0, 1.0) * 0.8)
			if dx < 1.0:
				spike = maxf(spike, clampf(1.0 - dy / (c - 1.0), 0.0, 1.0) * 0.8)
			a = clampf(a + spike, 0.0, 1.0)
			if a > 0.0:
				img.set_pixel(x, y, Color(1.0, 0.97, 0.9, a))
	_twinkle_tex = ImageTexture.create_from_image(img)
	return _twinkle_tex

## Shooting star: one reusable streak sprite, re-fired on a random timer.
func _add_shooting_star() -> void:
	_shoot_sprite = Sprite2D.new()
	_shoot_sprite.name = "shooting_star"
	_shoot_sprite.texture = _streak_texture()
	_shoot_sprite.visible = false
	_shoot_sprite.z_index = 1
	add_child(_shoot_sprite)

func _streak_texture() -> Texture2D:
	if _streak_tex != null and is_instance_valid(_streak_tex):
		return _streak_tex
	var img := Image.create(128, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for x in 128:
		var t := float(x) / 127.0
		# Head at x=127: bright white core fading to a transparent tail.
		var head := clampf((t - 0.55) / 0.45, 0.0, 1.0)
		var a := t * t * t * 0.9
		var col := Color(0.75 + 0.25 * head, 0.85 + 0.15 * head, 1.0, a)
		var half_w := 1.0 + 2.2 * t
		for y in 16:
			var dy := absf(float(y) - 7.5)
			if dy <= half_w:
				var edge := 1.0 - dy / half_w
				var c := col
				c.a *= edge
				img.set_pixel(x, y, c)
	_streak_tex = ImageTexture.create_from_image(img)
	return _streak_tex

func _step_shooting_star(delta: float) -> void:
	if _shoot_sprite == null:
		return
	if not _shoot_active:
		_shoot_timer -= delta
		if _shoot_timer <= 0.0:
			_shoot_timer = randf_range(SHOOTING_STAR_MIN, SHOOTING_STAR_MAX)
			var vp := get_viewport().get_visible_rect().size
			_shoot_pos = Vector2(randf_range(-0.1, 0.9) * vp.x, randf_range(-0.05, 0.45) * vp.y)
			var ang := deg_to_rad(randf_range(15.0, 40.0))
			var sx := 1.0 if randf() < 0.5 else -1.0
			_shoot_dir = Vector2(cos(ang) * sx, sin(ang)).normalized()
			_shoot_len = randf_range(180.0, 320.0)
			_shoot_t = 0.0
			_shoot_active = true
			_shoot_sprite.visible = true
			_shoot_sprite.rotation = _shoot_dir.angle()
		return
	_shoot_t += delta
	var t := _shoot_t / SHOOTING_STAR_LIFE
	if t >= 1.0:
		_shoot_active = false
		_shoot_sprite.visible = false
		return
	var vp := get_viewport().get_visible_rect().size
	var travel := SHOOTING_STAR_SPEED * _shoot_t
	var p := _shoot_pos + _shoot_dir * travel
	# Anchor the streak so its bright head sits at p.
	_shoot_sprite.position = p - _shoot_dir * (_shoot_len * 0.5)
	var fade := sin(clampf(t, 0.0, 1.0) * PI)
	var m := _shoot_sprite.modulate
	m.a = 0.85 * fade
	_shoot_sprite.modulate = m
	_shoot_sprite.scale = Vector2(_shoot_len / 128.0, 1.0)

# ------------------------------------------------------- frame-sliced prewarm

## True while any theme texture is still waiting to be generated. The W6 gate
## waits for this to clear before timing apply_theme().
func prewarm_pending() -> bool:
	return not _prewarm_queue.is_empty() or not _prewarm_job.is_empty()

## Queue every texture key used by any theme that is not cached yet. The menu
## scene carries this node, so the whole queue drains while the title screen
## is up -- long before a wave change can call apply_theme() (N-01).
func _queue_prewarm() -> void:
	_prewarm_queue.clear()
	for theme in BackgroundThemes.THEMES:
		for spec in theme["layers"]:
			var key := String(spec["kind"]) + ":" + str(int(spec["seed"]))
			if _tex_cache.has(key) and is_instance_valid(_tex_cache[key]):
				continue
			if not _prewarm_queue.has(key):
				_prewarm_queue.append(key)

## Pay one slice of the queue per frame. Nebula seeds are sliced row-band by
## row-band (~3 ms/frame); the cheap kinds (stars, grid, planet, debris) build
## in one shot -- the menu absorbs a few ms, never a 50 ms block.
func _step_prewarm() -> void:
	if _prewarm_job.is_empty():
		while not _prewarm_queue.is_empty():
			var key: String = _prewarm_queue.pop_front()
			if _tex_cache.has(key) and is_instance_valid(_tex_cache[key]):
				continue
			var kind := key.get_slice(":", 0)
			var seed := int(key.get_slice(":", 1))
			if kind == BackgroundThemes.KIND_NEBULA:
				_prewarm_job = _nebula_begin(seed)
			else:
				_tex_cache[key] = _build_texture(kind, seed)
			break
	if _prewarm_job.is_empty():
		return
	var y0: int = int(_prewarm_job["y"])
	var y1: int = mini(y0 + PREWARM_ROWS_PER_FRAME, NEBULA_GEN_SIZE)
	_nebula_rows(_prewarm_job, y0, y1)
	_prewarm_job["y"] = y1
	if y1 >= NEBULA_GEN_SIZE:
		var tex := ImageTexture.create_from_image(_nebula_finish(_prewarm_job))
		_tex_cache[BackgroundThemes.KIND_NEBULA + ":" \
			+ str(int(_prewarm_job["seed"]))] = tex
		_prewarm_job = {}

# ---------------------------------------------------------------- public API

func theme_count() -> int:
	return BackgroundThemes.count()

func theme_name(index: int) -> String:
	return BackgroundThemes.name_of(index)

func current_theme() -> int:
	return _theme_index

func apply_theme(index: int) -> void:
	_theme_index = clampi(index, 0, theme_count() - 1)
	for child in get_children():
		remove_child(child)
		child.free()
	_kinds.clear()
	_speeds.clear()
	_twinkles.clear()
	_shoot_active = false
	_shoot_sprite = null
	for spec in BackgroundThemes.layers_of(_theme_index):
		_build_layer(spec)
	_add_ambient_glow()
	_add_twinkles()
	_add_shooting_star()
	# Full-viewport base gradient on its own CanvasLayer below the game canvas
	# (the ParallaxBackground base layer could not cover the viewport reliably).
	_add_base_canvas()
	# VFX2: the themed nebula sheets only cover a fixed camera-space window
	# (the pass-1/2 screenshots' hard horizontal seam was the nebula tile's
	# bottom edge). A second, much larger copy of the same nebula texture at
	# 0.5x parallax fills the rest of the viewport at low alpha, so the nebula
	# reads as one continuous field at every camera position.
	_add_nebula_backdrop()


## VFX2: oversized low-alpha copy of the current theme's nebula sheet, on its
## own parallax layer at 0.5x camera speed. Kept out of _kinds/_speeds so the
## W6 fingerprint / speed-uniqueness / pixel-signature gates keep measuring
## the themed layers only.
func _add_nebula_backdrop() -> void:
	var specs: Array = BackgroundThemes.layers_of(_theme_index)
	var neb_tex: Texture2D = null
	for spec in specs:
		if String(spec["kind"]) == BackgroundThemes.KIND_NEBULA:
			neb_tex = _texture_for(spec["kind"], int(spec["seed"]))
			break
	if neb_tex == null:
		return
	var layer := ParallaxLayer.new()
	layer.name = "layer_nebula_back"
	layer.motion_scale = Vector2(0.5, 0.5)
	# VFX2: the backdrop must cover the WHOLE viewport at every camera position.
	# A ParallaxLayer's children are drawn in camera space, so a fixed-size
	# sprite only covers a fixed camera-space window -- the pass-1/2 shots' hard
	# horizontal seam was the nebula tile's bottom edge. The nebula tile IS
	# seamless (periodic FBM lattices), so the fix is a mirrored tile grid:
	# 2x2 copies at 2x scale cover 2048x2048 px of camera space, far beyond any
	# reachable viewport (the player is unbounded but the camera follows it, so
	# the visible window is always ~viewport-sized). The mirror period MUST be
	# an exact multiple of the scaled tile size or the mirrored copies do not
	# line up and the tile boundaries cut across the viewport as hard lines.
	# (An earlier attempt stretched ONE copy to 1e6 px instead: that removed the
	# seams but smeared the 512-px noise into giant soft blobs and still left
	# the layer origin's edges visible -- the pass-2 shot's rectangular seam.
	# Mirrored tiling is the correct fix.)
	layer.motion_mirroring = Vector2(1024.0, 1024.0)
	layer.motion_offset = Vector2.ZERO
	layer.set_meta("base_offset", Vector2.ZERO)
	var sprite := Sprite2D.new()
	sprite.name = "tile"
	sprite.centered = false
	sprite.texture = neb_tex
	sprite.scale = Vector2(2.0, 2.0)
	sprite.modulate = Color(1, 1, 1, 0.5)
	layer.add_child(sprite)
	add_child(layer)


## VFX2: full-viewport deep-space gradient on a CanvasLayer BELOW the game
## canvas (layer -1). The ParallaxBackground base layer could not cover the
## viewport reliably (camera-space sprite window), so the base lives here
## instead: a CanvasLayer is always screen-aligned and never moves with the
## camera. Kept out of the ParallaxBackground child list, so the W6 layer
## gates (kinds/speeds/signatures) never see it.
func _add_base_canvas() -> void:
	if _base_canvas != null and is_instance_valid(_base_canvas):
		return
	_base_canvas = CanvasLayer.new()
	_base_canvas.name = "BaseCanvas"
	# VFX2: layer -2 -- BELOW the game canvas (layer 0) and below the themed
	# ParallaxBackground (layer -1), so the opaque base gradient sits behind
	# everything while still covering the full viewport. A CanvasLayer at layer
	# 0 would draw AFTER the game canvas and hide the world (pass-2 regression).
	_base_canvas.layer = -2
	# VFX2: a full-rect TextureRect with a 2x256 GradientTexture2D showed a
	# hard horizontal seam at the texture's bottom edge (the pass-2 shot's
	# grey/dark split): the stretched 256-px strip did not reach the viewport
	# bottom under `canvas_items` stretch. A ColorRect fills its rect with a
	# flat colour -- no texture sampling, no seam, and it is the cheapest
	# possible full-screen fill. The vertical depth cue now comes from the
	# nebula backdrop + vignette instead of this gradient.
	var rect := ColorRect.new()
	rect.name = "base"
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.color = BASE_GRADIENT_BOTTOM
	_base_canvas.add_child(rect)
	add_child(_base_canvas)


## VFX: one extra slow parallax layer of huge soft additive halos gives the
## backdrop cheap depth (glow blobs drift at 0.05x camera speed behind the
## themed layers). Deliberately kept out of _kinds/_speeds so the W6
## fingerprint / speed-uniqueness gates keep measuring the themed layers only;
## re-added after every apply_theme() because that call frees all children.
func _add_ambient_glow() -> void:
	var layer := ParallaxLayer.new()
	layer.name = "layer_glow"
	layer.motion_scale = Vector2(0.05, 0.05)
	layer.motion_mirroring = Vector2(1500, 1500)
	layer.motion_offset = Vector2.ZERO
	layer.set_meta("base_offset", Vector2.ZERO)
	var sprite := Sprite2D.new()
	sprite.name = "tile"
	sprite.centered = false
	sprite.scale = Vector2(9.0, 9.0)
	sprite.texture = GlowFx.glow_texture()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sprite.material = mat
	# Tint follows the theme's first authored layer so each wave's glow matches
	# its backdrop; alpha stays low so it reads as depth, not a light source.
	var tint := Color(0.55, 0.65, 0.95, 0.10)
	var specs: Array = BackgroundThemes.layers_of(_theme_index)
	if not specs.is_empty() and specs[0] is Dictionary:
		tint = (specs[0] as Dictionary)["tint"]
		tint.a = 0.10
	sprite.modulate = tint
	layer.add_child(sprite)
	add_child(layer)

## Structural fingerprint of the live backdrop: sorted layer kinds joined.
func layer_kinds() -> Array[String]:
	return _kinds.duplicate()

func layer_speeds() -> Array[float]:
	return _speeds.duplicate()

func fingerprint() -> String:
	var sorted := _kinds.duplicate()
	sorted.sort()
	return ";".join(sorted)

## Per-layer *rendered* statistics for the W6 gate. Each entry:
##   kind, tex_id (Object ID -> catches one shared texture instance),
##   pixhash (content hash of a 32x32 downsample -> catches two instances of
##   the same bitmap), w/h, mean_a, mean_lum, cover (fraction of pixels with
##   alpha > 0.02), modulate_a, scale.
## The previous gate read only layer_kinds(), a string array copied from the
## theme table, so a mutation that rendered three identical bitmaps still
## reported "6 structurally different kinds" (W6 review SCENE DEFECT-2).
func layer_signatures() -> Array:
	var out: Array = []
	for child in get_children():
		# VFX2: the ambient layers (glow / twinkle / nebula backdrop) are NOT
		# themed layers -- the W6 pixel gates measure the themed stack only.
		# Without this skip the backdrop's shared nebula texture instance shows
		# up as a duplicate kind ("nebula_back==nebula_sheet") and fails
		# bg_pixel_layers_distinct_within_theme.
		var cname := String(child.name)
		if cname == "layer_glow" or cname == "layer_twinkle" \
				or cname == "layer_nebula_back":
			continue
		var sprite := _tile_of(child)
		if sprite == null or sprite.texture == null:
			continue
		var img: Image = sprite.texture.get_image()
		var rec := {
			"kind": String(child.name).replace("layer_", ""),
			"tex_id": sprite.texture.get_instance_id(),
			"pixhash": 0,
			"w": 0, "h": 0,
			"mean_a": 0.0, "mean_lum": 0.0, "cover": 0.0,
			"modulate_a": sprite.modulate.a,
			"scale": sprite.scale.x,
		}
		if img != null:
			var s := _image_stats(img)
			rec["pixhash"] = int(s["hash"])
			rec["w"] = img.get_width()
			rec["h"] = img.get_height()
			rec["mean_a"] = float(s["mean_a"])
			rec["mean_lum"] = float(s["mean_lum"])
			rec["cover"] = float(s["cover"])
			# Composite numbers: what actually reaches the framebuffer.
			rec["eff_mean_lum"] = float(s["mean_lum"]) * float(s["mean_a"]) \
				* sprite.modulate.a
			rec["eff_line_a"] = float(s["mean_a"]) * sprite.modulate.a
			# Contrast of the ink itself (covered pixels only) after modulate:
			# the number a sparse line layer is actually judged by.
			rec["eff_cov_lum"] = float(s["cov_lum"]) * sprite.modulate.a
			rec["cov_a"] = float(s["cov_a"])
		out.append(rec)
	return out

static func _tile_of(layer: Node) -> Sprite2D:
	for c in layer.get_children():
		if c is Sprite2D:
			return c as Sprite2D
	return null

## 32x32 downsampled statistics + content hash of an image (CPU side, no GPU
## read-back: every texture here was built from an Image we still hold).
static func _image_stats(img: Image) -> Dictionary:
	var n := 32
	var sum_a := 0.0
	var sum_lum := 0.0
	var covered := 0
	var h := 2166136261
	for j in n:
		var y := int(float(j) / float(n) * float(img.get_height()))
		for i in n:
			var x := int(float(i) / float(n) * float(img.get_width()))
			var c := img.get_pixel(x, y)
			sum_a += c.a
			var l := 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			sum_lum += l * c.a
			if c.a > 0.02:
				covered += 1
			h = (h ^ int(c.r * 255.0)) * 16777619
			h = (h ^ int(c.g * 255.0)) * 16777619
			h = (h ^ int(c.b * 255.0)) * 16777619
			h = (h ^ int(c.a * 255.0)) * 16777619
			h = h & 0x7FFFFFFF
	var total := float(n * n)
	var cov_a := 0.0
	var cov_lum := 0.0
	if covered > 0:
		# Mean over *covered* pixels only. A sparse layer (a 1-px grid line every
		# 64 px) has a near-zero whole-tile mean yet a bright line; judging its
		# visibility by the tile mean made the dust-grid check measure density
		# instead of contrast.
		var cs := 0.0
		var cls := 0.0
		for j in n:
			var y := int(float(j) / float(n) * float(img.get_height()))
			for i in n:
				var x := int(float(i) / float(n) * float(img.get_width()))
				var c := img.get_pixel(x, y)
				if c.a > 0.02:
					cs += c.a
					cls += (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) * c.a
		cov_a = cs / float(covered)
		cov_lum = cls / float(covered)
	return {
		"hash": h,
		"mean_a": sum_a / total,
		"mean_lum": sum_lum / total,
		"cover": float(covered) / total,
		"cov_a": cov_a,
		"cov_lum": cov_lum,
	}

static func kind_catalog() -> Array[String]:
	return BackgroundThemes.kind_catalog()

# ------------------------------------------------------------------ internals

func _build_layer(spec: Dictionary) -> void:
	var kind := String(spec["kind"])
	var scale_v := float(spec["scale"])
	var layer := ParallaxLayer.new()
	layer.name = "layer_" + kind
	layer.motion_scale = Vector2(spec["speed"], spec["speed"])

	var sprite := Sprite2D.new()
	sprite.name = "tile"
	sprite.centered = false
	sprite.scale = Vector2(scale_v, scale_v)
	sprite.modulate = spec["tint"]
	sprite.texture = _texture_for(kind, int(spec["seed"]))
	var tile_size := sprite.texture.get_size() * scale_v
	if kind == BackgroundThemes.KIND_PLANET:
		# Mirror spacing scales with the sprite: a 60 % larger planet must also
		# appear less often, otherwise "bigger" reads as "same field, fatter"
		# (W6 review VISUAL F-06).
		layer.motion_mirroring = PLANET_MIRROR * Vector2(scale_v, scale_v)
	elif kind == BackgroundThemes.KIND_DEBRIS:
		layer.motion_mirroring = DEBRIS_MIRROR * Vector2(scale_v, scale_v)
	else:
		layer.motion_mirroring = Vector2(tile_size.x, tile_size.y)
	layer.motion_offset = Vector2(
		fmod(float(spec.get("offset_x", 0)), layer.motion_mirroring.x),
		fmod(float(spec.get("offset_y", 0)), layer.motion_mirroring.y))
	layer.set_meta("base_offset", layer.motion_offset)

	layer.add_child(sprite)
	add_child(layer)
	_kinds.append(kind)
	_speeds.append(float(spec["speed"]))

static func _texture_for(kind: String, seed: int) -> Texture2D:
	var cache_key := kind + ":" + str(seed)
	if _tex_cache.has(cache_key) and is_instance_valid(_tex_cache[cache_key]):
		return _tex_cache[cache_key]
	var tex := _build_texture(kind, seed)
	_tex_cache[cache_key] = tex
	return tex

## Build one texture without touching the cache. Shared by _texture_for() and
## the frame-sliced prewarm so both paths produce identical results.
static func _build_texture(kind: String, seed: int) -> Texture2D:
	match kind:
		BackgroundThemes.KIND_NEBULA:
			return ImageTexture.create_from_image(_nebula_tile(seed))
		BackgroundThemes.KIND_STAR_POINTS:
			return ImageTexture.create_from_image(_star_tile(seed, 150, 0.8, 2.4, false))
		BackgroundThemes.KIND_STAR_STREAKS:
			return ImageTexture.create_from_image(_star_tile(seed, 34, 1.0, 2.2, true))
		BackgroundThemes.KIND_DUST_GRID:
			return ImageTexture.create_from_image(_grid_tile(seed))
		BackgroundThemes.KIND_PLANET:
			return ImageTexture.create_from_image(_planet_tile(seed))
		BackgroundThemes.KIND_DEBRIS:
			return ImageTexture.create_from_image(_debris_tile(seed))
		BackgroundThemes.KIND_ICE_CRACKS:
			return ImageTexture.create_from_image(_ice_cracks_tile(seed))
		BackgroundThemes.KIND_LAVA_FLOW:
			return ImageTexture.create_from_image(_lava_flow_tile(seed))
		BackgroundThemes.KIND_BUBBLE_COLUMNS:
			return ImageTexture.create_from_image(_bubble_columns_tile(seed))
		BackgroundThemes.KIND_CITY_GRID:
			return ImageTexture.create_from_image(_city_grid_tile(seed))
		BackgroundThemes.KIND_SOLAR_FLARE:
			return ImageTexture.create_from_image(_solar_flare_tile(seed))
		_:
			return ImageTexture.create_from_image(_star_tile(seed, 120, 0.8, 2.0, false))

static func _rng(seed: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	return rng

static func _blank(size: int) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img

## Soft additive disc with wrap-around, so tiles stay seamless.
static func _disc(img: Image, cx: int, cy: int, radius: float, col: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var r := maxf(radius, 0.35)
	var ri := int(ceilf(r))
	for dy in range(-ri, ri + 1):
		for dx in range(-ri, ri + 1):
			var dist := sqrt(float(dx * dx + dy * dy))
			if dist > r:
				continue
			var falloff := clampf(1.0 - dist / r, 0.0, 1.0)
			var a := falloff * falloff * col.a
			var x := posmod(cx + dx, w)
			var y := posmod(cy + dy, h)
			var old := img.get_pixel(x, y)
			var na := minf(old.a + a, 1.0)
			if na <= 0.0001:
				img.set_pixel(x, y, Color(col.r, col.g, col.b, 0.0))
				continue
			# Source-over on RGB as well as alpha. The old code wrote the new
			# colour straight over the destination while only accumulating
			# alpha, so every later disc erased the shading drawn before it
			# (W6 review VISUAL F-10: debris rocks came out as flat two-tone
			# blobs and the planet's limb darkening was clipped).
			var w_new := a / na
			var w_old := old.a * (1.0 - a) / na
			var tot := w_new + w_old
			if tot <= 0.0:
				tot = 1.0
			img.set_pixel(x, y, Color(
				(old.r * w_old + col.r * w_new) / tot,
				(old.g * w_old + col.g * w_new) / tot,
				(old.b * w_old + col.b * w_new) / tot, na))

static func _star_tile(seed: int, count: int, rmin: float, rmax: float, streaks: bool) -> Image:
	var img := _blank(TILE)
	var rng := _rng(seed)
	for _i in count:
		var x := rng.randi_range(0, TILE - 1)
		var y := rng.randi_range(0, TILE - 1)
		var r := rng.randf_range(rmin, rmax)
		var warm := rng.randf()
		var col := Color(1.0, 0.92 + warm * 0.08, 0.78 + warm * 0.22,
			rng.randf_range(0.45, 1.0))
		_disc(img, x, y, r, col)
		if streaks:
			var length := rng.randi_range(8, 26)
			for k in range(1, length):
				var fade := 1.0 - float(k) / float(length)
				_disc(img, x, y + k, r * fade,
					Color(col.r, col.g, col.b, 0.22 * fade * fade))
	return img

## Periodic (tileable) value-noise lattice for one FBM octave.
static func _noise_lattice(rng: RandomNumberGenerator, n: int) -> PackedFloat32Array:
	var g := PackedFloat32Array()
	g.resize(n * n)
	for i in g.size():
		g[i] = rng.randf()
	return g

static func _noise_sample(g: PackedFloat32Array, n: int, u: float, v: float) -> float:
	# u,v in [0,1); the lattice wraps, so the tile is seamless in both axes.
	var fx := u * float(n)
	var fy := v * float(n)
	var x0 := int(floorf(fx)) % n
	var y0 := int(floorf(fy)) % n
	var x1 := (x0 + 1) % n
	var y1 := (y0 + 1) % n
	var tx := fx - floorf(fx)
	var ty := fy - floorf(fy)
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var a: float = g[y0 * n + x0]
	var b: float = g[y0 * n + x1]
	var c: float = g[y1 * n + x0]
	var d: float = g[y1 * n + x1]
	return lerp(lerp(a, b, tx), lerp(c, d, tx), ty)

## Nebula sheet: seeded FBM clouds with dust lanes and embedded hot spots.
##
## Generated at NEBULA_GEN_SIZE and upscaled to TILE. Periodic lattices keep
## the tile seamless. Generation is split into three phases -- _nebula_begin()
## (cheap: palette + noise lattices), _nebula_rows() (the per-pixel FBM loop,
## sliceable by row band) and _nebula_finish() (cheap: hot spots + upscale) --
## so the menu prewarm can pay the loop in ~3 ms slices instead of one
## 50-70 ms block mid-game (W6 review N-01 measured the old single-shot build
## at 53.6-73.7 ms per nebula theme, 2-3x the frame budget).
static func _nebula_begin(seed: int) -> Dictionary:
	var img := _blank(NEBULA_GEN_SIZE)
	var rng := _rng(seed)
	# Per-seed palette: this is the whole point of the fix -- three nebula
	# themes must be three different fields, not one bitmap tinted three ways.
	var hue := rng.randf()
	var job := {
		"seed": seed,
		"img": img,
		"rng": rng,
		"y": 0,
		"deep": Color.from_hsv(fposmod(hue + 0.62, 1.0), 0.62, 0.34),
		"body": Color.from_hsv(fposmod(hue, 1.0), 0.58, 0.86),
		"hot": Color.from_hsv(fposmod(hue + 0.11, 1.0), 0.34, 1.00),
		"oct_n": [4, 8, 16, 32],
		"lattices": [] as Array,
	}
	for n in job["oct_n"]:
		job["lattices"].append(_noise_lattice(rng, int(n)))
	job["warp"] = _noise_lattice(rng, 8)
	return job

## Render rows [y0, y1) of the FBM field into the job's image.
static func _nebula_rows(job: Dictionary, y0: int, y1: int) -> void:
	var size := NEBULA_GEN_SIZE
	var img: Image = job["img"]
	var lattices: Array = job["lattices"]
	var oct_n: Array = job["oct_n"]
	var warp: PackedFloat32Array = job["warp"]
	var deep: Color = job["deep"]
	var body: Color = job["body"]
	var hot: Color = job["hot"]
	for y in range(y0, y1):
		var v := float(y) / float(size)
		for x in size:
			var u := float(x) / float(size)
			# Domain warp breaks up the octopus look of plain FBM cheaply.
			var wu := fposmod(u + (_noise_sample(warp, 8, u, v) - 0.5) * 0.10, 1.0)
			var wv := fposmod(v + (_noise_sample(warp, 8, u, v) - 0.5) * 0.10, 1.0)
			var f := 0.0
			var amp := 0.55
			var norm := 0.0
			for o in lattices.size():
				var g: PackedFloat32Array = lattices[o]
				f += amp * _noise_sample(g, int(oct_n[o]), wu, wv)
				norm += amp
				amp *= 0.52
			f /= norm
			# Cloud body with dark dust lanes carved into the low end, and a
			# hard floor on alpha so the layer is never the ~1 %-of-white plate
			# the back.png version produced (W6 review VISUAL F-01).
			var t := clampf((f - 0.22) / 0.66, 0.0, 1.0)
			t = t * t * (3.0 - 2.0 * t)
			var lane := 1.0 - 0.55 * (1.0 - clampf((f - 0.05) / 0.30, 0.0, 1.0))
			var col := deep.lerp(body, t).lerp(hot, clampf((t - 0.72) / 0.28, 0.0, 1.0) * 0.75)
			col *= lane
			var a := clampf(0.34 + 0.66 * t, 0.0, 1.0)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a))

static func _nebula_finish(job: Dictionary) -> Image:
	var img: Image = job["img"]
	var rng: RandomNumberGenerator = job["rng"]
	var size := NEBULA_GEN_SIZE
	for _i in 26:
		var sx := rng.randi_range(0, size - 1)
		var sy := rng.randi_range(0, size - 1)
		_disc(img, sx, sy, rng.randf_range(0.7, 1.9),
			Color(1.0, 0.95, 0.86, rng.randf_range(0.5, 1.0)))
	img.resize(TILE, TILE, Image.INTERPOLATE_BILINEAR)
	return img

static func _nebula_tile(seed: int) -> Image:
	var job := _nebula_begin(seed)
	_nebula_rows(job, 0, NEBULA_GEN_SIZE)
	return _nebula_finish(job)

## Sensor-grid dust: orthogonal lines + intersection pips + ticks.
##
## The lines *are* this kind -- at the previous 0.055 alpha the theme tint
## (0.45-0.55) left 2.5-3.0 % on a 1-px line over a ~1 %-luminance backdrop, so
## the grid was arithmetically invisible and two themes silently lost a layer
## (W6 review SCENE DEFECT-3 / VISUAL F-04). 0.26 composites to 0.12-0.14.
static func _grid_tile(seed: int) -> Image:
	var img := _blank(TILE)
	var rng := _rng(seed)
	var step := 64
	var line := Color(0.65, 0.9, 0.95, 0.26)
	for x in range(0, TILE, step):
		for y in TILE:
			img.set_pixel(x, y, line)
	for y in range(0, TILE, step):
		for x in TILE:
			img.set_pixel(x, y, line)
	for gx in range(0, TILE, step):
		for gy in range(0, TILE, step):
			_disc(img, gx, gy, 2.6, Color(0.8, 1.0, 1.0, 0.42))
	for _i in 26:
		var tx := rng.randi_range(0, TILE - 1)
		var ty := rng.randi_range(0, TILE - 1)
		_disc(img, tx, ty, rng.randf_range(0.6, 1.4), Color(0.7, 0.95, 0.9, 0.30))
	return img

## Far gas giant with limb darkening, terminator and banded clouds.
## VFX2: added a cool atmospheric rim on the lit limb (a thin bright band just
## inside the silhouette edge) so the planet reads as a sphere with air around
## it instead of a flat disc.
static func _planet_tile(seed: int) -> Image:
	var size := 320
	var img := _blank(size)
	var rng := _rng(seed)
	var c := size / 2
	var radius := size * 0.36
	var base := Color(0.62, 0.58, 0.50)
	for y in range(int(c - radius) - 2, int(c + radius) + 2):
		for x in range(int(c - radius) - 2, int(c + radius) + 2):
			var dx := float(x - c)
			var dy := float(y - c)
			var d := sqrt(dx * dx + dy * dy)
			if d > radius:
				continue
			var z := sqrt(maxf(radius * radius - d * d, 0.0)) / radius
			var light := clampf(0.25 + 0.85 * ((-dx * 0.6 + dy * 0.5) / radius + 0.4), 0.0, 1.2)
			var band := 0.5 + 0.5 * sin(float(y) * 0.12 + 1.7 * sin(float(x) * 0.02))
			var col := base * (0.55 + 0.55 * band) * light
			# Atmospheric rim: strongest on the lit side, thin band at the edge.
			var edge := clampf((d - radius * 0.86) / (radius * 0.14), 0.0, 1.0)
			var lit := clampf((-dx * 0.6 + dy * 0.5) / radius + 0.55, 0.0, 1.0)
			var rim := edge * edge * (0.25 + 0.75 * lit)
			col = col.lerp(Color(0.62, 0.78, 1.0), rim * 0.55)
			col.a = clampf(z * 3.0, 0.0, 1.0)
			img.set_pixel(x, y, col)
	# Faint outer halo ring just past the silhouette (atmosphere glow).
	for y in range(int(c - radius) - 10, int(c + radius) + 10):
		for x in range(int(c - radius) - 10, int(c + radius) + 10):
			var dx := float(x - c)
			var dy := float(y - c)
			var d := sqrt(dx * dx + dy * dy)
			if d <= radius or d > radius + 9.0:
				continue
			var t := (d - radius) / 9.0
			var lit := clampf((-dx * 0.6 + dy * 0.5) / radius + 0.55, 0.0, 1.0)
			var a := (1.0 - t) * (1.0 - t) * 0.35 * (0.3 + 0.7 * lit)
			img.set_pixel(x, y, Color(0.62, 0.78, 1.0, a))
	for _i in 7:
		var cr := rng.randf_range(4.0, 16.0)
		var ang := rng.randf() * TAU
		var dist := rng.randf() * radius * 0.75
		_disc(img, int(c + cos(ang) * dist), int(c + sin(ang) * dist), cr,
			Color(0.25, 0.22, 0.20, 0.18))
	return img

## Lumpy rock silhouettes -- structurally different from point stars.
static func _debris_tile(seed: int) -> Image:
	var img := _blank(TILE)
	var rng := _rng(seed)
	for _i in 16:
		var cx := rng.randi_range(0, TILE - 1)
		var cy := rng.randi_range(0, TILE - 1)
		var core := rng.randf_range(7.0, 22.0)
		var lobes := rng.randi_range(4, 7)
		var shade := rng.randf_range(0.34, 0.58)
		for l in lobes:
			var ang := rng.randf() * TAU
			var off := rng.randf_range(0.0, core * 0.8)
			_disc(img, int(cx + cos(ang) * off), int(cy + sin(ang) * off),
				rng.randf_range(core * 0.45, core),
				Color(shade, shade * 0.96, shade * 0.92, 0.85))
		_disc(img, cx, cy, core * 0.35, Color(shade * 1.35, shade * 1.3, shade * 1.2, 0.5))
	return img

## Ice Rift: pale cracked-sheet layers over a faint frost-noise field.
## Random-walk crack polylines (wrap-aware, so the tile stays seamless) plus
## soft frost discs; the sheet itself is a periodic value-noise wash.
static func _ice_cracks_tile(seed: int) -> Image:
	var img := _blank(TILE)
	var rng := _rng(seed)
	var lattice := _noise_lattice(rng, 8)
	for y in TILE:
		for x in TILE:
			var n := _noise_sample(lattice, 8, float(x) / float(TILE),
				float(y) / float(TILE))
			var a := 0.06 + 0.14 * n
			img.set_pixel(x, y, Color(0.72, 0.85, 1.0, a))
	for _i in 14:
		var x := rng.randi_range(0, TILE - 1)
		var y := rng.randi_range(0, TILE - 1)
		var ang := rng.randf() * TAU
		var steps := rng.randi_range(6, 14)
		var px := x
		var py := y
		for _s in steps:
			ang += rng.randf_range(-0.7, 0.7)
			var len := rng.randf_range(8.0, 18.0)
			var nx := int(roundf(float(px) + cos(ang) * len))
			var ny := int(roundf(float(py) + sin(ang) * len))
			# Draw the segment in 1-px steps with wrap so cracks never clip.
			var dist := Vector2(nx - px, ny - py).length()
			var nsteps := maxi(1, int(dist))
			for k in range(1, nsteps + 1):
				var t := float(k) / float(nsteps)
				var cx := posmod(int(roundf(lerpf(float(px), float(nx), t))), TILE)
				var cy := posmod(int(roundf(lerpf(float(py), float(ny), t))), TILE)
				img.set_pixel(cx, cy, Color(0.88, 0.96, 1.0, 0.55))
				if k % 3 == 0:
					img.set_pixel(posmod(cx + 1, TILE), cy, Color(0.88, 0.96, 1.0, 0.30))
			px = nx
			py = ny
	for _i in 40:
		_disc(img, rng.randi_range(0, TILE - 1), rng.randi_range(0, TILE - 1),
			rng.randf_range(2.0, 6.0), Color(0.9, 0.97, 1.0, 0.35))
	return img

## Lava Foundry: horizontal magma glow bands (periodic noise, generated at
## 128 and upscaled like the nebula) plus rising ember discs with short
## upward streaks.
static func _lava_flow_tile(seed: int) -> Image:
	var size := 128
	var img := _blank(size)
	var rng := _rng(seed)
	var lattice := _noise_lattice(rng, 4)
	var warp := _noise_lattice(rng, 8)
	for y in size:
		for x in size:
			var u := float(x) / float(size)
			var v := float(y) / float(size)
			var wu := fposmod(u + (_noise_sample(warp, 8, u, v) - 0.5) * 0.12, 1.0)
			var band := 0.5 + 0.5 * sin((v * 6.0 + _noise_sample(lattice, 4, wu, v) * 2.2) * TAU)
			var flow := _noise_sample(lattice, 4, wu, v)
			var t := clampf(band * 0.65 + flow * 0.45 - 0.25, 0.0, 1.0)
			var col := Color(0.35, 0.05, 0.02).lerp(Color(1.0, 0.45, 0.08), t) \
				.lerp(Color(1.0, 0.85, 0.35), clampf((t - 0.72) / 0.28, 0.0, 1.0))
			img.set_pixel(x, y, Color(col.r, col.g, col.b, 0.30 + 0.55 * t))
	for _i in 26:
		var x := rng.randi_range(0, size - 1)
		var y := rng.randi_range(0, size - 1)
		var r := rng.randf_range(0.8, 2.2)
		_disc(img, x, y, r, Color(1.0, 0.7, 0.3, rng.randf_range(0.5, 0.95)))
		var length := rng.randi_range(3, 8)
		for k in range(1, length):
			var fade := 1.0 - float(k) / float(length)
			_disc(img, x, posmod(y - k, size), r * fade,
				Color(1.0, 0.55, 0.2, 0.30 * fade * fade))
	img.resize(TILE, TILE, Image.INTERPOLATE_BILINEAR)
	return img

## Bubble Abyss: deep-teal vertical gradient with rising bubble columns --
## soft discs stacked in seeded columns, each with a bright highlight offset.
static func _bubble_columns_tile(seed: int) -> Image:
	var img := _blank(TILE)
	var rng := _rng(seed)
	for y in TILE:
		var t := float(y) / float(TILE - 1)
		var col := Color(0.02, 0.22, 0.28).lerp(Color(0.05, 0.45, 0.48), t)
		for x in TILE:
			img.set_pixel(x, y, Color(col.r, col.g, col.b, 0.10 + 0.14 * t))
	var columns := rng.randi_range(9, 12)
	for _c in columns:
		var cx := rng.randi_range(12, TILE - 13)
		var y := rng.randi_range(0, TILE - 1)
		var count := rng.randi_range(5, 10)
		for _b in count:
			var r := rng.randf_range(2.0, 6.0)
			_disc(img, cx, y, r, Color(0.65, 0.95, 0.92, 0.45))
			_disc(img, posmod(cx - int(r * 0.35), TILE), posmod(y - int(r * 0.35), TILE),
				maxf(r * 0.35, 0.6), Color(1.0, 1.0, 1.0, 0.55))
			y = posmod(y - rng.randi_range(14, 26), TILE)
	return img

## Neon City: scrolling neon grid -- horizontal lines brighten toward the
## bottom (street level), verticals stay thin, window-light points flicker
## the palette between magenta and cyan.
static func _city_grid_tile(seed: int) -> Image:
	var img := _blank(TILE)
	var rng := _rng(seed)
	for y in range(0, TILE, 32):
		var t := float(y) / float(TILE - 1)
		var line := Color(0.85, 0.45, 1.0, 0.18 + 0.30 * t)
		for x in TILE:
			img.set_pixel(x, y, line)
			if y + 1 < TILE:
				img.set_pixel(x, y + 1, Color(line.r, line.g, line.b, line.a * 0.45))
	for x in range(0, TILE, 64):
		for y in TILE:
			img.set_pixel(x, y, Color(0.4, 0.9, 1.0, 0.22))
	for _i in 90:
		var wx := rng.randi_range(0, TILE - 1)
		var wy := rng.randi_range(0, TILE - 1)
		var warm := rng.randf() < 0.5
		var col := Color(1.0, 0.75, 0.4, 0.55) if warm else Color(0.5, 0.95, 1.0, 0.55)
		_disc(img, wx, wy, rng.randf_range(1.2, 2.6), col)
	for gx in range(0, TILE, 64):
		for gy in range(0, TILE, 32):
			_disc(img, gx, gy, 2.2, Color(1.0, 0.6, 1.0, 0.35))
	return img

## Solar Hive: radial flare pulses around seeded centres (concentric ring
## falloff) over a hex-cell dust lattice with gold cell outlines.
static func _solar_flare_tile(seed: int) -> Image:
	var img := _blank(TILE)
	var rng := _rng(seed)
	var centres: Array[Vector2] = []
	for _i in 4:
		centres.append(Vector2(rng.randf_range(0.15, 0.85) * TILE,
			rng.randf_range(0.15, 0.85) * TILE))
	for y in TILE:
		for x in TILE:
			var a := 0.0
			for c in centres:
				var d := Vector2(float(x), float(y)).distance_to(c)
				var ring := 0.5 + 0.5 * sin(d * 0.14 - float(c.x) * 0.01)
				a = maxf(a, ring * clampf(1.0 - d / 260.0, 0.0, 1.0) * 0.30)
			if a > 0.01:
				img.set_pixel(x, y, Color(1.0, 0.8, 0.4, a))
	var hex_r := 22.0
	var row_h := hex_r * 1.5
	var col_w := hex_r * sqrt(3.0)
	var row := 0
	var cy := 0.0
	while cy < TILE + hex_r:
		var cx := -hex_r if row % 2 == 1 else 0.0
		while cx < TILE + hex_r:
			for k in 6:
				var a0 := TAU * float(k) / 6.0 + PI / 6.0
				var a1 := TAU * float(k + 1) / 6.0 + PI / 6.0
				var p0 := Vector2(cx + cos(a0) * hex_r, cy + sin(a0) * hex_r)
				var p1 := Vector2(cx + cos(a1) * hex_r, cy + sin(a1) * hex_r)
				var dist := p0.distance_to(p1)
				var nsteps := maxi(1, int(dist))
				for s in range(1, nsteps + 1):
					var t := float(s) / float(nsteps)
					var px := posmod(int(roundf(lerpf(p0.x, p1.x, t))), TILE)
					var py := posmod(int(roundf(lerpf(p0.y, p1.y, t))), TILE)
					img.set_pixel(px, py, Color(1.0, 0.85, 0.45, 0.28))
			cx += col_w
		cy += row_h
		row += 1
	for _i in 30:
		_disc(img, rng.randi_range(0, TILE - 1), rng.randi_range(0, TILE - 1),
			rng.randf_range(1.0, 2.4), Color(1.0, 0.9, 0.6, 0.4))
	return img
