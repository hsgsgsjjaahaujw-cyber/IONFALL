extends Node3D
## Main-menu backdrop (MX1 phase 5): a code-built violet future city —
## towers with lit windows, a glowing energy ring, a light waterfall and
## a big moon — with the player's own character standing hero-style in
## the middle wearing their saved wardrobe look, and a few dressed bots
## running laps behind. Presentation only; rebuilt look on profile change.

const RUNNERS := 4

var _camera := Camera3D.new()
var _hero: PlayerVisual
var _runners: Array[PlayerVisual] = []
var _blobs := BlobShadows.new()
var _ring: MeshInstance3D
var _time: float = 0.0


func _ready() -> void:
	_build_city()
	_camera.fov = 55.0
	_camera.position = Vector3(0.0, 2.1, 7.2)
	_camera.look_at(Vector3(0.0, 1.35, 0.0))
	_camera.current = true
	add_child(_camera)
	_build_hero()
	for i in RUNNERS:
		var v := PlayerVisual.new()
		add_child(v)
		v.setup("", true, PlayerVisual.BOT_COLORS[i % PlayerVisual.BOT_COLORS.size()], i, "",
				false, Wardrobe.bot_look(100 + i, Profile.data.wardrobe()))
		v.hide_nameplate()
		_runners.append(v)
	_blobs.floor_at_feet = true
	add_child(_blobs)
	Profile.changed.connect(_build_hero)
	_time = randf() * 100.0
	_process(0.0)


## The player's character in their current suit + wardrobe look, idle on
## a glowing podium. Rebuilt whenever the profile changes (shop/wardrobe).
func _build_hero() -> void:
	if _hero != null:
		_hero.queue_free()
	_hero = PlayerVisual.new()
	add_child(_hero)
	var style: String = CharacterRig.SELECTABLE[MatchConfig.profile_character()]
	var color := PlayerVisual.color_for(0, MatchConfig.profile_color())
	_hero.setup("", false, color, 0, style, MatchConfig.profile_color() >= 16,
			Profile.data.wardrobe())
	_hero.hide_nameplate()
	_hero.position = Vector3(0.0, 0.12, 0.0)
	_hero.rig.set_weapon(Loadouts.PRIMARIES[MatchConfig.profile_primary()].id)


func _process(delta: float) -> void:
	_time += delta
	# Slow hero turntable sway, never fully turning away.
	if _hero != null:
		_hero.rotation.y = sin(_time * 0.35) * 0.45
		var idle := PlayerSimState.new()
		idle.position = _hero.position
		idle.alive = true
		idle.move_state = PlayerSimState.Move.GROUND
		_hero.update_from(null, idle, 1.0, _time)
		_hero.position = Vector3(0.0, 0.12, 0.0)
		_hero.rotation.y = sin(_time * 0.35) * 0.45
	if _ring != null:
		_ring.rotation.z = _time * 0.08
	# Dressed bots lap the plaza behind the hero.
	for i in _runners.size():
		var dir := 1.0 if i % 2 == 0 else -1.0
		var r := 5.5 + 1.3 * i
		var w := 4.5 / r * dir
		var t := _time * w + i * 1.7
		var s := PlayerSimState.new()
		s.position = Vector3(cos(t) * r, 0.0, -2.5 + sin(t) * r * 0.45)
		s.velocity = Vector3(-sin(t) * r, 0.0, cos(t) * r * 0.45) * w
		s.yaw = atan2(s.velocity.x, s.velocity.z) + PI
		s.move_state = PlayerSimState.Move.GROUND
		s.alive = true
		_runners[i].update_from(null, s, 1.0, _time)
	if _blobs.visible:
		var feet := PackedVector3Array()
		for v in _runners:
			feet.append(v.global_position)
		feet.append(_hero.global_position)
		_blobs.show_at(feet)


# --- The violet future city, all code-built boxes and emissives ---

func _mat(color: Color, glow: float = 0.0, alpha: float = 1.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color, alpha)
	mat.roughness = 0.6
	if alpha < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = glow
	return mat


