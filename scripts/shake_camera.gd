class_name ShakeCamera
extends Camera2D
## Screen shake using "trauma": add_trauma() bumps it up, it fades over time,
## and the shake strength is trauma squared (small hits stay subtle).
## Shakes by itself on big pocket wins and Death hits (listens to GameManager).

## Largest shake offset at full trauma (px).
@export var max_offset: Vector2 = Vector2(22, 16)
## Trauma lost per second.
@export var decay: float = 1.8

@export_group("Triggers")
## Pockets worth at least this many points shake the screen.
@export var shake_min_points: int = 50
@export var small_win_trauma: float = 0.3
## Pockets worth at least this get the bigger shake.
@export var big_win_points: int = 100
@export var big_win_trauma: float = 0.55
@export var death_trauma: float = 0.9

var trauma: float = 0.0


func _ready() -> void:
	GameManager.ball_scored.connect(_on_ball_scored)
	GameManager.death_hit.connect(func(_damage: int, _pos: Vector2) -> void: add_trauma(death_trauma))


func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func _process(delta: float) -> void:
	if trauma <= 0.0:
		offset = Vector2.ZERO
		return
	trauma = maxf(trauma - decay * delta, 0.0)
	var s := trauma * trauma
	offset = Vector2(randf_range(-1.0, 1.0) * max_offset.x * s, randf_range(-1.0, 1.0) * max_offset.y * s)


func _on_ball_scored(points: int, _bonus: int, _pos: Vector2) -> void:
	if points >= big_win_points:
		# Scale up further for the Sudden Death prizes (200..1000).
		add_trauma(big_win_trauma + clampf((points - big_win_points) / 1800.0, 0.0, 0.45))
	elif points >= shake_min_points:
		add_trauma(small_win_trauma)
