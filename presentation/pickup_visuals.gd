class_name PickupVisuals
extends Node3D
## Pickups on the floor (PLAN §2.3): each weapon item turns and bobs over a
## military weapon crate and a glowing ring (orange for power weapons, cyan
## otherwise, green for grenades); an empty spot shows its respawn
## countdown. Presentation only:
## fed from SimWorld.items (host) or snapshot item dictionaries (client).

const POWER_COLOR := Color(1.0, 0.6, 0.25)
const WEAPON_COLOR := Color(0.35, 0.9, 1.0)
const GRENADE_COLOR := Color(0.45, 1.0, 0.55)
const LMG_COLOR := Color(1.0, 0.8, 0.25)  ## the M249 crate glows gold
const VOID_COLOR := Color(0.65, 0.3, 1.0)  ## the NX-Ω crate glows violet
const STORM_COLOR := Color(1.0, 0.35, 0.75)  ## the P90 crate glows hot pink

var spots: Array = []  ## the map's pickup spots (SimWorld.pickup_spots)
var _items: Dictionary = {}  ## item id -> Node3D
var _labels: Array[Label3D] = []
var _time: float = 0.0


func _process(delta: float) -> void:
	_time += delta
	for node: Node3D in _items.values():
		var model: Node3D = node.get_child(0)
		model.rotation.y = _time * 1.6
		model.position.y = 0.85 + sin(_time * 2.4 + node.get_index()) * 0.08


## `items`: SimWorld.Item objects or {id, weapon, position} dictionaries;
## `spot_ticks`: ticks until each spot respawns (0 = present).
func sync(items: Array, spot_ticks: PackedInt32Array) -> void:
	var alive := {}
	for it in items:
		var id: int = it.id if it is Dictionary else (it as SimWorld.Item).id
		var weapon: int = it.weapon if it is Dictionary else (it as SimWorld.Item).weapon
		var pos: Vector3 = it.position if it is Dictionary else (it as SimWorld.Item).position
		alive[id] = true
		if not _items.has(id):
			_items[id] = _make(weapon)
		(_items[id] as Node3D).position = pos
	for id in _items.keys():
		if not alive.has(id):
			(_items[id] as Node3D).queue_free()
			_items.erase(id)
	while _labels.size() < spots.size():
		var label := Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 56
		label.outline_size = 10
		label.modulate = Color(1, 1, 1, 0.85)
		label.no_depth_test = false
		add_child(label)
		_labels.append(label)
	for i in spots.size():
		var ticks: int = spot_ticks[i] if i < spot_ticks.size() else 0
		var label := _labels[i]
		label.visible = ticks > 0 and spots[i].weapon != &"grenade"
		if label.visible:
			var secs := ceili(ticks / float(Sim.TICK_RATE))
			label.text = "%d:%02d" % [floori(secs / 60.0), secs % 60]
			label.position = (spots[i].position as Vector3) + Vector3(0, 1.1, 0)


## The middle of `node`'s meshes in its parent's space.
## The glow colour of a pickup of weapon `id` (&"grenade" for grenades).
static func color_of(id: StringName) -> Color:
	if id == &"lmg":
		return LMG_COLOR
	if id == &"void_rifle":
		return VOID_COLOR
	if id == &"storm_pistol":
		return STORM_COLOR
	var data := Weapons.by_id(id) if id != &"grenade" else null
	return GRENADE_COLOR if data == null else (POWER_COLOR if data.is_power_weapon else WEAPON_COLOR)


static func _center(node: Node3D) -> Vector3:
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var xf := node.transform
		var n: Node = mi
		var chain := Transform3D.IDENTITY
		while n != node:
			chain = (n as Node3D).transform * chain
			n = n.get_parent()
		var b := (xf * chain) * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box.get_center() - node.position


