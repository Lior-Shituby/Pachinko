class_name DiceRollOverlay
extends Control
## Full-screen dice roll. Starts when GameManager.dice_roll_started fires:
## pauses the game, darkens the screen, tumbles the die while the numbers spin
## (slowing down), then lands on the result with a flash in the die's rarity
## color (orange d20 / purple d12 / blue d6), light rays, a particle burst and
## "xN". When done it unpauses and tells GameManager the multiplier is ready.

signal finished

@export var intro_time: float = 0.3
@export var roll_time: float = 1.7
## How long the result stays on screen.
@export var hold_time: float = 1.5
@export var outro_time: float = 0.35
@export var dim_color: Color = Color(0.02, 0.0, 0.05, 0.8)
@export var die_radius: float = 95.0

enum Phase { IDLE, INTRO, ROLL, REVEAL, OUTRO }

var phase: Phase = Phase.IDLE
var sides: int = 6
var result: int = 1

var _t: float = 0.0
var _shown: int = 1
var _next_tick: float = 0.0
var _spin: float = 0.0

@onready var _burst: BurstParticles = get_node_or_null("Burst")
@onready var _tick_sound: AudioStreamPlayer = get_node_or_null("TickSound")
@onready var _result_sound: AudioStreamPlayer = get_node_or_null("ResultSound")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keeps animating while the game is paused
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	GameManager.dice_roll_started.connect(func(s: int, r: int) -> void: play.call_deferred(s, r))


## Plays a roll that lands on `roll_result`.
func play(die_sides: int, roll_result: int) -> void:
	sides = die_sides
	result = roll_result
	_shown = randi_range(1, sides)
	_spin = 0.0
	_t = 0.0
	phase = Phase.INTRO
	visible = true
	get_tree().paused = true
	queue_redraw()


func _process(delta: float) -> void:
	if phase == Phase.IDLE:
		return
	_t += delta
	match phase:
		Phase.INTRO:
			if _t >= intro_time:
				phase = Phase.ROLL
				_t = 0.0
				_next_tick = 0.0
		Phase.ROLL:
			var k := clampf(_t / roll_time, 0.0, 1.0)
			_spin += delta * lerpf(16.0, 0.5, k)
			if _t >= _next_tick:
				_shown = _random_face(_shown)
				Sfx.play(_tick_sound, 0.1)
				_next_tick = _t + lerpf(0.04, 0.3, k * k)
			if _t >= roll_time:
				_reveal()
		Phase.REVEAL:
			if _t >= hold_time:
				phase = Phase.OUTRO
				_t = 0.0
		Phase.OUTRO:
			if _t >= outro_time:
				_finish()
				return
	queue_redraw()


func _reveal() -> void:
	phase = Phase.REVEAL
	_t = 0.0
	_shown = result
	_spin = 0.0
	if _burst:
		_burst.position = _die_center()
		_burst.burst(DiceInfo.color(sides), 110, 2.4, false)
	Sfx.play(_result_sound)


func _finish() -> void:
	phase = Phase.IDLE
	visible = false
	get_tree().paused = false
	finished.emit()
	GameManager.dice_roll_finished()


func _random_face(avoid: int) -> int:
	if sides <= 1:
		return 1
	var face := randi_range(1, sides)
	while face == avoid:
		face = randi_range(1, sides)
	return face


func _die_center() -> Vector2:
	return size * 0.5 + Vector2(0.0, -30.0)


func _draw() -> void:
	if phase == Phase.IDLE:
		return
	var col := DiceInfo.color(sides)
	var center := _die_center()
	var fade := 1.0
	if phase == Phase.INTRO:
		fade = clampf(_t / intro_time, 0.0, 1.0)
	elif phase == Phase.OUTRO:
		fade = 1.0 - clampf(_t / outro_time, 0.0, 1.0)

	# Darkened background.
	var dim := dim_color
	dim.a *= fade
	draw_rect(Rect2(Vector2.ZERO, size), dim)

	var revealed := phase == Phase.REVEAL or phase == Phase.OUTRO
	if revealed:
		_draw_rays(center, col, fade)

	# The die: drops in, tumbles while rolling, pops on the result.
	var s := 1.0
	var rot := 0.0
	match phase:
		Phase.INTRO:
			var k := clampf(_t / intro_time, 0.0, 1.0)
			s = k * (1.0 + 0.3 * sin(k * PI))  # overshoot
		Phase.ROLL:
			s = 1.0 + 0.07 * sin(_t * 38.0)
			rot = sin(_spin) * 0.6
		Phase.REVEAL:
			var k := clampf(_t / 0.25, 0.0, 1.0)
			s = lerpf(1.45, 1.0, k * k)
		Phase.OUTRO:
			s = fade
	draw_set_transform(center, rot, Vector2(s, s))
	DiceInfo.draw_die(self, Vector2.ZERO, die_radius, sides, _shown, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var font := ThemeDB.fallback_font
	var ink := Color(0.05, 0.02, 0.08, fade)
	if not revealed:
		_text(font, "d%d" % sides, center + Vector2(0, -die_radius - 34.0), 30, Color(col.lightened(0.3), fade), ink)
		_text(font, "ROLLING...", center + Vector2(0, die_radius + 60.0), 22, Color(1, 1, 1, 0.8 * fade), ink)
	else:
		_text(font, DiceInfo.rarity(sides), center + Vector2(0, -die_radius - 40.0), 40, Color(col.lightened(0.25), fade), ink)
		var pop := lerpf(1.6, 1.0, clampf(_t / 0.3, 0.0, 1.0)) if phase == Phase.REVEAL else 1.0
		_text(font, "x%d" % result, center + Vector2(0, die_radius + 80.0), int(64 * pop), Color(1, 1, 1, fade), Color(col.darkened(0.5), fade))
		_text(font, "ON YOUR NEXT LANDING", center + Vector2(0, die_radius + 118.0), 18, Color(col.lightened(0.4), fade), ink)

	# Flash in the rarity color right on the reveal.
	if phase == Phase.REVEAL and _t < 0.4:
		var flash := col.lightened(0.2)
		flash.a = 0.75 * (1.0 - _t / 0.4)
		draw_rect(Rect2(Vector2.ZERO, size), flash)


func _draw_rays(center: Vector2, col: Color, fade: float) -> void:
	var count := 14
	var length := maxf(size.x, size.y)
	var turn := _t * 0.6 if phase == Phase.REVEAL else (hold_time + _t) * 0.6
	for i in count:
		var a := turn + TAU * i / count
		var half := 0.09
		var ray := PackedVector2Array([
			center,
			center + Vector2.from_angle(a - half) * length,
			center + Vector2.from_angle(a + half) * length,
		])
		var c := col
		c.a = 0.22 * fade
		draw_colored_polygon(ray, c)
	var glow := col
	glow.a = 0.35 * fade
	draw_circle(center, die_radius * 1.6, glow, true, -1.0, true)


func _text(font: Font, text: String, pos: Vector2, font_size: int, col: Color, outline: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var p := pos + Vector2(-w * 0.5, font_size * 0.35)
	draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, maxi(font_size / 5, 4), outline)
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)
