extends Node2D

## Captures the production CharacterVisual (native AnimationPlayer) so the
## hero cut-out can be reviewed frame by frame without running gameplay.
## Usage: godot --path . res://scenes/dev/iterations/hero_cutout/hero_cutout.tscn
##        -- --animation=idle --frames=6 [--sword] [--bow] [--out=user://hero]
## Add --live to keep the window open and loop the animation instead
## (keys 1-5 switch animation, E draws/sheathes the sword, Q toggles the bow).
## In live mode the part manifest is reloaded as soon as the file is saved,
## and saving hero_v001.joints.json runs scripts/pipeline/rebuild_hero.sh then
## reloads the whole character (R forces the same rebuild).
## Add --static to freeze the first frame of the animation; Space toggles pause.

const CHARACTER_SCENE_PATH := "res://scenes/player/character_visual.tscn"
const JOINTS_PATH := "res://assets/characters/hero_v001/hero_v001.joints.json"
const REBUILD_SCRIPT := "scripts/pipeline/rebuild_hero.sh"

var _animation := "idle"
var _frames := 6
var _out_dir := "user://hero_cutout"
var _sword := false
var _bow := false
var _live := false
var _static := false
var _manifest_mtime := 0
var _joints_mtime := 0
var _rebuild_thread: Thread
var _watch_elapsed := 0.0
var _visual: CharacterVisual


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--animation="):
			_animation = argument.trim_prefix("--animation=")
		elif argument.begins_with("--frames="):
			_frames = int(argument.trim_prefix("--frames="))
		elif argument.begins_with("--out="):
			_out_dir = argument.trim_prefix("--out=")
		elif argument == "--sword":
			_sword = true
		elif argument == "--bow":
			_bow = true
		elif argument == "--live":
			_live = true
		elif argument == "--static":
			_live = true
			_static = true
	_spawn_visual(load(CHARACTER_SCENE_PATH) as PackedScene)
	if _live:
		_start_live.call_deferred()
	else:
		_capture.call_deferred()


func _spawn_visual(scene: PackedScene) -> void:
	_visual = scene.instantiate() as CharacterVisual
	_visual.position = Vector2(640.0, 640.0)
	add_child(_visual)
	_visual.scale = Vector2.ONE * 3.0


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1280, 720)), Color("101823"))
	draw_line(Vector2(300.0, 640.0), Vector2(980.0, 640.0), Color("587087"), 2.0)
	# Player collision box (40×90 world units at CharacterVisual scale 0.5).
	draw_rect(Rect2(640.0 - 120.0, 640.0 - 540.0, 240.0, 540.0), Color(1, 0.3, 0.3, 0.5), false, 2.0)


func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	await get_tree().process_frame
	if _bow:
		_visual.toggle_weapon()
		await get_tree().create_timer(0.6).timeout
	if _sword:
		_visual.begin_sword_draw()
		await get_tree().create_timer(1.2).timeout
	_visual.play(_animation, true)
	var player := _visual.get_node("Rig/AnimationPlayer") as AnimationPlayer
	var length := player.current_animation_length
	for index in range(_frames):
		player.seek(length * float(index) / float(maxi(_frames, 1)), true)
		await RenderingServer.frame_post_draw
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		var path := "%s/%s_%02d.png" % [_out_dir, _animation, index]
		image.save_png(path)
		print("HERO_CAPTURE ", ProjectSettings.globalize_path(path))
	get_tree().quit()


const LIVE_ANIMATIONS := ["idle", "run_level1", "jump_idle", "jump_run", "draw_sword"]


func _start_live() -> void:
	$Title.text = _title_text()
	await get_tree().process_frame
	if _bow:
		_visual.toggle_weapon()
	if _sword:
		_visual.begin_sword_draw()
	_visual.play(_animation, true)
	_apply_static()
	_manifest_mtime = FileAccess.get_modified_time(_manifest_path())
	_joints_mtime = FileAccess.get_modified_time(JOINTS_PATH)


