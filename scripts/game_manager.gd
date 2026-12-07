extends Node
## Global game state (autoload "GameManager"): the run's rounds and scores,
## health, balls in play, the Sudden Death mode, and whether the game is over. Other nodes call its
## methods and listen to its signals; it never reaches into other nodes.
##
## Health is the ball supply: every launched ball costs health_per_ball HP.
## Bonus balls give that much HP back (never above max_health).
##
## The run is a series of rounds. A round ends when health can't buy another
## ball and the last ball has landed: reaching round_target clears it (shop,
## then the next round), missing it is game over. Three scores are kept:
## score (total, for the leaderboard), current_score (the shop wallet) and
## round_score (this round, compared to round_target).

signal score_changed(score: int)
signal health_changed(health: int, max_health: int)
## A ball landed in a scoring pocket. world_position = where (for effects).
signal ball_scored(points: int, bonus_balls: int, world_position: Vector2)
## A ball landed in a Death area.
signal death_hit(damage: int, world_position: Vector2)
signal mode_changed(mode: Mode)
signal game_started
signal game_over(final_score: int)
signal current_score_changed(current_score: int)
signal round_started(round_number: int, round_target: int)
signal round_score_changed(round_score: int, round_target: int)
## The round's target was reached.
signal round_cleared(round_number: int, round_score: int, round_target: int)
## The owned count of a limited ball type changed.
signal inventory_changed(ball_type: BallType, count: int)
## The dice cycle moved on (see DiceState). sides = the current die (6/12/20).
signal dice_state_changed(dice_state: DiceState, sides: int)
## The thrown die landed: play the roll. result is already decided.
signal dice_roll_started(sides: int, result: int)
## A landing used up the multiplier (points or Death damage were multiplied).
signal multiplier_used(multiplier: int, sides: int, world_position: Vector2)

enum State { PLAYING, ROUND_CLEARED, SHOP, GAME_OVER }

## NORMAL -> (dark pin hit) -> SUDDEN_DEATH_PENDING (wait for board to clear)
## -> SWAP_IN (track slides) -> SUDDEN_DEATH (one shot) -> SWAP_OUT -> NORMAL
enum Mode { NORMAL, SUDDEN_DEATH_PENDING, SWAP_IN, SUDDEN_DEATH, SWAP_OUT }

## NONE -> (score reaches next_aura_score) AURA (aura pin on the board)
## -> (pin hit) DIE_LOADED (next shot is a die) -> (fired) DIE_IN_PLAY
## -> (die lands) ROLLING (overlay) -> MULTIPLIER (x roll on the next landing) -> NONE
enum DiceState { NONE, AURA, DIE_LOADED, DIE_IN_PLAY, ROLLING, MULTIPLIER }

## Total points over the whole run.
var score: int = 0
## Points to spend in the shop.
var current_score: int = 0
## Points scored in this round.
var round_score: int = 0
var round_number: int = 1
var round_target: int = 300
## How many of each limited BallType the player owns (BallType -> int).
var owned: Dictionary = {}
var health: int = 100
var max_health: int = 100
var health_per_ball: int = 5
## Balls currently on the board.
var balls_in_play: int = 0
var state: State = State.PLAYING
var mode: Mode = Mode.NORMAL

var dice_state: DiceState = DiceState.NONE
## The current die: 6, 12 or 20 (0 = none yet).
var dice_sides: int = 0
## The last roll (also the pending multiplier while in MULTIPLIER).
var last_roll: int = 0
## The score at which the next aura pin appears.
var next_aura_score: int = 0

var _sudden_death_shot_taken: bool = false
var _aura_min_points: int = 500
var _aura_max_points: int = 1000
var _multiplier_just_used: bool = false
var _first_target: int = 300
var _target_growth: float = 1.35


## How many points apart aura pins appear (set before start_game).
func configure_dice(aura_min_points: int, aura_max_points: int) -> void:
	_aura_min_points = maxi(aura_min_points, 1)
	_aura_max_points = maxi(aura_max_points, _aura_min_points)


## The round targets: first_target, then x growth each round (set before start_game).
func configure_rounds(first_target: int, growth: float) -> void:
	_first_target = maxi(first_target, 1)
	_target_growth = maxf(growth, 1.0)


## The points needed to clear round n (1-based), rounded to the nearest 10.
func target_for_round(n: int) -> int:
	return roundi(_first_target * pow(_target_growth, n - 1) / 10.0) * 10


