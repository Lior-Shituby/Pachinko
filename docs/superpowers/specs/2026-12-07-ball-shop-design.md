# Ball Shop + Rounds — Design (v0.6.0 "Shop")

**Date:** 2026-12-07 · **Status:** draft, waiting for approval · **Builds on:** v0.5.0 "Dice"
(see [SUMMARY.md](../../../SUMMARY.md), [PLAN.md](../../../PLAN.md))

---

## 1. Intent

Turn one long game into a **run of rounds**, with a **shop between rounds** where the player
buys special balls with the points they earned.

- Today all 6 ball types are free and unlimited, so picking one is a free choice.
  After this change, special balls cost points. Each pick becomes a decision.
- **Prices must reflect how much a ball actually helps.** A ball that earns twice as much as
  another should cost about twice as much. Prices come from measured test runs, not guesses.
- Classic stays free and unlimited. Every other ball is **limited**: you own a count, and firing
  one uses one up.

## 2. Goals, non-goals, anti-goals

**Goals**
1. Round loop: fixed HP per round → reach the points target → shop → harder round.
2. Two scores: **Total** (everything ever earned, the final result) and **Current** (spendable).
3. A shop screen between rounds that sells all 5 special balls.
4. Prices set from a repeatable test (a headless simulation), so they can be re-measured
   whenever a ball changes.
5. A list of new ball ideas for later (section 9).

