class_name Wardrobe
extends RefCounted
## MX1 wardrobe (phase 5): clothing pieces, colours, neon effects and
## ready-made sets the player mixes freely. A "look" is a plain Dictionary
## {head, top, pants, shoes, gloves, backpack, main, accent, neon} of ids
## from the catalogues below; it is saved in the profile (schema v5) and
## drawn over the character model by WardrobeVisual (presentation), in the
## lobby and in matches. Bots get their own deterministic look per id, so
## no two bots dress alike. Catalogue only: no profile or scene access, so
## ProfileData can validate a saved look through normalize().

## Trial switch (phase 5, at the owner's request): while true, EVERYTHING
## is open for trying — all outfits, wardrobe pieces, characters, colours
## and weapon upgrades cost nothing. Prices stay displayed and the buying
## code paths stay intact, so re-locking later is flipping this one flag
## back to false. Checked in Outfits.wear, ProfileData.upgrade_weapon and
## Unlocks.level.
const TRIAL_UNLOCK_ALL := true

const SLOTS := ["head", "top", "pants", "shoes", "gloves", "backpack"]
const SLOT_KEYS := {
	"head": "WARDROBE_HEAD", "top": "WARDROBE_TOP", "pants": "WARDROBE_PANTS",
	"shoes": "WARDROBE_SHOES", "gloves": "WARDROBE_GLOVES",
	"backpack": "WARDROBE_BACKPACK",
}

## Pieces per slot: id, name key, and the simple shape WardrobeVisual
## builds for it ("none" = bare). Prices are what the piece will cost in
## Shadat once the trial ends; during the trial everything is free.
const PIECES := {
	"head": [
		{"id": "none", "name": "WARDROBE_NONE", "shape": "none", "price": 0},
		{"id": "helmet", "name": "WARDROBE_HELMET", "shape": "helmet", "price": 300},
		{"id": "mask", "name": "WARDROBE_MASK", "shape": "mask", "price": 250},
		{"id": "hood", "name": "WARDROBE_HOOD", "shape": "hood", "price": 200},
		{"id": "cap", "name": "WARDROBE_CAP", "shape": "cap", "price": 120},
		{"id": "crown", "name": "WARDROBE_CROWN", "shape": "crown", "price": 1500},
		{"id": "horns", "name": "WARDROBE_HORNS", "shape": "horns", "price": 900},
		{"id": "falcon_helmet", "name": "WARDROBE_FALCON_HELMET",
			"shape": "falcon_helmet", "price": 1200},
		{"id": "crow_mask", "name": "WARDROBE_CROW_MASK", "shape": "crow_mask",
			"price": 800},
		{"id": "scarf", "name": "WARDROBE_SCARF", "shape": "scarf", "price": 350},
		{"id": "headphones", "name": "WARDROBE_HEADPHONES", "shape": "headphones",
			"price": 450},
	],
	"top": [
		{"id": "jacket", "name": "WARDROBE_JACKET", "shape": "jacket", "price": 0},
		{"id": "armor", "name": "WARDROBE_ARMOR", "shape": "armor", "price": 600},
		{"id": "hoodie", "name": "WARDROBE_HOODIE", "shape": "hoodie", "price": 250},
		{"id": "coat", "name": "WARDROBE_COAT", "shape": "coat", "price": 500},
		{"id": "shirt", "name": "WARDROBE_SHIRT", "shape": "shirt", "price": 100},
		{"id": "cape", "name": "WARDROBE_CAPE", "shape": "cape", "price": 1200},
		{"id": "falcon_armor", "name": "WARDROBE_FALCON_ARMOR",
			"shape": "falcon_armor", "price": 1400},
		{"id": "feather_cape", "name": "WARDROBE_FEATHER_CAPE",
			"shape": "feather_cape", "price": 1600},
	],
	"pants": [
		{"id": "tactical", "name": "WARDROBE_PANTS_TACTICAL", "shape": "tactical", "price": 0},
		{"id": "camo", "name": "WARDROBE_PANTS_CAMO", "shape": "camo", "price": 300},
		{"id": "shorts", "name": "WARDROBE_SHORTS", "shape": "shorts", "price": 150},
		{"id": "armored", "name": "WARDROBE_PANTS_ARMORED", "shape": "armored", "price": 550},
	],
	"shoes": [
		{"id": "boots", "name": "WARDROBE_BOOTS", "shape": "boots", "price": 0},
		{"id": "sneakers", "name": "WARDROBE_SNEAKERS", "shape": "sneakers", "price": 200},
		{"id": "high", "name": "WARDROBE_SHOES_HIGH", "shape": "high", "price": 350},
		{"id": "neon", "name": "WARDROBE_SHOES_NEON", "shape": "neon", "price": 700},
	],
	"gloves": [
		{"id": "none", "name": "WARDROBE_NONE", "shape": "none", "price": 0},
		{"id": "combat", "name": "WARDROBE_GLOVES_COMBAT", "shape": "combat", "price": 150},
		{"id": "armored", "name": "WARDROBE_GLOVES_ARMORED", "shape": "armored", "price": 400},
		{"id": "neon", "name": "WARDROBE_GLOVES_NEON", "shape": "neon", "price": 650},
	],
	"backpack": [
		{"id": "none", "name": "WARDROBE_NONE", "shape": "none", "price": 0},
		{"id": "pack", "name": "WARDROBE_PACK", "shape": "pack", "price": 250},
		{"id": "jetpack", "name": "WARDROBE_JETPACK", "shape": "jetpack", "price": 1000},
		{"id": "wings", "name": "WARDROBE_WINGS", "shape": "wings", "price": 1800},
		{"id": "tank", "name": "WARDROBE_TANK", "shape": "tank", "price": 600},
		{"id": "falcon_wings", "name": "WARDROBE_FALCON_WINGS",
			"shape": "falcon_wings", "price": 2200},
	],
}

