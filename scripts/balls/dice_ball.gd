class_name DiceBall
extends BlockBall
## The thrown die: a tumbling square in its rarity color (blue d6, purple d12,
## orange d20). It scores its pocket like any ball, then landing starts the
## dice roll (GameManager.die_landed). The launcher fires it automatically as
## the next shot after a ball hits the aura pin.

## Which die (6, 12 or 20). Read from GameManager when spawned.
var sides: int = 6

var _landed: bool = false


func _ready() -> void:
	if GameManager.dice_sides > 0:
		sides = GameManager.dice_sides
	color = DiceInfo.color(sides)
	super._ready()


## Called by a Pocket right after it scores this ball.
func on_landed() -> void:
	if _landed:
		return
	_landed = true
	GameManager.die_landed()


func _exit_tree() -> void:
	# Safety net: if the die ever leaves without a pocket, still roll.
	if not _landed and GameManager.state == GameManager.State.PLAYING \
			and GameManager.dice_state == GameManager.DiceState.DIE_IN_PLAY:
		_landed = true
		GameManager.die_landed()
	super._exit_tree()


func _draw() -> void:
	var h := side * 0.5
	# Rarity glow, then the die body.
	var glow := color
	glow.a = 0.35
	draw_rect(Rect2(-h - 3.0, -h - 3.0, side + 6.0, side + 6.0), glow)
	draw_rect(Rect2(-h, -h, side, side), color.darkened(0.45))
	draw_rect(Rect2(-h + 1.5, -h + 1.5, side - 3.0, side - 3.0), color.lightened(0.15))
	var ink := Color(0.08, 0.04, 0.12)
	if sides == 6:
		for p in [Vector2(-1, -1), Vector2(1, -1), Vector2.ZERO, Vector2(-1, 1), Vector2(1, 1)]:
			draw_circle(p * side * 0.25, side * 0.08, ink, true, -1.0, true)
	else:
		var font := ThemeDB.fallback_font
		var text := str(sides)
		var size := int(side * 0.62)
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		draw_string(font, Vector2(-w * 0.5, size * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
