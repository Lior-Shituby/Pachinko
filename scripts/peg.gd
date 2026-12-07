@tool
class_name Peg
extends StaticBody2D
## A single pin. Draws itself, and changes its bounce every few hits so that
## repeating the exact same shot doesn't keep producing the exact same path.
## Tune everything in Peg.tscn: every pin on the board uses these values.

## Emitted on every counted hit.
signal hit(ball: Node2D)
## Emitted when the pin's bounce changes to a new value.
signal bounce_shifted(new_bounce: float)
## Emitted when this pin is the dark pin and a ball hits it.
signal dark_hit
## Emitted when this pin has a dice aura and a ball hits it. sides = 6, 12 or 20.
signal aura_hit(sides: int)

@export var radius: float = 6.0:
	set(value):
		radius = maxf(value, 1.0)
		_apply_shape()
		queue_redraw()

@export var color: Color = Color(0.45, 0.85, 1.0):
	set(value):
		color = value
		queue_redraw()

## Starting bounce. Godot ADDS this to the ball's bounce (capped at 1). 0.25 + 0.25 = 0.5 total.
@export_range(0.0, 1.0, 0.01) var bounce: float = 0.25
@export_range(0.0, 1.0, 0.01) var friction: float = 0.1

@export_group("Bounce shift")
## Every this many hits, the pin's bounce changes to a new random value. 0 = off.
@export var hits_to_shift: int = 3
## Lowest bounce a shift can pick (0 = dead pin).
@export_range(0.0, 1.0, 0.01) var shift_bounce_min: float = 0.0
## Highest bounce a shift can pick.
@export_range(0.0, 1.0, 0.01) var shift_bounce_max: float = 0.6
## A shift always moves the bounce by at least this much, so the change is felt.
@export_range(0.0, 0.5, 0.01) var shift_min_change: float = 0.15
## Touches from the same ball closer together than this (seconds) count as one hit.
@export var same_ball_hit_gap: float = 0.15

## Hits since the last shift.
var hits: int = 0
## The bounce the pin has right now.
var current_bounce: float = 0.25
## The special dark pin: hitting it starts a Sudden Death run. Set by Board.
var is_dark: bool = false:
	set(value):
		is_dark = value
		_glow_time = 0.0
		_update_processing()
		queue_redraw()

## Dice aura: 6, 12 or 20 = this pin carries that die; 0 = none. Set by Board.
var aura_sides: int = 0:
	set(value):
		aura_sides = value
		_glow_time = 0.0
		_update_processing()
		queue_redraw()

var _last_ball_id: int = 0
var _last_hit_frame: int = -100000
var _pulse: float = 0.0  # 1 -> 0 after a shift
var _flash: float = 0.0  # 1 -> 0 after any hit
var _glow_time: float = 0.0

const DEAD_COLOR := Color(0.32, 0.32, 0.4)
const SPRING_COLOR := Color(1.0, 0.6, 0.2)
const DARK_BODY := Color(0.07, 0.04, 0.1)
const DARK_GLOW := Color(0.85, 0.25, 1.0)
const PULSE_TIME := 0.35

@export_group("Hit flash")
## How long a pin glows after any hit (seconds).
@export var flash_time: float = 0.18
@export var flash_color: Color = Color(1, 1, 1)
## How much bigger the pin pops on a hit (0.2 = 20%).
@export var flash_grow: float = 0.25


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	current_bounce = bounce
	_apply_shape()
	set_process(false)
	if not Engine.is_editor_hint():
		var mat := PhysicsMaterial.new()
		mat.bounce = bounce
		mat.friction = friction
		physics_material_override = mat


## Called by a Ball when it touches this pin.
func on_ball_hit(ball: Node2D) -> void:
	var frame := Engine.get_physics_frames()
	var id := ball.get_instance_id()
	var gap_frames := int(same_ball_hit_gap * Engine.physics_ticks_per_second)
	var repeat := id == _last_ball_id and frame - _last_hit_frame < gap_frames
	_last_ball_id = id
	_last_hit_frame = frame
	if repeat:
		return

	hit.emit(ball)
	_flash = 1.0
	_update_processing()
	queue_redraw()
	if is_dark:
		dark_hit.emit()
		return
	if aura_sides > 0:
		aura_hit.emit(aura_sides)
		return
	if hits_to_shift <= 0:
		return
	hits += 1
	if hits >= hits_to_shift:
		hits = 0
		_shift_bounce()


func _shift_bounce() -> void:
	var lo := minf(shift_bounce_min, shift_bounce_max)
	var hi := maxf(shift_bounce_min, shift_bounce_max)
	var new_bounce := randf_range(lo, hi)
	# Re-roll until the change is big enough (gives up gracefully on tiny ranges).
	for i in 10:
		if absf(new_bounce - current_bounce) >= shift_min_change:
			break
		new_bounce = randf_range(lo, hi)
	current_bounce = new_bounce
	if physics_material_override:
		physics_material_override.bounce = current_bounce
	bounce_shifted.emit(current_bounce)
	_pulse = 1.0
	_update_processing()
	queue_redraw()


