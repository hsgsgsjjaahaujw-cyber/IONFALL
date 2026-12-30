extends GutTest
## MX1 human bodies: the shipped base64 GLB models decode and load,
## suits tint their clothing surfaces, and the body pick is saved in
## the wardrobe look (absent = masked, so old saves/presets hold).


func test_both_bodies_load_with_clothing_surfaces() -> void:
	for body: Dictionary in Wardrobe.BODIES:
		assert_true(HumanCharacter.available(body.id),
				"body %s model loads" % body.id)
		var look := Wardrobe.with_body(Wardrobe.default_look(), body.id)
		var human := HumanCharacter.create(look)
		assert_not_null(human, "body %s builds" % body.id)
		add_child_autofree(human)
		var surfaces := human.surface_names()
		assert_true(surfaces.has("Top"), "%s has a tintable top" % body.id)
		assert_true(surfaces.has("Shoes"), "%s has shoes" % body.id)
		assert_true(surfaces.has("Loose shorts fabric"),
				"%s has shorts" % body.id)
	var masked := HumanCharacter.create(Wardrobe.default_look())
	add_child_autofree(masked)
	assert_true(masked.surface_names().has("Knitted balaclava"),
			"masked body wears the balaclava surface")


func test_suits_tint_the_body() -> void:
	# Shadow Violet: black main, violet accent. Future White: white
	# main. The top surface must follow the suit, not stay exported.
	var shadow := Wardrobe.normalize(Wardrobe.preset("shadow_violet").look)
	var human := HumanCharacter.create(shadow)
	add_child_autofree(human)
	var top := human.surface_material("Top") as StandardMaterial3D
	assert_not_null(top, "top is tinted")
	_assert_color(top.albedo_color, Wardrobe.color_of("black").darkened(0.2),
			"shadow suit top is black")
	var string_mat := human.surface_material(
			"Loose shorts white drawstring") as StandardMaterial3D
	assert_not_null(string_mat, "drawstring is tinted")
	_assert_color(string_mat.albedo_color,
			Wardrobe.color_of("violet").darkened(0.25), "accent trim is violet")
	var future := Wardrobe.normalize(Wardrobe.preset("future_white").look)
	human.apply_look(future)
	top = human.surface_material("Top") as StandardMaterial3D
	_assert_color(top.albedo_color, Wardrobe.color_of("white").darkened(0.2),
			"future suit top is white")
	# Skin is never tinted.
	assert_null(human.surface_material("Skin"), "skin keeps its texture")


func test_body_pick_normalizes_and_saves() -> void:
	assert_eq(Wardrobe.body_of(Wardrobe.default_look()), "masked")
	assert_false(Wardrobe.default_look().has("body"),
			"default body stays out of the look")
	var hair := Wardrobe.with_body(Wardrobe.default_look(), "hair")
	assert_eq(Wardrobe.body_of(hair), "hair")
	assert_eq(Wardrobe.normalize(hair), hair, "hair look is valid")
	assert_eq(Wardrobe.body_of(Wardrobe.with_body(hair, "masked")), "masked")
	assert_false(Wardrobe.with_body(hair, "masked").has("body"),
			"back to default drops the key")
	assert_eq(Wardrobe.body_of({"body": "robot"}), "masked",
			"unknown body falls back")
	for preset: Dictionary in Wardrobe.PRESETS:
		assert_eq(Wardrobe.normalize(preset.look), preset.look,
				"preset %s unchanged by the body key" % preset.id)
	var p := ProfileData.fresh()
	p.set_wardrobe(hair)
	var parsed := ProfileData.from_text(p.to_text())
	assert_eq(Wardrobe.body_of(parsed.profile.wardrobe()), "hair",
			"body pick survives save/load")


func _assert_color(got: Color, expected: Color, message: String) -> void:
	assert_almost_eq(got.r, expected.r, 0.01, message + " (r)")
	assert_almost_eq(got.g, expected.g, 0.01, message + " (g)")
	assert_almost_eq(got.b, expected.b, 0.01, message + " (b)")
