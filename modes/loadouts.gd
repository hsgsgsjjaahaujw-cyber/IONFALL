class_name Loadouts
extends RefCounted
## Spawn loadouts (PLAN §2.3, §2.5): a chosen primary plus the Mag Pistol.
## Power weapons (Rail Sniper, Arc Launcher) are map pickups that replace the
## primary for one life. Part of the compatibility hash: every peer must
## agree on the order.

const PULSE := preload("res://data/weapons/pulse_rifle.tres")
const BURST := preload("res://data/weapons/burst_rifle.tres")
const SCATTER := preload("res://data/weapons/scatter_gun.tres")
const PISTOL := preload("res://data/weapons/mag_pistol.tres")
const ARC := preload("res://data/weapons/arc_launcher.tres")
const RAIL := preload("res://data/weapons/rail_sniper.tres")
const SMG := preload("res://data/weapons/flux_smg.tres")
const LMG := preload("res://data/weapons/lmg.tres")
const VOID := preload("res://data/weapons/void_rifle.tres")
const STORM := preload("res://data/weapons/storm_pistol.tres")
## Choosable primaries, by loadout index.
const PRIMARIES: Array[WeaponData] = [PULSE, BURST, SCATTER, SMG, LMG, VOID, STORM]


## The loadout for primary choice `index` (clamped).
static func make(index: int = 0) -> Array[WeaponData]:
	var l: Array[WeaponData] = [PRIMARIES[clampi(index, 0, PRIMARIES.size() - 1)], PISTOL]
	return l


## The default loadout (Pulse Rifle + Mag Pistol).
static func ffa() -> Array[WeaponData]:
	return make(0)


## The loadout index of primary weapon `id`, -1 when it is not a choosable
## primary (power weapons and sidearms cannot be adopted).
static func index_of_id(id: String) -> int:
	for i in PRIMARIES.size():
		if String(PRIMARIES[i].id) == id:
			return i
	return -1