func _box(pos: Vector3, size: Vector3, color: Color, glow: float = 0.0,
		alpha: float = 1.0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(color, glow, alpha)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _build_city() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.05, 0.03, 0.13)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.45, 0.38, 0.7)
	env.environment.ambient_light_energy = 0.85
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment.glow_enabled = true
	add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40, 30, 0)
	key.light_energy = 1.1
	key.light_color = Color(0.9, 0.85, 1.0)
	add_child(key)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-2.5, 3.0, -2.0)
	rim.light_color = Color(0.62, 0.3, 1.0)
	rim.light_energy = 3.0
	rim.omni_range = 12.0
	add_child(rim)
	var gold := OmniLight3D.new()
	gold.position = Vector3(3.0, 1.2, 3.0)
	gold.light_color = Color(1.0, 0.75, 0.3)
	gold.light_energy = 1.2
	gold.omni_range = 9.0
	add_child(gold)

	# Plaza floor and the hero's glowing podium.
	_box(Vector3(0, -0.11, -4), Vector3(46, 0.2, 34), Color(0.1, 0.07, 0.2))
	var podium := CylinderMesh.new()
	podium.top_radius = 1.15
	podium.bottom_radius = 1.35
	podium.height = 0.24
	podium.radial_segments = 28
	var podium_mi := MeshInstance3D.new()
	podium_mi.mesh = podium
	podium_mi.material_override = _mat(Color(0.16, 0.1, 0.3))
	podium_mi.position = Vector3(0, 0.0, 0)
	add_child(podium_mi)
	var trim := TorusMesh.new()
	trim.inner_radius = 1.12
	trim.outer_radius = 1.2
	trim.rings = 36
	trim.ring_segments = 6
	var trim_mi := MeshInstance3D.new()
	trim_mi.mesh = trim
	trim_mi.material_override = _mat(Color(0.62, 0.3, 1.0), 2.2)
	trim_mi.position = Vector3(0, 0.13, 0)
	trim_mi.rotation.x = PI / 2.0
	add_child(trim_mi)

	# Towers: two rows of dark violet slabs with lit windows, taller and
	# hazier at the back. Deterministic pseudo-random from the index.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	for row in 2:
		var z := -11.0 - row * 7.0
		for i in 13:
			var x := -21.0 + i * 3.5 + rng.randf_range(-0.7, 0.7)
			if absf(x) < 3.2 and row == 0:
				continue  # keep the hero's backdrop open
			var h := rng.randf_range(4.0, 10.0) + row * 4.0
			var w := rng.randf_range(1.8, 3.0)
			var tone := Color(0.09, 0.06, 0.18).lerp(Color(0.2, 0.13, 0.38), rng.randf())
			_box(Vector3(x, h * 0.5, z + rng.randf_range(-1.0, 1.0)), Vector3(w, h, w), tone)
			# Lit windows: a few emissive strips per tower.
			for win in 4:
				var wy := rng.randf_range(1.0, h - 0.6)
				var wc: Color = [Color(0.62, 0.3, 1.0), Color(1.0, 0.75, 0.3),
						Color(0.3, 0.85, 1.0)][rng.randi_range(0, 2)]
				_box(Vector3(x + rng.randf_range(-w * 0.3, w * 0.3), wy, z + w * 0.51),
						Vector3(0.22, 0.3, 0.03), wc, 1.8)
			# Antenna beacon on the tallest.
			if h > 11.0:
				_box(Vector3(x, h + 0.5, z), Vector3(0.06, 1.0, 0.06), Color(0.3, 0.25, 0.5))
				_box(Vector3(x, h + 1.05, z), Vector3(0.14, 0.14, 0.14), Color(1.0, 0.3, 0.4), 2.5)

	# Central spire behind the hero, with the energy ring around it and a
	# light waterfall pouring from its base.
	_box(Vector3(0, 6.5, -16), Vector3(2.2, 13.0, 2.2), Color(0.13, 0.09, 0.28))
	_box(Vector3(0, 13.8, -16), Vector3(0.5, 2.6, 0.5), Color(0.62, 0.3, 1.0), 2.0)
	_box(Vector3(0, 8.0, -14.85), Vector3(0.35, 9.0, 0.06), Color(0.75, 0.45, 1.0), 2.4)
	var ring := TorusMesh.new()
	ring.inner_radius = 3.4
	ring.outer_radius = 3.62
	ring.rings = 48
	ring.ring_segments = 8
	_ring = MeshInstance3D.new()
	_ring.mesh = ring
	_ring.material_override = _mat(Color(0.62, 0.3, 1.0), 2.6)
	_ring.position = Vector3(0, 10.5, -16)
	add_child(_ring)
	_box(Vector3(0, 2.2, -13.5), Vector3(1.6, 4.4, 0.08), Color(0.45, 0.75, 1.0), 0.0, 0.4)

	# The big moon.
	var moon := SphereMesh.new()
	moon.radius = 3.4
	moon.height = 6.8
	moon.radial_segments = 28
	moon.rings = 16
	var moon_mi := MeshInstance3D.new()
	moon_mi.mesh = moon
	moon_mi.material_override = _mat(Color(0.92, 0.88, 1.0), 0.85)
	moon_mi.position = Vector3(9.5, 11.5, -26)
	add_child(moon_mi)
	# Stars: tiny emissive points high up.
	for i in 60:
		_box(Vector3(rng.randf_range(-24.0, 24.0), rng.randf_range(8.0, 18.0), -27.0),
				Vector3(0.07, 0.07, 0.07), Color(0.9, 0.9, 1.0), 1.6)
	# Hover lights drifting over the city (static, glow does the work).
	for i in 5:
		_box(Vector3(-14.0 + i * 7.0, 6.5 + (i % 3), -13.0 - (i % 2) * 3.0),
				Vector3(0.9, 0.16, 0.4), Color(0.3, 0.85, 1.0), 2.0)
