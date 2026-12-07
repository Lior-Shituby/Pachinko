@tool
class_name Pocket
extends Area2D
## A scoring pocket. Catches balls, reports points and bonus balls to
## GameManager, then removes the ball. Board creates these from its pocket list.
## Local origin = top-center of the pocket opening.

## Emitted when this pocket catches a ball (for local effects later).
signal ball_caught(points: int, bonus_balls: int)

@export var data: PocketData:
	set(value):
		data = value
		queue_redraw()
## Opening width and depth in px. Set by Board.
@export var size: Vector2 = Vector2(70, 110):
	set(value):
		size = value
		_apply_shape()
		queue_redraw()
## A ball counts once it is this far down the pocket (0 = at the opening, 0.9 = near the bottom).
@export_range(0.0, 0.9, 0.05) var catch_depth: float = 0.5:
	set(value):
		catch_depth = value
		_apply_shape()

@export_group("Effects")
## Pockets worth at least this many points throw a particle burst.
@export var burst_min_points: int = 50
## Particles per point (capped between burst_min_count and burst_max_count).
@export var burst_per_point: float = 0.25
@export var burst_min_count: int = 18
@export var burst_max_count: int = 90
@export var death_burst_color: Color = Color(1.0, 0.2, 0.25)
## How long the pocket glows after catching a ball (seconds).
@export var glow_time: float = 0.4

var _glow: float = 0.0

@onready var _burst: BurstParticles = get_node_or_null("Burst")
@onready var _score_sound: AudioStreamPlayer2D = get_node_or_null("ScoreSound")
@onready var _death_sound: AudioStreamPlayer2D = get_node_or_null("DeathSound")


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2  # balls
	monitorable = false
	set_process(false)
	_apply_shape()
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)


func _apply_shape() -> void:
	if not is_node_ready():
		return
	var top := size.y * catch_depth
	var bottom := size.y + 40.0  # reaches past the board's bottom edge, so fast balls can't skip it
	var rect := RectangleShape2D.new()
	rect.size = Vector2(size.x, bottom - top)
	var col := $CollisionShape2D as CollisionShape2D
	col.shape = rect
	col.position = Vector2(0.0, (top + bottom) * 0.5)
	var burst := get_node_or_null("Burst") as Node2D
	if burst:
		burst.position = Vector2(0.0, size.y * 0.55)


func _on_body_entered(body: Node2D) -> void:
	var ball := body as Ball
	if ball == null or ball.is_queued_for_deletion() or data == null:
		return
	if data.is_death:
		GameManager.apply_death(data.damage_percent, ball.global_position)
		ball_caught.emit(0, 0)
		if _burst:
			_burst.burst(death_burst_color, burst_max_count, 1.4)
		Sfx.play(_death_sound, 0.05)
	else:
		GameManager.add_pocket_score(data.points, data.bonus_balls, ball.global_position)
		ball_caught.emit(data.points, data.bonus_balls)
		if _burst and data.points >= burst_min_points:
			var count := clampi(roundi(data.points * burst_per_point), burst_min_count, burst_max_count)
			var speed := 1.0 + minf(data.points / 1000.0, 0.8)
			_burst.burst(data.color.lightened(0.3), count, speed)
		Sfx.play(_score_sound, 0.05)
	# Balls with a landing action (the thrown die) react after scoring.
	if ball.has_method("on_landed"):
		ball.on_landed()
	ball.queue_free()
	_glow = 1.0
	set_process(true)


func _process(delta: float) -> void:
	_glow = maxf(_glow - delta / maxf(glow_time, 0.01), 0.0)
	if _glow == 0.0:
		set_process(false)
	queue_redraw()


func _draw() -> void:
	if data == null:
		return
	if _glow > 0.0:
		# Brief flash of the whole pocket after a catch.
		var flash := data.color.lightened(0.4)
		flash.a = 0.45 * _glow
		draw_rect(Rect2(-size.x * 0.5, 0.0, size.x, size.y), flash)
	if data.is_death:
		_draw_death()
		return
	var c := data.color
	var left := -size.x * 0.5
	draw_rect(Rect2(left, 0.0, size.x, size.y), Color(c, 0.1))
	draw_rect(Rect2(left, size.y * 0.55, size.x, size.y * 0.45), Color(c, 0.16))
	draw_line(Vector2(left + 3.0, size.y - 3.0), Vector2(-left - 3.0, size.y - 3.0), c, 4.0)

	var font := ThemeDB.fallback_font
	var big := 24 if size.x >= 56.0 else 18
	var text_pos := Vector2(left, size.y * 0.42)
	draw_string_outline(font, text_pos, str(data.points), HORIZONTAL_ALIGNMENT_CENTER, size.x, big, 5, Color(0.05, 0.03, 0.1))
	draw_string(font, text_pos, str(data.points), HORIZONTAL_ALIGNMENT_CENTER, size.x, big, c.lightened(0.35))
	if data.bonus_balls > 0:
		var bonus := "+%d BALL%s" % [data.bonus_balls, "S" if data.bonus_balls > 1 else ""]
		var small := 12 if size.x >= 56.0 else 10
		var bonus_pos := text_pos + Vector2(0.0, big * 0.85)
		draw_string_outline(font, bonus_pos, bonus, HORIZONTAL_ALIGNMENT_CENTER, size.x, small, 4, Color(0.05, 0.03, 0.1))
		draw_string(font, bonus_pos, bonus, HORIZONTAL_ALIGNMENT_CENTER, size.x, small, Color(1.0, 0.85, 0.35))


func _draw_death() -> void:
	var c := data.color
	var left := -size.x * 0.5
	draw_rect(Rect2(left, 0.0, size.x, size.y), Color(c, 0.35))
	# Warning stripes.
	# Warning stripes: 45° lines (x0 + t, h - t), clipped to the pocket's width.
	var stripe := Color(0, 0, 0, 0.35)
	var h := size.y
	var right := -left
	var x0 := left - h
	while x0 < right:
		var t0 := maxf(0.0, left - x0)
		var t1 := minf(h, right - x0)
		if t0 < t1:
			draw_line(Vector2(x0 + t0, h - t0), Vector2(x0 + t1, h - t1), stripe, 6.0)
		x0 += 22.0
	draw_line(Vector2(left + 3.0, size.y - 3.0), Vector2(-left - 3.0, size.y - 3.0), c.lightened(0.2), 4.0)

	var font := ThemeDB.fallback_font
	var text_pos := Vector2(left, size.y * 0.42)
	draw_string_outline(font, text_pos, "DEATH", HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, 6, Color(0.05, 0.0, 0.02))
	draw_string(font, text_pos, "DEATH", HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, Color(1.0, 0.85, 0.85))
	var dmg := "-%d%% HP" % roundi(data.damage_percent)
	var dmg_pos := text_pos + Vector2(0.0, 20.0)
	draw_string_outline(font, dmg_pos, dmg, HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, 4, Color(0.05, 0.0, 0.02))
	draw_string(font, dmg_pos, dmg, HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, Color(1.0, 0.6, 0.6))
