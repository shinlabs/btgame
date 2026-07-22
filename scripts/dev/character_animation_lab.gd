extends Node2D

const CHARACTER_SCENE := preload("res://scenes/player/character_visual.tscn")
const STATES := [
	["idle", "IDLE"],
	["walk", "WALK"],
	["jump", "JUMP"],
	["fall", "FALL"],
	["attack", "MELEE"],
	["dodge", "DODGE"],
	["aim", "ARCHERY"],
	["bullet_time", "BULLET TIME"],
]


func _ready() -> void:
	for index in STATES.size():
		var column := index % 4
		var row := index / 4
		var origin := Vector2(135.0 + column * 315.0, 315.0 + row * 310.0)
		var visual := CHARACTER_SCENE.instantiate() as CharacterVisual
		visual.position = origin
		visual.scale = Vector2.ONE * 1.55
		add_child(visual)
		visual.play(STATES[index][0], true)

		var label := Label.new()
		label.position = origin + Vector2(-105.0, 25.0)
		label.size = Vector2(210.0, 36.0)
		label.text = STATES[index][1]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 18)
		label.add_theme_color_override("font_color", Color("d8e2ed"))
		add_child(label)

	queue_redraw()
	if "--capture-lab" in OS.get_cmdline_user_args():
		_capture_preview.call_deferred()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1280, 720)), Color("111722"))
	for y in [318.0, 628.0]:
		draw_line(Vector2(40.0, y), Vector2(1240.0, y), Color("354357"), 2.0)
	for x in [292.0, 607.0, 922.0]:
		draw_line(Vector2(x, 115.0), Vector2(x, 680.0), Color("263245"), 1.0)


func _capture_preview() -> void:
	# Let transitions settle and the looping attack reach a readable key pose.
	for frame in 20:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png("res://.godot/character_animation_lab_preview.png")
	get_tree().quit()
