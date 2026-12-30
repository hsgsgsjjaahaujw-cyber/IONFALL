extends Control
## Main menu, full screen over the station backdrop. Every visible string is
## a translation key (PLAN §3.16).
##
## Home: the MX1 lobby — player card and currencies on top, a side rail
## of screens, the player's own 3D hero centre-stage (drag on the hero
## area, or the rotate buttons under it, to turn the character), and
## Start battle. The battle screen offers three honest choices: bots
## offline (plays now), a private match with friends (the real LAN
## host/join paths, plus EOS invite-code hosting where that backend is
## available), and online, shown disabled until its server exists.
## Host picks LAN or internet and opens the lobby; Join lists LAN and
## online games next to a box for an address or invite code. Back and
## Escape return home.
##
## Quick test launches (desktop): `-- --play`, `-- --host` (straight into a
## hosted match), `-- --lobby [--online]` (a hosted lobby), `-- --join
## <address or code>` and `-- --name <name>` skip the menu;
## `--open-settings` / `--open-profile` open those screens (`--open-stats`:
## the profile's Stats tab).

const MATCH := "res://game/match.tscn"
const LOBBY := "res://ui/lobby/lobby.tscn"
const ONLINE_LIST_INTERVAL_S := 5.0
const MARGIN := Vector2(56, 40)
## Card sizes: full-width rows for thumbs on phones; fixed, smaller cards
## with a mouse on a desktop screen.
const CARD_DESKTOP := Vector2(300, 150)
const HOST_CARD_DESKTOP := Vector2(380, 190)

enum Page { HOME, SOLO, HOST, JOIN }
## The battle screen's three choices. Online is not a value: its card
## stays disabled until the online server exists.
enum BattleKind { BOTS, PRIVATE }

@onready var _version_label: Label = %VersionLabel
@onready var _backdrop: MenuBackdrop = $Backdrop

static var _quick_launched: bool = false
var _page: int = Page.HOME
var _pages: Dictionary = {}  ## Page -> Control
var _first: Dictionary = {}  ## Page -> the control focused on entry
var _opener: Dictionary = {}  ## Page -> the home card that opens it
var _dim := ColorRect.new()
var _status: Label
var _notices: VBoxContainer
var _badge: Label
var _chip_name: Label
var _xp_bar: ProgressBar
var _xp_label: Label
var _map_tiles: Array[MenuTile] = []
var _mode_chips: HBoxContainer
var _solo_hint: Label
var _duration_chips: HBoxContainer
var _bot_stepper: Stepper
var _difficulty_chips: HBoxContainer
var _ff_chips: HBoxContainer
var _address_edit: LineEdit
var _watch_toggle: CheckButton
var _games_label: Label
var _game_list: VBoxContainer
var _join_status: Label
var _browser: Discovery.Browser
var _online_games: Array = []
var _online_error: String = ""
var _listing: bool = false
var _profile_panel := ProfilePanel.new()
var _shop_panel := ShopPanel.new()
var _wardrobe_panel := WardrobePanel.new()
var _gems_label: Label
var _event_label: Label
var _mode_cards: Array[MenuTile] = []
var _lobby_panels: Array = []
var _coins_button: Button
var _settings := SettingsMenu.new()
var _quit_panel: Control  ## "Quit IONFALL?", from Back on the home page
var _update_notice: UpdateNotice
var _hero_dragging: bool = false  ## a press started on the hero area
var _battle_kind: int = BattleKind.BOTS
var _battle_tiles: Array[MenuTile] = []  ## bots / private cards
var _private_row: HBoxContainer  ## host/join actions, private only
var _options_row: HBoxContainer  ## mode + duration chips (bots only)
var _bot_options_row: HBoxContainer  ## bots/difficulty/FF (bots only)
var _start_button: Button  ## starts bots, or hosts the private lobby
var _watch_button: Button
var _map_detail: Label  ## selected map: blurb, area, combat type


func _ready() -> void:
	Settings.set_menu_mode(true)
	var music := AudioStreamPlayer.new()
	music.stream = load("res://audio/generated/menu_theme.wav")
	music.bus = "Music"
	music.volume_db = -14.0  # a quiet bed under the menu
	add_child(music)
	music.play()
	_version_label.text = BuildInfo.display_string()
	# Sub-screens dim the backdrop so their content reads well.
	_dim.color = UiStyle.BG
	_dim.modulate.a = 0.0
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)
	_build_home()
	_build_solo()
	_build_host()
	_build_join()
	move_child(_version_label, -1)
	add_child(_profile_panel)
	add_child(_shop_panel)
	add_child(_wardrobe_panel)
	_wardrobe_panel.closed.connect(_update_player_card)
	for kind in [LobbyPanel.Kind.WEAPONS, LobbyPanel.Kind.INVENTORY, LobbyPanel.Kind.PASS, LobbyPanel.Kind.MISSIONS]:
		var panel := LobbyPanel.new(kind)
		panel.closed.connect(_update_player_card)
		add_child(panel)
		_lobby_panels.append(panel)
	add_child(_settings)
	_quit_panel = _make_quit_panel()
	add_child(_quit_panel)
	# "Update available: now or later?" once per start (Updater).
	var update_dialog := UpdateDialog.new()
	add_child(update_dialog)
	_update_notice.dialog = update_dialog
	update_dialog.visibility_changed.connect(_update_notice._refresh)
	update_dialog.closed.connect(func() -> void: (_first[Page.HOME] as Control).grab_focus())
	_settings.closed.connect(func() -> void: (_first[Page.HOME] as Control).grab_focus())
	_profile_panel.closed.connect(func() -> void:
		_update_player_card()
		(_first[Page.HOME] as Control).grab_focus())
	_shop_panel.closed.connect(func() -> void:
		_update_player_card()
		(_first[Page.HOME] as Control).grab_focus())
	if not MatchConfig.last_error.is_empty():
		_show_status(tr(MatchConfig.last_error))
		MatchConfig.last_error = ""
	_offer_rejoin()
	_update_player_card()
	Profile.changed.connect(_update_player_card)
	_show(Page.HOME, false)
	_animate_in()
	if _try_join_link():
		return
	# Quick-launch flags act once per session: coming back to the menu (e.g.
	# after a failed join) must not start the same match again.
	if _quick_launched:
		return
	_quick_launched = true
	if Platform.user_args.has("--open-settings"):
		_settings.open()
	elif Platform.user_args.has("--open-profile"):
		_profile_panel.open(_player_name())
	elif Platform.user_args.has("--open-stats"):
		_profile_panel.open(_player_name(), ProfilePanel.Tab.STATS)
	elif Platform.user_args.has("--play"):
		_start_solo.call_deferred()
	elif Platform.user_args.has("--host"):
		_host_match.call_deferred(Platform.user_args.has("--online"))
	elif Platform.user_args.has("--lobby"):
		_host_lobby.call_deferred(Platform.user_args.has("--online"))
	elif Platform.user_args.has("--join") and not Platform.user_args.has("--test-clients"):
		_address_edit.text = Platform.get_user_arg("--join", "127.0.0.1")
		_join_manual.call_deferred()


