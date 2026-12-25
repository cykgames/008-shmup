extends RigidBody2D
## Touch-first player (008-shmup port of acfaruk/gd-space-shooter).
## Movement: analog vector fed by the HUD from the left virtual joystick
## (002-obby Joystick.gd). Firing: autofire, always on. Aiming: auto-aim locks
## the nearest hostile (enemy or meteor) inside aim_range; with no target the
## ship keeps its current heading (starts facing up). No mouse-look or
## keyboard movement paths remain -- the only key binding is desktop pause.
##
## W6 polish pass adds: pooled bullets + muzzle flash, pooled damage text,
## budgeted camera shake on impact, and a layered thruster (particle trail plus
## a glow quad whose size/alpha track the analog stick magnitude) so thrust
## reads instead of being an on/off hiss.

#SCRIPTS
const Meteor = preload("res://Scripts/Meteor.gd")
const PickUp = preload("res://Scripts/pickups/PickUp.gd")
const PowerPickupScript = preload("res://Scripts/pickups/PowerPickup.gd")

#SCENES
@export var bullet_scene: PackedScene
@export var info_text: PackedScene
@export var muzzle_flash: PackedScene

#EXPORTS
@export var speed: float = 5
## Auto-aim acquisition radius in px (0 = never acquire).
@export var aim_range: float = 1600.0
## Seconds between autofire shots.
@export var fire_interval: float = 0.2
## Barrel length in px, used to place the muzzle flash at the nose.
@export var muzzle_offset: float = 22.0
## Hard ceiling on solver-driven (knockback) speed in px/s. Movement is applied
## by writing `position`, so this does not clamp the ship's own thrust.
@export var max_knockback_speed: float = 300.0
## Per-physics-frame multiplier applied to residual knockback velocity.
@export var knockback_damp: float = 0.95

signal health_changed(health)
signal energy_changed(energy)
signal score_changed(score)
signal death(final_score)
## Raiden rebuild: lives / shield / weapon HUD signals.
signal lives_changed(lives)
signal life_lost(lives_left)
signal shield_changed(active)
signal weapon_changed(weapon_id, power)

## Analog move vector (-1..1 per axis), written by HUD every frame.
var move_input := Vector2.ZERO

var health = 100
var energy = 100
var score = 0

## Raiden rebuild: lives + defenses + weapon system.
var lives := 3
var shield_time := 0.0
var invuln_time := 0.0
var weapons: Node = null
var _next_extra_life := 100000
var _shield_ring: Sprite2D = null
const SHIELD_SECONDS := 8.0
const RESPAWN_INVULN := 3.0
const EXTRA_LIFE_STEP := 100000

var is_energy_reloading = false
var _fire_cooldown := 0.0
## Autofire overheat: continuous fire drains energy; at 0 the weapon locks
## until the reload cycle refills it to 100 (base timer restarted on every
## shot, which starved autofire down to ~1 shot/s -- redesigned here).
var _overheated := false

func _ready():
	# Meteor/Enemy resolve the player through this group instead of a hardcoded
	# node path (paths break as soon as main is nested under a test driver).
	add_to_group("player")
	_build_weapons()
	_build_shield_ring()

## WeaponSystem child (raiden rebuild). Falls back to the legacy single-weapon
## path when the script is missing so headless/old scenes keep working.
func _build_weapons() -> void:
	if not ResourceLoader.exists("res://Scripts/weapons/WeaponSystem.gd"):
		return
	weapons = load("res://Scripts/weapons/WeaponSystem.gd").new()
	weapons.name = "weapons"
	if bullet_scene != null and "bullet_scene" in weapons:
		weapons.bullet_scene = bullet_scene
	add_child(weapons)
	if weapons.has_signal("fired"):
		weapons.connect("fired", func(_wid, _pow) -> void: _spawn_muzzle_flash())
	emit_signal("weapon_changed", weapons.weapon_id if weapons else "vulcan",
		weapons.power if weapons else 1)

