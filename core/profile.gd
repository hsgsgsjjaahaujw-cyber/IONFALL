extends Node
## Profile service (PLAN §3.13): loads `user://profile.save` at startup with
## the AtomicFile fallback chain (main → .bak → new profile, keeping the
## corrupt file for diagnostics) and saves after every change.

signal changed

const PATH := "user://profile.save"

var data: ProfileData
## Written by a newer build: shown, but never overwritten.
var read_only: bool = false


func _ready() -> void:
	load_profile()


func load_profile() -> void:
	read_only = false
	var text := AtomicFile.read_text(PATH, func(t: String) -> bool: return not ProfileData.from_text(t).is_empty())
	if text.is_empty():
		if FileAccess.file_exists(PATH) or FileAccess.file_exists(PATH + ".bak"):
			_keep_corrupt()
		else:
			Log.i("profile", "no saved profile: starting a new one")
		data = ProfileData.fresh()
		return
	var parsed := ProfileData.from_text(text)
	data = parsed.profile
	read_only = parsed.newer
	if read_only:
		Log.w("profile", "saved by a newer version (schema %s); progress won't be saved." % data.data.version)
	else:
		Log.i("profile", "loaded (%d bytes)" % text.length())


func save() -> Error:
	if read_only or not Platform.storage_available:
		return ERR_UNAVAILABLE
	var err := AtomicFile.write_text(PATH, data.to_text())
	if err != OK:
		Log.e("profile", "saving failed: %s" % error_string(err))
	else:
		Log.d("profile", "saved")
	changed.emit()
	return err


## Applies match results for the local player and saves. Returns XP gained
## (-1 if already applied).
func apply_results(results: Dictionary, player_id: int, completed: bool = true, confirmed: bool = true) -> int:
	var gained := data.apply_results(results, player_id, completed, confirmed)
	Log.i("profile", "results %s for player %d: %s (completed %s, confirmed %s)" % [results.get("result_id", "?"),
			player_id, "+%d XP" % gained if gained >= 0 else "already applied", completed, confirmed])
	if gained >= 0:
		save()
	return gained


## Claims today's daily gift (system date). Returns coins paid, 0 if done.
func claim_daily() -> int:
	var paid := data.claim_daily(Time.get_date_string_from_system())
	if paid > 0:
		save()
	return paid


## Buys (if needed) and selects an outfit, saving on success. A positive
## `gem_price` pays in gems instead of Shadat (legendary suits).
func buy_and_select_outfit(id: String, price: int, gem_price: int = 0) -> bool:
	if read_only:
		return false
	if not data.buy_outfit(id, price, gem_price) or not data.select_outfit(id):
		return false
	save()
	return true


## Adopts weapon `id` as the primary the player spawns holding: saved in
## the profile and mirrored into the Settings pick MatchConfig reads, so
## the weapons screen, customize screen and respawn bar never disagree.
func set_primary_weapon(id: String) -> bool:
	if read_only or not data.set_primary_weapon(id):
		return false
	var index := Loadouts.index_of_id(id)
	if index >= 0:
		Settings.set_value("profile", "primary", index)
		Settings.save_settings()
	save()
	return true


## Opens one victory crate (won matches grant them; see ProfileData) and
## saves. The caller passes the reward pools (Outfits.crate_pool_ids() and
## the weapon ids) so this service stays catalogue-free. Returns the reward
## dictionary, {} when none is held.
func open_victory_crate(outfit_ids: Array, weapon_ids: Array) -> Dictionary:
	if read_only:
		return {}
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var reward := data.open_victory_crate(rng, outfit_ids, weapon_ids)
	if not reward.is_empty():
		save()
	return reward


## Buys one extra victory crate with gems, saving on success.
func buy_crate_with_gems() -> bool:
	if read_only or not data.buy_crate_with_gems():
		return false
	save()
	return true


func _keep_corrupt() -> void:
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	for suffix in ["", ".bak"]:
		var p := ProjectSettings.globalize_path(PATH + suffix)
		if FileAccess.file_exists(p):
			DirAccess.rename_absolute(p, p + ".corrupt-" + stamp)
	Log.w("profile", "unreadable save kept as *.corrupt-%s; starting a new profile." % stamp)


## Saves the wardrobe look (pieces/colours/neon) for lobby and matches.
func set_wardrobe(look: Dictionary) -> bool:
	if read_only:
		return false
	data.set_wardrobe(look)
	save()
	return true


## Picks the profile-screen background art, saving on success.
func set_profile_bg(id: String) -> bool:
	if read_only or not data.set_profile_bg(id):
		return false
	save()
	return true


## Saves the current look as a named custom outfit (see ProfileData).
func save_custom_outfit(outfit_name: String, look: Dictionary) -> bool:
	if read_only or not data.save_custom_outfit(outfit_name, look):
		return false
	save()
	return true


func delete_custom_outfit(outfit_name: String) -> bool:
	if read_only or not data.delete_custom_outfit(outfit_name):
		return false
	save()
	return true


## Chooses a weapon skin (energy colour), saving on success.
func set_weapon_skin(weapon_id: String, skin_id: String) -> bool:
	if read_only or not data.set_weapon_skin(weapon_id, skin_id):
		return false
	save()
	return true


## Claims a weekly mission reward (once per ISO week), saving on success.
func claim_weekly_mission(id: String, reward: int, today: String) -> bool:
	if read_only or not data.claim_weekly_mission(id, reward, today):
		return false
	save()
	return true
