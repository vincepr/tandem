extends Control
## A picture that moves: asks to be drawn again every frame.


func _process(_dt: float) -> void:
	queue_redraw()
