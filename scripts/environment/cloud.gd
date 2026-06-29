extends Node2D

@export var drift_distance: float = 900.0
@export var duration: float = 12.0

func _ready() -> void:
	var tween := create_tween()
	tween.tween_property(self, "position:x", position.x + drift_distance, duration)
	tween.finished.connect(queue_free)
