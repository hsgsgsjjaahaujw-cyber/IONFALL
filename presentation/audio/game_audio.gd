class_name GameAudio
extends Node3D
## In-match sound (PLAN §3.12): a pool of 32 voices with per-category caps
## and priorities, occlusion v1 (one ray per sound start and every 100 ms
## for longer sounds, ≤ 16 rays per frame; occluded sounds go through the
## Occluded bus), footsteps from movement state, and captions for important
## cues. Sounds are driven by simulation events that the caller has already
## de-duplicated by event id (PLAN §3.1).

signal caption(text: String)
## A player was thrown by a jump pad at `at` (seen from movement state).
signal launched(at: Vector3)

const DIR := "res://audio/generated/"
const MAX_VOICES := 32
const CAPS := {"Weapons": 8, "Footsteps": 6, "World": 8, "UI": 4}
const MAX_RAYS_PER_FRAME := 16
const OCCLUSION_INTERVAL := 0.1
const STRIDE := {"walk": 1.9, "sprint": 2.6}
const BELOW_METRES := 2.5  ## sounds this far under the listener get the Below bus
## Take-offs faster than any jump (6 m/s) come from a jump pad.
const PAD_LAUNCH_SPEED := 8.0
## Per-weapon voice (MX1): the generated shots share one synthesis recipe,
## so each weapon is given its own character at play time instead of new
## audio files — pitch (also stretches/shortens the shot), volume, the 3D
## attenuation low-pass cutoff, how far it carries (unit/range), an
## optional layered sub-boom from an existing stream, and scheduled echo
## repeats [delay s, volume dB, pitch factor] for the heavy guns.
## Keyed by stream name (the arc launcher's stream is "arc_launch").
const WEAPON_PROFILES := {
	# Reference energy rifle: unprocessed.
	"pulse_rifle": {"pitch": 1.0, "volume": 0.0, "cutoff": 20500.0, "unit": 6.0, "range": 70.0},
	# Sharper and snappier, so the triple tap reads as its own gun.
	"burst_rifle": {"pitch": 1.18, "volume": -1.0, "cutoff": 18000.0, "unit": 6.0, "range": 70.0},
	# Light, fast buzz that fades sooner than the rifles.
	"flux_smg": {"pitch": 1.38, "volume": -3.5, "cutoff": 11000.0, "unit": 4.5, "range": 48.0},
	# Explosive boom: pitched down, muffled top, a short sub-boom layered
	# under it and one dull slap-back echo.
	"scatter_gun": {"pitch": 0.7, "volume": 3.0, "cutoff": 5200.0, "unit": 9.0, "range": 85.0,
			"layer": ["explosion", -13.0, 1.7], "echoes": [[0.16, -18.0, 0.92]]},
	# Deep crack heard across the map, with a rolling two-step echo.
	"rail_sniper": {"pitch": 0.8, "volume": 2.5, "cutoff": 8500.0, "unit": 11.0, "range": 130.0,
			"echoes": [[0.19, -11.0, 0.94], [0.42, -19.0, 0.88]]},
	# Sharp, bright crack.
	"mag_pistol": {"pitch": 1.28, "volume": -0.5, "cutoff": 20500.0, "unit": 5.0, "range": 60.0},
	# Heavy thump launch: lowest pitch, darkest filter, sub layer + echo.
	"arc_launch": {"pitch": 0.62, "volume": 2.0, "cutoff": 4200.0, "unit": 9.0, "range": 90.0,
			"layer": ["explosion", -16.0, 1.2], "echoes": [[0.28, -17.0, 0.9]]},
	# Dull throw whoosh, kept close and quiet-ish.
	"frag_grenade": {"pitch": 0.88, "volume": 1.0, "cutoff": 7000.0, "unit": 5.0, "range": 55.0},
	# Heavy belt-fed chug: pitched down from the rifle stream it reuses,
	# louder and carrying further, with a dull sub layer under each shot.
	"lmg": {"pitch": 0.82, "volume": 1.5, "cutoff": 9000.0, "unit": 7.5, "range": 80.0,
			"layer": ["explosion", -19.0, 1.9]},
	# Violet energy zap: bright and high over the rifle stream it reuses,
	# with a short sci-fi slap-back so it never reads as the M416.
	"void_rifle": {"pitch": 1.22, "volume": -0.5, "cutoff": 16000.0, "unit": 6.5, "range": 75.0,
			"echoes": [[0.09, -20.0, 1.15]]},
	# P90 buzz: the highest, lightest voice, gone within a street or two.
	"storm_pistol": {"pitch": 1.52, "volume": -4.5, "cutoff": 9500.0, "unit": 4.0, "range": 42.0},
	# Short swing, only really audible up close.
	"melee": {"pitch": 0.92, "volume": 1.0, "cutoff": 9000.0, "unit": 4.0, "range": 40.0},
}
## Weapon id -> stream name, where they differ.
const WEAPON_STREAMS := {"arc_launcher": "arc_launch", "lmg": "pulse_rifle",
		"void_rifle": "pulse_rifle", "storm_pistol": "flux_smg"}

