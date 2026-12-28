class_name SceneChangeInteraction
extends Interactable
## Moves the player to another scene, e.g. the fishing gear on the terrace
## takes Bapak to the lake.

## The scene to load when the player interacts.
@export_file("*.tscn") var target_scene: String = ""


func can_interact(_interactor: Node3D) -> bool:
	return not target_scene.is_empty() and ResourceLoader.exists(target_scene)


func _on_start(_interactor: Node3D) -> void:
	# Deferred, so the current frame (and the interaction UI) can finish first.
	get_tree().change_scene_to_file.call_deferred(target_scene)
