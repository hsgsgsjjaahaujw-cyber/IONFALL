class_name ProfilePanel
extends Control
## Profile screen (PLAN §3.13; MX1 phase 6), two tabs: Customise
## (callsign, colour, character; CustomizeView) and Stats, rebuilt like
## the owner's reference art: the player's own character standing in
## their current skin and adopted weapon on the left, and on the right a
## header card (name, level, XP, wallet, current skin, adopted weapon)
## over stat tiles — kills, deaths, K/D, wins, losses, matches, win
## rate, win streaks, headshots, accuracy, time played and the most
## lethal weapon — all real numbers from the profile. Back saves the
## callsign. Full-screen overlay in the menu's style.

signal closed

enum Tab { CUSTOMIZE, STATS }

var customize := CustomizeView.new()
var _tabs := TabContainer.new()
var _column: VBoxContainer
var _bg_art := TextureRect.new()
var _id_label: Label
var _copy_button: Button
var _bg_picker: OptionButton
var _name: Label
var _badge: Label
var _xp_bar: ProgressBar
var _xp_label: Label
var _wallet: Label
var _skin_line: Label
var _grid: GridContainer
var _notes: Label
var _back: Button
var _viewport := SubViewport.new()
var _stage := Node3D.new()
var _preview: Node3D
var _rig: CharacterRig
var _idle := PlayerSimState.new()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# Changeable profile background art (ProfileData.PROFILE_BGS) under a
	# dark veil so the Arabic text stays readable over any pick.
	_bg_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_bg_art)
	var bg := ColorRect.new()
	bg.color = Color(UiStyle.BG, 0.82)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 56)
	margin.add_theme_constant_override("margin_right", 56)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 28)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)
	root.add_child(UiStyle.label("MENU_PROFILE", &"HeaderLabel"))
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_tabs)
	customize.name = "PROFILE_TAB_CUSTOMIZE"
	_tabs.add_child(customize)

	# Stats tab: hero preview left, header card + tiles right.
	var stats_tab := HBoxContainer.new()
	stats_tab.name = "PROFILE_TAB_STATS"
	stats_tab.add_theme_constant_override("separation", 24)
	_tabs.add_child(stats_tab)
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.custom_minimum_size = Vector2(360, 0)
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats_tab.add_child(frame)
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	frame.add_child(_viewport)
	_viewport.add_child(_stage)
	_build_stage()
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats_tab.add_child(scroll)
	_column = VBoxContainer.new()
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.add_theme_constant_override("separation", 14)
	scroll.add_child(_column)

	var card := PanelContainer.new()
	card.theme_type_variation = &"CardPanel"
	_column.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	card.add_child(row)
	_badge = UiStyle.label("1", &"BadgeLabel", HORIZONTAL_ALIGNMENT_CENTER)
	_badge.custom_minimum_size = Vector2(76, 64)
	_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_badge)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 6)
	row.add_child(info)
	_name = UiStyle.label("", &"HeaderLabel")
	_name.add_theme_font_size_override("font_size", 32)
	info.add_child(_name)
	var id_row := HBoxContainer.new()
	id_row.add_theme_constant_override("separation", 10)
	info.add_child(id_row)
	_id_label = UiStyle.label("", &"DimLabel")
	id_row.add_child(_id_label)
	_copy_button = Button.new()
	_copy_button.text = tr("PROFILE_COPY_ID")
	_copy_button.pressed.connect(_copy_account_id)
	id_row.add_child(_copy_button)
	var bg_row := HBoxContainer.new()
	bg_row.add_theme_constant_override("separation", 10)
	info.add_child(bg_row)
	bg_row.add_child(UiStyle.label("PROFILE_BG", &"DimLabel"))
	_bg_picker = OptionButton.new()
	for bg_id in ProfileData.PROFILE_BGS:
		_bg_picker.add_item(tr("PROFILE_BG_" + bg_id.to_upper()))
	_bg_picker.item_selected.connect(_on_bg_selected)
	bg_row.add_child(_bg_picker)
	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size.y = 8
	_xp_bar.show_percentage = false
	info.add_child(_xp_bar)
	_xp_label = UiStyle.label("", &"DimLabel")
	info.add_child(_xp_label)
	_wallet = UiStyle.label("", &"DimLabel")
	_wallet.add_theme_color_override("font_color", UiStyle.ACCENT)
	info.add_child(_wallet)
	_skin_line = UiStyle.label("", &"DimLabel")
	_skin_line.add_theme_color_override("font_color", UiStyle.VIOLET)
	info.add_child(_skin_line)

	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_column.add_child(_grid)
	_notes = UiStyle.label("", &"DimLabel")
	_notes.autowrap_mode = TextServer.AUTOWRAP_WORD
	_column.add_child(_notes)
	_back = UiStyle.menu_button("MENU_BACK", &"PrimaryButton")
	_back.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_back.custom_minimum_size.x = 240
	_back.size_flags_horizontal = Control.SIZE_SHRINK_END
	_back.pressed.connect(close)
	root.add_child(_back)
	_idle.alive = true
	_idle.move_state = PlayerSimState.Move.GROUND
	visible = false


