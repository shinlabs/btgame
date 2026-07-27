extends SceneTree

const CHARACTER_SCENE := preload("res://scenes/dev/stickman_combat_visual.tscn")


func _initialize() -> void:
	_validate.call_deferred()


func _validate() -> void:
	var visual := CHARACTER_SCENE.instantiate() as CharacterVisual
	root.add_child(visual)
	await process_frame
	await process_frame

	var renderer := visual.get_node("Renderer") as CutoutCharacterRenderer
	var rig := visual.get_node("Rig") as KeyframedCutoutRig
	if not renderer.is_valid():
		push_error("Renderer combat invalide : %s" % renderer.load_errors)
		quit(51)
		return
	if renderer.part_count != 15:
		push_error("Nombre de pièces incorrect : %d au lieu de 15" % renderer.part_count)
		quit(52)
		return
	if not rig.is_valid():
		push_error("Rig keyframé invalide : %s" % rig.load_errors)
		quit(53)
		return

	visual.play("idle", true)
	rig.set_process(false)
	rig.advance(0.375)
	if visual.current_animation() != "idle":
		push_error("L’animation idle n’a pas été activée.")
		quit(54)
		return

	print(
		"BTGAME_GODOT_COMBAT_IDLE_OK parts=%d animation=idle source=shared_keyframes"
		% renderer.part_count
	)
	visual.free()
	quit(0)
