class_name NativeCutoutRig
extends Skeleton2D

## Production adapter around Godot's native AnimationPlayer.
## Approved JSON keyframes are converted to an AnimationLibrary before wiring.

@export_node_path("AnimationPlayer") var animation_player_path := (
	NodePath("AnimationPlayer")
)
@export_file("*.json") var preview_rig_path := (
	"res://assets/characters/stickman_v001/stickman_v001.preview_rig.json"
)
@export var required_animations := PackedStringArray(
	["idle", "draw_sword", "jump_idle", "jump_run", "run_level1"]
)
@export var apply_authored_root_translation := false

var animation_speed := 1.0
var load_errors: PackedStringArray = []
var _attachments: Dictionary = {}

@onready var _animation_player := (
	get_node_or_null(animation_player_path) as AnimationPlayer
)


func _ready() -> void:
	_load_attachments()
	if _animation_player == null:
		_record_error("AnimationPlayer introuvable : %s" % animation_player_path)
		return
	for animation_name in required_animations:
		if not _animation_player.has_animation(animation_name):
			_record_error(
				"Animation Godot native introuvable : %s" % animation_name
			)
	_animation_player.speed_scale = animation_speed


func play(anim_name: String, restart: bool = false) -> void:
	if _animation_player == null or not _animation_player.has_animation(anim_name):
		push_warning("Animation Godot native indisponible : %s" % anim_name)
		return
	if (
		not restart
		and String(_animation_player.assigned_animation) == anim_name
		and _animation_player.is_playing()
	):
		return
	_animation_player.play(anim_name)
	if restart:
		_animation_player.seek(0.0, true)


func current_animation() -> String:
	if _animation_player == null:
		return ""
	return String(_animation_player.assigned_animation)


func set_animation_speed(speed: float) -> void:
	animation_speed = maxf(speed, 0.0)
	if _animation_player != null:
		_animation_player.speed_scale = animation_speed


func get_attachment(attachment_name: StringName) -> Node2D:
	return _attachments.get(attachment_name) as Node2D


func is_valid() -> bool:
	return load_errors.is_empty() and _animation_player != null


func uses_native_animation_player() -> bool:
	return _animation_player != null


func animation_player() -> AnimationPlayer:
	return _animation_player


func _load_attachments() -> void:
	var rig := _load_json(preview_rig_path)
	if rig.is_empty():
		return
	var bones: Dictionary = {}
	var definitions: Array = rig.get("bones", [])
	for value in definitions:
		if not value is Dictionary:
			_record_error("Définition d’os invalide dans %s" % preview_rig_path)
			continue
		var definition := value as Dictionary
		var preview_name := String(definition.get("name", ""))
		var bone_path := NodePath(String(definition.get("godot_bone", "")))
		var bone := get_node_or_null(bone_path) as Bone2D
		if preview_name.is_empty() or bone == null:
			_record_error(
				"Mapping Bone2D invalide : %s → %s"
				% [preview_name, bone_path]
			)
			continue
		bones[preview_name] = bone

	var attachments := rig.get("attachments", {}) as Dictionary
	for attachment_name_value in attachments:
		var attachment_name := StringName(attachment_name_value)
		var preview_name := String(attachments[attachment_name_value])
		var target := bones.get(preview_name) as Bone2D
		if target == null:
			_record_error(
				"Attache invalide : %s → %s"
				% [attachment_name, preview_name]
			)
			continue
		_attachments[attachment_name] = target


func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		_record_error("Fichier JSON introuvable : %s" % path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_record_error("Impossible d’ouvrir %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		_record_error("JSON invalide : %s" % path)
		return {}
	return parsed as Dictionary


func _record_error(message: String) -> void:
	load_errors.append(message)
	push_error(message)
