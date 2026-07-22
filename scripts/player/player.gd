extends CharacterBody2D

@export var forward_speed: float = 220.0
@export var gravity: float = 1400.0
@export var fall_gravity_multiplier: float = 1.5
@export var jump_velocity: float = -620.0
@export var short_hop_cut: float = 0.45
@export var coyote_time: float = 0.1
@export var jump_buffer_time: float = 0.12

var _visual_state: String = "idle"
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0

@onready var _character_visual: CharacterVisual = $CharacterVisual

func _ready() -> void:
	_character_visual.play("idle")

func _physics_process(delta: float) -> void:
	var grounded := is_on_floor()

	if grounded:
		_coyote_timer = coyote_time
		velocity.y = 0.0
	else:
		_coyote_timer -= delta
		var current_gravity := gravity * fall_gravity_multiplier if velocity.y > 0.0 else gravity
		velocity.y += current_gravity * delta

	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = jump_buffer_time
	else:
		_jump_buffer_timer -= delta

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		velocity.y = jump_velocity
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0

	if Input.is_action_just_released("jump") and velocity.y < 0.0:
		velocity.y *= short_hop_cut

	var move_strength := Input.get_axis("move_left", "move_right")
	velocity.x = move_strength * forward_speed
	_character_visual.face(move_strength)

	move_and_slide()
	_update_visual_state(move_strength)


func _update_visual_state(move_strength: float) -> void:
	var next_state: String
	if not is_on_floor():
		next_state = "jump" if velocity.y < 0.0 else "fall"
	else:
		next_state = "walk" if not is_zero_approx(move_strength) else "idle"

	if next_state != _visual_state:
		_visual_state = next_state
		_character_visual.play(next_state)
