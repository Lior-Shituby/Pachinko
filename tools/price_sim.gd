extends SceneTree
## Pricing sim (dev tool, not part of the game). Fires every ball type in the
## launcher's arsenal many times on the real board and suggests shop prices
## from how many more points per shot each type earns than Classic, plus a
## round 1 target from the median Classic-only round. The method and the last
## measured table: docs/superpowers/specs/2026-12-07-ball-shop-design.md, section 6.
##
## Run (add "-- --quick" for a short smoke run whose numbers are too noisy to use,
## and/or "-- --seed=N" for another random seed; the default seed is DEFAULT_SEED):
##   godot --headless --path . --fixed-fps 60 -s res://tools/price_sim.gd
##
## A run is reproducible: the same seed gives the same output. Each stage (ball
## type, Bomb volleys, median round) reseeds from the run seed, so changing one
## ball doesn't change the random draws of the others.
##
## Balls go straight to Board.spawn_ball(), so no health is spent and the round
## never ends. The dark pin and the dice are switched off. Arsenal entry 0 is Classic.
##
## Single-shot runs (random aim, best aim) measure each shot on its own: balls
## pass through each other and a Bomb's blast pushes nothing. The Bomb's value
## comes from volleys instead, where everything collides.
##
## ±SE columns are standard errors of the mean. The best-aim SE covers only the
## chosen cell's own shots, not the luck of picking the best of many cells.

const DEFAULT_SEED := 1
## Shots per random-aim batch.
const RANDOM_BATCH := 60
## Best aim: the power levels tried at every aim.
const BEST_POWERS: Array[float] = [0.0, 0.33, 0.66, 1.0]
## Seconds between the shots of one batch, so repeats of one aim don't start on
## top of each other (pin bounce shift can then send them different ways).
const SHOT_GAP := 0.1
## Volley timing (seconds): three Classics, then the Bomb (or a control Classic).
const VOLLEY_TIMES: Array[float] = [0.0, 0.15, 0.3, 0.4]
const ROUND_SHOTS := 20
const ROUND_DRAWS := 2000
const PRICE_FACTOR := 1.5
const PRICE_FLOOR := 25
## round_1_target = this share of the median Classic-only round.
const TARGET_SHARE := 0.6
## A batch still running after this many seconds is cut short (its balls are removed).
const BATCH_TIMEOUT := 60.0

var run_seed := DEFAULT_SEED
var quick := false
var random_shots := 600
var best_aims := 15
var cell_shots := 20
var volleys := 60

var gm: Node
var main: Node
var board: Node
var launcher: Node
var balls_node: Node
## Single-shot mode: new balls (and Splitter pieces) ignore other balls.
var isolate := true
## Points per shot in the current batch (shot id -> points). Every ball carries
## its shot id as meta "shot"; Splitter pieces inherit it.
var shot_points := {}
var next_shot := 0
## Points of the catch a pocket is reporting right now (-1 = none).
var catching := -1
var timed_out := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--quick":
			quick = true
		elif arg.begins_with("--seed="):
			run_seed = arg.trim_prefix("--seed=").to_int()
	if quick:
		random_shots = 120
		best_aims = 3
		cell_shots = 5
		volleys = 10
	print("PRICE SIM  seed %d%s" % [run_seed, "  (quick)" if quick else ""])
	gm = root.get_node("GameManager")
	await _build_main()
	var names: Array[String] = []
	var scenes: Array[PackedScene] = []
	for type in launcher.arsenal:
		names.append(type.display_name)
		scenes.append(type.scene)

	var ev_random: Array[Dictionary] = []  # {mean, se}
	var ev_best: Array[Dictionary] = []    # {mean, se, aim, power}
	var classic_shots: Array[int] = []
	var bomb := -1
	for i in scenes.size():
		_reseed(i)
		await _build_main()  # fresh pins (bounce shift) for every type
		isolate = true
		var shots: Array[int] = await _random_aim(scenes[i])
		if i == 0:
			classic_shots = shots
		ev_random.append(_mean_se(shots))
		var best: Dictionary = await _best_aim(scenes[i])
		ev_best.append(best)
		print("%-10s random %5.1f ±%.1f/shot   best %5.1f ±%.1f/shot (aim %+.0f deg, power %.2f)"
				% [names[i], ev_random[i].mean, ev_random[i].se, best.mean, best.se, best.aim, best.power])
		if _is_bomb(scenes[i]):
			bomb = i

	var volley_gain := {}
	if bomb >= 0:
		# Both sets get the same seed: the same aims and powers, and as far as
		# possible the same pin bounce shifts, so the difference is the Bomb.
		_reseed(scenes.size())
		await _build_main()
		var with_bomb: Array[int] = await _volleys(_volley_plan(), scenes[bomb], scenes[0])
		_reseed(scenes.size())
		await _build_main()
		var control: Array[int] = await _volleys(_volley_plan(), scenes[0], scenes[0])
		var diffs: Array[int] = []
		for v in volleys:
			diffs.append(with_bomb[v] - control[v])
		volley_gain = _mean_se(diffs)
		print("%s volleys (%d pairs): %.1f vs %.1f with a Classic -> gain %.1f ±%.1f (replaces its random-aim gain)"
				% [names[bomb], volleys, _mean_se(with_bomb).mean, _mean_se(control).mean, volley_gain.mean, volley_gain.se])
	if timed_out > 0:
		print("WARNING: %d ball(s) never landed and were removed" % timed_out)

	print("BALL        EV_RANDOM   ±SE  EV_BEST   ±SE  VALUE   ±SE  PRICE")
	for i in scenes.size():
		var r: Dictionary = volley_gain if i == bomb else _diff(ev_random[i], ev_random[0])
		var b := _diff(ev_best[i], ev_best[0])
		var value: float = 0.5 * r.mean + 0.5 * b.mean
		var value_se: float = 0.5 * sqrt(r.se * r.se + b.se * b.se)
		var price := "-" if i == 0 else str(maxi(PRICE_FLOOR, snappedi(PRICE_FACTOR * value, 5)))
		var se_text := "-" if i == 0 else "%.1f" % value_se
		print("%-12s%9.1f%6.1f  %7.1f%6.1f  %5.1f%6s  %5s"
				% [names[i], ev_random[i].mean, ev_random[i].se, ev_best[i].mean, ev_best[i].se, value, se_text, price])
	_reseed(scenes.size() + 1)
	var median := _median_round(classic_shots)
	print("CLASSIC ROUND (%d shots): median %d -> round_1_target %d"
			% [ROUND_SHOTS, roundi(median), snappedi(TARGET_SHARE * median, 10)])
	print("SIM DONE")
	quit()


