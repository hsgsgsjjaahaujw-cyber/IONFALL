class_name VillageLayout
extends RefCounted
## Map 5, "Village" (MX1): an Arab military village built entirely from
## code (no baked lightmap, no kit assets), like War City: whitewashed and
## mud-brick houses with climbable roofs, market stalls with awnings,
## alleys, crop fields and palm trees, sandbag trenches, a crenellated
## perimeter wall with corner towers, and a central plaza whose minaret
## rises from a stepped platform. Gameplay collision and presentation
## meshes are generated from this one layout so they can never disagree.
##
## Layout (top view, -Z is north; mirror-symmetric in X and Z): an
## east-west main street between the two flag bases, a north-south street
## crossing it at the plaza, and a back lane behind the houses. Each
## quadrant holds a roof-accessible house, a taller house, a small north
## house, a watch tower over the plaza corner, two market stalls, a field
## and palms. Floor top is y = 0; play area 72 x 52 m.
##
## Slanted decoration (awnings, palm fronds, domes) is always a
## no-collision kind: a tilted collision box would read as a ramp to the
## ramp tests and to players.

enum Kind { FLOOR, ROAD, WALL, HOUSE, HOUSE_TALL, ROOF, RAMP, SANDBAG,
		CRATE, PILLAR, TOWER, TRIM, WINDOW, AWNING, AWNING2, STALL,
		FIELD, CROP, WATER, PALM_TRUNK, PALM_LEAF, DOME, GOODS }

const HALF_X := 36.0
const HALF_Z := 26.0
const ROOF := 3.8  ## house roof height (slab top)
const DECK := 3.2  ## watch tower deck height
const SLOPE := 26.565  ## atan(1 / 2): house and tower ramps
const RAMP_SHIFT := 0.1118  ## centre shift of a 0.5 m ramp box (see City)
const PLATFORM := 1.2  ## central minaret platform height
const PLATFORM_SLOPE := 16.7  ## atan(1.2 / 4)
## Palm spots in one quadrant (plaza, field, back lane, east lane);
## trunks are cylinders, fronds are boxes, both from this list.
const PALMS := [Vector2(13, 7), Vector2(8.5, 23.5), Vector2(22.5, 21.5),
		Vector2(34.3, 12)]


static func has_collision(kind: int) -> bool:
	return kind not in [Kind.ROAD, Kind.TRIM, Kind.WINDOW, Kind.AWNING,
			Kind.AWNING2, Kind.FIELD, Kind.CROP, Kind.WATER,
			Kind.PALM_LEAF, Kind.DOME, Kind.GOODS]


