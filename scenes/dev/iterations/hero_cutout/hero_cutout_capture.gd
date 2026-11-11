extends Node2D

## Captures the production CharacterVisual (native AnimationPlayer) so the
## hero cut-out can be reviewed frame by frame without running gameplay.
## Usage: godot --path . res://scenes/dev/iterations/hero_cutout/hero_cutout.tscn
##        -- --animation=idle --frames=6 [--out=user://hero]
## Add --live to keep the window open and loop the animation instead
## (keys 1-4 switch animation, Q toggles energy ball / energy sword, E attacks).
## Capture mode accepts --sword (energy sword deployed) and --fire (fires an
## energy ball just before capturing).
## Review overlays (upper-body clips not yet in the AnimationLibrary):
##   --overlay=res://…/<clip>.animation.json plays the clip's authored tracks on
##   top of --animation, spread over the captured frames; add
##   --overlay-progress=0.35 to capture one key pose instead.
## --zoom=2 changes the display scale (default 3) to fit large poses.
## Live mode uses the production upper-body clips (aim_energy, sword_slash)
## played by HeroArsenal; saving either clip's JSON rebuilds and reloads.
## The review overlays below only apply when the library lacks those clips.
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
var _live := false
var _sword := false
var _fire := false
var _static := false
var _overlay: Dictionary = {}
var _overlay_bones: Dictionary = {}
var _overlay_progress := -1.0
var _zoom := 3.0
const AIM_OVERLAY := "res://assets/characters/hero_v001/animations/aim_energy.animation.json"
const SLASH_OVERLAY := "res://assets/characters/hero_v001/animations/sword_slash.animation.json"
var _aim: Dictionary = {}
var _slash: Dictionary = {}
var _slash_time := -1.0
var _overlay_applied := false
var _overlay_mtime := 0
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
		elif argument == "--fire":
			_fire = true
		elif argument == "--sword":
			_sword = true
		elif argument == "--live":
			_live = true
		elif argument.begins_with("--overlay="):
			_overlay = _load_overlay(argument.trim_prefix("--overlay="))
		elif argument.begins_with("--overlay-progress="):
			_overlay_progress = float(argument.trim_prefix("--overlay-progress="))
		elif argument.begins_with("--zoom="):
			_zoom = float(argument.trim_prefix("--zoom="))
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
	_visual.scale = Vector2.ONE * _zoom
	var arsenal := _visual.get_arsenal()
	if arsenal != null:
		arsenal.energy_ball_fired.connect(add_child)


func _arsenal_ready() -> void:
	# HeroArsenal builds its blade one frame after the visual is ready.
	await get_tree().process_frame
	await get_tree().process_frame
	var arsenal := _visual.get_arsenal()
	if _sword and arsenal != null:
		arsenal.set_mode(HeroArsenal.Mode.SWORD, true)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1280, 720)), Color("101823"))
	draw_line(Vector2(300.0, 640.0), Vector2(980.0, 640.0), Color("587087"), 2.0)
	# Player collision box (40×90 world units at CharacterVisual scale 0.5).
	var box := Vector2(40.0, 90.0) * 2.0 * _zoom
	draw_rect(Rect2(640.0 - box.x / 2.0, 640.0 - box.y, box.x, box.y), Color(1, 0.3, 0.3, 0.5), false, 2.0)


func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	await _arsenal_ready()
	if _fire and _visual.get_arsenal() != null:
		_visual.get_arsenal().attack()
		await get_tree().create_timer(0.12).timeout
	_visual.play(_animation, true)
	var player := _visual.get_node("Rig/AnimationPlayer") as AnimationPlayer
	# Captures show the clip itself, not the blend from the previous one.
	player.play(_animation, 0.0)
	var length := player.current_animation_length
	player.pause()
	for index in range(_frames):
		player.seek(length * float(index) / float(maxi(_frames, 1)), true)
		if not _overlay.is_empty():
			var progress := _overlay_progress
			if progress < 0.0:
				progress = float(index) / float(maxi(_frames - 1, 1))
			_apply_overlay(progress)
		await RenderingServer.frame_post_draw
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		var path := "%s/%s_%02d.png" % [_out_dir, _animation, index]
		image.save_png(path)
		print("HERO_CAPTURE ", ProjectSettings.globalize_path(path))
	get_tree().quit()


