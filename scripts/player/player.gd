extends CharacterBody2D

@export var forward_speed: float = 220.0
@export var gravity: float = 1400.0
@export var fall_gravity_multiplier: float = 1.5
@export var jump_velocity: float = -620.0
@export var short_hop_cut: float = 0.45
@export var coyote_time: float = 0.1
@export var jump_buffer_time: float = 0.12
@export var collision_profile: CharacterCollisionProfile

var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0

@onready var _character_visual: CharacterVisual = $CharacterVisual
@onready var _collision_shape: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	if collision_profile == null or not collision_profile.apply_to(_collision_shape):
		push_error("Le profil de collision du joueur est invalide.")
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
