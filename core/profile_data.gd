class_name ProfileData
extends RefCounted
## The local player profile (PLAN §3.13): versioned schema with migrations,
## checksum (detects corruption only; LAN progression is local-trust), stats
## split vs players / vs bots, XP and levels, and idempotent application of
## match results (each result id once; the last 200 ids are kept).

const SCHEMA_VERSION := 7

## v7 (MX1): local account id, profile background, saved custom outfits,
## per-weapon skins and weekly-mission state.
const PROFILE_BGS := ["lobby", "city", "village", "desert", "snow", "event"]
const WEAPON_SKINS := ["default", "violet", "gold", "red", "blue"]
const MAX_CUSTOM_OUTFITS := 12
const MAX_APPLIED_IDS := 200
const TICK_RATE := 60  ## simulation ticks per second (sim/sim.gd), for time played

## XP (PLAN §3.13, provisional). Bot-related values are halved (PLAN §2.7).
const XP_KILL := 10
const XP_ASSIST := 5
const XP_PER_10_SECONDS := 1
const XP_WIN := 100
const XP_COMPLETE := 30

## Daily gift (MX1): Shadat (coins) for logging in, streak days 1-7.
const DAILY_REWARDS := [50, 75, 100, 150, 200, 300, 500]
const STARTER_COINS := 300  ## welcome gift so the outfit shop is reachable

## Weapon upgrades (MX1): every weapon has a level 1-5 bought with Shadat
## in the weapons screen. Each level above 1 adds damage and magazine size
## (see weapon_damage_multiplier / weapon_mag_bonus). Applied in offline
## matches only for now (game/match.gd); online play ignores them so a
## bought level is never a silent advantage against other players.
const WEAPON_UPGRADE_MAX_LEVEL := 5
## Shadat to go from level N to N + 1, indexed by N - 1 (levels 1->2 .. 4->5).
const WEAPON_UPGRADE_COSTS := [200, 400, 700, 1100]
const WEAPON_DAMAGE_PER_LEVEL := 0.06  ## +6% damage per level above 1
const WEAPON_MAG_PER_LEVEL := 0.08  ## +8% magazine (rounded) per level above 1

## Victory crates + gems (MX1): winning a completed match grants one crate
## (in apply_results, so the result id makes it once per win). Opening one
## pays a weighted random reward (open_victory_crate): Shadat, gems, an
## unowned outfit, or a free weapon upgrade level. Gems are spent on extra
## crates and on gem-priced legendary outfits (Outfits.CATALOG "gems").
const CRATE_GEM_PRICE := 30  ## gems for one extra crate
const CRATE_WEIGHT_COINS := 40
const CRATE_WEIGHT_GEMS := 25
const CRATE_WEIGHT_OUTFIT := 15
const CRATE_WEIGHT_UPGRADE := 20

## Migrations: version N -> N + 1, dispatched in migrate() (a const table of
## function references is not a constant expression and breaks the script).
## Add one function per schema change and a fixture in
## tests/fixtures/profile_vN.json (tests load every fixture).


## v2 (MX1): coins (Shadat), daily-gift streak and owned/selected outfits.
static func _migrate_1_to_2(d: Dictionary) -> Dictionary:
	d["coins"] = STARTER_COINS
	d["daily"] = {"last_day": "", "streak": 0}
	d["outfits_owned"] = []
	d["outfit"] = ""
	return d


## v3 (MX1): per-weapon upgrade levels, weapon id -> level 2-5 (absent = 1).
static func _migrate_2_to_3(d: Dictionary) -> Dictionary:
	d["weapon_upgrades"] = {}
	return d


## v5 (MX1): the wardrobe look (Wardrobe: pieces, colours, neon).
static func _migrate_4_to_5(d: Dictionary) -> Dictionary:
	d["wardrobe"] = Wardrobe.default_look()
	return d


## v4 (MX1): gems (was display-only, read via data.get in the inventory),
## unopened victory crates, and the adopted primary weapon id ("" = none,
## the Settings pick rules). A gems value already in the save is kept.
static func _migrate_3_to_4(d: Dictionary) -> Dictionary:
	d["gems"] = maxi(int(d.get("gems", 0)), 0)
	d["victory_crates"] = 0
	d["primary_weapon"] = ""
	return d


