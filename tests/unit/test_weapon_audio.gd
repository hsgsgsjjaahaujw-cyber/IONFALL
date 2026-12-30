extends GutTest
## Per-weapon shot voices (GameAudio.WEAPON_PROFILES): every weapon in
## data/weapons has its own pitch/filter/range character, heavy guns get
## echoes or a layered sub-boom, and no two weapons sound the same.

const WEAPONS := ["pulse_rifle", "burst_rifle", "flux_smg", "scatter_gun",
		"rail_sniper", "mag_pistol", "arc_launcher", "frag_grenade", "melee", "lmg",
		"void_rifle", "storm_pistol"]


func test_every_weapon_has_a_voice() -> void:
	for id in WEAPONS:
		var p := GameAudio.weapon_profile(id)
		assert_false(p.is_empty(), "%s has a profile" % id)
		for key in ["pitch", "volume", "cutoff", "unit", "range"]:
			assert_true(p.has(key), "%s profile has %s" % [id, key])


func test_no_two_weapons_share_a_voice() -> void:
	var seen := {}
	for id in WEAPONS:
		var p := GameAudio.weapon_profile(id)
		var voice := "%s/%s/%s" % [p.pitch, p.cutoff, p.range]
		assert_false(seen.has(voice), "%s sounds like %s" % [id, seen.get(voice, "")])
		seen[voice] = id


func test_weapon_characters() -> void:
	var smg := GameAudio.weapon_profile("flux_smg")
	var sniper := GameAudio.weapon_profile("rail_sniper")
	var scatter := GameAudio.weapon_profile("scatter_gun")
	var arc := GameAudio.weapon_profile("arc_launcher")
	var pistol := GameAudio.weapon_profile("mag_pistol")
	assert_gt(smg.pitch, pistol.pitch, "SMG voice is lighter than the pistol")
	assert_gt(GameAudio.weapon_profile("storm_pistol").pitch, smg.pitch,
			"P90 is the lightest, fastest voice of all")
	assert_lt(smg.range, sniper.range, "SMG fades sooner than the sniper")
	assert_gt(sniper.range, scatter.range, "sniper carries across the map")
	assert_eq(sniper.echoes.size(), 2, "sniper shot rolls with a two-step echo")
	assert_lt(scatter.pitch, 0.8, "shotgun is pitched down into a boom")
	assert_true(scatter.has("layer"), "shotgun layers a sub-boom")
	assert_lt(arc.pitch, scatter.pitch, "launcher is the heaviest voice")
	assert_true(arc.has("layer") and arc.has("echoes"), "launcher thumps and echoes")
	assert_gt(pistol.cutoff, scatter.cutoff, "pistol crack stays bright, shotgun is muffled")
	var lmg := GameAudio.weapon_profile("lmg")
	assert_lt(lmg.pitch, GameAudio.weapon_profile("pulse_rifle").pitch,
			"M249 chugs lower than the M416 stream it reuses")
	assert_true(lmg.has("layer"), "M249 gets the sub-boom layer")


func test_sniper_echoes_are_scheduled() -> void:
	var audio := GameAudio.new()
	add_child_autofree(audio)
	if not audio._streams.has("rail_sniper"):
		pass_test("weapon streams not imported in this environment")
		return
	audio.play_weapon("rail_sniper", Vector3.ZERO, 4)
	assert_eq(audio._pending.size(), 2, "both echo repeats are queued")
	assert_lt(audio._pending[0].volume, 0.0, "echoes are quieter than the shot")
	audio.play_weapon("flux_smg", Vector3.ZERO, 4)
	assert_eq(audio._pending.size(), 2, "light guns get no echo")
