extends "res://Scripts/pickups/PickUp.gd"
class_name PowerPickup
## Unified power pickup (008-shmup raiden rebuild). One script covers all
## seven kinds from docs/design/weapons_pickups.md section 2:
##   P power+1, W random weapon, B bomb+1, S shield 8s,
##   H health+30, L extra life, E energy refill.
## Visuals are procedural only: a 22x22 rounded square + letter glyph drawn
## in _draw(), plus an fx/glow.png halo. No new art bytes.
## Effects are applied by the parent (player / WeaponSystem wiring); this
## script only emits `collected(kind)` on player contact and then despawns
## through PoolUtil. Headless-safe: children are built lazily in _ready()
## when the node is not an instance of a pickup scene, and no rendering
## server access happens in _init().

signal collected(kind: String)

const KINDS: Array[String] = ["P", "W", "B", "S", "H", "L", "E"]
const COLORS := {
	"P": Color("#FFC93C"),
	"W": Color("#6FC3FF"),
	"B": Color("#FF6B5E"),
	"S": Color("#AEE9FF"),
	"H": Color("#6BFF8E"),
	"L": Color("#FF9BE8"),
	"E": Color("#5CFFD2"),
}
const NAMES := {
	"P": "Power", "W": "Weapon", "B": "Bomb", "S": "Shield",
	"H": "Health", "L": "Life", "E": "Energy",
}
const SUMMARIES := {
	"P": "POWER UP: weapon power +1 (max 5)",
	"W": "WEAPON: switch to a random other weapon",
	"B": "BOMB +1 (max 5)",
	"S": "SHIELD: invulnerable for 8 seconds",
	"H": "HEALTH +30",
	"L": "EXTRA LIFE +1",
	"E": "ENERGY: refill to 100, clears overheat",
}

@export var kind: String = "P"

var _base_y := 0.0
var _time := 0.0
var _collected := false
var _glow_sprite: Sprite2D = null
var _life_timer: Timer = null

static func is_valid_kind(k: String) -> bool:
	return KINDS.has(k)

static func kind_color(k: String) -> Color:
	if COLORS.has(k):
		return COLORS[k]
	return COLORS["P"]

static func kind_name(k: String) -> String:
	if NAMES.has(k):
		return NAMES[k]
	return "Power"

static func effect_summary(k: String) -> String:
	if SUMMARIES.has(k):
		return SUMMARIES[k]
	return "POWER UP: weapon power +1 (max 5)"

func _ready() -> void:
	_ensure_children()
	_apply_kind_visual()
	_base_y = position.y
	# StaticBody2D has no body_entered signal (that is Area2D); contact
	# detection goes through the hit_area child built in _ensure_children().
	var hit_area := get_node_or_null("hit_area") as Area2D
	if hit_area != null and not hit_area.is_connected("body_entered", _on_body_entered):
		hit_area.connect("body_entered", _on_body_entered)

func _ensure_children() -> void:
	# Scene instances already carry glow/life_timer; bare script instances
	# (tests, parent-spawned nodes) get minimal equivalents built here.
	if get_node_or_null("glow") == null:
		var glow := Sprite2D.new()
		glow.name = "glow"
		var tex: Texture2D = load("res://fx/glow.png") if ResourceLoader.exists("res://fx/glow.png") else null
		glow.texture = tex
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		glow.material = mat
		glow.z_index = -1
		if tex != null:
			var side := 40.0 / maxf(1.0, float(tex.get_width()))
			glow.scale = Vector2(side, side)
		add_child(glow)
		_glow_sprite = glow
	else:
		_glow_sprite = get_node_or_null("glow") as Sprite2D
	if get_node_or_null("life_timer") == null:
		var timer := Timer.new()
		timer.name = "life_timer"
		timer.wait_time = 10.0
		timer.one_shot = true
		add_child(timer)
		timer.timeout.connect(_on_life_timer_timeout)
		_life_timer = timer
	else:
		_life_timer = get_node_or_null("life_timer") as Timer
	if get_node_or_null("shape") == null and get_node_or_null("CollisionShape2D") == null:
		var shape := CollisionShape2D.new()
		shape.name = "shape"
		var rect := RectangleShape2D.new()
		rect.size = Vector2(24, 24)
		shape.shape = rect
		add_child(shape)
	if get_node_or_null("hit_area") == null:
		var area := Area2D.new()
		area.name = "hit_area"
		area.collision_layer = 0
		area.collision_mask = 0xFFFFFFFF
		area.monitoring = true
		var area_shape := CollisionShape2D.new()
		var area_rect := RectangleShape2D.new()
		area_rect.size = Vector2(24, 24)
		area_shape.shape = area_rect
		area.add_child(area_shape)
		add_child(area)

