class_name TouchControls
extends Control
## On-screen touch controls with finger ownership classes (PLAN §3.11):
## 1. move finger: floating joystick on the left (push to the top edge = sprint)
## 2. look fingers: started on empty space on the right
## 3. fire finger: combined fire + look; dragging it also turns the camera
## 4. button fingers: all other buttons, exclusive, never become look fingers
## Layout: the right-hand buttons form one thumb cluster around Fire,
## anchored to the bottom-right corner and measured in screen heights, so it
## keeps its shape on 16:9 and 20:9 screens alike: Jump in the corner where
## the thumb rests, Crouch below Fire, Scope (a toggle) on its left, Grenade
## above Jump. Kept to the essentials: tapping a weapon chip in the HUD
## switches to it, tapping the ammo counter reloads (empty magazines reload
## on their own), and firing at an enemy within arm's reach melees. Icons
## only, each a picture of the action.
## Reload has its own explicit button left of Fire (MX1: players asked for
## a clear reload button, not just tapping the ammo counter), and Swap its
## own button left of Scope (MX1: switch weapon without reaching for the
## HUD chips).
## Layout editor (PLAN §3.11): each button's position and size can be
## overridden (settings input/touch_layout) and all share an opacity; in
## `editing` mode fingers (or the mouse) drag buttons instead of playing.
## The move stick is part of the layout too ("stick", measured from the
## bottom-left): a touch near its anchor starts movement from that centre,
## so it can live wherever the player's thumb rests; touches elsewhere on
## the left still start the floating stick as before.

signal selection_changed(id: String)

enum Kind { MOVE, LOOK, FIRE, BUTTON }

const LOOK_RADIANS_PER_PIXEL := 0.0045
const JOYSTICK_RADIUS := 110.0
const SPRINT_THRESHOLD := 0.9

var input: InputAdapter
## Aim assist slowdown on look fingers (AimAssist.slowdown).
var assist_scale: float = 1.0
## The scope button's toggle: holds aim until tapped again. The match turns
## it off on death.
var scope_on: bool = false:
	set(v):
		if v != scope_on:
			scope_on = v
			if input != null:
				if v:
					input.touch_held |= PlayerCommand.Held.AIM
				else:
					input.touch_held &= ~PlayerCommand.Held.AIM
			queue_redraw()
## Taps that miss every button go here first (Hud.touch_target): returns
## "slot:N", "reload" or "".
var hud_target: Callable
## The interact button shows only while something can be picked up.
var show_interact: bool = false:
	set(v):
		if v != show_interact:
			show_interact = v
			queue_redraw()

## Buttons: `pos` is the centre's offset from the bottom-right corner and
## `radius` its size, both in screen heights. `press` actions fire on touch,
## `held` flags stay set while the finger is down.
const DEFAULT_BUTTONS := [
	{"id": "fire", "label": "TOUCH_FIRE", "pos": Vector2(0.27, 0.31), "radius": 0.1, "kind": Kind.FIRE},
	{"id": "jump", "label": "TOUCH_JUMP", "pos": Vector2(0.09, 0.12), "radius": 0.075, "press": PlayerCommand.Action.JUMP, "held": PlayerCommand.Held.JUMP},
	{"id": "crouch", "label": "TOUCH_CROUCH", "pos": Vector2(0.29, 0.115), "radius": 0.055, "held": PlayerCommand.Held.CROUCH},
	{"id": "scope", "label": "TOUCH_SCOPE", "pos": Vector2(0.48, 0.26), "radius": 0.065, "toggle": PlayerCommand.Held.AIM},
	{"id": "grenade", "label": "TOUCH_GRENADE", "pos": Vector2(0.09, 0.36), "radius": 0.055, "press": PlayerCommand.Action.GRENADE},
	{"id": "reload", "label": "TOUCH_RELOAD", "pos": Vector2(0.5, 0.115), "radius": 0.06, "press": PlayerCommand.Action.RELOAD},
	{"id": "interact", "label": "TOUCH_INTERACT", "pos": Vector2(0.44, 0.49), "radius": 0.06, "press": PlayerCommand.Action.INTERACT,
			"contextual": true},
	{"id": "swap", "label": "TOUCH_SWAP", "pos": Vector2(0.68, 0.26), "radius": 0.055,
			"press": PlayerCommand.Action.SWITCH},
]
## Saved layouts older than this are dropped for the new defaults (v1 used
## fractions of the screen, v2 had Reload, Swap and Melee buttons, v4
## brings the explicit Reload button back, v5 adds the Swap button and the
## movable move stick, so v4 layouts reset once to place them).
const LAYOUT_VERSION := 5
## Where the move stick rests by default: offset from the bottom-left
## corner, in screen heights. The layout can move it ("stick").
const STICK_DEFAULT := Vector2(0.3, 0.3)
## A touch this many stick radii from the anchor starts anchored movement.
const STICK_GRAB := 1.7
const MIN_SCALE := 0.6
const ICONS := {
	"fire": preload("res://art/ui/touch/fire.png"),
	"scope": preload("res://art/ui/touch/scope.png"),
	"jump": preload("res://art/ui/touch/jump.png"),
	"crouch": preload("res://art/ui/touch/crouch.png"),
	"grenade": preload("res://art/ui/touch/grenade.png"),
	"interact": preload("res://art/ui/touch/interact.png"),
}
const MAX_SCALE := 1.8

