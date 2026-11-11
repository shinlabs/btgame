extends SceneTree

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const PLAYER_SCRIPT := preload("res://scripts/player/player.gd")
const NATIVE_CUTOUT_RIG := preload("res://scripts/player/native_cutout_rig.gd")
## The prototype sword/bow equipment was replaced by HeroArsenal (energy ball /
## energy sword from the bionic wrist): these legacy nodes must stay gone.
const REMOVED_EQUIPMENT_NODES := [
	"PlayerEquipmentVisualController",
	"BowBackRenderer",
	"Rig/WeaponAnimationPlayer",
	"Rig/BowWeaponAnimationPlayer",
	"Rig/Hips/WaistSword",
	"Rig/Hips/Spine/BowEquipment",
	"Rig/Hips/Spine/ArmFrontUpper/ArmFrontFore/HandFront/HandSword",
]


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
	for node_path in REMOVED_EQUIPMENT_NODES:
		if visual.has_node(NodePath(node_path)):
			_fail("Equipement retire encore present : %s" % node_path, 117)
			return
	if InputMap.has_action("draw_sword"):
		_fail("L'ancienne action draw_sword est encore presente.", 118)
		return
	for binding in [["toggle_weapon", KEY_Q], ["attack", KEY_E]]:
		if not _action_uses_key(binding[0], binding[1]):
			_fail("L'action %s n'est pas liee a la bonne touche." % binding[0], 119)
			return
	var rig := visual.get_node("Rig") as NATIVE_CUTOUT_RIG
	var renderer := visual.get_node("Renderer") as CutoutCharacterRenderer
	if not rig.is_valid():
		_fail("Rig natif de production invalide : %s" % rig.load_errors, 60)
		return
	if not rig.uses_native_animation_player():
		_fail("La production n’utilise pas AnimationPlayer.", 76)
		return
	var animation_player := rig.animation_player()
	if (
		not animation_player.has_animation(&"idle")
		or not animation_player.has_animation(&"jump_idle")
		or not animation_player.has_animation(&"jump_run")
		or not animation_player.has_animation(&"run_level1")
	):
		_fail("AnimationLibrary de production incomplète.", 77)
		return
	# 15 bones × (position, rotation); the hero adds one ground-contact track
	# on the Rig itself (scripts/pipeline/apply_hero_ground_contact.gd).
	var expected_bone_track_count := 30
	for clip in [&"idle", &"jump_idle", &"jump_run", &"run_level1"]:
		var clip_animation := animation_player.get_animation(clip)
		var bone_tracks := clip_animation.get_track_count()
		if clip_animation.find_track(NodePath(".:position"), Animation.TYPE_VALUE) != -1:
			bone_tracks -= 1
		if bone_tracks != expected_bone_track_count:
			_fail("Les animations natives ne couvrent pas tous les os.", 80)
			return
	if (
		animation_player.get_animation(&"run_level1").find_track(
			NodePath(".:position"), Animation.TYPE_VALUE
		) == -1
	):
		_fail("La course n'a pas de correction de contact au sol.", 81)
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

	if not await _validate_arsenal(player, visual):
		return

	player.set_physics_process(true)
	var start_x := player.position.x
	Input.action_press("move_right")
	await _wait_physics_frames(3)
	if player.position.x <= start_x or visual.scale.x <= 0.0:
		_fail("Le déplacement vers la droite ou l’orientation a échoué.", 63)
		return
	if (
		visual.current_animation() != "run_level1"
		or rig.current_animation() != "run_level1"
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
			+ "parts=%d/%d weapons=energy_ball,energy_sword toggle=Q attack=E "
			+ "movement=left_right "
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


func _validate_arsenal(player: CharacterBody2D, visual: CharacterVisual) -> bool:
	var arsenal := visual.get_arsenal()
	if arsenal == null or not arsenal.is_valid():
		_fail(
			"Arsenal du heros absent ou invalide : %s"
			% (arsenal.load_errors if arsenal != null else "absent"),
			120,
		)
		return false
	var sword := arsenal.sword_sprite()
	var hand := sword.get_parent().get_node_or_null(^"POSE_HandNear") as Sprite2D
	if (
		arsenal.mode() != HeroArsenal.Mode.ENERGY
		or sword.visible
		or hand == null
		or sword.z_index <= hand.z_index
	):
		_fail("L'arsenal doit demarrer en mode boule, lame rentree devant le poing.", 121)
		return false
	var upper_body := visual.get_node_or_null(
		^"Rig/UpperBodyAnimationPlayer"
	) as AnimationPlayer
	if (
		upper_body == null
		or not upper_body.is_playing()
		or upper_body.current_animation != &"aim_energy"
	):
		_fail("Le mode boule ne tend pas le bras (aim_energy).", 128)
		return false

	# Energy mode: E fires one ball into the level, then cools down.
	var balls_before := _energy_balls().size()
	Input.action_press("attack")
	await physics_frame
	Input.action_release("attack")
	await _wait_physics_frames(3)
	var balls := _energy_balls()
	if balls.size() != balls_before + 1:
		_fail("E en mode boule ne tire pas exactement une boule.", 122)
		return false
	var ball := balls.back() as EnergyBall
	var fired_x := ball.global_position.x
	await _wait_physics_frames(3)
	if ball.shooter != player or ball.global_position.x <= fired_x:
		_fail("La boule ne part pas vers l'avant depuis le joueur.", 123)
		return false
	if arsenal.attack():
		_fail("Le tir ignore le temps de recharge.", 124)
		return false

	# Q deploys the energy sword; E then strikes instead of firing.
	Input.action_press("toggle_weapon")
	await physics_frame
	Input.action_release("toggle_weapon")
	await create_timer(0.3).timeout
	if (
		arsenal.mode() != HeroArsenal.Mode.SWORD
		or not sword.visible
		or sword.scale.y <= 0.0
	):
		_fail("Q ne deploie pas l'epee d'energie.", 125)
		return false
	if upper_body.is_playing():
		_fail("Le mode epee garde le bras tendu au lieu de la garde.", 129)
		return false
	var balls_in_sword_mode := _energy_balls().size()
	var struck := [false]
	arsenal.sword_strike_started.connect(func() -> void: struck[0] = true, CONNECT_ONE_SHOT)
	Input.action_press("attack")
	await physics_frame
	Input.action_release("attack")
	await physics_frame
	if not struck[0] or _energy_balls().size() > balls_in_sword_mode:
		_fail("E en mode epee doit frapper sans tirer.", 126)
		return false
	if upper_body.current_animation != &"sword_slash":
		_fail("E en mode epee ne joue pas sword_slash.", 130)
		return false
	await create_timer(upper_body.current_animation_length + 0.1).timeout
	if upper_body.is_playing():
		_fail("Le bras ne revient pas en garde apres le coup d'epee.", 131)
		return false

	# Q again retracts the blade: back to energy mode, no neutral state.
	Input.action_press("toggle_weapon")
	await physics_frame
	Input.action_release("toggle_weapon")
	await create_timer(0.3).timeout
	if (
		arsenal.mode() != HeroArsenal.Mode.ENERGY
		or sword.visible
		or upper_body.current_animation != &"aim_energy"
	):
		_fail("Le second Q ne revient pas en mode boule bras tendu.", 127)
		return false
	return true


func _energy_balls() -> Array[Node]:
	var balls: Array[Node] = []
	for child in root.get_children():
		if child is EnergyBall and not child.is_queued_for_deletion():
			balls.append(child)
	return balls


func _action_uses_key(action: StringName, key: Key) -> bool:
	if not InputMap.has_action(action):
		return false
	for event in InputMap.action_get_events(action):
		var key_event := event as InputEventKey
		if key_event != null and (
			key_event.keycode == key or key_event.physical_keycode == key
		):
			return true
	return false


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
	Input.action_release("attack")
	Input.action_release("toggle_weapon")
	push_error(message)
	quit(code)
