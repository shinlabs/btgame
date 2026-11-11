extends SceneTree

## Keeps the hero's feet on top of the ground line after retargeting.
## The approved keyframes were authored on the stickman: on the hero, a planted
## foot that is still tilted toe-down (push-off) digs into the floor. For every
## sampled frame and each leg whose shoe goes below the floor, this:
## 1. rotates the foot back toward flat, only as much as needed;
## 2. if the shoe is still too low, raises the ankle with a two-bone IK on the
##    thigh/shin (hip fixed, knee keeps bending the same way);
## 3. as a last resort lifts the whole body through a position track on the Rig.
## Corrected rotations are written into the hero AnimationLibrary only; the
## shared animation JSON files stay untouched. Corrected bones are listed in the
## animation's `ground_contact_bones` metadata for the fidelity validator.
##
## Usage: godot --headless --path . --script res://scripts/pipeline/apply_hero_ground_contact.gd
##        [-- --measure-only]

const SCENE_PATH := "res://scenes/player/character_visual.tscn"
const LIBRARY_PATH := (
	"res://assets/generated/characters/hero_v001/combat/hero_v001.animation_library.tres"
)
const LEGS := [
	{
		"upper": "Hips/LegFrontUpper",
		"lower": "Hips/LegFrontUpper/LegFrontLower",
		"foot": "Hips/LegFrontUpper/LegFrontLower/FootFront",
		"sprite": "Hips/LegFrontUpper/LegFrontLower/FootFront/POSE_FootNear",
	},
	{
		"upper": "Hips/LegBackUpper",
		"lower": "Hips/LegBackUpper/LegBackLower",
		"foot": "Hips/LegBackUpper/LegBackLower/FootBack",
		"sprite": "Hips/LegBackUpper/LegBackLower/FootBack/POSE_FootFar",
	},
]
# Library paths are relative to the AnimationPlayer root, i.e. the Rig itself.
const RIG_TRACK := NodePath(".:position")
## Every locomotion clip gets a (possibly flat) lift track so switching clips
## never leaves the body lifted.
const GROUNDED_ANIMATIONS := ["idle", "jump_idle", "jump_run", "run_level1"]
## Clips where both feet stand on the floor: a shoe hovering above it is
## planted by extending the leg (the other clips only fix feet below it).
const PLANTED_ANIMATIONS := ["idle"]
const GROUND_Y := 0.0
const FLATTEN_STEPS := 32
const TOLERANCE := 0.05

var _visual: Node2D
var _rig: Node2D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var measure_only := "--measure-only" in OS.get_cmdline_user_args()
	var scene := ResourceLoader.load(
		SCENE_PATH, "", ResourceLoader.CACHE_MODE_REPLACE_DEEP
	) as PackedScene
	_visual = scene.instantiate() as Node2D
	root.add_child(_visual)
	await process_frame
	await process_frame

	_rig = _visual.get_node("Rig") as Node2D
	var player := _rig.get_node("AnimationPlayer") as AnimationPlayer
	var library := player.get_animation_library(&"")
	var rig_base := _rig.position
	var legs: Array[Dictionary] = []
	for definition in LEGS:
		var leg := {}
		for key in ["upper", "lower", "foot"]:
			leg[key] = _rig.get_node(NodePath(definition[key])) as Bone2D
			leg[key + "_path"] = NodePath("%s:rotation" % definition[key])
		var sprite := _rig.get_node_or_null(NodePath(definition["sprite"])) as Sprite2D
		if sprite == null:
			push_error("Pied introuvable : %s" % definition["sprite"])
			quit(70)
			return
		leg["sprite"] = sprite
		leg["rect"] = Rect2(sprite.texture.get_image().get_used_rect())
		legs.append(leg)

	for animation_name in GROUNDED_ANIMATIONS:
		if not library.has_animation(animation_name):
			continue
		var animation := library.get_animation(animation_name)
		if animation.has_meta("ground_contact_bones"):
			push_error(
				"%s est déjà corrigée : régénérer la bibliothèque d’abord." % animation_name
			)
			quit(72)
			return
		_rig.position = rig_base

		var step := animation.step if animation.step > 0.0 else 1.0 / 24.0
		var frame_count := ceili(animation.length / step)
		var lifts := PackedFloat32Array()
		var corrections: Array[Dictionary] = []
		var worst_before := 0.0
		var worst_after := 0.0
		player.play(animation_name, 0.0)
		for frame in range(frame_count + 1):
			var time := minf(frame * step, animation.length)
			player.seek(time, true)
			var lift := 0.0
			var planted: bool = animation_name in PLANTED_ANIMATIONS
			for leg in legs:
				var before := _penetration(leg)
				worst_before = maxf(worst_before, before)
				if before > TOLERANCE:
					_flatten_foot(leg)
					_raise_ankle(leg, _penetration(leg))
				elif planted and before < -TOLERANCE:
					# Negative amount: lowers the ankle onto the floor.
					_raise_ankle(leg, before)
				else:
					continue
				lift = maxf(lift, _penetration(leg))
				corrections.append({
					"time": time,
					"leg": leg,
					"upper": (leg["upper"] as Bone2D).rotation,
					"lower": (leg["lower"] as Bone2D).rotation,
					"foot": (leg["foot"] as Bone2D).rotation,
				})
			lift = maxf(lift, 0.0)
			lifts.append(lift)
			worst_after = maxf(worst_after, lift)
		print(
			(
				"BTGAME_GROUND_CONTACT animation=%s penetration_before=%.2f "
				+ "body_lift_after=%.2f corrected_frames=%d"
			)
			% [animation_name, worst_before, worst_after, corrections.size()]
		)
		if measure_only:
			continue

		var corrected_bones := PackedStringArray()
		for correction in corrections:
			var leg := correction["leg"] as Dictionary
			for key in ["upper", "lower", "foot"]:
				var track := animation.find_track(leg[key + "_path"], Animation.TYPE_VALUE)
				var key_index := -1
				if track != -1:
					key_index = animation.track_find_key(
						track, correction["time"], Animation.FIND_MODE_APPROX
					)
				if key_index == -1:
					push_error(
						"Clé introuvable : %s @ %.3f"
						% [leg[key + "_path"], correction["time"]]
					)
					quit(73)
					return
				animation.track_set_key_value(track, key_index, correction[key])
				var bone_path := String(leg[key + "_path"]).get_slice(":", 0)
				if not corrected_bones.has(bone_path):
					corrected_bones.append(bone_path)
		animation.set_meta("ground_contact_bones", corrected_bones)

		var lift_track := animation.add_track(Animation.TYPE_VALUE)
		animation.track_set_path(lift_track, RIG_TRACK)
		animation.track_set_interpolation_type(lift_track, Animation.INTERPOLATION_LINEAR)
		animation.track_set_interpolation_loop_wrap(
			lift_track, animation.loop_mode != Animation.LOOP_NONE
		)
		for frame in range(lifts.size()):
			var time := minf(frame * step, animation.length)
			animation.track_insert_key(
				lift_track, time, rig_base - Vector2(0.0, lifts[frame])
			)

	player.stop()
	if not measure_only:
		var error := ResourceSaver.save(
			library, LIBRARY_PATH, ResourceSaver.FLAG_BUNDLE_RESOURCES
		)
		if error != OK:
			push_error("Impossible d’enregistrer %s (code %d)." % [LIBRARY_PATH, error])
			quit(71)
			return
		print("BTGAME_GROUND_CONTACT_OK output=%s" % LIBRARY_PATH)
	_visual.free()
	quit(0)


