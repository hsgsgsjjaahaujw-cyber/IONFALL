class_name MenuBackdrop
extends Node3D
## Main-menu backdrop (MX1): generated violet war-city art with NO
## character in it (ui/art/lobby_bg.b64, decoded at runtime) on a
## backdrop plane. The only hero on screen is the player's own 3D
## character standing centre-stage on the podium wearing the suit and
## wardrobe look they chose, rebuilt whenever the profile changes
## (outfit/wardrobe/weapon picks all save through Profile.changed),
## with a few dressed bots running laps behind.
## The player can turn the hero a full circle (drag on the hero area
## or the rotate buttons, wired in main_menu); the idle sway fades out
## once they do, so the character stays where they left it, and the
## chosen skin is untouched — rotation is presentation only.
## Presentation only.

const RUNNERS := 4

var _camera := Camera3D.new()
## The hero and the background runners are the human character now
## (HumanCharacter, Idle/Run animations); the rig robot remains only
## as a fallback if the shipped model cannot load.
var _hero: Node3D
var _runners: Array[Node3D] = []
var _blobs := BlobShadows.new()
var _time: float = 0.0
## Player-chosen hero facing (radians about Y) and how much of the idle
## sway is mixed in: 1 at rest, fading to 0 after a manual turn.
var _hero_yaw: float = 0.0
var _sway_amount: float = 1.0
var _sway_target: float = 1.0


## Turn the hero by `delta_yaw` radians (drag / rotate buttons). The
## sway fades out so the character holds the new facing for inspection.
func rotate_hero(delta_yaw: float) -> void:
	_hero_yaw = wrapf(_hero_yaw + delta_yaw, -PI, PI)
	_sway_target = 0.0
	if _hero != null:
		_hero.rotation.y = _hero_rotation_y()


## Face the camera again and bring the idle sway back (Home button).
func reset_hero_rotation() -> void:
	_hero_yaw = 0.0
	_sway_target = 1.0
	if _hero != null:
		_hero.rotation.y = _hero_rotation_y()


## The player-chosen facing, without the idle sway.
func hero_yaw() -> float:
	return _hero_yaw


func _hero_rotation_y() -> float:
	return _hero_yaw + sin(_time * 0.35) * 0.45 * _sway_amount


func _ready() -> void:
	_build_city()
	_camera.fov = 55.0
	# Close enough that the player's chosen character reads big and
	# clear in the middle of the lobby, city art behind them.
	_camera.position = Vector3(0.0, 1.8, 6.6)
	_camera.look_at(Vector3(0.0, 1.05, 0.0))
	_camera.current = true
	add_child(_camera)
	_build_hero()
	for i in RUNNERS:
		var look := Wardrobe.bot_look(100 + i, Profile.data.wardrobe())
		# Alternate the two bodies so both show in the lobby.
		look = Wardrobe.with_body(look, "hair" if i % 2 == 0 else "masked")
		var runner: Node3D = HumanCharacter.create(look, "Run")
		if runner == null:
			var v := PlayerVisual.new()
			v.setup("", true,
					PlayerVisual.BOT_COLORS[i % PlayerVisual.BOT_COLORS.size()], i, "",
					false, look)
			v.hide_nameplate()
			runner = v
		add_child(runner)
		_runners.append(runner)
	_blobs.floor_at_feet = true
	add_child(_blobs)
	Profile.changed.connect(_build_hero)
	_time = randf() * 100.0
	_process(0.0)


## The player's human character in their current suit + wardrobe look,
## idling on a glowing podium. Rebuilt whenever the profile changes
## (shop/wardrobe/body pick), so a new suit or body shows at once.
func _build_hero() -> void:
	if _hero != null:
		_hero.queue_free()
	_hero = HumanCharacter.create(Profile.data.wardrobe(), "Idle")
	if _hero == null:
		var v := PlayerVisual.new()
		var style: String = CharacterRig.SELECTABLE[MatchConfig.profile_character()]
		var color := PlayerVisual.color_for(0, MatchConfig.profile_color())
		v.setup("", false, color, 0, style, MatchConfig.profile_color() >= 16,
				Profile.data.wardrobe())
		v.hide_nameplate()
		v.rig.set_weapon(Loadouts.PRIMARIES[MatchConfig.profile_primary()].id)
		_hero = v
	add_child(_hero)
	_hero.position = Vector3(0.0, 0.12, 0.0)
	_hero.scale = Vector3.ONE
	# A rebuilt hero (new skin/wardrobe) keeps the facing the player
	# turned it to instead of snapping back to the camera.
	_hero.rotation.y = _hero_rotation_y()