## p_start_points is a shop wallet head start (current_score only).
func start_game(p_max_health: int = 100, p_health_per_ball: int = 5, p_start_points: int = 0) -> void:
	max_health = maxi(p_max_health, 1)
	health_per_ball = maxi(p_health_per_ball, 1)
	health = max_health
	score = 0
	current_score = maxi(p_start_points, 0)
	round_score = 0
	round_number = 1
	round_target = target_for_round(round_number)
	balls_in_play = 0
	owned.clear()
	state = State.PLAYING
	mode = Mode.NORMAL
	_sudden_death_shot_taken = false
	dice_state = DiceState.NONE
	dice_sides = 0
	last_roll = 0
	next_aura_score = randi_range(_aura_min_points, _aura_max_points)
	score_changed.emit(score)
	current_score_changed.emit(current_score)
	round_started.emit(round_number, round_target)
	round_score_changed.emit(round_score, round_target)
	health_changed.emit(health, max_health)
	mode_changed.emit(mode)
	dice_state_changed.emit(dice_state, dice_sides)
	game_started.emit()


## The round was cleared: go to the shop.
func open_shop() -> void:
	if state == State.ROUND_CLEARED:
		state = State.SHOP


## Starts the next round (from ROUND_CLEARED or SHOP) with full health. Dice and
## Sudden Death state carry over untouched.
func start_next_round() -> void:
	if state != State.ROUND_CLEARED and state != State.SHOP:
		return
	health = max_health
	round_score = 0
	round_number += 1
	round_target = target_for_round(round_number)
	state = State.PLAYING
	health_changed.emit(health, max_health)
	round_started.emit(round_number, round_target)
	round_score_changed.emit(round_score, round_target)
	_advance_mode()


## Debug: drain health and run the round-end check.
func debug_end_round() -> void:
	if state != State.PLAYING:
		return
	health = 0
	health_changed.emit(health, max_health)
	_check_round_end()


## How many of a limited ball type the player owns.
func get_owned(type: BallType) -> int:
	return owned.get(type, 0)


## Buys one ball of a limited type with current points. Only in the shop.
func buy(type: BallType) -> bool:
	if state != State.SHOP or not type.limited or current_score < type.price:
		return false
	current_score -= type.price
	owned[type] = get_owned(type) + 1
	current_score_changed.emit(current_score)
	inventory_changed.emit(type, owned[type])
	return true


## Uses up one owned ball of a limited type. False if none are left.
func use_special(type: BallType) -> bool:
	if get_owned(type) <= 0:
		return false
	owned[type] -= 1
	inventory_changed.emit(type, owned[type])
	return true


## How many balls the current health buys.
func get_balls_left() -> int:
	return health / health_per_ball


func can_launch() -> bool:
	if state != State.PLAYING or health < health_per_ball:
		return false
	match mode:
		Mode.NORMAL:
			return true
		Mode.SUDDEN_DEATH:
			# One ball at a time, and the run is a single shot.
			return not _sudden_death_shot_taken and balls_in_play == 0
		_:
			return false  # waiting or the track is moving


## Pays for one ball. Returns false if it can't be launched right now.
func try_use_ball() -> bool:
	if not can_launch():
		return false
	health -= health_per_ball
	health_changed.emit(health, max_health)
	if mode == Mode.SUDDEN_DEATH:
		_sudden_death_shot_taken = true
	return true


## Called by every Ball when it enters the board.
func ball_entered_play() -> void:
	balls_in_play += 1


## Called by every Ball when it leaves the board (pocket, or fell out).
func ball_left_play() -> void:
	balls_in_play = maxi(balls_in_play - 1, 0)
	if _check_round_end():
		return
	_advance_mode()


## Called by a scoring Pocket when it catches a ball.
## A pending dice multiplier multiplies the points (not the bonus balls).
func add_pocket_score(points: int, bonus_balls: int, world_position: Vector2) -> void:
	if state != State.PLAYING:
		return
	var multiplier := _take_multiplier(world_position)
	var gained := points * multiplier
	score += gained
	current_score += gained
	round_score += gained
	_reschedule_aura_if_used()
	score_changed.emit(score)
	current_score_changed.emit(current_score)
	round_score_changed.emit(round_score, round_target)
	if bonus_balls > 0:
		health = mini(health + bonus_balls * health_per_ball, max_health)
		health_changed.emit(health, max_health)
	ball_scored.emit(points * multiplier, bonus_balls, world_position)


