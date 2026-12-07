class_name Shop
extends CanvasLayer
## Between-rounds shop. Opens after ROUND CLEARED, pauses the game, and lets the
## player spend current points on limited balls (limited stock per visit).
## START (or Space/Enter) closes it and asks Main for the next round.

signal next_round_requested

@export_group("Look")
@export var panel_color: Color = Color(0.12, 0.1, 0.22, 0.97)
@export var accent: Color = Color(0.75, 0.55, 1.0)
@export var dim_text: Color = Color(0.72, 0.66, 0.92)
@export var price_color: Color = Color(1, 0.9, 0.4)
@export var name_font_size: int = 20
@export var desc_font_size: int = 15
@export var price_font_size: int = 20
@export var detail_font_size: int = 16
@export var name_width: float = 110.0
@export var price_width: float = 50.0
@export var own_width: float = 60.0
@export var stock_width: float = 50.0
@export var icon_size: float = 36.0

var is_open: bool = false

var _stock: Dictionary = {}    # BallType -> stock left (-1 = unlimited)
var _rows: Dictionary = {}     # BallType -> {own, stock, buy}

@onready var _content: Control = %Content
@onready var _title: Label = %Title
@onready var _score_line: Label = %ScoreLine
@onready var _wallet: Label = %Wallet
@onready var _row_box: VBoxContainer = %Rows
@onready var _next_line: Label = %NextLine
@onready var _start: Button = %StartButton


## 1048 -> "1,048".
static func format_points(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_content.visible = false
	var panel := %Panel as PanelContainer
	var style := StyleBoxFlat.new()
	style.bg_color = panel_color
	style.set_border_width_all(3)
	style.border_color = accent
	style.set_corner_radius_all(18)
	style.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", style)
	_start.pressed.connect(_on_start_pressed)
	GameManager.current_score_changed.connect(func(_s: int) -> void: _refresh())
	GameManager.game_started.connect(_close)


## Opens the shop with one row per limited type in `types`.
func open(types: Array) -> void:
	_stock.clear()
	_rows.clear()
	for child in _row_box.get_children():
		_row_box.remove_child(child)
		child.queue_free()
	for type: BallType in types:
		if not type.limited:
			continue
		_stock[type] = type.stock_per_visit if type.stock_per_visit > 0 else -1
		_add_row(type)
	is_open = true
	_content.visible = true
	get_tree().paused = true
	GameManager.open_shop()
	_refresh()
	_start.grab_focus()


## Buys one ball if the stock allows it.
func try_buy(type: BallType) -> bool:
	if get_stock_left(type) == 0:
		return false
	if not GameManager.buy(type):
		return false
	if _stock[type] > 0:
		_stock[type] -= 1
	_refresh()
	return true


## Stock left this visit (-1 = unlimited).
func get_stock_left(type: BallType) -> int:
	return _stock.get(type, 0)


func get_buy_button(type: BallType) -> Button:
	return _rows[type].buy if _rows.has(type) else null


func _on_start_pressed() -> void:
	_close()
	next_round_requested.emit()


func _close() -> void:
	if not is_open:
		return
	is_open = false
	_content.visible = false
	get_tree().paused = false


func _refresh() -> void:
	if not is_open:
		return
	var gm := GameManager
	_title.text = "ROUND %d CLEARED" % gm.round_number
	_score_line.text = "ROUND SCORE %s / %s \u2713   TOTAL SCORE %s" % [
			format_points(gm.round_score), format_points(gm.round_target), format_points(gm.score)]
	_wallet.text = "POINTS TO SPEND: " + format_points(gm.current_score)
	_next_line.text = "NEXT ROUND \u00b7 TARGET " + format_points(gm.target_for_round(gm.round_number + 1))
	for type: BallType in _rows:
		var row: Dictionary = _rows[type]
		var left: int = _stock[type]
		row.own.text = "OWN %d" % gm.get_owned(type)
		row.stock.text = "\u221e" if left < 0 else "%d / %d" % [left, type.stock_per_visit]
		row.buy.disabled = left == 0 or gm.current_score < type.price


func _add_row(type: BallType) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var icon := _IconBox.new()
	icon.type = type
	icon.custom_minimum_size = Vector2(icon_size, icon_size)
	h.add_child(icon)
	h.add_child(_label(type.display_name.to_upper(), name_font_size, Color.WHITE, name_width))
	var desc := _label(type.description, desc_font_size, dim_text, 0)
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc.clip_text = true
	h.add_child(desc)
	h.add_child(_label(format_points(type.price), price_font_size, price_color, price_width, HORIZONTAL_ALIGNMENT_RIGHT))
	var own := _label("", detail_font_size, dim_text, own_width)
	h.add_child(own)
	var stock := _label("", detail_font_size, dim_text, stock_width)
	h.add_child(stock)
	var buy := Button.new()
	buy.text = "BUY"
	buy.focus_mode = Control.FOCUS_NONE  # keep keyboard focus on START (Space/Enter starts the round)
	buy.pressed.connect(func() -> void: try_buy(type))
	h.add_child(buy)
	_row_box.add_child(h)
	_rows[type] = {"own": own, "stock": stock, "buy": buy}


func _label(text: String, font_size: int, col: Color, min_w: float, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	l.custom_minimum_size.x = min_w
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


## Draws a ball type's icon inside a row.
class _IconBox extends Control:
	var type: BallType

	func _draw() -> void:
		if type:
			type.draw_icon(self, size * 0.5, size.x * 0.4)
