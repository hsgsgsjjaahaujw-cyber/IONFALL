extends GutTest
## Profile persistence, migrations, XP and idempotent results (PLAN §3.13).

const PATH := "user://test_profile.save"
const FIXTURES := "res://tests/fixtures/"


func _row(overrides: Dictionary = {}) -> Dictionary:
	var row := {"id": 5, "bot": false, "name": "Me", "score": 10, "ticks_played": 6000, "weapon_kills": {&"pulse_rifle": 8}}
	for k in Protocol.RESULT_COUNTERS:
		row[k] = 0
	row.merge(overrides, true)
	return row


func _results(row: Dictionary, winner: int = 5, humans: int = 2, id: String = "aa-01") -> Dictionary:
	return {"result_id": id, "winner": winner, "humans": humans, "players": [row]}


func test_round_trip_and_checksum() -> void:
	var p := ProfileData.fresh()
	p.apply_results(_results(_row({"kills": 10})), 5)
	var parsed := ProfileData.from_text(p.to_text())
	assert_false(parsed.is_empty())
	assert_eq(parsed.profile.xp(), p.xp())
	assert_eq(parsed.profile.stats().vs_players.kills, 10)
	var tampered := p.to_text().replace("\\\"kills\\\":10", "\\\"kills\\\":99")
	assert_ne(tampered, p.to_text(), "the test really changed the payload")
	assert_true(ProfileData.from_text(tampered).is_empty(), "checksum mismatch rejected")
	assert_true(ProfileData.from_text("{not json").is_empty())


func test_xp_formula() -> void:
	# 10 kills (4 vs bots) + 3 assists (1 vs bot) + 100 s, completed win with 2 humans.
	var row := _row({"kills": 10, "kills_vs_bots": 4, "assists": 3, "assists_vs_bots": 1})
	assert_eq(ProfileData.xp_for(row, true, true, 2), 6 * 10 + 4 * 5 + 2 * 5 + 1 * 2 + 10 + 30 + 100)
	assert_eq(ProfileData.xp_for(row, true, true, 1), 6 * 10 + 4 * 5 + 2 * 5 + 1 * 2 + 10 + 65, "bonuses halved under 2 humans")
	assert_eq(ProfileData.xp_for(row, false, false, 2), 6 * 10 + 4 * 5 + 2 * 5 + 1 * 2 + 10, "incomplete: no bonus")


func test_results_apply_once() -> void:
	var p := ProfileData.fresh()
	var r := _results(_row({"kills": 3, "deaths": 2, "deaths_vs_bots": 1, "shots": 40, "hits": 12}))
	var gained := p.apply_results(r, 5)
	assert_gt(gained, 0)
	assert_eq(p.apply_results(r, 5), -1, "same result id is ignored")
	var s := p.stats()
	assert_eq([s.matches, s.wins, s.vs_players.deaths, s.vs_bots.deaths, s.shots, s.hits], [1, 1, 1, 1, 40, 12])
	assert_eq(s.weapon_kills.pulse_rifle, 8)


func test_applied_ids_are_capped() -> void:
	var p := ProfileData.fresh()
	for i in ProfileData.MAX_APPLIED_IDS + 20:
		p.apply_results(_results(_row(), 5, 2, "id-%d" % i), 5)
	assert_eq(p.data.applied_results.size(), ProfileData.MAX_APPLIED_IDS)
	assert_eq(p.stats().matches, ProfileData.MAX_APPLIED_IDS + 20)
	assert_eq(p.stats().win_streak, ProfileData.MAX_APPLIED_IDS + 20, "every capped-id match was a win")
	assert_eq(p.stats().best_win_streak, ProfileData.MAX_APPLIED_IDS + 20)
	assert_eq(p.stats().losses, 0)


func test_incomplete_and_unconfirmed() -> void:
	var p := ProfileData.fresh()
	p.apply_results(_results(_row({"kills": 2})), 5, false, false)
	assert_eq(p.stats().matches_incomplete, 1)
	assert_eq(p.stats().matches, 0)
	assert_eq(p.stats().wins, 0, "no win for an incomplete match")
	assert_eq(p.stats().losses, 0, "no loss for an incomplete match")
	assert_eq(p.stats().win_streak, 0)
	assert_eq(p.data.unconfirmed_results, 1)