## v6 (MX1): completed-match losses and win streaks in stats. Past losses
## are derivable (every completed match was a win or a loss), but the order
## of past results is gone, so both streaks start at 0. Values already in
## the save (hand-edited or partially migrated) are kept, clamped sane.
static func _migrate_5_to_6(d: Dictionary) -> Dictionary:
	var stats: Dictionary = d.get("stats", {}) if d.get("stats", {}) is Dictionary else {}
	var derived_losses := maxi(int(stats.get("matches", 0)) - int(stats.get("wins", 0)), 0)
	stats["losses"] = maxi(int(stats.get("losses", derived_losses)), 0)
	stats["win_streak"] = maxi(int(stats.get("win_streak", 0)), 0)
	stats["best_win_streak"] = maxi(int(stats.get("best_win_streak", 0)), int(stats["win_streak"]))
	d["stats"] = stats
	return d

## v7 (MX1): account id (generated once, then stable), profile
## background pick, custom outfits, weapon skins, weekly missions.
static func _migrate_6_to_7(d: Dictionary) -> Dictionary:
	if not _valid_account_id(str(d.get("account_id", ""))):
		d["account_id"] = _generate_account_id()
	if not PROFILE_BGS.has(str(d.get("profile_bg", ""))):
		d["profile_bg"] = "lobby"
	if not d.get("custom_outfits", null) is Array:
		d["custom_outfits"] = []
	if not d.get("weapon_skins", null) is Dictionary:
		d["weapon_skins"] = {}
	if not d.get("weekly", null) is Dictionary:
		d["weekly"] = {}
	return d


static func _valid_account_id(id: String) -> bool:
	if not id.begins_with("MX1-") or id.length() != 10:
		return false
	for i in range(4, 10):
		var c := id[i]
		if not ((c >= "A" and c <= "Z") or (c >= "0" and c <= "9")):
			return false
	return true


static func _generate_account_id() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var alphabet := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var out := "MX1-"
	for i in 6:
		out += alphabet[rng.randi_range(0, alphabet.length() - 1)]
	return out


var data: Dictionary = {}


static func fresh() -> ProfileData:
	var p := ProfileData.new()
	p.data = {
		"version": SCHEMA_VERSION,
		"created_unix": int(Time.get_unix_time_from_system()),
		"xp": 0,
		"stats": _empty_stats(),
		"applied_results": [],
		"unconfirmed_results": 0,
		"coins": STARTER_COINS,
		"daily": {"last_day": "", "streak": 0},
		"outfits_owned": [],
		"outfit": "",
		"weapon_upgrades": {},
		"gems": 0,
		"victory_crates": 0,
		"primary_weapon": "",
		"wardrobe": Wardrobe.default_look(),
		"account_id": _generate_account_id(),
		"profile_bg": "lobby",
		"custom_outfits": [],
		"weapon_skins": {},
		"weekly": {},
	}
	return p


static func _empty_stats() -> Dictionary:
	return {
		"vs_players": {"kills": 0, "deaths": 0, "assists": 0},
		"vs_bots": {"kills": 0, "deaths": 0, "assists": 0},
		"suicides": 0, "wins": 0, "losses": 0, "matches": 0, "matches_incomplete": 0,
		"win_streak": 0, "best_win_streak": 0, "shots": 0, "hits": 0,
		"headshot_kills": 0, "damage_dealt": 0, "best_streak": 0, "seconds_played": 0, "weapon_kills": {},
	}


# --- Serialization ---

## JSON with a checksum over the payload.
func to_text() -> String:
	var payload := JSON.stringify(data, "", true)
	return JSON.stringify({"checksum": payload.sha256_text(), "payload": payload})


## Parses saved text: {} for corrupt text, otherwise {profile: ProfileData,
## newer: bool} (`newer`: written by a newer build, kept read-only).
static func from_text(text: String) -> Dictionary:
	var outer: Variant = _parse(text)
	if not outer is Dictionary or not outer.has("payload") or not outer.has("checksum"):
		return {}
	var payload: String = str(outer.payload)
	if payload.sha256_text() != str(outer.checksum):
		return {}
	var inner: Variant = _parse(payload)
	if not inner is Dictionary or not inner.has("version"):
		return {}
	var version := int(inner.version)
	if version > SCHEMA_VERSION:
		var p := ProfileData.new()
		p.data = inner
		return {"profile": p, "newer": true}
	var migrated := migrate(inner)
	if migrated.is_empty():
		return {}
	var out := ProfileData.new()
	out.data = migrated
	out._normalize()
	return {"profile": out, "newer": false}


