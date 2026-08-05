class_name PlayerEquipmentVisualController
extends Node

## Owns player-specific visual equipment state and coordinates sword/bow layers.
## CharacterVisual remains a stable gameplay-facing facade.

@export_node_path("Node") var bow_controller_path := NodePath(
	"../Rig/Hips/Spine/BowEquipment"
)
@export_node_path("AnimationPlayer") var sword_animation_player_path := NodePath(
	"../Rig/WeaponAnimationPlayer"
)
@export_node_path("Sprite2D") var waist_sword_path := NodePath(
	"../Rig/Hips/WaistSword"
)
@export_node_path("Sprite2D") var hand_sword_path := NodePath(
	"../Rig/Hips/Spine/ArmFrontUpper/ArmFrontFore/HandFront/HandSword"
)
@export_node_path("Sprite2D") var near_hand_sprite_path := NodePath(
	"../Rig/Hips/Spine/ArmFrontUpper/ArmFrontFore/HandFront/POSE_HandNear"
)

## Base animations listed here refuse draw/stow requests. Locomotion animations
## are intentionally absent so equipment transitions can be layered over them.
@export var equipment_blocking_animations := PackedStringArray()

const SWORD_DRAW_ANIMATION := &"draw_sword"
const SWORD_DEPTH_SWITCH_PROGRESS := 0.17
const SWORD_BEHIND_NEAR_ARM_Z := 7
const SWORD_IN_HAND_Z := 9
const NEAR_HAND_Z := 10

var _base_animation := ""
var _sword_transitioning := false
var _sword_sheathing := false
var _sword_drawn := false

@onready var _bow_controller: Node = get_node_or_null(bow_controller_path)
@onready var _sword_animation_player := get_node_or_null(
	sword_animation_player_path
) as AnimationPlayer
@onready var _waist_sword := get_node_or_null(waist_sword_path) as Sprite2D
@onready var _hand_sword := get_node_or_null(hand_sword_path) as Sprite2D
@onready var _near_hand_sprite := get_node_or_null(
	near_hand_sprite_path
) as Sprite2D


func _ready() -> void:
	_configure_sword_equipment()


func _process(_delta: float) -> void:
	_update_sword_depth()


func set_base_animation(animation_name: String) -> void:
	_base_animation = animation_name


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
		_bow_controller.call("stow")
	return _begin_sword_draw()


func begin_sword_draw() -> bool:
	if _sword_drawn or not can_change_equipment() or is_equipment_transitioning():
		return false
	if is_weapon_equipped():
		if not _bow_can_stow():
			return false
		_bow_controller.call("stow")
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
	return not equipment_blocking_animations.has(_base_animation)


func is_equipment_transitioning() -> bool:
	return _sword_transitioning or is_weapon_transitioning()


func toggle_weapon() -> bool:
	if not can_change_equipment() or is_equipment_transitioning():
		return false
	if is_weapon_equipped():
		return bool(_bow_controller.call("stow"))
	if _sword_drawn:
		if not _can_begin_sword_transition() or not _bow_can_draw():
			return false
		_begin_sword_sheath()
	return bool(_bow_controller.call("draw"))


func is_weapon_equipped() -> bool:
	if _bow_controller and _bow_controller.has_method("is_equipped"):
		return bool(_bow_controller.call("is_equipped"))
	return false


func is_weapon_transitioning() -> bool:
	if _bow_controller and _bow_controller.has_method("is_transitioning"):
		return bool(_bow_controller.call("is_transitioning"))
	return false


func _can_begin_sword_transition() -> bool:
	return (
		not _sword_transitioning
		and _hand_sword != null
		and _sword_animation_player != null
		and _sword_animation_player.has_animation(SWORD_DRAW_ANIMATION)
	)


func _begin_sword_draw() -> bool:
	if not _can_begin_sword_transition():
		return false
	_sword_transitioning = true
	_sword_sheathing = false
	_waist_sword.visible = false
	_hand_sword.visible = true
	_hand_sword.z_index = SWORD_BEHIND_NEAR_ARM_Z
	_sword_animation_player.play(SWORD_DRAW_ANIMATION)
	_sword_animation_player.seek(0.0, true)
	return true


func _begin_sword_sheath() -> bool:
	if not _can_begin_sword_transition():
		return false
	_sword_transitioning = true
	_sword_sheathing = true
	_waist_sword.visible = false
	_hand_sword.visible = true
	_hand_sword.z_index = SWORD_IN_HAND_Z
	_sword_animation_player.play_backwards(SWORD_DRAW_ANIMATION)
	return true


func _configure_sword_equipment() -> void:
	if _waist_sword == null or _hand_sword == null:
		return
	_waist_sword.visible = true
	_hand_sword.visible = false
	_hand_sword.z_as_relative = false
	_hand_sword.z_index = SWORD_BEHIND_NEAR_ARM_Z
	if _near_hand_sprite != null:
		_near_hand_sprite.z_as_relative = false
		_near_hand_sprite.z_index = NEAR_HAND_Z
	if (
		_sword_animation_player != null
		and not _sword_animation_player.animation_finished.is_connected(
			_on_sword_animation_finished,
		)
	):
		_sword_animation_player.animation_finished.connect(
			_on_sword_animation_finished,
		)


func _update_sword_depth() -> void:
	if (
		not _sword_transitioning
		or _hand_sword == null
		or _sword_animation_player == null
		or not _sword_animation_player.has_animation(SWORD_DRAW_ANIMATION)
	):
		return
	var animation := _sword_animation_player.get_animation(SWORD_DRAW_ANIMATION)
	var duration := maxf(animation.length, 0.001)
	var progress := clampf(
		_sword_animation_player.current_animation_position / duration,
		0.0,
		1.0,
	)
	_hand_sword.z_index = (
		SWORD_IN_HAND_Z
		if progress >= SWORD_DEPTH_SWITCH_PROGRESS
		else SWORD_BEHIND_NEAR_ARM_Z
	)


func _on_sword_animation_finished(animation_name: StringName) -> void:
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


func _bow_can_draw() -> bool:
	return (
		_bow_controller != null
		and _bow_controller.has_method("can_draw")
		and bool(_bow_controller.call("can_draw"))
	)


func _bow_can_stow() -> bool:
	return (
		_bow_controller != null
		and _bow_controller.has_method("can_stow")
		and bool(_bow_controller.call("can_stow"))
	)