## Each box: [kind, centre, size, rotation (Euler degrees)].
static func boxes() -> Array:
	var out := [
		[Kind.FLOOR, Vector3(0, -0.5, 0), Vector3(76, 1, 56), Vector3.ZERO],
		# Streets, plaza and back lanes (visual only, over the floor).
		[Kind.ROAD, Vector3(0, 0.02, 0), Vector3(72, 0.04, 8), Vector3.ZERO],
		[Kind.ROAD, Vector3(0, 0.02, 0), Vector3(8, 0.04, 52), Vector3.ZERO],
		[Kind.ROAD, Vector3(0, 0.015, 0), Vector3(24, 0.03, 20), Vector3.ZERO],
		[Kind.ROAD, Vector3(0, 0.02, 19.6), Vector3(72, 0.04, 2.4), Vector3.ZERO],
		[Kind.ROAD, Vector3(0, 0.02, -19.6), Vector3(72, 0.04, 2.4), Vector3.ZERO],
		# Minaret base block on the central platform (the shaft is a
		# cylinder, see cylinders()).
		[Kind.TOWER, Vector3(0, PLATFORM + 0.5, 0), Vector3(3.4, 1.0, 3.4), Vector3.ZERO],
		[Kind.TRIM, Vector3(0, PLATFORM + 1.03, 0), Vector3(3.6, 0.08, 3.6), Vector3.ZERO],
	]
	# Minaret window slits on four sides (visual only).
	for a in [0.0, 90.0, 180.0, 270.0]:
		var dir := Vector3(sin(deg_to_rad(a)), 0, cos(deg_to_rad(a)))
		for wy in [3.6, 6.0, 8.2]:
			out.append([Kind.WINDOW, dir * 1.44 + Vector3(0, wy, 0),
					Vector3(0.35, 0.9, 0.08), Vector3(0, a, 0)])
	# Plaza border stones (visual only).
	for s in [-1.0, 1.0]:
		out.append([Kind.TRIM, Vector3(12 * s, 0.04, 0), Vector3(0.3, 0.03, 20), Vector3.ZERO])
		out.append([Kind.TRIM, Vector3(0, 0.04, 10 * s), Vector3(24, 0.03, 0.3), Vector3.ZERO])
		# Platform ramps (descending away from the centre).
		out.append([Kind.RAMP, Vector3(6.34 * s, 0.41, 0), Vector3(4.18, 0.4, 3),
				Vector3(0, 0, -PLATFORM_SLOPE * s)])
		out.append([Kind.RAMP, Vector3(0, 0.41, 6.34 * s), Vector3(3, 0.4, 4.18),
				Vector3(PLATFORM_SLOPE * s, 0, 0)])
		# Perimeter mud-brick wall with crenellations.
		out.append([Kind.WALL, Vector3((HALF_X + 0.5) * s, 2.75, 0), Vector3(1, 5.5, 54), Vector3.ZERO])
		out.append([Kind.WALL, Vector3(0, 2.75, (HALF_Z + 0.5) * s), Vector3(74, 5.5, 1), Vector3.ZERO])
		for i in range(-7, 8):
			out.append([Kind.WALL, Vector3((HALF_X + 0.5) * s, 5.9, i * 3.6),
					Vector3(1.1, 0.8, 1.4), Vector3.ZERO])
		for i in range(-10, 11):
			out.append([Kind.WALL, Vector3(i * 3.6, 5.9, (HALF_Z + 0.5) * s),
					Vector3(1.4, 0.8, 1.1), Vector3.ZERO])
		# Gate arches on the inner wall faces (visual only, wall behind).
		for g in [-1.0, 1.0]:
			out.append([Kind.TRIM, Vector3((HALF_X - 0.15) * s, 2.0, 2.2 * g),
					Vector3(0.3, 4.0, 0.8), Vector3.ZERO])
			out.append([Kind.TRIM, Vector3(2.2 * g, 2.0, (HALF_Z - 0.15) * s),
					Vector3(0.8, 4.0, 0.3), Vector3.ZERO])
		out.append([Kind.TRIM, Vector3((HALF_X - 0.15) * s, 4.2, 0),
				Vector3(0.3, 0.8, 5.2), Vector3.ZERO])
		out.append([Kind.TRIM, Vector3(0, 4.2, (HALF_Z - 0.15) * s),
				Vector3(5.2, 0.8, 0.3), Vector3.ZERO])
		# Flag-base sandbag arcs at both ends of the main street.
		out.append([Kind.SANDBAG, Vector3(31.8 * s, 0.55, 0), Vector3(0.8, 1.1, 5), Vector3.ZERO])
		out.append([Kind.SANDBAG, Vector3(29 * s, 0.55, 3.2), Vector3(4, 1.1, 0.8), Vector3.ZERO])
		out.append([Kind.SANDBAG, Vector3(29 * s, 0.55, -3.2), Vector3(4, 1.1, 0.8), Vector3.ZERO])
		out.append([Kind.CRATE, Vector3(32.5 * s, 0.6, 5.5), Vector3(1.2, 1.2, 1.2), Vector3.ZERO])
		out.append([Kind.CRATE, Vector3(32.5 * s, 0.6, -5.5), Vector3(1.2, 1.2, 1.2), Vector3.ZERO])
		# Main-street trenches and crate stacks. Kept east of the house
		# ramps so a ramp foot and its edge approaches stay clear.
		out.append([Kind.SANDBAG, Vector3(23 * s, 0.55, 2.6), Vector3(4.5, 1.1, 0.8), Vector3.ZERO])
		out.append([Kind.SANDBAG, Vector3(23 * s, 0.55, -2.6), Vector3(4.5, 1.1, 0.8), Vector3.ZERO])
		out.append([Kind.CRATE, Vector3(27 * s, 0.6, 0), Vector3(1.2, 1.2, 1.2), Vector3.ZERO])
		out.append([Kind.CRATE, Vector3(27 * s, 1.8, 0), Vector3(1.2, 1.2, 1.2), Vector3.ZERO])
		out.append([Kind.SANDBAG, Vector3(2.6, 0.55, 17 * s), Vector3(0.8, 1.1, 4.5), Vector3.ZERO])
		out.append([Kind.SANDBAG, Vector3(-2.6, 0.55, 17 * s), Vector3(0.8, 1.1, 4.5), Vector3.ZERO])
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_quadrant(out, sx, sz)
	# Street centre stones on both streets (visual only).
	for i in range(-8, 9):
		if i != 0:
			out.append([Kind.TRIM, Vector3(i * 4.0, 0.045, 0), Vector3(1.4, 0.02, 0.35), Vector3.ZERO])
	for i in range(-6, 7):
		if i != 0:
			out.append([Kind.TRIM, Vector3(0, 0.045, i * 3.6), Vector3(0.35, 0.02, 1.2), Vector3.ZERO])
	return out