func _process(delta: float) -> void:
	_time += delta
	_sway_amount = move_toward(_sway_amount, _sway_target, delta * 2.0)
	# Slow hero turntable sway at rest; after a manual turn the sway is
	# gone and the hero holds the facing the player chose.
	if _hero != null:
		_hero.rotation.y = _hero_rotation_y()
		if _hero is PlayerVisual:
			var idle := PlayerSimState.new()
			idle.position = _hero.position
			idle.alive = true
			idle.move_state = PlayerSimState.Move.GROUND
			(_hero as PlayerVisual).update_from(null, idle, 1.0, _time)
			_hero.position = Vector3(0.0, 0.12, 0.0)
			_hero.rotation.y = _hero_rotation_y()
	# Dressed bots lap the plaza behind the hero.
	for i in _runners.size():
		var dir := 1.0 if i % 2 == 0 else -1.0
		var r := 5.5 + 1.3 * i
		var w := 4.5 / r * dir
		var t := _time * w + i * 1.7
		var pos := Vector3(cos(t) * r, 0.0, -2.5 + sin(t) * r * 0.45)
		var vel := Vector3(-sin(t) * r, 0.0, cos(t) * r * 0.45) * w
		if _runners[i] is PlayerVisual:
			var s := PlayerSimState.new()
			s.position = pos
			s.velocity = vel
			s.yaw = atan2(vel.x, vel.z) + PI
			s.move_state = PlayerSimState.Move.GROUND
			s.alive = true
			(_runners[i] as PlayerVisual).update_from(null, s, 1.0, _time)
		else:
			_runners[i].position = pos
			_runners[i].rotation.y = atan2(vel.x, vel.z)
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
	# Front spotlight so the player's suit/wardrobe colours read
	# clearly against the dark city art.
	var spot := SpotLight3D.new()
	spot.position = Vector3(0.0, 3.4, 4.6)
	spot.rotation_degrees = Vector3(-24.0, 0.0, 0.0)
	spot.light_color = Color(1.0, 0.96, 1.0)
	spot.light_energy = 2.4
	spot.spot_range = 9.0
	spot.spot_angle = 26.0
	add_child(spot)

	# Generated city art on a backdrop plane behind the hero, darkened a
	# touch so the lobby UI stays readable over it. Sized to cover the
	# camera frustum (fov 55 at z 7.2) on wide phone aspects.
	var quad := QuadMesh.new()
	quad.size = Vector2(68.0, 38.25)  # 16:9, matching the art
	var art := MeshInstance3D.new()
	art.mesh = quad
	var art_mat := StandardMaterial3D.new()
	art_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	art_mat.albedo_texture = Art.texture("res://ui/art/lobby_bg.b64")
	art_mat.albedo_color = Color(0.82, 0.78, 0.92)
	art.material_override = art_mat
	art.position = Vector3(0.0, 8.0, -21.0)
	art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(art)

	# Dark plaza disc under the podium so the hero and runners ground
	# themselves over the art's platform instead of floating on it.
	var disc := CylinderMesh.new()
	disc.top_radius = 8.5
	disc.bottom_radius = 8.5
	disc.height = 0.1
	disc.radial_segments = 40
	var disc_mi := MeshInstance3D.new()
	disc_mi.mesh = disc
	disc_mi.material_override = _mat(Color(0.07, 0.05, 0.14), 0.0, 0.88)
	disc_mi.position = Vector3(0.0, -0.06, -1.5)
	add_child(disc_mi)

	# The hero's glowing podium.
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
