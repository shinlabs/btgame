extends SceneTree

const DEFAULT_MANIFEST := (
	"res://assets/characters/stickman_v001/stickman_v001.combat.character.json"
)
const DEFAULT_OUTPUT := (
	"res://assets/generated/characters/stickman_v001/combat/"
	+ "stickman_v001.animation_library.tres"
)

var _source_root := "res://"


func _initialize() -> void:
	_source_root = _argument("--source-root=", "res://")
	var manifest_path := _argument("--manifest=", DEFAULT_MANIFEST)
	var output_path := _argument("--output=", DEFAULT_OUTPUT)
	var manifest := _load_json(manifest_path)
	if manifest.is_empty():
		quit(80)
		return

	# A character manifest may retarget the approved keyframes onto its own
	# proportions; the animation JSON stays the single source of motion.
	var rig_override := String(manifest.get("rig", ""))
	var library := AnimationLibrary.new()
	var source_paths: Dictionary = {}
	var animations := manifest.get("animations", {}) as Dictionary
	for animation_alias_value in animations:
		var animation_alias := String(animation_alias_value)
		var source_path := _resource_path(
			String(animations[animation_alias_value]),
		)
		if source_paths.has(source_path):
			continue
		var animation_data := _load_json(source_path)
		if animation_data.is_empty():
			quit(81)
			return
		var animation := _build_animation(
			animation_alias,
			animation_data,
			rig_override,
		)
		if animation == null:
			quit(82)
			return
		var error := library.add_animation(animation_alias, animation)
		if error != OK:
			push_error(
				"Impossible d’ajouter %s à l’AnimationLibrary (code %d)."
				% [animation_alias, error]
			)
			quit(83)
			return
		source_paths[source_path] = animation_alias

	if (
		not library.has_animation(&"idle")
		or not library.has_animation(&"jump_idle")
		or not library.has_animation(&"jump_run")
		or not library.has_animation(&"run_level1")
	):
		push_error(
			"La bibliothèque de production doit contenir "
			+ "idle, jump_idle, jump_run et run_level1."
		)
		quit(84)
		return

	var absolute_output := _absolute_path(output_path)
	var output_dir := absolute_output.get_base_dir()
	var directory_error := DirAccess.make_dir_recursive_absolute(output_dir)
	if directory_error != OK:
		push_error(
			"Impossible de créer %s (code %d)." % [output_dir, directory_error]
		)
		quit(85)
		return
	var save_error := ResourceSaver.save(
		library,
		absolute_output,
		ResourceSaver.FLAG_BUNDLE_RESOURCES,
	)
	if save_error != OK:
		push_error(
			"Impossible d’enregistrer %s (code %d)." % [absolute_output, save_error]
		)
		quit(86)
		return

	print(
		"BTGAME_GODOT_ANIMATION_LIBRARY_OK "
		+ "animations=%s output=%s source=approved_json"
		% [",".join(library.get_animation_list()), output_path]
	)
	quit(0)


func _build_animation(
	animation_alias: String,
	animation_data: Dictionary,
	rig_override: String = "",
) -> Animation:
	var duration := float(animation_data.get("duration_seconds", 0.0))
	var fps := int(animation_data.get("fps", 0))
	if duration <= 0.0 or fps <= 0:
		push_error("Durée ou FPS invalides dans l’animation.")
		return null

	var rig_path := _resource_path(
		rig_override
		if not rig_override.is_empty()
		else String(animation_data.get("rig", ""))
	)
	var rig_data := _load_json(rig_path)
	if rig_data.is_empty():
		return null

	var animation := Animation.new()
	animation.resource_name = String(animation_data.get("name", ""))
	animation.resource_scene_unique_id = "Animation_%s" % animation_alias
	animation.length = duration
	animation.step = 1.0 / float(fps)
	var loops := bool(animation_data.get("loop", false))
	animation.loop_mode = (
		Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE
	)
	animation.set_meta("source_json", animation_data.get("name", ""))
	animation.set_meta("source_fps", fps)

	var definitions: Array = rig_data.get("bones", [])
	var definitions_by_name: Dictionary = {}
	for value in definitions:
		if not value is Dictionary:
			push_error("Définition d’os invalide dans %s." % rig_path)
			return null
		var definition := value as Dictionary
		definitions_by_name[String(definition.get("name", ""))] = definition

	var tracks := animation_data.get("tracks", {}) as Dictionary
	var authored_tracks_only := bool(
		animation_data.get("authored_tracks_only", false),
	)
	var frame_count := ceili(duration * float(fps))
	# "smooth" passes through every key pose without stopping (cubic Hermite,
	# Catmull-Rom tangents); the default eases in and out of each key.
	var smooth := String(animation_data.get("interpolation", "")) == "smooth"
	for value in definitions:
		var definition := value as Dictionary
		var preview_name := String(definition.get("name", ""))
		var godot_bone := String(definition.get("godot_bone", ""))
		if preview_name.is_empty() or godot_bone.is_empty():
			push_error("Mapping d’os incomplet dans %s." % rig_path)
			return null

		if authored_tracks_only and not tracks.has(preview_name):
			continue

		var base_position := _base_position(definition, definitions_by_name)
		var source_track := tracks.get(preview_name, []) as Array
		var position_track := animation.add_track(Animation.TYPE_VALUE)
		animation.track_set_path(
			position_track,
			NodePath("%s:position" % godot_bone),
		)
		animation.track_set_interpolation_type(
			position_track,
			Animation.INTERPOLATION_LINEAR,
		)
		animation.track_set_interpolation_loop_wrap(position_track, loops)

		var rotation_track := animation.add_track(Animation.TYPE_VALUE)
		animation.track_set_path(
			rotation_track,
			NodePath("%s:rotation" % godot_bone),
		)
		animation.track_set_interpolation_type(
			rotation_track,
			Animation.INTERPOLATION_LINEAR_ANGLE,
		)
		animation.track_set_interpolation_loop_wrap(rotation_track, loops)

		for frame in range(frame_count + 1):
			var time := minf(float(frame) / float(fps), duration)
			var progress := time / duration
			var sample := _sample_track(source_track, progress, smooth)
			var translation := sample["translation"] as Vector2
			if preview_name == "Root":
				translation = Vector2.ZERO
			animation.track_insert_key(
				position_track,
				time,
				base_position + translation,
			)
			animation.track_insert_key(
				rotation_track,
				time,
				deg_to_rad(float(sample["rotation_degrees"])),
			)

	return animation


