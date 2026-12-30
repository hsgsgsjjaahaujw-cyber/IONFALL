class_name WardrobeVisual
extends Node3D
## Clothing pieces drawn over a character model (Wardrobe catalogue):
## simple code-built shapes — helmet/mask/hood/cap/crown/horns, jacket/
## armor/hoodie/coat/shirt/cape, pants/shorts, boots/sneakers, gloves,
## backpack/jetpack/wings/tank — in the look's main colour with accent
## trim and optional neon glow. The body faces +Z (MeshyRig), origin at
## the feet; pieces are sized to sit over the rig, not replace it. Used
## by PlayerVisual in matches and by the lobby hero / wardrobe preview.

var _look: Dictionary = {}


## Builds (or rebuilds) the pieces for `look` (Wardrobe ids).
func apply_look(look: Dictionary) -> void:
	_look = Wardrobe.normalize(look)
	for child in get_children():
		child.queue_free()
	var main := Wardrobe.color_of(_look.main)
	var accent := Wardrobe.color_of(_look.accent)
	var neon: String = _look.neon
	_head(Wardrobe.piece("head", _look.head).get("shape", "none"), main, accent, neon)
	_top(Wardrobe.piece("top", _look.top).get("shape", "jacket"), main, accent, neon)
	_pants(Wardrobe.piece("pants", _look.pants).get("shape", "tactical"), main, accent)
	_shoes(Wardrobe.piece("shoes", _look.shoes).get("shape", "boots"), main, accent, neon)
	_gloves(Wardrobe.piece("gloves", _look.gloves).get("shape", "none"), main, accent, neon)
	_backpack(Wardrobe.piece("backpack", _look.backpack).get("shape", "none"), main, accent, neon)
	if neon == "halo":
		_torus(Vector3(0, 1.98, 0), 0.17, 0.016, accent, true)


# --- Pieces (y: feet 0, hips ~0.95, chest ~1.3, head ~1.62) ---

func _head(shape: String, main: Color, accent: Color, neon: String) -> void:
	match shape:
		"helmet":
			_sphere(Vector3(0, 1.66, 0), 0.165, main)
			_box(Vector3(0, 1.62, 0.13), Vector3(0.2, 0.07, 0.08), accent, neon != "none")
		"mask":
			_box(Vector3(0, 1.6, 0.13), Vector3(0.19, 0.17, 0.07), main)
			_box(Vector3(0, 1.66, 0.17), Vector3(0.15, 0.025, 0.01), accent, true)
		"hood":
			_sphere(Vector3(0, 1.68, -0.03), 0.19, main)
			_box(Vector3(0, 1.5, -0.1), Vector3(0.3, 0.22, 0.16), main)
		"cap":
			_sphere(Vector3(0, 1.7, 0), 0.15, main)
			_box(Vector3(0, 1.68, 0.2), Vector3(0.2, 0.02, 0.16), accent)
		"crown":
			_cylinder(Vector3(0, 1.82, 0), 0.13, 0.09, accent, true)
			for i in 5:
				var a := TAU * float(i) / 5.0
				_box(Vector3(sin(a) * 0.12, 1.9, cos(a) * 0.12), Vector3(0.035, 0.09, 0.035), accent, true)
		"horns":
			for side in [-1.0, 1.0]:
				var horn := _cylinder(Vector3(side * 0.14, 1.8, 0), 0.035, 0.24, accent, neon != "none")
				horn.rotation.z = -side * 0.5


func _top(shape: String, main: Color, accent: Color, neon: String) -> void:
	match shape:
		"armor":
			_box(Vector3(0, 1.3, 0.02), Vector3(0.46, 0.52, 0.3), main)
			_box(Vector3(0, 1.38, 0.18), Vector3(0.3, 0.3, 0.04), accent, neon != "none")
			for side in [-1.0, 1.0]:
				_sphere(Vector3(side * 0.3, 1.5, 0), 0.13, main)
		"coat", "cape":
			_box(Vector3(0, 1.32, 0), Vector3(0.44, 0.5, 0.28), main)
			var skirt := _box(Vector3(0, 0.78, -0.17), Vector3(0.48, 0.85, 0.05), main)
			skirt.rotation.x = 0.12
			_box(Vector3(0, 1.52, -0.15), Vector3(0.4, 0.06, 0.06), accent, neon != "none")
		"hoodie":
			_box(Vector3(0, 1.3, 0), Vector3(0.45, 0.52, 0.29), main)
			_box(Vector3(0, 1.16, 0.16), Vector3(0.26, 0.14, 0.03), accent)
		"shirt":
			_box(Vector3(0, 1.32, 0), Vector3(0.42, 0.46, 0.26), main)
			_box(Vector3(0, 1.36, 0.14), Vector3(0.12, 0.2, 0.02), accent, neon != "none")
		_:  # jacket
			_box(Vector3(0, 1.3, 0), Vector3(0.45, 0.52, 0.29), main)
			_box(Vector3(0, 1.3, 0.15), Vector3(0.05, 0.5, 0.02), accent, neon != "none")
	if neon == "glow":
		_box(Vector3(0, 1.06, 0.16), Vector3(0.4, 0.03, 0.02), accent, true)


