extends Bone2D

## Bone2D normally infers its editor gizmo from a child bone. End-effectors have
## no child by design, so configure their gizmo explicitly before entering tree.

func _init() -> void:
	set_autocalculate_length_and_angle(false)
	set_length(1.0)
	set_bone_angle(0.0)
