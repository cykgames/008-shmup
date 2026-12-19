extends Node
## BGM player for 008-shmup (audio-replacement pass, 2026-12-19).
##
## Replaces the procedural Audio/bgm.wav chiptune (tools/gen_audio.py) with
## real CC0 / OGA-BY 3.0 tracks: one menu track plus one track per wave
## backdrop theme (BackgroundThemes), A/B crossfaded on theme change. The
## autoload name "main_music" and its position in project.godot are
## unchanged; the scene is now a plain Node owning two pooled
## AudioStreamPlayers on the "music" bus.
##
## Track table (source + license recorded in CREDITS.md):
##   menu                <- chill-main-menu-music  (OGA-BY 3.0)
##   theme0 Deep Field   <- space-music            (CC0)
##   theme1 Outer Rim    <- last-stand-in-space    (OGA-BY 3.0)
##   theme2 Dust Belt    <- covert-operations      (CC0)
##   theme3 Storm Front  <- action-theme-song      (CC0)
##   theme4 Giant's Court<- global-resonance       (CC0)
##
## Headless contract (same as the other cykgames audio autoloads): streams
## are still loaded so tests can assert them, but nothing is played and no
## AudioStreamPlayers are created.

const THEME_TRACKS: Array[String] = [
	"theme0_deep_field",
	"theme1_outer_rim",
	"theme2_dust_belt",
	"theme3_storm_front",
	"theme4_giants_court",
]

const FADE_SECONDS := 0.8
const FADE_FLOOR_DB := -36.0

var _streams: Dictionary = {}
var _players: Array = []
var _active := 0
var _current := ""
var _headless := false


## Static so tests (and any future caller) can map a theme index to its
## track key without an instance.
static func track_for_theme(index: int) -> String:
	return THEME_TRACKS[clampi(index, 0, THEME_TRACKS.size() - 1)]


func _ready() -> void:
	_headless = DisplayServer.get_name() == "headless"
	for key in ["menu"] + THEME_TRACKS:
		var path := "res://Audio/bgm/%s.ogg" % key
		if ResourceLoader.exists(path):
			var s: AudioStream = load(path)
			if s != null:
				# Loop forward so a 45 s trim plays seamlessly under a
				# wave that can last minutes. loop_mode 1 = LOOP_MODE_FORWARD
				# (the enum constant name is not resolvable in 4.7 GDScript).
				if "loop_mode" in s:
					s.loop_mode = 1
				elif "loop" in s:
					s.loop = true
				_streams[key] = s
	if _headless:
		return
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "music"
		add_child(p)
		_players.append(p)
	play_menu()


func play_menu() -> void:
	_play_key("menu")


func play_for_theme(index: int) -> void:
	_play_key(track_for_theme(index))


func stop_all() -> void:
	_current = ""
	for p in _players:
		var ap: AudioStreamPlayer = p
		ap.stop()


func _play_key(key: String) -> void:
	if _headless or key == _current or not _streams.has(key) or _players.is_empty():
		return
	_current = key
	var incoming: AudioStreamPlayer = _players[_active]
	var outgoing: AudioStreamPlayer = _players[1 - _active]
	_active = 1 - _active
	var was_playing := outgoing.playing
	if was_playing:
		var tw := create_tween()
		tw.tween_property(outgoing, "volume_db", FADE_FLOOR_DB, FADE_SECONDS)
		tw.tween_callback(outgoing.stop)
	incoming.stream = _streams[key]
	incoming.volume_db = FADE_FLOOR_DB if was_playing else 0.0
	incoming.play()
	if was_playing:
		var tw2 := create_tween()
		tw2.tween_property(incoming, "volume_db", 0.0, FADE_SECONDS)