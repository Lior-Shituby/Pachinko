extends Node2D
## Root scene. Wires the child scenes together and runs the Sudden Death flow:
##   Launcher.ball_fired   -> Board.spawn_ball()
##   Board.dark_pin_hit    -> GameManager.trigger_sudden_death()
##   GameManager mode      -> Board.slide_pockets() / choose_dark_pin()
##   Board.pockets_slid    -> GameManager.swap_finished()

## Health at the start (and the maximum).
@export var max_health: int = 100
## Health each launched ball costs. 100 / 5 = 20 balls.
@export var health_per_ball: int = 5
## Which board to play. Empty = the Board already placed in Main.tscn (classic, plain walls).
## Pick another board scene (e.g. BoardWallGuides.tscn) to play that map instead.
@export var map: PackedScene

@export_group("Rounds")
## Points to reach in round 1; later rounds grow by target_growth each round.
@export var round_1_target: int = 300
@export var target_growth: float = 1.35
## Pause between ROUND CLEARED and the shop opening.
@export var round_clear_delay: float = 1.5

@export_group("Debug")
## Points to start with (to test the shop).
@export var debug_start_points: int = 0
## Right-click drops one free test ball at the mouse x; Shift + right-click drops a burst.
## Test balls don't cost health.
@export var debug_drops: bool = false
@export var debug_drop_height: float = 140.0
@export var debug_burst_count: int = 25

@export_group("Dice")
## A dice aura pin appears every this many points (random between min and max).
@export var aura_points_min: int = 500
@export var aura_points_max: int = 1000
## Chance weights for which die an aura pin carries.
@export var d6_weight: float = 60.0   # Rare (blue)
@export var d12_weight: float = 30.0  # Epic (purple)
@export var d20_weight: float = 10.0  # Legendary (orange)

@export_group("Screen shake")
## Shake when a Bomb explodes / when the dark pin is hit (0..1).
@export var bomb_shake: float = 0.4
@export var dark_pin_shake: float = 0.3

@onready var board: Board = $Board
@onready var launcher: Launcher = $Launcher
@onready var hud: Hud = $HUD
@onready var camera: ShakeCamera = $Camera2D
@onready var shop: Shop = $Shop


func _ready() -> void:
	if map:
		_swap_board(map)
	launcher.ball_fired.connect(_on_launcher_ball_fired)
	board.ball_exploded.connect(func(_pos: Vector2) -> void: camera.add_trauma(bomb_shake))
	board.aura_pin_hit.connect(func(_sides: int) -> void: GameManager.aura_pin_hit())
	GameManager.score_changed.connect(_on_score_changed)
	hud.debug_aura_requested.connect(spawn_aura_pin)
	GameManager.configure_dice(aura_points_min, aura_points_max)
	board.dark_pin_hit.connect(func() -> void: camera.add_trauma(dark_pin_shake))
	launcher.ball_type_selected.connect(func(index: int, _type: BallType) -> void:
		hud.show_ball_selection(launcher.arsenal, index))
	hud.show_ball_selection(launcher.arsenal, launcher.selected_index)
	board.dark_pin_hit.connect(GameManager.trigger_sudden_death)
	board.pockets_slid.connect(GameManager.swap_finished)
	GameManager.mode_changed.connect(_on_mode_changed)
	GameManager.round_cleared.connect(_on_round_cleared)
	shop.next_round_requested.connect(GameManager.start_next_round)
	GameManager.configure_rounds(round_1_target, target_growth)
	GameManager.start_game(max_health, health_per_ball, debug_start_points)  # emits NORMAL -> picks the first dark pin


func _on_launcher_ball_fired(muzzle_global_position: Vector2, velocity: Vector2, scene: PackedScene) -> void:
	board.spawn_ball(board.to_local(muzzle_global_position), velocity, scene)


## Waits out a dice roll and the banner, then opens the shop.
func _on_round_cleared(_round_number: int, _round_score: int, _round_target: int) -> void:
	while GameManager.dice_state == GameManager.DiceState.ROLLING:
		await GameManager.dice_state_changed
	await get_tree().create_timer(round_clear_delay).timeout
	if GameManager.state == GameManager.State.ROUND_CLEARED:
		shop.open(launcher.arsenal)


func _on_mode_changed(mode: int) -> void:
	match mode:
		GameManager.Mode.SUDDEN_DEATH_PENDING:
			# However the run started (dark pin or the debug button), no dark pin during it.
			board.clear_dark_pin()
		GameManager.Mode.SWAP_IN:
			board.slide_pockets(board.sudden_death_pockets)
		GameManager.Mode.SWAP_OUT:
			board.slide_pockets(board.pockets)
		GameManager.Mode.NORMAL:
			board.choose_dark_pin()


## Puts an aura pin on the board once the score reaches the next dice threshold.
func _on_score_changed(score: int) -> void:
	if GameManager.state == GameManager.State.PLAYING 			and GameManager.dice_state == GameManager.DiceState.NONE 			and score >= GameManager.next_aura_score:
		spawn_aura_pin()


## Places a dice aura pin now (also used by the DICE PIN test button).
func spawn_aura_pin() -> void:
	if GameManager.state != GameManager.State.PLAYING 			or GameManager.dice_state != GameManager.DiceState.NONE:
		return
	var sides := pick_die_sides()
	if board.place_aura_pin(sides):
		GameManager.aura_pin_placed(sides)


## Picks d6 / d12 / d20 using the rarity weights.
func pick_die_sides() -> int:
	var total := maxf(d6_weight, 0.0) + maxf(d12_weight, 0.0) + maxf(d20_weight, 0.0)
	if total <= 0.0:
		return 6
	var r := randf() * total
	if r < d6_weight:
		return 6
	if r < d6_weight + d12_weight:
		return 12
	return 20


## Replaces the placed Board with another map, keeping its spot in the tree.
func _swap_board(scene: PackedScene) -> void:
	var new_board := scene.instantiate() as Board
	if new_board == null:
		push_warning("Main: 'map' must be a board scene (root uses board.gd).")
		return
	var old := board
	var index := old.get_index()
	new_board.position = old.position
	remove_child(old)
	old.queue_free()
	new_board.name = "Board"
	add_child(new_board)
	move_child(new_board, index)
	board = new_board


func _unhandled_input(event: InputEvent) -> void:
	if not debug_drops:
		return
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_RIGHT:
		return
	if mb.shift_pressed:
		var inner := board.get_inner_rect()
		for i in debug_burst_count:
			_drop_at(randf_range(inner.position.x, inner.end.x),
					randf_range(inner.position.y + 20.0, debug_drop_height + 60.0))
	else:
		_drop_at(board.to_local(get_global_mouse_position()).x, debug_drop_height)


func _drop_at(x: float, y: float) -> void:
	var inner := board.get_inner_rect().grow(-12.0)
	board.spawn_ball(Vector2(clampf(x, inner.position.x, inner.end.x), y), Vector2.ZERO)
