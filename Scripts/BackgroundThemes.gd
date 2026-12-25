extends RefCounted
class_name BackgroundThemes
## Backdrop theme table for BackgroundDirector (008-shmup W6).
##
## A theme is a list of *layer kinds*, and a kind is a structural element type
## (parallax star points, motion-streak stars, dust grid, far planet, debris
## field, nebula sheet) -- not a colour. Two themes are only allowed to share
## a kind if their layer composition differs; the W6 test asserts that every
## theme has a unique sorted kind fingerprint and that the catalog holds at
## least four structurally different kinds, so "same scene, different hue"
## cannot pass.
##
## All backdrop textures are generated procedurally at runtime from pure pixel
## maths, so no new art bytes ship.

const KIND_NEBULA := "nebula_sheet"
const KIND_STAR_POINTS := "star_points"
const KIND_STAR_STREAKS := "star_streaks"
const KIND_DUST_GRID := "dust_grid"
const KIND_PLANET := "planet_far"
const KIND_DEBRIS := "debris_field"
const KIND_ICE_CRACKS := "ice_cracks"
const KIND_LAVA_FLOW := "lava_flow"
const KIND_BUBBLE_COLUMNS := "bubble_columns"
const KIND_CITY_GRID := "city_grid"
const KIND_SOLAR_FLARE := "solar_flare"

