extends GutTest
## MX1 wardrobe (phase 5): catalogue, ready sets, bot looks, trial unlock
## and the saved look in the profile (schema v5). Phase 7: hairstyles,
## piece rarity, per-piece colours with locks and the uniform colour.


func test_catalogue_is_complete() -> void:
	for slot in Wardrobe.SLOTS:
		assert_gt(Wardrobe.PIECES[slot].size(), 2, "%s has choices" % slot)
		var ids := {}
		for piece: Dictionary in Wardrobe.PIECES[slot]:
			assert_false(ids.has(piece.id), "unique piece id %s/%s" % [slot, piece.id])
			ids[piece.id] = true
			assert_ne(tr(piece.name), piece.name, "piece name translated: %s" % piece.name)
	assert_eq(Wardrobe.PRESETS.size(), 11, "eleven ready sets (phase 6 added five)")
	for preset: Dictionary in Wardrobe.PRESETS:
		assert_eq(Wardrobe.normalize(preset.look), preset.look,
				"set %s is a valid look" % preset.id)
		assert_false(Outfits.by_id(str(preset.outfit)).is_empty(),
				"set %s names a real suit" % preset.id)


func test_normalize_repairs_bad_looks() -> void:
	assert_eq(Wardrobe.normalize(null), Wardrobe.default_look())
	assert_eq(Wardrobe.normalize({}), Wardrobe.default_look())
	var look := Wardrobe.normalize({"head": "crown", "top": "nope", "main": "red",
			"accent": "nope", "neon": "halo", "junk": 1})
	assert_eq(look.head, "crown")
	assert_eq(look.top, Wardrobe.default_look().top, "unknown piece falls back")
	assert_eq(look.main, "red")
	assert_eq(look.accent, Wardrobe.default_look().accent)
	assert_eq(look.neon, "halo")
	assert_false(look.has("junk"), "unknown keys dropped")


func test_bots_dress_differently() -> void:
	var seen := {}
	for id in range(3000, 3032):
		var look := Wardrobe.bot_look(id)
		assert_eq(Wardrobe.normalize(look), look, "bot look valid")
		var key := JSON.stringify(look)
		assert_false(seen.has(key), "bot %d look is unique" % id)
		seen[key] = true
	# A bot never wears the player's exact look.
	var mine := Wardrobe.bot_look(3000)
	assert_ne(Wardrobe.bot_look(3000, mine), mine, "bot avoids the player's look")
	assert_eq(Wardrobe.bot_look(3007), Wardrobe.bot_look(3007), "deterministic per id")


func test_look_saved_in_profile() -> void:
	var p := ProfileData.fresh()
	assert_eq(p.wardrobe(), Wardrobe.default_look(), "fresh profile wears the default")
	var look := Wardrobe.normalize(Wardrobe.PRESETS[0].look)
	p.set_wardrobe(look)
	var parsed := ProfileData.from_text(p.to_text())
	assert_eq(parsed.profile.wardrobe(), look, "look survives save/load")
	assert_eq(int(parsed.profile.data.version), ProfileData.SCHEMA_VERSION)


func test_trial_unlocks_everything() -> void:
	# Phase 5 trial: all suits wearable and upgrades free, prices intact
	# in the catalogues so re-locking is one flag flip.
	assert_true(Wardrobe.TRIAL_UNLOCK_ALL, "trial is on for this phase")
	for outfit: Dictionary in Outfits.CATALOG:
		assert_true(int(outfit.price) > 0 or int(outfit.get("gems", 0)) > 0
				or outfit.id == "desert", "price kept for %s" % outfit.id)
	var p := ProfileData.fresh()
	var coins := p.coins()
	assert_true(p.upgrade_weapon("pulse_rifle"), "trial upgrade works broke")
	assert_eq(p.coins(), coins, "trial upgrade spends nothing")
	assert_eq(Unlocks.level(), 99, "trial opens characters and colours")


