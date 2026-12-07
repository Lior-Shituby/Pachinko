@tool
class_name PocketRow
extends Node2D
## One row of pockets + the dividers between them. Board builds these and
## slides them along the bottom like a track when the pocket layout changes.

var _dividers: Array[Dictionary] = []  # {from, to, thickness}
var _divider_color: Color = Color.WHITE


## Adds a rounded divider bar (with collision) from -> to, in row coordinates.
func add_divider(from: Vector2, to: Vector2, thickness: float, material: PhysicsMaterial, color: Color) -> void:
	var shape := CapsuleShape2D.new()
	shape.radius = thickness * 0.5
	shape.height = from.distance_to(to) + thickness
	var body := StaticBody2D.new()
	body.position = (from + to) * 0.5
	body.rotation = (to - from).angle() - PI * 0.5
	body.collision_layer = 1
	body.collision_mask = 0
	body.physics_material_override = material
	var col := CollisionShape2D.new()
	col.shape = shape
	body.add_child(col)
	add_child(body)
	_dividers.append({"from": from, "to": to, "thickness": thickness})
	_divider_color = color
	queue_redraw()


func get_pockets() -> Array[Pocket]:
	var list: Array[Pocket] = []
	for child in get_children():
		if child is Pocket:
			list.append(child)
	return list


func _draw() -> void:
	for d in _dividers:
		var a: Vector2 = d.from
		var b: Vector2 = d.to
		var th: float = d.thickness
		draw_line(a, b, _divider_color, th, true)
		draw_circle(a, th * 0.5, _divider_color, true, -1.0, true)
		draw_circle(b, th * 0.5, _divider_color, true, -1.0, true)
