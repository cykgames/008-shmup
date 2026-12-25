extends RefCounted
class_name EnemyArt
## Procedural sprite generation for the ENM roster (docs/design/enemies.md).
## No art bytes: every texture is pure pixel math. Grunts render internally
## at 128x128 and bosses at 256x256, then box-downsample 2x to the legacy
## output sizes (64x64 / 128x128), so edges are anti-aliased and hulls get
## a vertical 2-3 tone gradient, panel seams, rivets, a lit cockpit core,
## engine nozzles with glow, hardpoints and a top-down rim light.
## Chapter faction skins: skin 0 = legacy per-kind palette, 1..10 = one
## faction palette per chapter. make_texture(kind, skin, elite) caches per
## (kind, skin, elite); skin -1 (the default) resolves to active_skin, set
## via set_chapter(chapter) (0 = off, 1..10 clamped). Bosses keep the
## accent Color for core/trim glow and accept the same skin/elite args.
## Textures are built lazily in _ready() by the enemy scripts, so headless
## runs never touch a rendering server beyond ImageTexture creation.

static var _cache: Dictionary = {}
static var active_skin: int = 0

static func set_chapter(chapter: int) -> void:
	if chapter < 0:
		active_skin = 0
	elif chapter > 10:
		active_skin = 10
	else:
		active_skin = chapter

static func _resolve_skin(skin: int) -> int:
	if skin < 0:
		return active_skin
	if skin > 10:
		return 10
	return skin

static func _col(r: int, g: int, b: int, a: int = 255) -> Color:
	return Color(r / 255.0, g / 255.0, b / 255.0, a / 255.0)

static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)

