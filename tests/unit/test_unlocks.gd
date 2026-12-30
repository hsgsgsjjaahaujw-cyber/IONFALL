extends GutTest
## Cosmetic unlocks by level (PLAN §3.13).


func test_schedule() -> void:
	assert_eq(Unlocks.character_level("sentinel"), 1, "the default is always free")
	assert_eq(Unlocks.color_level(0), 1, "auto colour is free")
	var unlocked := Unlocks.unlocked_between(1, 2)
	assert_true("CHAR_VANGUARD" in unlocked)
	assert_true("UNLOCK_COLOR_5" in unlocked)
	assert_eq(Unlocks.unlocked_between(8, 9).size(), 0)
	var all := Unlocks.unlocked_between(0, 99)
	# Level unlocks cover COLOR_LEVELS; outfit palette colours past it are
	# bought with Shadat, not levelled (color_level falls back to 1).
	assert_eq(all.size(), CharacterRig.SELECTABLE.size() + Unlocks.COLOR_LEVELS.size())
	assert_eq(Unlocks.color_level(PlayerVisual.PALETTE.size() - 1), 1,
			"newest outfit colour is wearable once bought")


func test_locked_picks_fall_back() -> void:
	var saved_char: Variant = Settings.get_value("profile", "character")
	var saved_color: Variant = Settings.get_value("profile", "color")
	var saved_data: Dictionary = Profile.data.data.duplicate(true)
	Profile.data = ProfileData.fresh()  # level 1
	Settings.set_value("profile", "character", "operative")
	Settings.set_value("profile", "color", 8)
	if Wardrobe.TRIAL_UNLOCK_ALL:
		# Trial (phase 5): every character and colour is open to try.
		assert_eq(MatchConfig.profile_character(), 2, "trial: character open")
		assert_eq(MatchConfig.profile_color(), 8, "trial: colour open")
	else:
		assert_eq(MatchConfig.profile_character(), 0, "locked character: the default")
		assert_eq(MatchConfig.profile_color(), 0, "locked colour: auto")
	Profile.data.data = saved_data
	Settings.set_value("profile", "character", saved_char)
	Settings.set_value("profile", "color", saved_color)
