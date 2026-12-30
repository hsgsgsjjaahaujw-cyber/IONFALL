class_name HumanCharacter
extends Node3D
## The player's human body (MX1): a generated realistic character
## (ara3dgen/MakeHuman export, slimmed by tools/optimize_character.py
## to ~1.1 MB / ~24k triangles) shipped as base64 text like the menu
## art, decoded at runtime and loaded through GLTFDocument. Two
## bodies (Wardrobe.BODIES): "masked" (balaclava warrior, tank top)
## and "hair" (bare head, synthesised fitted tank). Clothing is
## separate mesh surfaces (Top / shorts / shoes / balaclava / hair),
## so a wardrobe look tints each surface with its slot colours —
## that is how the ready-made suits dress the body. Idle/Walk/Run
## animations and the 69-bone Mixamo rig come from the export.
## Lobby/preview/profile only for now: matches and bots still use
## the rig bodies until the human is proven on the owner's phone
## (then it needs shooter animations and a low-detail variant).
## Presentation only.

const PATHS := {
	"masked": "res://presentation/characters/human_masked.b64",
	"hair": "res://presentation/characters/human_hair.b64",
}

## Clothing surface name (glTF material name) -> wardrobe slot whose
## colours dress it. Surfaces not listed (skin, eyes, brows) are
## never tinted. The drawstring/waistband take the accent colour.
const SURFACE_SLOTS := {
	"Top": "top",
	"Loose shorts fabric": "pants",
	"Loose shorts elastic waistband": "pants",
	"Loose shorts white drawstring": "pants",
	"Shoes": "shoes",
	"Knitted balaclava": "head",
}
const ACCENT_SURFACES := [
	"Loose shorts elastic waistband", "Loose shorts white drawstring",
]

static var _templates: Dictionary = {}

var _mesh: MeshInstance3D
var _player: AnimationPlayer
var _look: Dictionary = {}
var _pending_anim := "Idle"
var _pending_speed := 1.0


## A human character wearing `look` (body picked by the look),
## playing `anim` ("Idle" in the lobby, "Run" for background bots).
## Null when the model cannot be decoded/loaded, so callers can
## fall back to the rig body instead of showing nothing.
static func create(look: Dictionary, anim: String = "Idle") -> HumanCharacter:
	var body := Wardrobe.body_of(look)
	var template := _template(body)
	if template == null:
		return null
	var human := HumanCharacter.new()
	human.add_child(template.duplicate())
	human._find_parts()
	human.apply_look(look)
	human.play(anim)
	return human


## Whether the shipped model for `body` decodes and loads (tests).
static func available(body: String) -> bool:
	return _template(body) != null


static func _template(body: String) -> Node:
	if _templates.has(body):
		return _templates[body]
	var node: Node = null
	var path: String = PATHS.get(body, "")
	if not path.is_empty() and FileAccess.file_exists(path):
		var text := FileAccess.get_file_as_string(path).strip_edges()
		var raw := Marshalls.base64_to_raw(text)
		if not raw.is_empty():
			var doc := GLTFDocument.new()
			var state := GLTFState.new()
			if doc.append_from_buffer(raw, "", state) == OK:
				node = doc.generate_scene(state)
	if node == null:
		push_warning("HumanCharacter: cannot load body " + body)
	_templates[body] = node
	return node


func _find_parts() -> void:
	_mesh = _find_mesh(self)
	_player = _find_player(self)


func _find_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node
	for child in node.get_children():
		var found := _find_mesh(child)
		if found != null:
			return found
	return null


func _find_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_player(child)
		if found != null:
			return found
	return null


## Dress the body in `look`: every clothing surface takes its slot's
## main colour (accent for trims), flat over the fabric normal map —
## the exported textures are near-black, so multiplying them would
## keep every suit black. Per-piece colours and the uniform colour
## action work through Wardrobe.piece_color_ids, unchanged.
func apply_look(look: Dictionary) -> void:
	_look = Wardrobe.normalize(look)
	if _mesh == null or _mesh.mesh == null:
		return
	var neon: String = str(_look.neon)
	for i in _mesh.mesh.get_surface_count():
		var base := _mesh.mesh.surface_get_material(i)
		if base == null:
			continue
		var surface := base.resource_name
		if surface == "Hair":
			_mesh.set_surface_override_material(i, _hair_material(base))
			continue
		if not SURFACE_SLOTS.has(surface):
			_mesh.set_surface_override_material(i, null)
			continue
		var slot: String = SURFACE_SLOTS[surface]
		var ids := Wardrobe.piece_color_ids(_look, slot)
		var accent := Wardrobe.color_of(str(ids.accent))
		var mat := base.duplicate() as StandardMaterial3D
		if mat == null:
			continue
		if surface == "Knitted balaclava" and _mask_hidden():
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color = Color(0, 0, 0, 0)
			mat.albedo_texture = null
			_mesh.set_surface_override_material(i, mat)
			continue
		mat.albedo_texture = null
		if ACCENT_SURFACES.has(surface):
			mat.albedo_color = accent.darkened(0.25)
		elif surface == "Top":
			mat.albedo_color = Wardrobe.color_of(str(ids.main)).darkened(0.2)
		else:
			mat.albedo_color = Wardrobe.color_of(str(ids.main)).darkened(0.45)
		if neon != "none" and (surface == "Loose shorts white drawstring"
				or surface == "Shoes"):
			mat.emission_enabled = true
			mat.emission = accent
			mat.emission_energy_multiplier = 0.7 if neon == "trim" else 1.4
		_mesh.set_surface_override_material(i, mat)


## The balaclava comes off for a hairstyle or bare head pick (the
## masked body has no hair mesh under it, so those picks show the
## bare head; head pieces beyond mask/hair are not modelled on the
## human yet and keep the mask).
func _mask_hidden() -> bool:
	var head: String = str(_look.get("head", ""))
	return head == "none" or head.begins_with("hair_") or head == "mohawk"


func _hair_material(base: Material) -> Material:
	var head: String = str(_look.get("head", ""))
	if head != "hair_white":
		return null  # natural black hair, as exported
	var mat := base.duplicate() as StandardMaterial3D
	if mat == null:
		return null
	mat.albedo_color = Color(2.6, 2.6, 2.8)  # lift the dark texture to silver
	return mat


func _ready() -> void:
	play(_pending_anim, _pending_speed)


## Play a looping export animation ("Idle" / "Walk" / "Run").
## Before entering the tree the pick is remembered for _ready.
func play(anim: String, speed: float = 1.0) -> void:
	_pending_anim = anim
	_pending_speed = speed
	if not is_inside_tree():
		return
	if _player == null or not _player.has_animation(anim):
		return
	var animation := _player.get_animation(anim)
	if animation != null:
		animation.loop_mode = Animation.LOOP_LINEAR
	_player.speed_scale = speed
	_player.play(anim)


## Clothing surface names on this body (tests / debugging).
func surface_names() -> Array:
	var names: Array = []
	if _mesh != null and _mesh.mesh != null:
		for i in _mesh.mesh.get_surface_count():
			var mat := _mesh.mesh.surface_get_material(i)
			names.append(mat.resource_name if mat != null else "")
	return names


## The override material dressing `surface`, null when untinted.
func surface_material(surface: String) -> Material:
	if _mesh == null or _mesh.mesh == null:
		return null
	for i in _mesh.mesh.get_surface_count():
		var base := _mesh.mesh.surface_get_material(i)
		if base != null and base.resource_name == surface:
			return _mesh.get_surface_override_material(i)
	return null
