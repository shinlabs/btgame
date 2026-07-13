extends Node2D

# Placeholder seam: when swapping the stick-figure Skeleton2D rig below
# for a DragonBones (or any other) rig, reimplement this method's body only.
# Nothing outside character_visual.tscn should need to change.
func play(anim_name: String) -> void:
	$Skeleton2D.play(anim_name)
