extends Node2D

const CHARACTER_SCENE := preload("res://scenes/player/character_visual.tscn")
const CUTOUT_RENDERER_SCRIPT := preload(
	"res://scripts/player/cutout_character_renderer.gd"
)
const DEFAULT_MANIFEST := "res://assets/characters/stickman_v001/stickman_v001.character.json"
const CAPTURE_RECT := Rect2i(390, 120, 500, 500)
const CAPTURE_STEP := 1.0 / 24.0

var _manifest_path := DEFAULT_MANIFEST
var _capture_dir := "res://build/inkscape_character/gif_frames"
var _capture_frames := 24
var _visual: CharacterVisual


func _ready() -> void:
	_read_arguments()
	_visual = _create_character(_manifest_path)
	_visual.position = Vector2(640.0, 520.0)
	_visual.scale = Vector2.ONE * 3.2
	add_child(_visual)
	_visual.play("walk", true)
	queue_redraw()

	if "--capture-inkscape-gif" in OS.get_cmdline_user_args():
		_capture_animation.call_deferred()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1280, 720)), Color("111722"))
	draw_line(Vector2(330.0, 520.0), Vector2(950.0, 520.0), Color("50627a"), 2.0)


func _create_character(manifest_path: String) -> CharacterVisual:
	var visual := CHARACTER_SCENE.instantiate() as CharacterVisual
	var old_renderer := visual.get_node("Renderer")
	visual.remove_child(old_renderer)
	old_renderer.free()

	var renderer := CUTOUT_RENDERER_SCRIPT.new() as CutoutCharacterRenderer
	renderer.name = "Renderer"
	renderer.manifest_path = manifest_path
	visual.add_child(renderer)
	return visual


func _read_arguments() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--manifest="):
			_manifest_path = argument.trim_prefix("--manifest=")
		elif argument.begins_with("--capture-dir="):
			_capture_dir = argument.trim_prefix("--capture-dir=")
		elif argument.begins_with("--capture-frames="):
			_capture_frames = maxi(
				2,
				int(argument.trim_prefix("--capture-frames=")),
			)


func _capture_animation() -> void:
	var absolute_dir := ProjectSettings.globalize_path(_capture_dir)
	DirAccess.make_dir_recursive_absolute(absolute_dir)

	var rig := _visual.get_node("Rig") as PrototypeCharacterRig
	var renderer := _visual.get_node("Renderer") as CutoutCharacterRenderer
	rig.set_process(false)

	await RenderingServer.frame_post_draw
	for index in _capture_frames:
		rig._process(CAPTURE_STEP)
		renderer.queue_redraw()
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		var frame := image.get_region(CAPTURE_RECT)
		var output := "%s/frame_%03d.png" % [_capture_dir, index]
		var error := frame.save_png(output)
		if error != OK:
			push_error("Impossible d’enregistrer %s (code %s)" % [output, error])
			get_tree().quit(41)
			return

	print(
		"BTGAME_GODOT_CAPTURE_OK frames=%d directory=%s"
		% [_capture_frames, _capture_dir]
	)
	get_tree().quit(0)