## Parses JSON without logging errors (corrupt saves are expected input).
static func _parse(text: String) -> Variant:
	var json := JSON.new()
	return json.data if json.parse(text) == OK else null


## Runs migrations from the saved version up to SCHEMA_VERSION.
static func migrate(d: Dictionary) -> Dictionary:
	var version := int(d.version)
	while version < SCHEMA_VERSION:
		match version:
			1:
				d = _migrate_1_to_2(d)
			2:
				d = _migrate_2_to_3(d)
			3:
				d = _migrate_3_to_4(d)
			4:
				d = _migrate_4_to_5(d)
			5:
				d = _migrate_5_to_6(d)
			6:
				d = _migrate_6_to_7(d)
			_:
				return {}
		version += 1
		d.version = version
	return d


## JSON turns ints into floats and may lack newer keys: restore the shape.
func _normalize() -> void:
	var fresh_stats := _empty_stats()
	var stats: Dictionary = data.get("stats", {})
	for k in fresh_stats:
		if not stats.has(k):
			stats[k] = fresh_stats[k]
	for side in ["vs_players", "vs_bots"]:
		for k in fresh_stats[side]:
			stats[side][k] = int(stats[side].get(k, 0))
	for k in stats:
		if typeof(stats[k]) == TYPE_FLOAT:
			stats[k] = int(stats[k])
	var wk: Dictionary = stats.weapon_kills
	for w in wk:
		wk[w] = int(wk[w])
	data.stats = stats
	data.xp = int(data.get("xp", 0))
	data.unconfirmed_results = int(data.get("unconfirmed_results", 0))
	data.applied_results = Array(data.get("applied_results", []))
	data.coins = maxi(int(data.get("coins", 0)), 0)
	var daily: Dictionary = data.get("daily", {})
	data.daily = {"last_day": str(daily.get("last_day", "")),
			"streak": clampi(int(daily.get("streak", 0)), 0, DAILY_REWARDS.size())}
	data.outfits_owned = Array(data.get("outfits_owned", []))
	data.outfit = str(data.get("outfit", ""))
	var upgrades: Dictionary = data.get("weapon_upgrades", {}) \
			if data.get("weapon_upgrades", {}) is Dictionary else {}
	var clean_upgrades := {}
	for id in upgrades:
		var level := clampi(int(upgrades[id]), 1, WEAPON_UPGRADE_MAX_LEVEL)
		if level > 1 and not str(id).is_empty():
			clean_upgrades[str(id)] = level
	data.weapon_upgrades = clean_upgrades
	data.gems = maxi(int(data.get("gems", 0)), 0)
	data.victory_crates = maxi(int(data.get("victory_crates", 0)), 0)
	data.primary_weapon = str(data.get("primary_weapon", ""))
	data.wardrobe = Wardrobe.normalize(data.get("wardrobe", {}))
	if not _valid_account_id(str(data.get("account_id", ""))):
		data.account_id = _generate_account_id()
	if not PROFILE_BGS.has(str(data.get("profile_bg", ""))):
		data.profile_bg = "lobby"
	data.custom_outfits = _clean_custom_outfits(data.get("custom_outfits", []))
	data.weapon_skins = _clean_weapon_skins(data.get("weapon_skins", {}))
	if not data.get("weekly", null) is Dictionary:
		data.weekly = {}


# --- Progress ---

func xp() -> int:
	return data.xp


func stats() -> Dictionary:
	return data.stats


## Kills against players and bots combined.
func total_kills() -> int:
	var s := stats()
	var vs_players: Dictionary = s.get("vs_players", {})
	var vs_bots: Dictionary = s.get("vs_bots", {})
	return int(vs_players.get("kills", 0)) + int(vs_bots.get("kills", 0))


