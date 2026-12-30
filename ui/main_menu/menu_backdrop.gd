extends Node3D
## Main-menu backdrop: War City (the default map) under a slow orbiting
## camera over the plaza, with a few characters running laps. Presentation only.

const RUNNERS := 4
const COLORS := [Color(0.76, 0.66, 0.45), Color(0.38, 0.44, 0.26), Color(0.85, 0.66, 0.25), Color(0.55, 0.14, 0.16)]

var _camera := Camera3D.new()
var _runners: Array[PlayerVisual] = []
var _blobs := BlobShadows.new()
var _time: float = 0.0


func _ready() -> void:
	var station := Maps.presentation(Maps.DEFAULT)  # War City
	add_child(station)
	RenderLayers.light_dynamic_with_baked_lights(station, Settings.video("lights") == true)
	Settings.apply_environment(station)
	for light in station.find_children("*", "DirectionalLight3D", true, false):
		(light as DirectionalLight3D).shadow_enabled = Settings.video("shadows")
	Events.settings_changed.connect(func(section: String, _key: String, _value: Variant) -> void:
		if section == "video" and is_inside_tree():
			Settings.apply_environment(station)
			RenderLayers.light_dynamic_with_baked_lights(station, Settings.video("lights") == true)
			for light in station.find_children("*", "DirectionalLight3D", true, false):
				(light as DirectionalLight3D).shadow_enabled = Settings.video("shadows"))
	_camera.fov = 62.0
	_camera.current = true
	add_child(_camera)
	for i in RUNNERS:
		var v := PlayerVisual.new()
		add_child(v)
		v.setup("", false, COLORS[i % COLORS.size()], i)
		v.hide_nameplate()
		_runners.append(v)
	_blobs.floor_at_feet = true
	add_child(_blobs)
	_time = randf() * 100.0
	_process(0.0)


func _process(delta: float) -> void:
	_time += delta
	# Camera: a slow orbit over the plaza, inside the towers' ring.
	var a := _time * 0.045
	_camera.position = Vector3(sin(a) * 15.0, 9.5 + sin(_time * 0.11) * 0.8, cos(a) * 12.0)
	# Aim right of the monument so it sits beside the menu column.
	var right := Vector3(cos(a), 0.0, -sin(a))
	_camera.look_at(Vector3(0.0, 1.5, 0.0) - right * 5.0)
	# Runners lap the floor ring around the core in both directions.
	for i in _runners.size():
		var dir := 1.0 if i % 2 == 0 else -1.0
		var r := 6.5 + 1.2 * i
		var w := 5.0 / r * dir
		var t := _time * w + i * 1.7
		var s := PlayerSimState.new()
		s.position = Vector3(cos(t) * r, 0.0, sin(t) * r * 0.8)
		s.velocity = Vector3(-sin(t) * r, 0.0, cos(t) * r * 0.8) * w
		s.yaw = atan2(s.velocity.x, s.velocity.z) + PI
		s.move_state = PlayerSimState.Move.GROUND
		s.alive = true
		_runners[i].update_from(null, s, 1.0, _time)
	if _blobs.visible:
		var feet := PackedVector3Array()
		for v in _runners:
			feet.append(v.global_position)
		_blobs.show_at(feet)
