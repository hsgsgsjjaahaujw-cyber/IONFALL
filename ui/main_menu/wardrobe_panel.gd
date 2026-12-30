class_name WardrobePanel
extends Control
## MX1 wardrobe screen (phase 5): ready-made sets, clothing pieces per
## slot, main/accent colours and neon effects, with a turning 3D preview
## of the player's character wearing the look. Every pick saves at once
## (Profile.set_wardrobe) and shows on the lobby hero and in matches.
## During the trial (Wardrobe.TRIAL_UNLOCK_ALL) everything is free; the
## prices stay on the buttons for when the trial ends.
##
## Phase 7: hairstyles in the head slot, rarity on every piece button,
## per-piece main/accent colours with a lock (excluded from the uniform
## colour action) per slot, and custom sets saved by name through the
## profile (Profile.save_custom_outfit / delete_custom_outfit, listed
## from Profile.data.custom_outfits(), max Wardrobe.MAX_CUSTOM_OUTFITS).

signal closed

## Rarity text colours on unselected piece buttons.
const RARITY_COLORS := {
	"common": Color(0.79, 0.74, 0.89), "rare": Color(0.35, 0.75, 1.0),
	"epic": Color(0.72, 0.45, 1.0), "legendary": Color(0.95, 0.72, 0.15),
}

var _look: Dictionary = {}
var _column: VBoxContainer
var _viewport := SubViewport.new()
var _stage := Node3D.new()
var _preview: Node3D
var _idle := PlayerSimState.new()
var _rig: CharacterRig
var _color_slot := "head"  ## slot being recoloured in the piece section
var _color_key := "main"  ## "main" or "accent" being recoloured
var _custom_name := ""  ## set-name field, kept across rebuilds
var _status_key := ""  ## last custom-set status line (translation key)
var _status_arg := ""
var _status_label: Label


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(UiStyle.BG, 0.96)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 48)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 26)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	root.add_child(head)
	var title := UiStyle.label("WARDROBE_TITLE", &"HeaderLabel")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	if Wardrobe.TRIAL_UNLOCK_ALL:
		var trial := UiStyle.label("WARDROBE_TRIAL", &"DimLabel")
		trial.add_theme_color_override("font_color", UiStyle.GOOD)
		head.add_child(trial)
	var back := UiStyle.menu_button("MENU_BACK", &"GhostButton")
	back.custom_minimum_size = Vector2(170, 54)
	back.pressed.connect(close)
	head.add_child(back)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 24)
	root.add_child(body)
	# Left: turning preview of the character in the current look.
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.custom_minimum_size = Vector2(380, 0)
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(frame)
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	frame.add_child(_viewport)
	_viewport.add_child(_stage)
	_build_stage()
	# Right: sets, pieces, colours, neon — scrollable.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	_column = VBoxContainer.new()
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.add_theme_constant_override("separation", 10)
	scroll.add_child(_column)
	_idle.alive = true
	_idle.move_state = PlayerSimState.Move.GROUND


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


func open() -> void:
	_look = Profile.data.wardrobe()
	_rebuild()
	visible = true
	set_process(true)


func close() -> void:
	visible = false
	set_process(false)
	closed.emit()


func _process(delta: float) -> void:
	if _preview != null:
		# Gentle sway facing the camera: the whole warrior stays in
		# frame and readable (a full spin hid the outfit half the time).
		_preview.rotation.y = sin(Time.get_ticks_msec() * 0.00045) * 0.4
	if _rig != null:
		_rig.animate(_idle, delta, 1.8)


## Saves the look and refreshes preview + buttons.
func _apply() -> void:
	Profile.set_wardrobe(_look)
	_rebuild()


