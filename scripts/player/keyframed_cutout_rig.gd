class_name KeyframedCutoutRig
extends Skeleton2D

## Plays the same normalized keyframes used by preview_svg_animation.py.
## The preview-rig mapping keeps Near/Far authoring semantics independent from
## the historical Front/Back names of the production Bone2D hierarchy.

@export_file("*.json") var animation_path := (
	"res://assets/characters/stickman_v001/animations/idle_combat.animation.json"
)
@export_file("*.json") var animation_library_path := (
	"res://assets/characters/stickman_v001/stickman_v001.combat.character.json"
)
@export var animation_speed := 1.0
@export var apply_authored_root_translation := false

var load_errors: PackedStringArray = []
var _animation_name := ""
var _animation_time := 0.0
var _duration := 1.0
var _fps := 24
var _loop := true
var _tracks: Dictionary = {}
var _bones: Dictionary = {}
var _attachments: Dictionary = {}
var _base_positions: Dictionary = {}
var _base_rotations: Dictionary = {}
var _animation_paths: Dictionary = {}


func _ready() -> void:
	_load_animation_library()
	load_animation(animation_path)


func load_animation(path: String) -> bool:
	_restore_base_pose()
	animation_path = path
	_animation_time = 0.0
	_animation_name = ""
	_duration = 1.0
	_fps = 24
	_loop = true
	_tracks.clear()
	_bones.clear()
	_attachments.clear()
	_base_positions.clear()
	_base_rotations.clear()
	load_errors.clear()
	_load_animation()
	if is_valid():
		_apply_progress(0.0)
	return is_valid()


func play(anim_name: String, restart: bool = false) -> void:
	var requested_path := String(_animation_paths.get(anim_name, ""))
	if not requested_path.is_empty() and requested_path != animation_path:
		if not load_animation(requested_path):
			push_warning(
				"Impossible de charger l’animation %s sur le rig." % anim_name
			)
			return
	elif anim_name != "idle" and anim_name != _animation_name:
		push_warning(
			"Animation %s indisponible sur le rig %s" % [anim_name, _animation_name]
		)
		return
	if restart:
		_animation_time = 0.0
		_apply_progress(0.0)


func current_animation() -> String:
	return _animation_name


func animation_duration() -> float:
	return _duration


func animation_fps() -> int:
	return _fps


func set_animation_speed(speed: float) -> void:
	animation_speed = maxf(speed, 0.0)


func get_attachment(attachment_name: StringName) -> Node2D:
	return _attachments.get(attachment_name) as Node2D


func is_valid() -> bool:
	return load_errors.is_empty() and not _bones.is_empty()


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if not is_valid():
		return
	_animation_time += maxf(delta, 0.0) * animation_speed
	var progress := 0.0
	if _loop:
		progress = fposmod(_animation_time, _duration) / _duration
	else:
		progress = minf(_animation_time / _duration, 1.0)
	_apply_progress(progress)


func _load_animation() -> void:
	var animation := _load_json(animation_path)
	if animation.is_empty():
		return

	_animation_name = String(animation.get("name", ""))
	_duration = float(animation.get("duration_seconds", 0.0))
	_fps = int(animation.get("fps", 24))
	_loop = bool(animation.get("loop", true))
	_tracks = animation.get("tracks", {}) as Dictionary
	if _animation_name.is_empty() or _duration <= 0.0 or _fps <= 0:
		_record_error("Animation invalide : %s" % animation_path)
		return

	var rig_value := String(animation.get("rig", ""))
	var rig_path := rig_value if rig_value.begins_with("res://") else "res://%s" % rig_value
	var rig := _load_json(rig_path)
	if rig.is_empty():
		return

	var definitions: Array = rig.get("bones", [])
	for value in definitions:
		if not value is Dictionary:
			_record_error("Définition d’os invalide dans %s" % rig_path)
			continue
		var definition := value as Dictionary
		var preview_name := String(definition.get("name", ""))
		var godot_path := NodePath(String(definition.get("godot_bone", "")))
		var bone := get_node_or_null(godot_path) as Bone2D
		if preview_name.is_empty() or bone == null:
			_record_error(
				"Mapping Bone2D invalide : %s → %s" % [preview_name, godot_path]
			)
			continue
		_bones[preview_name] = bone
		_base_positions[preview_name] = bone.position
		_base_rotations[preview_name] = bone.rotation

	var attachments := rig.get("attachments", {}) as Dictionary
	for attachment_name_value in attachments:
		var attachment_name := StringName(attachment_name_value)
		var preview_name := String(attachments[attachment_name_value])
		var target := _bones.get(preview_name) as Bone2D
		if target == null:
			_record_error(
				"Attache invalide : %s → %s" % [attachment_name, preview_name]
			)
			continue
		_attachments[attachment_name] = target


