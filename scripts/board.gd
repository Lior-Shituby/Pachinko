@tool
class_name Board
extends Node2D
## The pachinko board: background, walls, angled guides, the peg field and the
## scoring pockets. Everything is generated from the exported values below, and
## updates live in the editor when you change them.
##
## The pocket row sits on a "track": slide_pockets() swaps in a different
## layout by sliding the new row in from the right. One random pin is "dark";
## hitting it emits dark_pin_hit.

## The dark pin was hit (it turns back into a normal pin).
signal dark_pin_hit
## slide_pockets() finished.
signal pockets_slid
## A ball on the board exploded (a Bomb). For screen shake.
signal ball_exploded(global_pos: Vector2)
## A ball hit the dice aura pin (it turns back into a normal pin). sides = 6/12/20.
signal aura_pin_hit(sides: int)

## Color of the burst when the dark pin is hit.
@export var dark_pin_burst_color: Color = Color(0.85, 0.3, 1.0)

@export_group("Scenes")
@export var peg_scene: PackedScene:
	set(value):
		peg_scene = value
		_queue_rebuild()
@export var ball_scene: PackedScene
@export var pocket_scene: PackedScene:
	set(value):
		pocket_scene = value
		_queue_rebuild()

@export_group("Board")
@export var board_size: Vector2 = Vector2(720, 1080):
	set(value):
		board_size = value
		_queue_rebuild()
## Thickness of the ceiling, and of the side walls when Fit Walls To Pegs is off.
@export var wall_thickness: float = 24.0:
	set(value):
		wall_thickness = maxf(value, 1.0)
		_queue_rebuild()
## Moves the side walls in until they touch the outermost pins, so no ball can
## fall straight down a wall without hitting a pin. Off = walls at Wall Thickness.
@export var fit_walls_to_pegs: bool = true:
	set(value):
		fit_walls_to_pegs = value
		_queue_rebuild()
@export var background_color: Color = Color(0.09, 0.08, 0.17):
	set(value):
		background_color = value
		queue_redraw()
@export var wall_color: Color = Color(0.3, 0.26, 0.5):
	set(value):
		wall_color = value
		queue_redraw()
@export_range(0.0, 1.0, 0.01) var wall_bounce: float = 0.3:
	set(value):
		wall_bounce = value
		_queue_rebuild()
@export_range(0.0, 1.0, 0.01) var wall_friction: float = 0.05:
	set(value):
		wall_friction = value
		_queue_rebuild()

@export_group("Pegs")
@export_range(1, 40) var peg_rows: int = 14:
	set(value):
		peg_rows = value
		_queue_rebuild()
@export_range(1, 40) var peg_columns: int = 12:
	set(value):
		peg_columns = value
		_queue_rebuild()
## Distance between peg centers: x = within a row, y = between rows.
@export var peg_spacing: Vector2 = Vector2(56, 50):
	set(value):
		peg_spacing = value.max(Vector2(8, 8))
		_queue_rebuild()
## Y position of the first peg row.
@export var peg_field_top: float = 230.0:
	set(value):
		peg_field_top = value
		_queue_rebuild()
## How far odd rows shift sideways, as a fraction of x spacing (0.5 = classic zigzag).
@export_range(0.0, 1.0, 0.01) var row_stagger: float = 0.5:
	set(value):
		row_stagger = value
		_queue_rebuild()
## A pin must either touch a wall or leave at least this much room next to it.
## Pins in between are left out, because a ball would wedge there.
## Keep it a bit above the ball's diameter (18).
@export var min_wall_gap: float = 20.0:
	set(value):
		min_wall_gap = value
		_queue_rebuild()
## Peg colors from top row (left end) to bottom row (right end). Empty = Peg.tscn color.
@export var peg_gradient: Gradient:
	set(value):
		if peg_gradient and peg_gradient.changed.is_connected(_queue_rebuild):
			peg_gradient.changed.disconnect(_queue_rebuild)
		peg_gradient = value
		if peg_gradient:
			peg_gradient.changed.connect(_queue_rebuild)
		_queue_rebuild()

@export_group("Pockets")
## Normal pockets along the bottom, left to right. Each entry: points, bonus
## balls, relative width and color.
@export var pockets: Array[PocketData] = []:
	set(value):
		_unwatch(pockets)
		pockets = value
		_watch(pockets)
		_queue_rebuild()
## The layout that slides in for a Sudden Death run. Mark Death areas with Is Death.
@export var sudden_death_pockets: Array[PocketData] = []:
	set(value):
		_unwatch(sudden_death_pockets)
		sudden_death_pockets = value
		_watch(sudden_death_pockets)
		_queue_rebuild()
