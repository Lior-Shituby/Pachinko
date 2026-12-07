@tool
class_name DiceInfo
extends RefCounted
## Shared dice look: rarity colors/names and how to draw a die face.
##   d20 = Legendary (orange), d12 = Epic (purple), d6 = Rare (blue)

const SIDES := [6, 12, 20]


static func color(sides: int) -> Color:
	match sides:
		20:
			return Color(1.0, 0.55, 0.12)  # Legendary
		12:
			return Color(0.72, 0.32, 1.0)  # Epic
		6:
			return Color(0.25, 0.62, 1.0)  # Rare
	return Color.WHITE


static func rarity(sides: int) -> String:
	match sides:
		20:
			return "LEGENDARY"
		12:
			return "EPIC"
		6:
			return "RARE"
	return ""


## Outline of a die face: d6 square, d12 pentagon, d20 triangle. r = corner radius.
static func face_points(sides: int, r: float, center: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var n := 4 if sides == 6 else (5 if sides == 12 else 3)
	var start := -PI * 0.25 if n == 4 else -PI * 0.5
	var pts := PackedVector2Array()
	for i in n:
		pts.append(center + Vector2.from_angle(start + TAU * i / n) * r)
	return pts


## Draws a die face with its value (pips on a d6, a number otherwise).
static func draw_die(canvas: CanvasItem, center: Vector2, r: float, sides: int, value: int, col: Color) -> void:
	canvas.draw_colored_polygon(face_points(sides, r * 1.1, center), col.darkened(0.55))
	canvas.draw_colored_polygon(face_points(sides, r, center), col)
	canvas.draw_colored_polygon(face_points(sides, r * 0.78, center + Vector2(-r * 0.05, -r * 0.05)), col.lightened(0.25))
	var ink := Color(0.08, 0.04, 0.12)
	if sides == 6:
		for p in _pips(clampi(value, 1, 6)):
			canvas.draw_circle(center + p * r * 0.42, maxf(r * 0.11, 1.2), ink, true, -1.0, true)
		return
	var font := ThemeDB.fallback_font
	var size := maxi(int(r * (0.55 if sides == 12 else 0.5)), 6)
	var text := str(value)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := center + Vector2(-w * 0.5, size * 0.35 + (r * 0.12 if sides == 20 else 0.0))
	canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)


## Pip layout for d6 values, in units where the face spans -1..1.
static func _pips(value: int) -> Array:
	var c := Vector2.ZERO
	var tl := Vector2(-1, -1)
	var tr := Vector2(1, -1)
	var bl := Vector2(-1, 1)
	var br := Vector2(1, 1)
	var ml := Vector2(-1, 0)
	var mr := Vector2(1, 0)
	match value:
		1:
			return [c]
		2:
			return [tl, br]
		3:
			return [tl, c, br]
		4:
			return [tl, tr, bl, br]
		5:
			return [tl, tr, c, bl, br]
	return [tl, tr, ml, mr, bl, br]
