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
const KIND_ORBITAL_RING := "orbital_ring"
const KIND_MEGASTRUCTURE := "megastructure"
const KIND_WRECK_FIELD := "wreck_field"
const KIND_SPIRE_RANGE := "spire_range"
const KIND_CRYSTAL_FIELD := "crystal_field"
const KIND_CLOUD_BANK := "cloud_bank"
const KIND_HIVE_WALL := "hive_wall"
const KIND_SOLAR_CORONA := "solar_corona"
const KIND_CITY_TOWERS := "city_towers"
const KIND_MOON_FAR := "moon_far"
const KIND_HAZE_BAND := "haze_band"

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

## Scene-composition table: 50 scenes, 5 sub-biomes per chapter.
## Scene index = (chapter-1)*5 + sub; base theme = chapter-1.
## Overlay layers use only the new landmark/atmosphere kinds so
## layer_kinds() stays unique within a scene and fingerprints differ.
const SCENES: Array = [
	{
		"name": "Coral Verge",
		"theme": 0,
		"palette": Color(0.95, 0.55, 0.55, 1.0),
		"fog": 0.30,
		"layers": [
			{"kind": KIND_ORBITAL_RING, "speed": 0.10, "scale": 1.00, "seed": 5000, "tint": Color(1.00, 0.58, 0.58, 0.52), "offset_x": 180, "offset_y": 920},
			{"kind": KIND_HAZE_BAND, "speed": 0.06, "scale": 1.00, "seed": 5013, "tint": Color(0.95, 0.55, 0.55, 0.38)}
		],
	},
	{
		"name": "Solar Lattice",
		"theme": 0,
		"palette": Color(1.00, 0.80, 0.45, 1.0),
		"fog": 0.22,
		"layers": [
			{"kind": KIND_MEGASTRUCTURE, "speed": 0.29, "scale": 1.00, "seed": 5097, "tint": Color(1.00, 0.84, 0.47, 0.52), "offset_x": 980, "offset_y": 260},
			{"kind": KIND_CLOUD_BANK, "speed": 0.11, "scale": 1.00, "seed": 5110, "tint": Color(1.00, 0.80, 0.45, 0.38)}
		],
	},
	{
		"name": "Ember Drift",
		"theme": 0,
		"palette": Color(0.90, 0.50, 0.35, 1.0),
		"fog": 0.38,
		"layers": [
			{"kind": KIND_WRECK_FIELD, "speed": 0.32, "scale": 1.00, "seed": 5194, "tint": Color(0.95, 0.53, 0.37, 0.52), "offset_x": 220, "offset_y": 880},
			{"kind": KIND_CRYSTAL_FIELD, "speed": 0.58, "scale": 1.00, "seed": 5207, "tint": Color(0.90, 0.50, 0.35, 0.45), "offset_x": 900, "offset_y": 300},
			{"kind": KIND_HAZE_BAND, "speed": 0.05, "scale": 1.00, "seed": 5220, "tint": Color(0.90, 0.50, 0.35, 0.30)}
		],
	},
	{
		"name": "Pearl Gate",
		"theme": 0,
		"palette": Color(0.85, 0.90, 1.00, 1.0),
		"fog": 0.18,
		"layers": [
			{"kind": KIND_MOON_FAR, "speed": 0.09, "scale": 1.00, "seed": 5291, "tint": Color(0.89, 0.95, 1.00, 0.52), "offset_x": 960, "offset_y": 300},
			{"kind": KIND_HAZE_BAND, "speed": 0.25, "scale": 1.00, "seed": 5304, "tint": Color(0.85, 0.90, 1.00, 0.38), "offset_x": 200, "offset_y": 900}
		],
	},
	{
		"name": "Quiet Nebula",
		"theme": 0,
		"palette": Color(0.55, 0.65, 1.00, 1.0),
		"fog": 0.45,
		"layers": [
			{"kind": KIND_CLOUD_BANK, "speed": 0.49, "scale": 1.00, "seed": 5388, "tint": Color(0.58, 0.68, 1.00, 0.52), "offset_x": 240, "offset_y": 860},
			{"kind": KIND_ORBITAL_RING, "speed": 0.08, "scale": 1.00, "seed": 5401, "tint": Color(0.55, 0.65, 1.00, 0.45)}
		],
	},
	{
		"name": "Ringed Outpost",
		"theme": 1,
		"palette": Color(0.80, 0.75, 0.60, 1.0),
		"fog": 0.25,
		"layers": [
			{"kind": KIND_ORBITAL_RING, "speed": 0.12, "scale": 1.00, "seed": 5485, "tint": Color(0.84, 0.79, 0.63, 0.52), "offset_x": 180, "offset_y": 920},
			{"kind": KIND_MEGASTRUCTURE, "speed": 0.07, "scale": 1.00, "seed": 5498, "tint": Color(0.80, 0.75, 0.60, 0.45)}
		],
	},
	{
		"name": "Derelict Spire",
		"theme": 1,
		"palette": Color(0.70, 0.72, 0.85, 1.0),
		"fog": 0.35,
		"layers": [
			{"kind": KIND_SPIRE_RANGE, "speed": 0.28, "scale": 1.00, "seed": 5582, "tint": Color(0.73, 0.76, 0.89, 0.52), "offset_x": 980, "offset_y": 260},
			{"kind": KIND_WRECK_FIELD, "speed": 0.13, "scale": 1.00, "seed": 5595, "tint": Color(0.70, 0.72, 0.85, 0.45)}
		],
	},
	{
		"name": "Wreck Garden",
		"theme": 1,
		"palette": Color(0.65, 0.80, 0.70, 1.0),
		"fog": 0.30,
		"layers": [
			{"kind": KIND_WRECK_FIELD, "speed": 0.31, "scale": 1.00, "seed": 5679, "tint": Color(0.68, 0.84, 0.73, 0.52), "offset_x": 220, "offset_y": 880},
			{"kind": KIND_CLOUD_BANK, "speed": 0.60, "scale": 1.00, "seed": 5692, "tint": Color(0.65, 0.80, 0.70, 0.38), "offset_x": 900, "offset_y": 300},
			{"kind": KIND_HAZE_BAND, "speed": 0.05, "scale": 1.00, "seed": 5705, "tint": Color(0.65, 0.80, 0.70, 0.30)}
		],
	},
	{
		"name": "Far Moon Anchorage",
		"theme": 1,
		"palette": Color(0.75, 0.82, 0.95, 1.0),
		"fog": 0.20,
		"layers": [
			{"kind": KIND_MOON_FAR, "speed": 0.11, "scale": 1.00, "seed": 5776, "tint": Color(0.79, 0.86, 1.00, 0.52), "offset_x": 960, "offset_y": 300},
			{"kind": KIND_HAZE_BAND, "speed": 0.26, "scale": 1.00, "seed": 5789, "tint": Color(0.75, 0.82, 0.95, 0.38), "offset_x": 200, "offset_y": 900}
		],
	},
	{
		"name": "Dustline Station",
		"theme": 1,
		"palette": Color(0.85, 0.70, 0.50, 1.0),
		"fog": 0.42,
		"layers": [
			{"kind": KIND_MEGASTRUCTURE, "speed": 0.48, "scale": 1.00, "seed": 5873, "tint": Color(0.89, 0.73, 0.53, 0.52), "offset_x": 240, "offset_y": 860},
			{"kind": KIND_HAZE_BAND, "speed": 0.07, "scale": 1.00, "seed": 5886, "tint": Color(0.85, 0.70, 0.50, 0.38)}
		],
	},
	{
		"name": "Broken Armada",
		"theme": 2,
		"palette": Color(0.80, 0.65, 0.45, 1.0),
		"fog": 0.40,
		"layers": [
			{"kind": KIND_WRECK_FIELD, "speed": 0.11, "scale": 1.00, "seed": 5970, "tint": Color(0.84, 0.68, 0.47, 0.52), "offset_x": 180, "offset_y": 920},
			{"kind": KIND_SPIRE_RANGE, "speed": 0.06, "scale": 1.00, "seed": 5983, "tint": Color(0.80, 0.65, 0.45, 0.45)}
		],
	},
	{
		"name": "Spire Dust",
		"theme": 2,
		"palette": Color(0.75, 0.70, 0.60, 1.0),
		"fog": 0.35,
		"layers": [
			{"kind": KIND_SPIRE_RANGE, "speed": 0.30, "scale": 1.00, "seed": 6067, "tint": Color(0.79, 0.73, 0.63, 0.52), "offset_x": 980, "offset_y": 260},
			{"kind": KIND_HAZE_BAND, "speed": 0.11, "scale": 1.00, "seed": 6080, "tint": Color(0.75, 0.70, 0.60, 0.38)}
		],
	},
	{
		"name": "Crystal Drift",
		"theme": 2,
		"palette": Color(0.60, 0.90, 0.85, 1.0),
		"fog": 0.28,
		"layers": [
			{"kind": KIND_CRYSTAL_FIELD, "speed": 0.30, "scale": 1.00, "seed": 6164, "tint": Color(0.63, 0.95, 0.89, 0.52), "offset_x": 220, "offset_y": 880},
			{"kind": KIND_CLOUD_BANK, "speed": 0.59, "scale": 1.00, "seed": 6177, "tint": Color(0.60, 0.90, 0.85, 0.38), "offset_x": 900, "offset_y": 300},
			{"kind": KIND_HAZE_BAND, "speed": 0.05, "scale": 1.00, "seed": 6190, "tint": Color(0.60, 0.90, 0.85, 0.30)}
		],
	},
	{
		"name": "Haze Crossing",
		"theme": 2,
		"palette": Color(0.85, 0.75, 0.55, 1.0),
		"fog": 0.50,
		"layers": [
			{"kind": KIND_CLOUD_BANK, "speed": 0.10, "scale": 1.00, "seed": 6261, "tint": Color(0.89, 0.79, 0.58, 0.52), "offset_x": 960, "offset_y": 300},
			{"kind": KIND_WRECK_FIELD, "speed": 0.25, "scale": 1.00, "seed": 6274, "tint": Color(0.85, 0.75, 0.55, 0.45), "offset_x": 200, "offset_y": 900}
		],
	},
	{
		"name": "Wreckfield Low",
		"theme": 2,
		"palette": Color(0.70, 0.60, 0.50, 1.0),
		"fog": 0.45,
		"layers": [
			{"kind": KIND_MEGASTRUCTURE, "speed": 0.50, "scale": 1.00, "seed": 6358, "tint": Color(0.73, 0.63, 0.53, 0.52), "offset_x": 240, "offset_y": 860},
			{"kind": KIND_WRECK_FIELD, "speed": 0.08, "scale": 1.00, "seed": 6371, "tint": Color(0.70, 0.60, 0.50, 0.45)}
		],
	},
	{
		"name": "Corona Front",
		"theme": 3,
		"palette": Color(1.00, 0.60, 0.35, 1.0),
		"fog": 0.32,
		"layers": [
			{"kind": KIND_SOLAR_CORONA, "speed": 0.10, "scale": 1.00, "seed": 6455, "tint": Color(1.00, 0.63, 0.37, 0.52), "offset_x": 180, "offset_y": 920},
			{"kind": KIND_CLOUD_BANK, "speed": 0.08, "scale": 1.00, "seed": 6468, "tint": Color(1.00, 0.60, 0.35, 0.38)}
		],
	},
	{
		"name": "Cloudbreak",
		"theme": 3,
		"palette": Color(0.95, 0.65, 0.45, 1.0),
		"fog": 0.48,
		"layers": [
			{"kind": KIND_CLOUD_BANK, "speed": 0.29, "scale": 1.00, "seed": 6552, "tint": Color(1.00, 0.68, 0.47, 0.52), "offset_x": 980, "offset_y": 260},
			{"kind": KIND_HAZE_BAND, "speed": 0.13, "scale": 1.00, "seed": 6565, "tint": Color(0.95, 0.65, 0.45, 0.38)}
		],
	},
	{
		"name": "Hive Storm",
		"theme": 3,
		"palette": Color(0.90, 0.55, 0.40, 1.0),
		"fog": 0.36,
		"layers": [
			{"kind": KIND_HIVE_WALL, "speed": 0.32, "scale": 1.00, "seed": 6649, "tint": Color(0.95, 0.58, 0.42, 0.52), "offset_x": 220, "offset_y": 880},
			{"kind": KIND_CLOUD_BANK, "speed": 0.60, "scale": 1.00, "seed": 6662, "tint": Color(0.90, 0.55, 0.40, 0.38), "offset_x": 900, "offset_y": 300},
			{"kind": KIND_HAZE_BAND, "speed": 0.05, "scale": 1.00, "seed": 6675, "tint": Color(0.90, 0.55, 0.40, 0.30)}
		],
	},
	{
		"name": "Solar Gate",
		"theme": 3,
		"palette": Color(1.00, 0.75, 0.40, 1.0),
		"fog": 0.24,
		"layers": [
			{"kind": KIND_MEGASTRUCTURE, "speed": 0.09, "scale": 1.00, "seed": 6746, "tint": Color(1.00, 0.79, 0.42, 0.52), "offset_x": 960, "offset_y": 300},
			{"kind": KIND_SOLAR_CORONA, "speed": 0.24, "scale": 1.00, "seed": 6759, "tint": Color(1.00, 0.75, 0.40, 0.45), "offset_x": 200, "offset_y": 900}
		],
	},
	{
		"name": "Ashen Spires",
		"theme": 3,
		"palette": Color(0.80, 0.55, 0.45, 1.0),
		"fog": 0.44,
		"layers": [
			{"kind": KIND_SPIRE_RANGE, "speed": 0.49, "scale": 1.00, "seed": 6843, "tint": Color(0.84, 0.58, 0.47, 0.52), "offset_x": 240, "offset_y": 860},
			{"kind": KIND_HIVE_WALL, "speed": 0.07, "scale": 1.00, "seed": 6856, "tint": Color(0.80, 0.55, 0.45, 0.45)}
		],
	},
	{
		"name": "Ringed Giant",
		"theme": 4,
		"palette": Color(0.65, 0.75, 1.00, 1.0),
		"fog": 0.22,
		"layers": [
			{"kind": KIND_ORBITAL_RING, "speed": 0.12, "scale": 1.00, "seed": 6940, "tint": Color(0.68, 0.79, 1.00, 0.52), "offset_x": 180, "offset_y": 920},
			{"kind": KIND_HAZE_BAND, "speed": 0.06, "scale": 1.00, "seed": 6953, "tint": Color(0.65, 0.75, 1.00, 0.38)}
		],
	},
	{
		"name": "Court of Spires",
		"theme": 4,
		"palette": Color(0.70, 0.80, 1.00, 1.0),
		"fog": 0.30,
		"layers": [
			{"kind": KIND_SPIRE_RANGE, "speed": 0.28, "scale": 1.00, "seed": 7037, "tint": Color(0.73, 0.84, 1.00, 0.52), "offset_x": 980, "offset_y": 260},
			{"kind": KIND_CRYSTAL_FIELD, "speed": 0.12, "scale": 1.00, "seed": 7050, "tint": Color(0.70, 0.80, 1.00, 0.45)}
		],
	},
	{
		"name": "Megastructure Court",
		"theme": 4,
		"palette": Color(0.75, 0.70, 0.85, 1.0),
		"fog": 0.26,
		"layers": [
			{"kind": KIND_MEGASTRUCTURE, "speed": 0.31, "scale": 1.00, "seed": 7134, "tint": Color(0.79, 0.73, 0.89, 0.52), "offset_x": 220, "offset_y": 880},
			{"kind": KIND_ORBITAL_RING, "speed": 0.59, "scale": 1.00, "seed": 7147, "tint": Color(0.75, 0.70, 0.85, 0.45), "offset_x": 900, "offset_y": 300},
			{"kind": KIND_HAZE_BAND, "speed": 0.05, "scale": 1.00, "seed": 7160, "tint": Color(0.75, 0.70, 0.85, 0.30)}
		],
	},
	{
		"name": "Crystal Court",
		"theme": 4,
		"palette": Color(0.60, 0.85, 1.00, 1.0),
		"fog": 0.20,
		"layers": [
			{"kind": KIND_CRYSTAL_FIELD, "speed": 0.11, "scale": 1.00, "seed": 7231, "tint": Color(0.63, 0.89, 1.00, 0.52), "offset_x": 960, "offset_y": 300},
			{"kind": KIND_HAZE_BAND, "speed": 0.25, "scale": 1.00, "seed": 7244, "tint": Color(0.60, 0.85, 1.00, 0.38), "offset_x": 200, "offset_y": 900}
		],
	},
	{
		"name": "Moon Court",
		"theme": 4,
		"palette": Color(0.80, 0.85, 1.00, 1.0),
		"fog": 0.28,
		"layers": [
			{"kind": KIND_MOON_FAR, "speed": 0.48, "scale": 1.00, "seed": 7328, "tint": Color(0.84, 0.89, 1.00, 0.52), "offset_x": 240, "offset_y": 860},
			{"kind": KIND_SPIRE_RANGE, "speed": 0.09, "scale": 1.00, "seed": 7341, "tint": Color(0.80, 0.85, 1.00, 0.45)}
		],
	},
	{
		"name": "Frost Spires",
		"theme": 5,
		"palette": Color(0.80, 0.92, 1.00, 1.0),
		"fog": 0.30,
		"layers": [
			{"kind": KIND_SPIRE_RANGE, "speed": 0.11, "scale": 1.00, "seed": 7425, "tint": Color(0.84, 0.97, 1.00, 0.52), "offset_x": 180, "offset_y": 920},
			{"kind": KIND_HAZE_BAND, "speed": 0.08, "scale": 1.00, "seed": 7438, "tint": Color(0.80, 0.92, 1.00, 0.38)}
		],
	},
	{
		"name": "Crystal Rift",
		"theme": 5,
		"palette": Color(0.70, 0.90, 1.00, 1.0),
		"fog": 0.24,
		"layers": [
			{"kind": KIND_CRYSTAL_FIELD, "speed": 0.30, "scale": 1.00, "seed": 7522, "tint": Color(0.73, 0.95, 1.00, 0.52), "offset_x": 980, "offset_y": 260},
			{"kind": KIND_CLOUD_BANK, "speed": 0.13, "scale": 1.00, "seed": 7535, "tint": Color(0.70, 0.90, 1.00, 0.38)}
		],
	},
	{
		"name": "Ice Hive",
		"theme": 5,
		"palette": Color(0.75, 0.88, 1.00, 1.0),
		"fog": 0.34,
		"layers": [
			{"kind": KIND_HIVE_WALL, "speed": 0.30, "scale": 1.00, "seed": 7619, "tint": Color(0.79, 0.92, 1.00, 0.52), "offset_x": 220, "offset_y": 880},
			{"kind": KIND_SPIRE_RANGE, "speed": 0.58, "scale": 1.00, "seed": 7632, "tint": Color(0.75, 0.88, 1.00, 0.45), "offset_x": 900, "offset_y": 300},
			{"kind": KIND_HAZE_BAND, "speed": 0.05, "scale": 1.00, "seed": 7645, "tint": Color(0.75, 0.88, 1.00, 0.30)}
		],
	},
	{
		"name": "Cloud Frost",
		"theme": 5,
		"palette": Color(0.85, 0.93, 1.00, 1.0),
		"fog": 0.42,
		"layers": [
			{"kind": KIND_CLOUD_BANK, "speed": 0.10, "scale": 1.00, "seed": 7716, "tint": Color(0.89, 0.98, 1.00, 0.52), "offset_x": 960, "offset_y": 300},
			{"kind": KIND_HIVE_WALL, "speed": 0.24, "scale": 1.00, "seed": 7729, "tint": Color(0.85, 0.93, 1.00, 0.45), "offset_x": 200, "offset_y": 900}
		],
	},
	{
		"name": "Moonlit Rift",
		"theme": 5,
		"palette": Color(0.88, 0.94, 1.00, 1.0),
		"fog": 0.18,
		"layers": [
			{"kind": KIND_MOON_FAR, "speed": 0.50, "scale": 1.00, "seed": 7813, "tint": Color(0.92, 0.99, 1.00, 0.52), "offset_x": 240, "offset_y": 860},
			{"kind": KIND_HAZE_BAND, "speed": 0.07, "scale": 1.00, "seed": 7826, "tint": Color(0.88, 0.94, 1.00, 0.38)}
		],
	},
	{
		"name": "Solar Foundry",
		"theme": 6,
		"palette": Color(1.00, 0.55, 0.25, 1.0),
		"fog": 0.30,
		"layers": [
			{"kind": KIND_SOLAR_CORONA, "speed": 0.10, "scale": 1.00, "seed": 7910, "tint": Color(1.00, 0.58, 0.26, 0.52), "offset_x": 180, "offset_y": 920},
			{"kind": KIND_HAZE_BAND, "speed": 0.07, "scale": 1.00, "seed": 7923, "tint": Color(1.00, 0.55, 0.25, 0.38)}
		],
	},
	{
		"name": "Ember Spires",
		"theme": 6,
		"palette": Color(1.00, 0.60, 0.30, 1.0),
		"fog": 0.36,
		"layers": [
			{"kind": KIND_SPIRE_RANGE, "speed": 0.29, "scale": 1.00, "seed": 8007, "tint": Color(1.00, 0.63, 0.32, 0.52), "offset_x": 980, "offset_y": 260},
			{"kind": KIND_SOLAR_CORONA, "speed": 0.12, "scale": 1.00, "seed": 8020, "tint": Color(1.00, 0.60, 0.30, 0.45)}
		],
	},
	{
		"name": "Wreck Forge",
		"theme": 6,
		"palette": Color(0.95, 0.50, 0.30, 1.0),
		"fog": 0.40,
		"layers": [
			{"kind": KIND_WRECK_FIELD, "speed": 0.32, "scale": 1.00, "seed": 8104, "tint": Color(1.00, 0.53, 0.32, 0.52), "offset_x": 220, "offset_y": 880},
			{"kind": KIND_CRYSTAL_FIELD, "speed": 0.59, "scale": 1.00, "seed": 8117, "tint": Color(0.95, 0.50, 0.30, 0.45), "offset_x": 900, "offset_y": 300},
			{"kind": KIND_HAZE_BAND, "speed": 0.05, "scale": 1.00, "seed": 8130, "tint": Color(0.95, 0.50, 0.30, 0.30)}
		],
	},
	{
		"name": "Corona Furnace",
		"theme": 6,
		"palette": Color(1.00, 0.65, 0.35, 1.0),
		"fog": 0.28,
		"layers": [
			{"kind": KIND_MEGASTRUCTURE, "speed": 0.09, "scale": 1.00, "seed": 8201, "tint": Color(1.00, 0.68, 0.37, 0.52), "offset_x": 960, "offset_y": 300},
			{"kind": KIND_SOLAR_CORONA, "speed": 0.26, "scale": 1.00, "seed": 8214, "tint": Color(1.00, 0.65, 0.35, 0.45), "offset_x": 200, "offset_y": 900}
		],
	},
	{
		"name": "Crystal Forge",
		"theme": 6,
		"palette": Color(1.00, 0.70, 0.40, 1.0),
		"fog": 0.32,
		"layers": [
			{"kind": KIND_CRYSTAL_FIELD, "speed": 0.49, "scale": 1.00, "seed": 8298, "tint": Color(1.00, 0.73, 0.42, 0.52), "offset_x": 240, "offset_y": 860},
			{"kind": KIND_HAZE_BAND, "speed": 0.09, "scale": 1.00, "seed": 8311, "tint": Color(1.00, 0.70, 0.40, 0.38)}
		],
	},
	{
		"name": "Bubble Towers",
		"theme": 7,
		"palette": Color(0.55, 0.95, 0.90, 1.0),
		"fog": 0.30,
		"layers": [
			{"kind": KIND_CITY_TOWERS, "speed": 0.12, "scale": 1.00, "seed": 8395, "tint": Color(0.58, 1.00, 0.95, 0.52), "offset_x": 180, "offset_y": 920},
			{"kind": KIND_CLOUD_BANK, "speed": 0.08, "scale": 1.00, "seed": 8408, "tint": Color(0.55, 0.95, 0.90, 0.38)}
		],
	},
	{
		"name": "City of Bubbles",
		"theme": 7,
		"palette": Color(0.50, 0.90, 0.95, 1.0),
		"fog": 0.26,
		"layers": [
			{"kind": KIND_MOON_FAR, "speed": 0.28, "scale": 1.00, "seed": 8492, "tint": Color(0.53, 0.95, 1.00, 0.52), "offset_x": 980, "offset_y": 260},
			{"kind": KIND_HAZE_BAND, "speed": 0.11, "scale": 1.00, "seed": 8505, "tint": Color(0.50, 0.90, 0.95, 0.38)}
		],
	},
	{
		"name": "Cloud Abyss",
		"theme": 7,
		"palette": Color(0.45, 0.90, 0.90, 1.0),
		"fog": 0.44,
		"layers": [
			{"kind": KIND_CLOUD_BANK, "speed": 0.31, "scale": 1.00, "seed": 8589, "tint": Color(0.47, 0.95, 0.95, 0.52), "offset_x": 220, "offset_y": 880},
			{"kind": KIND_CRYSTAL_FIELD, "speed": 0.58, "scale": 1.00, "seed": 8602, "tint": Color(0.45, 0.90, 0.90, 0.45), "offset_x": 900, "offset_y": 300},
			{"kind": KIND_HAZE_BAND, "speed": 0.05, "scale": 1.00, "seed": 8615, "tint": Color(0.45, 0.90, 0.90, 0.30)}
		],
	},
	{
		"name": "Crystal Deep",
		"theme": 7,
		"palette": Color(0.55, 0.95, 0.85, 1.0),
		"fog": 0.34,
		"layers": [
			{"kind": KIND_CRYSTAL_FIELD, "speed": 0.11, "scale": 1.00, "seed": 8686, "tint": Color(0.58, 1.00, 0.89, 0.52), "offset_x": 960, "offset_y": 300},
			{"kind": KIND_CITY_TOWERS, "speed": 0.24, "scale": 1.00, "seed": 8699, "tint": Color(0.55, 0.95, 0.85, 0.45), "offset_x": 200, "offset_y": 900}
		],
	},
	{
		"name": "Hive Deep",
		"theme": 7,
		"palette": Color(0.50, 0.85, 0.90, 1.0),
		"fog": 0.38,
		"layers": [
			{"kind": KIND_HIVE_WALL, "speed": 0.48, "scale": 1.00, "seed": 8783, "tint": Color(0.53, 0.89, 0.95, 0.52), "offset_x": 240, "offset_y": 860},
			{"kind": KIND_CLOUD_BANK, "speed": 0.08, "scale": 1.00, "seed": 8796, "tint": Color(0.50, 0.85, 0.90, 0.38)}
		],
	},
	{
		"name": "Neon Towers",
		"theme": 8,
		"palette": Color(1.00, 0.55, 1.00, 1.0),
		"fog": 0.24,
		"layers": [
			{"kind": KIND_CITY_TOWERS, "speed": 0.11, "scale": 1.00, "seed": 8880, "tint": Color(1.00, 0.58, 1.00, 0.52), "offset_x": 180, "offset_y": 920},
			{"kind": KIND_HAZE_BAND, "speed": 0.07, "scale": 1.00, "seed": 8893, "tint": Color(1.00, 0.55, 1.00, 0.38)}
		],
	},
	{
		"name": "City of Lights",
		"theme": 8,
		"palette": Color(0.95, 0.60, 1.00, 1.0),
		"fog": 0.30,
		"layers": [
			{"kind": KIND_MOON_FAR, "speed": 0.30, "scale": 1.00, "seed": 8977, "tint": Color(1.00, 0.63, 1.00, 0.52), "offset_x": 980, "offset_y": 260},
			{"kind": KIND_CLOUD_BANK, "speed": 0.12, "scale": 1.00, "seed": 8990, "tint": Color(0.95, 0.60, 1.00, 0.38)}
		],
	},
	{
		"name": "Hive Neon",
		"theme": 8,
		"palette": Color(1.00, 0.50, 0.90, 1.0),
		"fog": 0.32,
		"layers": [
			{"kind": KIND_HIVE_WALL, "speed": 0.30, "scale": 1.00, "seed": 9074, "tint": Color(1.00, 0.53, 0.95, 0.52), "offset_x": 220, "offset_y": 880},
			{"kind": KIND_CITY_TOWERS, "speed": 0.60, "scale": 1.00, "seed": 9087, "tint": Color(1.00, 0.50, 0.90, 0.45), "offset_x": 900, "offset_y": 300},
			{"kind": KIND_HAZE_BAND, "speed": 0.05, "scale": 1.00, "seed": 9100, "tint": Color(1.00, 0.50, 0.90, 0.30)}
		],
	},
	{
		"name": "Cloud Neon",
		"theme": 8,
		"palette": Color(0.90, 0.60, 1.00, 1.0),
		"fog": 0.40,
		"layers": [
			{"kind": KIND_CLOUD_BANK, "speed": 0.10, "scale": 1.00, "seed": 9171, "tint": Color(0.95, 0.63, 1.00, 0.52), "offset_x": 960, "offset_y": 300},
			{"kind": KIND_HIVE_WALL, "speed": 0.26, "scale": 1.00, "seed": 9184, "tint": Color(0.90, 0.60, 1.00, 0.45), "offset_x": 200, "offset_y": 900}
		],
	},
	{
		"name": "Ringed City",
		"theme": 8,
		"palette": Color(0.85, 0.65, 1.00, 1.0),
		"fog": 0.26,
		"layers": [
			{"kind": KIND_ORBITAL_RING, "speed": 0.50, "scale": 1.00, "seed": 9268, "tint": Color(0.89, 0.68, 1.00, 0.52), "offset_x": 240, "offset_y": 860},
			{"kind": KIND_CITY_TOWERS, "speed": 0.09, "scale": 1.00, "seed": 9281, "tint": Color(0.85, 0.65, 1.00, 0.45)}
		],
	},
	{
		"name": "Solar Corona",
		"theme": 9,
		"palette": Color(1.00, 0.85, 0.45, 1.0),
		"fog": 0.22,
		"layers": [
			{"kind": KIND_SOLAR_CORONA, "speed": 0.10, "scale": 1.00, "seed": 9365, "tint": Color(1.00, 0.89, 0.47, 0.52), "offset_x": 180, "offset_y": 920},
			{"kind": KIND_HAZE_BAND, "speed": 0.06, "scale": 1.00, "seed": 9378, "tint": Color(1.00, 0.85, 0.45, 0.38)}
		],
	},
	{
		"name": "Hive Crown",
		"theme": 9,
		"palette": Color(1.00, 0.80, 0.40, 1.0),
		"fog": 0.30,
		"layers": [
			{"kind": KIND_HIVE_WALL, "speed": 0.29, "scale": 1.00, "seed": 9462, "tint": Color(1.00, 0.84, 0.42, 0.52), "offset_x": 980, "offset_y": 260},
			{"kind": KIND_SOLAR_CORONA, "speed": 0.11, "scale": 1.00, "seed": 9475, "tint": Color(1.00, 0.80, 0.40, 0.45)}
		],
	},
	{
		"name": "Crystal Hive",
		"theme": 9,
		"palette": Color(1.00, 0.85, 0.50, 1.0),
		"fog": 0.28,
		"layers": [
			{"kind": KIND_CRYSTAL_FIELD, "speed": 0.32, "scale": 1.00, "seed": 9559, "tint": Color(1.00, 0.89, 0.53, 0.52), "offset_x": 220, "offset_y": 880},
			{"kind": KIND_HIVE_WALL, "speed": 0.58, "scale": 1.00, "seed": 9572, "tint": Color(1.00, 0.85, 0.50, 0.45), "offset_x": 900, "offset_y": 300},
			{"kind": KIND_HAZE_BAND, "speed": 0.05, "scale": 1.00, "seed": 9585, "tint": Color(1.00, 0.85, 0.50, 0.30)}
		],
	},
	{
		"name": "Moon Hive",
		"theme": 9,
		"palette": Color(1.00, 0.90, 0.60, 1.0),
		"fog": 0.20,
		"layers": [
			{"kind": KIND_MOON_FAR, "speed": 0.09, "scale": 1.00, "seed": 9656, "tint": Color(1.00, 0.95, 0.63, 0.52), "offset_x": 960, "offset_y": 300},
			{"kind": KIND_HIVE_WALL, "speed": 0.25, "scale": 1.00, "seed": 9669, "tint": Color(1.00, 0.90, 0.60, 0.45), "offset_x": 200, "offset_y": 900}
		],
	},
	{
		"name": "Golden Hive Gate",
		"theme": 9,
		"palette": Color(1.00, 0.88, 0.55, 1.0),
		"fog": 0.34,
		"layers": [
			{"kind": KIND_MEGASTRUCTURE, "speed": 0.49, "scale": 1.00, "seed": 9753, "tint": Color(1.00, 0.92, 0.58, 0.52), "offset_x": 240, "offset_y": 860},
			{"kind": KIND_CRYSTAL_FIELD, "speed": 0.08, "scale": 1.00, "seed": 9766, "tint": Color(1.00, 0.88, 0.55, 0.45)}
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

static func scene_count() -> int:
	return SCENES.size()

static func scene_name(index: int) -> String:
	if index < 0 or index >= SCENES.size():
		return ""
	return String(SCENES[index]["name"])

static func scene_theme(index: int) -> int:
	if index < 0 or index >= SCENES.size():
		return 0
	return int(SCENES[index]["theme"])

static func scene_layers(index: int) -> Array:
	if index < 0 or index >= SCENES.size():
		return []
	return SCENES[index]["layers"]

static func scene_palette(index: int) -> Color:
	if index < 0 or index >= SCENES.size():
		return Color(0.5, 0.6, 0.9, 1.0)
	return SCENES[index]["palette"]

static func scene_fog(index: int) -> float:
	if index < 0 or index >= SCENES.size():
		return 0.3
	return float(SCENES[index]["fog"])

## Level -> scene: scene = (chapter-1)*5 + sub, sub = ((level-1) % 50) / 10.
## Levels are 1-based; out-of-range levels clamp to the nearest scene.
static func scene_of(level: int) -> int:
	var lv := clampi(level, 1, 500)
	var chapter := (lv - 1) / 50 + 1
	var sub := ((lv - 1) % 50) / 10
	return (chapter - 1) * 5 + sub

## Unique fingerprint: theme + every overlay kind/seed/speed/offset.
static func scene_fingerprint(index: int) -> String:
	if index < 0 or index >= SCENES.size():
		return ""
	var parts: Array[String] = ["theme=%d" % int(SCENES[index]["theme"])]
	for spec in SCENES[index]["layers"]:
		parts.append("%s:%d:%.2f:%d:%d" % [String(spec["kind"]), int(spec["seed"]),
			float(spec["speed"]), int(spec.get("offset_x", 0)), int(spec.get("offset_y", 0))])
	return ";".join(parts)

static func kind_catalog() -> Array[String]:
	return [KIND_NEBULA, KIND_STAR_POINTS, KIND_STAR_STREAKS,
		KIND_DUST_GRID, KIND_PLANET, KIND_DEBRIS,
		KIND_ICE_CRACKS, KIND_LAVA_FLOW, KIND_BUBBLE_COLUMNS,
		KIND_CITY_GRID, KIND_SOLAR_FLARE,
		KIND_ORBITAL_RING, KIND_MEGASTRUCTURE, KIND_WRECK_FIELD,
		KIND_SPIRE_RANGE, KIND_CRYSTAL_FIELD, KIND_CLOUD_BANK,
		KIND_HIVE_WALL, KIND_SOLAR_CORONA, KIND_CITY_TOWERS,
		KIND_MOON_FAR, KIND_HAZE_BAND]
