class_name BlastEffect
extends Node2D
## A quick expanding ring + flash for an explosion. Frees itself when done.

@export var radius: float = 120.0
@export var duration: float = 0.35
@export var color: Color = Color(1.0, 0.6, 0.25)

var _t: float = 0.0


func _process(delta: float) -> void:
	_t += delta
	if _t >= duration:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := clampf(_t / duration, 0.0, 1.0)
	var r := radius * (0.25 + 0.75 * k)
	var fill := color
	fill.a = 0.35 * (1.0 - k)
	draw_circle(Vector2.ZERO, r, fill, true, -1.0, true)
	var ring := Color(1, 0.95, 0.8, 1.0 - k)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, ring, 4.0 * (1.0 - k) + 1.0, true)
