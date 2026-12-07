@tool
class_name PocketData
extends Resource
## Settings for one pocket. Board's pocket lists hold these, left to right.

## Points for a ball landing here.
@export var points: int = 10:
	set(value):
		points = value
		emit_changed()
## Extra balls (each worth one ball's HP) given when a ball lands here.
@export var bonus_balls: int = 0:
	set(value):
		bonus_balls = value
		emit_changed()
## Relative width. Pockets share the floor in proportion to this:
## narrow pockets are harder to hit, so give them the higher values.
@export_range(0.1, 5.0, 0.05) var width: float = 1.0:
	set(value):
		width = value
		emit_changed()
@export var color: Color = Color(0.45, 0.55, 0.75):
	set(value):
		color = value
		emit_changed()

@export_group("Death area")
## A Death area scores nothing and costs health instead.
@export var is_death: bool = false:
	set(value):
		is_death = value
		emit_changed()
## Health lost, as a percent of max health (50 = half).
@export_range(0.0, 100.0, 1.0) var damage_percent: float = 50.0:
	set(value):
		damage_percent = value
		emit_changed()
