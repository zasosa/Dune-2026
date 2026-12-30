class_name Shadows
extends CanvasGroup
## The shadows of all units. They are drawn solid into one layer which is then made half transparent,
## so where two shadows meet it does not get darker.

var game: Game
var _sheet := Node2D.new()


func _ready() -> void:
	z_index = -60
	self_modulate = Color(1, 1, 1, 0.5)
	add_child(_sheet)
	_sheet.draw.connect(func():
		for u in game.unit_views:
			game.unit_views[u].draw_shadow(_sheet))


func _process(_dt: float) -> void:
	_sheet.queue_redraw()
