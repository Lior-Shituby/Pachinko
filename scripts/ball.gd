class_name Ball
extends RigidBody2D
## A pachinko ball (the "Classic"). Sets up its own physics material and
## continuous collision, nudges itself if it gets stuck, frees itself if it
## leaves the board, and counts the pins it hits.
##
## Special balls extend this script and override the hooks:
##   _build_collision()  - the collision shape(s)
##   _on_pin_hit(count)  - react to the Nth distinct pin hit
##   _draw()             - the look

## Ask the Board to spawn extra balls next to this one (e.g. a Splitter).
## The new balls and the source never collide with each other.
signal spawn_group_requested(source: Ball, scene: PackedScene, global_pos: Vector2, velocities: Array)

@export var radius: float = 9.0
@export var color: Color = Color(1.0, 0.82, 0.35)
## Optional ring drawn on the ball (alpha 0 = none).
@export var accent_color: Color = Color(0, 0, 0, 0)

@export_group("Physics")
## Godot ADDS this to the peg's / wall's bounce (capped at 1). 0.25 + 0.25 = 0.5 total.
@export_range(0.0, 1.0, 0.01) var bounce: float = 0.25
@export_range(0.0, 1.0, 0.01) var friction: float = 0.1
## Let the body rotate. Needed for non-round shapes, so they tip off pins.
@export var can_rotate: bool = false
## Spin (rad/s) given at launch, in the direction the ball is thrown. 0 = none.
@export var launch_spin: float = 0.0

@export_group("Stuck failsafe")
## If the ball stays within this many pixels of one spot, it counts as "barely moving"
## (this also catches a ball buzzing in place on top of a peg).
@export var stuck_distance: float = 6.0
## Seconds of barely moving before a nudge.
@export var stuck_time: float = 3.0
## Size of the random nudge (px/s of velocity change).
@export var nudge_strength: float = 160.0

@export_group("Sound")
## Random pitch spread for the hit sound (0.15 = 0.85x to 1.15x).
@export var hit_pitch_variation: float = 0.15
## Hits slower than this (px/s) are quiet; faster ones get louder up to full volume.
@export var hit_loud_speed: float = 600.0

@export_group("Cleanup")
## How far outside the board (px) a ball may go before it is freed.
@export var kill_margin: float = 60.0

## Board area in global coordinates. Set by Board.spawn_ball().
var bounds: Rect2 = Rect2()
## Distinct pin hits so far.
var pin_hits: int = 0
## Times the stuck failsafe had to nudge this ball (for tests / tuning).
var nudges: int = 0

var _still_time: float = 0.0
var _still_anchor: Vector2 = Vector2.INF
var _last_pin: Node = null
var _last_pin_frame: int = -100000
var _last_sound_frame: int = -100000

@onready var _hit_sound: AudioStreamPlayer2D = get_node_or_null("HitSound")

## Touches of the same pin closer together than this many physics frames count once.
const SAME_PIN_FRAMES := 9


func _ready() -> void:
	collision_layer = 2       # balls
	collision_mask = 1 | 2    # world + other balls
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	can_sleep = false
	lock_rotation = not can_rotate

	var mat := PhysicsMaterial.new()
	mat.bounce = bounce
	mat.friction = friction
	physics_material_override = mat

	_build_collision()

	if launch_spin != 0.0:
		var dir := signf(linear_velocity.x)
		if dir == 0.0:
			dir = 1.0 if randf() < 0.5 else -1.0
		angular_velocity = launch_spin * dir

	# Report touches so pins can react (bounce shift, dark pin, later: flash + sound).
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_body_entered)


## Override for other shapes. Default: a circle of `radius`.
func _build_collision() -> void:
	var circle := CircleShape2D.new()
	circle.radius = radius
	$CollisionShape2D.shape = circle


## Override to react to pin hits. count = distinct pin hits so far.
func _on_pin_hit(_count: int) -> void:
	pass


func _enter_tree() -> void:
	GameManager.ball_entered_play()


func _exit_tree() -> void:
	GameManager.ball_left_play()


func _on_body_entered(body: Node) -> void:
	_play_hit_sound()
	if body.has_method("on_ball_hit"):
		body.on_ball_hit(self)
	if body is Peg:
		var frame := Engine.get_physics_frames()
		if body == _last_pin and frame - _last_pin_frame < SAME_PIN_FRAMES:
			_last_pin_frame = frame
			return
		_last_pin = body
		_last_pin_frame = frame
		pin_hits += 1
		_on_pin_hit(pin_hits)


## Hit sound with a random pitch; louder for faster hits. At most one every
## 3 physics frames (~20 per second) per ball, measured in game time.
func _play_hit_sound() -> void:
	if _hit_sound == null or _hit_sound.stream == null:
		return
	var frame := Engine.get_physics_frames()
	if frame - _last_sound_frame < 3:
		return
	_last_sound_frame = frame
	var loud := clampf(linear_velocity.length() / maxf(hit_loud_speed, 1.0), 0.0, 1.0)
	Sfx.play(_hit_sound, hit_pitch_variation, lerpf(-18.0, 0.0, loud))


func _physics_process(delta: float) -> void:
	_check_stuck(delta)
	if bounds.has_area() and not bounds.grow(kill_margin).has_point(global_position):
		queue_free()


func _check_stuck(delta: float) -> void:
	if global_position.distance_to(_still_anchor) > stuck_distance:
		_still_anchor = global_position
		_still_time = 0.0
		return
	_still_time += delta
	if _still_time < stuck_time:
		return
	_still_time = 0.0
	_still_anchor = Vector2.INF
	nudges += 1
	# Mostly sideways, a little upward, so it rolls off whatever it rests on.
	var dir := Vector2(randf_range(-1.0, 1.0), randf_range(-0.6, -0.2)).normalized()
	apply_central_impulse(dir * nudge_strength * mass)
	if can_rotate:
		apply_torque_impulse(randf_range(-1.0, 1.0) * 400.0)


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, color.darkened(0.4), true, -1.0, true)
	draw_circle(Vector2.ZERO, radius * 0.84, color, true, -1.0, true)
	if accent_color.a > 0.0:
		draw_arc(Vector2.ZERO, radius * 0.55, 0.0, TAU, 20, accent_color, radius * 0.22, true)
	draw_circle(Vector2(-radius * 0.32, -radius * 0.32), radius * 0.3, Color(1, 1, 1, 0.8), true, -1.0, true)
