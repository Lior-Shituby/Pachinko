class_name SplitterBall
extends Ball
## "Splitter": on its Nth pin hit it splits into several smaller balls.
## It becomes one of them; the Board spawns the rest (they cost no health).

@export_group("Split")
@export var hits_to_split: int = 2
## Total balls after the split (including this one).
@export var split_into: int = 3
## Angle between the pieces' directions.
@export var spread_degrees: float = 28.0
## Radius of each piece (this ball shrinks to it).
@export var piece_radius: float = 7.0
## Scene for the extra pieces.
@export var piece_scene: PackedScene

var has_split: bool = false


func _on_pin_hit(count: int) -> void:
	if not has_split and count >= hits_to_split:
		has_split = true
		# Deferred: shapes and new bodies shouldn't change inside a contact callback.
		_split.call_deferred()


func _split() -> void:
	if not is_inside_tree():
		return
	var vel := linear_velocity
	if vel.length() < 80.0:
		vel = Vector2(0.0, 80.0)
	# Fan the pieces out around the current direction: 0, +a, -a, +2a, -2a ...
	var velocities: Array = []
	for i in range(1, split_into):
		var step := ceili(i / 2.0)
		var sign_ := 1.0 if i % 2 == 1 else -1.0
		velocities.append(vel.rotated(deg_to_rad(spread_degrees) * step * sign_))
	spawn_group_requested.emit(self, piece_scene, global_position, velocities)
	Sfx.play(get_node_or_null("SplitSound"), 0.08)
	radius = piece_radius
	_build_collision()
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, color.darkened(0.4), true, -1.0, true)
	draw_circle(Vector2.ZERO, radius * 0.84, color, true, -1.0, true)
	if not has_split:
		# Three dots hint at the split.
		var r := radius * 0.22
		var d := radius * 0.42
		for a in [-PI * 0.5, PI / 6.0, PI * 5.0 / 6.0]:
			draw_circle(Vector2.from_angle(a) * d, r, Color(1, 1, 1, 0.85), true, -1.0, true)
	else:
		draw_circle(Vector2(-radius * 0.32, -radius * 0.32), radius * 0.3, Color(1, 1, 1, 0.8), true, -1.0, true)
