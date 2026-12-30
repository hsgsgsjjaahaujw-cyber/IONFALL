extends Node3D
## Gameplay half of Village: world collision and spawn points only.
## The dedicated server loads just this scene (PLAN §3.1).


func _ready() -> void:
	var body := StaticBody3D.new()
	body.name = "World"
	body.collision_layer = Sim.LAYER_WORLD
	body.collision_mask = 0
	add_child(body)
	for b in VillageLayout.boxes():
		if not VillageLayout.has_collision(b[0]):
			continue
		var shape := BoxShape3D.new()
		shape.size = b[2]
		var cs := CollisionShape3D.new()
		cs.shape = shape
		var rot: Vector3 = b[3]
		cs.transform = Transform3D(Basis.from_euler(rot * (PI / 180.0)), b[1])
		body.add_child(cs)
	for c in VillageLayout.cylinders():
		if not VillageLayout.has_collision(c[0]):
			continue
		var shape := CylinderShape3D.new()
		shape.radius = maxf(c[2], c[3])
		shape.height = c[4]
		var cs := CollisionShape3D.new()
		cs.shape = shape
		var rot: Vector3 = c[5]
		cs.transform = Transform3D(Basis.from_euler(rot * (PI / 180.0)), c[1])
		body.add_child(cs)


func spawn_points() -> Array[Transform3D]:
	return VillageLayout.spawn_points()


func pickup_spots() -> Array:
	return VillageLayout.pickup_spots()


func flag_bases() -> Array:
	return VillageLayout.flag_bases()


func jump_pads() -> Array:
	return VillageLayout.jump_pads()
