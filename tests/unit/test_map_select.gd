extends GutTest
## Map choice (profile "map"): Play and Host use the saved map; the menu
## offers every playable map.

var _saved: Variant


func before_each() -> void:
	_saved = Settings.get_value("profile", "map")


func after_each() -> void:
	Settings.set_value("profile", "map", _saved)


func test_playable_maps_exist() -> void:
	for id: String in Maps.PLAYABLE:
		assert_true(Maps.has(id), id)
		assert_true(ResourceLoader.exists(Maps.LIST[id].gameplay), "%s gameplay" % id)
		assert_true(ResourceLoader.exists(Maps.LIST[id].presentation), "%s presentation" % id)


## MX1 generated art ships as base64 text (ui/art/*.b64, decoded at
## runtime by Art) because the repo sync only carries UTF-8. Every card,
## the lobby backdrop and the event banner must decode to a real texture
## so the menu never shows a blank tile or backdrop.
func test_menu_art_exists() -> void:
	for id: String in Maps.PLAYABLE:
		var thumb: String = Maps.LIST[id].thumb
		assert_true(FileAccess.file_exists(thumb) or ResourceLoader.exists(thumb),
				"%s thumb" % id)
		assert_not_null(Art.texture(thumb), "%s thumb decodes" % id)
	for path in ["res://ui/art/lobby_bg.b64", "res://ui/art/event_shadow.b64",
			"res://ui/art/card_desert.b64", "res://ui/art/card_snow.b64",
			"res://ui/art/banner_weapon.b64", "res://ui/art/banner_skins.b64"]:
		assert_true(FileAccess.file_exists(path), path)
		var tex := Art.texture(path)
		assert_not_null(tex, path + " decodes")
		assert_gt(tex.get_width(), 0, path + " has pixels")


## Every playable map's card facts: a description key, a combat-type
## key, and the documented play area from its layout file (the battle
## screen shows size, total area and combat type from these). If a
## layout's play area changes, update Maps and this table together.
func test_playable_maps_have_card_facts() -> void:
	var expected := {
		"city": Vector2(64, 48),
		"village": Vector2(72, 52),
		"station": Vector2(48, 40),
		"spire": Vector2(72, 56),
		"foundry": Vector2(56, 40),
	}
	for id: String in Maps.PLAYABLE:
		assert_true(expected.has(id), "%s documented in the test table" % id)
		assert_eq(Maps.size_m(id), expected[id], "%s play area" % id)
		assert_eq(Maps.area_m2(id), int(expected[id].x * expected[id].y), "%s area m2" % id)
		assert_false(Maps.blurb_key(id).is_empty(), "%s blurb key" % id)
		assert_false(Maps.combat_key(id).is_empty(), "%s combat key" % id)


## Unknown and unplayable maps report no card facts instead of
## inventing some, and the coming desert/snow cards are not playable
## (their menu tiles stay disabled).
func test_unplayable_maps_have_no_card_facts() -> void:
	assert_eq(Maps.size_m("nonsense"), Vector2.ZERO)
	assert_eq(Maps.area_m2("nonsense"), 0)
	assert_eq(Maps.blurb_key("nonsense"), "")
	assert_eq(Maps.combat_key("test_arena"), "")
	assert_false(Maps.PLAYABLE.has("desert"), "desert is coming, not playable")
	assert_false(Maps.PLAYABLE.has("snow"), "snow is coming, not playable")


func test_match_uses_the_saved_map() -> void:
	Settings.set_value("profile", "map", "spire")
	assert_eq(MatchConfig.make(MatchConfig.Mode.OFFLINE, "Tester").map, "spire")
	Settings.set_value("profile", "map", "nonsense")
	assert_eq(MatchConfig.make(MatchConfig.Mode.OFFLINE, "Tester").map, Maps.DEFAULT, "unknown maps fall back")