func _build_stage() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.42, 0.75)
	env.environment.ambient_light_energy = 0.9
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_stage.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 35, 0)
	key.light_energy = 1.2
	_stage.add_child(key)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-1.2, 1.9, -1.4)
	rim.light_color = UiStyle.VIOLET
	rim.light_energy = 2.5
	rim.omni_range = 4.0
	_stage.add_child(rim)
	var camera := Camera3D.new()
	camera.fov = 38.0
	camera.transform = Transform3D.IDENTITY.looking_at(Vector3(0, -0.12, -4.6)) \
			.translated(Vector3(0, 1.05, 4.6))
	camera.current = true
	_stage.add_child(camera)


## The player's human character in their current body and suit —
## the same build the lobby hero and wardrobe preview use.
func _rebuild_preview() -> void:
	if _preview != null:
		_preview.queue_free()
	_preview = Node3D.new()
	_stage.add_child(_preview)
	_rig = null
	var human := HumanCharacter.create(Profile.data.wardrobe(), "Idle")
	if human != null:
		_preview.add_child(human)
	else:
		var style: String = CharacterRig.SELECTABLE[MatchConfig.profile_character()]
		_rig = CharacterRig.create(style)
		if _rig is MeshyRig:
			(_rig as MeshyRig).full_detail = true
		_preview.add_child(_rig)
		_rig.setup(PlayerVisual.color_for(0, MatchConfig.profile_color()))
		_rig.set_weapon(Loadouts.PRIMARIES[MatchConfig.profile_primary()].id)
		var clothes := WardrobeVisual.new()
		clothes.apply_look(Profile.data.wardrobe())
		_preview.add_child(clothes)


func _process(delta: float) -> void:
	if visible and _preview != null and _tabs.current_tab == Tab.STATS:
		_preview.rotation.y = sin(Time.get_ticks_msec() * 0.0004) * 0.35
		if _rig != null:
			_rig.animate(_idle, delta, 1.8)


func _tile(value: String, caption: String, sub: String = "") -> Control:
	var tile := PanelContainer.new()
	tile.theme_type_variation = &"CardPanel"
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	tile.add_child(box)
	box.add_child(UiStyle.label(tr(caption).to_upper(), &"DimLabel"))
	var v := UiStyle.label(value, &"HeaderLabel")
	box.add_child(v)
	if not sub.is_empty():
		box.add_child(UiStyle.label(sub, &"DimLabel"))
	return tile


const BG_ART := {
	"lobby": "res://ui/art/lobby_bg.b64",
	"city": "res://ui/art/card_city.b64",
	"village": "res://ui/art/card_village.b64",
	"desert": "res://ui/art/card_desert.b64",
	"snow": "res://ui/art/card_snow.b64",
	"event": "res://ui/art/event_shadow.b64",
}


func _refresh_bg() -> void:
	var bg_id := Profile.data.profile_bg()
	_bg_art.texture = Art.texture(str(BG_ART.get(bg_id, BG_ART.lobby)))
	_bg_picker.selected = maxi(ProfileData.PROFILE_BGS.find(bg_id), 0)


func _on_bg_selected(index: int) -> void:
	if Profile.set_profile_bg(ProfileData.PROFILE_BGS[index]):
		_refresh_bg()


func _copy_account_id() -> void:
	DisplayServer.clipboard_set(Profile.data.account_id())
	_copy_button.text = tr("PROFILE_COPIED")


