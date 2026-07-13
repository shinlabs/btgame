extends CharacterBody2D

@export var forward_speed: float = 220.0
@export var gravity: float = 1400.0
@export var jump_velocity: float = -650.0

var _is_walking: bool = false

func _ready() -> void:
	$CharacterVisual.play("idle")

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta
	else:
		velocity.y = 0.0
		if Input.is_action_just_pressed("jump"):
			velocity.y = jump_velocity

	var move_strength := Input.get_axis("move_left", "move_right")
	velocity.x = move_strength * forward_speed
	$CharacterVisual.face(move_strength)

	var walking := move_strength != 0.0
	if walking != _is_walking:
		_is_walking = walking
		$CharacterVisual.play("walk" if walking else "idle")

	move_and_slide()
