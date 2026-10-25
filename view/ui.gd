# Original UI font and sprites (extracted: VoodooBlockJam-Bold.otf, Icon_Skull_0.png, fill_bar_*.png, ...). Textures are rebuilt as
# ImageTextures with mipmaps because the imported CompressedTexture2D drew solid white in the GUI renderer (see DECISIONS 34).
class_name UI
extends RefCounted
static var _tex := {}
static var _font: Font

static func font() -> Font:
	if _font == null:
		_font = load("res://assets/VoodooBlockJam-Bold.otf") if ResourceLoader.exists("res://assets/VoodooBlockJam-Bold.otf") else ThemeDB.fallback_font
	return _font

static func tex(name: String) -> Texture2D:
	if not _tex.has(name):
		var img: Image = (load("res://assets/%s.png" % name) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img.generate_mipmaps()
		_tex[name] = ImageTexture.create_from_image(img)
	return _tex[name]

# rounded 9-slice box from the original bar sprites (fill_bar_fill.png / fill_bar_outline.png, 42x21)
static func bar_style(name: String, tint := Color.WHITE) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = tex(name)
	s.modulate_color = tint
	s.texture_margin_left = 10
	s.texture_margin_right = 10
	s.texture_margin_top = 10
	s.texture_margin_bottom = 10
	return s

static func fraction_rect(r: Rect2, f: float) -> Rect2:
	return Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * clampf(f, 0.0, 1.0)), r.size.y))
