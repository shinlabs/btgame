extends CharacterBody2D

@export var forward_speed: float = 220.0
@export var gravity: float = 1400.0

func _ready() -> void:
	$CharacterVisual.play("walk")

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta
	else:
		velocity.y = 0.0

	velocity.x = forward_speed

	move_and_slide()
