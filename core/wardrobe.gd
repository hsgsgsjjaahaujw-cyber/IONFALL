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
##
## Phase 7 additions: hairstyles in the head slot, a rarity per piece
## (from its price), and optional per-piece colours in the look:
## "piece_colors": {slot: {"main": colour id, "accent": colour id}}
## overrides the global main/accent for that slot only, and
## "color_locks": [slot, ...] lists slots excluded from the uniform
## colour action (their colours are frozen when locked). Both keys are
## omitted from a look when empty, so older saves and bot looks (which
## never carry them) compare equal after normalize().

## Trial switch (phase 5, at the owner's request): while true, EVERYTHING
## is open for trying — all outfits, wardrobe pieces, characters, colours
## and weapon upgrades cost nothing. Prices stay displayed and the buying
## code paths stay intact, so re-locking later is flipping this one flag
## back to false. Checked in Outfits.wear, ProfileData.upgrade_weapon and
## Unlocks.level.
const TRIAL_UNLOCK_ALL := true

## Human bodies the suits dress (presentation/HumanCharacter): the
## masked warrior and the bare-headed athlete, generated characters
## shipped as base64 GLB. The look's optional "body" key picks one;
## absent means DEFAULT_BODY, so older saves, presets and bot looks
## compare equal after normalize() (same trick as piece_colors).
const BODIES := [
	{"id": "masked", "name": "WARDROBE_BODY_MASKED"},
	{"id": "hair", "name": "WARDROBE_BODY_HAIR"},
]
const DEFAULT_BODY := "masked"

const SLOTS := ["head", "top", "pants", "shoes", "gloves", "backpack"]
const SLOT_KEYS := {
	"head": "WARDROBE_HEAD", "top": "WARDROBE_TOP", "pants": "WARDROBE_PANTS",
	"shoes": "WARDROBE_SHOES", "gloves": "WARDROBE_GLOVES",
	"backpack": "WARDROBE_BACKPACK",
}

## Piece rarity, derived from price (see rarity_for_price) and stored on
## every catalogue entry so the UI can show it without recomputing.
const RARITIES := ["common", "rare", "epic", "legendary"]
const RARITY_KEYS := {
	"common": "RARITY_COMMON", "rare": "RARITY_RARE",
	"epic": "RARITY_EPIC", "legendary": "RARITY_LEGENDARY",
}

## Custom outfits the player can save (enforced by the profile layer;
## mirrored here for the wardrobe UI counter).
const MAX_CUSTOM_OUTFITS := 12

