extends Node2D

const CHARACTER_SCENE := preload("res://scenes/dev/stickman_combat_visual.tscn")
const CAPTURE_RECT := Rect2i(390, 120, 500, 500)
const CAPTURE_STEP := 1.0 / 24.0

var _capture_dir := "res://build/inkscape_character/godot_idle_frames"
var _capture_frames := 36
var _visual: CharacterVisual


func _ready() -> void:
	_read_arguments()
	_visual = CHARACTER_SCENE.instantiate() as CharacterVisual
	_visual.position = Vector2(626.0, 370.0)
	_visual.scale = Vector2.ONE * 2.0
	add_child(_visual)
	_visual.play("idle", true)
	queue_redraw()

	if "--capture-combat-idle" in OS.get_cmdline_user_args():
		_capture_animation.call_deferred()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1280, 720)), Color("101823"))
	draw_line(Vector2(330.0, 520.0), Vector2(950.0, 520.0), Color("587087"), 2.0)


func _read_arguments() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			_capture_dir = argument.trim_prefix("--capture-dir=")
		elif argument.begins_with("--capture-frames="):
			_capture_frames = maxi(
				2,
				int(argument.trim_prefix("--capture-frames=")),
			)


func _capture_animation() -> void:
	var absolute_dir := ProjectSettings.globalize_path(_capture_dir)
	DirAccess.make_dir_recursive_absolute(absolute_dir)

	var rig := _visual.get_node("Rig") as KeyframedCutoutRig
	rig.play("idle", true)
	rig.set_process(false)

	await RenderingServer.frame_post_draw
	for index in _capture_frames:
		if index > 0:
			rig.advance(CAPTURE_STEP)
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
		"BTGAME_GODOT_IDLE_CAPTURE_OK frames=%d directory=%s"
		% [_capture_frames, _capture_dir]
	)
	get_tree().quit(0)