## Each stage gets its own seed, derived from the run seed.
func _reseed(stage: int) -> void:
	seed(run_seed * 1000 + stage)


## Replaces Main with a fresh one, with the dark pin and the dice switched off.
func _build_main() -> void:
	if main:
		main.queue_free()
		await process_frame
	main = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await process_frame
	board = main.board
	launcher = main.launcher
	balls_node = board.get_node("Balls")
	board.clear_dark_pin()
	gm.next_aura_score = 1_000_000_000
	balls_node.child_entered_tree.connect(_on_ball_added)
	for pocket in board.active_row.get_pockets():
		pocket.ball_caught.connect(_on_ball_caught)
		pocket.body_entered.connect(_on_pocket_body_entered)


## Points of each of random_shots shots at random aim and power.
func _random_aim(scene: PackedScene) -> Array[int]:
	var points: Array[int] = []
	var limit: float = launcher.max_aim_degrees
	while points.size() < random_shots:
		var n := mini(RANDOM_BATCH, random_shots - points.size())
		points.append_array(await _batch(scene, n, func() -> Vector2:
			return Vector2(deg_to_rad(randf_range(-limit, limit)), randf())))
	return points


## The best cell of a grid of evenly spaced aims x BEST_POWERS, cell_shots each.
## Returns {mean, se} of that cell's shots, plus its aim (degrees) and power.
func _best_aim(scene: PackedScene) -> Dictionary:
	var best := {"mean": -INF}
	var limit: float = launcher.max_aim_degrees
	for a in best_aims:
		var aim_deg := lerpf(-limit, limit, float(a) / (best_aims - 1))
		for power in BEST_POWERS:
			var shot := Vector2(deg_to_rad(aim_deg), power)
			var cell := _mean_se(await _batch(scene, cell_shots, func() -> Vector2: return shot))
			if cell.mean > best.mean:
				best = cell
				best["aim"] = aim_deg
				best["power"] = power
	return best


## Fires n shots SHOT_GAP apart (aim_power() gives each one's aim in radians
## and power 0..1), waits for the board to clear and returns each shot's points.
func _batch(scene: PackedScene, n: int, aim_power: Callable) -> Array[int]:
	shot_points.clear()
	var before: int = gm.score
	var ids: Array[int] = []
	for k in n:
		var shot: Vector2 = aim_power.call()
		ids.append(_fire(scene, shot.x, shot.y))
		await _wait(SHOT_GAP)
	await _wait_clear()
	var points: Array[int] = []
	var sum := 0
	for id in ids:
		points.append(shot_points[id])
		sum += shot_points[id]
	if sum != gm.score - before:
		print("WARNING: shots add up to %d points, the score grew by %d" % [sum, gm.score - before])
	return points