## Deaths to players, to bots, and by suicide combined (the vs_players /
## vs_bots counters exclude suicides, which are tracked separately).
func total_deaths() -> int:
	var s := stats()
	var vs_players: Dictionary = s.get("vs_players", {})
	var vs_bots: Dictionary = s.get("vs_bots", {})
	return int(vs_players.get("deaths", 0)) + int(vs_bots.get("deaths", 0)) \
			+ int(s.get("suicides", 0))


## Kills per death. With no deaths yet it is the kill count itself (0.0 for
## a fresh profile), never infinity.
func kd_ratio() -> float:
	var deaths := total_deaths()
	if deaths <= 0:
		return float(maxi(total_kills(), 0))
	return float(total_kills()) / float(deaths)


## Fraction of completed matches won, 0.0-1.0 (0.0 before any completed
## match; incomplete matches count neither way).
func win_rate() -> float:
	var s := stats()
	var matches := int(s.get("matches", 0))
	if matches <= 0:
		return 0.0
	return float(int(s.get("wins", 0))) / float(matches)


## The weapon id with the most kills, or "" when nothing has a kill yet.
## Ties go to the alphabetically first id, so the answer is stable.
func top_weapon() -> String:
	var weapon_kills: Dictionary = stats().get("weapon_kills", {})
	var best_id := ""
	var best_kills := 0
	for id in weapon_kills:
		var kills := int(weapon_kills[id])
		if kills > best_kills or (kills == best_kills and kills > 0 and str(id) < best_id):
			best_id = str(id)
			best_kills = kills
	return best_id


## Level from XP: level n → n+1 costs 400 + 100·n XP.
static func level_for(total_xp: int) -> Dictionary:
	var level := 1
	var remaining := total_xp
	while remaining >= 400 + 100 * level:
		remaining -= 400 + 100 * level
		level += 1
	return {"level": level, "into": remaining, "needed": 400 + 100 * level}


## XP for one results row (PLAN §3.13 / §2.7).
@warning_ignore("integer_division")
static func xp_for(row: Dictionary, won: bool, completed: bool, humans: int) -> int:
	var kills_players: int = row.kills - row.kills_vs_bots
	var assists_players: int = row.assists - row.assists_vs_bots
	var xp: int = kills_players * XP_KILL + row.kills_vs_bots * XP_KILL / 2 \
			+ assists_players * XP_ASSIST + row.assists_vs_bots * XP_ASSIST / 2 \
			+ (row.ticks_played / TICK_RATE / 10) * XP_PER_10_SECONDS
	if completed:
		var bonus := XP_COMPLETE + (XP_WIN if won else 0)
		xp += bonus if humans >= 2 else bonus / 2
	return xp


## Applies one match's results for `player_id`. Returns the XP gained, or -1
## if this result id was already applied (idempotent).
@warning_ignore("integer_division")
func apply_results(results: Dictionary, player_id: int, completed: bool = true, confirmed: bool = true) -> int:
	if data.applied_results.has(results.result_id):
		return -1
	var row: Dictionary = {}
	for p in results.players:
		if p.id == player_id:
			row = p
	if row.is_empty():
		return -1
	var won: bool = completed and (results.winner == player_id
			or (results.get("winner_team", GameMode.NO_TEAM) != GameMode.NO_TEAM and row.get("team", -1) == results.winner_team))
	var gained := xp_for(row, won, completed, results.humans)
	var s: Dictionary = data.stats
	s.vs_players.kills += row.kills - row.kills_vs_bots
	s.vs_bots.kills += row.kills_vs_bots
	s.vs_players.deaths += row.deaths - row.deaths_vs_bots - row.suicides
	s.vs_bots.deaths += row.deaths_vs_bots
	s.vs_players.assists += row.assists - row.assists_vs_bots
	s.vs_bots.assists += row.assists_vs_bots
	s.suicides += row.suicides
	s.shots += row.shots
	s.hits += row.hits
	s.headshot_kills += row.headshot_kills
	s.damage_dealt += row.damage_dealt
	s.best_streak = maxi(s.best_streak, row.best_streak)
	s.seconds_played += row.ticks_played / TICK_RATE
	if completed:
		s.matches += 1
		if won:
			s.wins += 1
			s.win_streak += 1
			s.best_win_streak = maxi(s.best_win_streak, s.win_streak)
			# One victory crate per win; the applied-result id above makes
			# re-applying the same results grant nothing twice.
			data.victory_crates = victory_crates() + 1
		else:
			s.losses += 1
			s.win_streak = 0
	else:
		# An incomplete match is neither a win nor a loss and leaves the
		# win streak untouched.
		s.matches_incomplete += 1
	for w in row.weapon_kills:
		s.weapon_kills[String(w)] = s.weapon_kills.get(String(w), 0) + row.weapon_kills[w]
	data.xp += gained
	if not confirmed:
		data.unconfirmed_results += 1
	data.applied_results.append(results.result_id)
	while data.applied_results.size() > MAX_APPLIED_IDS:
		data.applied_results.pop_front()
	return gained


