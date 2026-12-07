class_name Launcher
extends Node2D
## Top launcher. Aim with the mouse or the aim_left / aim_right keys, hold "fire"
## (Space or left mouse) to charge, release to fire. Number keys 1-9 pick a ball
## type from the arsenal.
## It doesn't spawn balls itself: it emits ball_fired and Main hands that to the Board.

## scene = the ball type to spawn.
signal ball_fired(muzzle_global_position: Vector2, velocity: Vector2, scene: PackedScene)
signal ball_type_selected(index: int, ball_type: BallType)

## The balls the player can pick, in key order (first entry = key 1).
## Remove an entry to drop that ball from the game.
@export var arsenal: Array[BallType] = []
## The thrown die: fired automatically as the next shot after the aura pin is hit.
@export var dice_scene: PackedScene
## Index of the selected ball type.
var selected_index: int = 0

@export_group("Aim")
## Furthest the barrel can turn from straight down, each way.
@export_range(5.0, 89.0, 1.0) var max_aim_degrees: float = 75.0
## Turn speed with the arrow / A-D keys.
@export var aim_speed_degrees: float = 90.0

@export_group("Power")
## Ball speed (px/s) for a quick tap.
@export var min_speed: float = 150.0
## Ball speed (px/s) at full charge.
@export var max_speed: float = 900.0
## Seconds of holding to reach full power.
@export var charge_time: float = 0.9
## Minimum seconds between shots.
@export var fire_cooldown: float = 0.12

@export_group("Look")
@export var barrel_length: float = 34.0
@export var base_radius: float = 22.0
@export var base_color: Color = Color(0.3, 0.26, 0.5)
@export var barrel_color: Color = Color(0.85, 0.8, 1.0)
## How many seconds of flight the dotted preview shows.
@export var preview_time: float = 0.5
## The preview stops at this y (board coordinates); set it near the first pin row.
@export var preview_max_y: float = 230.0

## Aim angle in radians, measured from straight down. Positive = right.
var aim_angle: float = 0.0
## 0..1 while charging.
var power: float = 0.0

var _charging: bool = false
var _cooldown: float = 0.0
var _gravity: Vector2
var _damp: float


func _ready() -> void:
	_gravity = ProjectSettings.get_setting("physics/2d/default_gravity", 980.0) \
			* ProjectSettings.get_setting("physics/2d/default_gravity_vector", Vector2.DOWN)
	_damp = ProjectSettings.get_setting("physics/2d/default_linear_damp", 0.1)


func _input(event: InputEvent) -> void:
	# Mouse aim follows the pointer everywhere, even over UI.
	var motion := make_input_local(event) as InputEventMouseMotion
	if motion:
		_aim_at(motion.position)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		var n := -1
		if key.physical_keycode >= KEY_1 and key.physical_keycode <= KEY_9:
			n = key.physical_keycode - KEY_1
		elif key.keycode >= KEY_KP_1 and key.keycode <= KEY_KP_9:
			n = key.keycode - KEY_KP_1
		if n >= 0 and n < arsenal.size():
			select_ball(n)
			get_viewport().set_input_as_handled()
			return

	# Fire press goes through _unhandled_input so clicks on buttons don't fire.
	if event.is_action_pressed("fire"):
		if _cooldown <= 0.0 and GameManager.can_launch():
			_charging = true
			power = 0.0
	elif event.is_action_released("fire") and _charging:
		_fire()


func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if _charging and not GameManager.can_launch():
		_charging = false
		power = 0.0

	var turn := Input.get_axis("aim_left", "aim_right")
	if turn != 0.0:
		_set_aim(aim_angle + deg_to_rad(aim_speed_degrees) * turn * delta)

	if _charging:
		power = minf(power + delta / maxf(charge_time, 0.01), 1.0)

	queue_redraw()


## Picks the ball type for the next shots.
func select_ball(index: int) -> void:
	if index < 0 or index >= arsenal.size() or not is_available(arsenal[index]):
		return
	selected_index = index
	ball_type_selected.emit(index, arsenal[index])
	queue_redraw()


## Classic is always available; limited balls only while the player owns one.
func is_available(type: BallType) -> bool:
	return not type.limited or GameManager.get_owned(type) > 0


func get_selected_type() -> BallType:
	if arsenal.is_empty():
		return null
	return arsenal[clampi(selected_index, 0, arsenal.size() - 1)]


## Direction the barrel points (unit vector).
func get_aim_direction() -> Vector2:
	return Vector2(sin(aim_angle), cos(aim_angle))


## Ball speed for the current charge.
func get_launch_speed() -> float:
	return lerpf(min_speed, max_speed, power)


func get_muzzle_position() -> Vector2:
	return global_position + get_aim_direction() * barrel_length


func _aim_at(local_point: Vector2) -> void:
	if local_point.length_squared() < 1.0:
		return
	_set_aim(atan2(local_point.x, local_point.y))


