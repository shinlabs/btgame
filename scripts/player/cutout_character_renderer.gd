class_name CutoutCharacterRenderer
extends Node2D

## Loads Inkscape-exported body-part textures and attaches each part to the
## existing native Skeleton2D. Gameplay and pose logic stay unchanged.

@export_file("*.json") var manifest_path: String = (
	"res://assets/characters/stickman_v001/stickman_v001.combat.character.json"
)
@export_node_path("Skeleton2D") var skeleton_path: NodePath = NodePath("../Rig")

var load_errors: PackedStringArray = []
var part_count: int = 0
var expected_part_count: int = 0
var _skeleton: Skeleton2D
var _parts: Array[Sprite2D] = []
var _parts_by_id: Dictionary = {}
var _parts_visible := true


func _ready() -> void:
	_skeleton = get_node_or_null(skeleton_path) as Skeleton2D
	if _skeleton == null:
		_record_error("Skeleton2D introuvable : %s" % skeleton_path)
		return
	_load_manifest()


func set_animation(_anim_name: String) -> void:
	# The art follows Bone2D transforms. Animation state remains owned by Rig.
	pass


func is_valid() -> bool:
	return (
		load_errors.is_empty()
		and expected_part_count > 0
		and part_count == expected_part_count
	)


## Re-reads the manifest and updates the existing sprites in place, so nodes
## held by other scripts (e.g. POSE_HandNear) stay valid. Dev tooling only.
func reload_manifest() -> bool:
	load_errors.clear()
	part_count = 0
	expected_part_count = 0
	_load_manifest()
	return is_valid()


func set_parts_visible(parts_visible: bool) -> void:
	_parts_visible = parts_visible
	for sprite in _parts:
		sprite.visible = parts_visible


func _load_manifest() -> void:
	if not FileAccess.file_exists(manifest_path):
		_record_error("Manifeste de personnage introuvable : %s" % manifest_path)
		return

	var file := FileAccess.open(manifest_path, FileAccess.READ)
	if file == null:
		_record_error("Impossible d’ouvrir le manifeste : %s" % manifest_path)
		return

	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		_record_error("JSON de personnage invalide : %s" % manifest_path)
		return

	var manifest := parsed as Dictionary
	var generated_root := "res://%s" % String(manifest.get("generated_root", ""))
	# Optional: high-resolution art is scaled uniformly into rig units and
	# sampled with mipmaps; Inkscape exports stay 1:1 without either key.
	var texture_scale := float(manifest.get("texture_scale", 1.0))
	var texture_filter_mode := (
		CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if String(manifest.get("texture_filter", "")) == "linear_mipmaps"
		else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	)
	var parts: Array = manifest.get("parts", [])
	expected_part_count = parts.size()
	for value in parts:
		if not value is Dictionary:
			_record_error("Entrée de pièce invalide dans %s" % manifest_path)
			continue
		_attach_part(
			generated_root,
			value as Dictionary,
			texture_scale,
			texture_filter_mode,
		)


func _attach_part(
	generated_root: String,
	part: Dictionary,
	texture_scale: float,
	texture_filter_mode: CanvasItem.TextureFilter,
) -> void:
	var part_id := String(part.get("id", ""))
	var bone_path := NodePath(String(part.get("bone", "")))
	var target := _skeleton.get_node_or_null(bone_path) as Bone2D
	if target == null:
		_record_error("%s : os introuvable %s" % [part_id, bone_path])
		return

	var texture_path := "%s/parts/%s" % [
		generated_root,
		String(part.get("file", "")),
	]
	var texture := load(texture_path) as Texture2D
	if texture == null:
		_record_error("%s : texture introuvable %s" % [part_id, texture_path])
		return

	var pivot: Array = part.get("pivot", [])
	if pivot.size() != 2:
		_record_error("%s : pivot invalide" % part_id)
		return

	var sprite := _parts_by_id.get(part_id) as Sprite2D
	if sprite == null:
		sprite = Sprite2D.new()
		sprite.name = part_id
		target.add_child(sprite)
		_parts.append(sprite)
		_parts_by_id[part_id] = sprite
	elif sprite.get_parent() != target:
		sprite.reparent(target, false)
	sprite.texture = texture
	sprite.centered = false
	sprite.offset = -Vector2(float(pivot[0]), float(pivot[1]))
	sprite.rotation = deg_to_rad(float(part.get("rotation_degrees", 0.0)))
	sprite.scale = Vector2.ONE * texture_scale
	sprite.texture_filter = texture_filter_mode
	sprite.z_as_relative = false
	sprite.z_index = int(part.get("z_index", 1))
	sprite.visible = _parts_visible
	part_count += 1


func _record_error(message: String) -> void:
	load_errors.append(message)
	push_error(message)