func _build_shield_ring() -> void:
	if not ResourceLoader.exists("res://fx/glow.png"):
		return
	_shield_ring = Sprite2D.new()
	_shield_ring.name = "shield_ring"
	_shield_ring.texture = load("res://fx/glow.png")
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_shield_ring.material = mat
	_shield_ring.modulate = Color(0.55, 0.85, 1.0, 0.0)
	_shield_ring.scale = Vector2(2.2, 2.2)
	_shield_ring.z_index = 5
	add_child(_shield_ring)
	_shield_ring.visible = false

func _physics_process(delta):
	_auto_aim()
	_tick_defenses(delta)
	_fire_cooldown -= delta
	if _fire_cooldown <= 0.0:
		shoot()
		_fire_cooldown = fire_interval

	var dir = move_input
	if dir.length() > 1.0:
		dir = dir.normalized()

	position += dir * speed
	_update_thruster(dir.length())

	if is_energy_reloading:
		add_energy(1)
		if energy >= 100:
			is_energy_reloading = false
	# Clear overheat whenever energy is full (reload finished OR pickup).
	if _overheated and energy >= 100:
		is_energy_reloading = false
		_overheated = false
	_damp_knockback()

## Clamp at the exact moment the solver integrates a collision response.
## Doing it only in _physics_process left one frame of raw impulse unclamped
## (measured instantaneous peak 2928 px/s even with the per-frame clamp, because
## the contact impulse lands after our _physics_process has already run).
func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	var v := state.linear_velocity
	var sp := v.length()
	if sp > max_knockback_speed:
		state.linear_velocity = v * (max_knockback_speed / sp)

## W6 review DIFFICULTY MEDIUM-1: the ship is moved by writing `position`
## directly, which bypasses the solver, so collision knockback (mass-1.0 rocks)
## accumulated with nothing to bleed it off -- measured peak 2020 px/s and a
## final |pos| of 7.6e5 px, i.e. one bad frame flung the ship out of the play
## field where auto-aim finds nothing. Baseline peaked at 293 px/s and returned
## to the field. Clamp + damp keeps the feel of a shove but bounds the drift.
func _damp_knockback() -> void:
	var v := linear_velocity
	if v.length_squared() <= 0.0001:
		return
	if v.length() > max_knockback_speed:
		v = v.normalized() * max_knockback_speed
	v *= knockback_damp
	if v.length_squared() < 1.0:
		v = Vector2.ZERO
	linear_velocity = v

## Rotate toward the nearest aim target. Sprite faces -Y, hence +PI/2.
func _auto_aim():
	var best: Node2D = null
	var best_d := aim_range * aim_range
	for t in get_tree().get_nodes_in_group("aim_targets"):
		if not is_instance_valid(t):
			continue
		var d := position.distance_squared_to(t.position)
		if d > 1.0 and d < best_d:
			best_d = d
			best = t
	if best != null:
		rotation = (best.position - position).angle() + PI / 2.0

func shoot():
	if _overheated:
		return
	# Raiden rebuild: the WeaponSystem child owns cadence/energy/bullet style
	# for all six weapons. Legacy single-weapon path stays as a fallback for
	# scenes without the weapons node (old tests, headless drivers).
	if weapons != null and weapons.has_method("try_fire"):
		if weapons.call("try_fire"):
			return
		_enter_overheat()
		return
	if energy >= 5:
		var bullet := PoolUtil.spawn(self, "bullet", bullet_scene)
		if bullet != null:
			bullet.call("setup", position, rotation, 35)
			_spawn_muzzle_flash()
		energy -= 5
		# The idle-reload timer is restarted on the *consume* edge only. It used
		# to be restarted inside add_energy(), which runs every physics frame
		# while reloading -- 60 Timer.start() calls/second (stop + counter reset +
		# process re-enable) for the whole reload window (W6 review PERF F3).
		$energy_timer.start()
		emit_signal("energy_changed", energy)
		if energy <= 0:
			_enter_overheat()
	else:
		_enter_overheat()