# --- Coins (Shadat), daily gift, outfits (MX1) ---

func coins() -> int:
	return int(data.get("coins", 0))


func add_coins(amount: int) -> void:
	data.coins = maxi(coins() + amount, 0)


## Spends `amount` if affordable. Returns whether it went through.
func spend_coins(amount: int) -> bool:
	if amount < 0 or coins() < amount:
		return false
	data.coins = coins() - amount
	return true


## The streak day a claim on `today` (YYYY-MM-DD) would pay, 1-7, or 0 if
## today was already claimed.
func daily_claim_day(today: String) -> int:
	var daily: Dictionary = data.get("daily", {})
	if str(daily.get("last_day", "")) == today:
		return 0
	var streak := int(daily.get("streak", 0))
	if _is_yesterday(str(daily.get("last_day", "")), today) and streak >= 1:
		return mini(streak + 1, DAILY_REWARDS.size())
	return 1


## Claims today's gift. Returns the coins paid (0 = already claimed today).
func claim_daily(today: String) -> int:
	var day := daily_claim_day(today)
	if day == 0:
		return 0
	data.daily = {"last_day": today, "streak": day}
	var amount: int = DAILY_REWARDS[day - 1]
	add_coins(amount)
	return amount


static func _is_yesterday(day: String, today: String) -> bool:
	if day.is_empty() or today.is_empty():
		return false
	var a := Time.get_unix_time_from_datetime_string(day + "T00:00:00")
	var b := Time.get_unix_time_from_datetime_string(today + "T00:00:00")
	return b - a >= 86400 - 3600 and b - a <= 86400 + 3600


func owns_outfit(id: String) -> bool:
	return id.is_empty() or Array(data.get("outfits_owned", [])).has(id)


## Buys an outfit for `price` coins, or for `gem_price` gems when that is
## positive (legendary suits; free outfits just register). Returns whether
## the player owns it afterwards.
func buy_outfit(id: String, price: int, gem_price: int = 0) -> bool:
	if owns_outfit(id):
		return true
	if gem_price > 0:
		if not spend_gems(gem_price):
			return false
	elif not spend_coins(price):
		return false
	var owned: Array = data.outfits_owned
	owned.append(id)
	data.outfits_owned = owned
	return true


func selected_outfit() -> String:
	return str(data.get("outfit", ""))


## Selects an owned outfit ("" = none). Returns whether it took.
func select_outfit(id: String) -> bool:
	if not owns_outfit(id):
		return false
	data.outfit = id
	return true


# --- Weapon upgrades (MX1) ---

## The upgrade level of weapon `id`, 1 (base) to WEAPON_UPGRADE_MAX_LEVEL.
func weapon_level(id: String) -> int:
	var upgrades: Dictionary = data.get("weapon_upgrades", {})
	return clampi(int(upgrades.get(id, 1)), 1, WEAPON_UPGRADE_MAX_LEVEL)


## Shadat for the next level of `id`, or -1 when already at the max level.
func weapon_upgrade_cost(id: String) -> int:
	var level := weapon_level(id)
	if level >= WEAPON_UPGRADE_MAX_LEVEL:
		return -1
	return WEAPON_UPGRADE_COSTS[level - 1]