## How far the shoe goes below the floor (CharacterVisual space, y down).
func _penetration(leg: Dictionary) -> float:
	var sprite := leg["sprite"] as Sprite2D
	var rect := leg["rect"] as Rect2
	var to_visual := _to_visual(sprite)
	var lowest := -INF
	for corner in [
		rect.position,
		rect.position + Vector2(rect.size.x, 0.0),
		rect.position + Vector2(0.0, rect.size.y),
		rect.end,
	]:
		# Sprite2D draws its texture at `offset` (centered = false).
		var point: Vector2 = to_visual * (sprite.offset + corner)
		lowest = maxf(lowest, point.y)
	return lowest - GROUND_Y


## Rotates the foot toward flat (as drawn in the art) until the shoe clears the
## floor; keeps the lowest-penetration angle if even flat is not enough.
func _flatten_foot(leg: Dictionary) -> void:
	var foot := leg["foot"] as Bone2D
	var start := foot.rotation
	var tilt := _global_angle(foot)
	var best_rotation := start
	var best_penetration := _penetration(leg)
	for index in range(1, FLATTEN_STEPS + 1):
		foot.rotation = start - tilt * float(index) / float(FLATTEN_STEPS)
		var penetration := _penetration(leg)
		if penetration < best_penetration:
			best_penetration = penetration
			best_rotation = foot.rotation
		if penetration <= TOLERANCE:
			break
	foot.rotation = best_rotation


## Two-bone IK: lifts the ankle by `amount` (lowers it when negative) with the
## hip fixed, keeping the knee
## bend direction and the foot's on-screen angle.
func _raise_ankle(leg: Dictionary, amount: float) -> void:
	if absf(amount) <= TOLERANCE:
		return
	var upper := leg["upper"] as Bone2D
	var lower := leg["lower"] as Bone2D
	var foot := leg["foot"] as Bone2D
	var hip := _point(upper)
	var knee := _point(lower)
	var ankle := _point(foot)
	var foot_angle := _global_angle(foot)
	var upper_length := hip.distance_to(knee)
	var lower_length := knee.distance_to(ankle)
	var target := ankle - Vector2(0.0, amount)
	var reach := clampf(
		hip.distance_to(target),
		absf(upper_length - lower_length) + 0.01,
		upper_length + lower_length - 0.01,
	)
	var bend := signf((knee - hip).cross(ankle - hip))
	if is_zero_approx(bend):
		bend = 1.0
	var cos_hip := clampf(
		(upper_length * upper_length + reach * reach - lower_length * lower_length)
			/ (2.0 * upper_length * reach),
		-1.0,
		1.0,
	)
	var hip_angle := (target - hip).angle() - bend * acos(cos_hip)
	var new_knee := hip + Vector2.from_angle(hip_angle) * upper_length
	upper.rotation += angle_difference((knee - hip).angle(), (new_knee - hip).angle())
	var current_shin := (_point(foot) - _point(lower)).angle()
	lower.rotation += angle_difference(current_shin, (target - new_knee).angle())
	foot.rotation += angle_difference(_global_angle(foot), foot_angle)


func _to_visual(node: Node2D) -> Transform2D:
	return _visual.get_global_transform().affine_inverse() * node.get_global_transform()


func _point(node: Node2D) -> Vector2:
	return _to_visual(node).origin


func _global_angle(node: Node2D) -> float:
	return _to_visual(node).get_rotation()