func set_kind(k: String) -> void:
	if is_valid_kind(k):
		kind = k
	_apply_kind_visual()

func _apply_kind_visual() -> void:
	glow_color = kind_color(kind)
	if _glow_sprite != null:
		_glow_sprite.modulate = Color(glow_color.r, glow_color.g, glow_color.b, 0.5)
	queue_redraw()

func setup(pos: Vector2, p_kind: String = "") -> void:
	if p_kind != "":
		kind = p_kind
	_ensure_children()
	position = pos
	_base_y = pos.y
	_time = 0.0
	_collected = false
	visible = true
	_apply_kind_visual()
	if _life_timer != null:
		_life_timer.stop()
		_life_timer.start()

func pickup_specific(_player) -> void:
	# Base pickup() path: emit only; despawn is handled by the base timer.
	emit_collected()

func pickup(player) -> void:
	if _collected:
		return
	_collected = true
	emit_collected()
	visible = false
	_despawn_deferred()

func emit_collected() -> void:
	collected.emit(kind)

func collect(player) -> void:
	# Direct contact handler used by tests and by parent wiring that does
	# not go through the physics body_entered signal.
	pickup(player)

func _on_body_entered(body: Node2D) -> void:
	if _collected or body == null:
		return
	if body.is_in_group("player") or body.name == "player" or body.has_method("add_health"):
		pickup(body)

func _despawn_deferred() -> void:
	Callable(self, "_despawn_now").call_deferred()

func _despawn_now() -> void:
	if is_instance_valid(self):
		PoolUtil.despawn(self)

func _process(delta: float) -> void:
	if _collected or not visible:
		return
	_time += delta
	# Gentle bob: +/-3 px at 2 Hz, no rotation (weapons_pickups.md 2.3).
	position.y = _base_y + sin(_time * TAU * 2.0) * 3.0
	# Halo pulse: alpha 0.35..0.60 at 1.2 Hz.
	if _glow_sprite != null:
		var pulse := 0.475 + 0.125 * sin(_time * TAU * 1.2)
		_glow_sprite.modulate.a = pulse

func _draw() -> void:
	var c := kind_color(kind)
	# Rounded-square body (22x22, radius 5): fill + 2 px darkened border.
	var box := StyleBoxFlat.new()
	box.bg_color = c
	box.corner_radius_top_left = 5
	box.corner_radius_top_right = 5
	box.corner_radius_bottom_left = 5
	box.corner_radius_bottom_right = 5
	box.border_width_left = 2
	box.border_width_right = 2
	box.border_width_top = 2
	box.border_width_bottom = 2
	box.border_color = c.darkened(0.45)
	draw_style_box(box, Rect2(-11, -11, 22, 22))
	# Subtle top highlight line (alpha 0.35 white, 2 px, inset 3 px).
	draw_rect(Rect2(-8, -9, 16, 2), Color(1, 1, 1, 0.35))
	# Letter glyph, centered, size 14, white, +1 px optical offset.
	var font: Font = ThemeDB.fallback_font
	if font != null:
		draw_string(font, Vector2(-11, 6), kind, HORIZONTAL_ALIGNMENT_CENTER, 22.0, 14, Color.WHITE)