## `player_name`: the callsign in the menu's name field.
func open(player_name: String, tab: Tab = Tab.CUSTOMIZE) -> void:
	customize.load_profile(player_name)
	_rebuild_preview()
	_refresh_bg()
	_id_label.text = tr("PROFILE_ACCOUNT_ID") % Profile.data.account_id()
	_copy_button.text = tr("PROFILE_COPY_ID")
	var d := Profile.data
	var s := d.stats()
	var lv := ProfileData.level_for(d.xp())
	_name.text = player_name
	_badge.text = str(lv.level)
	_xp_bar.max_value = lv.needed
	_xp_bar.value = lv.into
	_xp_label.text = tr("MENU_XP_PROGRESS") % [lv.level, lv.into, lv.needed]
	var outfit := Outfits.selected()
	_wallet.text = tr("PROFILE_WALLET") % [d.coins(),
			tr(outfit.name) if not outfit.is_empty() else tr("PROFILE_NO_OUTFIT")]
	var primary: WeaponData = Loadouts.PRIMARIES[MatchConfig.profile_primary()]
	_skin_line.text = tr("PROFILE_SKIN_WEAPON") % [
			tr(outfit.name) if not outfit.is_empty() else tr("PROFILE_NO_OUTFIT"),
			WeaponIcons.display_name(primary.id)]
	for c in _grid.get_children():
		c.queue_free()
	var kills: int = int(s.vs_players.kills) + int(s.vs_bots.kills)
	var deaths: int = int(s.vs_players.deaths) + int(s.vs_bots.deaths) \
			+ int(s.get("suicides", 0))
	var matches: int = int(s.get("matches", 0))
	var wins: int = int(s.get("wins", 0))
	var losses: int = int(s.get("losses", maxi(matches - wins, 0)))
	var kda := func(side: Dictionary) -> String:
		return "%d / %d / %d" % [side.kills, side.deaths, side.assists]
	var kd := func(side: Dictionary) -> String:
		return "K/D %.2f" % (float(side.kills) / maxf(side.deaths, 1))
	_grid.add_child(_tile(str(kills), "PROFILE_TILE_KILLS"))
	_grid.add_child(_tile(str(deaths), "PROFILE_TILE_DEATHS"))
	_grid.add_child(_tile("%.2f" % (float(kills) / maxf(deaths, 1)), "PROFILE_TILE_KD"))
	_grid.add_child(_tile(str(wins), "PROFILE_TILE_WINS_TOTAL"))
	_grid.add_child(_tile(str(losses), "PROFILE_TILE_LOSSES"))
	_grid.add_child(_tile(str(matches), "PROFILE_TILE_MATCHES",
			"%s %d" % [tr("PROFILE_INCOMPLETE"), int(s.get("matches_incomplete", 0))]))
	_grid.add_child(_tile("%d%%" % roundi(100.0 * wins / maxf(matches, 1)),
			"PROFILE_TILE_WIN_RATE"))
	_grid.add_child(_tile(str(int(s.get("best_win_streak", 0))),
			"PROFILE_TILE_WIN_STREAK",
			"%s %d" % [tr("PROFILE_CURRENT_STREAK"), int(s.get("win_streak", 0))]))
	_grid.add_child(_tile(str(int(s.get("headshot_kills", 0))), "PROFILE_HEADSHOT_KILLS"))
	_grid.add_child(_tile(str(int(s.get("best_streak", 0))), "PROFILE_BEST_STREAK"))
	_grid.add_child(_tile("%d%%" % roundi(100.0 * int(s.get("hits", 0))
			/ maxf(int(s.get("shots", 0)), 1)), "PROFILE_ACCURACY"))
	var seconds: int = int(s.get("seconds_played", 0))
	_grid.add_child(_tile(tr("PROFILE_TIME_VALUE") % [seconds / 3600, (seconds / 60) % 60],
			"PROFILE_TIME_PLAYED"))
	var top := _top_weapon(s)
	_grid.add_child(_tile(top[0], "PROFILE_TOP_WEAPON", top[1]))
	_grid.add_child(_tile(kda.call(s.vs_players), "PROFILE_TILE_VS_PLAYERS",
			kd.call(s.vs_players)))
	_grid.add_child(_tile(kda.call(s.vs_bots), "PROFILE_TILE_VS_BOTS", kd.call(s.vs_bots)))
	var notes := PackedStringArray()
	if d.data.unconfirmed_results > 0:
		notes.append(tr("PROFILE_UNCONFIRMED") % d.data.unconfirmed_results)
	if Profile.read_only:
		notes.append(tr("PROFILE_READ_ONLY"))
	_notes.text = "\n".join(notes)
	_notes.visible = not notes.is_empty()
	_tabs.current_tab = tab
	visible = true
	set_process(true)
	_back.grab_focus()


## [display name, "N kills"] of the most lethal weapon, or dashes.
func _top_weapon(s: Dictionary) -> Array:
	var wk: Dictionary = s.get("weapon_kills", {})
	var best_id := ""
	var best := 0
	for id in wk:
		if int(wk[id]) > best:
			best = int(wk[id])
			best_id = str(id)
	if best_id.is_empty():
		return ["—", ""]
	return [WeaponIcons.display_name(StringName(best_id)),
			tr("PROFILE_WEAPON_KILLS") % best]


func close() -> void:
	customize.save()
	visible = false
	set_process(false)
	closed.emit()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
