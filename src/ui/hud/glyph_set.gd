@tool
class_name GlyphSet
extends Resource
## The pixel-glyph art a GlyphRow draws: characters[i] is drawn with textures[i]. Edit it in the Inspector to add
## or swap glyphs; every GlyphRow that points at this resource follows.

## One character per texture, in the same order as textures.
@export var characters: String = "":
	set(value):
		characters = value
		_lookup.clear()
		emit_changed()
@export var textures: Array[Texture2D] = []:
	set(value):
		textures = value
		_lookup.clear()
		emit_changed()

var _lookup: Dictionary = {}


## The texture for a character, or null when the set has no glyph for it.
func get_texture(character: String) -> Texture2D:
	if _lookup.is_empty():
		for i: int in mini(characters.length(), textures.size()):
			_lookup[characters[i]] = textures[i]
	return _lookup.get(character) as Texture2D
