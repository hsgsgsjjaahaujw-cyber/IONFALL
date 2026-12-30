class_name CityLayout
extends RefCounted
## Map 4, "War City" (MX1): a military city block built entirely from code
## (no baked lightmap, no kit assets): streets and a central plaza, one-storey
## barracks with climbable roofs, taller corner blocks, watch towers,
## sandbag trenches and weapon crates. Gameplay collision and presentation
## meshes are generated from this one layout so they can never disagree.
##
## Layout (top view, -Z is north; mirror-symmetric in X and Z): a central
## plaza with a monument platform, an east-west avenue between the two flag
## bases and a north-south avenue crossing it. Each quadrant holds a
## roof-accessible barracks block, a tall corner block and a watch tower
## over the plaza corner. Floor top is y = 0; play area 64 x 48 m.

enum Kind { FLOOR, ROAD, WALL, BUILDING, BUILDING_TALL, ROOF, RAMP, SANDBAG,
		CRATE, PILLAR, TOWER, TRIM, WINDOW }

const HALF_X := 32.0
const HALF_Z := 24.0
const ROOF := 4.0  ## barracks roof / watch tower deck height
const SLOPE := 26.565  ## atan(4 / 8): roof and tower ramps
const RAMP_SHIFT := 0.1118  ## centre shift of a 0.5 m ramp box (see Foundry)
const MONUMENT := 1.2  ## central platform height
const MONUMENT_SLOPE := 16.7  ## atan(1.2 / 4)


static func has_collision(kind: int) -> bool:
	return kind not in [Kind.ROAD, Kind.TRIM, Kind.WINDOW]


## Each box: [kind, centre, size, rotation (Euler degrees)].
static func boxes() -> Array:
	var out := [
		[Kind.FLOOR, Vector3(0, -0.5, 0), Vector3(68, 1, 52), Vector3.ZERO],
		# Streets and plaza (visual only, over the floor).
		[Kind.ROAD, Vector3(0, 0.02, 0), Vector3(64, 0.04, 9), Vector3.ZERO],
		[Kind.ROAD, Vector3(0, 0.02, 0), Vector3(9, 0.04, 48), Vector3.ZERO],
		[Kind.ROAD, Vector3(0, 0.015, 0), Vector3(19, 0.03, 19), Vector3.ZERO],
		# Central monument platform with a ramp on every side.
		[Kind.ROOF, Vector3(0, MONUMENT * 0.5, 0), Vector3(7, MONUMENT, 7), Vector3.ZERO],
		[Kind.CRATE, Vector3(0, MONUMENT + 0.5, 0), Vector3(1.6, 1.0, 1.6), Vector3.ZERO],
		[Kind.TRIM, Vector3(0, MONUMENT + 1.02, 0), Vector3(1.7, 0.06, 1.7), Vector3.ZERO],
	]
	for s in [-1.0, 1.0]:
		# Monument ramps (descending away from the centre).
		out.append([Kind.RAMP, Vector3(5.5 * s - 0.06 * s, 0.41, 0), Vector3(4.18, 0.4, 3),
				Vector3(0, 0, -MONUMENT_SLOPE * s)])
		out.append([Kind.RAMP, Vector3(0, 0.41, 5.5 * s - 0.06 * s), Vector3(3, 0.4, 4.18),
				Vector3(MONUMENT_SLOPE * s, 0, 0)])
		# Perimeter: tall facades so the city reads as built-up.
		out.append([Kind.WALL, Vector3((HALF_X + 0.5) * s, 5, 0), Vector3(1, 10, 52), Vector3.ZERO])
		out.append([Kind.WALL, Vector3(0, 5, (HALF_Z + 0.5) * s), Vector3(68, 10, 1), Vector3.ZERO])
		# Flag-base sandbag arcs at both ends of the avenue.
		out.append([Kind.SANDBAG, Vector3(28.5 * s, 0.55, 0), Vector3(0.8, 1.1, 5), Vector3.ZERO])
		out.append([Kind.SANDBAG, Vector3(26 * s, 0.55, 3.2), Vector3(4, 1.1, 0.8), Vector3.ZERO])
		out.append([Kind.SANDBAG, Vector3(26 * s, 0.55, -3.2), Vector3(4, 1.1, 0.8), Vector3.ZERO])
		out.append([Kind.CRATE, Vector3(29.5 * s, 0.6, 5.5), Vector3(1.2, 1.2, 1.2), Vector3.ZERO])
		out.append([Kind.CRATE, Vector3(29.5 * s, 0.6, -5.5), Vector3(1.2, 1.2, 1.2), Vector3.ZERO])
		# Avenue trenches and crate stacks.
		out.append([Kind.SANDBAG, Vector3(18.5 * s, 0.55, 2.6), Vector3(4.5, 1.1, 0.8), Vector3.ZERO])
		out.append([Kind.SANDBAG, Vector3(18.5 * s, 0.55, -2.6), Vector3(4.5, 1.1, 0.8), Vector3.ZERO])
		out.append([Kind.CRATE, Vector3(20 * s, 0.6, 0), Vector3(1.2, 1.2, 1.2), Vector3.ZERO])
		out.append([Kind.CRATE, Vector3(20 * s, 1.8, 0), Vector3(1.2, 1.2, 1.2), Vector3.ZERO])
		out.append([Kind.SANDBAG, Vector3(2.6, 0.55, 17 * s), Vector3(0.8, 1.1, 4.5), Vector3.ZERO])
		out.append([Kind.SANDBAG, Vector3(-2.6, 0.55, 17 * s), Vector3(0.8, 1.1, 4.5), Vector3.ZERO])
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_quadrant(out, sx, sz)
	# Road markings: centre dashes on both avenues (visual only).
	for i in range(-7, 8):
		if i != 0:
			out.append([Kind.TRIM, Vector3(i * 4.0, 0.045, 0), Vector3(1.8, 0.02, 0.22), Vector3.ZERO])
			out.append([Kind.TRIM, Vector3(0, 0.045, i * 3.0), Vector3(0.22, 0.02, 1.4), Vector3.ZERO])
	return out


