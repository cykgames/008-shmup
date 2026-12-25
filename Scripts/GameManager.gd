extends Node
## GameManager (008-shmup). Raiden rebuild: owns the campaign flow --
## level start/clear/advance, boss bar relay, save integration, and the
## game-over card. Endless mode (WaveDirector) stays available for the
## post-500 path and the W6 test harness.

#SCENES
@export var game_over_scene: PackedScene
@export var pause_scene: PackedScene
@export var settings_scene: PackedScene

var is_game_over = false

## Campaign state (raiden rebuild).
var campaign_level := 1
var _runner: Node = null
var _hud: Node = null
var _player: Node = null
var _boss_poll_t := 0.0
var _advance_pending := false

func _ready() -> void:
	_runner = get_parent().get_node_or_null("level_runner")
	_hud = get_parent().get_node_or_null("hud")
	_player = get_parent().get_node_or_null("player")
	# Campaign replaces the endless wave director.
	var wd := get_parent().get_node_or_null("wave_director")
	if wd != null:
		wd.enabled = false
	if _runner != null:
		if _runner.has_signal("level_cleared"):
			_runner.connect("level_cleared", _on_level_cleared)
		if _runner.has_signal("boss_started"):
			_runner.connect("boss_started", _on_boss_started)
		if _runner.has_signal("boss_defeated"):
			_runner.connect("boss_defeated", _on_boss_defeated)
		campaign_level = clampi(SceneManager.next_level, 1, 500)
		_runner.call("start_level", campaign_level)
		if _hud != null and _hud.has_method("show_level"):
			_hud.call("show_level", campaign_level)
	if _player != null:
		if _player.has_signal("lives_changed"):
			_player.connect("lives_changed", _on_lives_changed)
		if _player.has_signal("weapon_changed"):
			_player.connect("weapon_changed", _on_weapon_changed)
		if _player.has_signal("life_lost"):
			_player.connect("life_lost", _on_life_lost)
		if _hud != null:
			if _hud.has_method("set_lives"):
				_hud.call("set_lives", _player.lives)
			if _hud.has_method("set_bombs") and _player.weapons != null:
				_hud.call("set_bombs", int(_player.weapons.bombs))
			if _hud.has_method("set_weapon") and _player.weapons != null:
				_hud.call("set_weapon", String(_player.weapons.weapon_id), int(_player.weapons.power))

func _process(delta: float) -> void:
	# Boss HP bar polling (0.25 s): BossBase keeps hp (max) / _hp_left (cur).
	if _runner != null and _runner.get("_state") == "boss":
		_boss_poll_t += delta
		if _boss_poll_t >= 0.25:
			_boss_poll_t = 0.0
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e.has_method("get") and String(e.get("boss_id")) != "":
					var cur := float(e.get("_hp_left"))
					var mx := maxf(float(e.get("hp")), 1.0)
					if _hud != null and _hud.has_method("set_boss_hp"):
						_hud.call("set_boss_hp", cur, mx)
					break

func _input(event):
	if event.is_action_pressed("pause") && !is_game_over:
		toggle_pause()

## Shared by the desktop pause key and the HUD pause button (touch).
func toggle_pause():
	if is_game_over:
		return
	var current_pause = get_parent().get_node_or_null("pause")
	if current_pause:
		current_pause.close()
	else:
		var new_pause = pause_scene.instantiate()
		get_parent().add_child(new_pause)

func game_over(final_score):
	is_game_over = true
	get_tree().paused = true
	var game_over = game_over_scene.instantiate()
	game_over.setup(final_score, _wave_label())
	get_parent().add_child(game_over)

## Which wave the run ended on, reported on the game-over card.
func _wave_label() -> String:
	if _runner != null and int(_runner.get("current_level")) > 0:
		return "Level " + str(int(_runner.get("current_level")))
	var director := get_parent().get_node_or_null("wave_director")
	if director != null and director.has_method("current_wave_name"):
		return String(director.call("current_wave_name"))
	return ""

func _on_player_death(final_score):
	game_over(final_score)

## Campaign: level cleared -> save, banner, auto-advance after a beat.
func _on_level_cleared(level: int, score_bonus: int, stars: int) -> void:
	SaveData.mark_cleared(level, int(_player.score) + score_bonus, stars)
	if _hud != null and _hud.has_method("announce_score"):
		_hud.call("announce_score", score_bonus)
	if _advance_pending:
		return
	_advance_pending = true
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_callback(_advance_to_next)

func _advance_to_next() -> void:
	_advance_pending = false
	var nxt := campaign_level + 1
	if nxt > 500:
		# Post-campaign: endless mode via the wave director.
		campaign_level = 500
		var wd := get_parent().get_node_or_null("wave_director")
		if wd != null:
			wd.enabled = true
			if wd.has_method("goto_wave"):
				wd.call("goto_wave", 0)
		return
	campaign_level = nxt
	SceneManager.next_level = nxt
	if _runner != null:
		_runner.call("start_level", nxt)
		if _hud != null and _hud.has_method("show_level"):
			_hud.call("show_level", nxt)

## Continue from the game-over card: retry the same level with fresh lives.
func continue_run() -> void:
	is_game_over = false
	get_tree().paused = false
	if _player != null and _player.has_method("restart"):
		_player.call("restart")
	if _runner != null:
		_runner.call("start_level", campaign_level)
		if _hud != null and _hud.has_method("show_level"):
			_hud.call("show_level", campaign_level)

func _on_boss_started(boss_id: String) -> void:
	if _hud != null and _hud.has_method("show_boss"):
		_hud.call("show_boss", String(boss_id).trim_prefix("boss_"))

func _on_boss_defeated(_boss_id: String) -> void:
	if _hud != null and _hud.has_method("hide_boss"):
		_hud.call("hide_boss")

func _on_lives_changed(lives: int) -> void:
	if _hud != null and _hud.has_method("set_lives"):
		_hud.call("set_lives", lives)

func _on_weapon_changed(weapon_id: String, power: int) -> void:
	if _hud != null and _hud.has_method("set_weapon"):
		_hud.call("set_weapon", weapon_id, power)
	if _hud != null and _hud.has_method("set_bombs") and _player != null and _player.weapons != null:
		_hud.call("set_bombs", int(_player.weapons.bombs))

func _on_life_lost(_lives_left: int) -> void:
	if _hud != null and _hud.has_method("set_bombs") and _player != null and _player.weapons != null:
		_hud.call("set_bombs", int(_player.weapons.bombs))

#GROUP restartable
func restart():
	is_game_over = false
	get_tree().paused = false
