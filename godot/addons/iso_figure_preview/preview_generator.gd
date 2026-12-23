@tool
extends EditorResourcePreviewGenerator
## Vorschaubild einer IsoFigure: ihr Stehbild nach Südwesten, pixelgenau vergrößert.


func _handles(type: String) -> bool:
	return type == "SpriteFrames"


func _generate(resource: Resource, size: Vector2i, _metadata: Dictionary) -> Texture2D:
	if not resource is IsoFigure:
		return null
	var texture: Texture2D = resource.preview_texture()
	if texture == null:
		return null
	var image := texture.get_image()
	var factor := maxi(1, mini(size.x / image.get_width(), size.y / image.get_height()))
	image.resize(image.get_width() * factor, image.get_height() * factor, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(image)
