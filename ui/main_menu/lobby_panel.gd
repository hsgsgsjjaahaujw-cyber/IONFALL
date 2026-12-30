class_name LobbyPanel
extends Control
## MX1 lobby screens drawn in code (no external art): weapons gallery,
## inventory/gifts, royal Battle Pass and missions. Rewards are local
## profile coins only; claiming is recorded in the profile dictionary.

signal closed

enum Kind { WEAPONS, INVENTORY, PASS, MISSIONS }

const WEAPON_FILES := ["pulse_rifle", "burst_rifle", "flux_smg", "scatter_gun",
		"rail_sniper", "arc_launcher", "mag_pistol", "frag_grenade", "melee"]
const PASS_LEVELS := 20

var kind: int = Kind.WEAPONS
var _column: VBoxContainer


func _init(p_kind: int = Kind.WEAPONS) -> void:
	kind = p_kind
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(UiStyle.BG, 0.95)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 64)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 30)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	root.add_child(head)
	var titles := ["LOBBY_WEAPONS", "LOBBY_INVENTORY", "LOBBY_PASS", "LOBBY_MISSIONS"]
	var title := UiStyle.label(titles[kind], &"HeaderLabel")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var back := UiStyle.menu_button("MENU_BACK", &"GhostButton")
	back.custom_minimum_size = Vector2(170, 54)
	back.pressed.connect(close)
	head.add_child(back)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	_column = VBoxContainer.new()
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.add_theme_constant_override("separation", 12)
	scroll.add_child(_column)


func open() -> void:
	_rebuild()
	visible = true


func close() -> void:
	visible = false
	closed.emit()


func _rebuild() -> void:
	for child in _column.get_children():
		child.queue_free()
	match kind:
		Kind.WEAPONS:
			_build_weapons()
		Kind.INVENTORY:
			_build_inventory()
		Kind.PASS:
			_build_pass()
		Kind.MISSIONS:
			_build_missions()


func _card() -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"CardPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	return box


func _stat_bar(box: VBoxContainer, key: String, value: float) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var label := UiStyle.label(key, &"DimLabel")
	label.custom_minimum_size.x = 150
	row.add_child(label)
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.value = clampf(value, 0.0, 1.0)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(260, 14)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)


class WeaponArt:
	extends Control
	var weapon_id: StringName

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.06, 0.04, 0.9))
		draw_rect(Rect2(Vector2.ZERO, size), UiStyle.ACCENT, false, 2.0)
		WeaponIcons.draw(self, weapon_id, Rect2(Vector2(14, 10), size - Vector2(28, 20)), UiStyle.ACCENT)


func _build_weapons() -> void:
	_column.add_child(UiStyle.label("LOBBY_WEAPONS_SUB", &"DimLabel"))
	var kills: Dictionary = Profile.data.stats().get("weapon_kills", {})
	for file in WEAPON_FILES:
		var w: Resource = load("res://data/weapons/%s.tres" % file)
		if w == null:
			continue
		var box := _card()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		box.add_child(row)
		var art := WeaponArt.new()
		art.weapon_id = StringName(file)
		art.custom_minimum_size = Vector2(240, 92)
		row.add_child(art)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 6)
		row.add_child(info)
		var name_label := UiStyle.label("WEAPON_" + file.to_upper(), &"HeaderLabel")
		info.add_child(name_label)
		var dmg := float(w.get("damage"))
		var ticks := maxi(int(w.get("ticks_between_shots")), 1)
		var zoom := float(w.get("scope_zoom"))
		var meta := UiStyle.label("", &"DimLabel")
		meta.text = tr("LOBBY_WEAPON_META") % [int(w.get("mag_size")), int(kills.get(file, 0))]
		info.add_child(meta)
		_stat_bar(info, "LOBBY_STAT_DAMAGE", dmg / 110.0)
		_stat_bar(info, "LOBBY_STAT_RATE", 12.0 / float(ticks))
		_stat_bar(info, "LOBBY_STAT_RANGE", zoom / 4.0)


