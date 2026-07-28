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
	var rig := visual.get_node("Rig") as KeyframedCutoutRig
	var renderer := visual.get_node("Renderer") as CutoutCharacterRenderer
	if not rig.is_valid():
		_fail("Rig idle de production invalide : %s" % rig.load_errors, 60)
		return
	if (
		not renderer.is_valid()
		or renderer.part_count != renderer.expected_part_count
	):
		_fail(
			"Renderer de production invalide : parts=%d/%d errors=%s"
			% [
				renderer.part_count,
				renderer.expected_part_count,
				renderer.load_errors,
			],
			61,
		)
		return
	if visual.current_animation() != "idle":
		_fail("La production ne démarre pas en idle.", 62)
		return

	var start_x := player.position.x
	Input.action_press("move_right")
	await _wait_physics_frames(8)
	Input.action_release("move_right")
	if player.position.x <= start_x or visual.scale.x <= 0.0:
		_fail("Le déplacement vers la droite ou l’orientation a échoué.", 63)
		return
	if visual.current_animation() != "idle":
		_fail("Le déplacement a quitté la pose idle.", 64)
		return

	var animation_speed_before_jump := 0.37
	rig.set_animation_speed(animation_speed_before_jump)
	var jump_start_y := player.position.y
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	await _wait_physics_frames(3)
	if player.position.y >= jump_start_y or player.velocity.y >= 0.0:
		_fail("Le saut n’a pas décollé.", 65)
		return
	if visual.current_animation() != "jump_idle":
		_fail("Le saut idle n’a pas activé jump_idle.", 66)
		return
	if not is_equal_approx(rig.animation_speed, animation_speed_before_jump):
		_fail("Le saut idle a modifié la vitesse d’animation.", 74)
		return
	var hips := rig.get_node("Hips") as Bone2D
	if rig.apply_authored_root_translation or not is_zero_approx(hips.position.y):
		_fail("La trajectoire physique et la translation du rig se cumulent.", 73)
		return

	await _wait_until_grounded(player, 90)
	if not player.is_on_floor():
		_fail("Le joueur n’a pas retrouvé le sol après jump_idle.", 69)
		return
	if visual.current_animation() != "idle":
		_fail("Le joueur n’est pas revenu en idle après l’atterrissage.", 70)
		return
	if not is_equal_approx(rig.animation_speed, animation_speed_before_jump):
		_fail("L’atterrissage a modifié la vitesse d’animation.", 75)
		return

	var before_left := player.position.x
	Input.action_press("move_left")
	await _wait_physics_frames(6)
	Input.action_release("move_left")
	if player.position.x >= before_left or visual.scale.x >= 0.0:
		_fail("Le déplacement vers la gauche ou l’orientation a échoué.", 67)
		return
	if visual.current_animation() != "idle":
		_fail("Le déplacement vers la gauche a quitté la pose idle.", 68)
		return

	Input.action_press("move_right")
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	await _wait_physics_frames(3)
	if player.velocity.y >= 0.0:
		_fail("Le saut avec élan n’a pas décollé.", 71)
		return
	if visual.current_animation() != "idle":
		_fail("Le saut avec élan a activé jump_idle.", 72)
		return
	Input.action_release("move_right")

	print(
		"BTGAME_PRODUCTION_IDLE_OK "
		+ "parts=%d/%d movement=left_right jump_idle=true running_jump=idle landing=idle"
		% [renderer.part_count, renderer.expected_part_count]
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
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("jump")
	push_error(message)
	quit(code)