## Buys the next level of `id` with Shadat. Returns whether it went through
## (false: max level, unknown/empty id, or not enough coins).
func upgrade_weapon(id: String) -> bool:
	if id.is_empty():
		return false
	var cost := weapon_upgrade_cost(id)
	# Trial (Wardrobe.TRIAL_UNLOCK_ALL): upgrades are free to try; the
	# price above stays what re-locking will charge again.
	if cost < 0 or (not Wardrobe.TRIAL_UNLOCK_ALL and not spend_coins(cost)):
		return false
	var upgrades: Dictionary = data.get("weapon_upgrades", {})
	upgrades[id] = weapon_level(id) + 1
	data.weapon_upgrades = upgrades
	return true


## Damage multiplier for an upgrade `level`: 1.0 at level 1, +6% per level
## above it (level 5 = 1.24).
static func weapon_damage_multiplier(level: int) -> float:
	return 1.0 + WEAPON_DAMAGE_PER_LEVEL * float(clampi(level, 1, WEAPON_UPGRADE_MAX_LEVEL) - 1)


## Extra magazine rounds for a weapon whose base magazine is `base_mag` at
## upgrade `level`: +8% of the base per level above 1, rounded (small
## magazines may gain nothing at level 2; melee/grenade base 0 stays 0).
static func weapon_mag_bonus(base_mag: int, level: int) -> int:
	if base_mag <= 0:
		return 0
	return roundi(float(base_mag) * WEAPON_MAG_PER_LEVEL
			* float(clampi(level, 1, WEAPON_UPGRADE_MAX_LEVEL) - 1))


# --- Gems, victory crates, adopted primary (MX1) ---

func gems() -> int:
	return maxi(int(data.get("gems", 0)), 0)


func add_gems(amount: int) -> void:
	data.gems = maxi(gems() + amount, 0)


## Spends `amount` gems if affordable. Returns whether it went through.
func spend_gems(amount: int) -> bool:
	if amount < 0 or gems() < amount:
		return false
	data.gems = gems() - amount
	return true


func victory_crates() -> int:
	return maxi(int(data.get("victory_crates", 0)), 0)


## Buys one extra crate with gems. Returns whether it went through.
func buy_crate_with_gems() -> bool:
	if not spend_gems(CRATE_GEM_PRICE):
		return false
	data.victory_crates = victory_crates() + 1
	return true


## Opens one victory crate and pays its reward at once. `outfit_ids` is the
## crate-eligible outfit pool and `weapon_ids` the upgradable weapons; the
## caller passes the catalogues so this file stays catalogue-free. Returns
## the reward {kind: "coins"/"gems", amount} / {kind: "outfit", id} /
## {kind: "upgrade", id, level}, or {} when no crate is held. An outfit or
## upgrade roll with nothing left to grant falls back to currency, so a
## crate never pays nothing.
func open_victory_crate(rng: RandomNumberGenerator, outfit_ids: Array, weapon_ids: Array) -> Dictionary:
	if victory_crates() <= 0:
		return {}
	data.victory_crates = victory_crates() - 1
	var total := CRATE_WEIGHT_COINS + CRATE_WEIGHT_GEMS + CRATE_WEIGHT_OUTFIT + CRATE_WEIGHT_UPGRADE
	var roll := rng.randi_range(0, total - 1)
	if roll < CRATE_WEIGHT_COINS:
		return _crate_coins(rng)
	roll -= CRATE_WEIGHT_COINS
	if roll < CRATE_WEIGHT_GEMS:
		return _crate_gems(rng)
	roll -= CRATE_WEIGHT_GEMS
	if roll < CRATE_WEIGHT_OUTFIT:
		var pool: Array = []
		for id in outfit_ids:
			if not owns_outfit(str(id)):
				pool.append(str(id))
		if pool.is_empty():
			return _crate_coins(rng, 500)  # every suit owned: a fat purse instead
		var outfit_id: String = pool[rng.randi_range(0, pool.size() - 1)]
		var owned: Array = data.outfits_owned
		owned.append(outfit_id)
		data.outfits_owned = owned
		return {"kind": "outfit", "id": outfit_id}
	var upgradable: Array = []
	for id in weapon_ids:
		if not str(id).is_empty() and weapon_level(str(id)) < WEAPON_UPGRADE_MAX_LEVEL:
			upgradable.append(str(id))
	if upgradable.is_empty():
		return _crate_gems(rng, 10)  # everything maxed: gems instead
	var weapon_id: String = upgradable[rng.randi_range(0, upgradable.size() - 1)]
	var upgrades: Dictionary = data.get("weapon_upgrades", {})
	upgrades[weapon_id] = weapon_level(weapon_id) + 1
	data.weapon_upgrades = upgrades
	return {"kind": "upgrade", "id": weapon_id, "level": weapon_level(weapon_id)}


