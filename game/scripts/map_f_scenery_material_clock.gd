extends Node

## Scene-local material clock follows the game tree's pause state.
var materials: Array[ShaderMaterial] = []
var elapsed: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE

func _process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	elapsed += delta
	for material in materials:
		material.set_shader_parameter("travel_time", elapsed)