## Main and accent colour picks (the same list serves both).
const COLORS := [
	{"id": "violet", "name": "WARDROBE_COLOR_VIOLET", "color": Color(0.5, 0.22, 1.0)},
	{"id": "black", "name": "WARDROBE_COLOR_BLACK", "color": Color(0.08, 0.07, 0.12)},
	{"id": "gold", "name": "WARDROBE_COLOR_GOLD", "color": Color(0.95, 0.72, 0.15)},
	{"id": "red", "name": "WARDROBE_COLOR_RED", "color": Color(0.9, 0.14, 0.18)},
	{"id": "blue", "name": "WARDROBE_COLOR_BLUE", "color": Color(0.15, 0.45, 1.0)},
	{"id": "cyan", "name": "WARDROBE_COLOR_CYAN", "color": Color(0.1, 0.85, 0.9)},
	{"id": "green", "name": "WARDROBE_COLOR_GREEN", "color": Color(0.2, 0.8, 0.35)},
	{"id": "white", "name": "WARDROBE_COLOR_WHITE", "color": Color(0.93, 0.94, 0.97)},
	{"id": "pink", "name": "WARDROBE_COLOR_PINK", "color": Color(0.95, 0.35, 0.75)},
	{"id": "orange", "name": "WARDROBE_COLOR_ORANGE", "color": Color(0.95, 0.5, 0.12)},
	{"id": "olive", "name": "WARDROBE_COLOR_OLIVE", "color": Color(0.42, 0.5, 0.28)},
	{"id": "desert", "name": "WARDROBE_COLOR_DESERT", "color": Color(0.76, 0.66, 0.45)},
]

## Neon trim effects: glowing stripes/edges in the accent colour.
const NEON := [
	{"id": "none", "name": "WARDROBE_NEON_NONE", "price": 0},
	{"id": "trim", "name": "WARDROBE_NEON_TRIM", "price": 400},
	{"id": "glow", "name": "WARDROBE_NEON_GLOW", "price": 800},
	{"id": "halo", "name": "WARDROBE_NEON_HALO", "price": 1200},
]