func test_losses_and_win_streaks() -> void:
	var p := ProfileData.fresh()
	assert_eq([p.stats().losses, p.stats().win_streak, p.stats().best_win_streak], [0, 0, 0],
			"fresh profile starts clean")
	p.apply_results(_results(_row(), 5, 2, "w-1"), 5)
	p.apply_results(_results(_row(), 5, 2, "w-2"), 5)
	assert_eq([p.stats().wins, p.stats().losses, p.stats().win_streak, p.stats().best_win_streak],
			[2, 0, 2, 2], "two completed wins build the streak")
	p.apply_results(_results(_row(), 5, 2, "partial"), 5, false)  # incomplete
	assert_eq([p.stats().matches, p.stats().losses, p.stats().win_streak], [2, 0, 2],
			"an incomplete match neither breaks nor extends the streak")
	p.apply_results(_results(_row(), 5, 2, "w-3"), 5)
	assert_eq([p.stats().win_streak, p.stats().best_win_streak], [3, 3])
	p.apply_results(_results(_row(), 9, 2, "l-1"), 5)  # someone else won
	assert_eq([p.stats().wins, p.stats().losses, p.stats().win_streak, p.stats().best_win_streak],
			[3, 1, 0, 3], "a completed loss counts and resets the streak, best kept")
	p.apply_results(_results(_row(), 5, 2, "w-4"), 5)
	assert_eq([p.stats().win_streak, p.stats().best_win_streak], [1, 3],
			"the streak rebuilds from zero without lowering the best")
	assert_eq(p.apply_results(_results(_row(), 5, 2, "w-4"), 5), -1, "same result id")
	assert_eq(p.stats().win_streak, 1, "re-applying extends nothing")
	var parsed := ProfileData.from_text(p.to_text())
	assert_eq([parsed.profile.stats().losses, parsed.profile.stats().win_streak,
			parsed.profile.stats().best_win_streak], [1, 1, 3], "losses and streaks survive save/load")


func test_v5_save_migrates_losses_and_streaks() -> void:
	# A v5 save: no losses/streak keys; losses derive from matches - wins,
	# the streaks start at 0 (the order of past results is unknown).
	var p := ProfileData.fresh()
	p.data.version = 5
	p.data.stats.matches = 10
	p.data.stats.wins = 4
	p.data.stats.erase("losses")
	p.data.stats.erase("win_streak")
	p.data.stats.erase("best_win_streak")
	var parsed := ProfileData.from_text(p.to_text())
	assert_false(parsed.is_empty())
	assert_eq(int(parsed.profile.data.version), ProfileData.SCHEMA_VERSION)
	assert_eq([parsed.profile.stats().losses, parsed.profile.stats().win_streak,
			parsed.profile.stats().best_win_streak], [6, 0, 0], "losses derived, streaks fresh")
	# Wins past matches (a corrupt/hand-edited save) never derive negative losses.
	p.data.stats.matches = 2
	p.data.stats.wins = 5
	parsed = ProfileData.from_text(p.to_text())
	assert_eq(parsed.profile.stats().losses, 0, "derived losses clamp at zero")
	# Values already present are kept, with best covering the current streak.
	p.data.stats.matches = 10
	p.data.stats.wins = 4
	p.data.stats.losses = 3
	p.data.stats.win_streak = 2
	p.data.stats.best_win_streak = 1
	parsed = ProfileData.from_text(p.to_text())
	assert_eq([parsed.profile.stats().losses, parsed.profile.stats().win_streak,
			parsed.profile.stats().best_win_streak], [3, 2, 2], "existing values kept and clamped sane")
	# The shipped v5 fixture (1 completed match, won) migrates the same way,
	# while the v6 fixture keeps its recorded streak.
	var v5 := ProfileData.from_text(FileAccess.get_file_as_string(FIXTURES + "profile_v5.json"))
	assert_eq([v5.profile.stats().losses, v5.profile.stats().win_streak,
			v5.profile.stats().best_win_streak], [0, 0, 0], "v5 fixture: no losses, streaks fresh")
	var v6 := ProfileData.from_text(FileAccess.get_file_as_string(FIXTURES + "profile_v6.json"))
	assert_eq([v6.profile.stats().losses, v6.profile.stats().win_streak,
			v6.profile.stats().best_win_streak], [0, 1, 1], "v6 fixture keeps its streak")


