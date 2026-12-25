extends RefCounted
class_name EnemyArt
## Procedural sprite generation for the ENM roster (docs/design/enemies.md).
## No art bytes: every texture is pure pixel math on a 64x64 canvas
## (128x128 for bosses), center (32,32) / (64,64), nose toward -Y,
## following the palette convention of tools/gen_enemy_textures.py:
## (outline, hull, panel, trim). Textures are built lazily in _ready()
## by the enemy scripts, so headless runs never touch a rendering server
## beyond ImageTexture creation from CPU pixels.

static var _cache: Dictionary = {}

static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)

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

static func _col(r: int, g: int, b: int, a: int = 255) -> Color:
	return Color(r / 255.0, g / 255.0, b / 255.0, a / 255.0)

## 64x64 grunt texture by kind. Palette tuples are (outline, hull, panel, trim).
static func make_texture(kind: String) -> ImageTexture:
	if _cache.has(kind):
		return _cache[kind]
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	match kind:
		"diver":
			var pal := [_col(40, 0, 8), _col(178, 34, 52), _col(110, 16, 30), _col(255, 196, 120)]
			var body := PackedVector2Array([Vector2(32, 4), Vector2(46, 40), Vector2(38, 34),
				Vector2(32, 52), Vector2(26, 34), Vector2(18, 40)])
			_fill_poly(img, body, pal[1])
			_stroke_poly(img, body, pal[0], 2.0)
			_line(img, Vector2(32, 4), Vector2(46, 40), Color.WHITE, 2.0)
			_line(img, Vector2(32, 4), Vector2(18, 40), Color.WHITE, 2.0)
			_fill_circle(img, 32, 22, 3.0, pal[3])
		"sniper":
			var pal := [_col(20, 4, 40), _col(112, 48, 190), _col(66, 26, 120), _col(230, 200, 255)]
			_fill_ellipse(img, 32, 30, 14, 10, pal[1])
			_fill_ellipse(img, 32, 30, 14, 10, pal[1])
			_fill_circle(img, 32, 30, 8.0, pal[3])
			_fill_circle(img, 32, 30, 3.5, pal[0])
			for leg in [Vector2(20, 38), Vector2(32, 40), Vector2(44, 38)]:
				var foot := Vector2(leg.x + (leg.x - 32.0) * 0.5, 56.0)
				_line(img, leg, foot, pal[2], 3.0)
		"kamikaze":
			var pal := [_col(60, 16, 0), _col(255, 120, 20), _col(200, 70, 10), _col(255, 240, 160)]
			for i in range(8):
				var a := float(i) * TAU / 8.0
				_line(img, Vector2(32, 32) + Vector2(cos(a), sin(a)) * 10.0,
					Vector2(32, 32) + Vector2(cos(a), sin(a)) * 18.0, pal[2], 3.0)
			_fill_circle(img, 32, 32, 10.0, pal[1])
			_fill_circle(img, 32, 32, 4.0, pal[3])
		"orbiter":
			var pal := [_col(0, 30, 10), _col(52, 168, 84), _col(24, 96, 48), _col(190, 255, 210)]
			_ring(img, 32, 32, 18.0, 4.0, pal[1])
			_ring(img, 32, 32, 18.0, 1.0, pal[0])
			_fill_circle(img, 32, 32, 6.0, pal[3])
			for i in range(3):
				var a := float(i) * TAU / 3.0
				_fill_circle(img, 32 + cos(a) * 18.0, 32 + sin(a) * 18.0, 3.0, pal[3])
		"splitter":
			var pal := [_col(50, 26, 0), _col(222, 158, 36), _col(150, 96, 16), _col(255, 236, 170)]
			_fill_circle(img, 32, 32, 20.0, pal[1])
			for a_deg in [90.0, 210.0, 330.0]:
				var a := deg_to_rad(a_deg)
				_fill_circle(img, 32 + cos(a) * 10.0, 32 + sin(a) * 10.0, 9.0, pal[1])
			_fill_circle(img, 32, 32, 6.0, pal[3])
			_line(img, Vector2(32, 32), Vector2(32, 12), pal[2], 2.0)
			_line(img, Vector2(32, 32), Vector2(20, 40), pal[2], 2.0)
			_line(img, Vector2(32, 32), Vector2(44, 40), pal[2], 2.0)
		"splitter_shard":
			var pal := [_col(50, 26, 0), _col(222, 158, 36), _col(150, 96, 16), _col(255, 236, 170)]
			_fill_circle(img, 32, 32, 10.0, pal[1])
			_fill_circle(img, 32, 32, 4.0, pal[3])
		"bomber":
			var pal := [_col(16, 4, 28), _col(84, 44, 130), _col(48, 22, 80), _col(255, 120, 220)]
			_fill_rect(img, 8, 20, 56, 40, pal[1])
			_fill_rect(img, 18, 40, 26, 46, pal[2])
			_fill_rect(img, 38, 40, 46, 46, pal[2])
			_fill_rect(img, 8, 20, 56, 23, pal[3])
			_fill_circle(img, 32, 30, 4.0, pal[3])
		"mine":
			_fill_circle(img, 32, 32, 6.0, _col(30, 30, 36))
			_fill_circle(img, 32, 32, 2.5, _col(255, 60, 60))
		"shielded":
			var pal := [_col(2, 10, 40), _col(36, 84, 200), _col(18, 44, 120), _col(160, 210, 255)]
			var body := PackedVector2Array([Vector2(32, 10), Vector2(50, 22), Vector2(50, 42),
				Vector2(32, 54), Vector2(14, 42), Vector2(14, 22)])
			_fill_poly(img, body, pal[1])
			_stroke_poly(img, body, pal[0], 2.0)
			_fill_circle(img, 32, 32, 5.0, pal[3])
			_ring(img, 32, 32, 26.0, 5.0, Color(0.55, 0.87, 1.0, 0.7), -PI / 2.0 - deg_to_rad(60.0),
				-PI / 2.0 + deg_to_rad(60.0))
		"turret":
			var pal := [_col(10, 10, 14), _col(96, 100, 110), _col(52, 54, 62), _col(255, 80, 80)]
			_fill_poly(img, _oct(32, 36, 20.0), pal[1])
			_stroke_poly(img, _oct(32, 36, 20.0), pal[0], 2.0)
			_fill_rect(img, 29, 8, 35, 30, pal[2])
			_fill_circle(img, 32, 8, 3.0, pal[3])
		"carrier":
			var pal := [_col(14, 16, 4), _col(108, 116, 52), _col(60, 66, 28), _col(220, 255, 120)]
			var body := PackedVector2Array([Vector2(32, 2), Vector2(58, 26), Vector2(52, 58),
				Vector2(12, 58), Vector2(6, 26)])
			_fill_poly(img, body, pal[1])
			_stroke_poly(img, body, pal[0], 2.0)
			_fill_rect(img, 8, 26, 18, 32, pal[2])
			_fill_rect(img, 46, 26, 56, 32, pal[2])
			_fill_circle(img, 32, 30, 4.0, pal[3])
		"stealth":
			var pal := [_col(6, 8, 12), _col(38, 44, 56), _col(20, 24, 32), _col(80, 240, 255)]
			var body := PackedVector2Array([Vector2(32, 6), Vector2(50, 44), Vector2(32, 34), Vector2(14, 44)])
			_fill_poly(img, body, pal[1])
			_stroke_poly(img, body, pal[0], 2.0)
			_line(img, Vector2(32, 6), Vector2(50, 44), pal[3], 2.0)
			_line(img, Vector2(32, 6), Vector2(14, 44), pal[3], 2.0)
		"lancer":
			var pal := [_col(12, 14, 18), _col(168, 176, 190), _col(90, 96, 110), _col(255, 60, 60)]
			var body := PackedVector2Array([Vector2(2, 8), Vector2(40, 2), Vector2(54, 8),
				Vector2(40, 14), Vector2(2, 8)])
			_fill_poly(img, PackedVector2Array([Vector2(2, 8), Vector2(40, 2), Vector2(54, 8), Vector2(40, 14)]), pal[1])
			_stroke_poly(img, PackedVector2Array([Vector2(2, 8), Vector2(40, 2), Vector2(54, 8), Vector2(40, 14)]), pal[0], 2.0)
			_fill_circle(img, 50, 8, 2.5, pal[3])
		_:
			_fill_circle(img, 32, 32, 12.0, _col(200, 60, 60))
	var tex := ImageTexture.create_from_image(img)
	_cache[kind] = tex
	return tex