## Random aims and powers for every volley (4 shots each).
func _volley_plan() -> Array:
	var plan := []
	var limit: float = launcher.max_aim_degrees
	for v in volleys:
		var shots: Array[Vector2] = []
		for k in VOLLEY_TIMES.size():
			shots.append(Vector2(deg_to_rad(randf_range(-limit, limit)), randf()))
		plan.append(shots)
	return plan


## Points of each volley; the last ball of each volley is `last`, the rest Classic.
## Collisions on: the balls (and the Bomb's blast) push each other.
func _volleys(plan: Array, last: PackedScene, classic: PackedScene) -> Array[int]:
	isolate = false
	var points: Array[int] = []
	for shots in plan:
		shot_points.clear()
		var before: int = gm.score
		var t := 0.0
		for k in VOLLEY_TIMES.size():
			await _wait(VOLLEY_TIMES[k] - t)
			t = VOLLEY_TIMES[k]
			_fire(last if k == VOLLEY_TIMES.size() - 1 else classic, shots[k].x, shots[k].y)
		await _wait_clear()
		points.append(gm.score - before)
	return points


## Spawns one ball the way the launcher would fire it, without spending health.
## Returns its shot id.
func _fire(scene: PackedScene, aim: float, power: float) -> int:
	launcher.aim_angle = aim
	launcher.power = power
	var velocity: Vector2 = launcher.get_aim_direction() * launcher.get_launch_speed()
	var ball: Node = board.spawn_ball(board.to_local(launcher.get_muzzle_position()), velocity, scene)
	launcher.power = 0.0
	var id := next_shot
	next_shot += 1
	ball.set_meta("shot", id)
	shot_points[id] = 0
	return id


func _wait(seconds: float) -> void:
	for f in roundi(seconds * Engine.physics_ticks_per_second):
		await physics_frame


## Waits until every ball has landed (or BATCH_TIMEOUT passes).
func _wait_clear() -> void:
	for f in roundi(BATCH_TIMEOUT * Engine.physics_ticks_per_second):
		if balls_node.get_child_count() == 0:
			return
		await physics_frame
	timed_out += balls_node.get_child_count()
	for ball in balls_node.get_children():
		ball.queue_free()
	await process_frame


func _on_ball_added(node: Node) -> void:
	node.spawn_group_requested.connect(_on_spawn_group)
	if isolate:
		# Ball.gd sets its collision mask in _ready, so this waits for it.
		node.ready.connect(_isolate.bind(node), CONNECT_ONE_SHOT)


func _isolate(ball: Node) -> void:
	ball.collision_mask = 1  # the world only, not other balls
	if "blast_strength" in ball:
		ball.blast_strength = 0.0


## Runs after Board has spawned the pieces: the only balls without a shot id
## are those pieces, and they belong to the source's shot.
func _on_spawn_group(source: Node, _scene: PackedScene, _pos: Vector2, _velocities: Array) -> void:
	for ball in balls_node.get_children():
		if not ball.has_meta("shot"):
			ball.set_meta("shot", source.get_meta("shot"))


## A pocket scored a ball. Its body_entered (connected after the pocket's own
## handler) follows right away and says which ball.
func _on_ball_caught(points: int, _bonus_balls: int) -> void:
	catching = points


func _on_pocket_body_entered(body: Node) -> void:
	if catching >= 0 and body.has_meta("shot"):
		var id: int = body.get_meta("shot")
		if shot_points.has(id):
			shot_points[id] += catching
	catching = -1


## {mean, se}: the mean of a list of numbers and its standard error.
func _mean_se(values: Array) -> Dictionary:
	var n := values.size()
	var mean := 0.0
	for v in values:
		mean += v
	mean /= n
	var squares := 0.0
	for v in values:
		squares += (v - mean) * (v - mean)
	return {"mean": mean, "se": sqrt(squares / (n - 1) / n) if n > 1 else 0.0}


## {mean, se} of a - b, for two independent measurements.
func _diff(a: Dictionary, b: Dictionary) -> Dictionary:
	return {"mean": a.mean - b.mean, "se": sqrt(a.se * a.se + b.se * b.se)}


## Median total of ROUND_DRAWS rounds of ROUND_SHOTS Classic shots, each drawn
## (with replacement) from the random-aim results.
func _median_round(shots: Array[int]) -> float:
	var sums: Array[int] = []
	for d in ROUND_DRAWS:
		var sum := 0
		for k in ROUND_SHOTS:
			sum += shots.pick_random()
		sums.append(sum)
	sums.sort()
	var mid := sums.size() >> 1  # ROUND_DRAWS is even: average the two middle sums
	return (sums[mid - 1] + sums[mid]) / 2.0


## True for a ball type that explodes (the same check Board.spawn_ball uses).
func _is_bomb(scene: PackedScene) -> bool:
	var ball := scene.instantiate()
	var result := ball.has_signal("exploded")
	ball.free()
	return result