## Editor only: show the Sudden Death layout instead of the normal one, to tune it.
@export var preview_sudden_death: bool = false:
	set(value):
		preview_sudden_death = value
		_queue_rebuild()
## Seconds the track takes to slide one layout out and the next one in.
@export var slide_time: float = 1.6
## How tall the pocket row is. Pins stay above it.
@export var pocket_height: float = 110.0:
	set(value):
		pocket_height = maxf(value, 20.0)
		_queue_rebuild()
@export var divider_thickness: float = 6.0:
	set(value):
		divider_thickness = maxf(value, 1.0)
		_queue_rebuild()

@export_group("Guides")
## Short angled guides on the walls that push wall-sliding balls back into the pegs.
## Off = plain walls that balls just bounce off.
@export var wall_guides: bool = false:
	set(value):
		wall_guides = value
		_queue_rebuild()
## Adds a guide on rows where the wall-to-peg gap is wider than this.
@export var guide_min_gap: float = 34.0:
	set(value):
		guide_min_gap = value
		_queue_rebuild()
@export var guide_length: float = 26.0:
	set(value):
		guide_length = value
		_queue_rebuild()
## Angle below horizontal.
@export_range(5.0, 80.0, 1.0) var guide_angle_deg: float = 40.0:
	set(value):
		guide_angle_deg = value
		_queue_rebuild()
@export var guide_thickness: float = 6.0:
	set(value):
		guide_thickness = maxf(value, 1.0)
		_queue_rebuild()

## A pin this close to a wall (px) counts as touching it.
const WALL_TOUCH_TOLERANCE := 2.0

var _rebuild_queued: bool = false
var _wall_material: PhysicsMaterial
var _peg_radius: float = 6.0
var _left_face: float = 24.0   # inner face of the left wall (x)
var _right_face: float = 696.0  # inner face of the right wall (x)
## Thin rounded bars (guides, pocket dividers), for drawing: {from, to, thickness}.
var _rails: Array[Dictionary] = []
## How many wall guides were built (for checks / tests).
var guide_count: int = 0
## The pocket row currently in place (the one sliding in, during a slide).
var active_row: PocketRow
var _dark_pin: Peg
var _last_dark_pin: Peg
var _aura_pin: Peg
var _last_aura_pin: Peg
var _sliding: bool = false

@onready var _walls: Node2D = $Walls
@onready var _pegs: Node2D = $Pegs
@onready var _pockets: Node2D = $Pockets
@onready var _balls: Node2D = $Balls


func _ready() -> void:
	# Only show pocket rows inside the walls, so a row sliding in from the
	# right appears from behind the right wall.
	_pockets.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_pockets.draw.connect(_draw_pocket_mask)
	_rebuild()


## Spawns a ball at a position local to the board, with a starting velocity.
## scene = which ball type (empty = the board's default ball_scene).
func spawn_ball(local_position: Vector2, velocity: Vector2, scene: PackedScene = null) -> Ball:
	var ball_type_scene := scene if scene else ball_scene
	if ball_type_scene == null:
		push_warning("Board: no ball scene to spawn.")
		return null
	var ball := ball_type_scene.instantiate() as Ball
	if ball == null:
		push_warning("Board: %s is not a Ball scene." % ball_type_scene.resource_path)
		return null
	ball.position = local_position
	ball.linear_velocity = velocity
	ball.bounds = Rect2(global_position, board_size)
	ball.spawn_group_requested.connect(_on_ball_spawn_group_requested)
	if ball.has_signal("exploded"):
		ball.connect("exploded", func(pos: Vector2) -> void: ball_exploded.emit(pos))
	_balls.add_child(ball)
	return ball


## A ball (e.g. a Splitter) asked for extra balls next to it. The whole group
## ignores each other's collisions so they don't burst apart on spawn.
func _on_ball_spawn_group_requested(source: Ball, scene: PackedScene, global_pos: Vector2, velocities: Array) -> void:
	var group: Array[Ball] = [source]
	for v in velocities:
		var piece := spawn_ball(to_local(global_pos), v, scene)
		if piece:
			group.append(piece)
	for a in group:
		for b in group:
			if a != b:
				a.add_collision_exception_with(b)


## The playable area inside the walls, in board-local coordinates.
func get_inner_rect() -> Rect2:
	return Rect2(_left_face, wall_thickness,
			_right_face - _left_face, board_size.y - wall_thickness)


