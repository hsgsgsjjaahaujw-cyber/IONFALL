class_name WardrobePanel
extends Control
## MX1 wardrobe screen (phase 5): ready-made sets, clothing pieces per
## slot, main/accent colours and neon effects, with a turning 3D preview
## of the player's character wearing the look. Every pick saves at once
## (Profile.set_wardrobe) and shows on the lobby hero and in matches.
## During the trial (Wardrobe.TRIAL_UNLOCK_ALL) everything is free; the
## prices stay on the buttons for when the trial ends.

signal closed

var _look: Dictionary = {}
var _column: VBoxContainer
var _viewport := SubViewport.new()
var _stage := Node3D.new()
var _preview: Node3D
var _idle := PlayerSimState.new()
var _rig: CharacterRig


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
			_look = Wardrobe.normalize(p.look)
			if not str(p.outfit).is_empty():
				Outfits.wear(str(p.outfit))
			_apply())
		sets.add_child(b)
	for slot in Wardrobe.SLOTS:
		_column.add_child(MenuKit.section(Wardrobe.SLOT_KEYS[slot]))
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 8)
		row.add_theme_constant_override("v_separation", 8)
		_column.add_child(row)
		for piece: Dictionary in Wardrobe.PIECES[slot]:
			row.add_child(_piece_button(slot, piece))
	_column.add_child(MenuKit.section("WARDROBE_MAIN_COLOR"))
	_column.add_child(_color_row("main"))
	_column.add_child(MenuKit.section("WARDROBE_ACCENT_COLOR"))
	_column.add_child(_color_row("accent"))
	_column.add_child(MenuKit.section("WARDROBE_NEON"))
	var neon_row := HFlowContainer.new()
	neon_row.add_theme_constant_override("h_separation", 8)
	neon_row.add_theme_constant_override("v_separation", 8)
	_column.add_child(neon_row)
	for n: Dictionary in Wardrobe.NEON:
		var b := UiStyle.menu_button("", &"PrimaryButton" if _look.neon == n.id else &"GhostButton")
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(190, 52)
		b.text = tr(n.name) + _price_suffix(int(n.price))
		var neon_id: String = n.id
		b.pressed.connect(func() -> void:
			_look.neon = neon_id
			_apply())
		neon_row.add_child(b)


func _price_suffix(price: int) -> String:
	if price <= 0:
		return ""
	return " · " + tr("WARDROBE_PRICE") % price


func _piece_button(slot: String, piece: Dictionary) -> Button:
	var selected: bool = _look[slot] == piece.id
	var b := UiStyle.menu_button("", &"PrimaryButton" if selected else &"GhostButton")
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(190, 52)
	b.text = tr(piece.name) + _price_suffix(int(piece.price))
	var piece_id: String = piece.id
	b.pressed.connect(func() -> void:
		_look[slot] = piece_id
		_apply())
	return b


func _color_row(key: String) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	for c: Dictionary in Wardrobe.COLORS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(64, 48)
		b.tooltip_text = c.name
		var selected: bool = _look[key] == c.id
		for state in ["normal", "hover", "pressed", "focus"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = c.color.lightened(0.15) if state == "hover" else c.color
			sb.set_corner_radius_all(8)
			sb.set_border_width_all(3 if selected else 1)
			sb.border_color = UiStyle.ACCENT if selected else UiStyle.LINE
			b.add_theme_stylebox_override(state, sb)
		var color_id: String = c.id
		b.pressed.connect(func() -> void:
			_look[key] = color_id
			_apply())
		row.add_child(b)
	return row


func _rebuild_preview() -> void:
	var yaw := _preview.rotation.y if _preview != null else 0.0
	if _preview != null:
		_preview.queue_free()
	_preview = Node3D.new()
	_stage.add_child(_preview)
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
