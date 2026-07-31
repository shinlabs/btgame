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
	if controller == null:
		failures.append("Contrôleur d’équipement introuvable.")
	else:
		if controller.is_equipped() or controller.is_transitioning():
			failures.append("L’arc ne démarre pas rangé.")
		if not controller.toggle():
			failures.append("Le dégainé ne démarre pas.")
		controller._process(controller.transition_duration)
		if not controller.is_equipped() or controller.is_transitioning():
			failures.append("Le dégainé ne termine pas équipé.")
		if not controller.toggle():
			failures.append("Le rangement ne démarre pas.")
		controller._process(controller.transition_duration)
		if controller.is_equipped() or controller.is_transitioning():
			failures.append("Le rangement ne termine pas au dos.")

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