## Each cylinder: [kind, centre, bottom radius, top radius, height,
## rotation (Euler degrees)]. Domes and cones are no-collision kinds;
## solid cylinders (platform, minaret shaft, corner towers, palm trunks,
## wells) collide as plain cylinders.
static func cylinders() -> Array:
	var out := [
		# Central platform and minaret: shaft, balcony, upper shaft,
		# conical cap and gold finial.
		[Kind.TOWER, Vector3(0, PLATFORM * 0.5, 0), 4.4, 4.4, PLATFORM, Vector3.ZERO],
		[Kind.TRIM, Vector3(0, PLATFORM - 0.08, 0), 4.46, 4.46, 0.16, Vector3.ZERO],
		[Kind.TOWER, Vector3(0, 5.7, 0), 1.5, 1.35, 7.0, Vector3.ZERO],
		[Kind.TRIM, Vector3(0, 4.6, 0), 1.56, 1.56, 0.22, Vector3.ZERO],
		[Kind.TRIM, Vector3(0, 7.4, 0), 1.5, 1.5, 0.22, Vector3.ZERO],
		[Kind.TOWER, Vector3(0, 9.35, 0), 2.1, 2.1, 0.35, Vector3.ZERO],
		[Kind.TOWER, Vector3(0, 10.3, 0), 1.0, 0.9, 1.6, Vector3.ZERO],
		[Kind.DOME, Vector3(0, 11.9, 0), 1.55, 0.08, 1.7, Vector3.ZERO],
		[Kind.TRIM, Vector3(0, 13.0, 0), 0.09, 0.09, 0.7, Vector3.ZERO],
	]
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			# Corner towers of the perimeter wall, with conical caps.
			var cx: float = 35.0 * sx
			var cz: float = 25.0 * sz
			out.append([Kind.TOWER, Vector3(cx, 3.75, cz), 2.2, 2.0, 7.5, Vector3.ZERO])
			out.append([Kind.TRIM, Vector3(cx, 7.6, cz), 2.45, 2.45, 0.3, Vector3.ZERO])
			out.append([Kind.DOME, Vector3(cx, 8.55, cz), 2.6, 0.1, 1.7, Vector3.ZERO])
			# House domes (visual only, over the roofs).
			out.append([Kind.DOME, Vector3(19.5 * sx, ROOF + 0.55, 17.3 * sz),
					1.15, 0.12, 1.1, Vector3.ZERO])
			out.append([Kind.DOME, Vector3(28.5 * sx, 9.3, 14.5 * sz),
					1.8, 0.15, 1.6, Vector3.ZERO])
			out.append([Kind.DOME, Vector3(28 * sx, 3.95, 22.75 * sz),
					1.3, 0.12, 1.1, Vector3.ZERO])
			# Well by the field, with water inside the rim.
			out.append([Kind.TOWER, Vector3(6.8 * sx, 0.4, 20.8 * sz),
					0.9, 0.9, 0.8, Vector3.ZERO])
			out.append([Kind.WATER, Vector3(6.8 * sx, 0.72, 20.8 * sz),
					0.72, 0.72, 0.06, Vector3.ZERO])
			# Palm trunks (fronds are boxes, see _quadrant).
			for palm in PALMS:
				out.append([Kind.PALM_TRUNK,
						Vector3(palm.x * sx, 2.3, palm.y * sz), 0.32, 0.2, 4.6,
						Vector3(0, 0, 5 * sx)])
	return out



