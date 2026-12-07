class_name BlockBall
extends Ball
## "Block": a square. It must be allowed to rotate (Can Rotate on), otherwise a
## flat side landing on a pin top balances there.

## Side length. 14 px = about 20 px corner to corner, close to a Classic's 18 px.
@export var side: float = 14.0


func _build_collision() -> void:
	var rect := RectangleShape2D.new()
	rect.size = Vector2(side, side)
	$CollisionShape2D.shape = rect


func _draw() -> void:
	var h := side * 0.5
	draw_rect(Rect2(-h, -h, side, side), color.darkened(0.4))
	draw_rect(Rect2(-h + 2.0, -h + 2.0, side - 4.0, side - 4.0), color)
	draw_rect(Rect2(-h + 3.0, -h + 3.0, side * 0.3, side * 0.3), Color(1, 1, 1, 0.75))