func _rebuild() -> void:
	_rebuild_preview()
	for child in _column.get_children():
		child.queue_free()
	_body_section()
	_column.add_child(MenuKit.section("WARDROBE_SETS"))
	var sets := GridContainer.new()
	sets.columns = 3
	sets.add_theme_constant_override("h_separation", 10)
	sets.add_theme_constant_override("v_separation", 10)
	_column.add_child(sets)
	for preset: Dictionary in Wardrobe.PRESETS:
		var b := UiStyle.menu_button(preset.name, &"GhostButton")
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(220, 62)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var main := Wardrobe.color_of(preset.look.main)
		var accent := Wardrobe.color_of(preset.look.accent)
		b.add_theme_stylebox_override("normal", UiStyle.panel(
				Color(main, 0.55), accent, 12))
		var preset_id: String = preset.id
		b.pressed.connect(func() -> void:
			var p := Wardrobe.preset(preset_id)
			# A ready-made suit dresses the body the player picked;
			# it does not swap the body under them.
			_look = Wardrobe.with_body(Wardrobe.normalize(p.look),
					Wardrobe.body_of(_look))
			if not str(p.outfit).is_empty():
				Outfits.wear(str(p.outfit))
			_apply())
		sets.add_child(b)
	_custom_sets_section()
	for slot in Wardrobe.SLOTS:
		_column.add_child(MenuKit.section(Wardrobe.SLOT_KEYS[slot]))
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 8)
		row.add_theme_constant_override("v_separation", 8)
		_column.add_child(row)
		for piece: Dictionary in Wardrobe.PIECES[slot]:
			row.add_child(_piece_button(slot, piece))
	_column.add_child(MenuKit.section("WARDROBE_MAIN_COLOR"))
	_column.add_child(_color_row(str(_look.main), func(color_id: String) -> void:
		_look.main = color_id
		_apply()))
	_column.add_child(MenuKit.section("WARDROBE_ACCENT_COLOR"))
	_column.add_child(_color_row(str(_look.accent), func(color_id: String) -> void:
		_look.accent = color_id
		_apply()))
	_piece_colors_section()
	_column.add_child(MenuKit.section("WARDROBE_NEON"))
	var neon_row := HFlowContainer.new()
	neon_row.add_theme_constant_override("h_separation", 8)
	neon_row.add_theme_constant_override("v_separation", 8)
	_column.add_child(neon_row)
	for n: Dictionary in Wardrobe.NEON:
		var selected: bool = _look.neon == n.id
		var b := UiStyle.menu_button("", &"PrimaryButton" if selected else &"GhostButton")
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(200, 64)
		b.text = tr(n.name) + "\n" + _rarity_line(n)
		if not selected:
			b.add_theme_color_override("font_color",
					RARITY_COLORS[Wardrobe.entry_rarity(n)])
		var neon_id: String = n.id
		b.pressed.connect(func() -> void:
			_look.neon = neon_id
			_apply())
		neon_row.add_child(b)


func _price_suffix(price: int) -> String:
	if price <= 0:
		return ""
	return " · " + tr("WARDROBE_PRICE") % price


## Second button line: rarity name (and price when it costs anything).
func _rarity_line(entry: Dictionary) -> String:
	var rarity: String = Wardrobe.entry_rarity(entry)
	return tr(Wardrobe.RARITY_KEYS[rarity]) + _price_suffix(int(entry.price))


func _piece_button(slot: String, piece: Dictionary) -> Button:
	var selected: bool = _look[slot] == piece.id
	var b := UiStyle.menu_button("", &"PrimaryButton" if selected else &"GhostButton")
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(200, 64)
	b.text = tr(piece.name) + "\n" + _rarity_line(piece)
	if not selected:
		b.add_theme_color_override("font_color",
				RARITY_COLORS[Wardrobe.entry_rarity(piece)])
	var piece_id: String = piece.id
	b.pressed.connect(func() -> void:
		_look[slot] = piece_id
		_apply())
	return b


