extends CanvasLayer
## Minimal debug HUD for foundation testing.


@onready var label: Label = $Margin/Label


func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if player == null:
		label.text = "GTA3-PILOT — no player"
		return
	var pos := player.global_position
	label.text = "GTA3-PILOT  |  pos (%.1f, %.1f, %.1f)  |  WASD move  |  mouse look  |  Esc free cursor" % [
		pos.x, pos.y, pos.z
	]