var listener: Node3D  ## the camera: listener position for occlusion

var _streams: Dictionary = {}
var _voices: Array[AudioStreamPlayer3D] = []
var _ui: Array[AudioStreamPlayer] = []
var _meta: Dictionary = {}  ## voice -> {category, priority, started, source, next_check}
var _steps: Dictionary = {}  ## player id -> {pos, dist, airborne, sliding}
var _rays_this_frame: int = 0
var _music: AudioStreamPlayer
## Scheduled echo repeats: {at (msec), sound, position, category,
## priority, volume, pitch, cutoff, unit, range}.
var _pending: Array = []


func _ready() -> void:
	for f in DirAccess.get_files_at(DIR):
		var file := f.trim_suffix(".import")
		if file.ends_with(".wav") and not _streams.has(file.get_basename()):
			_streams[file.get_basename()] = load(DIR + file)
	for i in MAX_VOICES:
		var v := AudioStreamPlayer3D.new()
		v.max_distance = 70.0
		v.unit_size = 6.0
		v.attenuation_filter_cutoff_hz = 20500.0
		add_child(v)
		_voices.append(v)
	for i in 4:
		var u := AudioStreamPlayer.new()
		u.bus = "UI"
		add_child(u)
		_ui.append(u)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	_music.stream = _streams.get("ambient_loop")
	_music.volume_db = -18.0  # well under the gunfire and footsteps
	add_child(_music)
	_music.play()


## A positional sound. Higher `priority` wins when voices run out: nearby
## enemy gunfire/footsteps > own weapon > world > ambience. Weapon shots
## (category "Weapons", stream named after the weapon) get their
## WEAPON_PROFILES voice: pitch/filter/range, layered sub-boom and echoes.
func play_at(sound: String, position: Vector3, category: String, priority: int, volume_db: float = 0.0) -> void:
	var profile: Dictionary = {}
	if category == "Weapons":
		profile = WEAPON_PROFILES.get(sound,
				WEAPON_PROFILES.get(WEAPON_STREAMS.get(sound, ""), {}))
	if profile.is_empty():
		_play(sound, position, category, priority, volume_db, randf_range(0.96, 1.04), 20500.0, 6.0, 70.0)
		return
	# Tighter pitch variation than other sounds, so each gun keeps its voice.
	var pitch: float = profile.pitch * randf_range(0.97, 1.03)
	_play(sound, position, category, priority, volume_db + profile.volume, pitch,
			profile.cutoff, profile.unit, profile.range)
	if profile.has("layer"):
		var layer: Array = profile.layer
		_play(layer[0], position, category, maxi(priority - 1, 0), volume_db + layer[1],
				layer[2], profile.cutoff, profile.unit, profile.range)
	for echo: Array in profile.get("echoes", []):
		_pending.append({"at": Time.get_ticks_msec() + int(echo[0] * 1000.0), "sound": sound,
				"position": position, "category": category, "priority": maxi(priority - 1, 0),
				"volume": volume_db + profile.volume + echo[1], "pitch": pitch * echo[2],
				"cutoff": profile.cutoff * 0.6, "unit": profile.unit, "range": profile.range})


## A weapon shot by weapon id (data/weapons), for callers that have the id
## rather than the stream name.
func play_weapon(weapon: String, position: Vector3, priority: int, volume_db: float = 0.0) -> void:
	play_at(weapon, position, "Weapons", priority, volume_db)


## The voice profile for a weapon id, or {} if it has none.
static func weapon_profile(weapon: String) -> Dictionary:
	return WEAPON_PROFILES.get(weapon,
			WEAPON_PROFILES.get(WEAPON_STREAMS.get(weapon, ""), {}))


func _play(sound: String, position: Vector3, category: String, priority: int, volume_db: float,
		pitch: float, cutoff: float, unit: float, range_m: float) -> void:
	var stream: AudioStream = _streams.get(WEAPON_STREAMS.get(sound, sound))
	if stream == null:
		return
	var v := _take_voice(category, priority)
	if v == null:
		return
	v.stream = stream
	v.global_position = position
	v.volume_db = volume_db
	v.pitch_scale = pitch
	# Reset every per-voice setting: voices are reused across categories.
	v.attenuation_filter_cutoff_hz = cutoff
	v.unit_size = unit
	v.max_distance = range_m
	_meta[v] = {"category": category, "priority": priority, "started": Time.get_ticks_msec(), "next_check": 0.0}
	v.bus = _occluded_bus(category, position)
	v.play()


## A non-positional sound (UI, our own hit confirmations).
func play_ui(sound: String, volume_db: float = 0.0) -> void:
	var stream: AudioStream = _streams.get(sound)
	if stream == null:
		return
	var best := _ui[0]
	for u in _ui:
		if not u.playing:
			best = u
			break
	best.stream = stream
	best.volume_db = volume_db
	best.play()