## A row of colour swatches; `selected_id` is ringed, picks go to
## `on_pick(color_id)`.
func _color_row(selected_id: String, on_pick: Callable) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	for c: Dictionary in Wardrobe.COLORS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(64, 48)
		b.tooltip_text = tr(c.name)
		var selected: bool = selected_id == c.id
		for state in ["normal", "hover", "pressed", "focus"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = c.color.lightened(0.15) if state == "hover" else c.color
			sb.set_corner_radius_all(8)
			sb.set_border_width_all(3 if selected else 1)
			sb.border_color = UiStyle.ACCENT if selected else UiStyle.LINE
			b.add_theme_stylebox_override(state, sb)
		var color_id: String = c.id
		b.pressed.connect(func() -> void: on_pick.call(color_id))
		row.add_child(b)
	return row


# --- Per-piece colours (phase 7) ---

## Pick a slot, pick main/detail, tap a swatch to recolour only that
## piece. A slot can be locked (excluded from the uniform colour), its
## own colour cleared back to the globals, or every unlocked slot
## unified to the current global main/detail colour in one tap.
func _piece_colors_section() -> void:
	_column.add_child(MenuKit.section("WARDROBE_PIECE_COLORS"))
	var hint := UiStyle.label("WARDROBE_PIECE_COLORS_HINT", &"DimLabel")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_column.add_child(hint)
	var slot_row := HFlowContainer.new()
	slot_row.add_theme_constant_override("h_separation", 8)
	slot_row.add_theme_constant_override("v_separation", 8)
	_column.add_child(slot_row)
	for slot in Wardrobe.SLOTS:
		var selected: bool = _color_slot == slot
		var b := UiStyle.menu_button("", &"PrimaryButton" if selected else &"GhostButton")
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(170, 52)
		b.text = tr(Wardrobe.SLOT_KEYS[slot])
		if Wardrobe.is_color_locked(_look, slot):
			b.text += " (" + tr("WARDROBE_LOCKED") + ")"
		var picked_slot: String = slot
		b.pressed.connect(func() -> void:
			_color_slot = picked_slot
			_rebuild())
		slot_row.add_child(b)
	var key_row := HBoxContainer.new()
	key_row.add_theme_constant_override("separation", 8)
	_column.add_child(key_row)
	for key in ["main", "accent"]:
		var selected_key: bool = _color_key == key
		var kb := UiStyle.menu_button(
				"WARDROBE_MAIN_COLOR" if key == "main" else "WARDROBE_ACCENT_COLOR",
				&"PrimaryButton" if selected_key else &"GhostButton")
		kb.alignment = HORIZONTAL_ALIGNMENT_CENTER
		kb.custom_minimum_size = Vector2(220, 52)
		var picked_key: String = key
		kb.pressed.connect(func() -> void:
			_color_key = picked_key
			_rebuild())
		key_row.add_child(kb)
	var ids := Wardrobe.piece_color_ids(_look, _color_slot)
	_column.add_child(_color_row(str(ids[_color_key]),
			func(color_id: String) -> void:
				_look = Wardrobe.with_piece_color(_look, _color_slot,
						_color_key, color_id)
				_apply()))
	var action_row := HFlowContainer.new()
	action_row.add_theme_constant_override("h_separation", 8)
	action_row.add_theme_constant_override("v_separation", 8)
	_column.add_child(action_row)
	var locked := Wardrobe.is_color_locked(_look, _color_slot)
	var lock_button := UiStyle.menu_button("", &"GhostButton")
	lock_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	lock_button.custom_minimum_size = Vector2(340, 52)
	lock_button.text = tr("WARDROBE_UNLOCK_PIECE" if locked else "WARDROBE_LOCK_PIECE") \
			% tr(Wardrobe.SLOT_KEYS[_color_slot])
	lock_button.pressed.connect(func() -> void:
		_look = Wardrobe.with_color_lock(_look, _color_slot, not locked)
		_apply())
	action_row.add_child(lock_button)
	var overrides: Dictionary = _look.get("piece_colors", {})
	var clear_button := UiStyle.menu_button("WARDROBE_CLEAR_PIECE_COLOR", &"GhostButton")
	clear_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	clear_button.custom_minimum_size = Vector2(260, 52)
	clear_button.disabled = not overrides.has(_color_slot)
	clear_button.pressed.connect(func() -> void:
		_look = Wardrobe.without_piece_color(_look, _color_slot)
		_apply())
	action_row.add_child(clear_button)
	var uniform_row := HFlowContainer.new()
	uniform_row.add_theme_constant_override("h_separation", 8)
	uniform_row.add_theme_constant_override("v_separation", 8)
	_column.add_child(uniform_row)
	for key in ["main", "accent"]:
		var ub := UiStyle.menu_button(
				"WARDROBE_UNIFORM_MAIN" if key == "main" else "WARDROBE_UNIFORM_ACCENT",
				&"PrimaryButton")
		ub.alignment = HORIZONTAL_ALIGNMENT_CENTER
		ub.custom_minimum_size = Vector2(300, 56)
		var uniform_key: String = key
		ub.pressed.connect(func() -> void:
			_look = Wardrobe.apply_uniform_color(_look, uniform_key,
					str(_look[uniform_key]))
			_apply())
		uniform_row.add_child(ub)


# --- Custom sets (phase 7) ---

## Save the current look under a name, wear a saved set with one tap,
## or delete it. Storage is the profile's (max 12, same name replaces).
func _custom_sets_section() -> void:
	_column.add_child(MenuKit.section("WARDROBE_CUSTOM_SETS"))
	var save_row := HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 8)
	_column.add_child(save_row)
	var name_edit := LineEdit.new()
	name_edit.placeholder_text = tr("WARDROBE_CUSTOM_NAME_HINT")
	name_edit.max_length = 24
	name_edit.text = _custom_name
	name_edit.custom_minimum_size = Vector2(0, 54)
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.text_changed.connect(func(text: String) -> void:
		_custom_name = text)
	name_edit.text_submitted.connect(func(_text: String) -> void:
		_save_custom_set())
	save_row.add_child(name_edit)
	var save_button := UiStyle.menu_button("WARDROBE_CUSTOM_SAVE", &"PrimaryButton")
	save_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	save_button.custom_minimum_size = Vector2(200, 54)
	save_button.pressed.connect(_save_custom_set)
	save_row.add_child(save_button)
	var saved: Array = Profile.data.custom_outfits()
	var count_label := UiStyle.label("", &"DimLabel")
	count_label.text = tr("WARDROBE_CUSTOM_COUNT") % [saved.size(),
			Wardrobe.MAX_CUSTOM_OUTFITS]
	_column.add_child(count_label)
	_status_label = UiStyle.label("", &"DimLabel")
	_status_label.add_theme_color_override("font_color", UiStyle.GOOD)
	_status_label.visible = not _status_key.is_empty()
	if _status_label.visible:
		_status_label.text = _status_text()
	_column.add_child(_status_label)
	if saved.is_empty():
		_column.add_child(UiStyle.label("WARDROBE_CUSTOM_EMPTY", &"DimLabel"))
	for entry: Variant in saved:
		if not entry is Dictionary:
			continue
		var set_name := str(entry.get("name", ""))
		if set_name.is_empty():
			continue
		var raw_look: Variant = entry.get("look", {})
		var set_look: Dictionary = raw_look if raw_look is Dictionary else {}
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_column.add_child(row)
		var wear_button := UiStyle.menu_button("", &"GhostButton")
		wear_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		wear_button.custom_minimum_size = Vector2(0, 54)
		wear_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wear_button.text = set_name
		wear_button.pressed.connect(func() -> void:
			_look = Wardrobe.normalize(set_look)
			_set_status("WARDROBE_CUSTOM_LOADED", set_name)
			_apply())
		row.add_child(wear_button)
		var delete_button := UiStyle.menu_button("WARDROBE_CUSTOM_DELETE",
				&"GhostButton")
		delete_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		delete_button.custom_minimum_size = Vector2(150, 54)
		delete_button.add_theme_color_override("font_color", UiStyle.DANGER)
		delete_button.pressed.connect(func() -> void:
			if Profile.delete_custom_outfit(set_name):
				_set_status("WARDROBE_CUSTOM_DELETED", set_name)
			else:
				_set_status("WARDROBE_CUSTOM_FAILED")
			_rebuild())
		row.add_child(delete_button)


