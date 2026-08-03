extends SceneTree

const CHARACTER_SCENE := preload("res://scenes/player/character_visual.tscn")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var failures: PackedStringArray = []
	var visual := CHARACTER_SCENE.instantiate() as CharacterVisual
	root.add_child(visual)
	await process_frame

	var controller := visual.get_node_or_null(
		"Rig/Hips/Spine/BowEquipment"
	) as BowEquipmentController
	var held_bow: Sprite2D = null
	if controller != null:
		held_bow = controller.get_node_or_null("BowSprite") as Sprite2D
	var back_bow := visual.get_node_or_null(
		"Rig/Hips/Spine/EQUIPMENT_BowBack"
	) as Sprite2D
	if controller == null:
		failures.append("Contrôleur d’équipement introuvable.")
	else:
		if controller.is_equipped() or controller.is_transitioning():
			failures.append("L’arc ne démarre pas rangé.")
		if held_bow == null or back_bow == null:
			failures.append("Les deux représentations de l’arc sont requises.")
		elif held_bow.visible or not back_bow.visible:
			failures.append("Au repos, seul l’arc dans le dos doit être visible.")
		if not controller.toggle():
			failures.append("Le dégainé ne démarre pas.")
		var bow_animation_player := controller.animation_player()
		if bow_animation_player == null or not bow_animation_player.has_animation(&"draw_bow"):
			failures.append("AnimationPlayer d'arc ou animation draw_bow absent.")
		else:
			bow_animation_player.advance(controller.transition_duration * 0.47)
		if held_bow != null and back_bow != null:
			if held_bow.visible or not back_bow.visible:
				failures.append("L’arc quitte le dos avant que la main ne l’attrape.")
		if bow_animation_player != null:
			bow_animation_player.advance(controller.transition_duration * 0.02)
		if held_bow != null and back_bow != null:
			if not held_bow.visible or back_bow.visible:
				failures.append("L’arc du dos reste visible une fois saisi.")
		if bow_animation_player != null:
			bow_animation_player.advance(controller.transition_duration * 0.51)
		if not controller.is_equipped() or controller.is_transitioning():
			failures.append("Le dégainé ne termine pas équipé.")
		if held_bow != null and back_bow != null:
			if not held_bow.visible or back_bow.visible:
				failures.append("Une fois équipé, seul l’arc en main doit être visible.")
		if not controller.toggle():
			failures.append("Le rangement ne démarre pas.")
		if bow_animation_player != null:
			bow_animation_player.advance(controller.transition_duration)
		if controller.is_equipped() or controller.is_transitioning():
			failures.append("Le rangement ne termine pas au dos.")
		if held_bow != null and back_bow != null:
			if held_bow.visible or not back_bow.visible:
				failures.append("Après rangement, seul l’arc dans le dos doit être visible.")

	if not InputMap.has_action("toggle_weapon"):
		failures.append("Action toggle_weapon absente de l’InputMap.")
	else:
		var has_q := false
		for event in InputMap.action_get_events("toggle_weapon"):
			if event is InputEventKey and (event as InputEventKey).keycode == KEY_Q:
				has_q = true
		if not has_q:
			failures.append("L’action toggle_weapon n’est pas liée à Q.")

	if failures.is_empty():
		print(
			"BTGAME_BOW_EQUIPMENT_OK "
			+ "input=Q transition=0.2s states=stowed,equipped"
		)
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)
