extends SceneTree

const GLB_PATH := "res://generated/pipeline_smoke.glb"


func _initialize() -> void:
    var imported_resource: Resource = load(GLB_PATH)

    if imported_resource == null:
        push_error("Impossible de charger le GLB : %s" % GLB_PATH)
        quit(31)
        return

    if not imported_resource is PackedScene:
        push_error("Le GLB chargé n'est pas une PackedScene.")
        quit(32)
        return

    var instance := (imported_resource as PackedScene).instantiate()

    if instance == null:
        push_error("Impossible d'instancier la PackedScene.")
        quit(33)
        return

    var node_count := _count_nodes(instance)
    print("BTGAME_GODOT_SMOKE_OK nodes=%d resource=%s" % [node_count, GLB_PATH])

    instance.free()
    quit(0)


func _count_nodes(root: Node) -> int:
    var count := 1
    for child in root.get_children():
        count += _count_nodes(child)
    return count