var editing: bool = false
var selected: String = ""
var _buttons: Array = []  ## DEFAULT_BUTTONS with the layout applied
var _stick_pos := STICK_DEFAULT  ## stick anchor, offset from bottom-left in screen heights
var _stick_scale := 1.0
var _drag_offset := Vector2.ZERO
var _fingers: Dictionary = {}  ## index -> {kind, origin, pos, button}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # icons drawn well below 256 px
	visible = DisplayServer.is_touchscreen_available()
	apply_layout(Settings.get_value("input", "touch_layout"))
	modulate.a = float(Settings.get_value("input", "touch_opacity"))
	Events.settings_changed.connect(func(section: String, key: String, value: Variant) -> void:
		if section == "input" and key == "touch_layout":
			apply_layout(value)
		elif section == "input" and key == "touch_opacity":
			modulate.a = float(value))
	get_viewport().size_changed.connect(queue_redraw)
	queue_redraw.call_deferred()


## Layout uses the viewport size directly: this control's own size can still
## be zero on the first frame.
func _screen() -> Vector2:
	return get_viewport_rect().size


## Buttons from the defaults with `layout` ({v, id: [x, y, scale]}, x and y
## as in DEFAULT_BUTTONS; "stick" is measured from the bottom-left instead)
## applied.
func apply_layout(layout: Variant) -> void:
	_buttons = []
	_stick_pos = STICK_DEFAULT
	_stick_scale = 1.0
	var valid: bool = layout is Dictionary and int(layout.get("v", 1)) == LAYOUT_VERSION
	for d: Dictionary in DEFAULT_BUTTONS:
		var b := d.duplicate()
		b["base_radius"] = d.radius
		b["scale"] = 1.0
		if valid and layout.has(d.id) and layout[d.id] is Array and (layout[d.id] as Array).size() == 3:
			var o: Array = layout[d.id]
			b.pos = _clamp_offset(Vector2(o[0], o[1]))
			b.scale = clampf(o[2], MIN_SCALE, MAX_SCALE)
			b.radius = d.radius * b.scale
		_buttons.append(b)
	if valid and layout.get("stick") is Array and (layout.stick as Array).size() == 3:
		var s: Array = layout.stick
		_stick_pos = _clamp_stick(Vector2(s[0], s[1]))
		_stick_scale = clampf(s[2], MIN_SCALE, MAX_SCALE)
	queue_redraw()


## Keeps a corner offset on a 16:9 screen or wider.
static func _clamp_offset(o: Vector2) -> Vector2:
	return Vector2(clampf(o.x, 0.04, 1.7), clampf(o.y, 0.04, 0.96))


## Keeps the stick anchor on screen (x from the left, up to a 20:9 width).
static func _clamp_stick(o: Vector2) -> Vector2:
	return Vector2(clampf(o.x, 0.08, 2.1), clampf(o.y, 0.08, 0.92))


## The current layout, for saving: {v, id: [x, y, scale]} plus "stick".
func layout() -> Dictionary:
	var out := {"v": LAYOUT_VERSION}
	for b: Dictionary in _buttons:
		out[b.id] = [b.pos.x, b.pos.y, b.scale]
	out["stick"] = [_stick_pos.x, _stick_pos.y, _stick_scale]
	return out


## A button's centre on screen (the stick's anchor for the "stick" entry).
func _center(b: Dictionary) -> Vector2:
	if b.id == "stick":
		return _stick_center()
	var screen := _screen()
	return screen - (b.pos as Vector2) * screen.y