func _base_position(
	definition: Dictionary,
	definitions_by_name: Dictionary,
) -> Vector2:
	var pivot := _vector_from_array(definition.get("pivot", []))
	var parent_value: Variant = definition.get("parent", null)
	if parent_value == null:
		return Vector2.ZERO
	var parent_name := String(parent_value)
	var parent := definitions_by_name.get(parent_name, {}) as Dictionary
	return pivot - _vector_from_array(parent.get("pivot", []))


func _sample_track(
	keyframes: Array,
	progress: float,
	smooth: bool = false,
) -> Dictionary:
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
		var segment_duration := finish_time - start_time
		var weight := (
			0.0
			if segment_duration <= 0.0
			else (progress - start_time) / segment_duration
		)
		if smooth:
			return _sample_hermite(keyframes, index, weight)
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


## Cubic Hermite between keys `index` and `index + 1`. Inner keys get a
## Catmull-Rom tangent (non-uniform times); the first and last keys a zero
## tangent, so the move still starts and ends at rest.
func _sample_hermite(keyframes: Array, index: int, weight: float) -> Dictionary:
	var samples: Array[Dictionary] = []
	var times := PackedFloat32Array()
	for keyframe in keyframes:
		samples.append(_sample_from_keyframe(keyframe as Dictionary))
		times.append(float((keyframe as Dictionary).get("time", 0.0)))
	var span := times[index + 1] - times[index]
	var h00 := 2.0 * weight * weight * weight - 3.0 * weight * weight + 1.0
	var h10 := weight * weight * weight - 2.0 * weight * weight + weight
	var h01 := -2.0 * weight * weight * weight + 3.0 * weight * weight
	var h11 := weight * weight * weight - weight * weight
	var result := {}
	for field in ["rotation_degrees", "translation"]:
		var start: Variant = samples[index][field]
		var finish: Variant = samples[index + 1][field]
		var start_tangent: Variant = _hermite_tangent(samples, times, index, field)
		var finish_tangent: Variant = _hermite_tangent(samples, times, index + 1, field)
		result[field] = (
			start * h00 + start_tangent * (span * h10)
			+ finish * h01 + finish_tangent * (span * h11)
		)
	return result


func _hermite_tangent(
	samples: Array[Dictionary],
	times: PackedFloat32Array,
	index: int,
	field: String,
) -> Variant:
	var zero: Variant = 0.0 if field == "rotation_degrees" else Vector2.ZERO
	if index <= 0 or index >= samples.size() - 1:
		return zero
	var span := times[index + 1] - times[index - 1]
	if span <= 0.0:
		return zero
	return (samples[index + 1][field] - samples[index - 1][field]) / span


func _sample_from_keyframe(keyframe: Dictionary) -> Dictionary:
	return {
		"rotation_degrees": float(keyframe.get("rotation_degrees", 0.0)),
		"translation": _vector_from_array(
			keyframe.get("translation", [0.0, 0.0]),
		),
	}


func _vector_from_array(value: Variant) -> Vector2:
	var coordinates := value as Array
	if coordinates.size() != 2:
		return Vector2.ZERO
	return Vector2(float(coordinates[0]), float(coordinates[1]))


func _smoothstep(value: float) -> float:
	var clamped := clampf(value, 0.0, 1.0)
	return clamped * clamped * (3.0 - 2.0 * clamped)


func _load_json(path: String) -> Dictionary:
	var absolute_path := _absolute_path(path)
	if not FileAccess.file_exists(absolute_path):
		push_error("Fichier JSON introuvable : %s" % path)
		return {}
	var file := FileAccess.open(absolute_path, FileAccess.READ)
	if file == null:
		push_error("Impossible d’ouvrir %s." % path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_error("JSON invalide : %s" % path)
		return {}
	return parsed as Dictionary


func _resource_path(path: String) -> String:
	var relative_path := path.trim_prefix("res://")
	if _source_root == "res://":
		return "res://%s" % relative_path
	return _source_root.path_join(relative_path)


func _absolute_path(path: String) -> String:
	return ProjectSettings.globalize_path(path) if path.begins_with("res://") else path


func _argument(prefix: String, default_value: String) -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)
	return default_value
