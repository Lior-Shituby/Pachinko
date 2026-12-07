# Pachinko v0.6.0 "Shop" — State of the Game

**Date:** 2026-12-07 · **Engine:** Godot 4.7 (GDScript) · **Screen:** portrait 720×1080 (window 600×900)

**Status:** v0.6.0 "Shop" is built and headless-tested; it is waiting on your in-editor test.
All planned phases plus the ball arsenal and the shop are in. **Missing for 1.0:** sounds (12 empty
slots), a balance pass, and hiding the test buttons.

Version history: [CHANGELOG.md](CHANGELOG.md) · Live checklist and design decisions:
[PLAN.md](PLAN.md) · Original spec: [Project_idea.md](Project_idea.md)

---

## The game in one paragraph

A vertical pachinko board played in **rounds**. You aim a launcher at the top and fire balls through
a field of pins into scoring pockets at the bottom. **Your health is your ammo:** every ball costs
5 of your 100 HP, and nothing refills it during a round. Reach the round's **points target** to
clear it, then spend your points in the **shop** on limited special balls before a harder round.
Pins change their bounce as they get hit, so no shot can be repeated forever. A
hidden-in-plain-sight **dark pin** slides in a high-risk **Sudden Death** row (huge prizes in the
middle, Death on the edges). Glowing **aura pins** turn your next shot into a **thrown die** whose
roll multiplies the next landing. You pick from **6 ball types** with the number keys; five of
them have to be bought.

## Controls

| Action | Input |
|---|---|
| Aim | Mouse, or ←/→ (A/D) |
| Charge / fire | Hold Space or left mouse, release to shoot |
| Pick a ball | 1–6 (number row or keypad); a special with 0 left does nothing |
| Shop | Mouse on BUY; START (or Space/Enter) begins the next round |
| Restart after game over | PLAY AGAIN button (or Space) |

## A round, step by step

1. A round starts with **100 HP** (20 balls), round score 0 and a **target** (round 1: 300).
   Pick a ball type, aim, charge and fire.
2. The ball bounces through 161 pins (they flash on every hit) into one of 9 pockets.
3. The pocket pays points (no bonus balls). They add to your round, current and total scores.
   Big pockets burst and shake the screen.
4. **Hit the dark pin** → Sudden Death: one shot at `200 / 500 / 1000` with Death zones on the sides.
5. **Every 500–1000 total points** an aura pin appears → hit it → throw the die → roll → next landing × roll.
6. When health can't pay for another ball and nothing is still falling, the round ends:
   - round score ≥ target → **ROUND CLEARED** banner → **shop** → START → next round (HP refilled,
     higher target).
   - round score < target → **GAME OVER**: total score, the round you reached, PLAY AGAIN.

```
ROUND n ──target reached──▶ ROUND CLEARED ──▶ SHOP (game paused) ──START──▶ ROUND n+1
   └──target missed──▶ GAME OVER
```

---

## Systems

### Board and pins
- **14 rows × 12 columns** of staggered pins (161), generated from Inspector values. The layout
  updates live in the editor.
- Side walls sit against the outermost pins, so no ball can slip straight down a wall.
- **Pin bounce shift:** every 3rd hit, a pin's bounce jumps to a random value from dead (0.0) to
  springy (0.6). Orange ring = springier, grey = deader. The same shot ×12 landed in 11
  different places.
- **Stuck nudge:** a ball that stays within 6 px for 3 s gets a random push.
- **Two maps:** Board.tscn (default, plain walls) and BoardWallGuides.tscn (angled wall guides).
  Switch with Main → `Map`.

### Special pins
| Pin | Looks like | When hit |
|---|---|---|
| **Dark pin** (always one) | Black, pulsing purple glow | Starts Sudden Death; a new one appears after the run |
| **Aura pin** (every 500–1000 pts) | Spinning ring + "d6/d12/d20" label in rarity color | Your next shot becomes the die |

### Launcher
- Aim up to 75° either side of straight down; full charge in 0.9 s; speed 150–900 px/s.
- Dotted flight preview that matches the real path (tinted when a die is loaded).
- 0.12 s cooldown. A **red ring** means locked (Sudden Death waiting or sliding).

