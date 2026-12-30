class_name Outfits
extends RefCounted
## MX1 outfit shop catalogue: military suits bought with Shadat (coins,
## ProfileData) and worn in game. Each suit's colour lives at the end of
## PlayerVisual.PALETTE (indices 12+), so the pick travels through the
## existing handshake/roster colour index with no protocol change; older
## builds just see "auto". Selecting a suit sets profile "color" to its
## palette index, which is what tints the character rig everywhere.

## id, name key, price in Shadat, palette index, card colours [main, accent].
## Every suit carries "rarity" (common/rare/epic/legendary, shown in the
## shop with its rarity colour). A suit may carry "gems": a gem price
## instead of Shadat (legendary suits are
## bought with gems earned from victory crates, and are not in crates).
const CATALOG := [
	{"id": "desert", "name": "OUTFIT_DESERT", "price": 0, "palette": 12, "rarity": "common",
		"main": Color(0.76, 0.66, 0.45), "accent": Color(0.45, 0.38, 0.24)},
	{"id": "olive", "name": "OUTFIT_OLIVE", "price": 150, "palette": 13, "rarity": "common",
		"main": Color(0.38, 0.44, 0.26), "accent": Color(0.2, 0.24, 0.14)},
	{"id": "night", "name": "OUTFIT_NIGHT", "price": 300, "palette": 14, "rarity": "common",
		"main": Color(0.13, 0.15, 0.2), "accent": Color(0.35, 0.9, 1.0)},
	{"id": "urban", "name": "OUTFIT_URBAN", "price": 450, "palette": 15, "rarity": "common",
		"main": Color(0.45, 0.48, 0.52), "accent": Color(0.22, 0.24, 0.28)},
	{"id": "gold", "name": "OUTFIT_GOLD", "price": 900, "palette": 16, "rarity": "rare",
		"main": Color(0.85, 0.66, 0.25), "accent": Color(0.45, 0.32, 0.1)},
	{"id": "crimson", "name": "OUTFIT_CRIMSON", "price": 1200, "palette": 17, "rarity": "rare",
		"main": Color(0.55, 0.14, 0.16), "accent": Color(0.2, 0.05, 0.06)},
	{"id": "royal_violet", "name": "OUTFIT_ROYAL_VIOLET", "price": 1500, "palette": 18, "rarity": "rare",
		"main": Color(0.5, 0.22, 1.0), "accent": Color(0.85, 0.66, 0.25)},
	{"id": "scarlet", "name": "OUTFIT_SCARLET", "price": 1600, "palette": 20, "rarity": "rare",
		"main": Color(0.9, 0.12, 0.18), "accent": Color(0.08, 0.05, 0.12)},
	{"id": "royal_gold", "name": "OUTFIT_ROYAL_GOLD", "price": 1800, "palette": 19, "rarity": "epic",
		"main": Color(1.0, 0.78, 0.15), "accent": Color(0.35, 0.15, 0.6)},
	{"id": "shadow_assassin", "name": "OUTFIT_SHADOW_ASSASSIN", "price": 2500, "palette": 21,
		"rarity": "rare",
		"main": Color(0.07, 0.05, 0.12), "accent": Color(0.62, 0.2, 1.0)},
	{"id": "fire_warrior", "name": "OUTFIT_FIRE_WARRIOR", "price": 4000, "palette": 22,
		"rarity": "epic",
		"main": Color(0.95, 0.32, 0.05), "accent": Color(1.0, 0.75, 0.15)},
	{"id": "future_runner", "name": "OUTFIT_FUTURE_RUNNER", "price": 4500, "palette": 23,
		"rarity": "epic",
		"main": Color(0.05, 0.85, 0.9), "accent": Color(0.9, 0.2, 0.95)},
	{"id": "golden_knight", "name": "OUTFIT_GOLDEN_KNIGHT", "price": 0, "gems": 120, "palette": 24,
		"rarity": "legendary",
		"main": Color(0.98, 0.72, 0.12), "accent": Color(1.0, 0.95, 0.8)},
	{"id": "crow_shadow", "name": "OUTFIT_CROW_SHADOW", "price": 2800, "palette": 25,
		"rarity": "rare",
		"main": Color(0.04, 0.04, 0.07), "accent": Color(0.75, 0.8, 0.9)},
	{"id": "violet_silver", "name": "OUTFIT_VIOLET_SILVER", "price": 4800, "palette": 26,
		"rarity": "epic",
		"main": Color(0.42, 0.18, 0.85), "accent": Color(0.9, 0.92, 0.97)},
	{"id": "mx1_falcon", "name": "OUTFIT_MX1_FALCON", "price": 0, "gems": 150, "palette": 27,
		"rarity": "legendary",
		"main": Color(0.08, 0.07, 0.12), "accent": Color(0.95, 0.72, 0.15)},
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
	# Trial (Wardrobe.TRIAL_UNLOCK_ALL): wearing is free and registers the
	# suit as owned; prices stay in the catalogue for re-locking later.
	var price := 0 if Wardrobe.TRIAL_UNLOCK_ALL else int(outfit.get("price", 0))
	var gems := 0 if Wardrobe.TRIAL_UNLOCK_ALL else int(outfit.get("gems", 0))
	if outfit.is_empty() or not Profile.buy_and_select_outfit(id, price, gems):
		return false
	Settings.set_value("profile", "color", int(outfit.palette))
	Settings.save_settings()
	return true


## Translation key for a suit's rarity label. Every suit in CATALOG has a
## rarity; anything unknown reads as common rather than showing nothing.
static func rarity_key(outfit: Dictionary) -> String:
	match str(outfit.get("rarity", "common")):
		"rare":
			return "RARITY_RARE"
		"epic":
			return "RARITY_EPIC"
		"legendary":
			return "RARITY_LEGENDARY"
	return "RARITY_COMMON"


## Label colour per rarity, shared by the shop cards (and weapon skins use
## the same scale): lavender-grey common, ion blue rare, royal violet
## epic, MX1 gold legendary.
static func rarity_color(outfit: Dictionary) -> Color:
	match str(outfit.get("rarity", "common")):
		"rare":
			return Color(0.35, 0.75, 1.0)
		"epic":
			return Color(0.72, 0.45, 1.0)
		"legendary":
			return Color(1.0, 0.78, 0.2)
	return Color(0.78, 0.74, 0.88)


## Suit ids a victory crate may pay: the Shadat suits, except the free one
## and the gem-priced legendary suits, which stay a gems purchase.
static func crate_pool_ids() -> Array:
	var ids: Array = []
	for o: Dictionary in CATALOG:
		if int(o.get("gems", 0)) <= 0 and int(o.price) > 0:
			ids.append(o.id)
	return ids


## One line naming a victory-crate reward (ProfileData.open_victory_crate),
## for the celebratory reveal in the inventory and on the results screen.
static func crate_reward_text(reward: Dictionary) -> String:
	match str(reward.get("kind", "")):
		"coins":
			return TranslationServer.translate("CRATE_REWARD_COINS") % int(reward.amount)
		"gems":
			return TranslationServer.translate("CRATE_REWARD_GEMS") % int(reward.amount)
		"outfit":
			var outfit := by_id(str(reward.id))
			var suit := TranslationServer.translate(str(outfit.get("name", reward.id)))
			return TranslationServer.translate("CRATE_REWARD_OUTFIT") % suit
		"upgrade":
			var weapon := TranslationServer.translate("WEAPON_" + str(reward.id).to_upper())
			return TranslationServer.translate("CRATE_REWARD_UPGRADE") % [weapon, int(reward.level)]
	return ""