func test_stat_helpers() -> void:
	var p := ProfileData.fresh()
	assert_eq([p.total_kills(), p.total_deaths()], [0, 0])
	assert_almost_eq(p.kd_ratio(), 0.0, 0.0001, "no kills, no deaths")
	assert_almost_eq(p.win_rate(), 0.0, 0.0001, "no completed matches")
	assert_eq(p.top_weapon(), "", "no weapon kills yet")
	# Win: 10 kills (4 vs bots), 6 deaths (2 vs bots, 1 suicide).
	p.apply_results(_results(_row({"kills": 10, "kills_vs_bots": 4, "deaths": 6,
			"deaths_vs_bots": 2, "suicides": 1,
			"weapon_kills": {&"pulse_rifle": 3, &"lmg": 5}}), 5, 2, "h-1"), 5)
	# Loss: 2 more kills, no deaths; pulse_rifle catches lmg at 5.
	p.apply_results(_results(_row({"kills": 2,
			"weapon_kills": {&"pulse_rifle": 2}}), 9, 2, "h-2"), 5)
	assert_eq(p.total_kills(), 12, "players + bots")
	assert_eq(p.total_deaths(), 6, "players + bots + suicides")
	assert_almost_eq(p.kd_ratio(), 2.0, 0.0001)
	assert_almost_eq(p.win_rate(), 0.5, 0.0001, "1 win of 2 completed")
	assert_eq(p.top_weapon(), "lmg", "tie at 5 kills goes to the alphabetically first id")
	p.apply_results(_results(_row({"kills": 1,
			"weapon_kills": {&"pulse_rifle": 1}}), 5, 2, "h-3"), 5)
	assert_eq(p.top_weapon(), "pulse_rifle", "6 kills beats 5")
	assert_almost_eq(p.win_rate(), 2.0 / 3.0, 0.0001)
	# No deaths yet: K/D is the kill count, never infinity.
	var flawless := ProfileData.fresh()
	flawless.apply_results(_results(_row({"kills": 5}), 5, 2, "h-4"), 5)
	assert_eq(flawless.total_deaths(), 0)
	assert_almost_eq(flawless.kd_ratio(), 5.0, 0.0001)
	assert_almost_eq(flawless.win_rate(), 1.0, 0.0001)


func test_levels() -> void:
	assert_eq(ProfileData.level_for(0).level, 1)
	assert_eq(ProfileData.level_for(499).level, 1)
	assert_eq(ProfileData.level_for(500).level, 2)
	assert_eq(ProfileData.level_for(500 + 600).level, 3)


func test_newer_schema_is_read_only() -> void:
	var p := ProfileData.fresh()
	p.data.version = ProfileData.SCHEMA_VERSION + 1
	var parsed := ProfileData.from_text(p.to_text())
	assert_true(parsed.newer)


func test_every_fixture_migrates_to_current() -> void:
	var dir := DirAccess.open(FIXTURES)
	var found := 0
	for f in dir.get_files():
		if not f.begins_with("profile_v") or not f.ends_with(".json"):
			continue
		found += 1
		var parsed := ProfileData.from_text(FileAccess.get_file_as_string(FIXTURES + f))
		assert_false(parsed.is_empty(), "%s loads" % f)
		assert_eq(int(parsed.profile.data.version), ProfileData.SCHEMA_VERSION, "%s migrated" % f)
		assert_gt(parsed.profile.stats().vs_players.kills, 0, "%s keeps its stats" % f)
		var s: Dictionary = parsed.profile.stats()
		for k in ["losses", "win_streak", "best_win_streak"]:
			assert_true(s.has(k), "%s has stats.%s" % [f, k])
		assert_eq(s.losses, s.matches - s.wins, "%s: completed = wins + losses" % f)
		assert_gte(s.best_win_streak, s.win_streak, "%s: best streak covers current" % f)
	assert_gte(found, ProfileData.SCHEMA_VERSION, "a fixture for every schema version")


func test_corrupt_save_falls_back_to_backup() -> void:
	var p := ProfileData.fresh()
	p.apply_results(_results(_row({"kills": 1}), 5, 2, "first"), 5)
	AtomicFile.write_text(PATH, p.to_text())
	p.apply_results(_results(_row({"kills": 1}), 5, 2, "second"), 5)
	AtomicFile.write_text(PATH, p.to_text())
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("garbage")
	f.close()
	var text := AtomicFile.read_text(PATH, func(t: String) -> bool: return not ProfileData.from_text(t).is_empty())
	assert_eq(ProfileData.from_text(text).profile.stats().vs_players.kills, 1, "the backup (one match) loads")
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + suffix))


