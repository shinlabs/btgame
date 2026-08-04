extends CharacterBody2D

enum LocomotionState {
	IDLE,
	RUN,
	JUMP,
	SLIDE,
}

enum ActionState {
	NONE,
	EQUIPMENT_TRANSITION,
}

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
var _locomotion_state := LocomotionState.IDLE
var _action_state := ActionState.NONE
var _locomotion_initialized := false
var _jump_animation := &"jump_idle"

@onready var _character_visual: CharacterVisual = $CharacterVisual
@onready var _collision_shape: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	if collision_profile == null or not collision_profile.apply_to(_collision_shape):
		push_error("Le profil de collision du joueur est invalide.")
	_transition_locomotion(LocomotionState.IDLE)

func _physics_process(delta: float) -> void:
	var grounded := is_on_floor()
	var move_strength := Input.get_axis("move_left", "move_right")
	_sync_action_state()
	if Input.is_action_just_pressed("draw_sword"):
		_try_begin_equipment_action(_character_visual.toggle_sword)
	if Input.is_action_just_pressed("toggle_weapon"):
		_try_begin_equipment_action(_character_visual.toggle_weapon)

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
		_jump_animation = (
			&"jump_idle" if is_zero_approx(move_strength) else &"jump_run"
		)
		_transition_locomotion(LocomotionState.JUMP)

	if Input.is_action_just_released("jump") and velocity.y < 0.0:
		velocity.y *= short_hop_cut

	var intended_horizontal_speed := absf(move_strength) * forward_speed
	velocity.x = move_strength * forward_speed
	_character_visual.face(move_strength)

	move_and_slide()
	if is_on_floor():
		_transition_locomotion(
			LocomotionState.IDLE
			if is_zero_approx(move_strength)
			else LocomotionState.RUN
		)
	elif _locomotion_state != LocomotionState.JUMP:
		# Preserve the current ledge-fall behaviour until an authored fall state
		# exists: the base animation returns to idle outside an initiated jump.
		_transition_locomotion(LocomotionState.IDLE)
	_refresh_locomotion_visual(intended_horizontal_speed)


func get_locomotion_state() -> LocomotionState:
	return _locomotion_state


func get_action_state() -> ActionState:
	return _action_state


func can_enter_locomotion_state(next_state: LocomotionState) -> bool:
	# SLIDE is reserved as an integration seam. It stays unreachable until its
	# input, collision and movement rules are implemented together.
	return next_state != LocomotionState.SLIDE


func can_enter_action_state(next_state: ActionState) -> bool:
	if next_state == ActionState.NONE:
		return true
	return (
		_action_state == ActionState.NONE
		and _character_visual.can_change_equipment()
		and not _character_visual.is_equipment_transitioning()
	)


func _transition_locomotion(next_state: LocomotionState) -> bool:
	if (
		(_locomotion_initialized and next_state == _locomotion_state)
		or not can_enter_locomotion_state(next_state)
	):
		return false
	if _locomotion_initialized:
		_exit_locomotion_state(_locomotion_state)
	_locomotion_state = next_state
	_locomotion_initialized = true
	_enter_locomotion_state(next_state)
	return true


func _enter_locomotion_state(state: LocomotionState) -> void:
	_character_visual.set_animation_speed(1.0)
	match state:
		LocomotionState.IDLE:
			_character_visual.play("idle")
		LocomotionState.RUN:
			_character_visual.play("run_level1")
		LocomotionState.JUMP:
			_character_visual.play(_jump_animation, true)


func _exit_locomotion_state(_state: LocomotionState) -> void:
	pass


func _refresh_locomotion_visual(intended_horizontal_speed: float) -> void:
	if _locomotion_state == LocomotionState.RUN:
		_character_visual.set_animation_speed(
			intended_horizontal_speed / maxf(run_reference_speed, 1.0)
		)
	elif _locomotion_state != LocomotionState.JUMP:
		_character_visual.set_animation_speed(1.0)


func _try_begin_equipment_action(toggle_equipment: Callable) -> bool:
	if not can_enter_action_state(ActionState.EQUIPMENT_TRANSITION):
		return false
	if not bool(toggle_equipment.call()):
		return false
	_transition_action(ActionState.EQUIPMENT_TRANSITION)
	return true


func _sync_action_state() -> void:
	if (
		_action_state != ActionState.NONE
		and not _character_visual.is_equipment_transitioning()
	):
		_transition_action(ActionState.NONE)


func _transition_action(next_state: ActionState) -> bool:
	if next_state == _action_state:
		return false
	_exit_action_state(_action_state)
	_action_state = next_state
	_enter_action_state(next_state)
	return true


func _enter_action_state(_state: ActionState) -> void:
	# Gameplay action gates (for example a future time-mode requirement) belong
	# in can_enter_action_state when that action actually exists.
	pass


func _exit_action_state(_state: ActionState) -> void:
	pass
