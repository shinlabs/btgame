extends Node2D

const CHARACTER_SCENE := preload("res://scenes/dev/keyframed_character_visual.tscn")
const SWORD_TEXTURE := preload(
	"res://assets/generated/weapons/agile_sword_v001/agile_sword_near_hand_vertical.png"
)
const ANIMATION_PATH := (
	"res://assets/concepts/weapons/draw_sword_to_idle_v004.animation.json"
)
const HAND_PIVOT := Vector2(196.1, 159.1)
const DEPTH_SWITCH_PROGRESS := 0.17
const CAPTURE_PROGRESS := [0.0, 0.2, 0.48, 0.82, 1.0]
const CAPTURE_DIR := "res://build/godot_sword_draw/frames"

var _visual: CharacterVisual
var _rig: KeyframedCutoutRig
var _sword: Sprite2D
var _elapsed := 0.0
var _playing_transition := false
var _capture_mode := false


func _ready() -> void:
	_visual = CHARACTER_SCENE.instantiate() as CharacterVisual
	_visual.position = Vector2(640.0, 600.0)
	_visual.scale = Vector2.ONE * 2.0
	add_child(_visual)

	_rig = _visual.get_node("Rig") as KeyframedCutoutRig
	_rig.set_process(false)
	if not _rig.load_animation(ANIMATION_PATH):
		push_error("Transition d'épée invalide : %s" % _rig.load_errors)
		get_tree().quit(42)
		return

	if not _attach_sword():
		get_tree().quit(43)
		return
	if not InputMap.has_action("draw_sword"):
		push_error("Action d'entrée draw_sword introuvable")
		get_tree().quit(45)
		return

	_capture_mode = "--capture-sword-draw" in OS.get_cmdline_user_args()
	_reset_to_belt()
	if _capture_mode:
		set_process(false)
		_capture_review.call_deferred()


func _process(delta: float) -> void:
	if not _playing_transition:
		return

	var safe_delta := maxf(delta, 0.0)
	_elapsed = minf(_elapsed + safe_delta, _rig.animation_duration())
	_rig.advance(safe_delta)
	_update_sword_depth()
	if _elapsed >= _rig.animation_duration():
		_playing_transition = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("draw_sword"):
		_start_transition()
		get_viewport().set_input_as_handled()


func _attach_sword() -> bool:
	var hand_bone := _visual.get_attachment(&"weapon_hand") as Bone2D
	if hand_bone == null:
		push_error("Attache weapon_hand introuvable sur le rig")
		return false

	var hand_sprite := hand_bone.get_node_or_null("POSE_HandNear") as Sprite2D
	if hand_sprite == null:
		push_error("Sprite POSE_HandNear introuvable")
		return false
	hand_sprite.z_as_relative = false
	hand_sprite.z_index = 10

	_sword = Sprite2D.new()
	_sword.name = "AgileSwordNearHand"
	_sword.texture = SWORD_TEXTURE
	_sword.centered = false
	_sword.offset = -HAND_PIVOT
	_sword.z_as_relative = false
	hand_bone.add_child(_sword)
	return true


func _reset_to_belt() -> void:
	_elapsed = 0.0
	_playing_transition = false
	_rig.play(_rig.current_animation(), true)
	_update_sword_depth()


func _start_transition() -> void:
	_reset_to_belt()
	_playing_transition = true


func _update_sword_depth() -> void:
	if _sword == null or _rig == null:
		return
	var duration := maxf(_rig.animation_duration(), 0.001)
	var progress := clampf(_elapsed / duration, 0.0, 1.0)
	_sword.z_index = 9 if progress >= DEPTH_SWITCH_PROGRESS else 7


func _capture_review() -> void:
	var absolute_dir := ProjectSettings.globalize_path(CAPTURE_DIR)
	DirAccess.make_dir_recursive_absolute(absolute_dir)
	await get_tree().process_frame
	RenderingServer.force_draw(false)

	for index in CAPTURE_PROGRESS.size():
		var progress: float = CAPTURE_PROGRESS[index]
		_rig.play(_rig.current_animation(), true)
		_elapsed = _rig.animation_duration() * progress
		_rig.advance(_elapsed)
		_update_sword_depth()
		await get_tree().process_frame
		RenderingServer.force_draw(false)
		var image := get_viewport().get_texture().get_image()
		var output := "%s/frame_%02d.png" % [CAPTURE_DIR, index]
		var error := image.save_png(output)
		if error != OK:
			push_error("Impossible d'enregistrer %s (code %s)" % [output, error])
			get_tree().quit(44)
			return

	print(
		"BTGAME_SWORD_DRAW_CAPTURE_OK frames=%d directory=%s"
		% [CAPTURE_PROGRESS.size(), CAPTURE_DIR]
	)
	get_tree().quit(0)