## Ready-made sets from the owner's reference art: one tap dresses the
## whole look. `outfit` is the matching shop suit whose palette colour
## tints the body underneath ("" = keep the current suit).
const PRESETS := [
	{"id": "shadow_violet", "name": "WARDROBE_SET_SHADOW", "outfit": "shadow_assassin",
		"look": {"head": "hood", "top": "cape", "pants": "tactical", "shoes": "boots",
			"gloves": "combat", "backpack": "wings", "main": "black", "accent": "violet",
			"neon": "glow"}},
	{"id": "desert_gold", "name": "WARDROBE_SET_DESERT", "outfit": "golden_knight",
		"look": {"head": "crown", "top": "armor", "pants": "armored", "shoes": "high",
			"gloves": "armored", "backpack": "pack", "main": "gold", "accent": "white",
			"neon": "trim"}},
	{"id": "ice_blue", "name": "WARDROBE_SET_ICE", "outfit": "future_runner",
		"look": {"head": "helmet", "top": "jacket", "pants": "tactical", "shoes": "neon",
			"gloves": "neon", "backpack": "jetpack", "main": "blue", "accent": "cyan",
			"neon": "glow"}},
	{"id": "fire_red", "name": "WARDROBE_SET_FIRE", "outfit": "fire_warrior",
		"look": {"head": "horns", "top": "armor", "pants": "armored", "shoes": "boots",
			"gloves": "armored", "backpack": "tank", "main": "red", "accent": "orange",
			"neon": "glow"}},
	{"id": "future_white", "name": "WARDROBE_SET_FUTURE", "outfit": "urban",
		"look": {"head": "mask", "top": "hoodie", "pants": "tactical", "shoes": "sneakers",
			"gloves": "combat", "backpack": "pack", "main": "white", "accent": "violet",
			"neon": "trim"}},
	{"id": "space_black", "name": "WARDROBE_SET_SPACE", "outfit": "night",
		"look": {"head": "helmet", "top": "coat", "pants": "tactical", "shoes": "high",
			"gloves": "combat", "backpack": "jetpack", "main": "black", "accent": "cyan",
			"neon": "halo"}},
	{"id": "crow_shadow", "name": "WARDROBE_SET_CROW", "outfit": "crow_shadow",
		"look": {"head": "crow_mask", "top": "feather_cape", "pants": "tactical",
			"shoes": "boots", "gloves": "combat", "backpack": "none", "main": "black",
			"accent": "white", "neon": "glow"}},
	{"id": "violet_silver", "name": "WARDROBE_SET_VIOLET_SILVER",
		"outfit": "violet_silver",
		"look": {"head": "falcon_helmet", "top": "falcon_armor", "pants": "armored",
			"shoes": "high", "gloves": "armored", "backpack": "jetpack",
			"main": "violet", "accent": "white", "neon": "glow"}},
	{"id": "mx1_falcon", "name": "WARDROBE_SET_MX1_FALCON", "outfit": "mx1_falcon",
		"look": {"head": "falcon_helmet", "top": "falcon_armor", "pants": "armored",
			"shoes": "high", "gloves": "armored", "backpack": "falcon_wings",
			"main": "black", "accent": "gold", "neon": "glow"}},
	{"id": "black_ninja", "name": "WARDROBE_SET_NINJA", "outfit": "night",
		"look": {"head": "scarf", "top": "coat", "pants": "tactical", "shoes": "boots",
			"gloves": "combat", "backpack": "none", "main": "black", "accent": "red",
			"neon": "trim"}},
	{"id": "golden_knight_set", "name": "WARDROBE_SET_GOLDEN_KNIGHT",
		"outfit": "golden_knight",
		"look": {"head": "falcon_helmet", "top": "falcon_armor", "pants": "armored",
			"shoes": "high", "gloves": "armored", "backpack": "falcon_wings",
			"main": "gold", "accent": "white", "neon": "trim"}},
]


static func default_look() -> Dictionary:
	return {"head": "hood", "top": "jacket", "pants": "tactical", "shoes": "boots",
		"gloves": "combat", "backpack": "pack", "main": "violet", "accent": "gold",
		"neon": "trim"}


## A saved look made safe: every slot/colour/effect a known id, else the
## default for that key. Unknown keys are dropped.
static func normalize(look: Variant) -> Dictionary:
	var out := default_look()
	if not look is Dictionary:
		return out
	for slot in SLOTS:
		var id := str(look.get(slot, ""))
		if piece(slot, id).size() > 0:
			out[slot] = id
	for key in ["main", "accent"]:
		var id := str(look.get(key, ""))
		if not color_of(id).is_equal_approx(Color.TRANSPARENT):
			out[key] = id
	var neon_id := str(look.get("neon", ""))
	for n: Dictionary in NEON:
		if n.id == neon_id:
			out.neon = neon_id
	return out


## The catalogue entry for piece `id` in `slot`, {} when unknown.
static func piece(slot: String, id: String) -> Dictionary:
	for p: Dictionary in PIECES.get(slot, []):
		if p.id == id:
			return p
	return {}


## The Color of colour pick `id`, transparent when unknown.
static func color_of(id: String) -> Color:
	for c: Dictionary in COLORS:
		if c.id == id:
			return c.color
	return Color.TRANSPARENT


static func preset(id: String) -> Dictionary:
	for p: Dictionary in PRESETS:
		if p.id == id:
			return p
	return {}


## A bot's own look, deterministic from its id: mixed-radix picks over the
## catalogues, so consecutive bots differ in several slots at once and no
## two of the first dozens share a combination. `avoid` (the player's
## look) is never returned exactly: a clash shifts the main colour.
static func bot_look(id: int, avoid: Dictionary = {}) -> Dictionary:
	var n := posmod(id * 2654435761, 2147483647)
	var look := {}
	for slot in SLOTS:
		var options: Array = PIECES[slot]
		look[slot] = options[n % options.size()].id
		n = n / options.size() + 7
	look.main = COLORS[n % COLORS.size()].id
	n = n / COLORS.size() + 3
	look.accent = COLORS[n % COLORS.size()].id
	if look.accent == look.main:
		look.accent = COLORS[(n + 5) % COLORS.size()].id
	look.neon = NEON[posmod(id, NEON.size())].id
	if not avoid.is_empty() and normalize(avoid) == look:
		look.main = COLORS[(COLORS.find(color_entry(look.main)) + 1) % COLORS.size()].id
	return look


static func color_entry(id: String) -> Dictionary:
	for c: Dictionary in COLORS:
		if c.id == id:
			return c
	return COLORS[0]