### Pockets
| Row | Layout (left → right) |
|---|---|
| Normal | `50 · 5 · 10 · 20 · 100 · 20 · 10 · 5 · 50` |
| Sudden Death | `DEATH · 200 · 500 · 1000 · 500 · 200 · DEATH` |

Narrower pockets pay more. No pocket gives bonus balls (every `bonus_balls` is 0; the code is
still there). A Death area costs 50% of max health, and HP can't be won back, so it is a real gamble.

### Health and rounds
- 100 HP per round, refilled at the start of each round; each ball costs 5 HP. Nothing refills it
  during a round.
- The round ends after the last falling ball has landed, then it is cleared or it is game over.

### Rounds and scores
| Number | Goes up when | Goes down when | Shown |
|---|---|---|---|
| **Total score** | any points are earned | never | Shop, game over (the final result); sets when aura pins appear |
| **Current score** | any points are earned | you buy a ball | HUD (big number), shop |
| **Round score** | points earned this round | resets each round | HUD line `ROUND 2 · 312 / 560` + progress bar |

- Targets: `round_1_target` 300, × 1.35 per round, rounded to 10 → **300 · 410 · 550 · 740 …**
- Only points earned this round count toward the target; spending never changes it.
- Carries over: current/total score, owned balls, the board (bounce shifts, dark and aura pin), a
  pending dice multiplier, an unfired Sudden Death. HP does not (refilled).