# --- Screens ---

## A full-screen page with the menu's margins; returns its content column.
func _page_root(page: int) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", int(MARGIN.x))
	margin.add_theme_constant_override("margin_right", int(MARGIN.x))
	margin.add_theme_constant_override("margin_top", int(MARGIN.y))
	margin.add_theme_constant_override("margin_bottom", int(MARGIN.y))
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	margin.add_child(column)
	_pages[page] = margin
	return column


func _build_home() -> void:
	# MX1 lobby (phase 5, after the owner's reference): top bar with the
	# player card and currencies, a side rail of screens, the hero
	# character standing in the violet city (menu_backdrop), an event
	# card, and one big "Start battle" button opening the battle screen.
	var column := _page_root(Page.HOME)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	column.add_child(top)
	var title := UiStyle.label("MENU_TITLE", &"TitleLabel")
	title.name = "Title"
	title.add_theme_font_size_override("font_size", 54)
	title.add_theme_color_override("font_color", Color("f3eaff"))
	top.add_child(title)
	var title_spacer := Control.new()
	title_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title_spacer)
	top.add_child(_player_card())
	_coins_button = UiStyle.menu_button("", &"GhostButton")
	_coins_button.custom_minimum_size = Vector2(230, 76)
	_coins_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coins_button.set_meta("ui_key", "SHOP_TITLE")
	_coins_button.tooltip_text = "SHOP_TITLE"
	_coins_button.pressed.connect(_shop_panel.open)
	top.add_child(_coins_button)
	_gems_label = UiStyle.label("", &"HeaderLabel", HORIZONTAL_ALIGNMENT_CENTER)
	_gems_label.custom_minimum_size = Vector2(150, 76)
	_gems_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_gems_label.add_theme_color_override("font_color", Color(0.45, 0.85, 1.0))
	top.add_child(_gems_label)
	var settings := MenuKit.icon_button("gear", "", _settings.open)
	settings.set_meta("ui_key", "MENU_SETTINGS")
	settings.tooltip_text = "MENU_SETTINGS"
	top.add_child(settings)
	var quit := MenuKit.icon_button("power", "", get_tree().quit)
	quit.set_meta("ui_key", "MENU_QUIT")
	quit.tooltip_text = "MENU_QUIT"
	quit.visible = not Platform.is_web()  # browsers close the tab instead
	top.add_child(quit)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	column.add_child(body)
	# Side rail: every lobby screen, like the reference.
	var rail := VBoxContainer.new()
	rail.add_theme_constant_override("separation", 7)
	rail.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(rail)
	var rail_items := [
		["LOBBY_HOME", _go_home, true],
		["WARDROBE_TITLE", _wardrobe_panel.open, false],
		["SHOP_TITLE", _shop_panel.open, false],
		["LOBBY_PASS", func() -> void: _lobby_panels[2].open(), false],
		["LOBBY_MISSIONS", func() -> void: _lobby_panels[3].open(), false],
		["LOBBY_EVENTS", _show_event_info, false],
		["LOBBY_WEAPONS", func() -> void: _lobby_panels[0].open(), false],
		["LOBBY_INVENTORY", func() -> void: _lobby_panels[1].open(), false],
		["LOBBY_FRIENDS", func() -> void: _show_status(tr("LOBBY_FRIENDS_SOON"), UiStyle.ACCENT), false],
		["MENU_SETTINGS", _settings.open, false],
	]
	for item in rail_items:
		var b := UiStyle.menu_button(item[0], &"PrimaryButton" if item[2] else &"GhostButton")
		b.custom_minimum_size = Vector2(240, 48)
		b.set_meta("ui_key", item[0])
		b.pressed.connect(item[1])
		rail.add_child(b)
	# Centre stays open: the hero character stands there (backdrop).
	# Dragging on that area turns the hero; the row under it has the
	# same turn on buttons for anyone who does not find the drag. The
	# drag area is only the empty centre, so no rail/side button is
	# covered by it.
	var centre := VBoxContainer.new()
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.add_theme_constant_override("separation", 6)
	body.add_child(centre)
	var drag_area := Control.new()
	drag_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	drag_area.mouse_filter = Control.MOUSE_FILTER_STOP
	drag_area.mouse_default_cursor_shape = Control.CURSOR_DRAG
	drag_area.gui_input.connect(_on_hero_gui_input)
	centre.add_child(drag_area)
	var rotate_row := HBoxContainer.new()
	rotate_row.alignment = BoxContainer.ALIGNMENT_CENTER
	rotate_row.add_theme_constant_override("separation", 14)
	centre.add_child(rotate_row)
	var rotate_left := UiStyle.menu_button("<", &"GhostButton")
	rotate_left.custom_minimum_size = Vector2(72, 52)
	rotate_left.alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotate_left.add_theme_font_size_override("font_size", 28)
	rotate_left.set_meta("ui_key", "LOBBY_ROTATE_LEFT")
	rotate_left.tooltip_text = "LOBBY_ROTATE_LEFT"
	rotate_left.pressed.connect(func() -> void: _backdrop.rotate_hero(-PI / 4.0))
	rotate_row.add_child(rotate_left)
	var rotate_hint := UiStyle.label("LOBBY_ROTATE_HINT", &"DimLabel", HORIZONTAL_ALIGNMENT_CENTER)
	rotate_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rotate_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rotate_row.add_child(rotate_hint)
	var rotate_right := UiStyle.menu_button(">", &"GhostButton")
	rotate_right.custom_minimum_size = Vector2(72, 52)
	rotate_right.alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotate_right.add_theme_font_size_override("font_size", 28)
	rotate_right.set_meta("ui_key", "LOBBY_ROTATE_RIGHT")
	rotate_right.tooltip_text = "LOBBY_ROTATE_RIGHT"
	rotate_right.pressed.connect(func() -> void: _backdrop.rotate_hero(PI / 4.0))
	rotate_row.add_child(rotate_right)
	# Right column: event card, daily rewards, notices, Start battle.
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 400
	side.add_theme_constant_override("separation", 12)
	side.alignment = BoxContainer.ALIGNMENT_END
	body.add_child(side)
	var event := PanelContainer.new()
	event.theme_type_variation = &"CardPanel"
	event.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.PANEL_LIGHT, UiStyle.VIOLET, 16))
	side.add_child(event)
	var event_box := VBoxContainer.new()
	event_box.add_theme_constant_override("separation", 4)
	event.add_child(event_box)
	# War-city art over the event text — no fixed character in the
	# lobby; the only hero shown is the player's own chosen suit.
	var banner := TextureRect.new()
	banner.texture = Art.texture("res://ui/art/card_desert.b64")
	banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	banner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	banner.custom_minimum_size = Vector2(0, 118)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	event_box.add_child(banner)
	event_box.add_child(UiStyle.label("LOBBY_EVENT_TITLE", &"HeaderLabel"))
	_event_label = UiStyle.label("LOBBY_EVENT_SUB", &"DimLabel")
	_event_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	event_box.add_child(_event_label)
	var daily := UiStyle.menu_button("LOBBY_DAILY_REWARDS", &"GhostButton")
	daily.custom_minimum_size = Vector2(400, 56)
	daily.alignment = HORIZONTAL_ALIGNMENT_CENTER
	daily.pressed.connect(_shop_panel.open)
	side.add_child(daily)
	_notices = VBoxContainer.new()
	_notices.add_theme_constant_override("separation", 6)
	side.add_child(_notices)
	_status = UiStyle.label("")
	_status.add_theme_color_override("font_color", UiStyle.DANGER)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.visible = false
	_notices.add_child(_status)
	var storage := UiStyle.label("MENU_PROFILE_NOT_SAVED")
	storage.add_theme_color_override("font_color", UiStyle.WARN)
	storage.visible = not Platform.storage_available
	_notices.add_child(storage)
	_update_notice = UpdateNotice.new()
	_notices.add_child(_update_notice)
	var start := UiStyle.menu_button("LOBBY_START_BATTLE", &"PrimaryButton")
	start.custom_minimum_size = Vector2(400, 84)
	start.alignment = HORIZONTAL_ALIGNMENT_CENTER
	start.add_theme_font_size_override("font_size", 34)
	start.set_meta("ui_key", "LOBBY_START_BATTLE")
	start.pressed.connect(_show.bind(Page.SOLO))
	side.add_child(start)
	_opener[Page.SOLO] = start
	_first[Page.HOME] = start
	# Host/join stay reachable for LAN play; online comes with its server.
	var net_row := HBoxContainer.new()
	net_row.add_theme_constant_override("separation", 10)
	side.add_child(net_row)
	if not Platform.is_web():
		var host := UiStyle.menu_button("MENU_HOST", &"GhostButton")
		host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		host.alignment = HORIZONTAL_ALIGNMENT_CENTER
		host.pressed.connect(_show.bind(Page.HOST) if Online.available() else _host_lobby.bind(false))
		net_row.add_child(host)
		_opener[Page.HOST] = host
	var join := UiStyle.menu_button("MENU_JOIN", &"GhostButton")
	join.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join.alignment = HORIZONTAL_ALIGNMENT_CENTER
	join.pressed.connect(_show.bind(Page.JOIN))
	net_row.add_child(join)
	_opener[Page.JOIN] = join