## Pieces per slot: id, name key, the simple shape WardrobeVisual builds
## for it ("none" = bare), price and rarity (rarity_for_price of the
## price). Prices are what the piece will cost in Shadat once the trial
## ends; during the trial everything is free.
const PIECES := {
	"head": [
		{"id": "none", "name": "WARDROBE_NONE", "shape": "none", "price": 0, "rarity": "common"},
		{"id": "helmet", "name": "WARDROBE_HELMET", "shape": "helmet", "price": 300, "rarity": "rare"},
		{"id": "mask", "name": "WARDROBE_MASK", "shape": "mask", "price": 250, "rarity": "common"},
		{"id": "hood", "name": "WARDROBE_HOOD", "shape": "hood", "price": 200, "rarity": "common"},
		{"id": "cap", "name": "WARDROBE_CAP", "shape": "cap", "price": 120, "rarity": "common"},
		{"id": "crown", "name": "WARDROBE_CROWN", "shape": "crown", "price": 1500, "rarity": "legendary"},
		{"id": "horns", "name": "WARDROBE_HORNS", "shape": "horns", "price": 900, "rarity": "epic"},
		{"id": "falcon_helmet", "name": "WARDROBE_FALCON_HELMET",
			"shape": "falcon_helmet", "price": 1200, "rarity": "legendary"},
		{"id": "crow_mask", "name": "WARDROBE_CROW_MASK", "shape": "crow_mask",
			"price": 800, "rarity": "epic"},
		{"id": "scarf", "name": "WARDROBE_SCARF", "shape": "scarf", "price": 350, "rarity": "rare"},
		{"id": "headphones", "name": "WARDROBE_HEADPHONES", "shape": "headphones",
			"price": 450, "rarity": "rare"},
		{"id": "hair_short", "name": "WARDROBE_HAIR_SHORT", "shape": "hair_short",
			"price": 150, "rarity": "common"},
		{"id": "mohawk", "name": "WARDROBE_MOHAWK", "shape": "mohawk",
			"price": 500, "rarity": "rare"},
		{"id": "hair_white", "name": "WARDROBE_HAIR_WHITE", "shape": "hair_white",
			"price": 650, "rarity": "rare"},
		{"id": "hair_long", "name": "WARDROBE_HAIR_LONG", "shape": "hair_long",
			"price": 850, "rarity": "epic"},
	],
	"top": [
		{"id": "jacket", "name": "WARDROBE_JACKET", "shape": "jacket", "price": 0, "rarity": "common"},
		{"id": "armor", "name": "WARDROBE_ARMOR", "shape": "armor", "price": 600, "rarity": "rare"},
		{"id": "hoodie", "name": "WARDROBE_HOODIE", "shape": "hoodie", "price": 250, "rarity": "common"},
		{"id": "coat", "name": "WARDROBE_COAT", "shape": "coat", "price": 500, "rarity": "rare"},
		{"id": "shirt", "name": "WARDROBE_SHIRT", "shape": "shirt", "price": 100, "rarity": "common"},
		{"id": "cape", "name": "WARDROBE_CAPE", "shape": "cape", "price": 1200, "rarity": "legendary"},
		{"id": "falcon_armor", "name": "WARDROBE_FALCON_ARMOR",
			"shape": "falcon_armor", "price": 1400, "rarity": "legendary"},
		{"id": "feather_cape", "name": "WARDROBE_FEATHER_CAPE",
			"shape": "feather_cape", "price": 1600, "rarity": "legendary"},
	],
	"pants": [
		{"id": "tactical", "name": "WARDROBE_PANTS_TACTICAL", "shape": "tactical",
			"price": 0, "rarity": "common"},
		{"id": "camo", "name": "WARDROBE_PANTS_CAMO", "shape": "camo", "price": 300, "rarity": "rare"},
		{"id": "shorts", "name": "WARDROBE_SHORTS", "shape": "shorts", "price": 150, "rarity": "common"},
		{"id": "armored", "name": "WARDROBE_PANTS_ARMORED", "shape": "armored",
			"price": 550, "rarity": "rare"},
	],
	"shoes": [
		{"id": "boots", "name": "WARDROBE_BOOTS", "shape": "boots", "price": 0, "rarity": "common"},
		{"id": "sneakers", "name": "WARDROBE_SNEAKERS", "shape": "sneakers",
			"price": 200, "rarity": "common"},
		{"id": "high", "name": "WARDROBE_SHOES_HIGH", "shape": "high", "price": 350, "rarity": "rare"},
		{"id": "neon", "name": "WARDROBE_SHOES_NEON", "shape": "neon", "price": 700, "rarity": "epic"},
	],
	"gloves": [
		{"id": "none", "name": "WARDROBE_NONE", "shape": "none", "price": 0, "rarity": "common"},
		{"id": "combat", "name": "WARDROBE_GLOVES_COMBAT", "shape": "combat",
			"price": 150, "rarity": "common"},
		{"id": "armored", "name": "WARDROBE_GLOVES_ARMORED", "shape": "armored",
			"price": 400, "rarity": "rare"},
		{"id": "neon", "name": "WARDROBE_GLOVES_NEON", "shape": "neon", "price": 650, "rarity": "rare"},
	],
	"backpack": [
		{"id": "none", "name": "WARDROBE_NONE", "shape": "none", "price": 0, "rarity": "common"},
		{"id": "pack", "name": "WARDROBE_PACK", "shape": "pack", "price": 250, "rarity": "common"},
		{"id": "jetpack", "name": "WARDROBE_JETPACK", "shape": "jetpack",
			"price": 1000, "rarity": "epic"},
		{"id": "wings", "name": "WARDROBE_WINGS", "shape": "wings", "price": 1800, "rarity": "legendary"},
		{"id": "tank", "name": "WARDROBE_TANK", "shape": "tank", "price": 600, "rarity": "rare"},
		{"id": "falcon_wings", "name": "WARDROBE_FALCON_WINGS",
			"shape": "falcon_wings", "price": 2200, "rarity": "legendary"},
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
	{"id": "none", "name": "WARDROBE_NEON_NONE", "price": 0, "rarity": "common"},
	{"id": "trim", "name": "WARDROBE_NEON_TRIM", "price": 400, "rarity": "rare"},
	{"id": "glow", "name": "WARDROBE_NEON_GLOW", "price": 800, "rarity": "epic"},
	{"id": "halo", "name": "WARDROBE_NEON_HALO", "price": 1200, "rarity": "legendary"},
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
## default for that key. Unknown keys are dropped. The optional
## piece_colors / color_locks extensions keep only their valid parts
## (known slots, known colour ids, no duplicate locks) and are omitted
## entirely when nothing valid remains.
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
		if _is_color_id(id):
			out[key] = id
	var neon_id := str(look.get("neon", ""))
	for n: Dictionary in NEON:
		if n.id == neon_id:
			out.neon = neon_id
	var body_id := str(look.get("body", ""))
	if body_id != DEFAULT_BODY and _is_body_id(body_id):
		out["body"] = body_id
	var raw_colors: Variant = look.get("piece_colors", {})
	if raw_colors is Dictionary:
		var clean_colors: Dictionary = {}
		for slot in SLOTS:
			var entry: Variant = raw_colors.get(slot, {})
			if not entry is Dictionary:
				continue
			var clean_entry: Dictionary = {}
			for key in ["main", "accent"]:
				var color_id := str(entry.get(key, ""))
				if _is_color_id(color_id):
					clean_entry[key] = color_id
			if not clean_entry.is_empty():
				clean_colors[slot] = clean_entry
		if not clean_colors.is_empty():
			out["piece_colors"] = clean_colors
	var raw_locks: Variant = look.get("color_locks", [])
	if raw_locks is Array:
		var clean_locks: Array = []
		for slot in SLOTS:  # canonical slot order also de-duplicates
			if raw_locks.has(slot):
				clean_locks.append(slot)
		if not clean_locks.is_empty():
			out["color_locks"] = clean_locks
	return out


static func _is_body_id(id: String) -> bool:
	for b: Dictionary in BODIES:
		if b.id == id:
			return true
	return false


## The human body a look wears ("masked" unless it picked "hair").
static func body_of(look: Dictionary) -> String:
	var id := str(look.get("body", ""))
	return id if _is_body_id(id) else DEFAULT_BODY


## A copy of `look` on body `body_id` (the key is omitted for the
## default body, keeping older saves and presets byte-identical).
static func with_body(look: Dictionary, body_id: String) -> Dictionary:
	var out := normalize(look)
	out.erase("body")
	if body_id != DEFAULT_BODY and _is_body_id(body_id):
		out["body"] = body_id
	return normalize(out)


static func _is_color_id(id: String) -> bool:
	return not color_of(id).is_equal_approx(Color.TRANSPARENT)


## Rarity band for a price in Shadat: <300 common, <700 rare,
## <1200 epic, otherwise legendary.
static func rarity_for_price(price: int) -> String:
	if price < 300:
		return "common"
	if price < 700:
		return "rare"
	if price < 1200:
		return "epic"
	return "legendary"


## A catalogue entry's rarity (its stored field when valid, else the
## band of its price).
static func entry_rarity(entry: Dictionary) -> String:
	var rarity := str(entry.get("rarity", ""))
	if RARITIES.has(rarity):
		return rarity
	return rarity_for_price(int(entry.get("price", 0)))


## The main/accent colour ids slot `slot` actually wears in `look`:
## its piece_colors override when set, else the look's global colours.
static func piece_color_ids(look: Dictionary, slot: String) -> Dictionary:
	var clean := normalize(look)
	var ids: Dictionary = {"main": str(clean.main), "accent": str(clean.accent)}
	var overrides: Dictionary = clean.get("piece_colors", {})
	var entry: Dictionary = overrides.get(slot, {})
	for key in ["main", "accent"]:
		if entry.has(key):
			ids[key] = str(entry[key])
	return ids


## Whether slot `slot` is excluded from the uniform colour action.
static func is_color_locked(look: Dictionary, slot: String) -> bool:
	var locks: Array = normalize(look).get("color_locks", [])
	return locks.has(slot)


## A copy of `look` with slot `slot`'s `key` ("main"/"accent") colour
## pinned to `color_id`, independent of the global colours.
static func with_piece_color(look: Dictionary, slot: String, key: String,
		color_id: String) -> Dictionary:
	var out := normalize(look)
	if not SLOTS.has(slot) or not ["main", "accent"].has(key) \
			or not _is_color_id(color_id):
		return out
	var overrides: Dictionary = out.get("piece_colors", {})
	var entry: Dictionary = overrides.get(slot, {})
	entry[key] = color_id
	overrides[slot] = entry
	out["piece_colors"] = overrides
	return normalize(out)


## A copy of `look` with slot `slot`'s colour override for `key`
## removed (both keys when `key` is ""), so it follows the globals.
static func without_piece_color(look: Dictionary, slot: String,
		key: String = "") -> Dictionary:
	var out := normalize(look)
	var overrides: Dictionary = out.get("piece_colors", {})
	if not overrides.has(slot):
		return out
	if key.is_empty():
		overrides.erase(slot)
	else:
		var entry: Dictionary = overrides[slot]
		entry.erase(key)
		if entry.is_empty():
			overrides.erase(slot)
		else:
			overrides[slot] = entry
	if overrides.is_empty():
		out.erase("piece_colors")
	else:
		out["piece_colors"] = overrides
	return normalize(out)


## A copy of `look` with slot `slot` locked/unlocked for the uniform
## colour action. Locking freezes the slot's current colours as its
## own override, so later global/uniform changes leave it untouched;
## unlocking keeps those colours until changed or cleared.
static func with_color_lock(look: Dictionary, slot: String,
		locked: bool) -> Dictionary:
	var out := normalize(look)
	if not SLOTS.has(slot):
		return out
	var locks: Array = out.get("color_locks", [])
	if locked:
		var ids := piece_color_ids(out, slot)
		out = with_piece_color(out, slot, "main", str(ids.main))
		out = with_piece_color(out, slot, "accent", str(ids.accent))
		if not locks.has(slot):
			locks.append(slot)
	else:
		locks.erase(slot)
	if locks.is_empty():
		out.erase("color_locks")
	else:
		out["color_locks"] = locks
	return normalize(out)


## The uniform colour action: every unlocked slot takes `color_id` as
## its `key` ("main"/"accent") colour in one go — implemented by
## setting the global colour and dropping that key's override on
## unlocked slots, so they keep following the global afterwards.
## Locked slots keep their colour: one without an override yet (e.g.
## from an older save) is frozen at its current colour first.
static func apply_uniform_color(look: Dictionary, key: String,
		color_id: String) -> Dictionary:
	var out := normalize(look)
	if not ["main", "accent"].has(key) or not _is_color_id(color_id):
		return out
	for slot in SLOTS:
		if is_color_locked(out, slot):
			var ids := piece_color_ids(out, slot)
			out = with_piece_color(out, slot, key, str(ids[key]))
	out[key] = color_id
	for slot in SLOTS:
		if not is_color_locked(out, slot):
			out = without_piece_color(out, slot, key)
	return normalize(out)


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
