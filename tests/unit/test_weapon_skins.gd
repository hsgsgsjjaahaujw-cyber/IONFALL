extends GutTest
## MX1 weapon skins, outfit rarity and weekly mission definitions:
## catalogue completeness, the in-hand tint (WeaponModels.apply_skin),
## every suit carrying a rarity, and the weekly mission table shape.
## Saving/progress itself is the profile layer's contract, tested there.


func test_skin_catalogue_is_complete() -> void:
	var ids: Array = []
	var colors: Array = []
	for skin: Dictionary in WeaponModels.SKINS:
		ids.append(str(skin.id))
		assert_ne(tr(str(skin.name)), str(skin.name),
				"skin name translated: %s" % skin.name)
		assert_true(str(skin.rarity) in ["common", "rare", "epic", "legendary"],
				"%s rarity valid" % skin.id)
		assert_ne(WeaponModels.rarity_name_key(str(skin.rarity)), "",
				"%s rarity label" % skin.id)
		var color: Color = skin.color
		assert_false(colors.has(color), "%s colour distinct" % skin.id)
		colors.append(color)
	assert_eq(ids, ["default", "violet", "gold", "red", "blue"],
			"the five profile skin ids, in order")
	assert_true(WeaponModels.skin_by_id("nope").is_empty(), "unknown skin is empty")
	assert_eq(WeaponModels.skin_color("violet"),
			WeaponModels.skin_by_id("violet").color, "skin colour lookup")


func test_apply_skin_tints_and_glows_without_leaking() -> void:
	var original := StandardMaterial3D.new()
	original.albedo_color = Color.WHITE
	var mesh := BoxMesh.new()
	mesh.material = original
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var root := Node3D.new()
	root.add_child(mi)
	autofree(root)
	WeaponModels.apply_skin(root, "violet")
	var applied := mi.get_surface_override_material(0) as StandardMaterial3D
	assert_not_null(applied, "skin installs an override material")
	assert_ne(applied, original, "material duplicated, not shared")
	assert_true(applied.emission_enabled, "energy glow on")
	assert_eq(applied.emission, WeaponModels.skin_color("violet"),
			"glow is the skin colour")
	assert_ne(applied.albedo_color, Color.WHITE, "body tinted toward the skin")
	assert_false(original.emission_enabled, "shared source material untouched")
	# Default and unknown skins leave a model exactly as authored.
	var plain := MeshInstance3D.new()
	plain.mesh = mesh
	var plain_root := Node3D.new()
	plain_root.add_child(plain)
	autofree(plain_root)
	WeaponModels.apply_skin(plain_root, "default")
	WeaponModels.apply_skin(plain_root, "nope")
	assert_null(plain.get_surface_override_material(0),
			"default/unknown skin is a no-op")


func test_every_outfit_has_a_rarity() -> void:
	var label_colors: Array = []
	for o: Dictionary in Outfits.CATALOG:
		assert_true(str(o.get("rarity", "")) in
				["common", "rare", "epic", "legendary"],
				"%s carries a rarity" % o.id)
		assert_ne(tr(Outfits.rarity_key(o)), Outfits.rarity_key(o),
				"%s rarity label translated" % o.id)
		var color := Outfits.rarity_color(o)
		if not label_colors.has(color):
			label_colors.append(color)
	assert_eq(label_colors.size(), 4, "one distinct label colour per rarity")
	assert_eq(Outfits.rarity_key({}), "RARITY_COMMON",
			"missing rarity reads as common, never blank")


func test_weekly_mission_table() -> void:
	assert_between(LobbyPanel.WEEKLY_MISSIONS.size(), 4, 5,
			"four to five weekly missions")
	var ids: Array = []
	for m in LobbyPanel.WEEKLY_MISSIONS:
		assert_false(ids.has(str(m[0])), "unique weekly id %s" % m[0])
		ids.append(str(m[0]))
		assert_true(str(m[3]) in ["kills", "wins", "matches", "headshots"],
				"%s tracks a weekly_progress field" % m[0])
		assert_gt(int(m[2]), 0, "%s goal positive" % m[0])
		assert_gte(int(m[4]), 500, "%s reward beats lifetime missions" % m[0])
