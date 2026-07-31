extends CharacterBody2D

@export var forward_speed: float = 195.0
@export_range(1.0, 2000.0, 1.0, "or_greater") var run_reference_speed := 160.0
@export var gravity: float = 1400.0
@export var fall_gravity_multiplier: float = 1.5
@export var jump_velocity: float = -620.0
@export var short_hop_cut: float = 0.45
@export var coyote_time: float = 0.1
@export var jump_buffer_time: float = 0.12
@export var collision_profile: CharacterCollisionProfile

var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _playing_jump: bool = false

@onready var _character_visual: CharacterVisual = $CharacterVisual
@onready var _collision_shape: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	if collision_profile == null or not collision_profile.apply_to(_collision_shape):
		push_error("Le profil de collision du joueur est invalide.")
	_character_visual.set_animation_speed(1.0)
	_character_visual.play("idle")

func _physics_process(delta: float) -> void:
	var grounded := is_on_floor()
	var move_strength := Input.get_axis("move_left", "move_right")
	if grounded and Input.is_action_just_pressed("draw_sword"):
		_character_visual.toggle_sword()
	if (
		Input.is_action_just_pressed("toggle_weapon")
		and grounded
		and is_zero_approx(move_strength)
		and not _playing_jump
	):
		_character_visual.toggle_weapon()
	if _character_visual.is_weapon_transitioning():
		move_strength = 0.0

	if grounded:
		_finish_jump()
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
		_playing_jump = true
		_character_visual.set_animation_speed(1.0)
		_character_visual.play(
			"jump_idle" if is_zero_approx(move_strength) else "jump_run",
			true,
		)

	if Input.is_action_just_released("jump") and velocity.y < 0.0:
		velocity.y *= short_hop_cut

	var intended_horizontal_speed := absf(move_strength) * forward_speed
	velocity.x = move_strength * forward_speed
	_character_visual.face(move_strength)

	move_and_slide()
	if is_on_floor():
		_finish_jump()
		if not _playing_jump:
			if is_zero_approx(move_strength):
				_character_visual.set_animation_speed(1.0)
				_character_visual.play("idle")
			else:
				_character_visual.set_animation_speed(
					intended_horizontal_speed / maxf(run_reference_speed, 1.0)
				)
				_character_visual.play("run_level1")
	elif not _playing_jump:
		_character_visual.set_animation_speed(1.0)
		_character_visual.play("idle")


func _finish_jump() -> void:
	if not _playing_jump:
		return
	_playing_jump = false