func _pants(shape: String, main: Color, accent: Color) -> void:
	var dark := main.darkened(0.35)
	match shape:
		"shorts":
			for side in [-1.0, 1.0]:
				_box(Vector3(side * 0.12, 0.82, 0), Vector3(0.19, 0.34, 0.21), dark)
		"armored":
			for side in [-1.0, 1.0]:
				_box(Vector3(side * 0.12, 0.55, 0), Vector3(0.2, 0.85, 0.22), dark)
				_sphere(Vector3(side * 0.12, 0.55, 0.1), 0.1, accent)
		"camo":
			for side in [-1.0, 1.0]:
				_box(Vector3(side * 0.12, 0.55, 0), Vector3(0.19, 0.85, 0.21), dark)
				_box(Vector3(side * 0.12, 0.68, 0.11), Vector3(0.12, 0.16, 0.02), accent.darkened(0.3))
		_:  # tactical
			for side in [-1.0, 1.0]:
				_box(Vector3(side * 0.12, 0.55, 0), Vector3(0.19, 0.85, 0.21), dark)


func _shoes(shape: String, main: Color, accent: Color, neon: String) -> void:
	for side in [-1.0, 1.0]:
		match shape:
			"sneakers":
				_box(Vector3(side * 0.12, 0.06, 0.05), Vector3(0.15, 0.11, 0.3), accent)
			"high":
				_box(Vector3(side * 0.12, 0.14, 0.03), Vector3(0.16, 0.28, 0.3), main.darkened(0.2))
			"neon":
				_box(Vector3(side * 0.12, 0.07, 0.05), Vector3(0.16, 0.13, 0.31), main)
				_box(Vector3(side * 0.12, 0.02, 0.05), Vector3(0.17, 0.03, 0.32), accent, true)
			_:  # boots
				_box(Vector3(side * 0.12, 0.09, 0.04), Vector3(0.16, 0.18, 0.3), main.darkened(0.45))
		if neon == "glow":
			_box(Vector3(side * 0.12, 0.16, 0.12), Vector3(0.17, 0.025, 0.1), accent, true)


func _gloves(shape: String, main: Color, accent: Color, neon: String) -> void:
	if shape == "none":
		return
	for side in [-1.0, 1.0]:
		# Hands rest near the hips holding the weapon; cuffs read at range.
		var c := accent if shape == "neon" else main.darkened(0.25)
		_sphere(Vector3(side * 0.34, 1.02, 0.08), 0.085, c, shape == "neon" or neon == "glow")
		if shape == "armored":
			_box(Vector3(side * 0.36, 1.22, 0.04), Vector3(0.13, 0.3, 0.15), main)


func _backpack(shape: String, main: Color, accent: Color, neon: String) -> void:
	match shape:
		"pack":
			_box(Vector3(0, 1.3, -0.24), Vector3(0.34, 0.44, 0.16), main.darkened(0.15))
			_box(Vector3(0, 1.42, -0.33), Vector3(0.2, 0.12, 0.03), accent, neon != "none")
		"jetpack":
			for side in [-1.0, 1.0]:
				_cylinder(Vector3(side * 0.13, 1.32, -0.26), 0.09, 0.5, main)
				_cylinder(Vector3(side * 0.13, 1.02, -0.26), 0.06, 0.12, accent, true)
		"tank":
			_cylinder(Vector3(0, 1.32, -0.27), 0.15, 0.55, main)
			_box(Vector3(0, 1.32, -0.43), Vector3(0.06, 0.4, 0.02), accent, neon != "none")
		"wings":
			for side in [-1.0, 1.0]:
				var wing := _box(Vector3(side * 0.42, 1.45, -0.2), Vector3(0.62, 0.34, 0.04),
						accent, neon != "none")
				wing.rotation.z = side * 0.45
				wing.rotation.y = -side * 0.35
				var tip := _box(Vector3(side * 0.72, 1.68, -0.28), Vector3(0.4, 0.2, 0.035),
						main, neon == "glow")
				tip.rotation.z = side * 0.7
				tip.rotation.y = -side * 0.35


# --- Shape helpers ---

func _mat(color: Color, glow: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.55
	if glow:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 1.6
	return mat


func _add(mesh: Mesh, pos: Vector3, color: Color, glow: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(color, glow)
	mi.position = pos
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
	mesh.radial_segments = 14
	mesh.rings = 8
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