func _card(row: HBoxContainer, title: String, subtitle: String, icon: String, action: Callable) -> MenuTile:
	var tile := MenuTile.make(title, subtitle, icon)
	if Platform.is_mobile():
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		tile.custom_minimum_size = CARD_DESKTOP
	tile.pressed.connect(action)
	row.add_child(tile)
	return tile


## Level badge, name and XP; opens the profile.
func _player_card() -> Button:
	var card := Button.new()
	card.custom_minimum_size = Vector2(320, 76)
	card.set_meta("ui_key", "MENU_PROFILE")
	card.tooltip_text = "MENU_PROFILE"
	card.pressed.connect(func() -> void: _profile_panel.open(_player_name()))
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	var pad := Control.new()
	pad.custom_minimum_size.x = 8
	row.add_child(pad)
	_badge = UiStyle.label("1", &"BadgeLabel", HORIZONTAL_ALIGNMENT_CENTER)
	_badge.custom_minimum_size = Vector2(54, 48)
	_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_badge)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 4)
	row.add_child(info)
	_chip_name = UiStyle.label("")
	_chip_name.add_theme_font_override("font", UiStyle.font_display_bold)
	_chip_name.add_theme_font_size_override("font_size", 24)
	info.add_child(_chip_name)
	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(200, 5)
	_xp_bar.show_percentage = false
	info.add_child(_xp_bar)
	_xp_label = UiStyle.label("", &"DimLabel")
	_xp_label.add_theme_font_size_override("font_size", 14)
	info.add_child(_xp_label)
	var end := Control.new()
	end.custom_minimum_size.x = 14
	row.add_child(end)
	for c: Control in [row, info, pad, end, _badge, _chip_name, _xp_bar, _xp_label]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return card


