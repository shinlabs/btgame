class_name CharacterVisual
extends Node2D

## Stable boundary between gameplay and whichever visual rig is active.
## A production rig only needs to provide the same small method surface.

@export_node_path("Node") var rig_path: NodePath = NodePath("Rig")
@export_node_path("Node") var renderer_path: NodePath = NodePath("Renderer")
@export_node_path("Node") var weapon_controller_path: NodePath = NodePath(
	"Rig/Hips/Spine/BowEquipment"
)
## Base animations listed here refuse draw/stow requests. Locomotion animations are
## intentionally absent so equipment transitions can be layered over them.
@export var equipment_blocking_animations := PackedStringArray()

const SWORD_DRAW_ANIMATION := &"draw_sword"
const SWORD_DEPTH_SWITCH_PROGRESS := 0.17
const SWORD_BEHIND_NEAR_ARM_Z := 7
const SWORD_IN_HAND_Z := 9
const NEAR_HAND_Z := 10

var _current_animation: String = ""
var _facing: float = 1.0
var _sword_transitioning := false
var _sword_sheathing := false
var _sword_drawn := false

@onready var _rig: Node = get_node_or_null(rig_path)
@onready var _renderer: Node = get_node_or_null(renderer_path)
@onready var _weapon_animation_player := get_node_or_null(
	"Rig/WeaponAnimationPlayer",
) as AnimationPlayer
@onready var _waist_sword := get_node_or_null("Rig/Hips/WaistSword") as Sprite2D
@onready var _hand_sword := get_node_or_null(
	"Rig/Hips/Spine/ArmFrontUpper/ArmFrontFore/HandFront/HandSword",
) as Sprite2D
@onready var _weapon_controller: Node = get_node_or_null(weapon_controller_path)


func _ready() -> void:
	_configure_sword_equipment()
	play("idle", true)


func _process(_delta: float) -> void:
	_update_sword_depth()


func play(anim_name: String, restart: bool = false) -> void:
	if anim_name == _current_animation and not restart:
		return
	_current_animation = anim_name
	if _rig and _rig.has_method("play"):
		_rig.call("play", anim_name, restart)
	if _renderer and _renderer.has_method("set_animation"):
		_renderer.call("set_animation", anim_name)


func current_animation() -> String:
	return _current_animation


# direction > 0 faces right, direction < 0 faces left, 0 keeps current facing.
func face(direction: float) -> void:
	if is_zero_approx(direction):
		return
	_facing = signf(direction)
	scale.x = absf(scale.x) * _facing


func set_animation_speed(speed: float) -> void:
	if _rig and _rig.has_method("set_animation_speed"):
		_rig.call("set_animation_speed", speed)


func get_attachment(attachment_name: StringName) -> Node2D:
	if _rig and _rig.has_method("get_attachment"):
		return _rig.call("get_attachment", attachment_name) as Node2D
	return null


func toggle_sword() -> bool:
	if not can_change_equipment() or is_equipment_transitioning():
		return false
	if _sword_drawn:
		return _begin_sword_sheath()
	if is_weapon_equipped():
		if not _can_begin_sword_transition() or not _bow_can_stow():
			return false
		# Both equipment layers run at once: the back arm stows the bow while
		# the front arm draws the sword.
		_weapon_controller.call("stow")
	return _begin_sword_draw()


func begin_sword_draw() -> bool:
	if _sword_drawn or not can_change_equipment() or is_equipment_transitioning():
		return false
	if is_weapon_equipped():
		if not _bow_can_stow():
			return false
		_weapon_controller.call("stow")
	return _begin_sword_draw()


func begin_sword_sheath() -> bool:
	if (
		not _sword_drawn
		or not can_change_equipment()
		or is_equipment_transitioning()
	):
		return false
	return _begin_sword_sheath()


func is_sword_drawing() -> bool:
	return _sword_transitioning


func is_sword_drawn() -> bool:
	return _sword_drawn


func can_change_equipment() -> bool:
	return not equipment_blocking_animations.has(_current_animation)


func is_equipment_transitioning() -> bool:
	return _sword_transitioning or is_weapon_transitioning()


func _can_begin_sword_transition() -> bool:
	return (
		not _sword_transitioning
		and _hand_sword != null
		and _weapon_animation_player != null
		and _weapon_animation_player.has_animation(SWORD_DRAW_ANIMATION)
	)