func _build_inventory() -> void:
	var d := Profile.data
	var box := _card()
	box.add_child(UiStyle.label("LOBBY_INVENTORY_SUB", &"DimLabel"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	box.add_child(grid)
	var daily: Dictionary = d.data.get("daily", {})
	var items := [
		["LOBBY_ITEM_SHADAT", d.coins()],
		["LOBBY_ITEM_GEMS", int(d.data.get("gems", 0))],
		["LOBBY_ITEM_OUTFITS", Array(d.data.get("outfits_owned", [])).size()],
		["LOBBY_ITEM_STREAK", int(daily.get("streak", 0))],
		["LOBBY_ITEM_LEVEL", ProfileData.level_for(d.xp()).level],
		["LOBBY_ITEM_XP", d.xp()],
	]
	for item in items:
		var cell := PanelContainer.new()
		cell.theme_type_variation = &"CardPanel"
		cell.custom_minimum_size = Vector2(230, 110)
		grid.add_child(cell)
		var cell_box := VBoxContainer.new()
		cell.add_child(cell_box)
		var amount := UiStyle.label(str(item[1]), &"HeaderLabel", HORIZONTAL_ALIGNMENT_CENTER)
		amount.add_theme_color_override("font_color", UiStyle.ACCENT)
		cell_box.add_child(amount)
		cell_box.add_child(UiStyle.label(item[0], &"DimLabel", HORIZONTAL_ALIGNMENT_CENTER))
	var gift := UiStyle.menu_button("LOBBY_OPEN_GIFTS", &"PrimaryButton")
	gift.alignment = HORIZONTAL_ALIGNMENT_CENTER
	gift.pressed.connect(close)
	_column.add_child(gift)


func _pass_reward(level: int) -> int:
	return 50 + level * 25


func _build_pass() -> void:
	var lv := ProfileData.level_for(Profile.data.xp())
	var head := _card()
	var title := UiStyle.label("LOBBY_PASS_SUB", &"DimLabel")
	head.add_child(title)
	var progress := UiStyle.label("", &"HeaderLabel")
	progress.text = tr("LOBBY_PASS_PROGRESS") % [lv.level, PASS_LEVELS]
	head.add_child(progress)
	var claimed: Array = Array(Profile.data.data.get("pass_claimed", []))
	for level in range(1, PASS_LEVELS + 1):
		var box := _card()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		box.add_child(row)
		var label := UiStyle.label("", &"HeaderLabel")
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.text = tr("LOBBY_PASS_LEVEL") % [level, _pass_reward(level)]
		row.add_child(label)
		var button := UiStyle.menu_button("", &"PrimaryButton")
		button.custom_minimum_size = Vector2(220, 52)
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		if claimed.has(level):
			button.text = "LOBBY_CLAIMED"
			button.disabled = true
		elif lv.level >= level:
			button.text = "LOBBY_CLAIM"
			button.pressed.connect(_claim_pass.bind(level))
		else:
			button.text = "LOBBY_LOCKED"
			button.disabled = true
		row.add_child(button)


func _claim_pass(level: int) -> void:
	var claimed: Array = Array(Profile.data.data.get("pass_claimed", []))
	if claimed.has(level):
		return
	claimed.append(level)
	Profile.data.data["pass_claimed"] = claimed
	Profile.data.add_coins(_pass_reward(level))
	Profile.save()
	_rebuild()


func _missions() -> Array:
	var s := Profile.data.stats()
	var kills := int(s.vs_players.kills) + int(s.vs_bots.kills)
	return [
		["mission_kills_10", "LOBBY_MISSION_KILLS", 10, kills, 100],
		["mission_kills_50", "LOBBY_MISSION_KILLS", 50, kills, 300],
		["mission_wins_1", "LOBBY_MISSION_WINS", 1, int(s.wins), 150],
		["mission_wins_5", "LOBBY_MISSION_WINS", 5, int(s.wins), 500],
		["mission_matches_5", "LOBBY_MISSION_MATCHES", 5, int(s.matches), 200],
		["mission_headshots_10", "LOBBY_MISSION_HEADSHOTS", 10, int(s.headshot_kills), 250],
	]


func _build_missions() -> void:
	_column.add_child(UiStyle.label("LOBBY_MISSIONS_SUB", &"DimLabel"))
	var claimed: Array = Array(Profile.data.data.get("missions_claimed", []))
	for m in _missions():
		var box := _card()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		box.add_child(row)
		var label := UiStyle.label("", &"HeaderLabel")
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.text = tr(m[1]) % [mini(int(m[3]), int(m[2])), int(m[2]), int(m[4])]
		row.add_child(label)
		var button := UiStyle.menu_button("", &"PrimaryButton")
		button.custom_minimum_size = Vector2(220, 52)
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		if claimed.has(m[0]):
			button.text = "LOBBY_CLAIMED"
			button.disabled = true
		elif int(m[3]) >= int(m[2]):
			button.text = "LOBBY_CLAIM"
			button.pressed.connect(_claim_mission.bind(String(m[0]), int(m[4])))
		else:
			button.text = "LOBBY_LOCKED"
			button.disabled = true
		row.add_child(button)


func _claim_mission(id: String, reward: int) -> void:
	var claimed: Array = Array(Profile.data.data.get("missions_claimed", []))
	if claimed.has(id):
		return
	claimed.append(id)
	Profile.data.data["missions_claimed"] = claimed
	Profile.data.add_coins(reward)
	Profile.save()
	_rebuild()