## The move stick's anchor centre on screen.
func _stick_center() -> Vector2:
	var screen := _screen()
	return Vector2(_stick_pos.x * screen.y, screen.y * (1.0 - _stick_pos.y))


func _stick_radius() -> float:
	return JOYSTICK_RADIUS * _stick_scale


## Translation key naming a layout entry, for the editor.
static func label_of(id: String) -> String:
	if id == "stick":
		return "TOUCH_MOVE"
	for d: Dictionary in DEFAULT_BUTTONS:
		if d.id == id:
			return d.label
	return ""


func set_scale_of(id: String, value: float) -> void:
	if id == "stick":
		_stick_scale = clampf(value, MIN_SCALE, MAX_SCALE)
	for b: Dictionary in _buttons:
		if b.id == id:
			b.scale = clampf(value, MIN_SCALE, MAX_SCALE)
			b.radius = b.base_radius * b.scale
	queue_redraw()


func scale_of(id: String) -> float:
	if id == "stick":
		return _stick_scale
	for b: Dictionary in _buttons:
		if b.id == id:
			return b.scale
	return 1.0


func _edit_input(event: InputEvent) -> void:
	var down: bool = (event is InputEventScreenTouch and event.pressed) or \
			(event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed)
	var up: bool = (event is InputEventScreenTouch and not event.pressed) or \
			(event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed)
	var drag: bool = event is InputEventScreenDrag or (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT)
	if down:
		var b := _button_at(event.position)
		if not b.is_empty():
			selected = b.id
			_drag_offset = _center(b) - event.position
			selection_changed.emit(selected)
			get_viewport().set_input_as_handled()
		else:
			selected = ""
	elif drag and not selected.is_empty():
		var screen := _screen()
		var target: Vector2 = event.position + _drag_offset
		if selected == "stick":
			_stick_pos = _clamp_stick(Vector2(target.x / screen.y, 1.0 - target.y / screen.y))
		for b: Dictionary in _buttons:
			if b.id == selected:
				b.pos = _clamp_offset((screen - target) / screen.y)
		get_viewport().set_input_as_handled()
	elif up:
		_drag_offset = Vector2.ZERO
	queue_redraw()


func _input(event: InputEvent) -> void:
	if editing:
		_edit_input(event)
		return
	if not visible or input == null or not input.enabled:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_on_down(event.index, event.position)
		else:
			_on_up(event.index)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		_on_drag(event.index, event.position, event.relative)
		get_viewport().set_input_as_handled()


func release_all() -> void:
	for index in _fingers.keys():
		_on_up(index)
	scope_on = false


func _on_down(index: int, pos: Vector2) -> void:
	# The weapon chips are small and sit near the action buttons: a tap on
	# one switches weapon rather than pressing the button under it.
	var target: String = hud_target.call(pos) if hud_target.is_valid() else ""
	if target.begins_with("slot:") and _hud_tap(pos):
		_fingers[index] = {"kind": Kind.BUTTON, "origin": pos, "pos": pos, "button": {"id": "hud"}}
		queue_redraw()
		return
	var button := _button_at(pos)
	if not button.is_empty():
		var kind: int = button.get("kind", Kind.BUTTON)
		_fingers[index] = {"kind": kind, "origin": pos, "pos": pos, "button": button}
		if kind == Kind.FIRE:
			input.press(PlayerCommand.Action.FIRE)
			input.touch_held |= PlayerCommand.Held.FIRE
		elif button.has("toggle"):
			scope_on = not scope_on
		else:
			if button.has("press"):
				input.press(button.press)
			if button.has("held"):
				input.touch_held |= button.held
	elif _hud_tap(pos):
		_fingers[index] = {"kind": Kind.BUTTON, "origin": pos, "pos": pos, "button": {"id": "hud"}}
	elif not _has_kind(Kind.MOVE) and pos.distance_to(_stick_center()) <= _stick_radius() * STICK_GRAB:
		# Anchored stick (layout editor): movement is measured from the
		# anchor the player placed, wherever on the screen that is.
		_fingers[index] = {"kind": Kind.MOVE, "origin": _stick_center(), "pos": pos}
		_apply_move(_fingers[index])
	elif pos.x < _screen().x * 0.4 and not _has_kind(Kind.MOVE):
		_fingers[index] = {"kind": Kind.MOVE, "origin": pos, "pos": pos}
	else:
		_fingers[index] = {"kind": Kind.LOOK, "origin": pos, "pos": pos}
	queue_redraw()


