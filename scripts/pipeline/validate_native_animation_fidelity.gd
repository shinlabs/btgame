extends SceneTree

const KEYFRAMED_SCENE := preload(
	"res://scenes/dev/keyframed_character_visual.tscn"
)
const NATIVE_SCENE := preload("res://scenes/player/character_visual.tscn")
const KEYFRAMED_RIG := preload("res://scripts/player/keyframed_cutout_rig.gd")
const NATIVE_RIG := preload("res://scripts/player/native_cutout_rig.gd")
const CLIPS := {
	"idle": (
		"res://assets/characters/stickman_v001/animations/"
		+ "idle_combat.animation.json"
	),
	"jump_idle": (
		"res://assets/characters/stickman_v001/animations/"
		+ "jump_idle.animation.json"
	),
	"jump_run": (
		"res://assets/characters/stickman_v001/animations/"
		+ "jump_run.animation.json"
	),
	"run_level1": (
		"res://assets/characters/stickman_v001/animations/"
		+ "run_level1.animation.json"
	),
}
const POSITION_TOLERANCE := 0.001
const ROTATION_TOLERANCE := 0.0001


func _initialize() -> void:
	_validate.call_deferred()


func _validate() -> void:
	var keyframed_visual := KEYFRAMED_SCENE.instantiate() as CharacterVisual
	var native_visual := NATIVE_SCENE.instantiate() as CharacterVisual
	root.add_child(keyframed_visual)
	root.add_child(native_visual)
	await process_frame
	await process_frame

	var keyframed_rig := keyframed_visual.get_node("Rig") as KEYFRAMED_RIG
	var native_rig := native_visual.get_node("Rig") as NATIVE_RIG
	var animation_player := native_rig.animation_player()
	keyframed_rig.set_process(false)

	var compared_poses := 0
	for animation_alias_value in CLIPS:
		var animation_alias := String(animation_alias_value)
		var source_path := String(CLIPS[animation_alias_value])
		var animation_data := _load_json(source_path)
		if animation_data.is_empty():
			_fail("Animation JSON invalide : %s" % source_path, 90)
			return
		if not keyframed_rig.load_animation(source_path):
			_fail(
				"Le lecteur de fidélité refuse %s : %s"
				% [source_path, keyframed_rig.load_errors],
				91,
			)
			return
		if not animation_player.has_animation(animation_alias):
			_fail(
				"Animation native absente : %s" % animation_alias,
				92,
			)
			return

		animation_player.stop()
		animation_player.play(animation_alias, 0.0)
		animation_player.pause()
		var duration := float(animation_data.get("duration_seconds", 0.0))
		var fps := int(animation_data.get("fps", 0))
		var frame_count := ceili(duration * float(fps))
		var native_animation := animation_player.get_animation(animation_alias)
		var ground_contact_bones := PackedStringArray(
			native_animation.get_meta("ground_contact_bones", PackedStringArray())
		)
		var definitions := _rig_definitions(animation_data)
		if definitions.is_empty():
			_fail("Rig de comparaison vide pour %s." % animation_alias, 93)
			return

		for frame in range(frame_count + 1):
			var time := minf(float(frame) / float(fps), duration)
			if frame > 0:
				var previous_time := minf(
					float(frame - 1) / float(fps),
					duration,
				)
				keyframed_rig.advance(time - previous_time)
			animation_player.seek(time, true)
			for definition_value in definitions:
				var definition := definition_value as Dictionary
				var bone_path := NodePath(
					String(definition.get("godot_bone", "")),
				)
				var keyframed_bone := (
					keyframed_rig.get_node(bone_path) as Bone2D
				)
				var native_bone := native_rig.get_node(bone_path) as Bone2D
				# Leg rotations deliberately rewritten by the hero ground-contact
				# pass (apply_hero_ground_contact.gd) only keep their positions.
				var rotation_corrected := ground_contact_bones.has(
					String(bone_path)
				)
				if (
					keyframed_bone.position.distance_to(native_bone.position)
						> POSITION_TOLERANCE
					or not rotation_corrected and absf(
						angle_difference(
							keyframed_bone.rotation,
							native_bone.rotation,
						)
					)
						> ROTATION_TOLERANCE
				):
					_fail(
						(
							"Divergence native : animation=%s frame=%d "
							+ "bone=%s keyframed=(%s, %.6f) native=(%s, %.6f)"
						)
						% [
							animation_alias,
							frame,
							bone_path,
							keyframed_bone.position,
							keyframed_bone.rotation,
							native_bone.position,
							native_bone.rotation,
						],
						94,
					)
					return
			compared_poses += 1

	print(
		"BTGAME_NATIVE_ANIMATION_FIDELITY_OK "
		+ (
			"animations=idle,jump_idle,jump_run,run_level1 "
			+ "poses=%d bones=15 playback=AnimationPlayer"
		)
		% compared_poses
	)
	keyframed_visual.free()
	native_visual.free()
	quit(0)


func _rig_definitions(animation_data: Dictionary) -> Array:
	var rig_path := String(animation_data.get("rig", ""))
	if not rig_path.begins_with("res://"):
		rig_path = "res://%s" % rig_path
	var rig_data := _load_json(rig_path)
	return rig_data.get("bones", []) as Array


func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("Fichier JSON introuvable : %s" % path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Impossible d’ouvrir %s." % path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_error("JSON invalide : %s" % path)
		return {}
	return parsed as Dictionary


func _fail(message: String, code: int) -> void:
	push_error(message)
	quit(code)