func _build_solo() -> void:
	# Battle screen: the three ways to play first (bots offline now,
	# private with friends over the real LAN/EOS host-join paths, and
	# online disabled until its server exists), then mode cards, map
	# cards with their size/combat facts, options and the big start
	# button, which starts the bots match or hosts the private lobby.
	var column := _page_root(Page.SOLO)
	column.add_theme_constant_override("separation", 8)
	# This page is the tallest; tighter vertical margins keep the
	# start button on a 720-high screen.
	var solo_margin := column.get_parent() as MarginContainer
	solo_margin.add_theme_constant_override("margin_top", 24)
	solo_margin.add_theme_constant_override("margin_bottom", 24)
	column.add_child(MenuKit.header("LOBBY_BATTLE_TITLE", "MENU_BACK", _go_back))
	var c := MatchConfig.make(MatchConfig.Mode.OFFLINE, "", MatchConfig.profile_bots())
	var battle_row := HBoxContainer.new()
	battle_row.add_theme_constant_override("separation", 12)
	column.add_child(battle_row)
	var bots_tile: MenuTile = MenuTile.make("LOBBY_PLAY_BOTS", "LOBBY_PLAY_BOTS_SUB")
	bots_tile.accent = UiStyle.ACCENT  # gold: plays right now, offline
	bots_tile.custom_minimum_size.y = 84
	bots_tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bots_tile.pressed.connect(_set_battle_kind.bind(BattleKind.BOTS))
	battle_row.add_child(bots_tile)
	_battle_tiles.append(bots_tile)
	var private_sub := "LOBBY_PLAY_PRIVATE_SUB_ONLINE" if Online.available() else "LOBBY_PLAY_PRIVATE_SUB"
	var private_tile: MenuTile = MenuTile.make("LOBBY_PLAY_PRIVATE", private_sub)
	private_tile.accent = UiStyle.VIOLET
	private_tile.custom_minimum_size.y = 84
	private_tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	private_tile.pressed.connect(_set_battle_kind.bind(BattleKind.PRIVATE))
	battle_row.add_child(private_tile)
	_battle_tiles.append(private_tile)
	# Online needs its server first: shown, disabled, and explained on
	# the card itself — it never pretends to start anything. The LAN
	# and EOS invite paths above/below are untouched by this.
	var online_tile: MenuTile = MenuTile.make("LOBBY_PLAY_ONLINE", "LOBBY_PLAY_ONLINE_SUB")
	online_tile.accent = UiStyle.VIOLET
	online_tile.custom_minimum_size.y = 84
	online_tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	online_tile.disabled = true
	battle_row.add_child(online_tile)
	column.add_child(MenuKit.section("MENU_SECTION_MODE"))
	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 12)
	column.add_child(mode_row)
	var mode_cards := [
		["LOBBY_MODE_CLASSIC", "LOBBY_MODE_CLASSIC_SUB", "ffa", "city"],
		["LOBBY_MODE_TEAM", "LOBBY_MODE_TEAM_SUB", "tdm", "city"],
		["LOBBY_MODE_ELIM", "LOBBY_MODE_ELIM_SUB", "elim", "village"],
		["LOBBY_MODE_ZOMBIE", "LOBBY_MODE_ZOMBIE_SUB", "waves", "village"],
	]
	for mc in mode_cards:
		var thumb: Texture2D = Art.texture(Maps.LIST[mc[3]].thumb) \
				if Maps.has(mc[3]) and Maps.LIST[mc[3]].has("thumb") else null
		var tile := MenuTile.make(mc[0], mc[1], "", thumb)
		tile.custom_minimum_size = Vector2(220, 92)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.set_meta("mode_id", mc[2])
		var mode_id: String = mc[2]
		tile.pressed.connect(func() -> void: _save_choice("mode", mode_id))
		mode_row.add_child(tile)
		_mode_cards.append(tile)
	# Map heading plus the selected map's facts on one line: short
	# description, approximate area and combat type (Maps registry).
	var map_head := HBoxContainer.new()
	map_head.add_theme_constant_override("separation", 14)
	column.add_child(map_head)
	map_head.add_child(MenuKit.section("MENU_SECTION_MAP"))
	_map_detail = UiStyle.label("", &"DimLabel", HORIZONTAL_ALIGNMENT_RIGHT)
	_map_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_detail.add_theme_font_size_override("font_size", 17)
	_map_detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	map_head.add_child(_map_detail)
	var maps := HBoxContainer.new()
	maps.add_theme_constant_override("separation", 12)
	maps.custom_minimum_size.y = 108
	column.add_child(maps)
	for id: String in Maps.PLAYABLE:
		# Each card carries its play-area size and combat type; the
		# description and total area sit in the detail line above.
		var tile := MenuTile.make(Maps.LIST[id].name, _map_card_subtitle(id), "", Art.texture(Maps.LIST[id].thumb))
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.selected = id == c.map
		tile.pressed.connect(_save_choice.bind("map", id))
		maps.add_child(tile)
		_map_tiles.append(tile)
	# Coming maps (desert valley, snow base): shown with their generated
	# card art but disabled, so they cannot be picked or start a match yet.
	for soon in [["MAP_DESERT", "res://ui/art/card_desert.b64"],
			["MAP_SNOW", "res://ui/art/card_snow.b64"]]:
		var tile := MenuTile.make(soon[0], "MENU_COMING_SOON", "", Art.texture(soon[1]))
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.disabled = true
		maps.add_child(tile)
	# Private with friends: the real host/join paths. Hosting opens
	# the lobby, which shows the LAN address (or the EOS invite code
	# where that backend exists) for friends to join with; joining
	# goes to the join screen (LAN list + address/code entry). Shown
	# only while the private card is selected.
	_private_row = HBoxContainer.new()
	_private_row.add_theme_constant_override("separation", 12)
	_private_row.visible = false
	column.add_child(_private_row)
	var private_note := UiStyle.label("", &"DimLabel")
	private_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	private_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	private_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if Platform.is_web():
		private_note.text = tr("LOBBY_PRIVATE_WEB_NOTE")
	elif Online.available():
		private_note.text = tr("LOBBY_PRIVATE_NOTE_ONLINE")
	else:
		private_note.text = tr("LOBBY_PRIVATE_NOTE")
	_private_row.add_child(private_note)
	var host_btn := UiStyle.menu_button("MENU_HOST_LAN", &"PrimaryButton")
	host_btn.custom_minimum_size = Vector2(240, 58)
	host_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	host_btn.set_meta("ui_key", "MENU_HOST_LAN")
	host_btn.disabled = Platform.is_web()  # browsers cannot host
	host_btn.pressed.connect(_host_lobby.bind(false))
	_private_row.add_child(host_btn)
	if Online.available() and not Platform.is_web():
		var invite_btn := UiStyle.menu_button("LOBBY_HOST_INVITE", &"GhostButton")
		invite_btn.custom_minimum_size = Vector2(260, 58)
		invite_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		invite_btn.set_meta("ui_key", "LOBBY_HOST_INVITE")
		invite_btn.pressed.connect(_host_lobby.bind(true))
		_private_row.add_child(invite_btn)
	var join_btn := UiStyle.menu_button("MENU_JOIN", &"GhostButton")
	join_btn.custom_minimum_size = Vector2(200, 58)
	join_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	join_btn.set_meta("ui_key", "MENU_JOIN")
	join_btn.pressed.connect(_show.bind(Page.JOIN))
	_private_row.add_child(join_btn)
	var options := HBoxContainer.new()
	_options_row = options
	options.add_theme_constant_override("separation", 32)
	column.add_child(options)
	_mode_chips = _option(options, "MENU_SECTION_MODE", GameMode.CHIP_KEYS, c.game_mode,
			func(i: int) -> void: _save_choice("mode", GameMode.IDS[i]))
	_duration_chips = _option(options, "MENU_SECTION_DURATION", MenuKit.duration_labels(),
			LobbySession.DURATIONS.find(c.minutes),
			func(i: int) -> void: _save_choice("minutes", LobbySession.DURATIONS[i]))
	var bot_options := HBoxContainer.new()
	_bot_options_row = bot_options
	bot_options.add_theme_constant_override("separation", 32)
	column.add_child(bot_options)
	_bot_stepper = _stepper(bot_options, "LOBBY_PLAYERS_COUNT",
			Stepper.new(1, c.max_bots(), c.clamp_bots(c.bots, false)),
			func(n: int) -> void: _save_choice("bots", n))
	_difficulty_chips = _option(bot_options, "MENU_SECTION_BOT_DIFFICULTY", MenuKit.difficulty_labels(),
			c.bot_difficulty, func(i: int) -> void: _save_choice("bot_difficulty", BotBrain.DIFFICULTY_IDS[i]))
	_ff_chips = _option(bot_options, "MENU_SECTION_FRIENDLY_FIRE", ["MENU_OFF", "MENU_ON"], 1 if c.friendly_fire else 0,
			func(i: int) -> void: _save_choice("friendly_fire", i == 1))
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 14)
	column.add_child(bottom)
	var hint := UiStyle.label("", &"DimLabel")
	_solo_hint = hint
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bottom.add_child(hint)
	var watch := UiStyle.menu_button("MENU_WATCH", &"GhostButton")
	_watch_button = watch
	watch.custom_minimum_size = Vector2(220, 64)
	watch.alignment = HORIZONTAL_ALIGNMENT_CENTER
	watch.pressed.connect(_start_solo.bind(true))
	bottom.add_child(watch)
	var start := UiStyle.menu_button("LOBBY_START_GAME", &"PrimaryButton")
	_start_button = start
	start.custom_minimum_size = Vector2(360, 64)
	start.alignment = HORIZONTAL_ALIGNMENT_CENTER
	start.add_theme_font_size_override("font_size", 30)
	start.pressed.connect(_start_battle)
	bottom.add_child(start)
	_first[Page.SOLO] = start
	_update_solo()


