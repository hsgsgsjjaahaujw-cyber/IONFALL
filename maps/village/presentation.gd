extends Node3D
## Visual half of Village (MX1): meshes, golden-hour light and sky
## generated from VillageLayout in code — whitewash, mud brick, teal
## domes, market awnings and palm green under a violet-tinged dusk,
## lit windows, no baked lightmap, no external assets. Clients only.

const Kind := VillageLayout.Kind

var _materials: Dictionary = {}


func _ready() -> void:
	var noise := _noise_texture()
	_materials = {
		Kind.FLOOR: _panel(Color(0.56, 0.46, 0.34), noise, 0.12),  # dusk earth
		Kind.ROAD: _panel(Color(0.42, 0.34, 0.26), noise, 0.25),  # packed dirt street
		Kind.WALL: _panel(Color(0.62, 0.5, 0.36), noise, 0.2),  # mud brick
		Kind.HOUSE: _panel(Color(0.85, 0.8, 0.68), noise, 0.25),  # whitewash
		Kind.HOUSE_TALL: _panel(Color(0.72, 0.6, 0.44), noise, 0.2),  # sand render
		Kind.ROOF: _panel(Color(0.55, 0.47, 0.36), noise, 0.3),
		Kind.RAMP: _panel(Color(0.58, 0.5, 0.38), noise, 0.3),
		Kind.SANDBAG: _panel(Color(0.48, 0.44, 0.3), noise, 0.6),  # olive canvas
		Kind.CRATE: _panel(Color(0.32, 0.36, 0.22), noise, 0.5),  # army green
		Kind.PILLAR: _panel(Color(0.4, 0.3, 0.2), noise, 0.35),  # wood
		Kind.TOWER: _panel(Color(0.78, 0.7, 0.55), noise, 0.22),  # pale stone
		Kind.TRIM: _emissive(Color(0.95, 0.75, 0.3), 1.2),  # MX1 gold
		Kind.WINDOW: _emissive(Color(1.0, 0.7, 0.3), 0.9),  # lit amber windows
		Kind.AWNING: _panel(Color(0.72, 0.25, 0.18), noise, 0.5),  # market red
		Kind.AWNING2: _panel(Color(0.1, 0.45, 0.45), noise, 0.5),  # market teal
		Kind.STALL: _panel(Color(0.5, 0.38, 0.24), noise, 0.4),  # stall wood
		Kind.FIELD: _panel(Color(0.35, 0.45, 0.2), noise, 0.3),  # field green
		Kind.CROP: _panel(Color(0.45, 0.62, 0.22), noise, 0.6),  # crop rows
		Kind.WATER: _emissive(Color(0.12, 0.38, 0.55), 0.35),  # dusk channel
		Kind.PALM_TRUNK: _panel(Color(0.45, 0.35, 0.24), noise, 0.5),
		Kind.PALM_LEAF: _panel(Color(0.2, 0.48, 0.22), noise, 0.5),
		Kind.DOME: _panel(Color(0.1, 0.46, 0.5), noise, 0.25),  # teal dome
		Kind.GOODS: _panel(Color(0.85, 0.5, 0.15), noise, 0.5),  # dates / produce
	}
	for b in VillageLayout.boxes():
		var mesh := BoxMesh.new()
		mesh.size = b[2]
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = _materials[b[0]]
		var rot: Vector3 = b[3]
		mi.transform = Transform3D(Basis.from_euler(rot * (PI / 180.0)), b[1])
		if not VillageLayout.has_collision(b[0]):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		if b[0] in [Kind.HOUSE_TALL, Kind.TOWER] and b[3] == Vector3.ZERO:
			_neon_roofline(b[1], b[2])
	for c in VillageLayout.cylinders():
		var mesh := CylinderMesh.new()
		mesh.bottom_radius = c[2]
		mesh.top_radius = c[3]
		mesh.height = c[4]
		mesh.radial_segments = 20 if c[2] > 2.0 else 12
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = _materials[c[0]]
		var rot: Vector3 = c[5]
		mi.transform = Transform3D(Basis.from_euler(rot * (PI / 180.0)), c[1])
		if not VillageLayout.has_collision(c[0]):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_add_lighting()


## Violet neon strips along a tall house/tower roof edge (visual only).
func _neon_roofline(centre: Vector3, size: Vector3) -> void:
	var mat := _emissive(Color(0.55, 0.3, 1.0), 1.4)
	var y := centre.y + size.y * 0.5 - 0.06
	for side in 4:
		var along_x := side < 2
		var strip := BoxMesh.new()
		strip.size = Vector3(size.x + 0.08, 0.09, 0.09) if along_x \
				else Vector3(0.09, 0.09, size.z + 0.08)
		var mi := MeshInstance3D.new()
		mi.mesh = strip
		mi.material_override = mat
		var off := Vector3.ZERO
		if side == 0:
			off.z = size.z * 0.5
		elif side == 1:
			off.z = -size.z * 0.5
		elif side == 2:
			off.x = size.x * 0.5
		else:
			off.x = -size.x * 0.5
		mi.position = Vector3(centre.x, y, centre.z) + off
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _panel(color: Color, noise: Texture2D, scale: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.albedo_texture = noise
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.roughness = 0.95
	m.metallic = 0.0
	return m


func _emissive(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


## Soft value noise so big flat walls do not read as plastic.
func _noise_texture() -> Texture2D:
	var size := 128
	var img := Image.create(size, size, true, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var cells := []
	for i in 256:
		cells.append(rng.randf_range(0.82, 1.0))
	for y in size:
		for x in size:
			var v: float = cells[(y / 8) * 16 + (x / 8)]
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _add_lighting() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-36.0, -42.0, 0.0)
	sun.light_energy = 1.4
	sun.light_color = Color(1.0, 0.8, 0.58)
	sun.shadow_blur = 1.6
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 130.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.2, 0.16, 0.48)
	sky_mat.sky_horizon_color = Color(0.95, 0.6, 0.4)
	sky_mat.ground_horizon_color = Color(0.5, 0.36, 0.32)
	sky_mat.ground_bottom_color = Color(0.24, 0.16, 0.2)
	sky_mat.sun_angle_max = 25.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.95
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.fog_enabled = true
	env.fog_light_color = Color(0.6, 0.42, 0.48)
	env.fog_density = 0.0035
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