func _make(weapon: int) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var data := Weapons.at(weapon)
	var model: Node3D
	if data == null:
		model = WeaponModels.grenade(0.32)
	else:
		model = WeaponModels.instantiate(data.id)
		if model == null:  # no mesh yet (the M249): a code-drawn stand-in
			model = _lmg_model()
		model.scale = Vector3.ONE * 1.85
	# Spin about the model's middle: a pivot with the model centred under it.
	var pivot := Node3D.new()
	root.add_child(pivot)
	pivot.add_child(model)
	model.position = -_center(model)
	var color := color_of(data.id) if data != null else GRENADE_COLOR
	# Weapon crate the item floats over: army-green box, darker lid stripe
	# and a glowing edge in the pickup colour.
	var crate := MeshInstance3D.new()
	var crate_mesh := BoxMesh.new()
	crate_mesh.size = Vector3(1.3, 0.5, 0.85)
	crate.mesh = crate_mesh
	var crate_mat := StandardMaterial3D.new()
	crate_mat.albedo_color = Color(0.3, 0.34, 0.2)
	crate_mat.roughness = 0.9
	crate.material_override = crate_mat
	crate.position.y = 0.25
	root.add_child(crate)
	var lid := MeshInstance3D.new()
	var lid_mesh := BoxMesh.new()
	lid_mesh.size = Vector3(1.36, 0.09, 0.91)
	lid.mesh = lid_mesh
	var lid_mat := StandardMaterial3D.new()
	lid_mat.albedo_color = Color(0.2, 0.23, 0.14)
	lid_mat.roughness = 0.9
	lid.material_override = lid_mat
	lid.position.y = 0.545
	root.add_child(lid)
	var stripe := MeshInstance3D.new()
	var stripe_mesh := BoxMesh.new()
	stripe_mesh.size = Vector3(1.32, 0.09, 0.87)
	stripe.mesh = stripe_mesh
	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stripe_mat.albedo_color = color
	stripe_mat.emission_enabled = true
	stripe_mat.emission = color
	stripe_mat.emission_energy_multiplier = 2.4
	stripe.material_override = stripe_mat
	stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stripe.position.y = 0.4
	root.add_child(stripe)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.58
	torus.outer_radius = 0.7
	torus.rings = 24
	torus.ring_segments = 6
	ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 3.4
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.scale = Vector3(1, 0.3, 1)
	ring.position.y = 0.04
	root.add_child(ring)
	# A thin glow beam over the crate so the spot reads from down the
	# street; unshaded and translucent, no shadow.
	var beam := MeshInstance3D.new()
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.05
	beam_mesh.bottom_radius = 0.09
	beam_mesh.height = 2.4
	beam_mesh.radial_segments = 8
	beam.mesh = beam_mesh
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.albedo_color = Color(color, 0.35)
	beam_mat.emission_enabled = true
	beam_mat.emission = color
	beam_mat.emission_energy_multiplier = 1.8
	beam.material_override = beam_mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position.y = 1.7
	root.add_child(beam)
	# A small light where effect lights are on; phones rely on the emissive
	# ring and glow.
	if Settings.video("lights") == true:
		var light := OmniLight3D.new()
		light.light_color = color
		light.light_energy = 1.1
		light.omni_range = 3.0
		light.position.y = 0.6
		root.add_child(light)
	RenderLayers.mark_dynamic(root)
	return root


## Code-drawn M249 stand-in for the pickup crate until a real mesh exists:
## long receiver and barrel, belt box underneath, bipod at the front.
static func _lmg_model() -> Node3D:
	var root := Node3D.new()
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.16, 0.17, 0.15)
	dark.roughness = 0.6
	dark.metallic = 0.4
	var gold := StandardMaterial3D.new()
	gold.albedo_color = LMG_COLOR
	gold.emission_enabled = true
	gold.emission = LMG_COLOR
	gold.emission_energy_multiplier = 0.8
	# [size, centre, material]: receiver, barrel, stock, belt box, handle.
	var parts := [
		[Vector3(0.55, 0.13, 0.11), Vector3(0, 0, 0), dark],
		[Vector3(0.45, 0.045, 0.045), Vector3(0.48, 0.02, 0), dark],
		[Vector3(0.22, 0.1, 0.08), Vector3(-0.36, -0.03, 0), dark],
		[Vector3(0.24, 0.2, 0.16), Vector3(0.02, -0.16, 0), gold],
		[Vector3(0.2, 0.04, 0.04), Vector3(-0.05, 0.11, 0), dark],
	]
	for part: Array in parts:
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = part[0]
		mi.mesh = mesh
		mi.material_override = part[2]
		mi.position = part[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	for side in [-1.0, 1.0]:  # bipod legs, splayed
		var leg := MeshInstance3D.new()
		var leg_mesh := BoxMesh.new()
		leg_mesh.size = Vector3(0.03, 0.3, 0.03)
		leg.mesh = leg_mesh
		leg.material_override = dark
		leg.position = Vector3(0.42, -0.16, 0.07 * side)
		leg.rotation.x = 0.45 * side
		leg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(leg)
	return root