## Weapon panel taps: switch weapon or reload. True if the tap was used.
func _hud_tap(pos: Vector2) -> bool:
	var target: String = hud_target.call(pos) if hud_target.is_valid() else ""
	if target == "reload":
		input.press(PlayerCommand.Action.RELOAD)
	elif target.begins_with("slot:"):
		input.select_slot(target.get_slice(":", 1).to_int())
	return not target.is_empty()


func _on_drag(index: int, pos: Vector2, relative: Vector2) -> void:
	if not _fingers.has(index):
		return
	var f: Dictionary = _fingers[index]
	f.pos = pos
	match f.kind:
		Kind.MOVE:
			_apply_move(f)
		Kind.LOOK, Kind.FIRE:
			var sens: float = Settings.get_value("input", "touch_sensitivity") * assist_scale * input.look_scale
			input.add_look(-relative.x * LOOK_RADIANS_PER_PIXEL * sens,
					-relative.y * LOOK_RADIANS_PER_PIXEL * sens)
	queue_redraw()


## Stick deflection -> movement (push to the top edge = sprint). The
## radius follows the layout's stick size.
func _apply_move(f: Dictionary) -> void:
	var v: Vector2 = (f.pos - f.origin) / _stick_radius()
	v = v.limit_length(1.0)
	input.touch_move = Vector2(v.x, -v.y)
	if v.length() >= SPRINT_THRESHOLD and -v.y > 0.7:
		input.touch_held |= PlayerCommand.Held.SPRINT
	else:
		input.touch_held &= ~PlayerCommand.Held.SPRINT


func _on_up(index: int) -> void:
	if not _fingers.has(index):
		return
	var f: Dictionary = _fingers[index]
	_fingers.erase(index)
	match f.kind:
		Kind.MOVE:
			input.touch_move = Vector2.ZERO
			input.touch_held &= ~PlayerCommand.Held.SPRINT
		Kind.FIRE:
			input.touch_held &= ~PlayerCommand.Held.FIRE
		Kind.BUTTON:
			if f.button.has("held"):
				input.touch_held &= ~int(f.button.held)
	queue_redraw()


func _button_at(pos: Vector2) -> Dictionary:
	var screen := _screen()
	for b in _buttons:
		if b.get("contextual", false) and not show_interact and not editing:
			continue
		if pos.distance_to(_center(b)) <= b.radius * screen.y * 1.15:
			return b
	# In the editor the stick is draggable like a button.
	if editing and pos.distance_to(_stick_center()) <= _stick_radius():
		return {"id": "stick"}
	return {}


func _has_kind(kind: int) -> bool:
	for f in _fingers.values():
		if f.kind == kind:
			return true
	return false


func _is_pressed(button: Dictionary) -> bool:
	for f in _fingers.values():
		if f.has("button") and f.button.id == button.id:
			return true
	return false


