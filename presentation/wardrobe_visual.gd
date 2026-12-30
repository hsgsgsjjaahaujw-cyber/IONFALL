class_name WardrobeVisual
extends Node3D
## MX1 warrior outfit drawn over a character model (Wardrobe catalogue).
## Rebuilt after the owner's trial screenshots: the old pieces were giant
## flat slabs (pink wing boxes, a grey cape board). Now every piece is
## fitted to the body (origin at the feet, body faces +Z, ~1.8 m tall):
## a dark armoured base in the look's main colour darkened down, glowing
## energy strips in the accent colour on chest/arms/legs, a mask with
## glowing eyes, and a thin segmented cape hanging BEHIND the back.
## Bright main colours (pink, white, gold) become the energy/trim, never
## a glowing slab: the armour itself always reads dark like the owner's
## reference warriors. Used by PlayerVisual in matches and by the lobby
## hero / wardrobe preview, so lobby, preview and match all match.

var _look: Dictionary = {}
var _armor := Color(0.08, 0.07, 0.12)  ## darkened main colour
var _cloth := Color(0.05, 0.05, 0.09)  ## cape / hood cloth, darker still
var _accent := Color(0.5, 0.22, 1.0)
var _energy := Color(0.5, 0.22, 1.0)  ## glowing strips (accent)


## Builds (or rebuilds) the outfit for `look` (Wardrobe ids).
func apply_look(look: Dictionary) -> void:
	_look = Wardrobe.normalize(look)
	for child in get_children():
		child.queue_free()
	var main := Wardrobe.color_of(_look.main)
	_accent = Wardrobe.color_of(_look.accent)
	# Armour is the main colour taken dark (warrior black/violet/gold…);
	# a bright pick still shows in the trim and energy, not as a slab.
	_armor = main.darkened(0.62) if main.get_luminance() > 0.35 else main.darkened(0.25)
	_cloth = _armor.darkened(0.45)
	_energy = _accent
	var neon: String = _look.neon
	_warrior_base(neon)
	_head(Wardrobe.piece("head", _look.head).get("shape", "none"), neon)
	_top(Wardrobe.piece("top", _look.top).get("shape", "jacket"), neon)
	_pants(Wardrobe.piece("pants", _look.pants).get("shape", "tactical"))
	_shoes(Wardrobe.piece("shoes", _look.shoes).get("shape", "boots"), neon)
	_gloves(Wardrobe.piece("gloves", _look.gloves).get("shape", "none"), neon)
	_backpack(Wardrobe.piece("backpack", _look.backpack).get("shape", "none"), neon)
	if neon == "halo":
		_torus(Vector3(0, 1.94, 0), 0.15, 0.014, _energy, true)


## The warrior under every outfit: fitted chest/back plates, shoulder
## guards, arm and leg guards, belt — all hugging the rig — with glowing
## energy strips so the skin colour reads at a glance.
func _warrior_base(neon: String) -> void:
	# Chest plate (front) and back plate, tapered look via two stacked
	# panels narrower at the waist. Torso is ~0.42 wide, 0.26 deep.
	_box(Vector3(0, 1.36, 0.145), Vector3(0.4, 0.34, 0.05), _armor)
	_box(Vector3(0, 1.12, 0.13), Vector3(0.34, 0.2, 0.045), _armor.darkened(0.15))
	_box(Vector3(0, 1.32, -0.145), Vector3(0.38, 0.44, 0.045), _armor.darkened(0.1))
	# Energy core + V strips on the chest.
	_sphere(Vector3(0, 1.4, 0.175), 0.035, _energy, true)
	for side in [-1.0, 1.0]:
		var strip := _box(Vector3(side * 0.1, 1.3, 0.175), Vector3(0.025, 0.26, 0.012),
				_energy, true)
		strip.rotation.z = side * 0.5
	# Belt with glowing buckle.
	_box(Vector3(0, 1.0, 0), Vector3(0.37, 0.07, 0.27), _cloth)
	_box(Vector3(0, 1.0, 0.14), Vector3(0.09, 0.045, 0.015), _energy, neon != "none")
	# Shoulder guards + upper-arm and forearm guards along the arms
	# (arms hang angled toward the weapon, guards stay close to the body).
	for side in [-1.0, 1.0]:
		var pad := _sphere(Vector3(side * 0.27, 1.5, 0), 0.115, _armor)
		pad.scale = Vector3(1.0, 0.8, 1.0)
		_box(Vector3(side * 0.27, 1.56, 0.02), Vector3(0.16, 0.025, 0.14), _energy, true)
		var upper := _cylinder(Vector3(side * 0.3, 1.3, 0.01), 0.07, 0.3, _armor)
		upper.rotation.z = side * 0.18
		var fore := _cylinder(Vector3(side * 0.335, 1.06, 0.05), 0.06, 0.26,
				_armor.darkened(0.12))
		fore.rotation.z = side * 0.12
		_box(Vector3(side * 0.345, 1.06, 0.105), Vector3(0.02, 0.2, 0.012), _energy, true)
	# Thigh and shin guards with a glowing line down the shin.
	for side in [-1.0, 1.0]:
		_box(Vector3(side * 0.115, 0.74, 0.1), Vector3(0.155, 0.36, 0.04), _armor)
		_box(Vector3(side * 0.115, 0.36, 0.095), Vector3(0.14, 0.4, 0.04),
				_armor.darkened(0.12))
		_box(Vector3(side * 0.115, 0.36, 0.12), Vector3(0.022, 0.34, 0.012), _energy, true)
		_sphere(Vector3(side * 0.115, 0.55, 0.11), 0.045, _accent, neon == "glow")


