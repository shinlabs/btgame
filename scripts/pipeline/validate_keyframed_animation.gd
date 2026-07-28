extends SceneTree

const CHARACTER_SCENE := preload(
	"res://scenes/dev/keyframed_character_visual.tscn"
)
const DEFAULT_ANIMATION := (
	"res://assets/characters/stickman_v001/animations/idle_combat.animation.json"
)


func _initialize() -> void:
	_validate.call_deferred()


func _validate() -> void:
	var animation_path := _animation_argument()
	var visual := CHARACTER_SCENE.instantiate() as CharacterVisual
	root.add_child(visual)
	await process_frame
	await process_frame

	var renderer := visual.get_node("Renderer") as CutoutCharacterRenderer
	var rig := visual.get_node("Rig") as KeyframedCutoutRig
	if not rig.load_animation(animation_path):
		push_error("Animation keyframée invalide : %s" % rig.load_errors)
		quit(50)
		return
	if not renderer.is_valid():
		push_error("Renderer cut-out invalide : %s" % renderer.load_errors)
		quit(51)
		return
	if renderer.part_count != renderer.expected_part_count:
		push_error(
			"Nombre de pièces incorrect : %d au lieu de %d"
			% [renderer.part_count, renderer.expected_part_count]
		)
		quit(52)
		return
	if not rig.is_valid():
		push_error("Rig keyframé invalide : %s" % rig.load_errors)
		quit(53)
		return

	var animation_name := rig.current_animation()
	visual.play(animation_name, true)
	rig.set_process(false)
	rig.advance(rig.animation_duration() * 0.25)
	if visual.current_animation() != animation_name:
		push_error("L’animation %s n’a pas été activée." % animation_name)
		quit(54)
		return
	for attachment_name: StringName in [
		&"weapon_hand",
		&"off_hand",
		&"head",
		&"hips",
	]:
		if visual.get_attachment(attachment_name) == null:
			push_error("Attache déclarative introuvable : %s" % attachment_name)
			quit(55)
			return

	print(
		"BTGAME_GODOT_KEYFRAMED_ANIMATION_OK "
		+ "parts=%d/%d attachments=4 animation=%s source=shared_keyframes"
		% [renderer.part_count, renderer.expected_part_count, animation_name]
	)
	visual.free()
	quit(0)


func _animation_argument() -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--animation="):
			return argument.trim_prefix("--animation=")
	return DEFAULT_ANIMATION