func _crate_coins(rng: RandomNumberGenerator, flat: int = 0) -> Dictionary:
	var amount := flat if flat > 0 else rng.randi_range(150, 400)
	add_coins(amount)
	return {"kind": "coins", "amount": amount}


func _crate_gems(rng: RandomNumberGenerator, flat: int = 0) -> Dictionary:
	var amount := flat if flat > 0 else rng.randi_range(5, 15)
	add_gems(amount)
	return {"kind": "gems", "amount": amount}


## The adopted primary weapon id ("" = none adopted yet). The weapons
## screen's "adopt" button sets it; MatchConfig.profile_primary maps it to
## the spawn loadout, so it is what the player spawns holding.
func primary_weapon() -> String:
	return str(data.get("primary_weapon", ""))


## Adopts weapon `id` as the primary. Returns whether it took.
func set_primary_weapon(id: String) -> bool:
	if id.is_empty():
		return false
	data.primary_weapon = id
	return true


# --- Wardrobe look (MX1) ---

## The player's clothing look (Wardrobe catalogue ids), always valid.
func wardrobe() -> Dictionary:
	return Wardrobe.normalize(data.get("wardrobe", {}))


## Saves a look (validated through Wardrobe.normalize).
func set_wardrobe(look: Dictionary) -> void:
	data.wardrobe = Wardrobe.normalize(look)


# --- Account id, profile background, custom outfits, weapon skins (v7) ---

## The stable local account id ("MX1-XXXXXX"), generated on first use
## and persisted with the next save. Local only: no server account yet.
func account_id() -> String:
	if not _valid_account_id(str(data.get("account_id", ""))):
		data.account_id = _generate_account_id()
	return str(data.account_id)


func profile_bg() -> String:
	var bg := str(data.get("profile_bg", "lobby"))
	return bg if PROFILE_BGS.has(bg) else "lobby"


func set_profile_bg(id: String) -> bool:
	if not PROFILE_BGS.has(id):
		return false
	data.profile_bg = id
	return true


static func _clean_custom_outfits(raw: Variant) -> Array:
	var out: Array = []
	if not raw is Array:
		return out
	var seen := {}
	for entry in raw:
		if not entry is Dictionary:
			continue
		var outfit_name := str(entry.get("name", "")).strip_edges()
		if outfit_name.is_empty() or seen.has(outfit_name):
			continue
		seen[outfit_name] = true
		out.append({"name": outfit_name.left(24),
				"look": Wardrobe.normalize(entry.get("look", {}))})
		if out.size() >= MAX_CUSTOM_OUTFITS:
			break
	return out


## Saved custom outfits: [{name, look}], newest last.
func custom_outfits() -> Array:
	return _clean_custom_outfits(data.get("custom_outfits", []))


## Saves `look` under `outfit_name` (replacing a same-named outfit).
## False: empty name, or the 12-outfit cap with a new name.
func save_custom_outfit(outfit_name: String, look: Dictionary) -> bool:
	var clean_name := outfit_name.strip_edges().left(24)
	if clean_name.is_empty():
		return false
	var outfits := custom_outfits()
	for i in outfits.size():
		if str(outfits[i].name) == clean_name:
			outfits[i] = {"name": clean_name, "look": Wardrobe.normalize(look)}
			data.custom_outfits = outfits
			return true
	if outfits.size() >= MAX_CUSTOM_OUTFITS:
		return false
	outfits.append({"name": clean_name, "look": Wardrobe.normalize(look)})
	data.custom_outfits = outfits
	return true


func delete_custom_outfit(outfit_name: String) -> bool:
	var outfits := custom_outfits()
	for i in outfits.size():
		if str(outfits[i].name) == outfit_name:
			outfits.remove_at(i)
			data.custom_outfits = outfits
			return true
	return false


