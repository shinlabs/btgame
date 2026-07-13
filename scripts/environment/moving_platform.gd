extends AnimatableBody2D

@export var travel_distance: float = 200.0
@export var cycle_duration: float = 4.0

var _base_y: float
var _time: float = 0.0

func _ready() -> void:
	_base_y = position.y

func _physics_process(delta: float) -> void:
	_time += delta
	var t := sin(_time * TAU / cycle_duration) * 0.5 + 0.5
	position.y = _base_y - t * travel_distance
