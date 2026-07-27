extends SceneTree

const CHARACTER_SCENE := preload("res://scenes/player/character_visual.tscn")
const CUTOUT_RENDERER_SCRIPT := preload(
	"res://scripts/player/cutout_character_renderer.gd"
)
const DEFAULT_MANIFEST := "res://assets/characters/stickman_v001/stickman_v001.character.json"


func _initialize() -> void:
	_validate.call_deferred()


func _validate() -> void:
	var manifest_path := _manifest_argument()
	if not FileAccess.file_exists(manifest_path):
		push_error("Manifeste introuvable : %s" % manifest_path)
		quit(31)
		return

	var manifest_file := FileAccess.open(manifest_path, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(manifest_file.get_as_text())
	if not parsed is Dictionary:
		push_error("Manifeste JSON invalide : %s" % manifest_path)
		quit(32)
		return
	var manifest := parsed as Dictionary

	var visual := CHARACTER_SCENE.instantiate() as CharacterVisual
	var old_renderer := visual.get_node("Renderer")
	visual.remove_child(old_renderer)
	old_renderer.free()

	var renderer := CUTOUT_RENDERER_SCRIPT.new() as CutoutCharacterRenderer
	renderer.name = "Renderer"
	renderer.manifest_path = manifest_path
	visual.add_child(renderer)
	root.add_child(visual)

	await process_frame
	await process_frame

	if not renderer.is_valid():
		push_error("Renderer cut-out invalide : %s" % renderer.load_errors)
		quit(33)
		return

	var expected_parts := (manifest.get("parts", []) as Array).size()
	if renderer.part_count != expected_parts:
		push_error(
			"Nombre de pièces incorrect : %d au lieu de %d"
			% [renderer.part_count, expected_parts]
		)
		quit(34)
		return

	var rig := visual.get_node("Rig") as PrototypeCharacterRig
	visual.play("walk", true)
	visual.set_animation_speed(0.1)
	rig._process(0.5)

	if visual.current_animation() != "walk":
		push_error("L’animation walk n’a pas été activée.")
		quit(35)
		return

	print(
		"BTGAME_GODOT_2D_OK character=%s parts=%d animation=walk speed=0.1"
		% [String(manifest.get("name", "unknown")), renderer.part_count]
	)
	visual.free()
	quit(0)


func _manifest_argument() -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--manifest="):
			return argument.trim_prefix("--manifest=")
	return DEFAULT_MANIFEST