func _set_aim(angle: float) -> void:
	var limit := deg_to_rad(max_aim_degrees)
	aim_angle = clampf(angle, -limit, limit)


func _fire() -> void:
	_charging = false
	var die_next := GameManager.next_shot_is_die() and dice_scene != null
	# A special that ran out falls back to Classic (index 0, always unlimited).
	var type := get_selected_type()
	if not die_next and type and not is_available(type):
		select_ball(0)
		type = get_selected_type()
	if not GameManager.try_use_ball():
		power = 0.0
		return
	var velocity := get_aim_direction() * get_launch_speed()
	var scene: PackedScene = type.scene if type else null
	if die_next:
		scene = dice_scene
		GameManager.die_launched()
	elif type and type.limited:
		GameManager.use_special(type)
		if not is_available(type):
			select_ball(0)
	ball_fired.emit(get_muzzle_position(), velocity, scene)
	Sfx.play(get_node_or_null("FireSound"), 0.05)
	_cooldown = fire_cooldown
	power = 0.0


## Predicted flight path (global positions), ignoring pins. Matches the physics
## engine's gravity and default damping so the dots line up with the real ball.
func get_preview_points() -> PackedVector2Array:
	var points := PackedVector2Array()
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	var pos := get_muzzle_position()
	var vel := get_aim_direction() * get_launch_speed()
	var t := 0.0
	while t < preview_time:
		vel += _gravity * dt
		vel *= maxf(1.0 - _damp * dt, 0.0)
		pos += vel * dt
		t += dt
		if pos.y > preview_max_y:
			break
		points.append(pos)
	return points


func _draw() -> void:
	var dir := get_aim_direction()
	var loaded := _cooldown <= 0.0 and GameManager.can_launch()
	var die_next := GameManager.next_shot_is_die()

	# Trajectory dots: every 3rd physics step, fading out.
	var pts := get_preview_points()
	for i in range(2, pts.size(), 3):
		var fade := 1.0 - float(i) / float(maxi(pts.size(), 1))
		var dot_base := DiceInfo.color(GameManager.dice_sides) if die_next else Color(1, 1, 1)
		var dot_color := Color(dot_base, 0.15 + 0.55 * fade) if loaded else Color(1, 1, 1, 0.1)
		draw_circle(to_local(pts[i]), 2.5, dot_color, true, -1.0, true)

	# Barrel (drawn rotated so local +Y points along the aim).
	draw_set_transform(Vector2.ZERO, -aim_angle, Vector2.ONE)
	draw_rect(Rect2(-8, 0, 16, barrel_length), barrel_color.darkened(0.35))
	draw_rect(Rect2(-5, 0, 10, barrel_length - 2), barrel_color)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Base.
	draw_circle(Vector2.ZERO, base_radius, base_color.darkened(0.3), true, -1.0, true)
	draw_circle(Vector2.ZERO, base_radius * 0.8, base_color, true, -1.0, true)

	# A loaded ball sits in the base when the launcher is ready.
	if loaded:
		var type := get_selected_type()
		if die_next:
			# The die is loaded: show it, glowing in its rarity color.
			var col := DiceInfo.color(GameManager.dice_sides)
			draw_circle(Vector2.ZERO, 13.0, Color(col, 0.35), true, -1.0, true)
			DiceInfo.draw_die(self, Vector2.ZERO, 11.0, GameManager.dice_sides, GameManager.dice_sides, col)
		elif type:
			type.draw_icon(self, Vector2.ZERO, 7.0)
		else:
			draw_circle(Vector2.ZERO, 7.0, Color(1.0, 0.82, 0.35), true, -1.0, true)
	elif GameManager.state == GameManager.State.PLAYING and GameManager.mode != GameManager.Mode.NORMAL:
		# Locked by Sudden Death (track moving / one ball at a time): red ring.
		draw_arc(Vector2.ZERO, base_radius + 3.0, 0.0, TAU, 32, Color(1.0, 0.3, 0.35, 0.9), 3.0, true)

	# Power bar to the right of the base.
	var bar := Rect2(base_radius + 10.0, -6.0, 80.0, 12.0)
	draw_rect(bar, Color(0, 0, 0, 0.45))
	if power > 0.0:
		var fill := Rect2(bar.position, Vector2(bar.size.x * power, bar.size.y))
		draw_rect(fill, _power_color(power))
	draw_rect(bar, barrel_color.darkened(0.2), false, 1.5)


func _power_color(p: float) -> Color:
	var green := Color(0.35, 0.95, 0.5)
	var yellow := Color(1.0, 0.85, 0.3)
	var red := Color(1.0, 0.35, 0.35)
	return green.lerp(yellow, p * 2.0) if p < 0.5 else yellow.lerp(red, (p - 0.5) * 2.0)