func _draw() -> void:
	var screen := _screen()
	for b in _buttons:
		if b.get("contextual", false) and not show_interact and not editing:
			continue
		var center := _center(b)
		var r: float = b.radius * screen.y
		var pressed: bool = _is_pressed(b) or (b.has("toggle") and scope_on)
		var accent: Color = UiStyle.WARN if b.id == "fire" else UiStyle.ACCENT
		if b.get("contextual", false):
			accent = UiStyle.GOOD
		if pressed:
			r *= 0.94  # a slight push-in
		draw_circle(center, r, Color(accent, 0.4) if pressed else Color(0.02, 0.04, 0.07, 0.45))
		draw_arc(center, r, 0.0, TAU, 48, Color(accent, 0.95 if pressed else 0.6), 3.0 if b.id == "fire" else 2.0)
		if b.id == "fire":
			draw_arc(center, r * 0.82, 0.0, TAU, 48, Color(accent, 0.25), 1.5)
		_icon(b.id, center, r * (0.5 if b.id == "fire" else 0.66), Color(1, 1, 1, 0.95 if pressed else 0.88))
		if editing:
			_edit_label(b.label, center + Vector2(0, r + 26.0))
			if b.id == selected:
				draw_arc(center, r + 8.0, 0.0, TAU, 48, UiStyle.WARN, 3.0)
	var moving := false
	var stick_r := _stick_radius()
	for f in _fingers.values():
		if f.kind == Kind.MOVE:
			moving = true
			var offset: Vector2 = (f.pos - f.origin).limit_length(stick_r)
			var sprint := -offset.y / stick_r >= SPRINT_THRESHOLD
			draw_circle(f.origin, stick_r, Color(0.02, 0.04, 0.07, 0.3))
			draw_arc(f.origin, stick_r, 0.0, TAU, 64, Color(UiStyle.ACCENT, 0.5), 2.0)
			draw_arc(f.origin, stick_r + 8.0, -PI * 0.5 - 0.35, -PI * 0.5 + 0.35, 16,
					Color(UiStyle.WARN, 0.95 if sprint else 0.35), 4.0)
			draw_circle(f.origin + offset, 36.0 * _stick_scale, Color(UiStyle.ACCENT, 0.35))
			draw_arc(f.origin + offset, 36.0 * _stick_scale, 0.0, TAU, 40, Color(1, 1, 1, 0.5), 2.0)
	if not moving:
		# Ghost stick at its anchor (the layout editor can move it; a touch
		# near it starts anchored movement, elsewhere on the left the stick
		# still floats), with the sprint notch on top.
		var hint := _stick_center()
		var ghost_r := stick_r if editing else stick_r * 0.8
		draw_circle(hint, ghost_r, Color(0.02, 0.04, 0.07, 0.22))
		draw_arc(hint, ghost_r, 0.0, TAU, 48, Color(UiStyle.ACCENT, 0.35), 2.0)
		draw_arc(hint, ghost_r + 7.0, -PI * 0.5 - 0.3, -PI * 0.5 + 0.3, 12, Color(UiStyle.WARN, 0.45), 3.0)
		draw_circle(hint, 30.0 * _stick_scale, Color(UiStyle.ACCENT, 0.18))
		draw_arc(hint, 30.0 * _stick_scale, 0.0, TAU, 32, Color(1, 1, 1, 0.35), 1.5)
		if editing:
			_edit_label("TOUCH_MOVE", hint + Vector2(0, ghost_r + 26.0))
			if selected == "stick":
				draw_arc(hint, ghost_r + 8.0, 0.0, TAU, 48, UiStyle.WARN, 3.0)


## The entry's name under it, editor only (in play the icons speak).
func _edit_label(key: String, at: Vector2) -> void:
	var font := UiStyle.font_body
	var text := tr(key)
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(font, at - Vector2(tw * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22,
			Color(1, 1, 1, 0.85))


## Icons that picture the action, so buttons read without text: white
## masks tinted when drawn (art/ui/touch; sources in art/ASSETS.csv). `s` is
## about the icon's half-size.
func _icon(id: String, c: Vector2, s: float, col: Color) -> void:
	if id == "swap":
		# Code-drawn pair of opposing arrows: switch weapon.
		for dir in [-1.0, 1.0]:
			var y: float = c.y + dir * s * 0.38
			draw_line(Vector2(c.x - s * 0.75, y), Vector2(c.x + s * 0.75, y), col, s * 0.16)
			var tip := Vector2(c.x - dir * s * 0.75, y)
			draw_colored_polygon(PackedVector2Array([tip,
					tip + Vector2(dir * s * 0.45, -s * 0.3), tip + Vector2(dir * s * 0.45, s * 0.3)]), col)
		return
	if id == "reload":
		# Code-drawn magazine with a circular arrow: no image asset needed.
		var mag := PackedVector2Array([c + Vector2(-0.32, -0.55) * s, c + Vector2(0.28, -0.55) * s,
				c + Vector2(0.42, 0.55) * s, c + Vector2(-0.18, 0.55) * s])
		draw_colored_polygon(mag, col)
		draw_arc(c, s * 0.95, -2.4, 0.6, 24, col, s * 0.14)
		var tip := c + Vector2(cos(0.6), sin(0.6)) * s * 0.95
		draw_colored_polygon(PackedVector2Array([tip + Vector2(0.3, 0.05) * s,
				tip + Vector2(-0.25, 0.3) * s, tip + Vector2(-0.05, -0.3) * s]), col)
		return
	var tex: Texture2D = ICONS.get(id)
	if tex == null:
		draw_circle(c, s * 0.3, col)
		return
	draw_texture_rect(tex, Rect2(c - Vector2(s, s), Vector2(s, s) * 2.0), false, col)