const THEMES: Array = [
	{
		"name": "Deep Field",
		"layers": [
			{"kind": KIND_NEBULA, "speed": 0.10, "scale": 1.00, "seed": 11,
				"tint": Color(0.42, 0.50, 0.78, 0.62)},
			{"kind": KIND_STAR_POINTS, "speed": 0.26, "scale": 1.00, "seed": 23,
				"tint": Color(1.0, 1.0, 1.0, 0.95)},
			{"kind": KIND_STAR_STREAKS, "speed": 0.52, "scale": 1.00, "seed": 37,
				"tint": Color(0.82, 0.90, 1.0, 0.85)},
		],
	},
	{
		"name": "Outer Rim",
		"layers": [
			{"kind": KIND_PLANET, "speed": 0.06, "scale": 1.00, "seed": 51,
				"offset_x": 210, "offset_y": 640,
				"tint": Color(0.72, 0.66, 0.58, 0.95)},
			{"kind": KIND_STAR_POINTS, "speed": 0.18, "scale": 1.00, "seed": 61,
				"tint": Color(0.95, 0.97, 1.0, 0.80)},
			{"kind": KIND_STAR_STREAKS, "speed": 0.46, "scale": 1.00, "seed": 71,
				"tint": Color(1.0, 0.94, 0.80, 0.90)},
		],
	},
	{
		"name": "Dust Belt",
		"layers": [
			{"kind": KIND_DUST_GRID, "speed": 0.14, "scale": 1.00, "seed": 83,
				"tint": Color(0.55, 0.85, 0.80, 0.62)},
			{"kind": KIND_DEBRIS, "speed": 0.34, "scale": 1.00, "seed": 97,
				"offset_x": 300, "offset_y": 120,
				"tint": Color(0.78, 0.74, 0.70, 0.90)},
			{"kind": KIND_STAR_POINTS, "speed": 0.58, "scale": 1.00, "seed": 103,
				"tint": Color(1.0, 1.0, 1.0, 0.70)},
		],
	},
	{
		"name": "Storm Front",
		"layers": [
			{"kind": KIND_NEBULA, "speed": 0.08, "scale": 1.15, "seed": 113,
				"tint": Color(0.86, 0.46, 0.36, 0.66)},
			{"kind": KIND_DUST_GRID, "speed": 0.22, "scale": 1.00, "seed": 127,
				"tint": Color(0.95, 0.70, 0.45, 0.52)},
			{"kind": KIND_STAR_STREAKS, "speed": 0.40, "scale": 1.00, "seed": 131,
				"tint": Color(1.0, 0.86, 0.72, 0.95)},
			{"kind": KIND_STAR_POINTS, "speed": 0.64, "scale": 1.00, "seed": 139,
				"tint": Color(1.0, 0.95, 0.90, 0.85)},
		],
	},
	{
		"name": "Giant's Court",
		"layers": [
			{"kind": KIND_PLANET, "speed": 0.05, "scale": 1.60, "seed": 149,
				"offset_x": -420, "offset_y": 980,
				"tint": Color(0.60, 0.72, 0.90, 0.95)},
			{"kind": KIND_DEBRIS, "speed": 0.26, "scale": 1.30, "seed": 151,
				"offset_x": 90, "offset_y": 540,
				"tint": Color(0.70, 0.68, 0.74, 0.95)},
			{"kind": KIND_NEBULA, "speed": 0.12, "scale": 0.90, "seed": 157,
				"tint": Color(0.48, 0.55, 0.72, 0.52)},
			{"kind": KIND_STAR_POINTS, "speed": 0.48, "scale": 1.00, "seed": 163,
				"tint": Color(0.92, 0.96, 1.0, 0.90)},
		],
	},
	{
		"name": "Ice Rift",
		"layers": [
			{"kind": KIND_ICE_CRACKS, "speed": 0.09, "scale": 1.00, "seed": 171,
				"tint": Color(0.78, 0.90, 1.0, 0.85)},
			{"kind": KIND_STAR_POINTS, "speed": 0.30, "scale": 1.00, "seed": 173,
				"tint": Color(0.92, 0.97, 1.0, 0.90)},
			{"kind": KIND_STAR_STREAKS, "speed": 0.55, "scale": 1.00, "seed": 179,
				"tint": Color(0.85, 0.93, 1.0, 0.85)},
		],
	},
	{
		"name": "Lava Foundry",
		"layers": [
			{"kind": KIND_LAVA_FLOW, "speed": 0.11, "scale": 1.00, "seed": 181,
				"tint": Color(1.0, 0.55, 0.25, 0.85)},
			{"kind": KIND_STAR_POINTS, "speed": 0.28, "scale": 1.00, "seed": 191,
				"tint": Color(1.0, 0.92, 0.82, 0.80)},
			{"kind": KIND_DEBRIS, "speed": 0.50, "scale": 1.00, "seed": 193,
				"offset_x": 140, "offset_y": 260,
				"tint": Color(0.85, 0.62, 0.48, 0.90)},
		],
	},
	{
		"name": "Bubble Abyss",
		"layers": [
			{"kind": KIND_BUBBLE_COLUMNS, "speed": 0.13, "scale": 1.00, "seed": 197,
				"tint": Color(0.55, 0.95, 0.90, 0.85)},
			{"kind": KIND_STAR_POINTS, "speed": 0.34, "scale": 1.00, "seed": 199,
				"tint": Color(0.85, 0.98, 1.0, 0.85)},
			{"kind": KIND_DUST_GRID, "speed": 0.58, "scale": 1.00, "seed": 211,
				"tint": Color(0.45, 0.85, 0.85, 0.55)},
		],
	},
	{
		"name": "Neon City",
		"layers": [
			{"kind": KIND_CITY_GRID, "speed": 0.15, "scale": 1.00, "seed": 223,
				"tint": Color(0.95, 0.55, 1.0, 0.85)},
			{"kind": KIND_STAR_POINTS, "speed": 0.32, "scale": 1.00, "seed": 227,
				"tint": Color(0.95, 0.95, 1.0, 0.85)},
			{"kind": KIND_STAR_STREAKS, "speed": 0.60, "scale": 1.00, "seed": 229,
				"tint": Color(1.0, 0.80, 0.95, 0.85)},
		],
	},
	{
		"name": "Solar Hive",
		"layers": [
			{"kind": KIND_SOLAR_FLARE, "speed": 0.10, "scale": 1.00, "seed": 233,
				"tint": Color(1.0, 0.85, 0.45, 0.85)},
			{"kind": KIND_STAR_POINTS, "speed": 0.30, "scale": 1.00, "seed": 239,
				"tint": Color(1.0, 0.97, 0.88, 0.90)},
			{"kind": KIND_DEBRIS, "speed": 0.52, "scale": 1.00, "seed": 241,
				"offset_x": 60, "offset_y": 420,
				"tint": Color(0.90, 0.78, 0.55, 0.90)},
		],
	},
]

static func count() -> int:
	return THEMES.size()

static func name_of(index: int) -> String:
	if index < 0 or index >= THEMES.size():
		return ""
	return String(THEMES[index]["name"])

static func layers_of(index: int) -> Array:
	if index < 0 or index >= THEMES.size():
		return []
	return THEMES[index]["layers"]

static func kind_catalog() -> Array[String]:
	return [KIND_NEBULA, KIND_STAR_POINTS, KIND_STAR_STREAKS,
		KIND_DUST_GRID, KIND_PLANET, KIND_DEBRIS,
		KIND_ICE_CRACKS, KIND_LAVA_FLOW, KIND_BUBBLE_COLUMNS,
		KIND_CITY_GRID, KIND_SOLAR_FLARE]