## Raiden rebuild: shield/invulnerability tick + visual states.
func _tick_defenses(delta: float) -> void:
	if shield_time > 0.0:
		shield_time = maxf(0.0, shield_time - delta)
		if shield_time == 0.0:
			emit_signal("shield_changed", false)
	if _shield_ring != null:
		_shield_ring.visible = shield_time > 0.0
		if shield_time > 0.0:
			var pulse := 2.0 + 0.25 * sin(float(Engine.get_frames_drawn()) * 0.25)
			_shield_ring.scale = Vector2(pulse, pulse)
			_shield_ring.modulate.a = 0.35 + 0.15 * sin(float(Engine.get_frames_drawn()) * 0.3)
	if invuln_time > 0.0:
		invuln_time = maxf(0.0, invuln_time - delta)
		var sprite := get_node_or_null("sprite")
		if sprite != null:
			sprite.modulate.a = 0.35 if fmod(invuln_time, 0.2) < 0.1 else 1.0
		if invuln_time == 0.0 and sprite != null:
			sprite.modulate.a = 1.0

## Bomb button entry point (HUD). Returns true when a bomb was consumed.
func use_bomb() -> bool:
	if weapons != null and weapons.has_method("use_bomb"):
		return bool(weapons.call("use_bomb"))
	return false

## Apply a power-up kind (P/W/B/S/H/L/E). Called on PowerPickup contact.
func _apply_powerup(kind: String) -> void:
	match kind:
		"P":
			if weapons != null and weapons.has_method("upgrade_power"):
				weapons.call("upgrade_power")
				emit_signal("weapon_changed", weapons.weapon_id, weapons.power)
		"W":
			if weapons != null and weapons.has_method("set_weapon"):
				var ids: Array = []
				if ResourceLoader.exists("res://Scripts/weapons/WeaponDefs.gd"):
					ids = load("res://Scripts/weapons/WeaponDefs.gd").call("weapon_ids")
				ids = ids.filter(func(id): return id != (weapons.weapon_id if weapons else ""))
				if not ids.is_empty():
					weapons.call("set_weapon", ids[randi() % ids.size()])
					emit_signal("weapon_changed", weapons.weapon_id, weapons.power)
		"B":
			if weapons != null:
				weapons.bombs = mini(5, int(weapons.bombs) + 1)
		"S":
			shield_time = SHIELD_SECONDS
			emit_signal("shield_changed", true)
		"H":
			add_health(30)
		"L":
			lives += 1
			emit_signal("lives_changed", lives)
		"E":
			set_energy(100)
			is_energy_reloading = false
			_overheated = false
	_create_info(kind, PowerPickupScript.kind_color(kind))

## Lose one life: respawn with invulnerability, or final game over at 0.
func _lose_life() -> void:
	if lives > 1:
		lives -= 1
		emit_signal("lives_changed", lives)
		emit_signal("life_lost", lives)
		respawn()
	else:
		lives = 0
		emit_signal("lives_changed", 0)
		emit_signal("death", score)

func respawn() -> void:
	position = Vector2.ZERO
	rotation = 0.0
	linear_velocity = Vector2.ZERO
	move_input = Vector2.ZERO
	health = 100
	energy = 100
	is_energy_reloading = false
	_overheated = false
	invuln_time = RESPAWN_INVULN
	shield_time = 0.0
	if weapons != null and weapons.has_method("downgrade_power"):
		weapons.call("downgrade_power")
		emit_signal("weapon_changed", weapons.weapon_id, weapons.power)
	emit_signal("health_changed", health)
	emit_signal("energy_changed", energy)
	# Raiden-style respawn clear: wipe hostiles within 320 px so the player
	# never respawns inside a bullet wall.
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e is Node2D and position.distance_to(e.position) < 320.0:
			if e.has_method("destroy"):
				e.call("destroy")

func _spawn_muzzle_flash() -> void:
	var flash := PoolUtil.spawn_fx(self, "muzzle_flash", muzzle_flash)
	if flash == null:
		return
	var tip: Vector2 = position + Vector2(0, -muzzle_offset).rotated(rotation)
	flash.call("setup", tip, rotation)

