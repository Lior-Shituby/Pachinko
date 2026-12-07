class_name BurstParticles
extends CPUParticles2D
## A one-shot burst of little colored squares. Call burst() to fire it.
## With free_when_done on, it removes itself once the particles are gone.

@export var free_when_done: bool = false
## Base launch speed range (px/s); burst() can scale it.
@export var speed_min: float = 140.0
@export var speed_max: float = 340.0


func _ready() -> void:
	one_shot = true
	emitting = false
	explosiveness = 0.95
	lifetime = 0.8
	local_coords = false
	direction = Vector2.UP
	spread = 75.0
	gravity = Vector2(0, 700)
	damping_min = 20.0
	damping_max = 40.0
	scale_amount_min = 2.5
	scale_amount_max = 5.0
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	color_ramp = fade
	finished.connect(_on_finished)


## Fires the burst. upward = fountain (pockets); otherwise all directions.
func burst(col: Color, count: int = 24, speed_scale: float = 1.0, upward: bool = true) -> void:
	color = col
	amount = maxi(count, 1)
	initial_velocity_min = speed_min * speed_scale
	initial_velocity_max = speed_max * speed_scale
	spread = 75.0 if upward else 180.0
	restart()
	emitting = true


func _on_finished() -> void:
	if free_when_done:
		queue_free()