func test_weapon_upgrades_buy_costs_and_max() -> void:
	var p := ProfileData.fresh()
	assert_eq(p.weapon_level("pulse_rifle"), 1, "base level")
	assert_eq(p.weapon_upgrade_cost("pulse_rifle"), 200)
	p.add_coins(10000)
	var coins_before := p.coins()
	for level in range(2, ProfileData.WEAPON_UPGRADE_MAX_LEVEL + 1):
		assert_true(p.upgrade_weapon("pulse_rifle"), "buy to level %d" % level)
		assert_eq(p.weapon_level("pulse_rifle"), level)
	# Trial (Wardrobe.TRIAL_UNLOCK_ALL, phase 5): upgrades are free to try;
	# the costs above are what re-locking will charge (200+400+700+1100).
	assert_eq(coins_before - p.coins(), 0 if Wardrobe.TRIAL_UNLOCK_ALL else 2400, "total cost 1->5")
	assert_eq(p.weapon_upgrade_cost("pulse_rifle"), -1, "max level has no next cost")
	assert_false(p.upgrade_weapon("pulse_rifle"), "cannot buy past max")
	assert_false(p.upgrade_weapon(""), "empty id rejected")


func test_weapon_upgrade_needs_coins_and_persists() -> void:
	var p := ProfileData.fresh()  # STARTER_COINS only
	assert_true(p.upgrade_weapon("flux_smg"), "200 of the starter 300")
	if Wardrobe.TRIAL_UNLOCK_ALL:
		# Trial: the next level is free too, coins untouched.
		assert_true(p.upgrade_weapon("flux_smg"), "trial upgrade is free")
		assert_eq(p.weapon_level("flux_smg"), 3)
		assert_eq(p.coins(), ProfileData.STARTER_COINS, "trial spends nothing")
		p = ProfileData.fresh()
		assert_true(p.upgrade_weapon("flux_smg"))
	else:
		assert_false(p.upgrade_weapon("flux_smg"), "next level costs 400 > 100 left")
	assert_eq(p.weapon_level("flux_smg"), 2, "level after one buy")
	var parsed := ProfileData.from_text(p.to_text())
	assert_eq(parsed.profile.weapon_level("flux_smg"), 2, "level survives save/load")
	assert_eq(parsed.profile.weapon_level("rail_sniper"), 1, "other weapons stay base")


func test_weapon_upgrade_formulas() -> void:
	assert_almost_eq(ProfileData.weapon_damage_multiplier(1), 1.0, 0.0001)
	assert_almost_eq(ProfileData.weapon_damage_multiplier(5), 1.24, 0.0001, "+6% x4")
	assert_almost_eq(ProfileData.weapon_damage_multiplier(99), 1.24, 0.0001, "clamped")
	assert_eq(ProfileData.weapon_mag_bonus(36, 1), 0)
	assert_eq(ProfileData.weapon_mag_bonus(36, 5), 12, "36 + 32% rounded")
	assert_eq(ProfileData.weapon_mag_bonus(0, 5), 0, "melee has no magazine")


func test_win_grants_one_victory_crate_once() -> void:
	var p := ProfileData.fresh()
	assert_eq(p.victory_crates(), 0)
	p.apply_results(_results(_row(), 5, 2, "win-1"), 5)
	assert_eq(p.victory_crates(), 1, "a completed win grants a crate")
	assert_eq(p.apply_results(_results(_row(), 5, 2, "win-1"), 5), -1, "same result id")
	assert_eq(p.victory_crates(), 1, "re-applying grants no second crate")
	p.apply_results(_results(_row(), 9, 2, "loss-1"), 5)  # someone else won
	assert_eq(p.victory_crates(), 1, "a loss grants nothing")
	p.apply_results(_results(_row(), 5, 2, "partial-1"), 5, false)  # incomplete
	assert_eq(p.victory_crates(), 1, "an incomplete match grants nothing")
	# Team win counts too.
	var team := _results(_row({"team": 1}), 9, 4, "team-win")
	team["winner_team"] = 1
	p.apply_results(team, 5)
	assert_eq(p.victory_crates(), 2, "a team win grants a crate")
	var parsed := ProfileData.from_text(p.to_text())
	assert_eq(parsed.profile.victory_crates(), 2, "crates survive save/load")


