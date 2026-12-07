class_name AxeBall
extends Ball
## "Tomahawk": a small throwing axe. Two collision shapes (handle + blade head),
## weighted toward the head, thrown with spin so it tumbles end over end.

## Overall size. At 0.72 the axe is ~24 px long, short enough that it can't
## bridge the 28 px gap between a wall and a pin and get stuck there.
@export var axe_scale: float = 0.72
@export var handle_color: Color = Color(0.58, 0.38, 0.2)
## How quickly the spin fades (lower = spins longer).
@export var spin_damp: float = 0.3

# Geometry at scale 1, head pointing up (-Y). The blade sticks out to +X.
const HANDLE_TOP := Vector2(0, -8)
const HANDLE_BOTTOM := Vector2(0, 14)
const HANDLE_RADIUS := 2.2
const HEAD := [Vector2(-3, -14), Vector2(7, -17), Vector2(11, -10), Vector2(7, -3), Vector2(-3, -6)]
const BALANCE := Vector2(2.5, -7)  # center of mass, toward the head


func _ready() -> void:
	super._ready()
	center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = BALANCE * axe_scale
	angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	angular_damp = spin_damp


func _build_collision() -> void:
	var s := axe_scale
	var handle := CapsuleShape2D.new()
	handle.radius = HANDLE_RADIUS * s
	handle.height = (HANDLE_BOTTOM.y - HANDLE_TOP.y) * s + HANDLE_RADIUS * 2.0 * s
	$CollisionShape2D.shape = handle
	$CollisionShape2D.position = (HANDLE_TOP + HANDLE_BOTTOM) * 0.5 * s

	var head := ConvexPolygonShape2D.new()
	head.points = _scaled_head()
	var head_col := CollisionShape2D.new()
	head_col.name = "HeadShape"
	head_col.shape = head
	add_child(head_col)


func _scaled_head() -> PackedVector2Array:
	var pts := PackedVector2Array()
	for p in HEAD:
		pts.append(p * axe_scale)
	return pts


func _draw() -> void:
	var s := axe_scale
	# Handle.
	draw_line(HANDLE_TOP * s, HANDLE_BOTTOM * s, handle_color.darkened(0.4), HANDLE_RADIUS * 2.6 * s, true)
	draw_line(HANDLE_TOP * s, HANDLE_BOTTOM * s, handle_color, HANDLE_RADIUS * 1.6 * s, true)
	# Head.
	var head := _scaled_head()
	draw_colored_polygon(head, color.darkened(0.25))
	# Bright cutting edge along the blade (points 1 -> 2 -> 3).
	draw_polyline(PackedVector2Array([head[1], head[2], head[3]]), Color(1, 1, 1, 0.9), 1.6 * s + 0.5, true)
	# Collar where head meets handle.
	draw_circle(Vector2(0, -7) * s, 2.6 * s, handle_color.darkened(0.5), true, -1.0, true)