func _load_animation_library() -> void:
	_animation_paths.clear()
	var manifest := _load_json(animation_library_path)
	if manifest.is_empty():
		return
	var animations := manifest.get("animations", {}) as Dictionary
	for animation_name_value in animations:
		var animation_name := String(animation_name_value)
		var path := String(animations[animation_name_value])
		if animation_name.is_empty() or path.is_empty():
			_record_error(
				"Entrée d’animation invalide dans %s" % animation_library_path
			)
			continue
		_animation_paths[animation_name] = (
			path if path.begins_with("res://") else "res://%s" % path
		)


func _restore_base_pose() -> void:
	for preview_name in _bones:
		var bone := _bones[preview_name] as Bone2D
		if bone == null:
			continue
		if _base_positions.has(preview_name):
			bone.position = _base_positions[preview_name] as Vector2
		if _base_rotations.has(preview_name):
			bone.rotation = float(_base_rotations[preview_name])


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


func _apply_progress(progress: float) -> void:
	for preview_name in _bones:
		var bone := _bones[preview_name] as Bone2D
		var sample := _sample_track(
			_tracks.get(preview_name, []) as Array,
			progress,
		)
		var translation_offset := sample["translation"] as Vector2
		if preview_name == "Root" and not apply_authored_root_translation:
			translation_offset = Vector2.ZERO
		bone.position = (
			_base_positions[preview_name] as Vector2
			+ translation_offset
		)
		bone.rotation = (
			float(_base_rotations[preview_name])
			+ deg_to_rad(float(sample["rotation_degrees"]))
		)


func _sample_track(keyframes: Array, progress: float) -> Dictionary:
	if keyframes.is_empty():
		return {
			"rotation_degrees": 0.0,
			"translation": Vector2.ZERO,
		}

	var first := keyframes.front() as Dictionary
	if progress <= float(first.get("time", 0.0)):
		return _sample_from_keyframe(first)
	var last := keyframes.back() as Dictionary
	if progress >= float(last.get("time", 1.0)):
		return _sample_from_keyframe(last)

	for index in range(keyframes.size() - 1):
		var start := keyframes[index] as Dictionary
		var finish := keyframes[index + 1] as Dictionary
		var start_time := float(start.get("time", 0.0))
		var finish_time := float(finish.get("time", 1.0))
		if progress < start_time or progress > finish_time:
			continue
		var duration := finish_time - start_time
		var weight := 0.0 if duration <= 0.0 else (progress - start_time) / duration
		weight = _smoothstep(weight)
		var start_sample := _sample_from_keyframe(start)
		var finish_sample := _sample_from_keyframe(finish)
		return {
			"rotation_degrees": lerpf(
				float(start_sample["rotation_degrees"]),
				float(finish_sample["rotation_degrees"]),
				weight,
			),
			"translation": (
				start_sample["translation"] as Vector2
			).lerp(
				finish_sample["translation"] as Vector2,
				weight,
			),
		}

	return _sample_from_keyframe(last)


func _sample_from_keyframe(keyframe: Dictionary) -> Dictionary:
	var offset: Array = keyframe.get("translation", [0.0, 0.0])
	return {
		"rotation_degrees": float(keyframe.get("rotation_degrees", 0.0)),
		"translation": Vector2(float(offset[0]), float(offset[1])),
	}


func _smoothstep(value: float) -> float:
	var clamped := clampf(value, 0.0, 1.0)
	return clamped * clamped * (3.0 - 2.0 * clamped)


func _record_error(message: String) -> void:
	load_errors.append(message)
	push_error(message)
