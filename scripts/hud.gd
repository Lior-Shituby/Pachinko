class_name Hud
extends CanvasLayer
## Score, health, the dice status, the Sudden Death banner and the game-over
## panel. Listens to GameManager; asks Main for test actions via signals.

## The DICE PIN test button was pressed.
signal debug_aura_requested

@export var health_high_color: Color = Color(0.35, 0.95, 0.5)
@export var health_mid_color: Color = Color(1.0, 0.85, 0.3)
@export var health_low_color: Color = Color(1.0, 0.35, 0.35)
## Seconds a Sudden Death result (+points / -HP) stays on the banner.
@export var result_time: float = 1.8

@export_group("Screen flash")
## Full-screen flash when a ball lands in a Death area.
@export var death_flash_color: Color = Color(1.0, 0.1, 0.15, 0.45)
## Flash when Sudden Death starts.
@export var sudden_death_flash_color: Color = Color(0.75, 0.2, 1.0, 0.3)
@export var flash_time: float = 0.45

@export_group("Debug")
## Shows a button that starts a Sudden Death run right away (for testing).
@export var show_sudden_death_button: bool = true
## Shows a button that puts a dice aura pin on the board right away (for testing).
@export var show_dice_pin_button: bool = true
## Shows a button that ends the round right away (for testing).
@export var show_end_round_button: bool = true

@onready var _score_label: Label = %ScoreLabel
@onready var _health_label: Label = %HealthLabel
@onready var _health_bar: ProgressBar = %HealthBar
@onready var _balls_hint: Label = %BallsHint
@onready var _banner: Control = %Banner
@onready var _banner_title: Label = %BannerTitle
@onready var _banner_text: Label = %BannerText
@onready var _game_over: Control = %GameOver
@onready var _final_score: Label = %FinalScore
@onready var _restart_button: Button = %RestartButton
@onready var _sudden_death_button: Button = %SuddenDeathButton
@onready var _arsenal_bar: ArsenalBar = %ArsenalBar
var _cleared_pending: bool = false
var _cleared_text: String = ""

@onready var _screen_flash: ColorRect = %ScreenFlash
@onready var _dice_status: Label = %DiceStatus
@onready var _dice_pin_button: Button = %DicePinButton
@onready var _end_round_button: Button = %EndRoundButton
@onready var _round_label: Label = %RoundLabel
@onready var _round_bar: ProgressBar = %RoundBar
@onready var _round_reached: Label = %RoundReached

var _bar_fill: StyleBoxFlat
var _result_timer: float = 0.0
var _flash_tween: Tween


func _ready() -> void:
	_bar_fill = (_health_bar.get_theme_stylebox("fill") as StyleBoxFlat).duplicate()
	_health_bar.add_theme_stylebox_override("fill", _bar_fill)

	GameManager.current_score_changed.connect(_on_score_changed)
	GameManager.round_started.connect(_on_round_started)
	GameManager.round_score_changed.connect(func(_s: int, _t: int) -> void: _update_round_line())
	GameManager.round_cleared.connect(_on_round_cleared)
	GameManager.dice_state_changed.connect(_on_dice_state_for_banner)
	GameManager.health_changed.connect(_on_health_changed)
	GameManager.mode_changed.connect(_on_mode_changed)
	GameManager.ball_scored.connect(_on_ball_scored)
	GameManager.death_hit.connect(_on_death_hit)
	GameManager.game_started.connect(_on_game_started)
	GameManager.game_over.connect(_on_game_over)
	_restart_button.pressed.connect(GameManager.restart)
	_sudden_death_button.pressed.connect(GameManager.trigger_sudden_death)
	_sudden_death_button.visible = show_sudden_death_button
	_dice_pin_button.pressed.connect(func() -> void: debug_aura_requested.emit())
	_dice_pin_button.visible = show_dice_pin_button
	_end_round_button.pressed.connect(GameManager.debug_end_round)
	_end_round_button.visible = show_end_round_button
	GameManager.dice_state_changed.connect(func(_s: int, _sides: int) -> void: _update_dice_status())
	GameManager.score_changed.connect(func(_score: int) -> void: _update_dice_status())
	GameManager.inventory_changed.connect(func(_t: BallType, _n: int) -> void: _arsenal_bar.queue_redraw())

	_game_over.hide()
	_banner.hide()
	_screen_flash.color = Color(0, 0, 0, 0)
	_on_score_changed(GameManager.current_score)
	_update_round_line()
	_on_health_changed(GameManager.health, GameManager.max_health)


func _process(delta: float) -> void:
	if _result_timer > 0.0:
		_result_timer -= delta
		if _result_timer <= 0.0:
			_on_mode_changed(GameManager.mode)


## Shows the ball arsenal with the selected type highlighted. Called by Main.
func show_ball_selection(types: Array, selected: int) -> void:
	_arsenal_bar.set_arsenal(types, selected)


## Flashes the whole screen with a color that fades out.
func flash_screen(col: Color) -> void:
	if _flash_tween:
		_flash_tween.kill()
	_screen_flash.color = col
	var clear := col
	clear.a = 0.0
	_flash_tween = create_tween()
	_flash_tween.tween_property(_screen_flash, "color", clear, flash_time)


func _on_score_changed(score: int) -> void:
	_score_label.text = str(score)