func _load_overlay(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		print("HERO_OVERLAY_INVALID ", path)
		return {}
	var overlay := parsed as Dictionary
	var rig: Variant = JSON.parse_string(
		FileAccess.get_file_as_string("res://%s" % String(overlay.get("rig", "")))
	)
	for definition in (rig as Dictionary).get("bones", []):
		_overlay_bones[String(definition["name"])] = NodePath(
			"Rig/%s" % String(definition["godot_bone"])
		)
	return overlay


## Same sampling as build_godot_animation_library.gd: smoothstep per segment,
## or cubic Hermite through the keys when the clip asks for "smooth".
func _apply_overlay(progress: float, overlay: Dictionary = _overlay) -> void:
	var tracks := overlay.get("tracks", {}) as Dictionary
	var smooth := String(overlay.get("interpolation", "")) == "smooth"
	for bone_name in tracks:
		var bone := _visual.get_node_or_null(_overlay_bones.get(bone_name, NodePath())) as Bone2D
		if bone == null:
			continue
		var keys := tracks[bone_name] as Array
		var sample := keys[0] as Dictionary
		var rotation := float(sample["rotation_degrees"])
		var translation := Vector2(sample["translation"][0], sample["translation"][1])
		for index in range(keys.size() - 1):
			var start := keys[index] as Dictionary
			var finish := keys[index + 1] as Dictionary
			if progress < float(start["time"]) or progress > float(finish["time"]):
				continue
			var span := float(finish["time"]) - float(start["time"])
			var weight := 0.0 if span <= 0.0 else (progress - float(start["time"])) / span
			if smooth:
				rotation = _hermite(keys, index, weight, func(k): return float(k["rotation_degrees"]))
				translation = _hermite(
					keys, index, weight,
					func(k): return Vector2(k["translation"][0], k["translation"][1])
				)
				break
			weight = weight * weight * (3.0 - 2.0 * weight)
			rotation = lerpf(float(start["rotation_degrees"]), float(finish["rotation_degrees"]), weight)
			translation = Vector2(start["translation"][0], start["translation"][1]).lerp(
				Vector2(finish["translation"][0], finish["translation"][1]), weight
			)
			break
		if progress >= float((keys.back() as Dictionary)["time"]):
			var last := keys.back() as Dictionary
			rotation = float(last["rotation_degrees"])
			translation = Vector2(last["translation"][0], last["translation"][1])
		bone.rotation = deg_to_rad(rotation)
		bone.position = bone.rest.get_origin() + translation


func _hermite(keys: Array, index: int, weight: float, value: Callable) -> Variant:
	var times := keys.map(func(k): return float(k["time"]))
	var tangent := func(i: int) -> Variant:
		if i <= 0 or i >= keys.size() - 1:
			return value.call(keys[i]) * 0.0
		return (value.call(keys[i + 1]) - value.call(keys[i - 1])) / (times[i + 1] - times[i - 1])
	var span: float = times[index + 1] - times[index]
	var w2 := weight * weight
	var w3 := w2 * weight
	return (
		value.call(keys[index]) * (2.0 * w3 - 3.0 * w2 + 1.0)
		+ tangent.call(index) * (span * (w3 - 2.0 * w2 + weight))
		+ value.call(keys[index + 1]) * (-2.0 * w3 + 3.0 * w2)
		+ tangent.call(index + 1) * (span * (w3 - w2))
	)


const LIVE_ANIMATIONS := ["idle", "run_level1", "jump_idle", "jump_run"]


## Runs after the AnimationPlayer (higher process_priority) so the review
## overlays win over the locomotion clip's arm tracks.
func _apply_live_overlays(delta: float) -> void:
	var arsenal := _visual.get_arsenal() if _visual != null else null
	if arsenal == null or _aim.is_empty() or _uses_production_clips():
		return
	var player := _visual.get_node("Rig/AnimationPlayer") as AnimationPlayer
	var speed := 0.0 if _static and not player.is_playing() else 1.0
	if _slash_time >= 0.0:
		_slash_time += delta * speed
		var duration := float(_slash.get("duration_seconds", 0.45))
		if _slash_time >= duration:
			_slash_time = -1.0
		else:
			_apply_overlay(_slash_time / duration, _slash)
			_overlay_applied = true
			return
	if arsenal.mode() == HeroArsenal.Mode.ENERGY:
		_apply_overlay(0.0, _aim)
		_overlay_applied = true
	elif _overlay_applied:
		# A paused AnimationPlayer would not restore the guard arm by itself.
		_overlay_applied = false
		player.seek(player.current_animation_position, true)


func _uses_production_clips() -> bool:
	var upper := _visual.get_node_or_null("Rig/UpperBodyAnimationPlayer") as AnimationPlayer
	return upper != null and upper.has_animation(&"aim_energy")


func _start_live() -> void:
	process_priority = 100
	if _aim.is_empty():
		_aim = _load_overlay(AIM_OVERLAY)
		_slash = _load_overlay(SLASH_OVERLAY)
	$Title.text = _title_text()
	await _arsenal_ready()
	_visual.play(_animation, true)
	_apply_static()
	_manifest_mtime = FileAccess.get_modified_time(_manifest_path())
	_joints_mtime = FileAccess.get_modified_time(JOINTS_PATH)


func _process(delta: float) -> void:
	if _live:
		_apply_live_overlays(delta)
	if not _live:
		return
	_watch_elapsed += delta
	if _watch_elapsed < 0.3:
		return
	_watch_elapsed = 0.0
	if _rebuild_thread != null:
		return
	var overlay_mtime := maxi(
		FileAccess.get_modified_time(AIM_OVERLAY),
		FileAccess.get_modified_time(SLASH_OVERLAY),
	)
	if overlay_mtime != _overlay_mtime:
		var first_check := _overlay_mtime == 0
		_overlay_mtime = overlay_mtime
		if not first_check:
			_start_rebuild()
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
	print("HERO_REBUILD_START (joints.json ou pose modifiés)")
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
	var arsenal := _visual.get_arsenal() if _visual != null else null
	var weapon := ""
	if arsenal != null and not arsenal.is_valid():
		weapon = " · ⚠ armes absentes (section weapons de joints.json ?)"
	elif arsenal != null:
		weapon = " · %s (Q changer, E attaquer)" % (
			"épée" if arsenal.mode() == HeroArsenal.Mode.SWORD else "boule"
		)
	return "%s%s — Échap quitter · Espace pause · R reconstruire" % [_animation, weapon]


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
		# Non-looping clips (jumps) restart on each key press.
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
	elif key == KEY_Q and _visual.get_arsenal() != null:
		_visual.get_arsenal().toggle_mode()
		$Title.text = _title_text()
	elif key == KEY_E and _visual.get_arsenal() != null:
		var arsenal := _visual.get_arsenal()
		if (
			arsenal.attack()
			and arsenal.mode() == HeroArsenal.Mode.SWORD
			and not _uses_production_clips()
		):
			_slash_time = 0.0
	elif key == KEY_R and _rebuild_thread == null:
		_start_rebuild()
	elif key == KEY_ESCAPE:
		get_tree().quit()


func _exit_tree() -> void:
	if _rebuild_thread != null:
		_rebuild_thread.wait_to_finish()