func test_outfit_pieces_fit_the_body() -> void:
	# Regression (owner screenshots): pieces were giant slabs — pink wing
	# boards wider than the body and a cape board through the torso. Every
	# piece of every preset must now hug the ~1.8 m rig.
	for preset: Dictionary in Wardrobe.PRESETS:
		var visual := WardrobeVisual.new()
		add_child_autofree(visual)
		visual.apply_look(preset.look)
		assert_gt(visual.get_child_count(), 20, "warrior outfit built for %s" % preset.id)
		for child in visual.get_children():
			var mi := child as MeshInstance3D
			var aabb := mi.get_aabb()
			var half := aabb.size * 0.5
			assert_lt(absf(mi.position.x) + half.x, 0.62,
					"%s piece stays within body width" % preset.id)
			assert_between(mi.position.y - half.y, -0.05, 2.0,
					"%s piece within body height" % preset.id)
			# No big flat board: a piece wider than the fitted chest
			# plate (0.43 m) must be thin cloth behind the back
			# (cape/wings), never a slab across the front.
			if aabb.size.x > 0.45 and aabb.size.y > 0.3:
				assert_lt(mi.position.z, 0.0, "%s big panel hangs behind" % preset.id)


func test_rarity_matches_price() -> void:
	assert_eq(Wardrobe.rarity_for_price(0), "common")
	assert_eq(Wardrobe.rarity_for_price(299), "common")
	assert_eq(Wardrobe.rarity_for_price(300), "rare")
	assert_eq(Wardrobe.rarity_for_price(699), "rare")
	assert_eq(Wardrobe.rarity_for_price(700), "epic")
	assert_eq(Wardrobe.rarity_for_price(1199), "epic")
	assert_eq(Wardrobe.rarity_for_price(1200), "legendary")
	for slot in Wardrobe.SLOTS:
		for piece: Dictionary in Wardrobe.PIECES[slot]:
			assert_true(Wardrobe.RARITIES.has(str(piece.get("rarity", ""))),
					"%s/%s has a rarity" % [slot, piece.id])
			assert_eq(Wardrobe.entry_rarity(piece),
					Wardrobe.rarity_for_price(int(piece.price)),
					"%s/%s rarity follows its price" % [slot, piece.id])
	for n: Dictionary in Wardrobe.NEON:
		assert_eq(Wardrobe.entry_rarity(n),
				Wardrobe.rarity_for_price(int(n.price)),
				"neon %s rarity follows its price" % n.id)
	for rarity in Wardrobe.RARITIES:
		assert_ne(tr(Wardrobe.RARITY_KEYS[rarity]), Wardrobe.RARITY_KEYS[rarity],
				"rarity %s translated" % rarity)


func test_hairstyles_in_head_slot() -> void:
	for hair_id in ["hair_short", "hair_white", "hair_long", "mohawk"]:
		var piece := Wardrobe.piece("head", hair_id)
		assert_false(piece.is_empty(), "%s in the head catalogue" % hair_id)
		assert_eq(str(piece.shape), hair_id, "%s has its own shape" % hair_id)
		assert_gt(int(piece.price), 0, "%s priced" % hair_id)
		var look := Wardrobe.normalize({"head": hair_id})
		assert_eq(str(look.head), hair_id, "%s survives normalize" % hair_id)


func test_normalize_piece_colors_and_locks() -> void:
	var look := Wardrobe.normalize({
		"piece_colors": {
			"head": {"main": "red", "accent": "nope", "junk": "blue"},
			"top": {"accent": "cyan"},
			"pants": "red",
			"wing": {"main": "red"},
		},
		"color_locks": ["top", "head", "top", "wing", 7],
	})
	assert_eq(look.piece_colors, {"head": {"main": "red"},
			"top": {"accent": "cyan"}}, "only valid piece colours kept")
	assert_eq(look.color_locks, ["head", "top"],
			"locks de-duplicated in slot order, unknown dropped")
	# Empty/invalid extensions are omitted, so plain looks (presets,
	# bots, old saves) still compare equal after normalize.
	assert_false(Wardrobe.normalize({}).has("piece_colors"))
	assert_false(Wardrobe.normalize({}).has("color_locks"))
	var junk := Wardrobe.normalize({"piece_colors": {"head": {"main": "nope"}},
			"color_locks": ["wing"]})
	assert_false(junk.has("piece_colors"), "all-invalid colours omitted")
	assert_false(junk.has("color_locks"), "all-invalid locks omitted")
	assert_false(Wardrobe.normalize({"piece_colors": "red"}).has("piece_colors"))
	assert_false(Wardrobe.normalize({"color_locks": "head"}).has("color_locks"))


