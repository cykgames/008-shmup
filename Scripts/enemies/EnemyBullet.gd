extends RigidBody2D
## Enemy bullet (docs/design/enemies.md section 3). Straight movement at a
## fixed px/tick speed, pooled under key "enemy_bullet". Damages the player
## via body_entered -> player.add_health(-dmg), guarded by PoolUtil.is_live.
## Despawns > 40 px outside the viewport or after 8 s. Not an aim target.

const Player = preload("res://Scripts/Player.gd")

var _dir := Vector2.DOWN
var _speed := 5.0
var _dmg := 5
var _age := 0.0
var _color := Color(1.0, 0.4, 0.4)

func _ready() -> void:
	_apply_visual()

func _apply_visual() -> void:
	var sprite := get_node_or_null("sprite")
	if sprite != null:
		sprite.texture = EnemyArt.make_bullet_texture(_color)
	var halo := get_node_or_null("halo")
	if halo != null:
		if ResourceLoader.exists("res://fx/glow.png"):
			halo.texture = load("res://fx/glow.png")
		halo.modulate = Color(_color.r, _color.g, _color.b, 0.8)
		halo.scale = Vector2(0.5, 0.5)

func setup(pos: Vector2, angle_deg: float, speed: float, dmg: int, color: Color) -> void:
	position = pos
	_dir = Vector2.RIGHT.rotated(deg_to_rad(angle_deg))
	_speed = clampf(speed, 0.0, 9.0)
	_dmg = dmg
	_color = color
	_age = 0.0
	rotation = angle_deg * PI / 180.0
	_apply_visual()

func _physics_process(_delta: float) -> void:
	_age += _delta
	position += _dir * _speed
	if _age >= 8.0 or EnemyCommon.off_screen(position, self, 40.0):
		PoolUtil.despawn(self)

func _on_enemy_bullet_body_entered(body: Node) -> void:
	if not PoolUtil.is_live(self):
		return
	if body is Player:
		body.add_health(-_dmg)
		PoolUtil.despawn(self)