## Called by a Death Pocket when it catches a ball.
## damage_percent is a share of max health (50 = half of 100 HP).
## A pending dice multiplier multiplies the damage too.
func apply_death(damage_percent: float, world_position: Vector2) -> void:
	if state != State.PLAYING:
		return
	var multiplier := _take_multiplier(world_position)
	_reschedule_aura_if_used()
	var damage := roundi(max_health * damage_percent / 100.0) * multiplier
	health = maxi(health - damage, 0)
	health_changed.emit(health, max_health)
	death_hit.emit(damage, world_position)


# --- Dice -------------------------------------------------------------------

## An aura pin was put on the board (by Main) with this die.
func aura_pin_placed(sides: int) -> void:
	if dice_state != DiceState.NONE:
		return
	dice_sides = sides
	_set_dice_state(DiceState.AURA)


## A ball hit the aura pin: the next shot will be a die.
func aura_pin_hit() -> void:
	if dice_state == DiceState.AURA:
		_set_dice_state(DiceState.DIE_LOADED)


## True when the next launched ball must be the die.
func next_shot_is_die() -> bool:
	return dice_state == DiceState.DIE_LOADED


## The launcher fired the die.
func die_launched() -> void:
	if dice_state == DiceState.DIE_LOADED:
		_set_dice_state(DiceState.DIE_IN_PLAY)


## The die landed: decide the roll and start the roll overlay.
func die_landed() -> void:
	if dice_state != DiceState.DIE_IN_PLAY:
		return
	last_roll = randi_range(1, maxi(dice_sides, 1))
	_set_dice_state(DiceState.ROLLING)
	dice_roll_started.emit(dice_sides, last_roll)


## The roll overlay finished: the multiplier waits for the next landing.
func dice_roll_finished() -> void:
	if dice_state == DiceState.ROLLING:
		_set_dice_state(DiceState.MULTIPLIER)


## The pending multiplier (1 if none).
func get_pending_multiplier() -> int:
	return last_roll if dice_state == DiceState.MULTIPLIER else 1


func _take_multiplier(world_position: Vector2) -> int:
	if dice_state != DiceState.MULTIPLIER:
		return 1
	var multiplier := maxi(last_roll, 1)
	_multiplier_just_used = true
	_set_dice_state(DiceState.NONE)
	multiplier_used.emit(multiplier, dice_sides, world_position)
	return multiplier


## The next aura pin comes 500-1000 points (configurable) after the multiplier
## is used (counted from the score after that landing, even for a roll of 1).
func _reschedule_aura_if_used() -> void:
	if not _multiplier_just_used:
		return
	_multiplier_just_used = false
	next_aura_score = score + randi_range(_aura_min_points, _aura_max_points)


func _set_dice_state(new_state: DiceState) -> void:
	dice_state = new_state
	dice_state_changed.emit(dice_state, dice_sides)


## The dark pin was hit: start a Sudden Death run (only from normal play).
func trigger_sudden_death() -> void:
	if state != State.PLAYING or mode != Mode.NORMAL:
		return
	_set_mode(Mode.SUDDEN_DEATH_PENDING)
	_advance_mode()


## Called when the pocket track has finished sliding.
func swap_finished() -> void:
	match mode:
		Mode.SWAP_IN:
			_sudden_death_shot_taken = false
			_set_mode(Mode.SUDDEN_DEATH)
		Mode.SWAP_OUT:
			_set_mode(Mode.NORMAL)


func restart() -> void:
	get_tree().reload_current_scene()


func _advance_mode() -> void:
	if state != State.PLAYING or balls_in_play > 0:
		return
	match mode:
		Mode.SUDDEN_DEATH_PENDING:
			_set_mode(Mode.SWAP_IN)
		Mode.SUDDEN_DEATH:
			if _sudden_death_shot_taken:
				_set_mode(Mode.SWAP_OUT)


func _set_mode(new_mode: Mode) -> void:
	mode = new_mode
	mode_changed.emit(mode)


## The round ends when health can't buy another ball AND the last ball has
## landed, because a ball still falling may hit a scoring pocket. Returns true
## if the round ended (cleared or game over).
func _check_round_end() -> bool:
	if state != State.PLAYING or health >= health_per_ball or balls_in_play > 0:
		return false
	if round_score >= round_target:
		state = State.ROUND_CLEARED
		round_cleared.emit(round_number, round_score, round_target)
	else:
		state = State.GAME_OVER
		game_over.emit(score)
	return true