## A captioned chip row in `parent`.
func _option(parent: Control, caption: String, labels: Array, selected: int, on_select: Callable) -> HBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	parent.add_child(box)
	box.add_child(MenuKit.section(caption))
	var chips := MenuKit.chips(labels, selected, on_select)
	box.add_child(chips)
	return chips


## A captioned stepper in `parent`; `on_change(value)`.
func _stepper(parent: Control, caption: String, stepper: Stepper, on_change: Callable) -> Stepper:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	parent.add_child(box)
	box.add_child(MenuKit.section(caption))
	box.add_child(stepper)
	stepper.changed.connect(on_change)
	return stepper


func _build_host() -> void:
	var column := _page_root(Page.HOST)
	column.add_child(MenuKit.header("MENU_HOST", "MENU_BACK", _go_back))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.custom_minimum_size.y = 300 if Platform.is_mobile() else HOST_CARD_DESKTOP.y
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	var lan := _card(row, "MENU_HOST_LAN", "MENU_HOST_LAN_SUB", "lan", _host_lobby.bind(false))
	lan.accent = UiStyle.VIOLET
	var online := _card(row, "MENU_HOST_ONLINE", "MENU_HOST_ONLINE_SUB", "online", _host_lobby.bind(true))
	if not Platform.is_mobile():
		lan.custom_minimum_size = HOST_CARD_DESKTOP
		online.custom_minimum_size = HOST_CARD_DESKTOP
	_first[Page.HOST] = lan
	var after := Control.new()
	after.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(after)
	column.add_child(UiStyle.label("MENU_HOST_HINT", &"DimLabel"))


func _build_join() -> void:
	var column := _page_root(Page.JOIN)
	column.add_child(MenuKit.header("MENU_JOIN", "MENU_BACK", _go_back))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(row)
	# Left: every game we can see.
	var games := PanelContainer.new()
	games.theme_type_variation = &"CardPanel"
	games.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	games.size_flags_stretch_ratio = 1.8
	row.add_child(games)
	var list_box := VBoxContainer.new()
	list_box.add_theme_constant_override("separation", 10)
	games.add_child(list_box)
	_games_label = MenuKit.section("MENU_GAMES_SEARCHING")
	list_box.add_child(_games_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_box.add_child(scroll)
	_game_list = VBoxContainer.new()
	_game_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_game_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_game_list)
	# Right: join by address or invite code.
	var direct := PanelContainer.new()
	direct.theme_type_variation = &"CardPanel"
	direct.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	direct.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(direct)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	direct.add_child(box)
	box.add_child(MenuKit.section("MENU_JOIN_DIRECT"))
	var hint_key := "MENU_JOIN_DIRECT_HINT" if Online.available() else "MENU_JOIN_DIRECT_HINT_LAN"
	var hint := UiStyle.label("MENU_JOIN_DIRECT_HINT_WEB" if Platform.is_web() else hint_key, &"DimLabel")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint)
	_address_edit = LineEdit.new()
	_address_edit.placeholder_text = "MENU_ADDRESS_PLACEHOLDER" if Online.available() else "MENU_ADDRESS_PLACEHOLDER_LAN"
	_address_edit.select_all_on_focus = true
	_address_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_URL
	_address_edit.custom_minimum_size.y = 52
	var last: Variant = Settings.get_value("profile", "last_address")
	_address_edit.text = last if last is String else ""
	if Platform.is_web() and _address_edit.text.is_empty():
		# The page usually comes from the host itself.
		var page_host: Variant = JavaScriptBridge.eval("location.hostname")
		_address_edit.text = page_host if page_host is String else ""
	_address_edit.text_submitted.connect(func(_t: String) -> void: _join_manual())
	box.add_child(_address_edit)
	var connect := UiStyle.menu_button("MENU_CONNECT", &"PrimaryButton")
	connect.alignment = HORIZONTAL_ALIGNMENT_CENTER
	connect.pressed.connect(_join_manual)
	box.add_child(connect)
	# Spectate: games already playing are joined as a watcher.
	_watch_toggle = CheckButton.new()
	_watch_toggle.text = "MENU_JOIN_WATCH"
	_watch_toggle.button_pressed = Platform.user_args.has("--spectate")
	_watch_toggle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_watch_toggle)
	_join_status = UiStyle.label("")
	_join_status.add_theme_color_override("font_color", UiStyle.DANGER)
	_join_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_join_status)
	_first[Page.JOIN] = _address_edit