func _process(delta: float) -> void:
	if not _live:
		return
	_watch_elapsed += delta
	if _watch_elapsed < 0.3:
		return
	_watch_elapsed = 0.0
	if _rebuild_thread != null:
		return
	var joints_mtime := FileAccess.get_modified_time(JOINTS_PATH)
	if joints_mtime != _joints_mtime:
		_joints_mtime = joints_mtime
		_start_rebuild()
		return
	var mtime := FileAccess.get_modified_time(_manifest_path())
	if mtime == _manifest_mtime:
		return
	_manifest_mtime = mtime
	var renderer := _visual.get_node("Renderer") as CutoutCharacterRenderer
	if renderer.reload_manifest():
		print("HERO_MANIFEST_RELOADED ", _manifest_path())
	else:
		# A half-saved file is common while editing; keep the last good pose.
		print("HERO_MANIFEST_INVALID ", renderer.load_errors)


func _start_rebuild() -> void:
	print("HERO_REBUILD_START (joints.json modifié)")
	$Title.text = "Reconstruction en cours…"
	_rebuild_thread = Thread.new()
	_rebuild_thread.start(_run_rebuild)


func _run_rebuild() -> void:
	var output: Array = []
	var script_path := ProjectSettings.globalize_path("res://%s" % REBUILD_SCRIPT)
	var bash := OS.get_environment("BTGAME_BASH")
	if bash.is_empty():
		bash = "bash"
	var code := OS.execute(bash, [script_path], output, true)
	_finish_rebuild.call_deferred(code, "".join(output))


func _finish_rebuild(code: int, output: String) -> void:
	_rebuild_thread.wait_to_finish()
	_rebuild_thread = null
	print(output)
	if code != 0:
		$Title.text = "Échec de la reconstruction (voir le terminal)"
		return
	# Fresh copies of the scene, rig JSON, AnimationLibrary and textures.
	var scene := ResourceLoader.load(
		CHARACTER_SCENE_PATH, "", ResourceLoader.CACHE_MODE_REPLACE_DEEP
	) as PackedScene
	_visual.queue_free()
	_spawn_visual(scene)
	_manifest_mtime = FileAccess.get_modified_time(_manifest_path())
	$Title.text = _title_text()
	_start_live()
	print("HERO_REBUILD_RELOADED")


func _title_text() -> String:
	return "%s — Échap quitter · Espace pause · R reconstruire" % _animation


func _apply_static() -> void:
	if not _static:
		return
	var player := _visual.get_node("Rig/AnimationPlayer") as AnimationPlayer
	player.seek(0.0, true)
	player.pause()


func _manifest_path() -> String:
	var renderer := _visual.get_node("Renderer") as CutoutCharacterRenderer
	return ProjectSettings.globalize_path(renderer.manifest_path)


func _unhandled_input(event: InputEvent) -> void:
	if not _live or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key := (event as InputEventKey).keycode
	if key >= KEY_1 and key < KEY_1 + LIVE_ANIMATIONS.size():
		_animation = LIVE_ANIMATIONS[key - KEY_1]
		# Non-looping clips (jumps, draw) restart on each key press.
		_visual.play(_animation, true)
		_apply_static()
		$Title.text = _title_text()
	elif key == KEY_SPACE:
		var player := _visual.get_node("Rig/AnimationPlayer") as AnimationPlayer
		_static = player.is_playing()
		if _static:
			player.pause()
		else:
			player.play()
	elif key == KEY_E:
		if _visual.is_sword_drawn():
			_visual.begin_sword_sheath()
		else:
			_visual.begin_sword_draw()
	elif key == KEY_Q:
		_visual.toggle_weapon()
	elif key == KEY_R and _rebuild_thread == null:
		_start_rebuild()
	elif key == KEY_ESCAPE:
		get_tree().quit()


func _exit_tree() -> void:
	if _rebuild_thread != null:
		_rebuild_thread.wait_to_finish()