### The shop
Opens after ROUND CLEARED, game paused. One row per special ball: icon, name, description, price,
owned, stock left this visit, BUY (greyed when you can't afford it or the stock is 0). No selling,
no undo.

| Ball | Price | Stock per visit |
|---|---|---|
| Block | 25 | 3 |
| Tomahawk | 25 | 3 |
| Rubber | 25 | 3 |
| Bomb | 25 | 3 |
| Splitter | 80 | 2 |

- You start a run with 0 of each special. Classic (key 1) is free and unlimited.
- A special shot still costs 5 HP and uses one ball. At 0 the chip greys out (`×0`), its key does
  nothing and the launcher falls back to Classic. The thrown die never uses one up.
- **Prices come from a measurement**, not guesses: a ball's value is how many more points per shot
  it earns than Classic, and `price = max(25, round_to_5(1.5 × value))`. See below.

### The pricing sim (`tools/price_sim.gd`)
A seeded headless run that fires every ball many times on the real board (random aim, best aim,
and Bomb volleys), then prints a table of value and suggested price, plus the median Classic-only
round that informs `round_1_target` (seeded run: 280; 300 is the average of the two unseeded runs (330, 260), spec §6). Same seed = same table. Method and the last measured table:
[the design spec](docs/superpowers/specs/2026-12-07-ball-shop-design.md), section 6.

```
godot --headless --path . --fixed-fps 60 -s res://tools/price_sim.gd
```

About 5 minutes. Add `-- --seed=N` for another seed, `-- --quick` for a short smoke run (numbers
too noisy to use). Re-run it whenever a ball changes.

### Sudden Death (dark pin)
1. The launcher locks; balls already falling land in the normal pockets.
2. The bottom row **slides out to the left like a track** as the Sudden Death row slides in (1.6 s).
3. You get **exactly one shot**.
4. The normal row slides back and a new dark pin is picked.

### Dice (the twist)
| Die | Rarity | Color | Chance |
|---|---|---|---|
| d6 | Rare | Blue | 60% |
| d12 | Epic | Purple | 30% |
| d20 | Legendary | Orange | 10% |

1. An aura pin appears every 500–1000 points (one dice cycle at a time).
2. Any ball hits it → **the next shot is a thrown die** (a square in the rarity color; 5 HP as normal).
3. The die lands (scores its pocket normally) → **the game pauses, the screen darkens, the die
   tumbles** while numbers spin and slow down.
4. The result lands with a **flash, rotating light rays and a burst** in the rarity color: "×N".
5. **The next ball to land** scores **points × N**. This includes Sudden Death prizes, and a Death
   area's damage is multiplied too. The multiplied points count toward all three scores.
6. The die never uses up a special ball, even if one is selected.

### Ball arsenal (keys 1–6)
| Key | Ball | What it does |
|---|---|---|
| 1 | Classic | The standard ball |
| 2 | Block | A tumbling square; fastest to fall (~3.8 s) |
| 3 | Tomahawk | A small spinning axe, heavy at the head |
| 4 | Rubber | Extra bouncy; slowest to fall (~6.8 s) |
| 5 | Bomb | On its 3rd pin hit, blasts balls within 240 px away, then keeps falling |
| 6 | Splitter | On its 2nd pin hit, splits into 3 smaller balls (2 extra are free) |

Classic is free; the other five are bought in the shop (prices above). Ideas for future balls:
spec section 9.

### Game feel
- Pins flash and pop on every hit; pockets glow on a catch.
- Floating text: "+points" (gold for 100+), "−N HP", "×N!".
- Particle bursts and screen shake for 50+ point pockets, scaling up to the Sudden Death prizes.
- Death: red burst, heavy shake, red screen flash. Dark pin: purple burst, shake, purple flash.
  Bomb: shake. Dice: full-screen roll.
- **12 sound slots, all empty** (pin hits will get random pitch and speed-based volume):

| Scene | Sound nodes |
|---|---|
| Ball.tscn (all balls) | HitSound |
| Launcher.tscn | FireSound |
| Pocket.tscn | ScoreSound, DeathSound |
| Board.tscn | SlideSound, DarkPinSound, AuraPinSound |
| balls/BombBall.tscn · balls/SplitterBall.tscn | BlastSound · SplitSound |
| ui/HUD.tscn | GameOverSound |
| ui/DiceRoll.tscn | TickSound, ResultSound |

---

## Test tools (hide before release)

| Tool | Where | Does |
|---|---|---|
| **SUDDEN DEATH** button | Under the score | Starts a Sudden Death run now |
| **DICE PIN** button | Next to it | Puts an aura pin on the board now |
| **END ROUND** button | Next to them | Sets HP to 0, so the round ends now (cleared or game over) |
| Debug Drops (off) | Main → Debug | Right-click = free ball, Shift + right-click = 25 balls |
| Debug Start Points (0) | Main → Debug | Start a run with this much spendable score, to test the shop |

Hide the buttons: select **HUD** in Main.tscn → Debug → untick all three.

## Where to tune things (Inspector)

| Select | Settings |
|---|---|
| **Board.tscn → Board** | Pin layout and colors, `Pockets`, `Sudden Death Pockets`, `Slide Time`, `Preview Sudden Death`, walls |
| **Peg.tscn** | Pin bounce/friction/size, Bounce shift, Hit flash |
| **Ball.tscn** + **scenes/balls/** | Bounce, friction, spin, stuck nudge, hit sound; each ball's own values (blast radius, split count…) |
| **Launcher** (in Main.tscn) | Aim limit, speeds, charge, cooldown, preview, **`Arsenal`** list (each entry: `limited`, `price`, `stock_per_visit`, `description`), `Dice Scene` |
| **Main.tscn → Main** | `Max Health`, `Health Per Ball`, `Map`, **Rounds** (`round_1_target`, `target_growth`, `round_clear_delay`), **Debug** (`debug_start_points`, drops), **Dice** (points between aura pins, rarity weights), shake for bomb/dark pin |
| **Camera2D** (in Main.tscn) | Shake size, fade speed, which pocket values shake |
| **HUD** (in Main.tscn) | Health colors, screen flash colors, banner time, test buttons (Debug: `show_sudden_death_button`, `show_dice_pin_button`, `show_end_round_button`) |
| **tools/price_sim.gd** | Not in the editor: run it from a terminal to re-measure prices (see "The pricing sim") |
| **ui/DiceRoll.tscn → Overlay** | Roll time, result hold time, darkness, die size |
| Any pocket entry | Points, bonus balls, width, color, `Is Death`, `Damage Percent` |

To drop a ball type, remove its entry from Launcher → `Arsenal` (keys follow list order).

---

## How it's built

```
GameManager (autoload) ── the three scores, rounds + targets, owned balls, health, balls in play,
                          Sudden Death mode, dice state, multiplier
   │ signals                                     ▲ calls
   ▼                                             │
HUD · Effects · ShakeCamera · DiceRoll      Pockets · Balls · Launcher
   (only listen)                                 │
                         Main ── wires the scenes: Launcher → Board (spawn), Board → GameManager
                                 (dark/aura pin hits, slides), GameManager → Board (slide rows,
                                 pick special pins), round cleared → Shop → next round,
                                 aura pin timing, shake triggers
```

```
res://scenes/         Main, Board, BoardWallGuides, Ball (Classic), Peg, Pocket, Launcher
res://scenes/balls/   BlockBall, AxeBall, RubberBall, BombBall, SplitterBall, SplitterPiece, DiceBall
res://ui/             HUD.tscn, DiceRoll.tscn, Shop.tscn
res://scripts/        game_manager (autoload), main, board, ball, peg, pocket, pocket_data, pocket_row,
                      launcher, hud, arsenal_bar, ball_type, effects, floating_text, shake_camera,
                      burst_particles, blast_effect, dice_info, dice_roll, shop, sfx
res://tools/          price_sim.gd (pricing sim, dev only)
res://scripts/balls/  block_ball, axe_ball, bomb_ball, splitter_ball, dice_ball
```

Rules followed throughout: Godot 4 syntax only; tunables are `@export`; one autoload talking
through signals; no script reaches deep into other nodes; nothing renamed or moved.

---

## Test results (headless, all passing; the four new rows are from v0.6.0, the older rows from v0.5.0)

| Area | Result |
|---|---|
| Board | 30 straight drops beside the walls all hit a pin; none stuck |
| Launcher | 13/13; the preview matches the real path within 0.01 px |
| Pin bounce shift | Same shot ×12: 1 landing spot off → 11 spots on |
| Scoring / game over | 17/17; every ball reached a pocket; restart works |
| Sudden Death | All checks, 4 runs (lock, 1.62 s slide, one shot, prizes, −50 HP, game over at 0) |
| Test buttons | 12/12 |
| Ball arsenal | Every ball of every type reached a pocket (210 balls), 0 lost |
| Game feel | 23/23, twice (flash, bursts, shake, text, screen flash, sound pitch) |
| Dice | 25/25, 3 runs (odds 59/31/10%, pause + overlay, colors, ×points, ×Sudden Death, ×Death) |
| Rounds (`test_rounds.gd`) | 20/20 (targets 300/410/550/740, three scores, cleared / game over, carry-overs, no bonus pockets, END ROUND, start points) |
| Inventory (`test_inventory.gd`) | 15/15 (buy, owned counts, firing uses one, fall back to Classic, die uses none, new game clears) |
| HUD (`test_hud.gd`) | 10/10 (round line and bar, big number, banner, game over, END ROUND button) |
| Shop (`test_shop.gd`) | 24/24 (opens paused, buy / stock / afford limits, START, banner and shop wait for the die roll, restart closes it) |
| Performance | 250 balls at once ≈ 5.3 ms per frame (budget 16.7 ms) |

The headless tests were run on a scratch copy of the project (results above); they are not part of
the project folder.

---

## Known issues and open decisions

**Decide:**
1. **Which balls stay** in the arsenal (your call after playing).
2. **Dice payouts:** a d20 on a 1000 Sudden Death prize pays up to 20,000; a roll of 1 is a dud (×1).
3. **Splitter in Sudden Death** becomes 3 balls (3 chances at prizes, and at Death).
4. **Ball balance (from the pricing sim):** Block, Tomahawk, Rubber and Bomb measured within noise
   of Classic (no measurable extra points), so all four sit at the 25 floor. Only Splitter is
   clearly worth more (~3× Classic per shot (3.1× with random aim, 2.4× with the best aim)). Decide later: buff those four, or accept them as
   cheap variety.

**Known, with a fix ready:**
5. **Dark pin near the top center** triggers Sudden Death almost every shot (12 runs in one
   simulated game vs 3). Fix: keep it out of the top rows.
6. **Balls resting on pin tops** until the 3 s nudge (1–5 per 60 drops). Fix: let round balls roll.
7. **Edge pockets may be too easy:** the 50-point edges caught 22% of random shots with 14% of the floor.
8. **Check target_growth:** play or simulate whole runs; a player who buys well should reach round 5–7, one who never buys should lose around round 3–4. Rough sim numbers (median Classic round ≈ 465, two Splitters ≈ +106 per visit) suggest a good buyer may stall around round 4–5 with 1.35.

## Road to v1.0

1. Fill the 12 sound slots.
2. Balance pass on the items above.
3. Hide the test buttons (HUD → Debug).
4. Set the version in Godot (Project Settings → Application → Config → Version).