## 8 px orb: 2 px white core, 4 px mid ring in source color (16x16 canvas).
static func make_bullet_texture(color: Color) -> ImageTexture:
	var key := "bullet_" + color.to_html()
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	_fill_circle(img, 8, 8, 4.0, color)
	_fill_circle(img, 8, 8, 2.0, Color.WHITE)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex

## 128x128 boss texture by kind; accent drives trim/glow colors.
static func make_boss_texture(kind: String, accent: Color) -> ImageTexture:
	var key := "boss_" + kind
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	match kind:
		"boss_hornet":
			_fill_ellipse(img, 64, 84, 30, 18, _col(242, 194, 48))
			for i in range(4):
				_fill_rect(img, 40 + i * 12, 68, 46 + i * 12, 100, _col(26, 20, 8))
			_fill_circle(img, 64, 52, 14.0, _col(58, 50, 32))
			_fill_circle(img, 64, 38, 8.0, accent)
			_fill_circle(img, 60, 36, 2.0, _col(255, 60, 60))
			_fill_circle(img, 68, 36, 2.0, _col(255, 60, 60))
			_fill_poly(img, PackedVector2Array([Vector2(64, 102), Vector2(58, 126), Vector2(70, 126)]), _col(200, 200, 208))
		"boss_warden":
			_ring(img, 64, 64, 52.0, 8.0, _col(90, 120, 168))
			for i in range(4):
				var a := float(i) * TAU / 4.0
				_line(img, Vector2(64, 64), Vector2(64, 64) + Vector2(cos(a), sin(a)) * 52.0, _col(56, 80, 122), 4.0)
			_fill_circle(img, 64, 64, 18.0, accent)
			_fill_circle(img, 64, 64, 7.0, Color.WHITE)
		"boss_goliath":
			var pts := PackedVector2Array()
			for i in range(10):
				var a := float(i) * TAU / 10.0
				var r := 50.0 + float((i * 37) % 15) - 7.0
				pts.append(Vector2(64, 64) + Vector2(cos(a), sin(a)) * r)
			_fill_poly(img, pts, _col(110, 90, 70))
			_stroke_poly(img, pts, _col(74, 59, 46), 3.0)
			for i in range(5):
				var a := float(i) * TAU / 5.0 + 0.4
				_line(img, Vector2(64, 64), Vector2(64, 64) + Vector2(cos(a), sin(a)) * 34.0, accent, 3.0)
		"boss_tempest":
			_fill_circle(img, 64, 64, 30.0, _col(46, 74, 110))
			_ring(img, 64, 64, 38.0, 3.0, _col(127, 180, 232))
			_ring(img, 64, 64, 44.0, 3.0, _col(127, 180, 232))
			_ring(img, 64, 64, 50.0, 3.0, _col(127, 180, 232))
			_fill_circle(img, 64, 64, 10.0, accent)
		"boss_tyrant":
			var body := PackedVector2Array([Vector2(10, 110), Vector2(118, 110), Vector2(100, 60),
				Vector2(90, 40), Vector2(76, 62), Vector2(64, 38), Vector2(52, 62), Vector2(38, 40), Vector2(28, 60)])
			_fill_poly(img, body, _col(122, 106, 158))
			_stroke_poly(img, body, _col(78, 66, 112), 3.0)
			for sx in [38.0, 64.0, 90.0]:
				_fill_circle(img, sx, 44.0, 6.0, _col(255, 78, 110))
		"boss_frost":
			_fill_poly(img, _hex(64, 72, 40.0), _col(191, 232, 244))
			_stroke_poly(img, _hex(64, 72, 40.0), _col(127, 196, 220), 3.0)
			for i in range(5):
				var a := -PI / 2.0 + float(i - 2) * 0.35
				_fill_poly(img, PackedVector2Array([
					Vector2(64, 72) + Vector2(cos(a), sin(a)) * 40.0,
					Vector2(64, 72) + Vector2(cos(a + 0.18), sin(a + 0.18)) * 40.0,
					Vector2(64, 72) + Vector2(cos(a), sin(a)) * 68.0]), _col(232, 251, 255))
			_fill_circle(img, 64, 72, 16.0, _col(78, 158, 200))
		"boss_magma":
			_fill_rect(img, 24, 24, 104, 104, _col(46, 34, 36))
			_fill_rect(img, 24, 24, 104, 28, _col(255, 106, 30))
			_fill_rect(img, 24, 48, 104, 52, _col(255, 106, 30))
			_fill_rect(img, 24, 72, 104, 76, _col(255, 106, 30))
			_fill_rect(img, 24, 96, 104, 100, _col(255, 106, 30))
			_fill_rect(img, 49, 46, 79, 82, _col(255, 176, 60))
			_fill_rect(img, 32, 8, 48, 24, _col(46, 34, 36))
			_fill_rect(img, 80, 8, 96, 24, _col(46, 34, 36))
		"boss_leviathan":
			_fill_circle(img, 64, 64, 34.0, _col(30, 94, 110))
			_fill_circle(img, 64, 64, 20.0, _col(99, 216, 200))
			_line(img, Vector2(40, 76), Vector2(88, 76), _col(99, 216, 200), 3.0)
			_fill_poly(img, PackedVector2Array([Vector2(36, 44), Vector2(20, 28), Vector2(44, 36)]), _col(99, 216, 200))
			_fill_poly(img, PackedVector2Array([Vector2(92, 44), Vector2(108, 28), Vector2(84, 36)]), _col(99, 216, 200))
			_fill_circle(img, 52, 56, 3.0, Color.WHITE)
			_fill_circle(img, 76, 56, 3.0, Color.WHITE)
		"boss_neon":
			var body := PackedVector2Array([Vector2(64, 16), Vector2(118, 96), Vector2(64, 78), Vector2(10, 96)])
			_fill_poly(img, body, _col(20, 20, 40))
			_stroke_poly(img, body, _col(255, 46, 136), 3.0)
			_fill_rect(img, 58, 40, 70, 48, Color.WHITE)
			_ring(img, 30, 88, 10.0, 3.0, _col(46, 232, 255))
			_ring(img, 98, 88, 10.0, 3.0, _col(46, 232, 255))
		"boss_hivemind":
			_ring(img, 64, 64, 58.0, 4.0, _col(58, 42, 24))
			for i in range(8):
				var a := float(i) * TAU / 8.0
				var c := Vector2(64, 64) + Vector2(cos(a), sin(a)) * 58.0
				_fill_poly(img, _hex(c.x, c.y, 12.0), _col(58, 42, 24))
				_fill_circle(img, c.x, c.y, 4.0, _col(255, 216, 105))
			_fill_circle(img, 64, 64, 34.0, _col(255, 176, 60))
			_fill_circle(img, 64, 64, 14.0, _col(255, 244, 216))
		_:
			_fill_circle(img, 64, 64, 30.0, accent)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex
