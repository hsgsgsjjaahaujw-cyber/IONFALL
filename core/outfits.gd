class_name Outfits
extends RefCounted
## MX1 outfit shop catalogue: military suits bought with Shadat (coins,
## ProfileData) and worn in game. Each suit's colour lives at the end of
## PlayerVisual.PALETTE (indices 12+), so the pick travels through the
## existing handshake/roster colour index with no protocol change; older
## builds just see "auto". Selecting a suit sets profile "color" to its
## palette index, which is what tints the character rig everywhere.

## id, name key, price in Shadat, palette index, card colours [main, accent].
const CATALOG := [
	{"id": "desert", "name": "OUTFIT_DESERT", "price": 0, "palette": 12,
		"main": Color(0.76, 0.66, 0.45), "accent": Color(0.45, 0.38, 0.24)},
	{"id": "olive", "name": "OUTFIT_OLIVE", "price": 150, "palette": 13,
		"main": Color(0.38, 0.44, 0.26), "accent": Color(0.2, 0.24, 0.14)},
	{"id": "night", "name": "OUTFIT_NIGHT", "price": 300, "palette": 14,
		"main": Color(0.13, 0.15, 0.2), "accent": Color(0.35, 0.9, 1.0)},
	{"id": "urban", "name": "OUTFIT_URBAN", "price": 450, "palette": 15,
		"main": Color(0.45, 0.48, 0.52), "accent": Color(0.22, 0.24, 0.28)},
	{"id": "gold", "name": "OUTFIT_GOLD", "price": 900, "palette": 16,
		"main": Color(0.85, 0.66, 0.25), "accent": Color(0.45, 0.32, 0.1)},
	{"id": "crimson", "name": "OUTFIT_CRIMSON", "price": 1200, "palette": 17,
		"main": Color(0.55, 0.14, 0.16), "accent": Color(0.2, 0.05, 0.06)},
]


static func by_id(id: String) -> Dictionary:
	for o: Dictionary in CATALOG:
		if o.id == id:
			return o
	return {}


## The suit the local player is wearing, {} for none.
static func selected() -> Dictionary:
	return by_id(Profile.data.selected_outfit())


## Buys (if needed) and wears a suit: saves the profile and points the
## colour pick at the suit. Returns whether it took.
static func wear(id: String) -> bool:
	var outfit := by_id(id)
	if outfit.is_empty() or not Profile.buy_and_select_outfit(id, int(outfit.price)):
		return false
	Settings.set_value("profile", "color", int(outfit.palette))
	Settings.save_settings()
	return true
