class_name LobbyPanel
extends Control
## MX1 lobby screens drawn in code (no external art): weapons gallery,
## inventory/gifts, royal Battle Pass and missions. Rewards are local
## profile coins only; claiming is recorded in the profile dictionary.

signal closed

enum Kind { WEAPONS, INVENTORY, PASS, MISSIONS }

const WEAPON_FILES := ["pulse_rifle", "burst_rifle", "flux_smg", "scatter_gun",
		"rail_sniper", "arc_launcher", "lmg", "mag_pistol", "frag_grenade", "melee",
		"void_rifle", "storm_pistol"]
const PASS_LEVELS := 20
## Weekly missions: id, label key, goal, weekly_progress field, Shadat.
## Bigger goals/rewards than the lifetime missions; progress and claims
## reset each week (Profile.data.weekly_progress / claim_weekly_mission).
const WEEKLY_MISSIONS := [
	["weekly_kills_50", "LOBBY_MISSION_KILLS", 50, "kills", 600],
	["weekly_wins_5", "LOBBY_MISSION_WINS", 5, "wins", 800],
	["weekly_matches_15", "LOBBY_MISSION_MATCHES", 15, "matches", 500],
	["weekly_headshots_25", "LOBBY_MISSION_HEADSHOTS", 25, "headshots", 700],
	["weekly_kills_150", "LOBBY_MISSION_KILLS", 150, "kills", 1500],
]

var kind: int = Kind.WEAPONS
var _column: VBoxContainer
var _crate_note: String = ""  ## last crate reveal, kept across rebuilds
var _preview_weapon: String = ""  ## weapon shown in the 3D preview
var _preview_pivot: Node3D  ## rotating holder inside the preview viewport
var _preview_viewport: SubViewport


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
	if is_instance_valid(_preview_viewport):
		_preview_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	closed.emit()


## Slow turntable for the weapon preview.
func _process(delta: float) -> void:
	if visible and kind == Kind.WEAPONS and is_instance_valid(_preview_pivot):
		_preview_pivot.rotation.y += delta * 0.7


func _rebuild() -> void:
	_preview_pivot = null
	_preview_viewport = null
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
	var tint: Color = UiStyle.ACCENT  ## the equipped skin's energy colour

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.02, 0.09, 0.92))
		draw_rect(Rect2(Vector2.ZERO, size), tint, false, 2.0)
		WeaponIcons.draw(self, weapon_id, Rect2(Vector2(14, 10), size - Vector2(28, 20)), tint)