## Important cues get a caption when captions are on (PLAN §3.16).
func cue(sound: String, caption_key: String) -> void:
	play_ui(sound)
	if Settings.get_value("accessibility", "captions"):
		caption.emit(tr(caption_key))


## Footsteps, jumps, landings and slides from movement state (PLAN §3.12).
## Call every frame for each visible player; `local` steps are quieter and
## `ally` (teammate) steps duller, so enemy steps stand out.
func update_player(id: int, s: PlayerSimState, local: bool, ally: bool = false) -> void:
	var st: Dictionary = _steps.get(id, {})
	if st.is_empty() or not s.alive:
		_steps[id] = {"pos": s.position, "dist": 0.0, "airborne": false, "sliding": false}
		return
	var airborne := s.move_state == PlayerSimState.Move.AIR
	var sliding := s.move_state == PlayerSimState.Move.SLIDE
	var vol := -8.0 if local else (-3.0 if ally else 0.0)
	var priority := 1 if local else (2 if ally else 3)
	if airborne and not st.airborne and s.velocity.y > PAD_LAUNCH_SPEED:
		play_at("jump_pad", s.position, "Footsteps", priority, vol + 2.0)
		launched.emit(s.position)
	elif airborne and not st.airborne and s.velocity.y > 2.0:
		play_at("jump", s.position, "Footsteps", priority, vol - 4.0)
	if not airborne and st.airborne:
		play_at("land", s.position, "Footsteps", priority, vol)
		st.dist = 0.0
	if sliding and not st.sliding:
		play_at("slide", s.position, "Footsteps", priority, vol - 2.0)
	# Crouch-walking is silent (sneaking past someone is the point of it).
	if not airborne and not sliding and s.stance == PlayerSimState.Stance.STAND:
		var moved := Vector2(s.position.x - st.pos.x, s.position.z - st.pos.z).length()
		st.dist += moved
		var stride: float = STRIDE.sprint if s.sprinting else STRIDE.walk
		if st.dist >= stride and moved > 0.0005:
			st.dist = 0.0
			play_at("footstep_%s%d" % ["ally_" if ally else "", randi() % 3 + 1], s.position, "Footsteps", priority, vol)
	st.pos = s.position
	st.airborne = airborne
	st.sliding = sliding
	_steps[id] = st


func forget_player(id: int) -> void:
	_steps.erase(id)


func _process(_delta: float) -> void:
	_rays_this_frame = 0
	# Weapon echo repeats (rail sniper, scatter gun, arc launcher).
	var now_msec := Time.get_ticks_msec()
	for i in range(_pending.size() - 1, -1, -1):
		var p: Dictionary = _pending[i]
		if now_msec >= p.at:
			_pending.remove_at(i)
			_play(p.sound, p.position, p.category, p.priority, p.volume, p.pitch,
					p.cutoff, p.unit, p.range)
	# Re-check occlusion for longer sounds every 100 ms.
	var now := Time.get_ticks_msec() / 1000.0
	for v in _voices:
		if not v.playing or not _meta.has(v):
			continue
		var m: Dictionary = _meta[v]
		if now >= m.next_check:
			m.next_check = now + OCCLUSION_INTERVAL
			v.bus = _occluded_bus(m.category, v.global_position)


## The bus for a sound at `position`: Occluded behind walls, Below when it
## comes from more than BELOW_METRES under the listener, else its category.
func _occluded_bus(category: String, position: Vector3) -> String:
	if listener == null or category == "UI":
		return category
	var from := listener.global_position
	var fallback := "Below" if position.y < from.y - BELOW_METRES else category
	if _rays_this_frame >= MAX_RAYS_PER_FRAME or from.distance_squared_to(position) < 1.0:
		return fallback
	_rays_this_frame += 1
	var q := PhysicsRayQueryParameters3D.create(from, position, Sim.LAYER_WORLD)
	return "Occluded" if not get_world_3d().direct_space_state.intersect_ray(q).is_empty() else fallback


## A free voice, or one stolen from the same category (over its cap) or from
## lower-priority sounds; null if everything playing matters more.
func _take_voice(category: String, priority: int) -> AudioStreamPlayer3D:
	var in_category: Array[AudioStreamPlayer3D] = []
	var free: AudioStreamPlayer3D = null
	for v in _voices:
		if not v.playing:
			if free == null:
				free = v
		elif _meta.has(v) and _meta[v].category == category:
			in_category.append(v)
	if in_category.size() >= CAPS.get(category, 8):
		return _oldest(in_category, priority)
	if free != null:
		return free
	return _oldest(_voices.filter(func(v: AudioStreamPlayer3D) -> bool: return _meta.has(v)), priority)


func _oldest(candidates: Array, priority: int) -> AudioStreamPlayer3D:
	var pick: AudioStreamPlayer3D = null
	for v in candidates:
		var m: Dictionary = _meta[v]
		if m.priority > priority:
			continue
		if pick == null or m.priority < _meta[pick].priority or (m.priority == _meta[pick].priority and m.started < _meta[pick].started):
			pick = v
	if pick != null:
		pick.stop()
	return pick