func test_open_victory_crate_pays_every_kind() -> void:
	var kinds := {}
	for seed in 400:
		var p := ProfileData.fresh()
		p.data.victory_crates = 1
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var reward := p.open_victory_crate(rng, Outfits.crate_pool_ids(), ["pulse_rifle", "lmg"])
		assert_false(reward.is_empty(), "seed %d pays" % seed)
		assert_eq(p.victory_crates(), 0, "the crate is consumed")
		kinds[reward.kind] = int(kinds.get(reward.kind, 0)) + 1
		match reward.kind:
			"coins":
				assert_between(int(reward.amount), 150, 400)
				assert_eq(p.coins(), ProfileData.STARTER_COINS + int(reward.amount))
			"gems":
				assert_between(int(reward.amount), 5, 15)
				assert_eq(p.gems(), int(reward.amount))
			"outfit":
				assert_true(p.owns_outfit(reward.id), "the suit is owned")
				assert_eq(int(Outfits.by_id(reward.id).get("gems", 0)), 0,
						"legendary gem suits never drop from crates")
			"upgrade":
				assert_eq(p.weapon_level(reward.id), 2, "a free level, no Shadat spent")
				assert_eq(p.coins(), ProfileData.STARTER_COINS)
	for kind in ["coins", "gems", "outfit", "upgrade"]:
		assert_gt(int(kinds.get(kind, 0)), 0, "kind %s drops" % kind)
	var empty := ProfileData.fresh()
	assert_true(empty.open_victory_crate(RandomNumberGenerator.new(), [], []).is_empty(),
			"no crate held: no reward")


func test_crate_fallbacks_when_nothing_left_to_grant() -> void:
	# Every crate suit owned and every weapon maxed: currency, never nothing.
	for seed in 200:
		var p := ProfileData.fresh()
		p.data.victory_crates = 1
		p.data.outfits_owned = Outfits.crate_pool_ids()
		p.data.weapon_upgrades = {"pulse_rifle": ProfileData.WEAPON_UPGRADE_MAX_LEVEL}
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var reward := p.open_victory_crate(rng, Outfits.crate_pool_ids(), ["pulse_rifle"])
		assert_true(reward.kind in ["coins", "gems"], "seed %d falls back to currency" % seed)
		assert_gt(int(reward.amount), 0)


func test_gems_buy_crates_and_legendary_outfits() -> void:
	var p := ProfileData.fresh()
	assert_eq(p.gems(), 0)
	assert_false(p.buy_crate_with_gems(), "no gems, no crate")
	p.add_gems(200)
	assert_true(p.buy_crate_with_gems())
	assert_eq(p.gems(), 200 - ProfileData.CRATE_GEM_PRICE)
	assert_eq(p.victory_crates(), 1)
	var knight := Outfits.by_id("golden_knight")
	assert_gt(int(knight.get("gems", 0)), 0, "the legendary suit is gem-priced")
	var coins_before := p.coins()
	assert_true(p.buy_outfit("golden_knight", int(knight.price), int(knight.gems)))
	assert_true(p.owns_outfit("golden_knight"))
	assert_eq(p.coins(), coins_before, "gems paid, not Shadat")
	assert_eq(p.gems(), 200 - ProfileData.CRATE_GEM_PRICE - int(knight.gems))
	assert_false(p.spend_gems(9999), "cannot overspend gems")
	var parsed := ProfileData.from_text(p.to_text())
	assert_eq(parsed.profile.gems(), p.gems(), "gems survive save/load")
	assert_true(parsed.profile.owns_outfit("golden_knight"))


func test_adopted_primary_weapon() -> void:
	var p := ProfileData.fresh()
	assert_eq(p.primary_weapon(), "", "none adopted yet")
	assert_false(p.set_primary_weapon(""), "empty id rejected")
	assert_true(p.set_primary_weapon("lmg"))
	assert_eq(p.primary_weapon(), "lmg")
	var parsed := ProfileData.from_text(p.to_text())
	assert_eq(parsed.profile.primary_weapon(), "lmg", "adoption survives save/load")
	# The M249 is a choosable primary and maps to its loadout index.
	assert_eq(Loadouts.PRIMARIES[Loadouts.index_of_id("lmg")].id, &"lmg")
	assert_eq(Loadouts.index_of_id("rail_sniper"), -1, "power weapons cannot be adopted")
	# MatchConfig spawns the adopted weapon, ahead of the Settings pick.
	var saved_data: Dictionary = Profile.data.data.duplicate(true)
	var saved_primary: Variant = Settings.get_value("profile", "primary")
	Profile.data = p
	Settings.set_value("profile", "primary", 0)
	assert_eq(MatchConfig.profile_primary(), Loadouts.index_of_id("lmg"),
			"adopted M249 is the spawn primary")
	Profile.data.data = saved_data
	Settings.set_value("profile", "primary", saved_primary)


