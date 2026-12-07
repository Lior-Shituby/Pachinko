@tool
class_name BallType
extends Resource
## One entry in the launcher's arsenal: a named ball the player can pick with
## the number keys. Remove an entry from Launcher -> Arsenal to drop that ball.

enum Icon { ROUND, SQUARE, AXE, RUBBER, BOMB, SPLIT }

@export var display_name: String = "Classic"
## The ball scene this type fires.
@export var scene: PackedScene
## Color for the HUD icon and the ball loaded in the launcher.
@export var color: Color = Color(1.0, 0.82, 0.35)
@export var icon: Icon = Icon.ROUND
@export_multiline var description: String = ""
## Limited balls must be bought in the shop; each shot uses one up. Classic is unlimited.
@export var limited: bool = true
## Shop price in points.
@export var price: int = 0
## How many the shop offers per visit (0 = unlimited).
@export var stock_per_visit: int = 3


## Draws this type's small icon on any canvas item (HUD chip, launcher base).
func draw_icon(canvas: CanvasItem, center: Vector2, size: float) -> void:
	var dark := color.darkened(0.45)
	match icon:
		Icon.ROUND:
			canvas.draw_circle(center, size, dark, true, -1.0, true)
			canvas.draw_circle(center, size * 0.8, color, true, -1.0, true)
		Icon.SQUARE:
			var s := size * 0.85
			canvas.draw_rect(Rect2(center - Vector2(s, s), Vector2(s, s) * 2.0), dark)
			canvas.draw_rect(Rect2(center - Vector2(s, s) * 0.75, Vector2(s, s) * 1.5), color)
		Icon.AXE:
			var handle := Color(0.6, 0.4, 0.22)
			canvas.draw_line(center + Vector2(-size * 0.6, size), center + Vector2(size * 0.3, -size * 0.7), handle, maxf(size * 0.3, 1.5), true)
			var head := PackedVector2Array([
				center + Vector2(-size * 0.1, -size * 1.0),
				center + Vector2(size * 0.9, -size * 0.6),
				center + Vector2(size * 0.7, size * 0.2),
				center + Vector2(size * 0.1, -size * 0.2),
			])
			canvas.draw_colored_polygon(head, color)
		Icon.RUBBER:
			canvas.draw_circle(center, size, dark, true, -1.0, true)
			canvas.draw_circle(center, size * 0.8, color, true, -1.0, true)
			canvas.draw_arc(center, size * 0.45, 0.0, TAU, 16, Color(1, 1, 1, 0.85), maxf(size * 0.2, 1.0), true)
		Icon.BOMB:
			canvas.draw_circle(center, size, Color(0.12, 0.1, 0.14), true, -1.0, true)
			canvas.draw_line(center + Vector2(size * 0.4, -size * 0.8), center + Vector2(size * 0.8, -size * 1.2), Color(0.8, 0.7, 0.5), maxf(size * 0.18, 1.0))
			canvas.draw_circle(center + Vector2(size * 0.85, -size * 1.25), size * 0.28, color, true, -1.0, true)
		Icon.SPLIT:
			var r := size * 0.5
			canvas.draw_circle(center + Vector2(0, -r), r, color, true, -1.0, true)
			canvas.draw_circle(center + Vector2(-r * 1.05, r * 0.7), r, color, true, -1.0, true)
			canvas.draw_circle(center + Vector2(r * 1.05, r * 0.7), r, color, true, -1.0, true)