func _build_weapons() -> void:
	# Generated purple-rifle showcase banner over the gallery.
	_column.add_child(Art.banner("res://ui/art/banner_weapon.b64", 170))
	_column.add_child(UiStyle.label("LOBBY_WEAPONS_SUB", &"DimLabel"))
	var balance := UiStyle.label("", &"HeaderLabel")
	balance.text = tr("LOBBY_WEAPON_BALANCE") % Profile.data.coins()
	_column.add_child(balance)
	_build_weapon_preview()
	var kills: Dictionary = Profile.data.stats().get("weapon_kills", {})
	for file in WEAPON_FILES:
		var w: Resource = load("res://data/weapons/%s.tres" % file)
		if w == null:
			continue
		var box := _card()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		box.add_child(row)
		var skin_id: String = Profile.data.weapon_skin(file)
		var art := WeaponArt.new()
		art.weapon_id = StringName(file)
		art.tint = WeaponModels.skin_color(skin_id)
		art.custom_minimum_size = Vector2(240, 92)
		row.add_child(art)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 6)
		row.add_child(info)
		var name_label := UiStyle.label("WEAPON_" + file.to_upper(), &"HeaderLabel")
		info.add_child(name_label)
		var level := Profile.data.weapon_level(file)
		var mult := ProfileData.weapon_damage_multiplier(level)
		var mag := int(w.get("mag_size")) + ProfileData.weapon_mag_bonus(int(w.get("mag_size")), level)
		var dmg := float(w.get("damage")) * mult
		var ticks := maxi(int(w.get("ticks_between_shots")), 1)
		var zoom := float(w.get("scope_zoom"))
		var meta := UiStyle.label("", &"DimLabel")
		meta.text = tr("LOBBY_WEAPON_META") % [mag, int(kills.get(file, 0))]
		info.add_child(meta)
		_stat_bar(info, "LOBBY_STAT_DAMAGE", dmg / 110.0)
		_stat_bar(info, "LOBBY_STAT_RATE", 12.0 / float(ticks))
		_stat_bar(info, "LOBBY_STAT_RANGE", zoom / 4.0)
		var upgrade_row := HBoxContainer.new()
		upgrade_row.add_theme_constant_override("separation", 16)
		info.add_child(upgrade_row)
		var effect := UiStyle.label("", &"DimLabel")
		effect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		effect.text = (tr("LOBBY_WEAPON_LEVEL") % [level, ProfileData.WEAPON_UPGRADE_MAX_LEVEL]) \
				+ " · " + (tr("LOBBY_WEAPON_EFFECT") % [roundi((mult - 1.0) * 100.0), mag])
		upgrade_row.add_child(effect)
		var cost := Profile.data.weapon_upgrade_cost(file)
		var button := UiStyle.menu_button("", &"PrimaryButton")
		button.custom_minimum_size = Vector2(260, 52)
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		if cost < 0:
			button.text = "LOBBY_WEAPON_MAX"
			button.disabled = true
		else:
			button.text = tr("LOBBY_WEAPON_UPGRADE") % cost
			# Trial: upgrades free (price still shown).
			button.disabled = not Wardrobe.TRIAL_UNLOCK_ALL and Profile.data.coins() < cost
			button.pressed.connect(_upgrade_weapon.bind(file))
		upgrade_row.add_child(button)
		# Adopt: choosable primaries only; the adopted weapon (M249 too) is
		# what the player spawns holding, offline and online.
		if Loadouts.index_of_id(file) >= 0:
			var adopt := UiStyle.menu_button("", &"GhostButton")
			adopt.custom_minimum_size = Vector2(220, 52)
			adopt.alignment = HORIZONTAL_ALIGNMENT_CENTER
			if Profile.data.primary_weapon() == file:
				adopt.text = "LOBBY_WEAPON_ADOPTED"
				adopt.disabled = true
			else:
				adopt.text = "LOBBY_WEAPON_ADOPT"
				adopt.pressed.connect(_adopt_weapon.bind(file))
			upgrade_row.add_child(adopt)
		_build_skin_row(box, file, skin_id)


## Skin picker for one weapon: current skin + rarity, then one chip per
## skin in its energy colour. Picking saves through the profile and moves
## the 3D preview to this weapon so the new look is on show.
func _build_skin_row(box: VBoxContainer, file: String, skin_id: String) -> void:
	var skin := WeaponModels.skin_by_id(skin_id)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	box.add_child(head)
	head.add_child(UiStyle.label("LOBBY_WEAPON_SKIN", &"DimLabel"))
	var current := UiStyle.label("", &"DimLabel")
	current.text = tr(str(skin.get("name", "SKIN_DEFAULT"))) + " · " \
			+ tr(WeaponModels.rarity_name_key(str(skin.get("rarity", "common"))))
	current.add_theme_color_override("font_color", WeaponModels.skin_color(skin_id))
	head.add_child(current)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 8)
	box.add_child(chips)
	for entry: Dictionary in WeaponModels.SKINS:
		var entry_id := str(entry.id)
		var chip := UiStyle.menu_button("", &"GhostButton")
		chip.alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip.custom_minimum_size = Vector2(0, 48)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.text = ("✓ " if entry_id == skin_id else "") + tr(str(entry.name))
		var chip_color: Color = entry.color
		chip.add_theme_color_override("font_color", chip_color)
		chip.add_theme_color_override("font_hover_color", chip_color)
		chip.add_theme_color_override("font_disabled_color", chip_color)
		chip.disabled = entry_id == skin_id
		chip.pressed.connect(_select_skin.bind(file, entry_id))
		chips.add_child(chip)


func _select_skin(file: String, skin_id: String) -> void:
	Profile.set_weapon_skin(file, skin_id)
	_preview_weapon = file
	_rebuild()


