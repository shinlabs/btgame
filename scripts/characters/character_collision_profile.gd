class_name CharacterCollisionProfile
extends Resource

## Gameplay-owned collision dimensions. They deliberately do not depend on
## visual manifests, sprites, bones, or animation topology.

@export var size: Vector2 = Vector2(40.0, 90.0)
@export var offset: Vector2 = Vector2(0.0, -45.0)


func apply_to(collision_shape: CollisionShape2D) -> bool:
	if collision_shape == null:
		push_error("CollisionShape2D introuvable pour le profil de collision.")
		return false
	if size.x <= 0.0 or size.y <= 0.0:
		push_error("Taille de collision invalide : %s" % size)
		return false

	var rectangle := RectangleShape2D.new()
	rectangle.size = size
	collision_shape.shape = rectangle
	collision_shape.position = offset
	return true
