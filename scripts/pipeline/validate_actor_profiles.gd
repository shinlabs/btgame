extends SceneTree

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const ENEMY_SCENE := preload("res://scenes/enemies/enemy.tscn")
const PLAYER_VISUAL_PATH := "res://scenes/player/character_visual.tscn"
const ENEMY_VISUAL_PATH := "res://scenes/enemies/enemy_visual.tscn"


func _initialize() -> void:
	_validate.call_deferred()


func _validate() -> void:
	var player := PLAYER_SCENE.instantiate() as CharacterBody2D
	var enemy := ENEMY_SCENE.instantiate() as CharacterBody2D
	root.add_child(player)
	root.add_child(enemy)
	await process_frame
	await process_frame

	var player_profile := player.get("collision_profile") as CharacterCollisionProfile
	var enemy_profile := enemy.get("collision_profile") as CharacterCollisionProfile
	if player_profile == null or enemy_profile == null:
		_fail("Un profil de collision joueur/ennemi est absent.", 70)
		return
	if player_profile == enemy_profile:
		_fail("Le joueur et l’ennemi partagent le même profil de collision.", 71)
		return
	if player_profile.resource_path == enemy_profile.resource_path:
		_fail("Les profils joueur/ennemi pointent vers la même ressource.", 72)
		return
	if not _collision_matches_profile(player, player_profile):
		_fail("La collision du joueur ne correspond pas à son profil.", 73)
		return
	if not _collision_matches_profile(enemy, enemy_profile):
		_fail("La collision de l’ennemi ne correspond pas à son profil.", 74)
		return

	var player_visual := player.get_node("CharacterVisual") as CharacterVisual
	var enemy_visual := enemy.get_node("CharacterVisual") as CharacterVisual
	if player_visual.scene_file_path != PLAYER_VISUAL_PATH:
		_fail("La scène visuelle du joueur n’est pas indépendante.", 75)
		return
	if enemy_visual.scene_file_path != ENEMY_VISUAL_PATH:
		_fail("La scène visuelle de l’ennemi n’est pas indépendante.", 76)
		return
	if player_visual.scene_file_path == enemy_visual.scene_file_path:
		_fail("Le joueur et l’ennemi partagent la même scène visuelle.", 77)
		return

	print(
		"BTGAME_ACTOR_PROFILES_OK "
		+ "player_visual=%s enemy_visual=%s collision_profiles=separate"
		% [player_visual.scene_file_path, enemy_visual.scene_file_path]
	)
	player.free()
	enemy.free()
	quit(0)


func _collision_matches_profile(
	body: CharacterBody2D,
	profile: CharacterCollisionProfile,
) -> bool:
	var collision_shape := body.get_node("CollisionShape2D") as CollisionShape2D
	if collision_shape == null:
		return false
	var rectangle := collision_shape.shape as RectangleShape2D
	return (
		rectangle != null
		and rectangle.size.is_equal_approx(profile.size)
		and collision_shape.position.is_equal_approx(profile.offset)
	)


func _fail(message: String, code: int) -> void:
	push_error(message)
	quit(code)
