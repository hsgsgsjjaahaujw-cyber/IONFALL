class_name Art
extends RefCounted
## Generated menu art, shipped as base64 text (ui/art/*.b64) instead of
## binary .webp files: the repo sync path only carries UTF-8 text, so the
## images are decoded at runtime (base64 -> WebP buffer -> ImageTexture)
## and cached. Plain texture paths (the older map thumbs) load normally.

static var _cache: Dictionary = {}


## Texture for an art path: "*.b64" decodes the embedded WebP, anything
## else is a normal imported texture. Null when missing/undecodable.
static func texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _cache.has(path):
		return _cache[path]
	var tex: Texture2D = null
	if path.ends_with(".b64"):
		tex = _decode(path)
	elif ResourceLoader.exists(path):
		tex = load(path)
	_cache[path] = tex
	return tex


## A wide banner strip showing `path` art, cropped to fill `height`.
static func banner(path: String, height: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture(path)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rect.custom_minimum_size = Vector2(0, height)
	rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.clip_contents = true
	return rect


static func _decode(path: String) -> Texture2D:
	if not FileAccess.file_exists(path):
		push_warning("Art: missing " + path)
		return null
	var text := FileAccess.get_file_as_string(path).strip_edges()
	var raw := Marshalls.base64_to_raw(text)
	if raw.is_empty():
		push_warning("Art: empty base64 in " + path)
		return null
	var image := Image.new()
	if image.load_webp_from_buffer(raw) != OK:
		push_warning("Art: cannot decode WebP in " + path)
		return null
	return ImageTexture.create_from_image(image)