func _save_custom_set() -> void:
	var set_name := _custom_name.strip_edges()
	if set_name.is_empty():
		_set_status("WARDROBE_CUSTOM_NAME_NEEDED")
		return
	if Profile.save_custom_outfit(set_name, _look):
		_set_status("WARDROBE_CUSTOM_SAVED", set_name)
	else:
		_set_status("WARDROBE_CUSTOM_FULL")
	_rebuild()


func _status_text() -> String:
	if _status_arg.is_empty():
		return tr(_status_key)
	return tr(_status_key) % _status_arg


func _set_status(key: String, arg: String = "") -> void:
	_status_key = key
	_status_arg = arg
	if is_instance_valid(_status_label):
		_status_label.text = _status_text()
		_status_label.visible = true


## Pick the human body the suits dress; saved in the look at once
## and shown in the preview, the lobby and the profile.
func _body_section() -> void:
	_column.add_child(MenuKit.section("WARDROBE_BODY"))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	_column.add_child(row)
	for body: Dictionary in Wardrobe.BODIES:
		var selected: bool = Wardrobe.body_of(_look) == body.id
		var b := UiStyle.menu_button(body.name,
				&"PrimaryButton" if selected else &"GhostButton")
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(300, 60)
		var body_id: String = body.id
		b.pressed.connect(func() -> void:
			_look = Wardrobe.with_body(_look, body_id)
			_apply())
		row.add_child(b)


func _rebuild_preview() -> void:
	var yaw := _preview.rotation.y if _preview != null else 0.0
	if _preview != null:
		_preview.queue_free()
	_preview = Node3D.new()
	_stage.add_child(_preview)
	_rig = null
	var human := HumanCharacter.create(_look, "Idle")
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
		clothes.apply_look(_look)
		_preview.add_child(clothes)
	_preview.rotation.y = yaw


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
