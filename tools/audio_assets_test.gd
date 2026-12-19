extends Node
## Audio-replacement gate for 008-shmup (headless). Test-first: must FAIL on
## the pre-audio baseline (procedural Audio/bgm.wav, single autoplay player,
## no per-theme tracks) and PASS after the CC0/OGA-BY asset integration.
##
## Run:
##   godot --headless --path . res://tools/audio_assets_test.tscn

const BGM_KEYS := [
	"menu",
	"theme0_deep_field",
	"theme1_outer_rim",
	"theme2_dust_belt",
	"theme3_storm_front",
	"theme4_giants_court",
]
const SFX_KEYS := ["crash", "explosion", "laser7", "pepSound1", "powerUp5", "thruster"]
const MAX_BGM_SECONDS := 50.0

var _fails := 0


func _expect(cond: bool, what: String) -> void:
	if cond:
		print("AUDIO_OK: ", what)
	else:
		print("AUDIO_FAIL: ", what)
		_fails += 1


func _ogg_magic(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var head := f.get_buffer(4)
	f.close()
	return head.get_string_from_ascii() == "OggS"


func _read_text(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var f := FileAccess.open(path, FileAccess.READ)
	var t := f.get_as_text()
	f.close()
	return t


func _attr(line: String, name: String) -> String:
	var key := name + "=\""
	var i := line.find(key)
	if i < 0:
		return ""
	var j := line.find("\"", i + key.length())
	if j < 0:
		return ""
	return line.substr(i + key.length(), j - i - key.length())


func _ready() -> void:
	# BGM_FILES — 6 tracks (menu + 5 wave themes) staged as OGG.
	var bgm_missing := 0
	for k in BGM_KEYS:
		var p := "res://Audio/bgm/%s.ogg" % k
		if not FileAccess.file_exists(p):
			bgm_missing += 1
			print("  missing BGM: ", p)
	_expect(bgm_missing == 0, "BGM_FILES all 6 BGM tracks present (missing=%d)" % bgm_missing)
	# BGM_FORMAT — valid OGG containers.
	var bgm_bad := 0
	for k in BGM_KEYS:
		var p := "res://Audio/bgm/%s.ogg" % k
		if FileAccess.file_exists(p) and not _ogg_magic(p):
			bgm_bad += 1
	_expect(bgm_bad == 0, "BGM_FORMAT all BGM files are valid OGG (bad=%d)" % bgm_bad)
	# BGM_TRIM — APK budget guard: every track <= 50 s.
	var bgm_long := 0
	var bgm_lens := []
	for k in BGM_KEYS:
		var p := "res://Audio/bgm/%s.ogg" % k
		if FileAccess.file_exists(p):
			var s := ResourceLoader.load(p)
			if s != null and s.has_method("get_length"):
				var d: float = s.get_length()
				bgm_lens.append(d)
				if d > MAX_BGM_SECONDS:
					bgm_long += 1
	_expect(bgm_long == 0, "BGM_TRIM every track <= %.0f s (long=%d, lens=%s)" \
		% [MAX_BGM_SECONDS, bgm_long, str(bgm_lens)])
	# NO_LEGACY_BGM — the procedural chiptune must be gone.
	_expect(not FileAccess.file_exists("res://Audio/bgm.wav"),
		"NO_LEGACY_BGM procedural Audio/bgm.wav removed")
	# MUSIC_SCRIPT — main_music autoload is script-driven with track switching.
	var tscn := _read_text("res://Scenes/main_music.tscn")
	var ext_paths := {}
	for line in tscn.split("\n"):
		if line.begins_with("[ext_resource"):
			var eid := _attr(line, "id")
			var epath := _attr(line, "path")
			if eid != "" and epath != "":
				ext_paths[eid] = epath
	var script_path := ""
	for line in tscn.split("\n"):
		if line.contains("script = ExtResource"):
			var marker := "ExtResource(\""
			var i := line.find(marker)
			if i >= 0:
				var j := line.find("\")", i)
				if j > i:
					var sid := line.substr(i + marker.length(), j - i - marker.length())
					if ext_paths.has(sid):
						script_path = ext_paths[sid]
	var mm_src := _read_text(script_path) if script_path != "" else ""
	var music_ok := script_path != "" \
		and mm_src.contains("func play_for_theme") \
		and mm_src.contains("func play_menu") \
		and mm_src.contains("headless")
	_expect(music_ok, "MUSIC_SCRIPT main_music.tscn script-driven with play_for_theme/play_menu + headless guard (script=%s)" % script_path)
	# THEME_COVERAGE — 5 wave themes map to >= 3 distinct tracks.
	# Call the static helper on the loaded script resource (no class_name dep).
	var coverage_ok := false
	if script_path != "" and FileAccess.file_exists(script_path):
		var mm_script := load(script_path)
		if mm_script != null and mm_script.has_method("track_for_theme"):
			var distinct := {}
			for i in 5:
				distinct[mm_script.track_for_theme(i)] = true
			coverage_ok = distinct.size() >= 3
	_expect(coverage_ok, "THEME_COVERAGE 5 themes map to >= 3 distinct BGM tracks")
	# SFX_FILES — the 6 existing SFX stay.
	var sfx_missing := 0
	for k in SFX_KEYS:
		var p := "res://Audio/%s.ogg" % k
		if not FileAccess.file_exists(p):
			sfx_missing += 1
			print("  missing SFX: ", p)
	_expect(sfx_missing == 0, "SFX_FILES all 6 SFX present (missing=%d)" % sfx_missing)
	# CREDITS — every asset recorded with license + download date.
	var credits := _read_text("res://CREDITS.md")
	var credits_ok := credits.contains("2026-12-19") \
		and credits.contains("CC0") \
		and credits.contains("kenney.nl") \
		and credits.contains("opengameart.org")
	for k in BGM_KEYS:
		if not credits.contains(k):
			credits_ok = false
	_expect(credits_ok, "CREDITS records every BGM track + kenney/opengameart URLs + license + 2026-12-19")
	# HEADLESS_SAFE — autoload must not crash in headless.
	var mm := get_node_or_null("/root/main_music")
	if mm != null and mm.has_method("play_menu"):
		mm.play_menu()
		mm.play_for_theme(0)
		mm.play_for_theme(4)
		_expect(true, "HEADLESS_SAFE play_menu/play_for_theme do not crash in headless")
	else:
		_expect(false, "HEADLESS_SAFE main_music autoload lacks play_menu/play_for_theme API")

	if _fails == 0:
		print("AUDIO_PASS")
	else:
		print("AUDIO_FAIL count=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)