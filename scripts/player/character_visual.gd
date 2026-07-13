extends Node2D

# Placeholder seam: when swapping the stick-figure Skeleton2D rig below
# for a DragonBones (or any other) rig, reimplement this method's body only.
# Nothing outside character_visual.tscn should need to change.
func play(anim_name: String) -> void:
	$Skeleton2D.play(anim_name)

# direction > 0 faces right, direction < 0 faces left, 0 keeps current facing.
func face(direction: float) -> void:
	if direction > 0.0:
		scale.x = 1.0
	elif direction < 0.0:
		scale.x = -1.0
