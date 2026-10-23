extends SceneTree

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const PLAYER_SCRIPT := preload("res://scripts/player/player.gd")
const NATIVE_CUTOUT_RIG := preload("res://scripts/player/native_cutout_rig.gd")
const PLAYER_EQUIPMENT_VISUAL_CONTROLLER := preload(
	"res://scripts/player/player_equipment_visual_controller.gd"
)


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
	var equipment_visual_controller := visual.get_node_or_null(
		"PlayerEquipmentVisualController"
	) as PLAYER_EQUIPMENT_VISUAL_CONTROLLER
	if equipment_visual_controller == null:
		_fail("Le controleur visuel d'equipement du joueur est absent.", 106)
		return
	var rig := visual.get_node("Rig") as NATIVE_CUTOUT_RIG
	var renderer := visual.get_node("Renderer") as CutoutCharacterRenderer
	var bow_controller := visual.get_node(
		"Rig/Hips/Spine/BowEquipment"
	) as BowEquipmentController
	if not rig.is_valid():
		_fail("Rig natif de production invalide : %s" % rig.load_errors, 60)
		return
	if not rig.uses_native_animation_player():
		_fail("La production n’utilise pas AnimationPlayer.", 76)
		return
	var animation_player := rig.animation_player()
	var weapon_animation_player := rig.get_node_or_null(
		"WeaponAnimationPlayer",
	) as AnimationPlayer
	if (
		not animation_player.has_animation(&"idle")
		or not animation_player.has_animation(&"draw_sword")
		or not animation_player.has_animation(&"jump_idle")
		or not animation_player.has_animation(&"jump_run")
		or not animation_player.has_animation(&"run_level1")
	):
		_fail("AnimationLibrary de production incomplète.", 77)
		return
	if (
		weapon_animation_player == null
		or not weapon_animation_player.has_animation(&"draw_sword")
	):
		_fail("AnimationPlayer d'arme absent ou incomplet.", 94)
		return
	var expected_track_count := 30
	if (
		animation_player.get_animation(&"idle").get_track_count()
			!= expected_track_count
		or animation_player.get_animation(&"jump_idle").get_track_count()
			!= expected_track_count
		or animation_player.get_animation(&"jump_run").get_track_count()
			!= expected_track_count
		or animation_player.get_animation(&"run_level1").get_track_count()
			!= expected_track_count
	):
		_fail("Les animations natives ne couvrent pas tous les os.", 80)
		return
	if animation_player.get_animation(&"draw_sword").get_track_count() != 12:
		_fail("La transition d'arme doit contenir 12 pistes partielles.", 95)
		return

	player.set_physics_process(false)
	rig.play("idle", true)
	rig.set_animation_speed(0.1)
	await _wait_process_frames(3)
	var slow_position := animation_player.current_animation_position
	if slow_position <= 0.0:
		_fail("L’animation native n’avance pas à vitesse 0.1.", 81)
		return
	rig.set_animation_speed(0.0)
	await process_frame
	var paused_position := animation_player.current_animation_position
	await _wait_process_frames(3)
	if not is_equal_approx(
		animation_player.current_animation_position,
		paused_position,
	):
		_fail("L’animation native ne se met pas en pause.", 82)
		return
	rig.set_animation_speed(0.1)
	await _wait_process_frames(3)
	if animation_player.current_animation_position <= paused_position:
		_fail("L’animation native ne reprend pas après la pause.", 83)
		return
	animation_player.seek(0.375, true)
	var spine := rig.get_node("Hips/Spine") as Bone2D
	if is_zero_approx(spine.position.y):
		_fail("La pose intermédiaire native n’a pas été appliquée.", 84)
		return
	rig.set_animation_speed(1.0)
	rig.play("idle", true)
	player.set_physics_process(true)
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
	if (
		bow_controller == null
	):
		_fail(
			"Controleur d'equipement de l'arc introuvable.",
			88,
		)
		return
	var bow_sprite := bow_controller.get_node_or_null("BowSprite") as Sprite2D
	if bow_sprite == null or bow_controller.z_index != 0:
		_fail("Arc absent du Spine ou couche incorrecte.", 89)
		return
	if visual.current_animation() != "idle":
		_fail("La production ne démarre pas en idle.", 62)
		return
	if player.get_locomotion_state() != PLAYER_SCRIPT.LocomotionState.IDLE:
		_fail("L'etat de locomotion initial n'est pas IDLE.", 106)
		return
	if player.get_action_state() != PLAYER_SCRIPT.ActionState.NONE:
		_fail("L'etat d'action initial n'est pas NONE.", 107)
		return
	if player.can_enter_locomotion_state(PLAYER_SCRIPT.LocomotionState.SLIDE):
		_fail("SLIDE doit rester reserve et inaccessible.", 108)
		return

	player.set_physics_process(true)
	var waist_sword := rig.get_node_or_null("Hips/WaistSword") as Sprite2D
	var hand_sword := rig.get_node_or_null(
		"Hips/Spine/ArmFrontUpper/ArmFrontFore/HandFront/HandSword",
	) as Sprite2D
	if (
		waist_sword == null
		or hand_sword == null
		or not waist_sword.visible
		or hand_sword.visible
	):
		_fail("Initial sword state is invalid.", 90)
		return
	var equipment := visual.get_node(
		"PlayerEquipmentVisualController"
	) as PlayerEquipmentVisualController
	var near_fore := rig.get_node_or_null(
		"Hips/Spine/ArmFrontUpper/ArmFrontFore/POSE_ArmNearFore",
	) as Sprite2D
	var near_hand := rig.get_node_or_null(
		"Hips/Spine/ArmFrontUpper/ArmFrontFore/HandFront/POSE_HandNear",
	) as Sprite2D
	if (
		near_fore == null
		or near_hand == null
		or equipment.sword_in_hand_z() <= near_fore.z_index
		or near_hand.z_index <= equipment.sword_in_hand_z()
		or waist_sword.z_index != equipment.sword_behind_near_arm_z()
	):
		_fail("Sword layers do not wrap the near arm and hand.", 89)
		return

	Input.action_press("draw_sword")
	await physics_frame
	Input.action_release("draw_sword")
	await _wait_process_frames(2)
	if (
		visual.current_animation() != "idle"
		or rig.current_animation() != "idle"
		or not visual.is_sword_drawing()
		or weapon_animation_player.assigned_animation != "draw_sword"
		or waist_sword.visible
		or not hand_sword.visible
	):
		_fail("draw_sword input did not start the transition.", 91)
		return
	if (
		player.get_action_state()
		!= PLAYER_SCRIPT.ActionState.EQUIPMENT_TRANSITION
	):
		_fail("La transition d'epee n'active pas l'etat d'equipement.", 109)
		return
	weapon_animation_player.advance(0.03)
	await process_frame
	if hand_sword.z_index != equipment.sword_in_hand_z():
		_fail("Sword depth did not move in front of the near arm.", 92)
		return
	weapon_animation_player.advance(2.0)
	await _wait_physics_frames(2)
	if (
		visual.is_sword_drawing()
		or not visual.is_sword_drawn()
		or visual.current_animation() != "idle"
		or not hand_sword.visible
		or hand_sword.z_index != equipment.sword_in_hand_z()
	):
		_fail("Sword draw did not finish on the armed idle.", 93)
		return
	if player.get_action_state() != PLAYER_SCRIPT.ActionState.NONE:
		_fail("L'etat d'action ne revient pas a NONE apres l'epee.", 110)
		return

	Input.action_press("draw_sword")
	await physics_frame
	Input.action_release("draw_sword")
	await process_frame
	if (
		not visual.is_sword_drawing()
		or weapon_animation_player.get_playing_speed() >= 0.0
		or waist_sword.visible
		or not hand_sword.visible
		or hand_sword.z_index != equipment.sword_in_hand_z()
	):
		_fail("Le second appui sur E ne lance pas le rangement.", 96)
		return
	weapon_animation_player.advance(2.0)
	await process_frame
	if (
		visual.is_sword_drawing()
		or visual.is_sword_drawn()
		or not waist_sword.visible
		or hand_sword.visible
		or hand_sword.z_index != equipment.sword_behind_near_arm_z()
	):
		_fail("L'epee ne revient pas a la ceinture apres le rangement.", 97)
		return
	visual.equipment_blocking_animations = PackedStringArray(["idle"])
	if visual.toggle_weapon() or visual.toggle_sword():
		_fail("Une animation bloquante autorise un changement d'equipement.", 99)
		return
	visual.equipment_blocking_animations = PackedStringArray()

	if not visual.toggle_weapon() or not bow_controller.is_transitioning():
		_fail("Le degaine de l'arc ne demarre pas.", 90)
		return
	var bow_animation_player := bow_controller.animation_player()
	if bow_animation_player == null or not bow_animation_player.has_animation(&"draw_bow"):
		_fail("AnimationPlayer d'arc absent ou incomplet.", 98)
		return
	bow_animation_player.advance(bow_controller.transition_duration)
	if not bow_controller.is_equipped():
		_fail("L'arc ne termine pas equipe apres le degaine.", 91)
		return
	if not visual.toggle_weapon() or not bow_controller.is_transitioning():
		_fail("Le rangement de l'arc ne demarre pas.", 92)
		return
	bow_animation_player.advance(bow_controller.transition_duration)
	if bow_controller.is_equipped():
		_fail("L'arc ne termine pas range dans le dos.", 93)
		return

	var start_x := player.position.x
	Input.action_press("move_right")
	Input.action_press("toggle_weapon")
	await physics_frame
	Input.action_release("toggle_weapon")
	await _wait_physics_frames(2)
	if (
		player.position.x <= start_x
		or player.get_locomotion_state() != PLAYER_SCRIPT.LocomotionState.RUN
		or (
			player.get_action_state()
			!= PLAYER_SCRIPT.ActionState.EQUIPMENT_TRANSITION
		)
		or visual.current_animation() != "run_level1"
		or rig.current_animation() != "run_level1"
		or not bow_controller.is_transitioning()
		or bow_animation_player.assigned_animation != "draw_bow"
	):
		_fail("Le degaine de l'arc ne se superpose pas a la course.", 100)
		return
	bow_animation_player.advance(bow_controller.transition_duration)
	await process_frame
	if not visual.toggle_weapon():
		_fail("La demande de rangement de l'arc en course est refusee.", 101)
		return
	if not bow_controller.is_transitioning() or visual.current_animation() != "run_level1":
		_fail(
			"Le rangement de l'arc ne se superpose pas a la course "
			+ "(equipped=%s transitioning=%s base=%s)."
			% [
				bow_controller.is_equipped(),
				bow_controller.is_transitioning(),
				visual.current_animation(),
			],
			101,
		)
		return
	bow_animation_player.advance(bow_controller.transition_duration)

	Input.action_press("draw_sword")
	await physics_frame
	Input.action_release("draw_sword")
	await _wait_physics_frames(2)
	if player.position.x <= start_x or visual.scale.x <= 0.0:
		_fail("Le déplacement vers la droite ou l’orientation a échoué.", 63)
		return
	if (
		visual.current_animation() != "run_level1"
		or rig.current_animation() != "run_level1"
		or not visual.is_sword_drawing()
		or weapon_animation_player.assigned_animation != "draw_sword"
	):
		_fail("Le déplacement au sol n’a pas activé run_level1.", 64)
		return
	var expected_run_speed := (
		float(player.get("forward_speed"))
		/ maxf(float(player.get("run_reference_speed")), 1.0)
	)
	if not is_equal_approx(rig.animation_speed, expected_run_speed):
		_fail(
			"La cadence de course n’est pas synchronisée : %.3f != %.3f."
			% [rig.animation_speed, expected_run_speed],
			88,
		)
		return
	weapon_animation_player.advance(2.0)
	await process_frame
	Input.action_release("move_right")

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
	if player.get_locomotion_state() != PLAYER_SCRIPT.LocomotionState.JUMP:
		_fail("Le saut idle n'active pas l'etat JUMP.", 111)
		return
	if rig.current_animation() != "jump_idle":
		_fail("AnimationPlayer n’a pas activé jump_idle.", 78)
		return
	if not is_equal_approx(rig.animation_speed, 1.0):
		_fail("Le saut idle n’a pas restauré la cadence normale.", 74)
		return
	var hips := rig.get_node("Hips") as Bone2D
	if rig.apply_authored_root_translation or not is_zero_approx(hips.position.y):
		_fail("La trajectoire physique et la translation du rig se cumulent.", 73)
		return

	# Equipment inputs remain available in the air and keep the jump as the
	# locomotion/base animation.
	if not visual.toggle_sword():
		_fail("La demande de rangement de l'epee en saut est refusee.", 102)
		return
	if not visual.is_sword_drawing() or visual.current_animation() != "jump_idle":
		_fail("Le rangement de l'epee ne se superpose pas au saut.", 102)
		return
	weapon_animation_player.advance(2.0)
	await process_frame
	if not visual.toggle_weapon():
		_fail("La demande de degaine de l'arc en saut est refusee.", 103)
		return
	if not bow_controller.is_transitioning() or visual.current_animation() != "jump_idle":
		_fail("Le degaine de l'arc ne se superpose pas au saut.", 103)
		return
	bow_animation_player.advance(bow_controller.transition_duration)
	if not visual.toggle_sword():
		_fail("Le changement arc-vers-epee est refuse pendant le saut.", 104)
		return
	if (
		not visual.is_sword_drawing()
		or not bow_controller.is_transitioning()
		or not bow_controller.is_equipped()
		or visual.current_animation() != "jump_idle"
	):
		_fail("Le changement arc-vers-epee n'est pas simultane.", 104)
		return
	weapon_animation_player.advance(2.0)
	bow_animation_player.advance(bow_controller.transition_duration)
	await process_frame
	if not visual.is_sword_drawn() or bow_controller.is_equipped():
		_fail("L'arc et l'epee restent degaines simultanement.", 105)
		return

	await _wait_until_grounded(player, 90)
	if not player.is_on_floor():
		_fail("Le joueur n’a pas retrouvé le sol après jump_idle.", 69)
		return
	if visual.current_animation() != "idle":
		_fail("Le joueur n’est pas revenu en idle après l’atterrissage.", 70)
		return
	if player.get_locomotion_state() != PLAYER_SCRIPT.LocomotionState.IDLE:
		_fail("L'atterrissage ne restaure pas l'etat IDLE.", 112)
		return
	if rig.current_animation() != "idle":
		_fail("AnimationPlayer n’est pas revenu en idle.", 79)
		return
	if not is_equal_approx(rig.animation_speed, 1.0):
		_fail("L’atterrissage n’a pas conservé la cadence normale.", 75)
		return

	var before_left := player.position.x
	Input.action_press("move_left")
	await _wait_physics_frames(6)
	Input.action_release("move_left")
	if player.position.x >= before_left or visual.scale.x >= 0.0:
		_fail("Le déplacement vers la gauche ou l’orientation a échoué.", 67)
		return
	if visual.current_animation() != "run_level1":
		_fail("Le déplacement vers la gauche n’a pas joué run_level1.", 68)
		return
	if player.get_locomotion_state() != PLAYER_SCRIPT.LocomotionState.RUN:
		_fail("Le deplacement au sol n'active pas l'etat RUN.", 113)
		return

	Input.action_press("move_right")
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	await _wait_physics_frames(3)
	if player.velocity.y >= 0.0:
		_fail("Le saut avec élan n’a pas décollé.", 71)
		return
	if visual.current_animation() != "jump_run":
		_fail("Le saut avec élan n’a pas activé jump_run.", 72)
		return
	if player.get_locomotion_state() != PLAYER_SCRIPT.LocomotionState.JUMP:
		_fail("Le saut avec elan n'active pas l'etat JUMP.", 114)
		return
	if rig.current_animation() != "jump_run":
		_fail("AnimationPlayer n’a pas activé jump_run.", 85)
		return
	if not is_equal_approx(rig.animation_speed, 1.0):
		_fail("jump_run n’a pas restauré la cadence normale.", 89)
		return
	Input.action_release("move_right")
	await _wait_until_grounded(player, 90)
	if not player.is_on_floor():
		_fail("Le joueur n’a pas retrouvé le sol après jump_run.", 86)
		return
	if visual.current_animation() != "idle":
		_fail("Le joueur n’est pas revenu en idle après jump_run.", 87)
		return

	# A fall that was not initiated by a jump keeps the legacy idle-in-air
	# behaviour until a dedicated authored fall state exists.
	Input.action_press("move_right")
	await _wait_physics_frames(2)
	if player.get_locomotion_state() != PLAYER_SCRIPT.LocomotionState.RUN:
		_fail("La preparation de la chute n'active pas RUN.", 115)
		return
	player.position.x = 600.0
	Input.action_release("move_right")
	await _wait_physics_frames(2)
	if (
		player.is_on_floor()
		or player.get_locomotion_state() != PLAYER_SCRIPT.LocomotionState.IDLE
		or visual.current_animation() != "idle"
	):
		_fail("Une chute hors saut ne conserve pas le comportement idle.", 116)
		return

	print(
		(
			"BTGAME_PRODUCTION_IDLE_OK "
			+ "parts=%d/%d bow_toggle=Q draw_sword=E movement=left_right "
			+ "jump_idle=true "
			+ (
				"run_level1=true running_jump=jump_run "
				+ "landing=idle playback=AnimationPlayer"
			)
		)
		% [renderer.part_count, renderer.expected_part_count]
	)
	player.free()
	floor_body.free()
	quit(0)


func _wait_physics_frames(count: int) -> void:
	for _index in count:
		await physics_frame


func _wait_process_frames(count: int) -> void:
	for _index in count:
		await process_frame


func _wait_until_grounded(player: CharacterBody2D, max_frames: int) -> void:
	for _index in max_frames:
		if player.is_on_floor():
			return
		await physics_frame


func _fail(message: String, code: int) -> void:
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("jump")
	Input.action_release("draw_sword")
	Input.action_release("toggle_weapon")
	push_error(message)
	quit(code)
