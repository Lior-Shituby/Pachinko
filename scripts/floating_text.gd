class_name FloatingText
extends Node2D
## Text that pops in, floats up and fades out (e.g. "+100", "-50 HP").
## Frees itself when done.

@export var text: String = "+10"
@export var color: Color = Color(1, 0.95, 0.75)
@export var font_size: int = 26
## How far it floats up (px).
@export var rise: float = 70.0
@export var duration: float = 0.9
## Seconds to wait before appearing (to stack lines one after another).
@export var delay: float = 0.0

var _t: float = 0.0
var _start: Vector2


func _ready() -> void:
	_start = position
	z_index = 50
	visible = delay <= 0.0
	scale = Vector2(0.6, 0.6)


func _process(delta: float) -> void:
	if delay > 0.0:
		delay -= delta
		if delay <= 0.0:
			visible = true
		return
	_t += delta
	if _t >= duration:
		queue_free()
		return
	var k := _t / duration
	position = _start + Vector2(0.0, -rise * (1.0 - pow(1.0 - k, 3.0)))  # ease out
	# Pop: 0.6 -> 1.15 -> 1.0 in the first 20%.
	var pop := 0.6 + 0.55 * (k / 0.1) if k < 0.1 else (1.15 - 0.15 * ((k - 0.1) / 0.1) if k < 0.2 else 1.0)
	scale = Vector2(pop, pop)
	modulate.a = 1.0 if k < 0.6 else 1.0 - (k - 0.6) / 0.4


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := Vector2(-width * 0.5, font_size * 0.35)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, maxi(font_size / 4, 3), Color(0.05, 0.03, 0.1))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
