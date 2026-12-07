class_name ArsenalBar
extends Control
## HUD strip showing the ball arsenal: one chip per type (key number + icon),
## the selected one highlighted, and its name underneath.

@export var chip_size: Vector2 = Vector2(42, 22)
@export var chip_gap: float = 6.0
@export var selected_border: Color = Color(1, 1, 1, 0.95)
@export var idle_fill: Color = Color(0.08, 0.06, 0.16, 0.75)

var _types: Array = []
var _selected: int = 0


func set_arsenal(types: Array, selected: int) -> void:
	_types = types
	_selected = selected
	queue_redraw()


func _draw() -> void:
	if _types.is_empty():
		return
	var font := ThemeDB.fallback_font
	var total := _types.size() * chip_size.x + (_types.size() - 1) * chip_gap
	var x := (size.x - total) * 0.5
	for i in _types.size():
		var type: BallType = _types[i]
		var rect := Rect2(Vector2(x, 0.0), chip_size)
		var chosen := i == _selected
		var fill := Color(type.color, 0.35) if chosen else idle_fill
		draw_rect(rect, fill)
		draw_rect(rect, selected_border if chosen else Color(type.color, 0.45), false, 2.0 if chosen else 1.0)
		var num_color := Color.WHITE if chosen else Color(0.75, 0.7, 0.9)
		draw_string(font, rect.position + Vector2(5.0, 16.0), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, num_color)
		type.draw_icon(self, rect.position + Vector2(chip_size.x - 13.0, chip_size.y * 0.5 + 1.0), 6.0)
		if type.limited:
			var count := GameManager.get_owned(type)
			draw_string(font, rect.position + Vector2(chip_size.x - 21.0, chip_size.y - 2.0), "\u00D7%d" % count, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, 0.9))
			if count <= 0:
				# Out of stock: fade the whole chip to 35%.
				draw_rect(rect.grow(1.0), Color(0.05, 0.03, 0.1, 0.65))
		x += chip_size.x + chip_gap

	if _selected >= 0 and _selected < _types.size():
		var name_text: String = (_types[_selected] as BallType).display_name.to_upper()
		var pos := Vector2(0.0, chip_size.y + 17.0)
		draw_string_outline(font, pos, name_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, 5, Color(0.05, 0.03, 0.1))
		draw_string(font, pos, name_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, (_types[_selected] as BallType).color)
