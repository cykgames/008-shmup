extends Node
## Headless tests for PowerPickup + LevelSelect (008-shmup SUP).
## Run: godot --headless --path . res://tools/test_supplies.tscn
## Prints RESULT=PASS / RESULT=FAIL lines; exits 0 only if all pass.
## Uses preload() instead of global class names so the test does not
## depend on the editor global-script-class cache being refreshed.

const PP = preload("res://Scripts/pickups/PowerPickup.gd")
const LS = preload("res://Scripts/gui/LevelSelect.gd")
const SD = preload("res://Scripts/levels/SaveData.gd")

var _failures := 0
var _emitted: Array = []

func _check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("RESULT=PASS ", name)
	else:
		_failures += 1
		print("RESULT=FAIL ", name, " ", detail)

func _on_collected(k: String) -> void:
	_emitted.append(k)

func _ready() -> void:
	var pp_script: GDScript = load("res://Scripts/pickups/PowerPickup.gd")
	var ls_script: GDScript = load("res://Scripts/gui/LevelSelect.gd")
	var instantiable := pp_script != null and ls_script != null \
		and pp_script.can_instantiate() and ls_script.can_instantiate()
	_check("scripts_instantiable", instantiable)
	if not instantiable:
		print("RESULT=FAIL all failures=", _failures)
		get_tree().quit(1)
		return
	_test_power_pickup_kinds()
	_test_effect_summaries()
	_test_level_select()
	if _failures == 0:
		print("RESULT=PASS all")
		get_tree().quit(0)
	else:
		print("RESULT=FAIL all failures=", _failures)
		get_tree().quit(1)

func _test_power_pickup_kinds() -> void:
	var dummy := Node2D.new()
	dummy.name = "player"
	dummy.add_to_group("player")
	add_child(dummy)
	for k in PP.KINDS:
		_emitted.clear()
		var pickup = PP.new()
		add_child(pickup)
		pickup.collected.connect(_on_collected)
		pickup.setup(Vector2(100, 100), k)
		_check("pickup_kind_" + k, pickup.kind == k, "kind=" + str(pickup.kind))
		_check("pickup_color_" + k, pickup.glow_color == PP.kind_color(k))
		# Direct contact-handler call (headless-safe, no physics needed).
		pickup.collect(dummy)
		_check("pickup_emits_" + k, _emitted == [k], str(_emitted))
		pickup.queue_free()
	# Body-entered path with a non-player body must not emit.
	var pickup2 = PP.new()
	add_child(pickup2)
	pickup2.setup(Vector2(0, 0), "B")
	_emitted.clear()
	pickup2.collected.connect(_on_collected)
	var stranger := Node2D.new()
	add_child(stranger)
	pickup2._on_body_entered(stranger)
	_check("pickup_ignores_non_player", _emitted.is_empty(), str(_emitted))
	pickup2.queue_free()
	dummy.queue_free()

func _test_effect_summaries() -> void:
	var seen := {}
	var ok := true
	for k in PP.KINDS:
		var s := PP.effect_summary(k)
		if s == "" or seen.has(s):
			ok = false
		seen[s] = true
	_check("effect_summary_all_7", ok and seen.size() == 7, str(seen.size()))
	_check("effect_summary_unknown_fallback", PP.effect_summary("?") != "")

func _test_level_select() -> void:
	SD.reset()
	var ls = LS.new()
	add_child(ls)
	_check("levelselect_grid_50", ls.grid_button_count() == 50, str(ls.grid_button_count()))
	_check("levelselect_chapter1", ls.current_chapter == 1)
	_check("levelselect_level1_current", ls.cell_state(1) == "current", ls.cell_state(1))
	_check("levelselect_level2_locked", ls.cell_state(2) == "locked", ls.cell_state(2))
	var b1 := ls.get_cell_button(1)
	_check("levelselect_cell_size", b1 != null and b1.custom_minimum_size.x >= 88 and b1.custom_minimum_size.y >= 88)
	# Chapter pager: chapter 2 covers 51..100.
	ls.show_chapter(2)
	_check("levelselect_chapter2", ls.current_chapter == 2 and ls.grid_button_count() == 50)
	_check("levelselect_chapter2_first", ls.get_cell_button(51) != null and ls.get_cell_button(50) == null)
	ls.show_chapter(1)
	# Cleared state after mark_cleared(3, 500, 2).
	SD.mark_cleared(3, 500, 2)
	ls.show_chapter(1)
	_check("levelselect_level3_cleared", ls.cell_state(3) == "cleared", ls.cell_state(3))
	var b3 := ls.get_cell_button(3)
	_check("levelselect_level3_meta", b3 != null and b3.get_meta("state") == "cleared" and b3.get_meta("level") == 3)
	_check("levelselect_level3_text", b3 != null and "Stars: 2/3" in b3.text and "Best: 500" in b3.text, b3.text if b3 != null else "null")
	# Locked tap must not emit; unlocked tap must emit level_chosen.
	# NOTE: probe level 5, not 2 -- mark_cleared(3) above legitimately unlocks
	# level 2 for replay (unlocked pointer = 4), so a level-2 press would emit.
	var chosen: Array = []
	ls.level_chosen.connect(func(level: int) -> void: chosen.append(level))
	var b2 := ls.get_cell_button(5)
	if b2 != null:
		b2.pressed.emit()
	_check("levelselect_locked_no_emit", chosen.is_empty(), str(chosen))
	var b1b := ls.get_cell_button(1)
	if b1b != null:
		b1b.pressed.emit()
	_check("levelselect_level_chosen", chosen == [1], str(chosen))
	SD.reset()
