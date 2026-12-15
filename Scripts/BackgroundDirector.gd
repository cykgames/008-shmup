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

class_name BackgroundDirector

const TILE := 512
const PLANET_MIRROR := Vector2(1180, 1560)
const DEBRIS_MIRROR := Vector2(760, 980)

static var _tex_cache: Dictionary = {}

var _theme_index := 0
var _kinds: Array[String] = []
var _speeds: Array[float] = []

func _ready() -> void:
	layer = -1
	scroll_ignore_camera_zoom = true
	apply_theme(0)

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
	for spec in BackgroundThemes.layers_of(_theme_index):
		_build_layer(spec)

## Structural fingerprint of the live backdrop: sorted layer kinds joined.
func layer_kinds() -> Array[String]:
	return _kinds.duplicate()

func layer_speeds() -> Array[float]:
	return _speeds.duplicate()

func fingerprint() -> String:
	var sorted := _kinds.duplicate()
	sorted.sort()
	return ";".join(sorted)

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
		layer.motion_mirroring = PLANET_MIRROR
	elif kind == BackgroundThemes.KIND_DEBRIS:
		layer.motion_mirroring = DEBRIS_MIRROR
	else:
		layer.motion_mirroring = Vector2(tile_size.x, tile_size.y)
	layer.motion_offset = Vector2(
		fmod(float(spec.get("offset_x", 0)), layer.motion_mirroring.x),
		fmod(float(spec.get("offset_y", 0)), layer.motion_mirroring.y))

	layer.add_child(sprite)
	add_child(layer)
	_kinds.append(kind)
	_speeds.append(float(spec["speed"]))

static func _texture_for(kind: String, seed: int) -> Texture2D:
	var cache_key := kind + ":" + str(seed)
	if _tex_cache.has(cache_key):
		return _tex_cache[cache_key]
	var tex: Texture2D = null
	match kind:
		BackgroundThemes.KIND_NEBULA:
			tex = load("res://Sprites/back.png")
		BackgroundThemes.KIND_STAR_POINTS:
			tex = ImageTexture.create_from_image(_star_tile(seed, 150, 0.8, 2.4, false))
		BackgroundThemes.KIND_STAR_STREAKS:
			tex = ImageTexture.create_from_image(_star_tile(seed, 34, 1.0, 2.2, true))
		BackgroundThemes.KIND_DUST_GRID:
			tex = ImageTexture.create_from_image(_grid_tile(seed))
		BackgroundThemes.KIND_PLANET:
			tex = ImageTexture.create_from_image(_planet_tile(seed))
		BackgroundThemes.KIND_DEBRIS:
			tex = ImageTexture.create_from_image(_debris_tile(seed))
		_:
			tex = ImageTexture.create_from_image(_star_tile(seed, 120, 0.8, 2.0, false))
	_tex_cache[cache_key] = tex
	return tex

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
			var na := clampf(old.a + a, 0.0, 1.0)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, na))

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

## Sensor-grid dust: faint orthogonal lines + intersection pips + ticks.
static func _grid_tile(seed: int) -> Image:
	var img := _blank(TILE)
	var rng := _rng(seed)
	var step := 64
	var line := Color(0.65, 0.9, 0.95, 0.055)
	for x in range(0, TILE, step):
		for y in TILE:
			img.set_pixel(x, y, line)
	for y in range(0, TILE, step):
		for x in TILE:
			img.set_pixel(x, y, line)
	for gx in range(0, TILE, step):
		for gy in range(0, TILE, step):
			_disc(img, gx, gy, 2.2, Color(0.8, 1.0, 1.0, 0.30))
	for _i in 26:
		var tx := rng.randi_range(0, TILE - 1)
		var ty := rng.randi_range(0, TILE - 1)
		_disc(img, tx, ty, rng.randf_range(0.6, 1.4), Color(0.7, 0.95, 0.9, 0.22))
	return img

## Far gas giant with limb darkening, terminator and banded clouds.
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
			col.a = clampf(z * 3.0, 0.0, 1.0)
			img.set_pixel(x, y, col)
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
