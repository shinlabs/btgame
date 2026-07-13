extends Sprite2D

@export var stripe_width: int = 48
@export var color_a: Color = Color(0.32, 0.32, 0.36)
@export var color_b: Color = Color(0.38, 0.38, 0.43)
@export var ground_size: Vector2 = Vector2(20000, 60)

func _ready() -> void:
	texture = _make_stripe_texture()
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	region_enabled = true
	region_rect = Rect2(Vector2.ZERO, ground_size)
	centered = false

func _make_stripe_texture() -> ImageTexture:
	var width := stripe_width * 2
	var image := Image.create(width, 64, false, Image.FORMAT_RGB8)
	for x in width:
		var c := color_a if (x / stripe_width) % 2 == 0 else color_b
		for y in 64:
			image.set_pixel(x, y, c)
	return ImageTexture.create_from_image(image)