## Shows a page with a short slide-in; sub-pages dim the backdrop.
func _show(page: int, animate: bool = true) -> void:
	_page = page
	for p: int in _pages:
		(_pages[p] as Control).visible = p == page
	_set_browsing(page == Page.JOIN)
	if page == Page.SOLO:
		_update_solo()
	var root: Control = _pages[page]
	var tween := create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(_dim, "modulate:a", 0.0 if page == Page.HOME else 0.62, 0.3)
	if animate:
		# Slide by the margin: moving an anchored page would break its size.
		root.modulate.a = 0.0
		tween.tween_property(root, "modulate:a", 1.0, 0.25)
		tween.tween_method(func(v: float) -> void: root.add_theme_constant_override("margin_left", roundi(v)),
				MARGIN.x + 48.0, MARGIN.x, 0.3)
	(_first[page] as Control).grab_focus.call_deferred()


func _go_back() -> void:
	if _page == Page.HOME:
		return
	var from := _page
	_show(Page.HOME)
	if _opener.has(from):  # focus the card that led here
		(_opener[from] as Control).grab_focus.call_deferred()


## Escape / Android back: up to the home page, then asks to quit.
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or _settings.visible or _profile_panel.visible \
			or (_update_notice.dialog != null and _update_notice.dialog.visible):
		return
	get_viewport().set_input_as_handled()
	if _quit_panel.visible:
		_quit_panel.visible = false
		(_first[Page.HOME] as Control).grab_focus()
	elif _page != Page.HOME:
		_go_back()
	elif not Platform.is_web():
		_quit_panel.visible = true


func _make_quit_panel() -> Control:
	var parts := UiStyle.menu_overlay()
	var root: Control = parts[0]
	var box: VBoxContainer = parts[1]
	root.visible = false
	var text := UiStyle.label("QUIT_CONFIRM", &"HeaderLabel")
	text.add_theme_font_size_override("font_size", 30)
	box.add_child(text)
	var stay := UiStyle.menu_button("LEAVE_CONFIRM_NO", &"PrimaryButton")
	stay.pressed.connect(func() -> void:
		root.visible = false
		(_first[Page.HOME] as Control).grab_focus())
	box.add_child(stay)
	var quit := UiStyle.menu_button("MENU_QUIT")
	quit.pressed.connect(get_tree().quit)
	box.add_child(quit)
	root.visibility_changed.connect(func() -> void:
		if root.visible:
			stay.grab_focus())
	return root


## Entrance: the title slides in and the cards fade up one after another.
func _animate_in() -> void:
	var home: Control = _pages[Page.HOME]
	var title: Control = home.find_child("Title", true, false)
	var tween := create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	title.modulate.a = 0.0
	tween.tween_property(title, "modulate:a", 1.0, 0.5)
	tween.tween_method(func(v: float) -> void: home.add_theme_constant_override("margin_left", roundi(v)),
			MARGIN.x - 40.0, MARGIN.x, 0.6)


## `color`: red for errors (UiStyle.DANGER, spelled out because a
## default value must be a constant), gold for plain information
## (friends and events are not errors).
func _show_status(text: String, color: Color = Color(1.0, 0.302, 0.369)) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", color)
	_status.visible = true
	_join_status.text = text if _page == Page.JOIN else ""


## Rail Home: back to the resting lobby — hero facing the camera with
## its sway, notices cleared, player card refreshed.
func _go_home() -> void:
	_backdrop.reset_hero_rotation()
	_status.visible = false
	_update_player_card()


## Rail Events: the running event, in words (the same event the card
## on the right advertises; its rewards live under Missions).
func _show_event_info() -> void:
	_show_status(tr("LOBBY_EVENT_TITLE") + " — " + tr("LOBBY_EVENT_SUB"), UiStyle.ACCENT)


# --- Hero turntable (drag on the hero area, or the rotate buttons) ---

## A press on the empty centre starts a hero drag. Touch reaches here
## as emulated mouse events (the project default), so one code path
## turns the hero for both mouse and finger, never twice.
func _on_hero_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT and button.pressed and _page == Page.HOME:
			_hero_dragging = true
			accept_event()


## While a hero drag is live, motion anywhere turns the hero (the
## pointer may leave the centre mid-drag) and releasing ends it.
## Nothing is consumed, and a drag can only start on the empty hero
## area, so buttons are never affected.
func _input(event: InputEvent) -> void:
	if not _hero_dragging:
		return
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_backdrop.rotate_hero(motion.relative.x * 0.01)
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT and not button.pressed:
			_hero_dragging = false


# --- Player card ---

## Level badge and XP progress from the local profile (PLAN §3.13).
func _update_player_card() -> void:
	var lv := ProfileData.level_for(Profile.data.xp())
	_badge.text = str(lv.level)
	_chip_name.text = _player_name()
	_xp_bar.max_value = lv.needed
	_xp_bar.value = lv.into
	_xp_label.text = tr("MENU_XP_PROGRESS") % [lv.level, lv.into, lv.needed]
	if _gems_label != null:
		_gems_label.text = tr("MENU_GEMS") % Profile.data.gems()
	if _coins_button != null:
		var claim_day := Profile.data.daily_claim_day(Time.get_date_string_from_system())
		_coins_button.text = tr("MENU_COINS_GIFT") % Profile.data.coins() if claim_day > 0 \
				else tr("MENU_COINS") % Profile.data.coins()