## One quadrant: roof-accessible house, tall house, small north house,
## watch tower, market stalls, field, lamps, trenches and crates.
static func _quadrant(out: Array, sx: float, sz: float) -> void:
	var awning := Kind.AWNING if sx * sz > 0.0 else Kind.AWNING2
	# House with a climbable roof: solid block, slab, parapets (the street
	# side is left open where the ramp lands), rooftop crate and dome.
	var hx := 16.5 * sx
	var hz := 14.5 * sz
	out.append([Kind.HOUSE, Vector3(hx, 1.8, hz), Vector3(9, 3.6, 8), Vector3.ZERO])
	out.append([Kind.ROOF, Vector3(hx, ROOF - 0.1, hz), Vector3(9.4, 0.2, 8.4), Vector3.ZERO])
	for e in [-1.0, 1.0]:
		out.append([Kind.SANDBAG, Vector3(hx + 4.35 * e, ROOF + 0.45, hz),
				Vector3(0.35, 0.9, 8), Vector3.ZERO])
	out.append([Kind.SANDBAG, Vector3(hx, ROOF + 0.45, hz + 3.85 * sz),
			Vector3(9, 0.9, 0.35), Vector3.ZERO])
	# Street-side parapet in two pieces, gap at the ramp entry (x 17..20).
	out.append([Kind.SANDBAG, Vector3(14.25 * sx, ROOF + 0.45, hz - 3.85 * sz),
			Vector3(4.5, 0.9, 0.35), Vector3.ZERO])
	out.append([Kind.SANDBAG, Vector3(20.5 * sx, ROOF + 0.45, hz - 3.85 * sz),
			Vector3(1.0, 0.9, 0.35), Vector3.ZERO])
	out.append([Kind.CRATE, Vector3(13.5 * sx, ROOF + 0.6, 17 * sz),
			Vector3(1.2, 1.2, 1.2), Vector3.ZERO])
	# Roof ramp: foot on the main street, top at the house face, offset
	# toward the alley so both side approaches stay clear of the watch
	# tower ramp (west) and the market stall (east).
	out.append([Kind.RAMP, Vector3(18.5 * sx, 1.676, 6.588 * sz), Vector3(3, 0.5, 8.497),
			Vector3(-SLOPE * sz, 0, 0)])
	# Windows, door and a slanted awning on the street facade.
	for w in [-3.0, -1.0, 3.2]:
		out.append([Kind.WINDOW, Vector3(hx + w * sx, 2.5, hz - 4.03 * sz),
				Vector3(1.0, 1.1, 0.06), Vector3.ZERO])
	out.append([Kind.WINDOW, Vector3(14.5 * sx, 1.1, hz - 4.03 * sz),
			Vector3(1.2, 2.2, 0.06), Vector3.ZERO])
	out.append([awning, Vector3(14.5 * sx, 2.65, hz - 4.7 * sz),
			Vector3(3.2, 0.08, 1.6), Vector3(-18 * sz, 0, 0)])
	# Tall house with a stepped top and dome (no roof access: skyline).
	var tx := 28.5 * sx
	var tz := 14.5 * sz
	out.append([Kind.HOUSE_TALL, Vector3(tx, 3.2, tz), Vector3(9, 6.4, 9), Vector3.ZERO])
	out.append([Kind.HOUSE_TALL, Vector3(tx, 7.4, tz), Vector3(6.5, 2.0, 6.5), Vector3.ZERO])
	out.append([Kind.ROOF, Vector3(tx, 8.5, tz), Vector3(6.9, 0.2, 6.9), Vector3.ZERO])
	for floor_i in 3:
		for w in [-2.8, 0.0, 2.8]:
			out.append([Kind.WINDOW, Vector3(tx + w, 1.7 + floor_i * 2.1, tz - 4.53 * sz),
					Vector3(1.1, 1.2, 0.06), Vector3.ZERO])
			out.append([Kind.WINDOW, Vector3(tx - 4.53 * sx, 1.7 + floor_i * 2.1, tz + w * sz),
					Vector3(0.06, 1.2, 1.1), Vector3.ZERO])
	out.append([Kind.WINDOW, Vector3(tx, 1.1, tz - 4.53 * sz), Vector3(1.3, 2.2, 0.06), Vector3.ZERO])
	# Small north house behind the tall house, across the back lane.
	var nx := 28.0 * sx
	var nz := 22.75 * sz
	out.append([Kind.HOUSE, Vector3(nx, 1.6, nz), Vector3(8, 3.2, 4.5), Vector3.ZERO])
	out.append([Kind.ROOF, Vector3(nx, 3.3, nz), Vector3(8.4, 0.2, 4.9), Vector3.ZERO])
	for w in [-2.4, 0.0, 2.4]:
		out.append([Kind.WINDOW, Vector3(nx + w, 2.0, nz - 2.28 * sz),
				Vector3(1.0, 1.0, 0.06), Vector3.ZERO])
	out.append([Kind.WINDOW, Vector3(nx, 1.0, nz - 2.28 * sz), Vector3(1.1, 2.0, 0.06), Vector3.ZERO])
	# Alley between the houses: crates against the wall, passage kept.
	out.append([Kind.CRATE, Vector3(21.8 * sx, 0.6, 12.5 * sz), Vector3(1.2, 1.2, 1.2), Vector3.ZERO])
	out.append([Kind.CRATE, Vector3(21.8 * sx, 1.8, 12.5 * sz), Vector3(1.2, 1.2, 1.2), Vector3.ZERO])
	out.append([Kind.CRATE, Vector3(22 * sx, 0.6, 8.6 * sz), Vector3(1.2, 1.2, 1.2), Vector3.ZERO])
	out.append([Kind.CRATE, Vector3(34 * sx, 0.6, 17 * sz), Vector3(1.2, 1.2, 1.2), Vector3.ZERO])
	# Watch tower over the plaza corner: legs, deck, parapets, ramp down
	# into the main street (foot clear of the platform ramp).
	var wx := 9.5 * sx
	var wz := 9.5 * sz
	for lx in [-1.4, 1.4]:
		for lz in [-1.4, 1.4]:
			out.append([Kind.PILLAR, Vector3(wx + lx, DECK * 0.5, wz + lz),
					Vector3(0.45, DECK, 0.45), Vector3.ZERO])
	out.append([Kind.TOWER, Vector3(wx, DECK - 0.15, wz), Vector3(3.6, 0.3, 3.6), Vector3.ZERO])
	for e in [-1.0, 1.0]:
		out.append([Kind.SANDBAG, Vector3(wx + 1.65 * e, DECK + 0.45, wz),
				Vector3(0.3, 0.9, 3.6), Vector3.ZERO])
	out.append([Kind.SANDBAG, Vector3(wx, DECK + 0.45, wz + 1.65 * sz),
			Vector3(3.6, 0.9, 0.3), Vector3.ZERO])
	out.append([Kind.CRATE, Vector3(wx - 1.0 * sx, DECK + 0.6, wz + 1.0 * sz),
			Vector3(1.2, 1.2, 1.2), Vector3.ZERO])
	# Ramp foot at z = 1.3*sz in the street, top edge at the deck.
	out.append([Kind.RAMP, Vector3(wx, 1.376, 4.612 * sz), Vector3(2.6, 0.5, 7.155),
			Vector3(-SLOPE * sz, 0, 0)])
	# Market stalls: one on the main street before the tall house, one on
	# the north-south street. Counter and posts collide; the slanted
	# awning and the goods on the counter do not.
	_stall(out, Vector3(27 * sx, 0, 6.8 * sz), true, sx, sz, awning)
	_stall(out, Vector3(6.8 * sx, 0, 15 * sz), false, sx, sz, awning)
	# Crop field behind the roof house: green patch, crop rows and an
	# irrigation channel (visual), low garden walls with a gap (cover).
	out.append([Kind.FIELD, Vector3(14 * sx, 0.03, 22.25 * sz), Vector3(13, 0.06, 4.5), Vector3.ZERO])
	for r in 5:
		out.append([Kind.CROP, Vector3(14 * sx, 0.28, (20.6 + r * 0.9) * sz),
				Vector3(12.4, 0.45, 0.5), Vector3.ZERO])
	out.append([Kind.WATER, Vector3(14 * sx, 0.05, 19.85 * sz), Vector3(13, 0.05, 0.55), Vector3.ZERO])
	out.append([Kind.WALL, Vector3(10 * sx, 0.4, 19.9 * sz), Vector3(5, 0.8, 0.35), Vector3.ZERO])
	out.append([Kind.WALL, Vector3(18 * sx, 0.4, 19.9 * sz), Vector3(5, 0.8, 0.35), Vector3.ZERO])
	out.append([Kind.WALL, Vector3(7.6 * sx, 0.4, 22.25 * sz), Vector3(0.35, 0.8, 4.5), Vector3.ZERO])
	out.append([Kind.WALL, Vector3(20.4 * sx, 0.4, 22.25 * sz), Vector3(0.35, 0.8, 4.5), Vector3.ZERO])
	# Street lamps: thin post (collision) and a gold lamp head (visual).
	for lamp in [Vector3(14 * sx, 0, 4.6 * sz), Vector3(24 * sx, 0, 4.6 * sz),
			Vector3(4.6 * sx, 0, 14 * sz)]:
		out.append([Kind.PILLAR, lamp + Vector3(0, 1.6, 0), Vector3(0.16, 3.2, 0.16), Vector3.ZERO])
		out.append([Kind.TRIM, lamp + Vector3(0, 3.35, 0), Vector3(0.42, 0.42, 0.42), Vector3.ZERO])
	# Palm fronds and dates (visual only; trunks are cylinders).
	for palm in PALMS:
		_palm_fronds(out, palm.x * sx, palm.y * sz, sx)
	# Sandbag cover along the back lane and the east lane.
	out.append([Kind.SANDBAG, Vector3(16.5 * sx, 0.55, 19.0 * sz), Vector3(5, 1.1, 0.8), Vector3.ZERO])
	out.append([Kind.SANDBAG, Vector3(34.2 * sx, 0.55, 8.5 * sz),
			Vector3(0.8, 1.1, 3.6), Vector3.ZERO])