**Non-goals (not now)**
- Random shop offers, re-rolls, sales. Every ball is offered on every visit (the user's call: "for now").
- Saving coins or balls between runs. A run ends at game over.
- Selling balls back, or buying HP / upgrades in the shop.
- Any new ball types (only the ideas list).

**Anti-goals (a failure even if it works)**
- One ball is clearly the best deal, so everyone buys only that.
- Round 1 feels hard. It should be passable with Classic alone.
- The shop interrupts play. It only appears between rounds.

## 3. The rules

### Round loop

```
ROUND n starts: HP refilled to 100 (20 shots), round score = 0, target shown
      │
      ▼
PLAYING — fire balls; every landing adds to round score, current score and total score
      │  HP < cost of one ball AND no ball still falling
      ▼
round score ≥ target? ──no──▶ GAME OVER (shows total score + round reached)
      │ yes
      ▼
ROUND CLEARED banner (~1.5 s) ──▶ SHOP (game paused) ──START──▶ ROUND n+1 (higher target)
```

- Only points **earned this round** count toward the target. Spending never affects it.
- The round ends only after the last ball has landed (same rule as today's game over).
- Points earned after the target is passed still count. They make more money for the shop.
- If the dice roll overlay is still on screen when the round ends, the banner waits until the roll finishes.

### The three numbers

| Number | Goes up when | Goes down when | Shown |
|---|---|---|---|
| **Total score** | any points are earned | never | Shop header, game over (the final result) |
| **Current score** | any points are earned | you buy a ball | HUD (big), shop |
| **Round score** | points earned this round | resets to 0 each round | HUD, as `312 / 560` with a progress bar |

The dice multiplier multiplies the points, and those multiplied points count toward all three.

### Pockets: no more bonus balls

Set `bonus_balls = 0` on every pocket in `Board.tscn` (data only, so the bonus code stays):

| Row | Before | After |
|---|---|---|
| Normal | `50 · 5 · 10 +1 · 20 · 100 +2 · 20 · 10 +1 · 5 · 50` | `50 · 5 · 10 · 20 · 100 · 20 · 10 · 5 · 50` |
| Sudden Death | `DEATH · 200 · 500 +2 · 1000 +3 · 500 +2 · 200 · DEATH` | `DEATH · 200 · 500 · 1000 · 500 · 200 · DEATH` |

A Death area still costs 50% of max HP (50 HP = 10 shots). That makes Sudden Death a real
gamble now, because HP can no longer be won back during a round.

### Special balls (inventory)

- You start a run with **0** of each special ball. Classic (key 1) is always available.
- Firing a special ball uses 1 from your stock. It **still costs 5 HP** like any shot:
  HP = how many shots you get; the shop = what kind of shot.
- At 0 owned, the ball's chip greys out and shows `×0`. Its number key does nothing, and if it
  was selected, the launcher switches back to Classic.
- Unused balls carry into the next round. Splitter pieces stay free, as today.
- The thrown die (dice twist) never uses up a special ball, even if one is selected.

### What carries between rounds

| Thing | Carries? |
|---|---|
| Current score, total score, owned balls | Yes |
| Board: pin bounce shifts, dark pin, aura pin | Yes (the board is not rebuilt) |
| A pending dice multiplier | Yes (it applies to the next landing, even in the next round) |
| A Sudden Death that started but whose shot wasn't fired | Yes (the first shot of the next round is the Sudden Death shot) |
| HP | No, refilled to max |

## 4. The shop screen

Opens automatically after **ROUND CLEARED**. The game is paused underneath.

```
┌──────────────────── ROUND 2 CLEARED ────────────────────┐
│   Round score  612 / 410  ✓          Total score  1,348 │
│                                                          │
│   POINTS TO SPEND:  1,048                                │
│                                                          │
│   [■]  BLOCK      tumbles, falls fast    35   own 0   [BUY] │
│   [⚒]  TOMAHAWK   spins, head-heavy      40   own 1   [BUY] │
│   [◎]  RUBBER     extra bouncy           30   own 0   [BUY] │
│   [●]  BOMB       blasts nearby balls    30   own 2   [BUY] │
│   [∴]  SPLITTER   1 ball becomes 3       75   own 0   [BUY] │
│                                    stock left: 3 / 3     │
│                                                          │
│              NEXT ROUND · target 550      [ START ▶ ]    │
└──────────────────────────────────────────────────────────┘
```

- One row per special ball, in arsenal order: icon (from `BallType.draw_icon`), name, short
  description (`BallType.description`), price, owned count, stock left this visit, BUY.
- BUY is greyed when you can't afford it or the stock is 0.
- No selling and no undo (non-goal).
- Controls: mouse for BUY. START or Space/Enter begins the next round.
- Prices above are **placeholders** (section 6).

## 5. How it's built

### Approaches considered

| # | Approach | Trade-off | Verdict |
|---|---|---|---|
| 1 | **Shop overlay in Main**: `ui/Shop.tscn` (CanvasLayer, pauses the tree, like `DiceRoll`); round logic in `GameManager`; price/stock on `BallType` | Reuses the patterns already in the project; board continuity is free | **Chosen** (Claude's call; the user left the "how" to Claude) |
| 2 | Shop as a separate scene (change scene between rounds) | Board, dark pin and dice state rebuilt every round; more plumbing | Dropped |
| 3 | Separate `ShopManager` autoload | Breaks the spec's "one GameManager autoload" rule | Dropped |

### Changes by file

| File | Change |
|---|---|
| `scripts/game_manager.gd` | Rounds, the three scores, inventory, round-end check (details below) |
| `scripts/ball_type.gd` | `@export var limited: bool = true` (Classic: false), `@export var price: int`, `@export var stock_per_visit: int` (0 = unlimited) |
| `scenes/Launcher.tscn` | Set price / stock on the 6 arsenal entries; Classic `limited = false` |
| `scripts/launcher.gd` | Refuse to fire a limited type with 0 owned; spend 1 on fire; fall back to Classic at 0; number keys ignore types with 0 owned |
| `scripts/arsenal_bar.gd` | `×N` owned count on each limited chip; grey out at 0 |
| `ui/Shop.tscn` + `scripts/shop.gd` | **New.** The shop overlay (section 4). Gets the arsenal from Main; calls `GameManager.buy()`; emits `next_round_requested` |
| `scripts/main.gd` | Wire: `round_cleared` → open shop; shop `next_round_requested` → `GameManager.start_next_round()`; round target settings; aura check uses total score |
| `ui/HUD.tscn` + `scripts/hud.gd` | Round line `ROUND 2 · 312 / 560` + progress bar; big number = current score; "ROUND CLEARED" banner; game over shows total + round reached |
| `scenes/Board.tscn` | All `bonus_balls` → 0 (section 3) |
| `PLAN.md`, `SUMMARY.md`, `CHANGELOG.md` | Update to v0.6.0, as the project does each version |

### GameManager additions

```
enum State { PLAYING, ROUND_CLEARED, SHOP, GAME_OVER }

var score            # TOTAL score (kept as `score` so dice/aura logic keeps working)
var current_score    # spendable
var round_score      # earned this round
var round_number     # 1-based
var round_target
var owned: Dictionary  # BallType -> int

signal current_score_changed(current_score)
signal round_changed(round_number, round_target)       # a new round started
signal round_score_changed(round_score, round_target)
signal round_cleared(round_number, round_score, round_target)
signal inventory_changed(ball_type, count)

start_game()           # also: round 1, current/round score 0, owned cleared
start_next_round()     # HP = max, round_score = 0, round_number += 1, new target, state = PLAYING
buy(type, price) -> bool          # spend current_score, owned[type] += 1
get_owned(type) -> int
use_special(type) -> bool         # called by Launcher on fire
_check_round_end()     # replaces _check_game_over(): HP < cost and no ball falling
                       #   → round_score >= target ? ROUND_CLEARED : GAME_OVER
```

- `add_pocket_score()` adds the (multiplied) points to all three scores.
- Round targets come from Main (`configure_rounds(base, growth)`), the same way `configure_dice` does.
- `can_launch()` is false unless state is `PLAYING`.

### Round target settings (Main → "Rounds" group)

| Setting | Draft | How to set it for real |
|---|---|---|
| `round_1_target` | 300 (measured: **300**, pooled over two runs, see section 6) | ~60% of the **median** Classic-only round (20 shots, no bonus balls), from the sim |
| `target_growth` | ×1.35 per round, rounded to 10 | Untested draft (prices and `round_1_target` come from the sim, this does not). Check that a player who buys well reaches round 5–7 and one who never buys loses around round 3–4 |

Draft targets: 300 · 410 · 550 · 740 · 1000 · 1350 … (`snappedi(round_1_target × growth^(n−1), 10)`)

## 6. Pricing: how costs follow the bonus

### The principle

A special ball replaces one Classic shot (same 5 HP). So **a ball's value is how many more
points it earns per shot than Classic.** Price is proportional to that value:

```
value  = extra points per shot vs Classic   (measured, see below)
price  = max(price_floor, round_to_5(price_factor × value))
```

- `price_factor` (draft **1.5**): buying a ball costs more current score than the ball earns
  back. So buying turns current score into **round score** (to reach the target), but it never
  creates an endless money loop.
- `price_floor` (draft **25**): every special ball costs something, even one with ~0 measured value.
- **Stock per visit** stops anyone stacking one ball: draft 3 of each, Splitter 2.

### Measuring value (the pricing sim)

A headless Godot script (`tools/price_sim.gd`) fires each ball type many times on the real board and pocket values
(no bonus balls). For each type it records:

1. **Random aim** — 600 shots (batches of 60), random aim (±75°) and power. Measures luck value.
2. **Best aim** — a grid of 15 aims × 4 powers, 20 shots each; keep the best cell. Measures
   **control** value (what a player who aims well gets). This is the number that gives Block,
   Rubber and Tomahawk their value, since they don't add points by themselves.
3. **Bomb** only: 60 volleys of 3 Classics (0.15 s apart) and a Bomb at 0.4 s, so the blast has
   balls to push, against 60 control volleys with a Classic in its place (same aims); value =
   change in the whole group's points. It replaces the Bomb's random-aim gain.

In the random-aim and best-aim runs each shot is measured alone: balls pass through each other and a Bomb's blast
pushes nothing. Each ball type (and each volley set) gets a fresh Main, so pin bounce shift
starts fresh.

`value = 0.5 × (random-aim gain) + 0.5 × (best-aim gain)`, each compared with Classic.
The sim prints a table (EV per shot, value, suggested price), each number with its standard
error (±SE); the best-aim SE leaves out the luck of picking the best of 60 cells. Runs are
seeded (default seed 1, `-- --seed=N` to change), so the same seed gives the same table and a
ball change can be re-measured against the same random draws. The builder copies the
suggested prices into `Launcher.tscn` and the table into this doc.

The same sim also gives the **median Classic-only round**, which sets `round_1_target`.

### Placeholder prices (before the sim ran)

| Ball | Why it's worth something | Draft price (replaced: see Measured below) |
|---|---|---|
| Block | Falls fastest, fewest bounces → easiest to aim | 35 |
| Tomahawk | Spin + heavy head → different, aimable paths | 40 |
| Rubber | Extra bouncy → reaches far pockets, but chaotic | 30 |
| Bomb | Pushes other falling balls; value depends on volleys | 30 |
| Splitter | 3 balls for one shot → ~3× Classic's points | 75 |

Expect the sim to show Splitter far ahead and Bomb near 0. If Bomb measures ≤ 0, it stays at
the floor. A buff for Bomb is a separate decision for later.

### Measured (2026-12-07)

Reference run, seed 1. Reproduce it exactly with this command (about 5 minutes; the default seed
is 1, so `-- --seed=1` gives the same output):

```
godot --headless --path . --fixed-fps 60 -s res://tools/price_sim.gd
```

```
PRICE SIM  seed 1
Bomb volleys (60 pairs): 106.8 vs 90.3 with a Classic -> gain 16.4 ±9.3 (replaces its random-aim gain)
BALL        EV_RANDOM   ±SE  EV_BEST   ±SE  VALUE   ±SE  PRICE
Classic          23.6   1.0     38.3   8.9    0.0     -      -
Block            24.2   1.1     45.5   8.4    3.9   6.1     25
Tomahawk         24.2   1.0     37.8   8.2    0.1   6.1     25
Rubber           23.0   1.0     36.3   7.4   -1.3   5.8     25
Bomb             24.4   1.0     41.0   9.3    9.6   7.9     25
Splitter         73.7   1.9     93.8  10.5   52.8   7.0     80
CLASSIC ROUND (20 shots): median 465 -> round_1_target 280
```

Applied: Splitter **80**, Block / Tomahawk / Rubber / Bomb **25** (the floor), `round_1_target` **300**.

Round target history (the first two runs were unseeded and gave the same prices):

| Run | Classic EV_RANDOM | Median-round line |
|---|---|---|
| 1 (unseeded) | 27.3 | `CLASSIC ROUND (20 shots): median 545 -> round_1_target 330` |
| 2 (unseeded) | 22.2 | `CLASSIC ROUND (20 shots): median 435 -> round_1_target 260` |
| seed 1 (reference) | 23.6 | `CLASSIC ROUND (20 shots): median 465 -> round_1_target 280` |

Applied 300 = pooled estimate of two runs; a single run varies by ±~15%. The seeded reference
run suggests 280, inside that range.

- Splitter earns ~3× Classic's points per shot, as expected (value 52.8 ±7.0).
- Block, Tomahawk, Rubber and Bomb are within about 1 SE of 0. They sit at the floor because
  their bonus can't be told apart from noise, not because it is proven to be 0. Even at
  value + 2 SE only Bomb would price above the floor (up to 40). Bomb's volley gain moved
  between runs (−1.7, −0.3, then +16.4 ±9.3 seeded).
- ±SE is the standard error of the mean, per shot (Bomb's gain: per volley pair). Classic's
  EV_RANDOM spread a little more across the three runs than ±1.0 suggests, so read the SEs as
  approximate.

## 7. Testing

Headless tests, like earlier phases:

1. Round flow: clear a round → shop opens and the tree is paused → START → HP 100, round score 0, target up.
2. Miss a target → game over shows total score and round reached.
3. Buy: current score drops, total doesn't, owned +1, stock −1; can't overspend or overbuy.
4. Fire a special: owned −1, HP −5; at 0 the launcher falls back to Classic.
5. Carry-overs: pending multiplier, an unfired Sudden Death, owned balls.
6. Pricing sim runs and prints its table.

**Test tools (hide before release):** an **END ROUND** button (sets HP to 0), and a Main →
Debug `start_points` value to start with money for testing the shop.

## 8. Left to the builder

- The shop's exact look (colors, fonts, spacing), following the existing HUD style.
- Exact wording on banners and buttons.
- Wiring details within the project's rules (signals, no reaching into other nodes, `@export` tunables).
- Running the pricing sim and filling in the real prices and round targets.

---

## 9. Ideas for future balls

Value tier = rough extra worth per shot: **$** ≈ up to 1 Classic shot · **$$** ≈ 1–3 shots ·
**$$$** ≈ 3+ shots. Each one gets priced by the same sim when it's built.

### Scorers — more points

| Ball | What it does | Tier |
|---|---|---|
| **Piggy Bank** | Banks +1 point per pin hit, pays it all on landing (on top of the pocket) | $$ |
| **Snowball** | Grows a little with each pin hit; the pocket pays ×(1 + 0.1 per growth). Bigger = harder to fit narrow pockets, so it balances itself | $$ |
| **Painter** | The pocket it lands in pays ×2 for the rest of the round (glows in the ball's color) | $$$ |
| **Gambler** | Flips a coin on landing: ×3 or ×0 | $ |
| **Tax Collector** | +3 points every time it touches another ball; made for volleys | $ |

### Control — go where you aim

| Ball | What it does | Tier |
|---|---|---|
| **Ghost** | Passes through the first 4 pin rows, then turns solid. Aim deep | $$ |
| **Feather** | Half gravity; drifts slowly and follows your aim closely | $ |
| **Magnet** | In the bottom 150 px, pulled gently toward the best pocket below it | $$$ |
| **Sticky** | Sticks to the first pin it touches for 0.8 s, then drops straight down | $$ |
| **Drill** | Destroys the first pin it hits for the rest of the round, opening a lane | $$ |

### Board and twist — play with the special systems

| Ball | What it does | Tier |
|---|---|---|
| **Lightning** | Each pin hit arcs to 2 nearby pins, which count as hit (advances bounce shift; can set off the dark or aura pin from afar) | $$ |
| **Wrench** | Every pin it touches goes back to its normal bounce (undoes the bounce shift) | $ |
| **Lucky Clover** | The next aura pin carries a d12 or d20 | $$$ |
| **Angel** | Immune to Death areas: lands there for 0 damage (and 0 points). Sudden Death insurance | $$ |
| **Echo** | When it lands, a free copy re-fires with the same aim and power. Bounce shift sends it somewhere else | $$$ |

Once the list grows past ~8 balls, switch the shop to **3 random offers per visit with a paid
re-roll** (the option set aside in section 2).