## Rotating 3D preview of the previewed weapon (the adopted primary until
## a skin is picked) wearing its saved skin, on a violet-black stage.
func _build_weapon_preview() -> void:
	if not WEAPON_FILES.has(_preview_weapon):
		_preview_weapon = Profile.data.primary_weapon()
	if not WEAPON_FILES.has(_preview_weapon):
		_preview_weapon = "pulse_rifle"
	var skin_id: String = Profile.data.weapon_skin(_preview_weapon)
	var skin := WeaponModels.skin_by_id(skin_id)
	var box := _card()
	var title := UiStyle.label("", &"HeaderLabel", HORIZONTAL_ALIGNMENT_CENTER)
	title.text = tr("LOBBY_WEAPON_PREVIEW") % [
		tr("WEAPON_" + _preview_weapon.to_upper()),
		tr(str(skin.get("name", "SKIN_DEFAULT")))]
	title.add_theme_color_override("font_color", WeaponModels.skin_color(skin_id))
	box.add_child(title)
	var container := SubViewportContainer.new()
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE  # let the list scroll over it
	container.custom_minimum_size = Vector2(0, 250)
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(container)
	_preview_viewport = SubViewport.new()
	_preview_viewport.own_world_3d = true
	_preview_viewport.msaa_3d = Viewport.MSAA_2X
	_preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(_preview_viewport)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.02, 0.09)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.5, 0.9)
	env.ambient_light_energy = 0.75
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_preview_viewport.add_child(world_env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38.0, -32.0, 0.0)
	light.light_energy = 1.25
	light.shadow_enabled = false
	_preview_viewport.add_child(light)
	var camera := Camera3D.new()
	camera.fov = 38.0
	# Basis.looking_at instead of look_at: the viewport may not be inside
	# the tree yet on the frame the panel is rebuilt.
	camera.transform = Transform3D(
			Basis.looking_at(Vector3(-0.58, -0.22, -0.38).normalized(), Vector3.UP),
			Vector3(0.58, 0.2, 0.34))
	_preview_viewport.add_child(camera)
	_preview_pivot = Node3D.new()
	_preview_viewport.add_child(_preview_pivot)
	var model: Node3D = null
	if _preview_weapon == WeaponModels.GRENADE:
		model = WeaponModels.grenade(0.3)
		model.position.y = -0.15
	elif WeaponModels.has(StringName(_preview_weapon)):
		model = WeaponModels.instantiate(StringName(_preview_weapon))
		# Long guns (sniper/LMG) shrink a little so the turntable fits.
		var def: Array = WeaponModels.MODELS[StringName(_preview_weapon)]
		var fit := minf(1.0, 0.44 / maxf(float(def[0]), 0.01))
		model.scale = Vector3.ONE * fit
	if model != null:
		_preview_pivot.add_child(model)
	else:
		# Melee has no 3D model yet; its skin still tints the card icon.
		var note := UiStyle.label("LOBBY_WEAPON_PREVIEW_NONE", &"DimLabel",
				HORIZONTAL_ALIGNMENT_CENTER)
		box.add_child(note)


func _adopt_weapon(file: String) -> void:
	Profile.set_primary_weapon(file)
	_rebuild()


