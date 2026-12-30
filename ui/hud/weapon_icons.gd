class_name WeaponIcons
extends RefCounted
## Code-drawn weapon silhouettes for the HUD (no image assets): each weapon
## id gets a simple side-profile polygon drawn into a rect, plus its full
## translated name key. Used beside the ammo counter and in the slot chips.

const NAME_KEYS := {
	&"pulse_rifle": "WEAPON_PULSE_RIFLE",
	&"burst_rifle": "WEAPON_BURST_RIFLE",
	&"flux_smg": "WEAPON_FLUX_SMG",
	&"scatter_gun": "WEAPON_SCATTER_GUN",
	&"rail_sniper": "WEAPON_RAIL_SNIPER",
	&"arc_launcher": "WEAPON_ARC_LAUNCHER",
	&"mag_pistol": "WEAPON_MAG_PISTOL",
	&"frag_grenade": "WEAPON_FRAG_GRENADE",
	&"melee": "WEAPON_MELEE",
	&"lmg": "WEAPON_LMG",
	&"void_rifle": "WEAPON_VOID_RIFLE",
	&"storm_pistol": "WEAPON_STORM_PISTOL",
}


## Full translated name of a weapon id (falls back to the id).
static func display_name(id: StringName) -> String:
	return TranslationServer.translate(NAME_KEYS[id]) if NAME_KEYS.has(id) else String(id)


## Draws the silhouette of weapon `id` inside `rect` on `canvas`.
static func draw(canvas: CanvasItem, id: StringName, rect: Rect2, color: Color) -> void:
	var u := rect.size / Vector2(64, 32)  ## design space 64x32
	var o := rect.position
	var poly := func(points: Array) -> void:
		var pts := PackedVector2Array()
		for p: Vector2 in points:
			pts.append(o + p * u)
		canvas.draw_colored_polygon(pts, color)
	var line := func(a: Vector2, b: Vector2, w: float) -> void:
		canvas.draw_line(o + a * u, o + b * u, color, w * u.y)
	match id:
		&"mag_pistol":
			poly.call([Vector2(8, 10), Vector2(46, 10), Vector2(46, 16), Vector2(24, 16),
					Vector2(28, 28), Vector2(16, 28), Vector2(12, 16), Vector2(8, 16)])
			line.call(Vector2(46, 12), Vector2(56, 12), 3)
		&"flux_smg":
			poly.call([Vector2(4, 12), Vector2(52, 12), Vector2(52, 17), Vector2(34, 17),
					Vector2(36, 27), Vector2(27, 27), Vector2(25, 17), Vector2(14, 17),
					Vector2(16, 25), Vector2(8, 25), Vector2(6, 17), Vector2(4, 17)])
			line.call(Vector2(52, 14), Vector2(60, 14), 3)
		&"scatter_gun":
			poly.call([Vector2(2, 13), Vector2(58, 11), Vector2(58, 16), Vector2(34, 17),
					Vector2(38, 26), Vector2(28, 26), Vector2(24, 18), Vector2(10, 19), Vector2(2, 20)])
			line.call(Vector2(40, 18), Vector2(52, 17), 4)
		&"rail_sniper":
			poly.call([Vector2(0, 14), Vector2(62, 13), Vector2(62, 16), Vector2(36, 17),
					Vector2(40, 26), Vector2(31, 26), Vector2(27, 18), Vector2(8, 19), Vector2(0, 21)])
			poly.call([Vector2(24, 8), Vector2(38, 8), Vector2(38, 12), Vector2(24, 12)])  # scope
			line.call(Vector2(46, 17), Vector2(52, 27), 2)  # bipod
		&"arc_launcher":
			poly.call([Vector2(4, 9), Vector2(56, 7), Vector2(60, 12), Vector2(56, 19),
					Vector2(30, 20), Vector2(34, 28), Vector2(24, 28), Vector2(20, 20),
					Vector2(8, 21), Vector2(4, 16)])
			canvas.draw_circle(o + Vector2(57, 13) * u, 4.0 * u.y, color)
		&"frag_grenade", &"grenade":
			canvas.draw_circle(o + Vector2(32, 19) * u, 10.0 * u.y, color)
			poly.call([Vector2(27, 4), Vector2(37, 4), Vector2(37, 10), Vector2(27, 10)])
			line.call(Vector2(37, 5), Vector2(45, 2), 2)
			canvas.draw_arc(o + Vector2(47, 5) * u, 3.5 * u.y, 0, TAU, 16, color, 1.6 * u.y)
		&"lmg":  # M249: long body, belt box under the receiver, bipod
			poly.call([Vector2(0, 11), Vector2(56, 10), Vector2(56, 15), Vector2(38, 16),
					Vector2(38, 25), Vector2(24, 25), Vector2(24, 16), Vector2(12, 17),
					Vector2(10, 23), Vector2(2, 21), Vector2(0, 16)])
			line.call(Vector2(56, 12), Vector2(63, 12), 3)
			poly.call([Vector2(24, 6), Vector2(34, 6), Vector2(34, 10), Vector2(24, 10)])  # carry handle
			line.call(Vector2(48, 16), Vector2(54, 27), 2)  # bipod
			line.call(Vector2(48, 16), Vector2(43, 27), 2)
		&"void_rifle":  # NX-Ω: sleek angular body, glowing core, pronged muzzle
			poly.call([Vector2(2, 14), Vector2(18, 10), Vector2(50, 11), Vector2(54, 14),
					Vector2(50, 17), Vector2(36, 18), Vector2(39, 27), Vector2(30, 27),
					Vector2(26, 18), Vector2(14, 19), Vector2(11, 25), Vector2(4, 22), Vector2(2, 18)])
			canvas.draw_circle(o + Vector2(32, 14) * u, 3.2 * u.y, color)  # energy core
			line.call(Vector2(54, 11), Vector2(63, 9), 2)  # upper prong
			line.call(Vector2(54, 17), Vector2(63, 19), 2)  # lower prong
			poly.call([Vector2(24, 6), Vector2(36, 6), Vector2(36, 10), Vector2(24, 10)])  # light scope
		&"storm_pistol":  # P90: compact bullpup block, top magazine, thumbhole grip
			poly.call([Vector2(6, 11), Vector2(54, 11), Vector2(58, 15), Vector2(54, 19),
					Vector2(40, 19), Vector2(42, 27), Vector2(33, 27), Vector2(30, 20),
					Vector2(18, 20), Vector2(15, 26), Vector2(8, 26), Vector2(6, 19)])
			poly.call([Vector2(14, 7), Vector2(46, 7), Vector2(46, 11), Vector2(14, 11)])  # top mag
			line.call(Vector2(58, 15), Vector2(63, 15), 3)
		&"melee":
			poly.call([Vector2(6, 26), Vector2(38, 8), Vector2(58, 4), Vector2(44, 16),
					Vector2(20, 28)])
			line.call(Vector2(14, 20), Vector2(24, 28), 4)
		_:  # rifles (pulse / burst / unknown)
			poly.call([Vector2(2, 12), Vector2(54, 11), Vector2(54, 16), Vector2(36, 17),
					Vector2(40, 27), Vector2(30, 27), Vector2(26, 18), Vector2(14, 18),
					Vector2(12, 24), Vector2(4, 22), Vector2(2, 17)])
			line.call(Vector2(54, 13), Vector2(62, 13), 3)
			poly.call([Vector2(26, 7), Vector2(36, 7), Vector2(36, 11), Vector2(26, 11)])  # sight