## A market stall at `base` (floor level). `along_x` stalls face the main
## street, the others face the north-south street.
static func _stall(out: Array, base: Vector3, along_x: bool, sx: float,
		sz: float, awning: int) -> void:
	var counter := Vector3(4, 1.1, 1.4) if along_x else Vector3(1.4, 1.1, 4)
	out.append([Kind.STALL, base + Vector3(0, 0.55, 0), counter, Vector3.ZERO])
	for a in [-1.8, 1.8]:
		for b in [-0.85, 0.85]:
			var off := Vector3(a, 1.3, b) if along_x else Vector3(b, 1.3, a)
			out.append([Kind.PILLAR, base + off, Vector3(0.14, 2.6, 0.14), Vector3.ZERO])
	var canopy := Vector3(4.5, 0.08, 2.3) if along_x else Vector3(2.3, 0.08, 4.5)
	var tilt := Vector3(-18 * sz, 0, 0) if along_x else Vector3(0, 0, 18 * sx)
	out.append([awning, base + Vector3(0, 2.75, 0), canopy, tilt])
	# Goods on the counter and crates beside the stall.
	for g in [-1.3, 0.0, 1.3]:
		var off := Vector3(g, 1.32, 0) if along_x else Vector3(0, 1.32, g)
		out.append([Kind.GOODS, base + off, Vector3(0.9, 0.45, 0.9), Vector3.ZERO])
	var side := Vector3(2.7 * sx, 0.6, 0) if along_x else Vector3(0, 0.6, 2.7 * sz)
	out.append([Kind.CRATE, base + side, Vector3(1.2, 1.2, 1.2), Vector3.ZERO])