## The profile name, or a dev `--name` for this session.
func _player_name() -> String:
	return ServerSession.sanitize_name(Platform.get_user_arg("--name", MatchConfig.profile_name()))


# --- Single player: map, mode, duration and bots (saved for next time) ---

func _save_choice(key: String, value: Variant) -> void:
	Settings.set_value("profile", key, value)
	Settings.save_settings()
	_update_solo()


## Bots offline or private with friends; the online card is disabled
## and can never select anything.
func _set_battle_kind(kind: int) -> void:
	_battle_kind = kind
	_update_solo()


## The big start button follows the selected card: start the bots
## match, or host the private lobby (which shows the address/code).
func _start_battle() -> void:
	if _battle_kind == BattleKind.PRIVATE:
		if not Platform.is_web():
			_host_lobby(false)
	else:
		_start_solo()


## A map card's second line: play-area size and combat type.
func _map_card_subtitle(id: String) -> String:
	var size: Vector2 = Maps.size_m(id)
	var size_text: String = tr("MAP_SIZE_SHORT") % [int(size.x), int(size.y)]
	return size_text + " · " + tr(Maps.combat_key(id))


func _update_solo() -> void:
	if _solo_hint == null:
		return  # still building the page
	var c := MatchConfig.make(MatchConfig.Mode.OFFLINE, "", MatchConfig.profile_bots())
	var private: bool = _battle_kind == BattleKind.PRIVATE
	for i in _battle_tiles.size():
		_battle_tiles[i].selected = (i == 1) == private
	_private_row.visible = private
	# Duration/bots/difficulty/friendly-fire rows belong to the bots
	# match here; a private host sets the same things in the lobby.
	# Map and mode stay: they are the host's saved choice too.
	_options_row.visible = not private
	_bot_options_row.visible = not private
	_watch_button.disabled = private  # watching is bots-only
	_start_button.text = tr("MENU_HOST") if private else tr("LOBBY_START_GAME")
	_start_button.disabled = private and Platform.is_web()
	for i in _map_tiles.size():
		_map_tiles[i].selected = Maps.PLAYABLE[i] == c.map
		# Composed text, so refresh it here: a language change then
		# rewords every card, not just the key-based titles.
		_map_tiles[i].subtitle = _map_card_subtitle(Maps.PLAYABLE[i])
		_map_tiles[i].queue_redraw()
	if Maps.PLAYABLE.has(c.map):
		var size: Vector2 = Maps.size_m(c.map)
		var area_text: String = tr("MAP_AREA") % [int(size.x), int(size.y), Maps.area_m2(c.map)]
		_map_detail.text = tr(Maps.LIST[c.map].name) + " — " + tr(Maps.blurb_key(c.map)) \
				+ " · " + area_text + " · " + tr(Maps.combat_key(c.map))
	else:
		_map_detail.text = tr(Maps.LIST[c.map].name) if Maps.has(c.map) else ""
	MenuKit.select_chip(_mode_chips, c.game_mode)
	for tile in _mode_cards:
		tile.selected = str(tile.get_meta("mode_id")) == GameMode.IDS[c.game_mode]
	var bots := c.clamp_bots(c.bots, false)
	if private:
		_solo_hint.text = tr("LOBBY_PRIVATE_HINT")
	elif c.game_mode == GameMode.WAVES:
		_solo_hint.text = tr("MENU_SOLO_HINT_WAVES")
	else:
		_solo_hint.text = tr("MENU_SOLO_HINT_ONE") if bots == 1 else tr("MENU_SOLO_HINT") % bots
	MenuKit.select_chip(_duration_chips, LobbySession.DURATIONS.find(c.minutes))
	_bot_stepper.set_value(bots)
	MenuKit.select_chip(_difficulty_chips, c.bot_difficulty)
	MenuKit.select_chip(_ff_chips, 1 if c.friendly_fire else 0)
	# Co-op waves bring their own bots; friendly fire needs teams.
	_bot_stepper.set_enabled(c.game_mode != GameMode.WAVES)
	MenuKit.set_chips_enabled(_ff_chips, MatchConfig.friendly_fire_applies(c.game_mode))


## After a match was lost to the network, a button rejoins it with our
## token while the server keeps our place (PLAN §3.4: 60 s).
func _offer_rejoin() -> void:
	var offer := MatchConfig.open_rejoin()
	if offer.is_empty():
		return
	var button := UiStyle.menu_button("MENU_REJOIN", &"PrimaryButton")
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.custom_minimum_size = Vector2(320, 54)
	_notices.add_child(button)
	button.pressed.connect(func() -> void:
		var config: MatchConfig = offer.config
		config.reconnect_token = offer.token
		config.map_retried = false
		config.from_lobby = false
		MatchConfig.rejoin = {}
		MatchConfig.pending = config
		LoadingCover.change_scene(get_tree(), MATCH))
	get_tree().create_timer((int(offer.until_ms) - Time.get_ticks_msec()) / 1000.0).timeout.connect(func() -> void:
		if is_instance_valid(button):
			button.queue_free())
	_first[Page.HOME] = button


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready():
		_try_join_link()
	elif what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_update_solo()  # reword composed card/detail/hint text


## ionfall://join?host=…&port=… (PLAN §3.6): from the command line or an
## Android intent.
func _try_join_link() -> bool:
	var link := Platform.take_join_link()
	if link.is_empty():
		return false
	var config := _config(MatchConfig.Mode.JOIN)
	config.address = link.host
	config.port = link.port
	_go(LOBBY, config)
	return true


# --- Join: LAN and online games, or an address / invite code ---

## While the join screen is open, LAN beacons are heard and online games are
## listed every few seconds (PLAN §3.6).
func _set_browsing(on: bool) -> void:
	if Platform.is_web():
		_games_label.text = tr("MENU_LAN_UNAVAILABLE_WEB")  # no UDP broadcast in browsers
		return
	if on and _browser == null:
		_browser = Discovery.Browser.new()
		_browser.changed.connect(_refresh_games)
		add_child(_browser)
		_refresh_games()
		if Online.available():
			_list_online()
	elif not on and _browser != null:
		_browser.queue_free()
		_browser = null


