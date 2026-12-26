extends SceneTree
## Offline bake of every procedural background texture into
## res://fx/bg_tex/<kind>_<seed>.png.
##
## Why: building all 142 unique theme/scene textures with the GDScript pixel
## generators at startup took ~25-30 s of CPU (solar_corona ~2.4 s total,
## spire_range ~1.0 s/tex, cloud_bank ~0.45 s/tex ...). On the Web build
## (wasm, no threads) that blocked the first ~20 s of play. BackgroundDirector
## now loads these PNGs and only falls back to the generators when an asset
## is missing.
##
## Re-run after editing BackgroundThemes.gd or any tile generator:
##   godot --headless --path . -s res://tools/bake_bg_tex.gd
##   godot --headless --path . --import     (import the new PNGs)
## Prints: BAKE_DONE keys=<n> bytes=<n> ms=<n>

const BG_PATH := "res://Scripts/BackgroundDirector.gd"
const THEMES_PATH := "res://Scripts/BackgroundThemes.gd"
const OUT_DIR := "res://fx/bg_tex"


func _init() -> void:
	var bg: Script = load(BG_PATH)
	var themes: Script = load(THEMES_PATH)
	var pairs: Dictionary = {}
	for theme in themes.THEMES:
		for spec in theme["layers"]:
			pairs[_key(spec)] = [String(spec["kind"]), int(spec["seed"])]
	for scene in themes.SCENES:
		for spec in scene["layers"]:
			pairs[_key(spec)] = [String(spec["kind"]), int(spec["seed"])]
	var keys: Array = pairs.keys()
	keys.sort()

	var dir_abs := ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(dir_abs)
	_remove_stale(dir_abs, pairs)

	var total_bytes := 0
	var t0 := Time.get_ticks_msec()
	var written := 0
	for key in keys:
		var pair: Array = pairs[key]
		var tex: Texture2D = bg._build_texture(pair[0], int(pair[1]))
		if tex == null:
			printerr("BAKE_FAIL ", key, " (no texture)")
			quit(1)
			return
		var img: Image = tex.get_image()
		var abs_path := dir_abs + "/" + String(key) + ".png"
		var err := img.save_png(abs_path)
		if err != OK:
			printerr("BAKE_FAIL ", key, " err=", err)
			quit(1)
			return
		total_bytes += FileAccess.get_file_as_bytes(abs_path).size()
		written += 1
	print("BAKE_DONE keys=%d written=%d bytes=%d ms=%d" % [
		keys.size(), written, total_bytes, Time.get_ticks_msec() - t0])
	quit(0)


func _key(spec: Dictionary) -> String:
	return String(spec["kind"]) + "_" + str(int(spec["seed"]))


## Drop PNGs (and their .import sidecars) whose key is no longer in the table.
func _remove_stale(dir_abs: String, pairs: Dictionary) -> void:
	var da := DirAccess.open(dir_abs)
	if da == null:
		return
	for f in da.get_files():
		var name := String(f)
		if not (name.ends_with(".png") or name.ends_with(".png.import")):
			continue
		var base := name.trim_suffix(".import").trim_suffix(".png")
		if not pairs.has(base):
			da.remove(name)
			print("BAKE_REMOVE stale ", name)