# --- Pieces (y: feet 0, hips ~0.95, chest ~1.3, head centre ~1.64) ---

func _head(shape: String, neon: String) -> void:
	# Every head piece keeps the warrior mask: dark face, glowing eyes.
	match shape:
		"helmet":
			var helm := _sphere(Vector3(0, 1.67, -0.01), 0.155, _armor)
			helm.scale = Vector3(0.95, 1.02, 1.05)
			_box(Vector3(0, 1.66, 0.135), Vector3(0.17, 0.04, 0.03), _energy, true)
			_box(Vector3(0, 1.56, 0.12), Vector3(0.13, 0.09, 0.04), _cloth)
			_box(Vector3(0, 1.8, -0.02), Vector3(0.03, 0.07, 0.2), _accent, neon != "none")
		"mask":
			_box(Vector3(0, 1.62, 0.11), Vector3(0.17, 0.2, 0.06), _cloth)
			_eyes()
			_box(Vector3(0, 1.52, 0.12), Vector3(0.12, 0.03, 0.02), _accent, neon != "none")
		"hood":
			var hood := _sphere(Vector3(0, 1.68, -0.045), 0.175, _cloth)
			hood.scale = Vector3(1.0, 1.08, 1.05)
			_box(Vector3(0, 1.6, 0.1), Vector3(0.16, 0.19, 0.05), Color(0.03, 0.03, 0.05))
			_eyes()
			# Hood tails down the back of the neck.
			var tail := _box(Vector3(0, 1.42, -0.16), Vector3(0.24, 0.3, 0.03), _cloth)
			tail.rotation.x = 0.1
		"cap":
			var cap := _sphere(Vector3(0, 1.71, -0.01), 0.145, _armor)
			cap.scale = Vector3(0.98, 0.82, 1.05)
			_box(Vector3(0, 1.68, 0.19), Vector3(0.18, 0.018, 0.13), _cloth)
			_box(Vector3(0, 1.62, 0.11), Vector3(0.16, 0.13, 0.05), _cloth)
			_eyes()
		"crown":
			_cylinder(Vector3(0, 1.8, 0), 0.12, 0.07, _accent, true)
			for i in 5:
				var a := TAU * float(i) / 5.0
				_box(Vector3(sin(a) * 0.11, 1.87, cos(a) * 0.11),
						Vector3(0.03, 0.08, 0.03), _accent, true)
			_box(Vector3(0, 1.6, 0.11), Vector3(0.16, 0.16, 0.05), _cloth)
			_eyes()
		"horns":
			for side in [-1.0, 1.0]:
				var horn := _cylinder(Vector3(side * 0.13, 1.78, -0.01), 0.03, 0.22,
						_accent, neon != "none")
				horn.rotation.z = -side * 0.45
			_box(Vector3(0, 1.6, 0.11), Vector3(0.16, 0.16, 0.05), _cloth)
			_eyes()
		_:  # none: bare head still gets the glowing-eye mask band
			_box(Vector3(0, 1.66, 0.12), Vector3(0.16, 0.045, 0.03), _cloth)
			_eyes()


func _eyes() -> void:
	for side in [-1.0, 1.0]:
		_box(Vector3(side * 0.045, 1.665, 0.145), Vector3(0.045, 0.016, 0.012),
				_energy, true)


