extends Sprite2D

@export var stripe_width: int = 64
@export var pattern_width: int = 1024
@export var pattern_height: int = 500
@export var color_a: Color = Color(0.35, 0.35, 0.42)
@export var color_b: Color = Color(0.45, 0.45, 0.54)

func _ready() -> void:
	texture = _make_stripe_texture()

func _make_stripe_texture() -> ImageTexture:
	var image := Image.create(pattern_width, pattern_height, false, Image.FORMAT_RGB8)
	for x in pattern_width:
		var stripe_index := x / stripe_width
		var c := color_a if stripe_index % 2 == 0 else color_b
		for y in pattern_height:
			image.set_pixel(x, y, c)
	return ImageTexture.create_from_image(image)
