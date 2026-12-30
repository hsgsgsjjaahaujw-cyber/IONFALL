class_name Maps
extends RefCounted
## Map registry. A map is a gameplay scene (collision + spawn_points(); all
## the dedicated server loads) and a presentation scene (meshes, lights,
## baked lightmap; clients only), PLAN §3.1.
##
## Card facts for the battle screen: `size_m` is the documented play area
## from each map's layout file (city_layout.gd 64x48, village_layout.gd
## 72x52, station_layout.gd 48x40, spire_layout.gd 72x56,
## foundry_layout.gd 56x40), and `combat` is the translation key naming
## the fight that layout produces. Keep them in step with the layouts;
## test_map_select locks the values.

const DEFAULT := "city"
## Maps offered in the menu, in order.
const PLAYABLE := ["city", "village", "station", "spire", "foundry"]
const LIST := {
	"city": {
		"name": "MAP_CITY",
		"blurb": "MAP_CITY_BLURB",
		"combat": "MAP_CITY_COMBAT",
		"size_m": Vector2(64, 48),
		"thumb": "res://ui/art/card_city.b64",
		"gameplay": "res://maps/city/gameplay.tscn",
		"presentation": "res://maps/city/presentation.tscn",
		"exposure": 1.0,
	},
	"village": {
		"name": "MAP_VILLAGE",
		"blurb": "MAP_VILLAGE_BLURB",
		"combat": "MAP_VILLAGE_COMBAT",
		"size_m": Vector2(72, 52),
		"thumb": "res://ui/art/card_village.b64",
		"gameplay": "res://maps/village/gameplay.tscn",
		"presentation": "res://maps/village/presentation.tscn",
		"exposure": 1.0,
	},
	"station": {
		"name": "MAP_STATION",
		"blurb": "MAP_STATION_BLURB",
		"combat": "MAP_STATION_COMBAT",
		"size_m": Vector2(48, 40),
		"thumb": "res://ui/maps/station.png",
		"gameplay": "res://maps/station/gameplay.tscn",
		"presentation": "res://maps/station/presentation.tscn",
		"exposure": 0.85,  ## MapDetail: tonemap exposure
	},
	"spire": {
		"name": "MAP_SPIRE",
		"blurb": "MAP_SPIRE_BLURB",
		"combat": "MAP_SPIRE_COMBAT",
		"size_m": Vector2(72, 56),
		"thumb": "res://ui/maps/spire.png",
		"gameplay": "res://maps/spire/gameplay.tscn",
		"presentation": "res://maps/spire/presentation.tscn",
		"exposure": 1.35,  ## MapDetail: tonemap exposure
	},
	"foundry": {
		"name": "MAP_FOUNDRY",
		"blurb": "MAP_FOUNDRY_BLURB",
		"combat": "MAP_FOUNDRY_COMBAT",
		"size_m": Vector2(56, 40),
		"thumb": "res://ui/maps/foundry.png",
		"gameplay": "res://maps/foundry/gameplay.tscn",
		"presentation": "res://maps/foundry/presentation.tscn",
		"exposure": 1.3,  ## MapDetail: tonemap exposure
	},
	"test_arena": {
		"name": "MAP_TEST_ARENA",
		"gameplay": "res://maps/test_arena/gameplay.tscn",
		"presentation": "res://maps/test_arena/presentation.tscn",
	},
}


static func has(id: String) -> bool:
	return LIST.has(id)


## Short description key for the map card; "" when the map has none
## (test_arena is not offered in the menu).
static func blurb_key(id: String) -> String:
	if not LIST.has(id):
		return ""
	var value: Variant = LIST[id].get("blurb", "")
	return value if value is String else ""


## Combat-type key for the map card; "" when the map has none.
static func combat_key(id: String) -> String:
	if not LIST.has(id):
		return ""
	var value: Variant = LIST[id].get("combat", "")
	return value if value is String else ""


## Documented play area in metres (width x depth); Vector2.ZERO when
## the map has none.
static func size_m(id: String) -> Vector2:
	if not LIST.has(id):
		return Vector2.ZERO
	var value: Variant = LIST[id].get("size_m", Vector2.ZERO)
	return value if value is Vector2 else Vector2.ZERO


## Approximate play area in square metres; 0 when unknown.
static func area_m2(id: String) -> int:
	var size: Vector2 = size_m(id)
	return int(round(size.x * size.y))


static func gameplay(id: String) -> Node3D:
	return (load(LIST[id].gameplay) as PackedScene).instantiate()


static func presentation(id: String) -> Node3D:
	return (load(LIST[id].presentation) as PackedScene).instantiate()


## `--map ID` from the command line if valid, else `fallback` (if valid),
## else DEFAULT.
static func from_args(fallback: String = DEFAULT) -> String:
	var id := Platform.get_user_arg("--map", fallback)
	return id if has(id) else DEFAULT
