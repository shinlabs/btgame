extends CharacterBody2D

@export var gravity: float = 1400.0
@export var collision_profile: CharacterCollisionProfile

@onready var _character_visual: CharacterVisual = $CharacterVisual
@onready var _collision_shape: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	if collision_profile == null or not collision_profile.apply_to(_collision_shape):
		push_error("Le profil de collision de l’ennemi est invalide.")
	_character_visual.play("idle")

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta
	else:
		velocity.y = 0.0
	velocity.x = 0.0
	move_and_slide()
