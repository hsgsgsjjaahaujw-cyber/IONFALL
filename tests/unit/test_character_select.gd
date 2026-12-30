extends GutTest
## Player customisation (profile "name", "character", "color"): the panel
## cycles and saves, the picks travel in the handshake and roster, and the
## visual uses them.

const KEYS := ["name", "character", "color"]

var _saved := {}


var _saved_xp: int = 0


## Everything unlocked (test_unlocks covers the locks).
func before_each() -> void:
	for k: String in KEYS:
		_saved[k] = Settings.get_value("profile", k)
	_saved_xp = Profile.data.data.xp
	Profile.data.data.xp = 1000000


func after_each() -> void:
	for k: String in KEYS:
		Settings.set_value("profile", k, _saved[k])
	Settings.save_settings()
	Profile.data.data.xp = _saved_xp


func test_catalog() -> void:
	assert_eq(CharacterRig.SELECTABLE.size(), CharacterRig.SELECTABLE_KEYS.size())
	for style: String in CharacterRig.SELECTABLE:
		assert_has(CharacterRig.STYLES, style)
	assert_eq(CharacterRig.selectable_index("nope"), 0, "unknown falls back to the default")
	assert_eq(CharacterRig.selectable_style(CharacterRig.SELECTABLE.size() + 1), CharacterRig.SELECTABLE[1], "indices wrap")


func test_panel_picks_and_saves() -> void:
	var profile := ProfilePanel.new()
	add_child_autofree(profile)
	var panel := profile.customize
	Settings.set_value("profile", "character", CharacterRig.SELECTABLE[0])
	Settings.set_value("profile", "color", 0)
	profile.open("Tester")
	assert_eq(profile._tabs.current_tab, ProfilePanel.Tab.CUSTOMIZE, "opens on Customise")
	panel._pick_character(1)
	assert_eq(Settings.get_value("profile", "character"), CharacterRig.SELECTABLE[1])
	assert_eq(MatchConfig.profile_character(), 1)
	panel._pick_character(-1)
	assert_eq(Settings.get_value("profile", "character"), CharacterRig.SELECTABLE[-1], "wraps backwards")
	assert_eq(panel.preview_color(), UiStyle.ACCENT, "auto previews in the accent")
	panel._pick_color(3)
	assert_eq(MatchConfig.profile_color(), 3)
	assert_eq(panel.preview_color(), PlayerVisual.PALETTE[3])
	panel._name_edit.text = "  Nova\u0007  "
	profile.close()
	assert_false(profile.visible)
	assert_eq(MatchConfig.profile_name(), "Nova", "callsign sanitised and saved")


func test_handshake_and_roster_carry_the_pick() -> void:
	var hello := Protocol.decode_hello(Protocol.encode_hello(BuildInfo.compat_hash, "b", "u", "Name", 0, 2, 5))
	assert_eq(hello.character, 2)
	assert_eq(hello.color, 5)
	var roster := Protocol.decode_roster(Protocol.encode_roster(7, [{"id": 3, "name": "A", "bot": false, "character": 1,
			"color": 4, "score": 0}]))
	assert_eq(roster.players[0].character, 1)
	assert_eq(roster.players[0].color, 4)


func test_colors() -> void:
	assert_eq(PlayerVisual.color_for(5, 2), PlayerVisual.PALETTE[2])
	assert_eq(PlayerVisual.color_for(5, 0), PlayerVisual.AUTO_COLORS[1], "auto: by player id")
	assert_eq(PlayerVisual.color_for(5, 99), PlayerVisual.AUTO_COLORS[1], "out of range: auto")
	# Bots wear varied suit colours by id, never one shared skin.
	assert_eq(PlayerVisual.color_for(5, 2, true),
			PlayerVisual.BOT_COLORS[5 % PlayerVisual.BOT_COLORS.size()])
	assert_ne(PlayerVisual.color_for(5, 0, true), PlayerVisual.color_for(6, 0, true),
			"neighbouring bots differ")
	# Shop suits point at real palette colours (violet/gold/red included).
	for o: Dictionary in Outfits.CATALOG:
		assert_true(int(o.palette) >= 12 and int(o.palette) < PlayerVisual.PALETTE.size(),
				"%s palette in range" % o.id)
		assert_eq(PlayerVisual.PALETTE[int(o.palette)], o.main, "%s wears its card colour" % o.id)


func test_visual_uses_the_players_character() -> void:
	var v := PlayerVisual.new()
	add_child_autofree(v)
	v.setup("A", false, Color.CYAN, 0, CharacterRig.selectable_style(1))
	assert_eq(v.rig_style, CharacterRig.SELECTABLE[1])
	assert_true(v.rig is MeshyRig and (v.rig as MeshyRig).character == "vanguard")


func test_legendary_outfits_catalogue() -> void:
	# Palette and unlock schedule stay the same length (outfit colours are
	# bought, level 1 for all of them).
	assert_eq(Unlocks.COLOR_LEVELS.size(), PlayerVisual.PALETTE.size(),
			"COLOR_LEVELS matches PALETTE")
	var expected := {"shadow_assassin": "rare", "fire_warrior": "epic",
			"future_runner": "epic", "golden_knight": "legendary"}
	var palettes := {}
	for o: Dictionary in Outfits.CATALOG:
		assert_false(palettes.has(int(o.palette)), "%s palette index is unique" % o.id)
		palettes[int(o.palette)] = o.id
		assert_ne(tr(o.name), o.name, "%s has a translation" % o.id)
	for id in expected:
		var o := Outfits.by_id(id)
		assert_false(o.is_empty(), "%s is in the shop" % id)
		assert_eq(str(o.get("rarity", "")), expected[id], "%s rarity" % id)
		assert_ne(Outfits.rarity_key(o), "", "%s rarity label" % id)
		assert_eq(PlayerVisual.color_for(1, int(o.palette)), o.main,
				"%s colour applies in game" % id)
	assert_gt(int(Outfits.by_id("golden_knight").get("gems", 0)), 0,
			"legendary suit costs gems")
	assert_false(Outfits.crate_pool_ids().has("golden_knight"),
			"legendary suit is not a crate drop")
	assert_true(Outfits.crate_pool_ids().has("shadow_assassin"),
			"rare suit can drop from a crate")