## One quadrant: barracks (roof at ROOF, ramp from the avenue side), a tall
## corner block, a watch tower over the plaza corner, trenches and crates.
static func _quadrant(out: Array, sx: float, sz: float) -> void:
	# Barracks block: solid, flat roof with parapets and rooftop crates.
	var bx := 12.5 * sx
	var bz := 16.0 * sz
	out.append([Kind.BUILDING, Vector3(bx, ROOF * 0.5, bz), Vector3(7, ROOF, 7), Vector3.ZERO])
	out.append([Kind.ROOF, Vector3(bx, ROOF + 0.1, bz), Vector3(7.4, 0.2, 7.4), Vector3.ZERO])
	for e in [-1.0, 1.0]:
		out.append([Kind.SANDBAG, Vector3(bx + 3.4 * e, ROOF + 0.65, bz), Vector3(0.4, 0.9, 7), Vector3.ZERO])
	# Parapet on the far side only: the avenue side is the ramp entry.
	out.append([Kind.SANDBAG, Vector3(bx, ROOF + 0.65, bz + 3.4 * sz), Vector3(7, 0.9, 0.4), Vector3.ZERO])
	out.append([Kind.CRATE, Vector3(bx - 2.2 * sx, ROOF + 0.8, bz + 2.2 * sz),
			Vector3(1.2, 1.2, 1.2), Vector3.ZERO])
	# Roof ramp: foot on the street south/north of the block, top at its
	# face. Offset toward the outer corner so its inner side is clear of
	# the watch-tower ramp: jumping on from that side must not start
	# underneath the tower ramp.
	out.append([Kind.RAMP, Vector3(bx + 1.5 * sx, 1.776, (8.5 - RAMP_SHIFT) * sz), Vector3(3, 0.5, 8.944),
			Vector3(-SLOPE * sz, 0, 0)])
	# Windows and a door on the avenue-facing facade (visual only).
	for w in [-2.2, 0.0, 2.2]:
		out.append([Kind.WINDOW, Vector3(bx + w, 2.6, bz - 3.53 * sz), Vector3(1.1, 1.2, 0.06), Vector3.ZERO])
	out.append([Kind.WINDOW, Vector3(bx, 1.1, bz - 3.53 * sz), Vector3(1.2, 2.2, 0.06), Vector3.ZERO])
	# Tall corner block with a stepped top (no roof access: skyline + cover).
	var cx := 24.0 * sx
	var cz := 16.0 * sz
	out.append([Kind.BUILDING_TALL, Vector3(cx, 3.5, cz), Vector3(10, 7, 10), Vector3.ZERO])
	out.append([Kind.BUILDING_TALL, Vector3(cx, 8.0, cz), Vector3(7, 2, 7), Vector3.ZERO])
	out.append([Kind.ROOF, Vector3(cx, 9.1, cz), Vector3(7.4, 0.2, 7.4), Vector3.ZERO])
	for floor_i in 3:
		for w in [-3.0, 0.0, 3.0]:
			out.append([Kind.WINDOW, Vector3(cx + w, 1.8 + floor_i * 2.2, cz - 5.03 * sz),
					Vector3(1.2, 1.3, 0.06), Vector3.ZERO])
			out.append([Kind.WINDOW, Vector3(cx - 5.03 * sx, 1.8 + floor_i * 2.2, cz + w),
					Vector3(0.06, 1.3, 1.2), Vector3.ZERO])
	# Watch tower over the plaza corner: legs, deck at ROOF, parapets, ramp
	# down into the east-west avenue.
	var tx := 9.5 * sx
	var tz := 9.5 * sz
	for lx in [-1.4, 1.4]:
		for lz in [-1.4, 1.4]:
			out.append([Kind.PILLAR, Vector3(tx + lx, ROOF * 0.5, tz + lz),
					Vector3(0.45, ROOF, 0.45), Vector3.ZERO])
	out.append([Kind.TOWER, Vector3(tx, ROOF - 0.15, tz), Vector3(3.6, 0.3, 3.6), Vector3.ZERO])
	for e in [-1.0, 1.0]:
		out.append([Kind.SANDBAG, Vector3(tx + 1.65 * e, ROOF + 0.45, tz), Vector3(0.3, 0.9, 3.6), Vector3.ZERO])
	# Far parapet only: the avenue side is the ramp entry.
	out.append([Kind.SANDBAG, Vector3(tx, ROOF + 0.45, tz + 1.65 * sz), Vector3(3.6, 0.9, 0.3), Vector3.ZERO])
	out.append([Kind.CRATE, Vector3(tx - 1.0 * sx, ROOF + 0.6, tz + 1.0 * sz),
			Vector3(1.2, 1.2, 1.2), Vector3.ZERO])
	# Ramp foot at z = 0.2*sz in the avenue, top edge at the deck (z 7.7*sz).
	out.append([Kind.RAMP, Vector3(tx, 1.776, (3.95 - RAMP_SHIFT) * sz), Vector3(2.6, 0.5, 8.944),
			Vector3(-SLOPE * sz, 0, 0)])
	# Plaza-corner trench (L of sandbags) and street crates.
	out.append([Kind.SANDBAG, Vector3(6.5 * sx, 0.55, 6.5 * sz), Vector3(3.6, 1.1, 0.8), Vector3.ZERO])
	out.append([Kind.SANDBAG, Vector3(6.5 * sx, 0.55, 8.6 * sz), Vector3(0.8, 1.1, 3.4), Vector3.ZERO])
	out.append([Kind.CRATE, Vector3(17.5 * sx, 0.6, 8.5 * sz), Vector3(1.2, 1.2, 1.2), Vector3.ZERO])
	out.append([Kind.CRATE, Vector3(17.5 * sx, 0.6, 10.0 * sz), Vector3(1.2, 1.2, 1.2), Vector3.ZERO])
	out.append([Kind.CRATE, Vector3(17.5 * sx, 1.8, 9.25 * sz), Vector3(1.2, 1.2, 1.2), Vector3.ZERO])
	out.append([Kind.SANDBAG, Vector3(12.5 * sx, 0.55, 21.5 * sz), Vector3(5, 1.1, 0.8), Vector3.ZERO])