func _list_online() -> void:
	if _listing:
		return
	_listing = true
	while _browser != null and is_inside_tree():
		var listed: Dictionary = await Online.list_games(_player_name())
		if not is_inside_tree():
			return
		_online_games = listed.get("games", [])
		_online_error = listed.get("error", "")
		_refresh_games()
		await get_tree().create_timer(ONLINE_LIST_INTERVAL_S).timeout
	_listing = false


func _refresh_games() -> void:
	for child in _game_list.get_children():
		child.queue_free()
	var lan := _browser.sorted() if _browser != null else []
	var count := lan.size() + _online_games.size()
	if _browser != null and not _browser.listening and _online_games.is_empty():
		_games_label.text = tr("MENU_LAN_UNAVAILABLE")
	else:
		_games_label.text = tr("MENU_GAMES_SEARCHING") if count == 0 else tr("MENU_GAMES") % count
	if not _online_error.is_empty():
		_games_label.text += " · " + tr("NET_ONLINE_ERROR") % _online_error
	if count == 0:
		var empty := UiStyle.label("MENU_GAMES_EMPTY", &"DimLabel", HORIZONTAL_ALIGNMENT_CENTER)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.custom_minimum_size.y = 160
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_game_list.add_child(empty)
	for b: Discovery.Beacon in lan:
		var lobby := b.flags & Discovery.FLAG_LOBBY != 0
		var row := _game_row("lan", b.name, b.mode, b.map, b.combatants, b.max_combatants, lobby)
		if not b.compatible():
			row.subtitle += " · " + tr("MENU_LAN_OTHER_VERSION") % b.build
			row.disabled = true
		var address := b.address
		var port := b.game_port
		var map := b.map
		row.pressed.connect(func() -> void:
			var config := _config(MatchConfig.Mode.JOIN)
			config.address = address
			config.port = port
			config.spectate = _watch_toggle.button_pressed and not lobby
			if Maps.has(map):
				config.map = map
			_go(LOBBY if lobby else MATCH, config))
	for g: Dictionary in _online_games:
		var lobby: bool = g.get("state", "") == "lobby"
		var row := _game_row("online", str(g.get("name", g.code)), str(g.get("mode", "ffa")),
				str(g.get("map", "")), int(g.get("players", 0)), int(g.get("max", 0)), lobby)
		var host_id: String = g.host_id
		var code: String = g.code
		var map := str(g.get("map", ""))
		row.pressed.connect(func() -> void:
			var config := _config(MatchConfig.Mode.JOIN)
			config.online = true
			config.online_code = code
			config.online_host = host_id
			config.spectate = _watch_toggle.button_pressed and not lobby
			if Maps.has(map):
				config.map = map
			_go(LOBBY if lobby else MATCH, config))


## A game card over its map's picture: "Name's game · 2/8" above
## "LAN · In lobby · Mode · Map"; green while in the lobby, orange playing.
func _game_row(kind: String, title: String, mode: String, map: String, players: int, max_players: int,
		lobby: bool) -> MenuTile:
	var map_name := tr(Maps.LIST[map].name) if Maps.has(map) else map
	var mode_name := tr(GameMode.NAME_KEYS[GameMode.from_id(mode)])
	var heading := title + ("  ·  %d/%d" % [players, max_players] if max_players > 0 else "")
	var details := " · ".join(PackedStringArray([tr("MENU_TAG_LAN" if kind == "lan" else "MENU_TAG_ONLINE"),
			tr("MENU_IN_LOBBY" if lobby else "MENU_IN_MATCH"), mode_name, map_name]))
	var thumb: Texture2D = Art.texture(Maps.LIST[map].thumb) if Maps.has(map) and Maps.LIST[map].has("thumb") else null
	var row := MenuTile.make(heading, details, kind, thumb)
	row.set_meta("ui_key", heading + " · " + details)
	row.accent = UiStyle.VIOLET if lobby else UiStyle.ACCENT
	row.custom_minimum_size.y = 96
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_game_list.add_child(row)
	return row


## Address (optionally :port) or invite code from the field: into the
## host's lobby (or its match, if it already started).
func _join_manual() -> void:
	var config := _config(MatchConfig.Mode.JOIN)
	config.spectate = _watch_toggle.button_pressed
	var code := Online.parse_code(_address_edit.text)
	if not code.is_empty() and Online.available():
		config.online = true
		config.online_code = code
		Settings.set_value("profile", "last_address", code)
	else:
		var address := _address_edit.text.strip_edges()
		var colon := address.rfind(":")
		if colon > 0 and address.count(":") == 1 and address.substr(colon + 1).is_valid_int():
			config.port = clampi(address.substr(colon + 1).to_int(), 1, 65535)
			address = address.left(colon)
		# Browsers resolve names themselves (the page's own host is prefilled).
		var web_name := Platform.is_web() and not address.is_empty() and not " " in address
		if not address.is_valid_ip_address() and not web_name:
			_show_status(tr("MENU_BAD_ADDRESS"))
			return
		config.address = address
		Settings.set_value("profile", "last_address", address)
	Settings.save_settings()
	_go(LOBBY, config)


# --- Starting ---

## `watch`: spectator mode, bots only (a bot fills our place).
func _start_solo(watch: bool = false) -> void:
	var config := _config(MatchConfig.Mode.OFFLINE, MatchConfig.profile_bots())
	config.bots = config.clamp_bots(config.bots, false)
	config.spectate = watch or Platform.user_args.has("--spectate")
	_go(MATCH, config)


func _host_lobby(online: bool) -> void:
	var config := _config(MatchConfig.Mode.HOST, MatchConfig.profile_bots())
	config.online = online
	config.bots = config.clamp_bots(config.bots, true)
	_go(LOBBY, config)


## Dev quick launch: a hosted match without a lobby (soak tests).
func _host_match(online: bool) -> void:
	var config := _config(MatchConfig.Mode.HOST, MatchConfig.profile_bots())
	config.online = online
	config.bots = config.clamp_bots(config.bots, true)
	_go(MATCH, config)


func _config(mode: int, bots: int = 0) -> MatchConfig:
	return MatchConfig.make(mode, _player_name(), bots)


func _go(scene: String, config: MatchConfig) -> void:
	MatchConfig.pending = config
	if scene == MATCH:
		LoadingCover.change_scene(get_tree(), scene)
	else:
		get_tree().change_scene_to_file(scene)
