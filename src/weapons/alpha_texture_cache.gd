class_name AlphaTextureCache
extends RefCounted
## Shared white copies of the grey-on-black Kenney sprites whose alpha is their brightness
## (ImpactEffects.make_alpha_texture), made once per source texture. Used by blended smoke and the scorch decal.

static var _copies: Dictionary = {}


## The alpha copy of `source` (made on first use). A texture that already is a copy is returned as it is; a texture
## whose image cannot be read (a headless run) is returned unchanged.
static func get_alpha(source: Texture2D) -> Texture2D:
	if source == null:
		return null
	if _copies.has(source):
		return _copies[source] as Texture2D
	for copy: Variant in _copies.values():
		if copy == source:
			return source
	if source.get_image() == null:
		return source
	var made: Texture2D = ImpactEffects.make_alpha_texture(source)
	_copies[source] = made
	return made