func _queue_rebuild() -> void:
	if not is_node_ready() or _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	_clear_children(_walls)
	_clear_children(_pegs)
	_clear_children(_pockets)
	_rails.clear()
	guide_count = 0
	_dark_pin = null
	_last_dark_pin = null
	_aura_pin = null
	_last_aura_pin = null
	active_row = null

	_wall_material = PhysicsMaterial.new()
	_wall_material.bounce = wall_bounce
	_wall_material.friction = wall_friction

	if peg_scene:
		var probe := peg_scene.instantiate() as Peg
		_peg_radius = probe.radius
		probe.free()
	_place_side_walls()
	_build_walls()
	_build_pegs_and_guides()
	var preview := Engine.is_editor_hint() and preview_sudden_death
	active_row = _build_row(sudden_death_pockets if preview else pockets)
	_pockets.queue_redraw()
	queue_redraw()


func _clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


## Works out where the inner faces of the side walls go.
func _place_side_walls() -> void:
	_left_face = wall_thickness
	_right_face = board_size.x - wall_thickness
	if fit_walls_to_pegs and peg_scene:
		# Touch the outer edge of the end pins on the full (even) rows.
		var half_span := (peg_columns - 1) * peg_spacing.x * 0.5 + _peg_radius
		_left_face = maxf(wall_thickness, board_size.x * 0.5 - half_span)
		_right_face = minf(board_size.x - wall_thickness, board_size.x * 0.5 + half_span)


func _build_walls() -> void:
	var w := board_size.x
	var h := board_size.y
	_add_wall_rect(Rect2(0, 0, _left_face, h))                    # left
	_add_wall_rect(Rect2(_right_face, 0, w - _right_face, h))     # right
	_add_wall_rect(Rect2(0, 0, w, wall_thickness))                # ceiling


func _add_wall_rect(rect: Rect2) -> void:
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	_add_static_body(shape, rect.get_center(), 0.0)


## A thin bar with rounded ends from -> to (wall guides, pocket dividers).
func _add_rail(from: Vector2, to: Vector2, thickness: float) -> void:
	var shape := CapsuleShape2D.new()
	shape.radius = thickness * 0.5
	shape.height = from.distance_to(to) + thickness
	# Capsules stand vertically by default; turn it to lie along from -> to.
	_add_static_body(shape, (from + to) * 0.5, (to - from).angle() - PI * 0.5)
	_rails.append({"from": from, "to": to, "thickness": thickness})


func _add_static_body(shape: Shape2D, pos: Vector2, rot: float) -> void:
	var body := StaticBody2D.new()
	body.position = pos
	body.rotation = rot
	body.collision_layer = 1
	body.collision_mask = 0
	body.physics_material_override = _wall_material
	var col := CollisionShape2D.new()
	col.shape = shape
	body.add_child(col)
	_walls.add_child(body)


func _build_pegs_and_guides() -> void:
	if peg_scene == null:
		return

	var peg_radius := _peg_radius
	var left := _left_face
	var right := _right_face
	var center_x := board_size.x * 0.5
	var first_x := center_x - (peg_columns - 1) * peg_spacing.x * 0.5
	# Pins stop above the pockets, leaving room for a ball to pass over the dividers.
	var lowest_pin_y := _pocket_top() - min_wall_gap - peg_radius

	for row in peg_rows:
		var y := peg_field_top + row * peg_spacing.y
		if y > lowest_pin_y:
			break
		var odd := row % 2 == 1
		# Odd rows get one extra slot so the zigzag reaches both walls; pegs that
		# end up too close to a wall are skipped below.
		var count := peg_columns + 1 if odd else peg_columns
		var row_start := first_x + ((row_stagger - 1.0) * peg_spacing.x if odd else 0.0)
		var color := _row_color(row)

		var leftmost := INF
		var rightmost := -INF
		for col in count:
			var x := row_start + col * peg_spacing.x
			if not _pin_fits(x - peg_radius - left) or not _pin_fits(right - x - peg_radius):
				continue
			var peg := peg_scene.instantiate() as Peg
			peg.position = Vector2(x, y)
			if color.a > 0.0:
				peg.color = color
			_pegs.add_child(peg)
			leftmost = minf(leftmost, x)
			rightmost = maxf(rightmost, x)

		if not wall_guides or leftmost == INF:
			continue
		_maybe_add_guide(y, left, leftmost - peg_radius, 1.0)
		_maybe_add_guide(y, right, rightmost + peg_radius, -1.0)