func test_v7_account_bg_outfits_and_weapon_skins() -> void:
	var p := ProfileData.fresh()
	var id := p.account_id()
	assert_true(id.begins_with("MX1-") and id.length() == 10, "account id shape")
	assert_eq(p.account_id(), id, "account id is stable")
	assert_eq(p.profile_bg(), "lobby")
	assert_true(p.set_profile_bg("desert"))
	assert_false(p.set_profile_bg("nope"), "unknown background rejected")
	assert_true(p.save_custom_outfit("طقمي", Wardrobe.default_look()))
	assert_true(p.save_custom_outfit("طقمي", {"head": "helmet"}), "same name replaces")
	assert_eq(p.custom_outfits().size(), 1)
	assert_eq(str(p.custom_outfits()[0].look.head), "helmet")
	assert_false(p.save_custom_outfit("  ", {}), "empty name rejected")
	assert_eq(p.weapon_skin("pulse_rifle"), "default")
	assert_true(p.set_weapon_skin("pulse_rifle", "violet"))
	assert_false(p.set_weapon_skin("pulse_rifle", "rainbow"), "unknown skin rejected")
	var parsed := ProfileData.from_text(p.to_text())
	assert_eq(parsed.profile.account_id(), id, "id survives save/load")
	assert_eq(parsed.profile.profile_bg(), "desert")
	assert_eq(parsed.profile.custom_outfits().size(), 1)
	assert_eq(parsed.profile.weapon_skin("pulse_rifle"), "violet")
	# The v7 fixture loads with its recorded values; a v6 save migrates
	# and gains a generated id plus empty v7 collections.
	var v7 := ProfileData.from_text(FileAccess.get_file_as_string(FIXTURES + "profile_v7.json"))
	assert_eq(v7.profile.account_id(), "MX1-TEST42")
	assert_eq(v7.profile.profile_bg(), "desert")
	var v6 := ProfileData.from_text(FileAccess.get_file_as_string(FIXTURES + "profile_v6.json"))
	assert_true(v6.profile.account_id().begins_with("MX1-"), "v6 save gains an id")
	assert_eq(v6.profile.custom_outfits().size(), 0)


func test_weekly_missions_progress_and_claim() -> void:
	# 2026-12-28 is a Monday; 2027-01-04 starts the next ISO week.
	assert_eq(ProfileData.week_key("2026-12-28"), "2026-W53")
	assert_ne(ProfileData.week_key("2026-12-28"), ProfileData.week_key("2027-01-04"),
			"a week later is a different ISO week")
	assert_eq(ProfileData.week_key("2026-12-28"), ProfileData.week_key("2027-01-03"),
			"Sunday still belongs to the same ISO week")
	var p := ProfileData.fresh()
	p.apply_results(_results(_row({"kills": 10, "headshot_kills": 2}), 5, 2, "w-1"), 5)
	var first := p.weekly_progress("2026-12-28")
	assert_eq(int(first.kills), 0, "baseline is taken when the week is first seen")
	p.apply_results(_results(_row({"kills": 7, "headshot_kills": 1}), 5, 2, "w-2"), 5)
	var progress := p.weekly_progress("2026-12-30")
	assert_eq([int(progress.kills), int(progress.wins), int(progress.matches),
			int(progress.headshots)], [7, 1, 1, 1], "only this week's gains count")
	var coins_before := p.coins()
	assert_true(p.claim_weekly_mission("weekly_kills_25", 300, "2026-12-30"))
	assert_eq(p.coins(), coins_before + 300)
	assert_false(p.claim_weekly_mission("weekly_kills_25", 300, "2026-12-31"),
			"no double claim in the same week")
	# Next week: progress resets and the mission can be claimed again.
	var next := p.weekly_progress("2027-01-04")
	assert_eq(int(next.kills), 0, "new week, new baseline")
	assert_true(p.claim_weekly_mission("weekly_kills_25", 300, "2027-01-04"))