## Palm fronds and dates over a trunk at (x, z) leaning by `lean`
## (visual only, so the slanted fronds never read as ramps).
static func _palm_fronds(out: Array, x: float, z: float, lean: float) -> void:
	var top := Vector3(x - 0.4 * lean, 4.75, z)
	for i in 5:
		var yaw := i * 72.0 + 20.0
		var dir := Vector3(cos(deg_to_rad(yaw)), 0, -sin(deg_to_rad(yaw)))
		out.append([Kind.PALM_LEAF, top + dir * 1.15 + Vector3(0, 0.12, 0),
				Vector3(2.7, 0.07, 0.55), Vector3(0, yaw, -26)])
	out.append([Kind.GOODS, top + Vector3(0, -0.35, 0),
			Vector3(0.55, 0.7, 0.55), Vector3.ZERO])


## Spawn points facing the centre: flag bases, streets, house roofs,
## watch towers and the back lane.
static func spawn_points() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for sx in [-1.0, 1.0]:
		for p in [Vector3(29 * sx, 0.05, 0), Vector3(24.5 * sx, 0.05, 5.5),
				Vector3(24.5 * sx, 0.05, -5.5), Vector3(16 * sx, 0.05, 0)]:
			out.append(Transform3D(Basis(Vector3.UP, atan2(p.x, p.z)), p))
		for sz in [-1.0, 1.0]:
			for p in [Vector3(16.5 * sx, ROOF + 0.05, 14.5 * sz),
					Vector3(9.5 * sx, DECK + 0.05, 9.5 * sz),
					Vector3(5.5 * sx, 0.05, 22.5 * sz)]:
				out.append(Transform3D(Basis(Vector3.UP, atan2(p.x, p.z)), p))
	return out