## gap = space between a pin's edge and a wall face. A pin may touch the wall
## (a ball sliding down rolls off its inner side) or leave room for a ball to pass.
## Anything in between would trap a ball between pin and wall.
func _pin_fits(gap: float) -> bool:
	return absf(gap) <= WALL_TOUCH_TOLERANCE or gap >= min_wall_gap


## side: +1 for the left wall (guide points right), -1 for the right wall.
func _maybe_add_guide(row_y: float, wall_x: float, peg_edge_x: float, side: float) -> void:
	var gap := absf(peg_edge_x - wall_x)
	if gap <= guide_min_gap:
		return
	var angle := deg_to_rad(guide_angle_deg)
	# Keep at least min_wall_gap between the guide tip and the nearest peg.
	var max_len := (gap - min_wall_gap - guide_thickness * 0.5) / cos(angle)
	var length := minf(guide_length, max_len)
	if length < 4.0:
		return
	var drop := length * sin(angle)
	var from := Vector2(wall_x, row_y - drop * 0.5)
	var to := from + Vector2(length * cos(angle) * side, drop)
	_add_rail(from, to, guide_thickness)
	guide_count += 1


func _pocket_top() -> float:
	return board_size.y - pocket_height if not pockets.is_empty() else board_size.y


## Builds one row of pockets from a layout and adds it under Pockets.
## The floor between the side walls is split by relative width, with a rounded
## divider between each pair.
func _build_row(layout: Array[PocketData]) -> PocketRow:
	var row := PocketRow.new()
	row.name = "PocketRow"
	_pockets.add_child(row)

	var list: Array[PocketData] = []
	for p in layout:
		if p:
			list.append(p)
	if pocket_scene == null or list.is_empty():
		return row

	var total := 0.0
	for p in list:
		total += maxf(p.width, 0.01)
	var top := _pocket_top()
	var span := _right_face - _left_face
	var x := _left_face
	var divider_color := wall_color.lightened(0.35)
	for i in list.size():
		var data := list[i]
		var w := span * maxf(data.width, 0.01) / total
		var pocket := pocket_scene.instantiate() as Pocket
		pocket.data = data
		pocket.size = Vector2(w - divider_thickness, pocket_height)
		pocket.position = Vector2(x + w * 0.5, top)
		row.add_child(pocket)
		x += w
		if i < list.size() - 1:
			# Runs past the bottom edge so a ball in a pocket can't slip sideways.
			row.add_divider(Vector2(x, top), Vector2(x, board_size.y + 40.0),
					divider_thickness, _wall_material, divider_color)
	return row


## Slides a new pocket layout in from the right while the current one leaves
## to the left, like a track. Emits pockets_slid when done.
func slide_pockets(layout: Array[PocketData]) -> void:
	if _sliding:
		push_warning("Board: slide_pockets() called while already sliding.")
		return
	_sliding = true
	var span := _right_face - _left_face
	var old_row := active_row
	var new_row := _build_row(layout)
	new_row.position.x = span
	active_row = new_row
	Sfx.play(get_node_or_null("SlideSound"))

	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(new_row, "position:x", 0.0, slide_time)
	if old_row:
		tween.tween_property(old_row, "position:x", -span, slide_time)
	tween.chain().tween_callback(func() -> void:
		if is_instance_valid(old_row):
			old_row.queue_free()
		_sliding = false
		pockets_slid.emit())


func is_sliding() -> bool:
	return _sliding


## Makes one random pin (not the previous one) the dark pin.
func choose_dark_pin() -> void:
	clear_dark_pin()
	var pick := _pick_free_pin(_last_dark_pin)
	if pick == null:
		return
	_dark_pin = pick
	_last_dark_pin = pick
	pick.is_dark = true
	pick.dark_hit.connect(_on_dark_pin_hit)


## Turns the dark pin (if any) back into a normal pin.
func clear_dark_pin() -> void:
	if is_instance_valid(_dark_pin):
		_dark_pin.is_dark = false
		if _dark_pin.dark_hit.is_connected(_on_dark_pin_hit):
			_dark_pin.dark_hit.disconnect(_on_dark_pin_hit)
	_dark_pin = null


func get_dark_pin() -> Peg:
	return _dark_pin if is_instance_valid(_dark_pin) else null