static func _clean_weapon_skins(raw: Variant) -> Dictionary:
	var out := {}
	if not raw is Dictionary:
		return out
	for id in raw:
		var skin := str(raw[id])
		if not str(id).is_empty() and WEAPON_SKINS.has(skin) and skin != "default":
			out[str(id)] = skin
	return out


## The chosen skin id for weapon `id` ("default" when none chosen).
func weapon_skin(id: String) -> String:
	var skins: Dictionary = data.get("weapon_skins", {}) \
			if data.get("weapon_skins", {}) is Dictionary else {}
	var skin := str(skins.get(id, "default"))
	return skin if WEAPON_SKINS.has(skin) else "default"


func set_weapon_skin(id: String, skin: String) -> bool:
	if id.is_empty() or not WEAPON_SKINS.has(skin):
		return false
	var skins := _clean_weapon_skins(data.get("weapon_skins", {}))
	if skin == "default":
		skins.erase(id)
	else:
		skins[id] = skin
	data.weapon_skins = skins
	return true


# --- Weekly missions (v7) ---
## Progress is this ISO week's totals minus a baseline snapshot taken
## when the week is first seen. The baseline lives in the save; the
## missions screen claims through Profile.claim_weekly_mission, which
## saves, so a baseline set while viewing is persisted on first claim
## (or any other profile save) — closing the game before any save
## restarts that week's baseline, never double-pays a claim.

## ISO-8601 week key "YYYY-Www" for a YYYY-MM-DD date ("" if invalid).
static func week_key(today: String) -> String:
	var parts := today.split("-")
	if parts.size() != 3:
		return ""
	var unix := Time.get_unix_time_from_datetime_string(today + "T12:00:00")
	if unix <= 0:
		return ""
	var dict := Time.get_datetime_dict_from_unix_time(int(unix))
	# Godot weekday: Sunday=0..Saturday=6. ISO: Monday=1..Sunday=7.
	var iso_day := int(dict.weekday)
	iso_day = 7 if iso_day == 0 else iso_day
	# The Thursday of this week decides the ISO year and week number.
	var thursday := int(unix) + (4 - iso_day) * 86400
	var thu := Time.get_datetime_dict_from_unix_time(thursday)
	var jan1 := Time.get_unix_time_from_datetime_string(
			"%04d-01-01T12:00:00" % int(thu.year))
	var week := int((thursday - int(jan1)) / (7 * 86400)) + 1
	return "%04d-W%02d" % [int(thu.year), week]


func _weekly_totals() -> Dictionary:
	var s := stats()
	return {"kills": total_kills(), "wins": int(s.get("wins", 0)),
			"matches": int(s.get("matches", 0)),
			"headshots": int(s.get("headshot_kills", 0))}


## This week's mission progress: {week, kills, wins, matches, headshots,
## claimed}. Rolls the baseline over when the week changes.
func weekly_progress(today: String) -> Dictionary:
	var week := week_key(today)
	var totals := _weekly_totals()
	var weekly: Dictionary = data.get("weekly", {}) \
			if data.get("weekly", {}) is Dictionary else {}
	if str(weekly.get("week", "")) != week or not weekly.get("base", null) is Dictionary:
		weekly = {"week": week, "base": totals.duplicate(), "claimed": []}
		data.weekly = weekly
	var base: Dictionary = weekly.base
	var out := {"week": week, "claimed": Array(weekly.get("claimed", [])).duplicate()}
	for k in totals:
		out[k] = maxi(int(totals[k]) - int(base.get(k, 0)), 0)
	return out


## Claims weekly mission `id` for `reward` Shadat, once per week.
## Eligibility (progress >= target) is the caller's check.
func claim_weekly_mission(id: String, reward: int, today: String) -> bool:
	if id.is_empty() or reward <= 0:
		return false
	var progress := weekly_progress(today)
	if Array(progress.claimed).has(id):
		return false
	var weekly: Dictionary = data.weekly
	var claimed: Array = Array(weekly.get("claimed", []))
	claimed.append(id)
	weekly["claimed"] = claimed
	data.weekly = weekly
	add_coins(reward)
	return true