static func _blend_px(img: Image, x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	if c.a <= 0.0:
		return
	var base := img.get_pixel(x, y)
	if c.a >= 1.0:
		img.set_pixel(x, y, c)
		return
	img.set_pixel(x, y, Color(
		base.r * (1.0 - c.a) + c.r * c.a,
		base.g * (1.0 - c.a) + c.g * c.a,
		base.b * (1.0 - c.a) + c.b * c.a,
		base.a * (1.0 - c.a) + c.a * c.a))

static func _fill_circle(img: Image, cx: float, cy: float, r: float, c: Color) -> void:
	var x0 := int(floor(cx - r - 1.0))
	var x1 := int(ceil(cx + r + 1.0))
	var y0 := int(floor(cy - r - 1.0))
	var y1 := int(ceil(cy + r + 1.0))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if Vector2(x + 0.5 - cx, y + 0.5 - cy).length() <= r:
				_px(img, x, y, c)

static func _fill_ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	var x0 := int(floor(cx - rx - 1.0))
	var x1 := int(ceil(cx + rx + 1.0))
	var y0 := int(floor(cy - ry - 1.0))
	var y1 := int(ceil(cy + ry + 1.0))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var q := Vector2((x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry)
			if q.length() <= 1.0:
				_px(img, x, y, c)

static func _in_poly(p: Vector2, poly: PackedVector2Array) -> bool:
	var inside := false
	var n := poly.size()
	for i in range(n):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		if (a.y > p.y) != (b.y > p.y):
			var x_at := a.x + (p.y - a.y) * (b.x - a.x) / (b.y - a.y)
			if p.x < x_at:
				inside = not inside
	return inside

static func _fill_poly(img: Image, poly: PackedVector2Array, c: Color) -> void:
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			if _in_poly(Vector2(x + 0.5, y + 0.5), poly):
				_px(img, x, y, c)

static func _stroke_poly(img: Image, poly: PackedVector2Array, c: Color, width: float) -> void:
	var n := poly.size()
	for i in range(n):
		_line(img, poly[i], poly[(i + 1) % n], c, width)

static func _line(img: Image, a: Vector2, b: Vector2, c: Color, width: float) -> void:
	var steps := int(maxf(absf(b.x - a.x), absf(b.y - a.y))) + 1
	for i in range(steps + 1):
		var p := a.lerp(b, float(i) / float(steps))
		_fill_circle(img, p.x, p.y, width * 0.5, c)

static func _fill_rect(img: Image, x0: int, y0: int, x1: int, y1: int, c: Color) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			_px(img, x, y, c)

static func _ring(img: Image, cx: float, cy: float, r: float, width: float, c: Color,
		a0: float = -PI, a1: float = PI) -> void:
	var x0 := int(floor(cx - r - width))
	var x1 := int(ceil(cx + r + width))
	var y0 := int(floor(cy - r - width))
	var y1 := int(ceil(cy + r + width))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2(x + 0.5 - cx, y + 0.5 - cy)
			if absf(d.length() - r) <= width * 0.5:
				var ang := d.angle()
				if a0 <= a1:
					if ang >= a0 and ang <= a1:
						_px(img, x, y, c)
				elif ang >= a0 or ang <= a1:
					_px(img, x, y, c)

static func _hex(cx: float, cy: float, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(6):
		var a := -PI / 2.0 + float(i) * TAU / 6.0
		pts.append(Vector2(cx + cos(a) * r, cy + sin(a) * r))
	return pts

static func _oct(cx: float, cy: float, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(8):
		var a := -PI / 2.0 + float(i) * TAU / 8.0
		pts.append(Vector2(cx + cos(a) * r, cy + sin(a) * r))
	return pts

## Vertical gradient fill of a polygon: top (lit) -> bottom (shadow).
static func _shade_poly(img: Image, poly: PackedVector2Array, top: Color, bottom: Color) -> void:
	var y_min := poly[0].y
	var y_max := poly[0].y
	for p in poly:
		y_min = minf(y_min, p.y)
		y_max = maxf(y_max, p.y)
	var span := maxf(y_max - y_min, 1.0)
	for y in range(img.get_height()):
		var t := clampf((float(y) + 0.5 - y_min) / span, 0.0, 1.0)
		var c := top.lerp(bottom, t)
		for x in range(img.get_width()):
			if _in_poly(Vector2(x + 0.5, y + 0.5), poly):
				_px(img, x, y, c)

static func _shade_circle(img: Image, cx: float, cy: float, r: float, top: Color, bottom: Color) -> void:
	var y0 := int(floor(cy - r - 1.0))
	var y1 := int(ceil(cy + r + 1.0))
	for y in range(y0, y1 + 1):
		var t := clampf((float(y) + 0.5 - (cy - r)) / maxf(2.0 * r, 1.0), 0.0, 1.0)
		var c := top.lerp(bottom, t)
		var x0 := int(floor(cx - r - 1.0))
		var x1 := int(ceil(cx + r + 1.0))
		for x in range(x0, x1 + 1):
			if Vector2(x + 0.5 - cx, y + 0.5 - cy).length() <= r:
				_px(img, x, y, c)

static func _shade_ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, top: Color, bottom: Color) -> void:
	var y0 := int(floor(cy - ry - 1.0))
	var y1 := int(ceil(cy + ry + 1.0))
	for y in range(y0, y1 + 1):
		var t := clampf((float(y) + 0.5 - (cy - ry)) / maxf(2.0 * ry, 1.0), 0.0, 1.0)
		var c := top.lerp(bottom, t)
		var x0 := int(floor(cx - rx - 1.0))
		var x1 := int(ceil(cx + rx + 1.0))
		for x in range(x0, x1 + 1):
			var q := Vector2((x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry)
			if q.length() <= 1.0:
				_px(img, x, y, c)

## Box-downsample 2x: average each 2x2 block into one pixel (AA edges).
static func _downsample2x(src: Image) -> Image:
	var dw := src.get_width() / 2
	var dh := src.get_height() / 2
	var dst := Image.create(dw, dh, false, Image.FORMAT_RGBA8)
	for y in range(dh):
		for x in range(dw):
			var c00 := src.get_pixel(x * 2, y * 2)
			var c10 := src.get_pixel(x * 2 + 1, y * 2)
			var c01 := src.get_pixel(x * 2, y * 2 + 1)
			var c11 := src.get_pixel(x * 2 + 1, y * 2 + 1)
			dst.set_pixel(x, y, Color(
				(c00.r + c10.r + c01.r + c11.r) * 0.25,
				(c00.g + c10.g + c01.g + c11.g) * 0.25,
				(c00.b + c10.b + c01.b + c11.b) * 0.25,
				(c00.a + c10.a + c01.a + c11.a) * 0.25))
	return dst

static func _finish_hi(hi: Image) -> ImageTexture:
	return ImageTexture.create_from_image(_downsample2x(hi))

## Lit cockpit: dark rim, trim core, white highlight offset toward light.
static func _cockpit(img: Image, cx: float, cy: float, r: float, trim: Color, elite: bool) -> void:
	_fill_circle(img, cx, cy, r + 2.0, _col(8, 8, 12))
	_fill_circle(img, cx, cy, r, trim)
	_fill_circle(img, cx - r * 0.3, cy - r * 0.3, r * 0.45, Color.WHITE)
	if elite:
		_ring(img, cx, cy, r + 4.0, 2.0, _col(255, 215, 90))

## Engine nozzle + glow at the rear (high y). Elite glow is brighter/wider.
static func _engine(img: Image, cx: float, cy: float, glow: Color, elite: bool) -> void:
	var gr := 9.0 if elite else 7.0
	_fill_circle(img, cx, cy, gr, Color(glow.r, glow.g, glow.b, 0.35))
	_fill_circle(img, cx, cy, 4.0, _col(20, 20, 24))
	_fill_circle(img, cx, cy, 2.5, glow)

## Gold crest diamond at the nose for elites.
static func _crest(img: Image, cx: float, cy: float) -> void:
	_fill_poly(img, PackedVector2Array([
		Vector2(cx, cy - 7.0), Vector2(cx + 5.0, cy), Vector2(cx, cy + 7.0), Vector2(cx - 5.0, cy)]),
		_col(255, 215, 90))
	_fill_circle(img, cx, cy, 2.0, Color.WHITE)

## Deterministic rivet dots along a segment (inset from the ends).
static func _rivets(img: Image, a: Vector2, b: Vector2, c: Color, count: int) -> void:
	if count <= 0:
		return
	for i in range(count):
		var t := 0.18 + 0.64 * (float(i) / float(maxi(count - 1, 1))) if count > 1 else 0.5
		var p := a.lerp(b, t)
		_fill_circle(img, p.x, p.y, 1.6, c)

## Rim light: lightened hull along the two nose edges (top-down light).
static func _rim_edges(img: Image, nose: Vector2, left: Vector2, right: Vector2, hull: Color) -> void:
	var light := hull.lightened(0.45)
	_line(img, nose, left, Color(light.r, light.g, light.b, 0.85), 3.0)
	_line(img, nose, right, Color(light.r, light.g, light.b, 0.85), 3.0)

## Legacy per-kind palette: outline, hull, panel, trim.
static func _base_palette(kind: String) -> Dictionary:
	match kind:
		"simple":
			return {"outline": _col(0, 0, 0), "hull": _col(40, 40, 48), "panel": _col(70, 70, 80), "trim": _col(200, 60, 60)}
		"weaver":
			return {"outline": _col(10, 60, 64), "hull": _col(18, 96, 100), "panel": _col(38, 176, 168), "trim": _col(120, 230, 220)}
		"tank":
			return {"outline": _col(30, 32, 40), "hull": _col(62, 66, 82), "panel": _col(112, 116, 134), "trim": _col(240, 150, 40)}
		"diver":
			return {"outline": _col(40, 0, 8), "hull": _col(178, 34, 52), "panel": _col(110, 16, 30), "trim": _col(255, 196, 120)}
		"sniper":
			return {"outline": _col(20, 4, 40), "hull": _col(112, 48, 190), "panel": _col(66, 26, 120), "trim": _col(230, 200, 255)}
		"kamikaze":
			return {"outline": _col(60, 16, 0), "hull": _col(255, 120, 20), "panel": _col(200, 70, 10), "trim": _col(255, 240, 160)}
		"orbiter":
			return {"outline": _col(0, 30, 10), "hull": _col(52, 168, 84), "panel": _col(24, 96, 48), "trim": _col(190, 255, 210)}
		"splitter", "splitter_shard":
			return {"outline": _col(50, 26, 0), "hull": _col(222, 158, 36), "panel": _col(150, 96, 16), "trim": _col(255, 236, 170)}
		"bomber":
			return {"outline": _col(16, 4, 28), "hull": _col(84, 44, 130), "panel": _col(48, 22, 80), "trim": _col(255, 120, 220)}
		"mine":
			return {"outline": _col(10, 10, 14), "hull": _col(30, 30, 36), "panel": _col(52, 52, 60), "trim": _col(255, 60, 60)}
		"shielded":
			return {"outline": _col(2, 10, 40), "hull": _col(36, 84, 200), "panel": _col(18, 44, 120), "trim": _col(160, 210, 255)}
		"turret":
			return {"outline": _col(10, 10, 14), "hull": _col(96, 100, 110), "panel": _col(52, 54, 62), "trim": _col(255, 80, 80)}
		"carrier":
			return {"outline": _col(14, 16, 4), "hull": _col(108, 116, 52), "panel": _col(60, 66, 28), "trim": _col(220, 255, 120)}
		"stealth":
			return {"outline": _col(6, 8, 12), "hull": _col(38, 44, 56), "panel": _col(20, 24, 32), "trim": _col(80, 240, 255)}
		"lancer":
			return {"outline": _col(12, 14, 18), "hull": _col(168, 176, 190), "panel": _col(90, 96, 110), "trim": _col(255, 60, 60)}
		_:
			return {"outline": _col(0, 0, 0), "hull": _col(200, 60, 60), "panel": _col(140, 30, 30), "trim": _col(255, 200, 120)}

## Chapter faction skin 1..10: hull, panel, trim, outline, glow.
static func _skin_def(skin: int) -> Dictionary:
	match skin:
		1: # Dawn Patrol: silver / teal
			return {"hull": _col(168, 182, 190), "panel": _col(110, 130, 140), "trim": _col(64, 200, 190), "outline": _col(40, 52, 60), "glow": _col(140, 240, 230)}
		2: # Rim Runners: rust / amber
			return {"hull": _col(168, 96, 52), "panel": _col(110, 58, 32), "trim": _col(255, 176, 64), "outline": _col(52, 28, 16), "glow": _col(255, 200, 110)}
		3: # Dust Tempest: sand / steel
			return {"hull": _col(196, 172, 128), "panel": _col(140, 118, 84), "trim": _col(190, 200, 210), "outline": _col(70, 58, 40), "glow": _col(230, 220, 180)}
		4: # Ember Storm: charcoal / red-orange
			return {"hull": _col(52, 48, 52), "panel": _col(32, 30, 34), "trim": _col(255, 90, 40), "outline": _col(16, 14, 16), "glow": _col(255, 140, 60)}
		5: # Titan's Shadow: slate / violet
			return {"hull": _col(96, 100, 128), "panel": _col(60, 62, 88), "trim": _col(168, 120, 255), "outline": _col(32, 32, 48), "glow": _col(200, 160, 255)}
		6: # Frost Rift: white / ice-cyan
			return {"hull": _col(225, 240, 248), "panel": _col(170, 210, 230), "trim": _col(80, 210, 255), "outline": _col(90, 130, 150), "glow": _col(180, 245, 255)}
		7: # Magma Foundry: basalt / lava-orange
			return {"hull": _col(58, 50, 48), "panel": _col(36, 30, 28), "trim": _col(255, 120, 30), "outline": _col(20, 16, 14), "glow": _col(255, 170, 60)}
		8: # Neon Sprawl: indigo / hot-pink + cyan
			return {"hull": _col(52, 48, 120), "panel": _col(32, 28, 80), "trim": _col(255, 46, 136), "outline": _col(16, 14, 40), "glow": _col(46, 232, 255)}
		9: # Hive Depths: chitin-green / acid-yellow
			return {"hull": _col(84, 120, 52), "panel": _col(52, 80, 32), "trim": _col(220, 255, 60), "outline": _col(28, 44, 16), "glow": _col(190, 255, 120)}
		10: # Solar Crucible: white / gold
			return {"hull": _col(240, 236, 220), "panel": _col(200, 190, 160), "trim": _col(255, 200, 60), "outline": _col(120, 100, 50), "glow": _col(255, 230, 140)}
		_:
			return {}

## Effective palette for a grunt: skin 0 = per-kind legacy, 1..10 = faction.
## Elite shifts trim toward gold and brightens the engine glow.
static func _palette_for(kind: String, skin: int, elite: bool) -> Dictionary:
	var pal := _base_palette(kind)
	var glow: Color = (pal["trim"] as Color).lightened(0.3)
	if skin > 0:
		var s := _skin_def(skin)
		pal = {"outline": s["outline"], "hull": s["hull"], "panel": s["panel"], "trim": s["trim"]}
		glow = s["glow"]
	if elite:
		var gold := _col(255, 215, 90)
		pal["trim"] = (pal["trim"] as Color).lerp(gold, 0.75)
		glow = gold.lightened(0.2)
	pal["glow"] = glow
	return pal

## Elite convenience helper for enemy scripts.
static func make_elite_texture(kind: String, skin: int = -1) -> ImageTexture:
	return make_texture(kind, skin, true)

## 64x64 grunt texture (rendered at 128x128, downsampled 2x). Nose -Y,
## center (32,32) in output space. skin -1 = active_skin, 0 = legacy.
static func make_texture(kind: String, skin: int = -1, elite: bool = false) -> ImageTexture:
	var s := _resolve_skin(skin)
	var key := "grunt_%s_%d_%d" % [kind, s, 1 if elite else 0]
	if _cache.has(key):
		return _cache[key]
	var pal := _palette_for(kind, s, elite)
	var outline: Color = pal["outline"]
	var hull: Color = pal["hull"]
	var panel: Color = pal["panel"]
	var trim: Color = pal["trim"]
	var glow: Color = pal["glow"]
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	match kind:
		"simple":
			var body := PackedVector2Array([Vector2(64, 20), Vector2(88, 88), Vector2(64, 72), Vector2(40, 88)])
			_shade_poly(img, body, hull.lightened(0.3), hull.darkened(0.3))
			_stroke_poly(img, body, outline, 4.0)
			_line(img, Vector2(64, 20), Vector2(64, 72), panel, 4.0)
			_rivets(img, Vector2(64, 20), Vector2(88, 88), panel.lightened(0.3), 3)
			_rivets(img, Vector2(64, 20), Vector2(40, 88), panel.lightened(0.3), 3)
			_rim_edges(img, Vector2(64, 20), Vector2(88, 88), Vector2(40, 88), hull)
			_cockpit(img, 64, 44, 6.0, trim, elite)
			_engine(img, 64, 88, glow, elite)
			if elite:
				_crest(img, 64, 26)
		"weaver":
			var body := PackedVector2Array([Vector2(64, 12), Vector2(96, 76), Vector2(64, 58), Vector2(32, 76)])
			_shade_poly(img, body, hull.lightened(0.3), hull.darkened(0.3))
			_stroke_poly(img, body, outline, 4.0)
			_line(img, Vector2(64, 12), Vector2(96, 76), trim, 3.0)
			_line(img, Vector2(64, 12), Vector2(32, 76), trim, 3.0)
			_line(img, Vector2(64, 12), Vector2(64, 58), panel, 4.0)
			_rim_edges(img, Vector2(64, 12), Vector2(96, 76), Vector2(32, 76), hull)
			_cockpit(img, 64, 40, 6.0, trim, elite)
			_engine(img, 64, 72, glow, elite)
			if elite:
				_crest(img, 64, 20)
		"tank":
			var body := _hex(64, 64, 44.0)
			_shade_poly(img, body, hull.lightened(0.25), hull.darkened(0.3))
			_stroke_poly(img, body, outline, 4.0)
			_fill_poly(img, _hex(64, 64, 28.0), panel)
			_stroke_poly(img, _hex(64, 64, 28.0), outline, 3.0)
			for i in range(6):
				var a := -PI / 2.0 + float(i) * TAU / 6.0
				_rivets(img, Vector2(64, 64) + Vector2(cos(a), sin(a)) * 28.0,
					Vector2(64, 64) + Vector2(cos(a), sin(a)) * 42.0, panel.lightened(0.3), 2)
			_cockpit(img, 64, 64, 9.0, trim, elite)
			_engine(img, 64, 104, glow, elite)
			if elite:
				_crest(img, 64, 24)
		"diver":
			var body := PackedVector2Array([Vector2(64, 8), Vector2(92, 80), Vector2(76, 68),
				Vector2(64, 104), Vector2(52, 68), Vector2(36, 80)])
			_shade_poly(img, body, hull.lightened(0.3), hull.darkened(0.3))
			_stroke_poly(img, body, outline, 4.0)
			_line(img, Vector2(64, 8), Vector2(64, 104), panel, 4.0)
			_rivets(img, Vector2(64, 8), Vector2(92, 80), panel.lightened(0.3), 3)
			_rivets(img, Vector2(64, 8), Vector2(36, 80), panel.lightened(0.3), 3)
			_rim_edges(img, Vector2(64, 8), Vector2(92, 80), Vector2(36, 80), hull)
			_cockpit(img, 64, 44, 6.0, trim, elite)
			_engine(img, 64, 100, glow, elite)
			if elite:
				_crest(img, 64, 16)
		"sniper":
			_shade_ellipse(img, 64, 60, 28, 20, hull.lightened(0.3), hull.darkened(0.3))
			_ring(img, 64, 60, 28.0, 3.0, outline)
			_fill_ellipse(img, 64, 60, 20, 13, panel)
			_cockpit(img, 64, 60, 8.0, trim, elite)
			for leg in [Vector2(40, 76), Vector2(64, 80), Vector2(88, 76)]:
				var foot := Vector2(leg.x + (leg.x - 64.0) * 0.5, 112.0)
				_line(img, leg, foot, panel, 6.0)
				_fill_circle(img, foot.x, foot.y, 4.0, outline)
			_fill_rect(img, 60, 16, 68, 44, panel)
			_fill_circle(img, 64, 16, 6.0, trim)
			if elite:
				_crest(img, 64, 12)
		"kamikaze":
			for i in range(8):
				var a := float(i) * TAU / 8.0
				_line(img, Vector2(64, 64) + Vector2(cos(a), sin(a)) * 20.0,
					Vector2(64, 64) + Vector2(cos(a), sin(a)) * 36.0, panel, 6.0)
			_shade_circle(img, 64, 64, 20.0, hull.lightened(0.3), hull.darkened(0.3))
			_ring(img, 64, 64, 20.0, 3.0, outline)
			_ring(img, 64, 64, 13.0, 2.0, panel)
			_cockpit(img, 64, 64, 8.0, trim, elite)
			if elite:
				_crest(img, 64, 44)
		"orbiter":
			_ring(img, 64, 64, 36.0, 8.0, hull)
			_ring(img, 64, 64, 36.0, 2.0, outline)
			_ring(img, 64, 64, 28.0, 2.0, panel)
			_shade_circle(img, 64, 64, 12.0, hull.lightened(0.3), hull.darkened(0.3))
			_cockpit(img, 64, 64, 6.0, trim, elite)
			for i in range(3):
				var a := float(i) * TAU / 3.0
				_fill_circle(img, 64 + cos(a) * 36.0, 64 + sin(a) * 36.0, 6.0, trim)
				_fill_circle(img, 64 + cos(a) * 36.0, 64 + sin(a) * 36.0, 2.5, Color.WHITE)
			if elite:
				_crest(img, 64, 28)
		"splitter":
			_shade_circle(img, 64, 64, 40.0, hull.lightened(0.3), hull.darkened(0.3))
			for a_deg in [90.0, 210.0, 330.0]:
				var a := deg_to_rad(a_deg)
				_fill_circle(img, 64 + cos(a) * 20.0, 64 + sin(a) * 20.0, 18.0, hull)
			_ring(img, 64, 64, 40.0, 3.0, outline)
			for a_deg in [90.0, 210.0, 330.0]:
				var a2 := deg_to_rad(a_deg)
				_line(img, Vector2(64, 64), Vector2(64, 64) + Vector2(cos(a2), sin(a2)) * 34.0, panel, 4.0)
			_cockpit(img, 64, 64, 12.0, trim, elite)
			_engine(img, 64, 100, glow, elite)
			if elite:
				_crest(img, 64, 28)
		"splitter_shard":
			_shade_circle(img, 64, 64, 20.0, hull.lightened(0.3), hull.darkened(0.3))
			_ring(img, 64, 64, 20.0, 3.0, outline)
			_cockpit(img, 64, 64, 8.0, trim, elite)
			if elite:
				_crest(img, 64, 44)
		"bomber":
			_shade_poly(img, PackedVector2Array([Vector2(16, 40), Vector2(112, 40), Vector2(112, 80), Vector2(16, 80)]),
				hull.lightened(0.3), hull.darkened(0.3))
			_stroke_poly(img, PackedVector2Array([Vector2(16, 40), Vector2(112, 40), Vector2(112, 80), Vector2(16, 80)]), outline, 4.0)
			_fill_rect(img, 16, 40, 112, 46, trim)
			_fill_rect(img, 36, 80, 52, 92, panel)
			_fill_rect(img, 76, 80, 92, 92, panel)
			_line(img, Vector2(64, 40), Vector2(64, 80), panel, 4.0)
			_rivets(img, Vector2(16, 40), Vector2(112, 40), panel.lightened(0.3), 5)
			_cockpit(img, 64, 60, 8.0, trim, elite)
			_engine(img, 44, 88, glow, elite)
			_engine(img, 84, 88, glow, elite)
			if elite:
				_crest(img, 64, 36)
		"mine":
			for i in range(8):
				var a := float(i) * TAU / 8.0
				_line(img, Vector2(64, 64) + Vector2(cos(a), sin(a)) * 12.0,
					Vector2(64, 64) + Vector2(cos(a), sin(a)) * 22.0, panel, 4.0)
			_shade_circle(img, 64, 64, 12.0, hull.lightened(0.3), hull.darkened(0.3))
			_ring(img, 64, 64, 12.0, 3.0, outline)
			_cockpit(img, 64, 64, 5.0, trim, elite)
			if elite:
				_crest(img, 64, 44)
		"shielded":
			var body := PackedVector2Array([Vector2(64, 20), Vector2(100, 44), Vector2(100, 84),
				Vector2(64, 108), Vector2(28, 84), Vector2(28, 44)])
			_shade_poly(img, body, hull.lightened(0.3), hull.darkened(0.3))
			_stroke_poly(img, body, outline, 4.0)
			_line(img, Vector2(64, 20), Vector2(64, 108), panel, 4.0)
			_rivets(img, Vector2(64, 20), Vector2(100, 44), panel.lightened(0.3), 3)
			_rivets(img, Vector2(64, 20), Vector2(28, 44), panel.lightened(0.3), 3)
			_rim_edges(img, Vector2(64, 20), Vector2(100, 44), Vector2(28, 44), hull)
			_cockpit(img, 64, 64, 10.0, trim, elite)
			_ring(img, 64, 64, 52.0, 10.0, Color(0.55, 0.87, 1.0, 0.7), -PI / 2.0 - deg_to_rad(60.0),
				-PI / 2.0 + deg_to_rad(60.0))
			_engine(img, 64, 104, glow, elite)
			if elite:
				_crest(img, 64, 26)
		"turret":
			var body := _oct(64, 72, 40.0)
			_shade_poly(img, body, hull.lightened(0.3), hull.darkened(0.3))
			_stroke_poly(img, body, outline, 4.0)
			_fill_poly(img, _oct(64, 72, 24.0), panel)
			_stroke_poly(img, _oct(64, 72, 24.0), outline, 3.0)
			_fill_rect(img, 58, 16, 70, 60, panel)
			_fill_rect(img, 58, 16, 70, 22, trim)
			_fill_circle(img, 64, 16, 6.0, trim)
			_cockpit(img, 64, 72, 8.0, trim, elite)
			_engine(img, 64, 108, glow, elite)
			if elite:
				_crest(img, 64, 12)
		"carrier":
			var body := PackedVector2Array([Vector2(64, 4), Vector2(116, 52), Vector2(104, 116),
				Vector2(24, 116), Vector2(12, 52)])
			_shade_poly(img, body, hull.lightened(0.3), hull.darkened(0.3))
			_stroke_poly(img, body, outline, 4.0)
			_fill_rect(img, 16, 52, 36, 64, panel)
			_fill_rect(img, 92, 52, 112, 64, panel)
			_line(img, Vector2(64, 4), Vector2(64, 116), panel, 4.0)
			_rivets(img, Vector2(64, 4), Vector2(116, 52), panel.lightened(0.3), 3)
			_rivets(img, Vector2(64, 4), Vector2(12, 52), panel.lightened(0.3), 3)
			_rim_edges(img, Vector2(64, 4), Vector2(116, 52), Vector2(12, 52), hull)
			_cockpit(img, 64, 60, 8.0, trim, elite)
			_engine(img, 44, 112, glow, elite)
			_engine(img, 84, 112, glow, elite)
			if elite:
				_crest(img, 64, 12)
		"stealth":
			var body := PackedVector2Array([Vector2(64, 12), Vector2(100, 88), Vector2(64, 68), Vector2(28, 88)])
			_shade_poly(img, body, hull.lightened(0.3), hull.darkened(0.3))
			_stroke_poly(img, body, outline, 4.0)
			_line(img, Vector2(64, 12), Vector2(100, 88), trim, 3.0)
			_line(img, Vector2(64, 12), Vector2(28, 88), trim, 3.0)
			_rim_edges(img, Vector2(64, 12), Vector2(100, 88), Vector2(28, 88), hull)
			_cockpit(img, 64, 44, 6.0, trim, elite)
			_engine(img, 64, 84, glow, elite)
			if elite:
				_crest(img, 64, 20)
		"lancer":
			var body := PackedVector2Array([Vector2(4, 16), Vector2(80, 4), Vector2(108, 16), Vector2(80, 28)])
			_shade_poly(img, body, hull.lightened(0.3), hull.darkened(0.3))
			_stroke_poly(img, body, outline, 4.0)
			_line(img, Vector2(4, 16), Vector2(108, 16), panel, 3.0)
			_rim_edges(img, Vector2(80, 4), Vector2(108, 16), Vector2(4, 16), hull)
			_fill_circle(img, 100, 16, 5.0, trim)
			_fill_circle(img, 100, 16, 2.0, Color.WHITE)
			if elite:
				_crest(img, 100, 16)
		_:
			_shade_circle(img, 64, 64, 24.0, hull.lightened(0.3), hull.darkened(0.3))
			_ring(img, 64, 64, 24.0, 3.0, outline)
			_cockpit(img, 64, 64, 8.0, trim, elite)
	var tex := _finish_hi(img)
	_cache[key] = tex
	return tex

## 16x16 enemy bullet (rendered at 32x32, downsampled 2x): soft outer
## glow, darkened mid ring, lit core, white highlight. Same output size.
static func make_bullet_texture(color: Color) -> ImageTexture:
	var key := "bullet_" + color.to_html()
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	_fill_circle(img, 16, 16, 15.0, Color(color.r, color.g, color.b, 0.25))
	_fill_circle(img, 16, 16, 11.0, color.darkened(0.35))
	_fill_circle(img, 16, 16, 8.0, color)
	_fill_circle(img, 16, 16, 5.0, color.lightened(0.35))
	_fill_circle(img, 16, 16, 3.0, Color.WHITE)
	_fill_circle(img, 14, 14, 1.5, Color.WHITE)
	var tex := _finish_hi(img)
	_cache[key] = tex
	return tex

## Boss hull/panel/outline: kind base, blended toward the chapter skin
## when skin > 0. Accent always drives core/trim glow (caller-supplied).
static func _boss_palette(kind: String, skin: int) -> Dictionary:
	var base: Dictionary
	match kind:
		"boss_hornet":
			base = {"hull": _col(242, 194, 48), "panel": _col(26, 20, 8), "outline": _col(120, 90, 20)}
		"boss_warden":
			base = {"hull": _col(90, 120, 168), "panel": _col(56, 80, 122), "outline": _col(30, 48, 80)}
		"boss_goliath":
			base = {"hull": _col(110, 90, 70), "panel": _col(74, 59, 46), "outline": _col(48, 38, 28)}
		"boss_tempest":
			base = {"hull": _col(46, 74, 110), "panel": _col(30, 50, 80), "outline": _col(20, 34, 56)}
		"boss_tyrant":
			base = {"hull": _col(122, 106, 158), "panel": _col(78, 66, 112), "outline": _col(48, 40, 72)}
		"boss_frost":
			base = {"hull": _col(191, 232, 244), "panel": _col(127, 196, 220), "outline": _col(90, 150, 180)}
		"boss_magma":
			base = {"hull": _col(46, 34, 36), "panel": _col(30, 22, 24), "outline": _col(16, 12, 12)}
		"boss_leviathan":
			base = {"hull": _col(30, 94, 110), "panel": _col(18, 60, 72), "outline": _col(10, 36, 44)}
		"boss_neon":
			base = {"hull": _col(20, 20, 40), "panel": _col(12, 12, 28), "outline": _col(255, 46, 136)}
		"boss_hivemind":
			base = {"hull": _col(58, 42, 24), "panel": _col(36, 26, 14), "outline": _col(20, 14, 8)}
		_:
			base = {"hull": _col(120, 120, 130), "panel": _col(80, 80, 90), "outline": _col(40, 40, 48)}
	if skin > 0:
		var s := _skin_def(skin)
		base["hull"] = (base["hull"] as Color).lerp(s["hull"], 0.55)
		base["panel"] = (base["panel"] as Color).lerp(s["panel"], 0.55)
	return base

## 128x128 boss texture (rendered at 256x256, downsampled 2x). Accent
## drives core/trim glow; skin -1 = active_skin, 0 = legacy motif colors.
static func make_boss_texture(kind: String, accent: Color, skin: int = -1, elite: bool = false) -> ImageTexture:
	var s := _resolve_skin(skin)
	var key := "boss_%s_%s_%d_%d" % [kind, accent.to_html(), s, 1 if elite else 0]
	if _cache.has(key):
		return _cache[key]
	var pal := _boss_palette(kind, s)
	var hull: Color = pal["hull"]
	var panel: Color = pal["panel"]
	var outline: Color = pal["outline"]
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	match kind:
		"boss_hornet":
			# Segmented abdomen (bottom), thorax, head with stinger (top).
			_shade_ellipse(img, 128, 168, 60, 36, hull.lightened(0.25), hull.darkened(0.3))
			for i in range(4):
				_fill_rect(img, 80 + i * 24, 136, 92 + i * 24, 200, panel)
			_fill_poly(img, PackedVector2Array([Vector2(128, 204), Vector2(116, 252), Vector2(140, 252)]), _col(200, 200, 208))
			_fill_poly(img, PackedVector2Array([Vector2(84, 140), Vector2(28, 108), Vector2(72, 168)]), panel)
			_fill_poly(img, PackedVector2Array([Vector2(172, 140), Vector2(228, 108), Vector2(184, 168)]), panel)
			_shade_circle(img, 128, 104, 28.0, hull.lightened(0.3), hull.darkened(0.3))
			_ring(img, 128, 104, 28.0, 4.0, outline)
			_shade_circle(img, 128, 76, 16.0, hull.lightened(0.3), hull.darkened(0.3))
			_fill_circle(img, 128, 76, 16.0, panel)
			_fill_circle(img, 128, 76, 9.0, accent)
			_fill_circle(img, 120, 72, 4.0, _col(255, 60, 60))
			_fill_circle(img, 136, 72, 4.0, _col(255, 60, 60))
			_engine(img, 128, 200, accent, elite)
			if elite:
				_crest(img, 128, 56)
		"boss_warden":
			# Gate ring with 4 spokes and a lit hub.
			_ring(img, 128, 128, 104.0, 16.0, hull)
			_ring(img, 128, 128, 104.0, 4.0, outline)
			for i in range(4):
				var a := float(i) * TAU / 4.0
				_line(img, Vector2(128, 128), Vector2(128, 128) + Vector2(cos(a), sin(a)) * 104.0, panel, 8.0)
				_fill_rect(img, int(128 + cos(a) * 104.0) - 10, int(128 + sin(a) * 104.0) - 10,
					int(128 + cos(a) * 104.0) + 10, int(128 + sin(a) * 104.0) + 10, outline)
			_shade_circle(img, 128, 128, 36.0, hull.lightened(0.3), hull.darkened(0.3))
			_ring(img, 128, 128, 36.0, 4.0, outline)
			_fill_circle(img, 128, 128, 18.0, accent)
			_fill_circle(img, 128, 128, 7.0, Color.WHITE)
			if elite:
				_ring(img, 128, 128, 118.0, 4.0, _col(255, 215, 90))
		"boss_goliath":
			# Rocky decagon with crater vents and accent seams.
			var pts := PackedVector2Array()
			for i in range(10):
				var a := float(i) * TAU / 10.0
				var r := 100.0 + float((i * 37) % 15) - 7.0
				pts.append(Vector2(128, 128) + Vector2(cos(a), sin(a)) * r)
			_shade_poly(img, pts, hull.lightened(0.25), hull.darkened(0.3))
			_stroke_poly(img, pts, outline, 6.0)
			for i in range(5):
				var a2 := float(i) * TAU / 5.0 + 0.4
				_line(img, Vector2(128, 128), Vector2(128, 128) + Vector2(cos(a2), sin(a2)) * 68.0, accent, 6.0)
			for i in range(4):
				var a3 := float(i) * TAU / 4.0 + 0.8
				_fill_circle(img, 128 + cos(a3) * 52.0, 128 + sin(a3) * 52.0, 10.0, panel)
				_fill_circle(img, 128 + cos(a3) * 52.0, 128 + sin(a3) * 52.0, 4.0, accent)
			_shade_circle(img, 128, 128, 22.0, hull.lightened(0.3), hull.darkened(0.3))
			_fill_circle(img, 128, 128, 10.0, accent)
			if elite:
				_crest(img, 128, 32)
		"boss_tempest":
			# Storm core with three rotating rings and spiral arms.
			_shade_circle(img, 128, 128, 60.0, hull.lightened(0.3), hull.darkened(0.3))
			_ring(img, 128, 128, 60.0, 4.0, outline)
			for r in [76.0, 88.0, 100.0]:
				_ring(img, 128, 128, r, 6.0, accent)
			for i in range(3):
				var a := float(i) * TAU / 3.0
				_line(img, Vector2(128, 128) + Vector2(cos(a), sin(a)) * 60.0,
					Vector2(128, 128) + Vector2(cos(a + 0.6), sin(a + 0.6)) * 100.0, panel, 8.0)
			_fill_circle(img, 128, 128, 20.0, accent)
			_fill_circle(img, 128, 128, 8.0, Color.WHITE)
			if elite:
				_ring(img, 128, 128, 112.0, 4.0, _col(255, 215, 90))
		"boss_tyrant":
			# Crown-jagged hull with three eye cores.
			var body := PackedVector2Array([Vector2(20, 220), Vector2(236, 220), Vector2(200, 120),
				Vector2(180, 80), Vector2(152, 124), Vector2(128, 76), Vector2(104, 124), Vector2(76, 80), Vector2(56, 120)])
			_shade_poly(img, body, hull.lightened(0.25), hull.darkened(0.3))
			_stroke_poly(img, body, outline, 6.0)
			_line(img, Vector2(20, 220), Vector2(236, 220), accent, 4.0)
			for sx in [76.0, 128.0, 180.0]:
				_fill_circle(img, sx, 88.0, 12.0, _col(255, 78, 110))
				_fill_circle(img, sx, 88.0, 5.0, Color.WHITE)
			_fill_rect(img, 40, 180, 216, 188, panel)
			_engine(img, 128, 220, accent, elite)
			if elite:
				_crest(img, 128, 60)
		"boss_frost":
			# Hex crystal with five shards and an ice core.
			_shade_poly(img, _hex(128, 144, 80.0), hull.lightened(0.3), hull.darkened(0.2))
			_stroke_poly(img, _hex(128, 144, 80.0), outline, 6.0)
			for i in range(5):
				var a := -PI / 2.0 + float(i - 2) * 0.35
				_fill_poly(img, PackedVector2Array([
					Vector2(128, 144) + Vector2(cos(a), sin(a)) * 80.0,
					Vector2(128, 144) + Vector2(cos(a + 0.18), sin(a + 0.18)) * 80.0,
					Vector2(128, 144) + Vector2(cos(a), sin(a)) * 136.0]), _col(232, 251, 255))
			_shade_circle(img, 128, 144, 32.0, hull.lightened(0.3), hull.darkened(0.2))
			_fill_circle(img, 128, 144, 16.0, accent)
			_fill_circle(img, 128, 144, 6.0, Color.WHITE)
			if elite:
				_ring(img, 128, 144, 88.0, 4.0, _col(255, 215, 90))
		"boss_magma":
			# Iron furnace: lava seams, door, chimneys, rivets.
			_shade_poly(img, PackedVector2Array([Vector2(48, 48), Vector2(208, 48), Vector2(208, 208), Vector2(48, 208)]),
				hull.lightened(0.25), hull.darkened(0.3))
			_stroke_poly(img, PackedVector2Array([Vector2(48, 48), Vector2(208, 48), Vector2(208, 208), Vector2(48, 208)]), outline, 6.0)
			for y in [48, 96, 144, 192]:
				_fill_rect(img, 48, y, 208, y + 8, accent)
			_fill_rect(img, 98, 92, 158, 164, _col(255, 176, 60))
			_fill_rect(img, 98, 92, 158, 100, Color.WHITE)
			_fill_rect(img, 64, 16, 96, 48, panel)
			_fill_rect(img, 160, 16, 192, 48, panel)
			_rivets(img, Vector2(48, 48), Vector2(208, 48), panel.lightened(0.3), 6)
			_rivets(img, Vector2(48, 208), Vector2(208, 208), panel.lightened(0.3), 6)
			_engine(img, 80, 32, accent, elite)
			_engine(img, 176, 32, accent, elite)
			if elite:
				_crest(img, 128, 40)
		"boss_leviathan":
			# Serpent head with fins, jaw line and a segmented tail chain.
			_shade_circle(img, 128, 128, 68.0, hull.lightened(0.3), hull.darkened(0.3))
			_ring(img, 128, 128, 68.0, 4.0, outline)
			_fill_circle(img, 128, 128, 40.0, accent)
			_line(img, Vector2(80, 152), Vector2(176, 152), accent, 6.0)
			_fill_poly(img, PackedVector2Array([Vector2(72, 88), Vector2(40, 56), Vector2(88, 72)]), accent)
			_fill_poly(img, PackedVector2Array([Vector2(184, 88), Vector2(216, 56), Vector2(168, 72)]), accent)
			_fill_circle(img, 104, 112, 6.0, Color.WHITE)
			_fill_circle(img, 152, 112, 6.0, Color.WHITE)
			for i in range(3):
				var cy := 196.0 + float(i) * 20.0
				_fill_circle(img, 128, cy, 22.0 - float(i) * 4.0, hull.darkened(0.1))
				_fill_circle(img, 128, cy, 4.0, accent)
			if elite:
				_crest(img, 128, 60)
		"boss_neon":
			# Delta cyber-jet: magenta leading edges, cyan trailing edges.
			var body := PackedVector2Array([Vector2(128, 32), Vector2(236, 192), Vector2(128, 156), Vector2(20, 192)])
			_shade_poly(img, body, hull.lightened(0.3), hull.darkened(0.3))
			_stroke_poly(img, body, outline, 6.0)
			_line(img, Vector2(128, 32), Vector2(236, 192), _col(255, 46, 136), 6.0)
			_line(img, Vector2(128, 32), Vector2(20, 192), _col(255, 46, 136), 6.0)
			_line(img, Vector2(236, 192), Vector2(128, 156), _col(46, 232, 255), 6.0)
			_line(img, Vector2(20, 192), Vector2(128, 156), _col(46, 232, 255), 6.0)
			_fill_rect(img, 116, 80, 140, 96, Color.WHITE)
			_ring(img, 60, 176, 20.0, 6.0, _col(46, 232, 255))
			_ring(img, 196, 176, 20.0, 6.0, _col(46, 232, 255))
			_engine(img, 128, 192, accent, elite)
			if elite:
				_crest(img, 128, 40)
		"boss_hivemind":
			# Solar core with an orbiting ring of eight hex cells.
			_ring(img, 128, 128, 116.0, 8.0, panel)
			for i in range(8):
				var a := float(i) * TAU / 8.0
				var c := Vector2(128, 128) + Vector2(cos(a), sin(a)) * 116.0
				_fill_poly(img, _hex(c.x, c.y, 24.0), hull)
				_stroke_poly(img, _hex(c.x, c.y, 24.0), outline, 3.0)
				_fill_circle(img, c.x, c.y, 8.0, accent)
			_shade_circle(img, 128, 128, 68.0, hull.lightened(0.3), hull.darkened(0.3))
			_ring(img, 128, 128, 68.0, 4.0, outline)
			_fill_circle(img, 128, 128, 34.0, accent)
			_fill_circle(img, 128, 128, 14.0, _col(255, 244, 216))
			if elite:
				_ring(img, 128, 128, 76.0, 4.0, _col(255, 215, 90))
		_:
			_shade_circle(img, 128, 128, 60.0, hull.lightened(0.3), hull.darkened(0.3))
			_ring(img, 128, 128, 60.0, 4.0, outline)
			_fill_circle(img, 128, 128, 20.0, accent)
	var tex := _finish_hi(img)
	_cache[key] = tex
	return tex