func _on_dark_pin_hit() -> void:
	var pin := _dark_pin
	clear_dark_pin()
	if pin:
		var burst := BurstParticles.new()
		burst.free_when_done = true
		add_child(burst)
		burst.position = pin.position
		burst.burst(dark_pin_burst_color, 40, 0.9, false)
		var sound := get_node_or_null("DarkPinSound") as Node2D
		if sound:
			sound.position = pin.position
			Sfx.play(sound)
	dark_pin_hit.emit()


func _watch(list: Array[PocketData]) -> void:
	for p in list:
		if p and not p.changed.is_connected(_queue_rebuild):
			p.changed.connect(_queue_rebuild)


func _unwatch(list: Array[PocketData]) -> void:
	for p in list:
		if p and p.changed.is_connected(_queue_rebuild):
			p.changed.disconnect(_queue_rebuild)


## Mask for the Pockets node: rows (and their particle bursts) are only visible
## between the side walls. It reaches up the whole board so bursts can fly high.
func _draw_pocket_mask() -> void:
	_pockets.draw_rect(Rect2(_left_face, 0.0, _right_face - _left_face, board_size.y + 60.0), Color.WHITE)


func _row_color(row: int) -> Color:
	if peg_gradient == null:
		return Color(0, 0, 0, 0)
	var t := 0.0 if peg_rows <= 1 else float(row) / float(peg_rows - 1)
	return peg_gradient.sample(t)


func _draw() -> void:
	var inner := get_inner_rect()
	draw_rect(inner, background_color)
	# Soft vertical shading toward the bottom.
	var bands := 8
	for i in bands:
		var band := Rect2(inner.position.x, inner.position.y + inner.size.y * i / bands,
				inner.size.x, inner.size.y / bands)
		draw_rect(band, Color(0, 0, 0, 0.035 * i))

	var w := board_size.x
	var h := board_size.y
	var t := wall_thickness
	var l := _left_face
	var r := _right_face
	for rect in [Rect2(0, 0, l, h), Rect2(r, 0, w - r, h), Rect2(0, 0, w, t)]:
		draw_rect(rect, wall_color)
	# Inner edge highlight.
	var edge := wall_color.lightened(0.35)
	draw_line(Vector2(l, t), Vector2(l, h), edge, 2.0)
	draw_line(Vector2(r, t), Vector2(r, h), edge, 2.0)
	draw_line(Vector2(l, t), Vector2(r, t), edge, 2.0)

	for rail in _rails:
		var a: Vector2 = rail.from
		var b: Vector2 = rail.to
		var th: float = rail.thickness
		draw_line(a, b, edge, th, true)
		draw_circle(a, th * 0.5, edge, true, -1.0, true)
		draw_circle(b, th * 0.5, edge, true, -1.0, true)


# --- Dice aura pin -----------------------------------------------------------

## Gives one random pin (not the dark pin, not the previous aura pin) a dice aura.
func place_aura_pin(sides: int) -> Peg:
	clear_aura_pin()
	var pick := _pick_free_pin(_last_aura_pin)
	if pick == null:
		return null
	_aura_pin = pick
	_last_aura_pin = pick
	pick.aura_sides = sides
	pick.aura_hit.connect(_on_aura_pin_hit)
	return pick


## Turns the aura pin (if any) back into a normal pin.
func clear_aura_pin() -> void:
	if is_instance_valid(_aura_pin):
		_aura_pin.aura_sides = 0
		if _aura_pin.aura_hit.is_connected(_on_aura_pin_hit):
			_aura_pin.aura_hit.disconnect(_on_aura_pin_hit)
	_aura_pin = null


func get_aura_pin() -> Peg:
	return _aura_pin if is_instance_valid(_aura_pin) else null


func _on_aura_pin_hit(sides: int) -> void:
	var pin := _aura_pin
	clear_aura_pin()
	if pin:
		var burst := BurstParticles.new()
		burst.free_when_done = true
		add_child(burst)
		burst.position = pin.position
		burst.burst(DiceInfo.color(sides), 50, 1.0, false)
		var sound := get_node_or_null("AuraPinSound") as Node2D
		if sound:
			sound.position = pin.position
			Sfx.play(sound)
	aura_pin_hit.emit(sides)


## A random pin that isn't special (dark / aura) and isn't `avoid`.
func _pick_free_pin(avoid: Peg) -> Peg:
	var pins: Array = _pegs.get_children().filter(func(p: Node) -> bool:
		return p != avoid and not p.is_dark and p.aura_sides == 0)
	if pins.is_empty():
		pins = _pegs.get_children().filter(func(p: Node) -> bool:
			return not p.is_dark and p.aura_sides == 0)
	return pins.pick_random() as Peg if not pins.is_empty() else null