## Spawn points facing the centre: flag bases, avenues, barracks roofs and
## watch towers.
static func spawn_points() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for sx in [-1.0, 1.0]:
		for p in [Vector3(26 * sx, 0.05, 0), Vector3(23 * sx, 0.05, 6), Vector3(23 * sx, 0.05, -6),
				Vector3(14 * sx, 0.05, 0)]:
			out.append(Transform3D(Basis(Vector3.UP, atan2(p.x, p.z)), p))
		for sz in [-1.0, 1.0]:
			for p in [Vector3(12.5 * sx, ROOF + 0.25, 16 * sz), Vector3(9.5 * sx, ROOF + 0.05, 9.5 * sz),
					Vector3(6 * sx, 0.05, 20 * sz)]:
				out.append(Transform3D(Basis(Vector3.UP, atan2(p.x, p.z)), p))
	return out


## Pickup spots: the Rail Sniper on the monument, the RPG and shotgun at
## the avenue ends, AKM/MP5 on the barracks roofs, M249/M416 in the watch
## towers, pistols by the street crates, grenades in the trenches: every
## gun in the game is in a crate here. Every spot sits on a weapon crate
## (PickupVisuals draws the crate).
static func pickup_spots() -> Array:
	var out := [
		{"weapon": &"rail_sniper", "position": Vector3(2.2, MONUMENT, 0), "respawn_ticks": 7200},
		{"weapon": &"arc_launcher", "position": Vector3(0, 0, 20), "respawn_ticks": 5400},
		{"weapon": &"scatter_gun", "position": Vector3(0, 0, -20), "respawn_ticks": 3600},
	]
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			out.append({"weapon": &"burst_rifle" if sx * sz > 0.0 else &"flux_smg",
					"position": Vector3(12.5 * sx, ROOF + 0.2, 16 * sz), "respawn_ticks": 3600})
			out.append({"weapon": &"lmg" if sx * sz > 0.0 else &"pulse_rifle",
					"position": Vector3(9.5 * sx, ROOF, 9.5 * sz), "respawn_ticks": 3600})
			out.append({"weapon": &"mag_pistol",
					"position": Vector3(17.5 * sx, 0, 12 * sz), "respawn_ticks": 2400})
			out.append({"weapon": &"grenade", "position": Vector3(6.5 * sx, 0, 5.2 * sz),
					"respawn_ticks": 1200})
		out.append({"weapon": &"grenade", "position": Vector3(17 * sx, 0, 0), "respawn_ticks": 1200})
	return out


## No jump pads: ramps and mantles reach every roof.
static func jump_pads() -> Array:
	return []


## Capture-the-flag bases (west team 0, east team 1): avenue ends, inside
## the sandbag arcs.
static func flag_bases() -> Array:
	return [Vector3(-26, 0, 0), Vector3(26, 0, 0)]