func _on_health_changed(health: int, max_health: int) -> void:
	_health_label.text = str(health)
	_health_bar.max_value = max_health
	_health_bar.value = health
	var share := float(health) / float(maxi(max_health, 1))
	var c := health_high_color if share > 0.5 else (health_mid_color if share > 0.25 else health_low_color)
	_bar_fill.bg_color = c
	_health_label.add_theme_color_override("font_color", c)
	var balls := GameManager.get_balls_left()
	_balls_hint.text = "%d BALL%s" % [balls, "" if balls == 1 else "S"]


func _on_round_started(_n: int, _t: int) -> void:
	_update_round_line()
	# The "ROUND CLEARED!" result must not linger into the next round.
	_result_timer = 0.0
	_on_mode_changed(GameManager.mode)


func _on_mode_changed(mode: int) -> void:
	_end_round_button.disabled = GameManager.state != GameManager.State.PLAYING
	_sudden_death_button.disabled = mode != GameManager.Mode.NORMAL \
			or GameManager.state != GameManager.State.PLAYING
	if mode == GameManager.Mode.SUDDEN_DEATH_PENDING:
		flash_screen(sudden_death_flash_color)
	if _result_timer > 0.0:
		return  # let the result show first
	match mode:
		GameManager.Mode.NORMAL:
			_banner.hide()
		GameManager.Mode.SUDDEN_DEATH_PENDING:
			_show_banner("SUDDEN DEATH!", "Waiting for the board to clear...")
		GameManager.Mode.SWAP_IN:
			_show_banner("SUDDEN DEATH!", "Here it comes...")
		GameManager.Mode.SUDDEN_DEATH:
			_show_banner("SUDDEN DEATH!", "One shot. Avoid the DEATH zones!")
		GameManager.Mode.SWAP_OUT:
			_show_banner("", "Back to normal...")


func _on_ball_scored(points: int, bonus_balls: int, _pos: Vector2) -> void:
	if GameManager.mode != GameManager.Mode.SUDDEN_DEATH:
		return
	var bonus := "  +%d HP" % (bonus_balls * GameManager.health_per_ball) if bonus_balls > 0 else ""
	_show_banner("+%d!" % points, "Jackpot run!" + bonus)
	_result_timer = result_time


func _on_death_hit(damage: int, _pos: Vector2) -> void:
	flash_screen(death_flash_color)
	_show_banner("DEATH!", "-%d HP" % damage)
	_result_timer = result_time


func _show_banner(title: String, text: String) -> void:
	_banner_title.text = title
	_banner_title.visible = title != ""
	_banner_text.text = text
	_banner.show()


func _update_round_line() -> void:
	var target := GameManager.round_target
	_round_label.text = "ROUND %d · %d / %d" % [GameManager.round_number, GameManager.round_score, target]
	_round_bar.max_value = maxi(target, 1)
	_round_bar.value = GameManager.round_score
	_end_round_button.disabled = GameManager.state != GameManager.State.PLAYING


func _on_round_cleared(_round: int, round_score: int, round_target: int) -> void:
	_end_round_button.disabled = true
	_cleared_text = "%d / %d" % [round_score, round_target]
	if GameManager.dice_state == GameManager.DiceState.ROLLING:
		_cleared_pending = true  # the banner waits until the roll overlay is done
		return
	_show_cleared_banner()


func _show_cleared_banner() -> void:
	_cleared_pending = false
	_show_banner("ROUND CLEARED!", _cleared_text)
	_result_timer = result_time


func _on_dice_state_for_banner(state: int, _sides: int) -> void:
	if _cleared_pending and state != GameManager.DiceState.ROLLING:
		_show_cleared_banner()


func _on_game_started() -> void:
	_cleared_pending = false
	_game_over.hide()
	_banner.hide()


func _update_dice_status() -> void:
	var sides := GameManager.dice_sides
	var col := DiceInfo.color(sides)
	var text := ""
	match GameManager.dice_state:
		GameManager.DiceState.NONE:
			var left := maxi(GameManager.next_aura_score - GameManager.score, 0)
			text = "DICE PIN IN %d PTS" % left
			col = Color(0.72, 0.66, 0.92)
		GameManager.DiceState.AURA:
			text = "%s d%d PIN ON THE BOARD!" % [DiceInfo.rarity(sides), sides]
		GameManager.DiceState.DIE_LOADED:
			text = "NEXT SHOT: THE d%d DIE" % sides
		GameManager.DiceState.DIE_IN_PLAY:
			text = "d%d ROLLS WHEN IT LANDS" % sides
		GameManager.DiceState.ROLLING:
			text = "ROLLING d%d..." % sides
		GameManager.DiceState.MULTIPLIER:
			text = "x%d ON THE NEXT LANDING" % GameManager.last_roll
	_dice_status.text = text
	_dice_status.add_theme_color_override("font_color", col)
	_dice_pin_button.disabled = GameManager.dice_state != GameManager.DiceState.NONE 			or GameManager.state != GameManager.State.PLAYING


func _on_game_over(final_score: int) -> void:
	_sudden_death_button.disabled = true
	_dice_pin_button.disabled = true
	_end_round_button.disabled = true
	_final_score.text = str(final_score)
	_round_reached.text = "REACHED ROUND %d" % GameManager.round_number
	_game_over.show()
	Sfx.play(get_node_or_null("GameOverSound"))
	_restart_button.grab_focus()