## Layered thruster: the GPU trail stays on/off (changing `amount` would
## reallocate the particle buffer), the glow quad carries the analog strength.
func _update_thruster(magnitude: float) -> void:
	if magnitude > 0.01:
		start_turbine()
		$thruster_glow.visible = true
		var k := clampf(magnitude, 0.0, 1.0)
		$thruster_glow.scale = Vector2(0.16 + 0.08 * k, 0.24 + 0.26 * k)
		$thruster_glow.modulate.a = 0.25 + 0.45 * k
	else:
		stop_turbine()
		$thruster_glow.visible = false

func _enter_overheat():
	_overheated = true
	is_energy_reloading = false
	$energy_timer.start()
	if !$no_energy_sound.playing:
		$no_energy_sound.play()

func start_turbine():
	if ! $turbine_sound.playing:
		$turbine_sound.play()
		$turbine_particles.emitting = true
		$thruster_core.emitting = true

func stop_turbine():
	if $turbine_sound.playing:
		$turbine_sound.stop()
		$turbine_particles.emitting = false
		$thruster_core.emitting = false

func add_health(amount):
	# Raiden rebuild: shield and post-respawn invulnerability eat damage.
	if amount < 0 and (shield_time > 0.0 or invuln_time > 0.0):
		return
	health = clamp(health + amount, 0, 100)
	if amount < 0:
		# VFX: subtle red impact flash on the shared post pass (no-op headless).
		VisualFx.flash(Color(1.0, 0.32, 0.25),
			clampf(0.14 + absf(amount) * 0.008, 0.14, 0.38), 5.0)
	_create_info(str(amount) + "HP", Color(1, 0, 0) if amount < 0 else Color(0, 1, 0))
	emit_signal("health_changed", health)
	if health == 0:
		_lose_life()

## Authoritative setters. HUD._apply_damage / _apply_energy_drain and
## main_menu._ready() call these; they must stay defined or every one of those
## call sites becomes a runtime error inside a signal handler.
func set_health(value: int) -> void:
	health = clampi(value, 0, 100)
	emit_signal("health_changed", health)

func set_energy(value: int) -> void:
	energy = clampi(value, 0, 100)
	emit_signal("energy_changed", energy)

func add_energy(amount):
	energy = clamp(energy + amount, 0, 100)
	emit_signal("energy_changed", energy)

func add_score(amount):
	score = max(0, score + amount)
	# Raiden rebuild: extra life every 100k points.
	while score >= _next_extra_life:
		lives += 1
		_next_extra_life += EXTRA_LIFE_STEP
		emit_signal("lives_changed", lives)
		_create_info("1UP", Color(1.0, 0.6, 0.9))
	emit_signal("score_changed", score)

func _on_player_body_entered(body):
	if body is Meteor && ! $crash_sound.playing:
		$crash_sound.play()
		var crash_velocity = clamp((body.linear_velocity - linear_velocity).length(), 0, 800) / 800
		var health_penalty = floor(lerp(0, 30, crash_velocity * body.mass))
		if health_penalty > 0:
			PoolUtil.shake(self, 4.0 + 14.0 * crash_velocity)
		add_health(-health_penalty)
	elif body is PowerPickupScript:
		_apply_powerup(body.kind)
		body.pickup(self)
	elif body is PickUp:
		body.pickup(self)

func _on_energy_timer_timeout():
	is_energy_reloading = true

func _create_info(info, color):
	var new_info_text := PoolUtil.spawn_fx(self, "info_text", info_text)
	if new_info_text != null:
		new_info_text.call("setup", info, position, color)

#GROUP restartable
func restart():
	position = Vector2(0, 0)
	rotation = 0.0
	move_input = Vector2.ZERO
	_fire_cooldown = 0.0
	_overheated = false
	is_energy_reloading = false
	lives = 3
	_next_extra_life = EXTRA_LIFE_STEP
	shield_time = 0.0
	invuln_time = 0.0
	if weapons != null:
		weapons.power = 1
		weapons.bombs = 3
		if weapons.has_method("set_weapon"):
			weapons.call("set_weapon", "vulcan")
		emit_signal("weapon_changed", weapons.weapon_id, weapons.power)
	emit_signal("lives_changed", lives)
	add_health(100)
	add_energy(100)
	add_score(-score)
