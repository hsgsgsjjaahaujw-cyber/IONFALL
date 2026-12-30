extends GutTest
## Elimination (last survivor): nobody respawns — player or bots — the
## match ends when at most one combatant stands (none standing is a draw),
## the time limit picks the leading survivor, the bot field is frozen
## during play and a late joiner/reconnect starts eliminated.

const PULSE := preload("res://data/weapons/pulse_rifle.tres")

var server: ServerSession
var world: SimWorld


func before_each() -> void:
	add_child_autofree(SimHarness.make_arena())
	await wait_physics_frames(2)
	server = ServerSession.new()
	server.game_mode = GameMode.ELIM
	add_child_autofree(server)
	var err := server.start(-1, SimHarness.MOVEMENT, SimHarness.loadout(), TestArenaLayout.spawn_points())
	assert_eq(err, OK)
	world = server.world


func _fill(bots: int) -> void:
	server.add_local_player("Host")
	server.bot_fill = 1 + bots
	server.update_bot_fill()


func _tick(n: int = 1) -> void:
	for i in n:
		server._physics_process(0.0)


func _play(ends_in: int = 100000) -> void:
	server._set_phase(MatchPhase.PLAYING, world.tick + ends_in)


func _bots_alive() -> Array:
	var out := []
	for id in server.bots:
		if world.players[id].state.alive:
			out.append(world.players[id])
	return out


func _results() -> Array:
	return server.drain_host_events().filter(func(e: Dictionary) -> bool: return e.type == "results")


func test_mode_id_wire_and_no_respawn() -> void:
	assert_eq(GameMode.from_id("elim"), GameMode.ELIM)
	assert_eq(GameMode.IDS[GameMode.ELIM], "elim")
	assert_false(GameMode.is_team_mode(GameMode.ELIM))
	assert_false(world.respawn_enabled)
	assert_gt(GameMode.respawn_ticks(GameMode.ELIM), Balance.MODES.team_respawn_ticks)
	_fill(2)
	var bytes := Protocol.encode_roster(1, server.roster(), server.game_mode, world.team_scores)
	var roster := Protocol.decode_roster(bytes)
	assert_eq(roster.mode, GameMode.ELIM, "the mode index rides the roster")


func test_dead_stay_dead_and_last_standing_wins() -> void:
	_fill(3)
	_play()
	var host: SimPlayer = world.players[ServerSession.LOCAL_PLAYER_ID]
	var bots := _bots_alive()
	world._kill(host, bots[0].net_id, PULSE, false)
	world._kill(bots[1], host.net_id, PULSE, false)
	_tick(Balance.MODES.ffa_respawn_ticks + 60)
	assert_false(host.state.alive, "the player does not respawn")
	assert_false(bots[1].state.alive, "bots do not respawn")
	assert_eq(host.state.respawn_tick, SimWorld.NO_RESPAWN_TICK)
	assert_eq(server.phase, MatchPhase.PLAYING, "two still stand")
	world._kill(bots[2], host.net_id, PULSE, false)
	_tick()
	assert_eq(server.phase, MatchPhase.POST_MATCH)
	var results := _results()
	assert_eq(results.size(), 1)
	assert_eq(results[0].mode, GameMode.ELIM)
	assert_eq(results[0].winner, bots[0].net_id, "the last survivor wins")
	assert_eq(results[0].players[0].id, bots[0].net_id, "the winner heads the table")
	# The next match brings everyone back.
	world.reset_match(123)
	assert_true(world.players.values().all(func(p: SimPlayer) -> bool: return p.state.alive))


func test_last_two_dying_together_is_a_draw() -> void:
	_fill(1)
	_play()
	var host: SimPlayer = world.players[ServerSession.LOCAL_PLAYER_ID]
	var bot: SimPlayer = _bots_alive()[0]
	world._kill(host, bot.net_id, PULSE, false)
	world._kill(bot, host.net_id, PULSE, false)
	_tick()
	assert_eq(server.phase, MatchPhase.POST_MATCH)
	assert_eq(_results()[0].winner, 0, "nobody standing: draw")


func test_time_limit_picks_leading_survivor_not_dead_leader() -> void:
	_fill(2)
	_play(5)
	var host: SimPlayer = world.players[ServerSession.LOCAL_PLAYER_ID]
	var bots := _bots_alive()
	world._kill(bots[0], host.net_id, PULSE, false)
	world.scores[bots[0].net_id] = 5  # the dead kill leader must not win
	_tick(10)
	assert_eq(server.phase, MatchPhase.POST_MATCH)
	assert_eq(_results()[0].winner, host.net_id)


func test_tied_time_limit_goes_to_sudden_death() -> void:
	_fill(2)
	_play(5)
	_tick(10)
	assert_eq(server.phase, MatchPhase.SUDDEN_DEATH, "survivors tied on score")
	var host: SimPlayer = world.players[ServerSession.LOCAL_PLAYER_ID]
	world._kill(_bots_alive()[0], host.net_id, PULSE, false)
	_tick()
	assert_eq(server.phase, MatchPhase.POST_MATCH, "the next score decides")
	assert_eq(_results()[0].winner, host.net_id)


func test_bot_field_frozen_during_play() -> void:
	_fill(2)
	_play()
	server.bot_fill = 8
	server.update_bot_fill()
	assert_eq(server.bots.size(), 2, "no fresh bots mid-elimination")
	server.bot_fill = 1
	server.update_bot_fill()
	assert_eq(server.bots.size(), 2, "no bot removed for a joiner either")
	server._set_phase(MatchPhase.POST_MATCH, world.tick + 100000)
	server.bot_fill = 4
	server.update_bot_fill()
	assert_eq(server.bots.size(), 3, "fill resumes for the next match")


func test_late_joiner_starts_eliminated() -> void:
	_fill(2)
	_play()
	var c := ServerSession.Client.new()
	c.id = 99
	c.player_id = 50
	c.name = "Late"
	server.clients[99] = c
	server._on_message(99, Protocol.encode_loaded(server.match_id))
	assert_true(world.players.has(50))
	assert_false(world.players[50].state.alive, "no fresh life mid-elimination")
	_tick(10)
	assert_eq(server.phase, MatchPhase.PLAYING, "the match goes on without them")