func test_piece_colors_lock_and_uniform() -> void:
	var look := Wardrobe.default_look()  # global main violet, accent gold
	# A piece colour overrides only that piece and that key.
	look = Wardrobe.with_piece_color(look, "head", "main", "red")
	assert_eq(str(Wardrobe.piece_color_ids(look, "head").main), "red")
	assert_eq(str(Wardrobe.piece_color_ids(look, "head").accent), "gold",
			"unset key falls back to the global accent")
	assert_eq(str(Wardrobe.piece_color_ids(look, "top").main), "violet",
			"other pieces keep the global main")
	# Locking freezes the piece's current colours.
	look = Wardrobe.with_color_lock(look, "head", true)
	assert_true(Wardrobe.is_color_locked(look, "head"))
	assert_eq(str(Wardrobe.piece_color_ids(look, "head").accent), "gold",
			"lock froze the accent too")
	# Uniform main recolours every unlocked piece, never the locked one.
	look = Wardrobe.apply_uniform_color(look, "main", "blue")
	assert_eq(str(look.main), "blue", "uniform sets the global main")
	for slot in Wardrobe.SLOTS:
		var expected := "red" if slot == "head" else "blue"
		assert_eq(str(Wardrobe.piece_color_ids(look, slot).main), expected,
				"uniform main: %s" % slot)
	# A locked piece from an older save (lock, no override) is frozen at
	# its current colour by the uniform action instead of following it.
	var legacy := Wardrobe.normalize({"main": "green", "color_locks": ["shoes"]})
	legacy = Wardrobe.apply_uniform_color(legacy, "main", "pink")
	assert_eq(str(Wardrobe.piece_color_ids(legacy, "shoes").main), "green",
			"locked piece without override keeps its colour")
	assert_eq(str(Wardrobe.piece_color_ids(legacy, "top").main), "pink")
	# Unlocking + clearing returns the piece to the globals.
	look = Wardrobe.with_color_lock(look, "head", false)
	assert_false(Wardrobe.is_color_locked(look, "head"))
	look = Wardrobe.without_piece_color(look, "head")
	assert_eq(str(Wardrobe.piece_color_ids(look, "head").main), "blue",
			"cleared piece follows the global again")
	assert_false(look.has("color_locks"), "no locks left, key omitted")
	# Invalid edits are no-ops.
	assert_eq(Wardrobe.with_piece_color(look, "wing", "main", "red"), look)
	assert_eq(Wardrobe.with_piece_color(look, "head", "main", "nope"), look)
	assert_eq(Wardrobe.apply_uniform_color(look, "main", "nope"), look)


func test_hair_and_piece_colors_fit_the_body() -> void:
	# Hairstyles hug the head like every other piece (no slabs), and a
	# look with per-piece colours/locks builds the full warrior.
	var looks: Array = []
	for hair_id in ["hair_short", "hair_white", "hair_long", "mohawk"]:
		var hair_look := Wardrobe.default_look()
		hair_look.head = hair_id
		looks.append(hair_look)
	var coloured := Wardrobe.with_piece_color(Wardrobe.default_look(),
			"head", "main", "white")
	coloured = Wardrobe.with_piece_color(coloured, "top", "accent", "cyan")
	coloured = Wardrobe.with_color_lock(coloured, "pants", true)
	coloured.head = "hair_long"
	looks.append(coloured)
	for look: Dictionary in looks:
		var visual := WardrobeVisual.new()
		add_child_autofree(visual)
		visual.apply_look(look)
		assert_gt(visual.get_child_count(), 20,
				"warrior outfit built for %s" % str(look.head))
		for child in visual.get_children():
			var mi := child as MeshInstance3D
			var half := mi.get_aabb().size * 0.5
			assert_lt(absf(mi.position.x) + half.x, 0.62,
					"%s piece stays within body width" % str(look.head))
			assert_between(mi.position.y - half.y, -0.05, 2.0,
					"%s piece within body height" % str(look.head))
