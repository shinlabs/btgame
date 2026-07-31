extends SceneTree

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")


func _initialize() -> void:
	_validate.call_deferred()


func _validate() -> void:
	var floor_body := StaticBody2D.new()
	var floor_collision := CollisionShape2D.new()
	var floor_shape := RectangleShape2D.new()
	floor_shape.size = Vector2(1000.0, 40.0)
	floor_collision.position = Vector2(0.0, 20.0)
	floor_collision.shape = floor_shape
	floor_body.add_child(floor_collision)
	root.add_child(floor_body)

	var player := PLAYER_SCENE.instantiate() as CharacterBody2D
	root.add_child(player)
	await _wait_physics_frames(4)

	var visual := player.get_node("CharacterVisual") as CharacterVisual
	var rig := visual.get_node("Rig") as NativeCutoutRig
	var forward_speed := float(player.get("forward_speed"))
	var reference_speed := maxf(
		float(player.get("run_reference_speed")),
		1.0,
	)

	Input.action_press("move_right", 1.0)
	await _wait_physics_frames(3)
	var expected_full_speed := forward_speed / reference_speed
	if visual.current_animation() != "run_level1":
		_fail("run_level1 n’est pas actif à pleine vitesse.", 90)
		return
	if not is_equal_approx(rig.animation_speed, expected_full_speed):
		_fail(
			"Cadence pleine vitesse incorrecte : %.3f != %.3f."
			% [rig.animation_speed, expected_full_speed],
			91,
		)
		return

	Input.action_press("move_right", 0.5)
	await _wait_physics_frames(3)
	var expected_half_speed := forward_speed * 0.5 / reference_speed
	if not is_equal_approx(rig.animation_speed, expected_half_speed):
		_fail(
			"Cadence demi-vitesse incorrecte : %.3f != %.3f."
			% [rig.animation_speed, expected_half_speed],
			92,
		)
		return

	Input.action_release("move_right")
	await _wait_physics_frames(2)
	if visual.current_animation() != "idle":
		_fail("L’arrêt n’a pas restauré idle.", 93)
		return
	if not is_equal_approx(rig.animation_speed, 1.0):
		_fail("L’arrêt n’a pas restauré la cadence normale.", 94)
		return

	var obstacle := StaticBody2D.new()
	var obstacle_collision := CollisionShape2D.new()
	var obstacle_shape := RectangleShape2D.new()
	obstacle_shape.size = Vector2(40.0, 90.0)
	obstacle_collision.position = Vector2(0.0, -45.0)
	obstacle_collision.shape = obstacle_shape
	obstacle.position = Vector2(player.position.x + 60.0, 0.0)
	obstacle.add_child(obstacle_collision)
	root.add_child(obstacle)

	Input.action_press("move_right")
	await _wait_physics_frames(20)
	var blocked_x := player.position.x
	await _wait_physics_frames(4)
	if absf(player.position.x - blocked_x) > 0.1:
		_fail("L’obstacle n’a pas bloqué le déplacement horizontal.", 101)
		return
	if visual.current_animation() != "run_level1":
		_fail("La collision a interrompu run_level1.", 102)
		return
	if not is_equal_approx(rig.animation_speed, expected_full_speed):
		_fail(
			"La collision a interrompu la cadence de course : %.3f != %.3f."
			% [rig.animation_speed, expected_full_speed],
			103,
		)
		return
	Input.action_release("move_right")
	await _wait_physics_frames(2)
	obstacle.free()

	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	await _wait_physics_frames(2)
	if visual.current_animation() != "jump_idle":
		_fail("Le saut sans élan n’a pas activé jump_idle.", 95)
		return
	if not is_equal_approx(rig.animation_speed, 1.0):
		_fail("Le saut n’a pas conservé la cadence normale.", 96)
		return

	await _wait_until_grounded(player, 90)
	if not player.is_on_floor():
		_fail("Le joueur n’a pas atterri après jump_idle.", 97)
		return

	Input.action_press("move_right")
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	await _wait_physics_frames(2)
	if visual.current_animation() != "jump_run":
		_fail("Le saut avec élan n’a pas activé jump_run.", 98)
		return
	if rig.current_animation() != "jump_run":
		_fail("AnimationPlayer n’a pas activé jump_run.", 99)
		return
	if not is_equal_approx(rig.animation_speed, 1.0):
		_fail("jump_run a hérité de la cadence de run_level1.", 100)
		return
	Input.action_release("move_right")

	print(
		(
			"BTGAME_RUN_SPEED_SYNC_OK full=%.3f half=%.3f "
			+ "blocked_run=%.3f idle=1.000 jump_idle=1.000 jump_run=1.000"
		)
		% [expected_full_speed, expected_half_speed, expected_full_speed]
	)
	player.free()
	floor_body.free()
	quit(0)


func _wait_physics_frames(count: int) -> void:
	for _index in count:
		await physics_frame


func _wait_until_grounded(player: CharacterBody2D, max_frames: int) -> void:
	for _index in max_frames:
		if player.is_on_floor():
			return
		await physics_frame


func _fail(message: String, code: int) -> void:
	Input.action_release("move_right")
	Input.action_release("jump")
	push_error(message)
	quit(code)
