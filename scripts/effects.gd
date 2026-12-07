class_name Effects
extends Node2D
## World-space feedback that isn't owned by one object: floating "+points",
## "+HP" and "-HP" text. Listens to GameManager.

@export var score_color: Color = Color(1, 0.95, 0.75)
@export var big_score_color: Color = Color(1, 0.8, 0.25)
## Pockets worth at least this get the bigger, golden text.
@export var big_score_points: int = 100
@export var heal_color: Color = Color(0.4, 1, 0.55)
@export var damage_color: Color = Color(1, 0.35, 0.4)
## Text starts this far above where the ball landed.
@export var text_offset: Vector2 = Vector2(0, -40)


func _ready() -> void:
	GameManager.ball_scored.connect(_on_ball_scored)
	GameManager.death_hit.connect(_on_death_hit)
	GameManager.multiplier_used.connect(_on_multiplier_used)


func _on_ball_scored(points: int, bonus_balls: int, world_position: Vector2) -> void:
	var big := points >= big_score_points
	var size := 34 if points >= 500 else (30 if big else 24)
	spawn_text("+%d" % points, world_position + text_offset, big_score_color if big else score_color, size)
	if bonus_balls > 0:
		var hp := bonus_balls * GameManager.health_per_ball
		spawn_text("+%d HP" % hp, world_position + text_offset + Vector2(0, 26), heal_color, 18, 0.15)


func _on_death_hit(damage: int, world_position: Vector2) -> void:
	spawn_text("-%d HP" % damage, world_position + text_offset, damage_color, 34)


func spawn_text(text: String, global_pos: Vector2, color: Color, size: int, delay: float = 0.0) -> FloatingText:
	var ft := FloatingText.new()
	ft.text = text
	ft.color = color
	ft.font_size = size
	ft.delay = delay
	add_child(ft)
	ft.global_position = global_pos
	return ft


func _on_multiplier_used(multiplier: int, sides: int, world_position: Vector2) -> void:
	spawn_text("x%d!" % multiplier, world_position + text_offset + Vector2(0, -38), DiceInfo.color(sides).lightened(0.2), 40)
