extends GutTest
## Generates time-to-kill from the WeaponData resources and checks it against
## the intended balance (the resources are the source of truth; this
## catches accidental changes). MX1 retune: 150 total (50 shield + 100
## health), rifles kill in 3-6 shots, sniper 1-2, shotgun 1-2 up close.


## Tick at which the n-th shot (0-based) fires, given the weapon's timing.
func _shot_tick(w: WeaponData, n: int) -> int:
	if w.fire_mode == WeaponData.FireMode.BURST:
		@warning_ignore("integer_division")
		var burst := n / w.burst_count
		return burst * w.ticks_between_shots + (n % w.burst_count) * w.burst_spacing_ticks
	return n * w.ticks_between_shots


## Returns the tick of the killing shot. `optimal` = body until the shield
## breaks, then headshots.
func _ttk(w: WeaponData, optimal: bool) -> int:
	var s := PlayerSimState.new()
	Health.reset(s)  # the real maxima from data/player.tres (50 + 100)
	for n in 1000:
		var head := optimal and s.shield <= 0.0
		if optimal and w.precision:
			head = true
		if Health.apply(s, w.damage, head, w.headshot_multiplier, w.precision).killed:
			return _shot_tick(w, n)
	return -1


func test_pulse_rifle() -> void:
	var w: WeaponData = load("res://data/weapons/pulse_rifle.tres")
	assert_eq(_ttk(w, false), 24, "5 body shots x30 = 0.40 s")
	assert_eq(_ttk(w, true), 18, "2 body + 2 head = 0.30 s")


func test_burst_rifle() -> void:
	var w: WeaponData = load("res://data/weapons/burst_rifle.tres")
	assert_eq(_ttk(w, false), 23, "5 body shots x32 (burst + 2) = 0.38 s")
	assert_eq(_ttk(w, true), 20, "2 body + 2 head = 0.33 s")


func test_mag_pistol() -> void:
	var w: WeaponData = load("res://data/weapons/mag_pistol.tres")
	assert_eq(_ttk(w, false), 36, "4 body shots x38 = 0.60 s")
	assert_eq(_ttk(w, true), 24, "2 body + 1 head = 0.40 s")


func test_rail_sniper() -> void:
	var w: WeaponData = load("res://data/weapons/rail_sniper.tres")
	assert_eq(_ttk(w, false), 72, "2 body shots x120 = 1.20 s")
	assert_eq(_ttk(w, true), 0, "1 headshot through shield")


func test_arc_launcher_direct_hit_kills() -> void:
	var w: WeaponData = load("res://data/weapons/arc_launcher.tres")
	var s := PlayerSimState.new()
	Health.reset(s)
	assert_true(Health.apply(s, w.direct_damage, false, 1.0, false).killed)


func test_scatter_gun() -> void:
	var w: WeaponData = load("res://data/weapons/scatter_gun.tres")
	assert_eq(w.pellets * w.damage, 160.0, "10 pellets × 16 point blank")
	assert_almost_eq(w.damage_at(15.0), 16.0 * 0.3, 0.001, "falls off to 30% at 15 m")
	var s := PlayerSimState.new()
	Health.reset(s)
	assert_true(Health.apply(s, w.pellets * w.damage, false, 1.0, false).killed,
			"every pellet landing point blank (160) kills in 1; 9 pellets leave 6, so 2 in practice")
	assert_eq(w.ticks_between_shots, 48)


func test_flux_smg() -> void:
	var w: WeaponData = load("res://data/weapons/flux_smg.tres")
	assert_eq(_ttk(w, false), 28, "8 body shots x20 = 0.47 s up close")
	assert_eq(_ttk(w, true), 20, "3 body + 3 head = 0.33 s")
	assert_almost_eq(w.damage_at(12.0), 20.0, 0.01, "full damage to 12 m")
	assert_almost_eq(w.damage_at(30.0), 20.0 * 0.45, 0.01, "45% from 30 m: a close-range gun")
	assert_true(Loadouts.PRIMARIES.has(w), "a loadout primary")
	assert_true(WeaponModels.has(w.id), "has a model")
	assert_eq(Weapons.index_of(w.id), Weapons.SMG, "appended to the wire order")


func test_lmg() -> void:
	var w: WeaponData = load("res://data/weapons/lmg.tres")
	assert_eq(_ttk(w, false), 30, "7 body shots x24 = 0.50 s")
	assert_eq(_ttk(w, true), 25, "3 body + 3 head = 0.42 s")
	assert_between(w.mag_size, 75, 100, "a belt, not a magazine")
	assert_gte(w.reload_ticks, 240, "slow reload is the LMG's cost")
	assert_true(Loadouts.PRIMARIES.has(w), "choosable before the match")
	assert_eq(WeaponIcons.display_name(w.id), tr("WEAPON_LMG"), "named in the HUD")


func test_void_rifle() -> void:
	var w: WeaponData = load("res://data/weapons/void_rifle.tres")
	assert_eq(_ttk(w, false), 30, "6 body shots x27 = 0.50 s")
	assert_eq(_ttk(w, true), 24, "optimal headshots = 0.40 s")
	assert_true(Loadouts.PRIMARIES.has(w), "choosable before the match")
	assert_eq(WeaponIcons.display_name(w.id), tr("WEAPON_VOID_RIFLE"), "named in the HUD")
	assert_eq(Weapons.index_of(w.id), Weapons.VOID, "appended to the wire order")


func test_storm_pistol() -> void:
	var w: WeaponData = load("res://data/weapons/storm_pistol.tres")
	assert_eq(_ttk(w, false), 27, "10 body shots x16 fast = 0.45 s up close")
	assert_eq(_ttk(w, true), 21, "optimal headshots = 0.35 s")
	assert_almost_eq(w.damage_at(26.0), 16.0 * 0.4, 0.01, "40% from 26 m: close range only")
	assert_true(Loadouts.PRIMARIES.has(w), "choosable before the match")
	assert_eq(WeaponIcons.display_name(w.id), tr("WEAPON_STORM_PISTOL"), "named in the HUD")
	assert_eq(Weapons.index_of(w.id), Weapons.STORM, "appended to the wire order")