func _upgrade_weapon(file: String) -> void:
	if Profile.data.upgrade_weapon(file):
		Profile.save()
	_rebuild()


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
		["LOBBY_ITEM_GEMS", d.gems()],
		["LOBBY_ITEM_CRATES", d.victory_crates()],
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
	# Victory crates: won matches grant them; gems buy extra ones.
	var crate_box := _card()
	crate_box.add_child(UiStyle.label("CRATE_TITLE", &"HeaderLabel"))
	crate_box.add_child(UiStyle.label("CRATE_SUB", &"DimLabel"))
	if not _crate_note.is_empty():
		var note := UiStyle.label("", &"HeaderLabel", HORIZONTAL_ALIGNMENT_CENTER)
		note.text = _crate_note
		note.add_theme_font_size_override("font_size", 34)
		note.add_theme_color_override("font_color", UiStyle.ACCENT)
		crate_box.add_child(note)
		note.pivot_offset = note.size * 0.5
		note.scale = Vector2(0.6, 0.6)
		create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK) \
				.tween_property(note, "scale", Vector2.ONE, 0.45)
	var crate_row := HBoxContainer.new()
	crate_row.add_theme_constant_override("separation", 14)
	crate_box.add_child(crate_row)
	var open_button := UiStyle.menu_button("", &"PrimaryButton")
	open_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	open_button.custom_minimum_size = Vector2(320, 58)
	open_button.text = tr("CRATE_OPEN") % d.victory_crates()
	open_button.disabled = d.victory_crates() <= 0
	open_button.pressed.connect(_open_crate)
	crate_row.add_child(open_button)
	var buy_button := UiStyle.menu_button("", &"GhostButton")
	buy_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	buy_button.custom_minimum_size = Vector2(320, 58)
	buy_button.text = tr("CRATE_BUY") % ProfileData.CRATE_GEM_PRICE
	buy_button.disabled = d.gems() < ProfileData.CRATE_GEM_PRICE
	buy_button.pressed.connect(_buy_crate)
	crate_row.add_child(buy_button)
	var gift := UiStyle.menu_button("LOBBY_OPEN_GIFTS", &"PrimaryButton")
	gift.alignment = HORIZONTAL_ALIGNMENT_CENTER
	gift.pressed.connect(close)
	_column.add_child(gift)


func _open_crate() -> void:
	var reward := Profile.open_victory_crate(Outfits.crate_pool_ids(), WEAPON_FILES)
	_crate_note = Outfits.crate_reward_text(reward) if not reward.is_empty() else tr("CRATE_NONE")
	_rebuild()


func _buy_crate() -> void:
	_crate_note = tr("CRATE_BOUGHT") if Profile.buy_crate_with_gems() else tr("SHOP_NOT_ENOUGH_GEMS")
	_rebuild()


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
		_add_mission_row(
				tr(str(m[1])) % [mini(int(m[3]), int(m[2])), int(m[2]), int(m[4])],
				claimed.has(m[0]), int(m[3]) >= int(m[2]),
				_claim_mission.bind(String(m[0]), int(m[4])))
	# Weekly missions under the lifetime ones: this week's progress only,
	# bigger rewards, claims reset with the week.
	_column.add_child(UiStyle.label("LOBBY_WEEKLY_TITLE", &"HeaderLabel"))
	_column.add_child(UiStyle.label("LOBBY_WEEKLY_SUB", &"DimLabel"))
	var today := Time.get_date_string_from_system()
	var progress: Dictionary = Profile.data.weekly_progress(today)
	var weekly_claimed: Array = Array(progress.get("claimed", []))
	for m in WEEKLY_MISSIONS:
		var value := int(progress.get(str(m[3]), 0))
		_add_mission_row(
				tr(str(m[1])) % [mini(value, int(m[2])), int(m[2]), int(m[4])],
				weekly_claimed.has(m[0]), value >= int(m[2]),
				_claim_weekly_mission.bind(String(m[0]), int(m[4])))


## One mission card: progress line plus claim/claimed/locked button.
func _add_mission_row(text: String, is_claimed: bool, ready: bool,
		on_claim: Callable) -> void:
	var box := _card()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	var label := UiStyle.label("", &"HeaderLabel")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.text = text
	row.add_child(label)
	var button := UiStyle.menu_button("", &"PrimaryButton")
	button.custom_minimum_size = Vector2(220, 52)
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	if is_claimed:
		button.text = "LOBBY_CLAIMED"
		button.disabled = true
	elif ready:
		button.text = "LOBBY_CLAIM"
		button.pressed.connect(on_claim)
	else:
		button.text = "LOBBY_LOCKED"
		button.disabled = true
	row.add_child(button)


func _claim_weekly_mission(id: String, reward: int) -> void:
	Profile.claim_weekly_mission(id, reward, Time.get_date_string_from_system())
	_rebuild()


func _claim_mission(id: String, reward: int) -> void:
	var claimed: Array = Array(Profile.data.data.get("missions_claimed", []))
	if claimed.has(id):
		return
	claimed.append(id)
	Profile.data.data["missions_claimed"] = claimed
	Profile.data.add_coins(reward)
	Profile.save()
	_rebuild()