func _process(delta: float) -> void:
	_pulse = maxf(_pulse - delta / PULSE_TIME, 0.0)
	_flash = maxf(_flash - delta / maxf(flash_time, 0.01), 0.0)
	_glow_time += delta
	_update_processing()
	queue_redraw()


## Only tick while animating (hit flash, shift pulse, or the dark pin's glow).
func _update_processing() -> void:
	set_process(_pulse > 0.0 or _flash > 0.0 or is_dark or aura_sides > 0)


func _apply_shape() -> void:
	if not is_node_ready():
		return
	var shape := $CollisionShape2D.shape as CircleShape2D
	if shape and not is_equal_approx(shape.radius, radius):
		shape.radius = radius


func _draw() -> void:
	if is_dark:
		_draw_dark()
		return
	if aura_sides > 0:
		_draw_aura()
		return
	var r := radius * (1.0 + 0.35 * _pulse + flash_grow * _flash)
	var change := current_bounce - bounce
	var body := color
	if change < 0.0:
		# Deader than normal: fade toward grey.
		body = color.lerp(DEAD_COLOR, clampf(-change / maxf(bounce, 0.01), 0.0, 1.0) * 0.8)
	if _flash > 0.0:
		# Soft glow + body brightened toward the flash color.
		var glow := color
		glow.a = 0.35 * _flash
		draw_circle(Vector2.ZERO, r + 5.0 * _flash, glow, true, -1.0, true)
		body = body.lerp(flash_color, 0.75 * _flash)

	draw_circle(Vector2.ZERO, r, body.darkened(0.45), true, -1.0, true)
	draw_circle(Vector2.ZERO, r * 0.78, body, true, -1.0, true)
	draw_circle(Vector2(-r * 0.28, -r * 0.28), r * 0.28, Color(1, 1, 1, 0.7), true, -1.0, true)

	if change > 0.02:
		# Springier than normal: glowing ring, hotter the springier.
		var heat := clampf(change / 0.35, 0.0, 1.0)
		var ring := SPRING_COLOR.lerp(Color(1, 0.95, 0.8), heat * 0.5)
		ring.a = 0.45 + 0.55 * heat
		draw_arc(Vector2.ZERO, r + 2.5, 0.0, TAU, 24, ring, 2.0, true)

	if _pulse > 0.0:
		# Expanding ring right after a shift.
		draw_arc(Vector2.ZERO, radius + 3.0 + 10.0 * (1.0 - _pulse), 0.0, TAU, 24,
				Color(1, 1, 1, _pulse), 2.0, true)


func _draw_dark() -> void:
	# Pulsing purple glow around a near-black pin, so it stands out on the board.
	var beat := 0.5 + 0.5 * sin(_glow_time * 5.0)
	var glow := DARK_GLOW
	glow.a = 0.18 + 0.22 * beat
	draw_circle(Vector2.ZERO, radius + 6.0 + 3.0 * beat, glow, true, -1.0, true)
	var ring := DARK_GLOW
	ring.a = 0.6 + 0.4 * beat
	draw_arc(Vector2.ZERO, radius + 2.5, 0.0, TAU, 24, ring, 2.0, true)
	draw_circle(Vector2.ZERO, radius, DARK_BODY, true, -1.0, true)
	draw_circle(Vector2(-radius * 0.28, -radius * 0.28), radius * 0.22, Color(0.8, 0.5, 1.0, 0.6), true, -1.0, true)


func _draw_aura() -> void:
	# Glow + a spinning dashed ring in the die's rarity color, and its label.
	var col := DiceInfo.color(aura_sides)
	var beat := 0.5 + 0.5 * sin(_glow_time * 4.0)
	var glow := col
	glow.a = 0.2 + 0.2 * beat
	draw_circle(Vector2.ZERO, radius + 9.0 + 3.0 * beat, glow, true, -1.0, true)
	var dashes := 8
	for i in dashes:
		var a := _glow_time * 2.2 + TAU * i / dashes
		draw_arc(Vector2.ZERO, radius + 5.0, a, a + TAU / dashes * 0.55, 6, col.lightened(0.3), 2.0, true)
	var r := radius * (1.0 + flash_grow * _flash)
	draw_circle(Vector2.ZERO, r, col.darkened(0.4), true, -1.0, true)
	draw_circle(Vector2.ZERO, r * 0.78, col.lightened(0.15), true, -1.0, true)
	draw_circle(Vector2(-r * 0.28, -r * 0.28), r * 0.28, Color(1, 1, 1, 0.8), true, -1.0, true)
	var font := ThemeDB.fallback_font
	var label := "d%d" % aura_sides
	var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var pos := Vector2(-w * 0.5, -radius - 12.0)
	draw_string_outline(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color(0.05, 0.03, 0.1))
	draw_string(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col.lightened(0.35))