## Pickup spots: the Rail Sniper on the minaret platform, the RPG and
## shotgun at the ends of the north-south street, AKM/MP5 on the house
## roofs, M249/M416 in the watch towers, pistols on the main street,
## grenades at the market stalls and on the main street: every gun in
## the game is in a crate here. Every spot sits on solid floor with
## headroom (test_pickup_spots).
static func pickup_spots() -> Array:
	var out := [
		{"weapon": &"rail_sniper", "position": Vector3(3.4, PLATFORM, 0), "respawn_ticks": 7200},
		{"weapon": &"arc_launcher", "position": Vector3(0, 0, 21), "respawn_ticks": 5400},
		{"weapon": &"scatter_gun", "position": Vector3(0, 0, -21), "respawn_ticks": 3600},
	]
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			out.append({"weapon": &"burst_rifle" if sx * sz > 0.0 else &"flux_smg",
					"position": Vector3(16.5 * sx, ROOF, 14.5 * sz), "respawn_ticks": 3600})
			out.append({"weapon": &"lmg" if sx * sz > 0.0 else &"pulse_rifle",
					"position": Vector3(9.5 * sx, DECK, 9.5 * sz), "respawn_ticks": 3600})
			out.append({"weapon": &"mag_pistol",
					"position": Vector3(16 * sx, 0, 8 * sz), "respawn_ticks": 2400})
			out.append({"weapon": &"grenade", "position": Vector3(5.2 * sx, 0, 15 * sz),
					"respawn_ticks": 1200})
		out.append({"weapon": &"grenade", "position": Vector3(20.5 * sx, 0, 0),
				"respawn_ticks": 1200})
	return out


## No jump pads: ramps reach every roof.
static func jump_pads() -> Array:
	return []


## Capture-the-flag bases (west team 0, east team 1): main-street ends,
## inside the sandbag arcs.
static func flag_bases() -> Array:
	return [Vector3(-29, 0, 0), Vector3(29, 0, 0)]
