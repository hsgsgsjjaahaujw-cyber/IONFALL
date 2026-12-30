extends GutTest
## MX1 wardrobe (phase 5): catalogue, ready sets, bot looks, trial unlock
## and the saved look in the profile (schema v5).


func test_catalogue_is_complete() -> void:
	for slot in Wardrobe.SLOTS:
		assert_gt(Wardrobe.PIECES[slot].size(), 2, "%s has choices" % slot)
		var ids := {}
		for piece: Dictionary in Wardrobe.PIECES[slot]:
			assert_false(ids.has(piece.id), "unique piece id %s/%s" % [slot, piece.id])
			ids[piece.id] = true
			assert_ne(tr(piece.name), piece.name, "piece name translated: %s" % piece.name)
	assert_eq(Wardrobe.PRESETS.size(), 6, "six ready sets from the reference art")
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