func _top(shape: String, neon: String) -> void:
	match shape:
		"armor":
			# Heavier chest shell over the base plates + bigger pauldrons.
			_box(Vector3(0, 1.34, 0.16), Vector3(0.43, 0.46, 0.05), _armor.lightened(0.08))
			_box(Vector3(0, 1.34, 0.19), Vector3(0.05, 0.36, 0.015), _energy, true)
			for side in [-1.0, 1.0]:
				var pad := _sphere(Vector3(side * 0.29, 1.52, 0), 0.14, _armor)
				pad.scale = Vector3(1.0, 0.75, 1.05)
		"cape":
			_cape(neon)
		"coat":
			# Long coat: fitted torso + thin tails behind the legs.
			_box(Vector3(0, 1.3, 0.15), Vector3(0.4, 0.44, 0.04), _cloth)
			_box(Vector3(0, 1.3, 0.175), Vector3(0.04, 0.42, 0.012), _accent, neon != "none")
			for side in [-1.0, 1.0]:
				var tail := _box(Vector3(side * 0.11, 0.72, -0.17),
						Vector3(0.2, 0.62, 0.025), _cloth)
				tail.rotation.x = 0.08
		"hoodie":
			_box(Vector3(0, 1.3, 0.15), Vector3(0.4, 0.44, 0.04), _cloth.lightened(0.1))
			_box(Vector3(0, 1.14, 0.175), Vector3(0.22, 0.11, 0.02), _armor)
			_box(Vector3(0, 1.42, 0.175), Vector3(0.14, 0.14, 0.015), _accent, neon != "none")
		"shirt":
			_box(Vector3(0, 1.32, 0.15), Vector3(0.38, 0.42, 0.035), _cloth.lightened(0.18))
			_box(Vector3(0, 1.36, 0.175), Vector3(0.1, 0.18, 0.012), _accent, neon != "none")
		_:  # jacket
			_box(Vector3(0, 1.3, 0.15), Vector3(0.41, 0.46, 0.04), _armor.darkened(0.05))
			_box(Vector3(0, 1.3, 0.175), Vector3(0.035, 0.44, 0.012), _energy, neon != "none")
			for side in [-1.0, 1.0]:
				_box(Vector3(side * 0.14, 1.44, 0.17), Vector3(0.12, 0.03, 0.012),
						_accent, neon == "glow")


## The cape: three thin cloth panels hanging behind the back from the
## shoulders to the calves, slightly fanned, dark cloth with a glowing
## hem — never a board through the body.
func _cape(neon: String) -> void:
	_box(Vector3(0, 1.52, -0.14), Vector3(0.4, 0.05, 0.05), _accent, neon != "none")
	for i in 3:
		var x := (float(i) - 1.0) * 0.155
		var panel := _box(Vector3(x, 1.02, -0.21 - absf(x) * 0.12),
				Vector3(0.15, 0.98, 0.018), _cloth)
		panel.rotation.x = 0.09
		panel.rotation.z = -x * 0.35
		var hem := _box(Vector3(x * 1.12, 0.54, -0.26 - absf(x) * 0.12),
				Vector3(0.15, 0.03, 0.02), _energy, neon != "none")
		hem.rotation.z = -x * 0.35


func _pants(shape: String) -> void:
	var dark := _cloth.lightened(0.06)
	for side in [-1.0, 1.0]:
		match shape:
			"shorts":
				_box(Vector3(side * 0.115, 0.86, 0), Vector3(0.17, 0.26, 0.19), dark)
			"armored":
				_box(Vector3(side * 0.115, 0.58, 0), Vector3(0.18, 0.78, 0.2), dark)
			"camo":
				_box(Vector3(side * 0.115, 0.58, 0), Vector3(0.17, 0.78, 0.19),
						Color(0.16, 0.2, 0.12))
				_box(Vector3(side * 0.115, 0.7, 0.1), Vector3(0.1, 0.14, 0.015),
						Color(0.3, 0.36, 0.2))
			_:  # tactical
				_box(Vector3(side * 0.115, 0.58, 0), Vector3(0.17, 0.78, 0.19), dark)
				_box(Vector3(side * 0.2, 0.78, 0.02), Vector3(0.05, 0.14, 0.12), _armor)