func _begin_sword_draw() -> bool:
	if not _can_begin_sword_transition():
		return false
	_sword_transitioning = true
	_sword_sheathing = false
	_waist_sword.visible = false
	_hand_sword.visible = true
	_hand_sword.z_index = SWORD_BEHIND_NEAR_ARM_Z
	_weapon_animation_player.play(SWORD_DRAW_ANIMATION)
	_weapon_animation_player.seek(0.0, true)
	return true


func _begin_sword_sheath() -> bool:
	if not _can_begin_sword_transition():
		return false
	_sword_transitioning = true
	_sword_sheathing = true
	_waist_sword.visible = false
	_hand_sword.visible = true
	_hand_sword.z_index = SWORD_IN_HAND_Z
	_weapon_animation_player.play_backwards(SWORD_DRAW_ANIMATION)
	return true


func _configure_sword_equipment() -> void:
	if _waist_sword == null or _hand_sword == null:
		return
	_waist_sword.visible = true
	_hand_sword.visible = false
	_hand_sword.z_as_relative = false
	_hand_sword.z_index = SWORD_BEHIND_NEAR_ARM_Z
	var hand_sprite := get_node_or_null(
		"Rig/Hips/Spine/ArmFrontUpper/ArmFrontFore/HandFront/POSE_HandNear",
	) as Sprite2D
	if hand_sprite != null:
		hand_sprite.z_as_relative = false
		hand_sprite.z_index = NEAR_HAND_Z
	if (
		_weapon_animation_player != null
		and not _weapon_animation_player.animation_finished.is_connected(
			_on_weapon_animation_finished,
		)
	):
		_weapon_animation_player.animation_finished.connect(
			_on_weapon_animation_finished,
		)


func _update_sword_depth() -> void:
	if (
		not _sword_transitioning
		or _hand_sword == null
		or _weapon_animation_player == null
		or not _weapon_animation_player.has_animation(SWORD_DRAW_ANIMATION)
	):
		return
	var animation := _weapon_animation_player.get_animation(SWORD_DRAW_ANIMATION)
	var duration := maxf(animation.length, 0.001)
	var progress := clampf(
		_weapon_animation_player.current_animation_position / duration,
		0.0,
		1.0,
	)
	_hand_sword.z_index = (
		SWORD_IN_HAND_Z
		if progress >= SWORD_DEPTH_SWITCH_PROGRESS
		else SWORD_BEHIND_NEAR_ARM_Z
	)


func _on_weapon_animation_finished(animation_name: StringName) -> void:
	if animation_name != SWORD_DRAW_ANIMATION or not _sword_transitioning:
		return
	_sword_transitioning = false
	if _sword_sheathing:
		_sword_drawn = false
		_waist_sword.visible = true
		_hand_sword.visible = false
		_hand_sword.z_index = SWORD_BEHIND_NEAR_ARM_Z
	else:
		_sword_drawn = true
		_waist_sword.visible = false
		_hand_sword.visible = true
		_hand_sword.z_index = SWORD_IN_HAND_Z
	_sword_sheathing = false


func toggle_weapon() -> bool:
	if not can_change_equipment() or is_equipment_transitioning():
		return false
	if is_weapon_equipped():
		return bool(_weapon_controller.call("stow"))
	if _sword_drawn:
		if not _can_begin_sword_transition() or not _bow_can_draw():
			return false
		_begin_sword_sheath()
	return bool(_weapon_controller.call("draw"))


func is_weapon_equipped() -> bool:
	if _weapon_controller and _weapon_controller.has_method("is_equipped"):
		return bool(_weapon_controller.call("is_equipped"))
	return false


func is_weapon_transitioning() -> bool:
	if _weapon_controller and _weapon_controller.has_method("is_transitioning"):
		return bool(_weapon_controller.call("is_transitioning"))
	return false


func _bow_can_draw() -> bool:
	return (
		_weapon_controller != null
		and _weapon_controller.has_method("can_draw")
		and bool(_weapon_controller.call("can_draw"))
	)


func _bow_can_stow() -> bool:
	return (
		_weapon_controller != null
		and _weapon_controller.has_method("can_stow")
		and bool(_weapon_controller.call("can_stow"))
	)
