class_name EnergyBall
extends Area2D

## Energy-ball projectile fired from the hero's front wrist. It flies straight
## ahead and disappears after `travel_range` or on contact with any body other
## than its shooter. Bodies exposing `take_energy_hit(ball)` are notified first,
## so damage can be added later without changing the projectile.

var shooter: Node
var direction := Vector2.RIGHT
var speed := 700.0
var travel_range := 900.0
var _travelled := 0.0


func configure(
	texture: Texture2D,
	pivot: Vector2,
	travel_rotation: float,
	sprite_scale: float,
	art_radius: float,
	travel_direction: Vector2,
	travel_speed: float,
	max_range: float,
) -> void:
	direction = travel_direction.normalized()
	speed = travel_speed
	travel_range = max_range
	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = texture
	sprite.centered = false
	sprite.offset = -pivot
	sprite.scale = Vector2.ONE * sprite_scale
	sprite.rotation = direction.angle() + travel_rotation
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(sprite)
	var shape := CircleShape2D.new()
	shape.radius = maxf(art_radius * sprite_scale, 1.0)
	var collision := CollisionShape2D.new()
	collision.name = "CollisionShape2D"
	collision.shape = shape
	add_child(collision)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	var step := speed * delta
	global_position += direction * step
	_travelled += step
	if _travelled >= travel_range:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if body == shooter:
		return
	if body.has_method("take_energy_hit"):
		body.call("take_energy_hit", self)
	queue_free()