func _shoes(shape: String, neon: String) -> void:
	for side in [-1.0, 1.0]:
		match shape:
			"sneakers":
				_box(Vector3(side * 0.115, 0.05, 0.04), Vector3(0.14, 0.09, 0.27), _accent)
				_box(Vector3(side * 0.115, 0.015, 0.04), Vector3(0.15, 0.03, 0.28),
						Color(0.9, 0.9, 0.92))
			"high":
				_box(Vector3(side * 0.115, 0.11, 0.03), Vector3(0.15, 0.22, 0.27), _armor)
				_box(Vector3(side * 0.115, 0.2, 0.03), Vector3(0.16, 0.03, 0.28),
						_accent, neon != "none")
			"neon":
				_box(Vector3(side * 0.115, 0.06, 0.04), Vector3(0.15, 0.11, 0.28), _cloth)
				_box(Vector3(side * 0.115, 0.015, 0.04), Vector3(0.16, 0.03, 0.29),
						_energy, true)
			_:  # boots
				_box(Vector3(side * 0.115, 0.07, 0.03), Vector3(0.15, 0.14, 0.28),
						_cloth.darkened(0.2))
				_box(Vector3(side * 0.115, 0.13, 0.1), Vector3(0.15, 0.03, 0.1), _armor)


func _gloves(shape: String, neon: String) -> void:
	if shape == "none":
		return
	for side in [-1.0, 1.0]:
		# Gauntlets at the wrists, sized to the hand, accent knuckle strip.
		var c := _accent if shape == "neon" else _armor.darkened(0.1)
		var hand := _sphere(Vector3(side * 0.35, 0.96, 0.07), 0.065, c,
				shape == "neon")
		hand.scale = Vector3(0.9, 1.15, 1.0)
		if shape == "armored":
			_box(Vector3(side * 0.35, 1.08, 0.05), Vector3(0.11, 0.16, 0.12), _armor)
			_box(Vector3(side * 0.35, 0.99, 0.12), Vector3(0.09, 0.025, 0.015),
					_energy, neon != "none")


func _backpack(shape: String, neon: String) -> void:
	match shape:
		"pack":
			_box(Vector3(0, 1.3, -0.22), Vector3(0.3, 0.4, 0.13), _armor.darkened(0.08))
			_box(Vector3(0, 1.42, -0.29), Vector3(0.18, 0.1, 0.02), _accent, neon != "none")
			_box(Vector3(0, 1.18, -0.29), Vector3(0.22, 0.03, 0.02), _energy, neon == "glow")
		"jetpack":
			for side in [-1.0, 1.0]:
				_cylinder(Vector3(side * 0.11, 1.32, -0.23), 0.075, 0.44, _armor)
				_cylinder(Vector3(side * 0.11, 1.06, -0.23), 0.05, 0.1, _energy, true)
		"tank":
			_cylinder(Vector3(0, 1.32, -0.24), 0.13, 0.5, _armor)
			_box(Vector3(0, 1.32, -0.38), Vector3(0.05, 0.36, 0.015), _energy, neon != "none")
		"wings":
			# Folded energy wings: small dark blades behind the shoulders
			# with a glowing edge — not flat coloured boards.
			for side in [-1.0, 1.0]:
				for i in 3:
					var blade := _box(
							Vector3(side * (0.24 + 0.09 * i), 1.52 - 0.13 * i, -0.24),
							Vector3(0.3 - 0.05 * i, 0.09, 0.018), _cloth)
					blade.rotation.z = side * (0.55 - 0.18 * i)
					blade.rotation.y = -side * 0.3
					var edge := _box(
							Vector3(side * (0.36 + 0.09 * i), 1.58 - 0.13 * i, -0.25),
							Vector3(0.16 - 0.03 * i, 0.022, 0.02), _energy, true)
					edge.rotation.z = side * (0.55 - 0.18 * i)
					edge.rotation.y = -side * 0.3


# --- Shape helpers ---

func _mat(color: Color, glow: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.5
	mat.metallic = 0.25
	if glow:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 1.8
	return mat


func _add(mesh: Mesh, pos: Vector3, color: Color, glow: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(color, glow)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _box(pos: Vector3, size: Vector3, color: Color, glow: bool = false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(mesh, pos, color, glow)


func _sphere(pos: Vector3, radius: float, color: Color, glow: bool = false) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 10
	return _add(mesh, pos, color, glow)


func _cylinder(pos: Vector3, radius: float, height: float, color: Color,
		glow: bool = false) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 14
	return _add(mesh, pos, color, glow)


func _torus(pos: Vector3, radius: float, tube: float, color: Color,
		glow: bool = false) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - tube
	mesh.outer_radius = radius + tube
	mesh.rings = 24
	mesh.ring_segments = 8
	var mi := _add(mesh, pos, color, glow)
	mi.rotation.x = PI / 2.0
	return mi
