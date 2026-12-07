class_name BombBall
extends Ball
## "Bomb": explodes on its Nth pin hit, pushing every nearby ball away.
## The bomb itself survives and keeps falling (every ball must reach the bottom).

## Emitted when the bomb goes off (for effects / sound later).
signal exploded(global_pos: Vector2)

@export_group("Explosion")
@export var hits_to_explode: int = 3
## Balls within this distance (px) get pushed.
@export var blast_radius: float = 240.0
## Push at the center (px/s of velocity change); fades to 0 at the edge.
@export var blast_strength: float = 650.0
@export var fuse_color: Color = Color(1.0, 0.45, 0.2)

var has_exploded: bool = false
## Balls pushed by the explosion (for tests / tuning).
var pushed_count: int = 0


func _on_pin_hit(count: int) -> void:
	queue_redraw()
	if not has_exploded and count >= hits_to_explode:
		has_exploded = true
		# Deferred: physics queries aren't allowed from inside a contact callback.
		_explode.call_deferred()


func _explode() -> void:
	if not is_inside_tree():
		return
	var circle := CircleShape2D.new()
	circle.radius = blast_radius
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = circle
	query.transform = Transform2D(0.0, global_position)
	query.collision_mask = 2  # balls
	query.exclude = [get_rid()]
	for hit in get_world_2d().direct_space_state.intersect_shape(query, 64):
		var other := hit.collider as RigidBody2D
		if other == null:
			continue
		var offset := other.global_position - global_position
		var dist := offset.length()
		var falloff := 1.0 - clampf(dist / blast_radius, 0.0, 1.0)
		var dir := offset / dist if dist > 0.5 else Vector2.UP.rotated(randf_range(-1.0, 1.0))
		other.apply_central_impulse(dir * blast_strength * falloff * other.mass)
		pushed_count += 1

	var fx := BlastEffect.new()
	fx.radius = blast_radius
	fx.top_level = true
	add_child(fx)
	fx.global_position = global_position
	exploded.emit(global_position)
	Sfx.play(get_node_or_null("BlastSound"), 0.08)
	queue_redraw()


func _draw() -> void:
	var body := Color(0.32, 0.3, 0.34) if has_exploded else Color(0.12, 0.1, 0.14)
	draw_circle(Vector2.ZERO, radius, body.darkened(0.3), true, -1.0, true)
	draw_circle(Vector2.ZERO, radius * 0.86, body, true, -1.0, true)
	draw_circle(Vector2(-radius * 0.32, -radius * 0.32), radius * 0.25, Color(1, 1, 1, 0.35), true, -1.0, true)
	if has_exploded:
		return
	# Fuse + spark.
	var tip := Vector2(radius * 0.55, -radius * 1.15)
	draw_line(Vector2(radius * 0.3, -radius * 0.75), tip, Color(0.8, 0.7, 0.5), 2.0)
	draw_circle(tip, 2.6, fuse_color, true, -1.0, true)
	# One red pip per hit left before it blows.
	var left := maxi(hits_to_explode - pin_hits, 0)
	for i in left:
		var x := (i - (left - 1) * 0.5) * radius * 0.5
		draw_circle(Vector2(x, radius * 0.25), radius * 0.16, Color(1.0, 0.3, 0.3), true, -1.0, true)
