extends Node2D

const CHARACTER_SCENE := preload(
	"res://scenes/dev/keyframed_character_visual.tscn"
)
const CAPTURE_RECT := Rect2i(340, 120, 600, 600)
const DEFAULT_ANIMATION := (
	"res://assets/characters/stickman_v001/animations/idle_combat.animation.json"
)

var _animation_path := DEFAULT_ANIMATION
var _animation_name := ""
var _animation_speed := 1.0
var _capture_dir := ""
var _capture_frames := 0
var _equipment_manifest_path := ""
var _visual: CharacterVisual


func _ready() -> void:
	_read_arguments()
	_visual = CHARACTER_SCENE.instantiate() as CharacterVisual
	_visual.position = Vector2(640.0, 620.0)
	_visual.scale = Vector2.ONE * 2.0
	add_child(_visual)

	if not _equipment_manifest_path.is_empty():
		var equipment_renderer := CutoutCharacterRenderer.new()
		equipment_renderer.name = "EquipmentRenderer"
		equipment_renderer.manifest_path = _equipment_manifest_path
		_visual.add_child(equipment_renderer)
		if not equipment_renderer.is_valid():
			push_error(
				"Équipement invalide : %s"
				% equipment_renderer.load_errors
			)
			get_tree().quit(43)
			return

	var rig := _visual.get_node("Rig") as KeyframedCutoutRig
	rig.apply_authored_root_translation = true
	if not rig.load_animation(_animation_path):
		push_error("Animation invalide : %s — %s" % [_animation_path, rig.load_errors])
		get_tree().quit(42)
		return
	_animation_name = rig.current_animation()
	if _capture_frames <= 0:
		_capture_frames = maxi(
			2,
			roundi(
				rig.animation_duration()
				* rig.animation_fps()
				/ maxf(_animation_speed, 0.001)
			),
		)
	if _capture_dir.is_empty():
		_capture_dir = (
			"res://build/inkscape_character/godot_animation/%s/frames"
			% _animation_name
		)

	_visual.play(_animation_name, true)
	_visual.set_animation_speed(_animation_speed)
	$Title.text = "INKSCAPE → GODOT — %s" % _animation_name.to_upper()
	queue_redraw()

	var arguments := OS.get_cmdline_user_args()
	if "--capture-animation" in arguments or "--capture-combat-idle" in arguments:
		_capture_animation.call_deferred()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1280, 720)), Color("101823"))
	draw_line(Vector2(300.0, 620.0), Vector2(980.0, 620.0), Color("587087"), 2.0)


func _read_arguments() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--animation="):
			_animation_path = argument.trim_prefix("--animation=")
		elif argument.begins_with("--animation-speed="):
			_animation_speed = maxf(
				0.001,
				float(argument.trim_prefix("--animation-speed=")),
			)
		elif argument.begins_with("--capture-dir="):
			_capture_dir = argument.trim_prefix("--capture-dir=")
		elif argument.begins_with("--capture-frames="):
			_capture_frames = maxi(
				2,
				int(argument.trim_prefix("--capture-frames=")),
			)
		elif argument.begins_with("--equipment-manifest="):
			_equipment_manifest_path = argument.trim_prefix(
				"--equipment-manifest=",
			)


func _capture_animation() -> void:
	var absolute_dir := ProjectSettings.globalize_path(_capture_dir)
	DirAccess.make_dir_recursive_absolute(absolute_dir)

	var rig := _visual.get_node("Rig") as KeyframedCutoutRig
	rig.play(_animation_name, true)
	rig.set_animation_speed(_animation_speed)
	rig.set_process(false)
	var capture_step := 1.0 / rig.animation_fps()

	await RenderingServer.frame_post_draw
	for index in _capture_frames:
		if index > 0:
			rig.advance(capture_step)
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
		"BTGAME_GODOT_ANIMATION_CAPTURE_OK animation=%s frames=%d directory=%s"
		% [_animation_name, _capture_frames, _capture_dir]
	)
	get_tree().quit(0)
