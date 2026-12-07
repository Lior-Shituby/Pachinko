# Pachinko

A vertical pachinko game built in **Godot 4.7** (GDScript). You play it as a run of rounds: fire
balls through a field of pins and hit each round's points target. Between rounds you spend your
points on special balls in the shop.

**Version:** v0.6.0 "Shop" · **Screen:** portrait 720×1080 · Everything is drawn in code, with no
external art.

---

## How it plays

- **Your health is your ammo.** Each round starts with 100 HP, and every ball costs 5 HP, so you
  get 20 shots.
- **Reach the target.** Round 1 needs 300 points, and each later round needs more. If you miss
  the target, the run is over.
- **Shop between rounds.** Points you earn are also your money. Spend them on limited special
  balls. Your final score counts everything you earned, including what you spent.
- **Pins fight back.** Every 3rd hit changes a pin's bounce, so no shot can be repeated forever.
- **Dark pin → Sudden Death.** The pocket row slides out like a track and a high-risk row slides
  in: one shot at 200 / 500 / 1000, with Death zones on both edges.
- **Aura pins → dice.** Hit a glowing pin and your next shot becomes a d6, d12 or d20. Its roll
  multiplies the next landing.

```
ROUND n ──target reached──▶ ROUND CLEARED ──▶ SHOP ──START──▶ ROUND n+1 (harder)
   └──target missed──▶ GAME OVER
```

## Balls

| Key | Ball | What it does | Shop price |
|---|---|---|---|
| 1 | Classic | The standard ball | free, unlimited |
| 2 | Block | A tumbling square that falls fast | 25 |
| 3 | Tomahawk | A spinning axe, heavy at the head | 25 |
| 4 | Rubber | Extra bouncy | 25 |
| 5 | Bomb | On its 3rd pin hit, blasts nearby balls away | 25 |
| 6 | Splitter | On its 2nd pin hit, splits into 3 balls | 80 |

Prices come from measurement, not guesses. A headless sim (`tools/price_sim.gd`) fires every ball
thousands of times on the real board. Each ball's price follows how many more points per shot it
earns than Classic.

## Controls

| Action | Input |
|---|---|
| Aim | Mouse, or ←/→ (A/D) |
| Charge / fire | Hold Space or left mouse, release to shoot |
| Pick a ball | 1–6 |
| Shop | Click BUY; START (or Space/Enter) begins the next round |

## Run it

1. Install [Godot 4.7](https://godotengine.org/download/) (the standard or .NET build).
2. Open `project.godot` in Godot.
3. Press **F5**.

To re-measure ball prices after changing a ball (about 5 minutes):

```
godot --headless --path . --fixed-fps 60 -s res://tools/price_sim.gd
```

## Project layout

```
scenes/        Main, Board, Ball, Peg, Pocket, Launcher (+ scenes/balls/ for special balls)
scripts/       one script per scene, plus game_manager.gd (the single autoload)
ui/            HUD, DiceRoll overlay, Shop overlay
tools/         price_sim.gd (headless pricing simulation)
docs/          design specs and build plans
```

More detail: [SUMMARY.md](SUMMARY.md) is the full state of the game.
[PLAN.md](PLAN.md) has the checklist and design decisions. [CHANGELOG.md](CHANGELOG.md) is the
version history. The [shop design spec](docs/superpowers/specs/2026-12-07-ball-shop-design.md)
explains how prices are measured.

---

## Roadmap: ideas for next updates

Nothing below is built yet. These are ideas to explore later.

### Next up (toward v1.0)

| Item | Why |
|---|---|
| Fill the 12 sound slots | Every hit, score and blast already has an empty audio slot |
| Hide the test buttons | SUDDEN DEATH / DICE PIN / END ROUND are for testing only |
| Tune how fast targets grow | ×1.35 per round is untested. Early numbers suggest even a good buyer stalls around round 4–5 |
| Give Block, Tomahawk, Rubber and Bomb a reason to buy | The sim found they score about the same as Classic. Only Splitter is clearly worth more |
| Rebalance the edge pockets | The 50-point edges catch 22% of random shots with only 14% of the floor |
| Keep the dark pin out of the top rows | Near the top center it triggers Sudden Death almost every shot |

### New twists

Big new mechanics, on the same scale as Sudden Death and the dice.

| Twist | Idea |
|---|---|
| **Boss rounds** | Every 5th round adds a rule, such as dead pins, shuffling pockets or Death zones in the normal row. Clearing it doubles the next shop's stock |
| **Bounty pocket** | One pocket is marked ×3 each round. When a ball lands in it, the bounty jumps to another pocket |
| **Combo streak** | Back-to-back landings in 20+ pockets build a growing multiplier. A 5-point pocket or a Death zone breaks it |
| **Weather** | Each round can roll a condition: wind that pushes balls sideways, low gravity, or fog that hides the lower pins |
| **Living pins** | New pin types: bumpers that kick, portal pairs, gold pins that pay per hit, glass pins that break |
| **Pocket conveyor** | The pocket row creeps sideways during a round, reusing the Sudden Death track slide |
| **Blessings & curses** | After each round, pick one of two deals, such as "+1 shop stock, but Death zones appear on the edges" |

### New balls

| Ball | What it does |
|---|---|
| **Piggy Bank** | Banks +1 point per pin hit and pays it all out on landing |
| **Snowball** | Grows with each hit and pays more the bigger it gets. The extra size makes narrow pockets harder to hit |
| **Painter** | The pocket it lands in pays ×2 for the rest of the round |
| **Gambler** | Flips a coin on landing: ×3 or ×0 |
| **Ghost** | Passes through the first 4 pin rows, then turns solid |
| **Magnet** | Near the bottom, is pulled gently toward the best pocket below |
| **Sticky** | Sticks to the first pin it touches for a moment, then drops straight down |
| **Drill** | Destroys the first pin it hits, opening a lane for the rest of the round |
| **Lightning** | Each pin hit arcs to 2 nearby pins, which can set off the dark or aura pin from afar |
| **Angel** | Immune to Death zones: insurance for Sudden Death |
| **Lucky Clover** | The next aura pin is guaranteed to be a d12 or d20 |
| **Echo** | When it lands, a free copy re-fires with the same aim and power |
| **Seed** | Plants a temporary pin where it first bounces |
| **Mirror** | Fires a twin that mirrors its aim on the other side of the board |
| **Cannonball** | Heavy and low-bounce. Plows other balls aside |

Each new ball gets priced by the same sim. The [shop design spec](docs/superpowers/specs/2026-12-07-ball-shop-design.md)
(section 9) has rough value estimates and three more ideas: Tax Collector, Feather and Wrench.

### Features to explore later

| Feature | Idea |
|---|---|
| **Charms** | Passive upgrades in the shop that last the whole run, for example "aura pins come 20% sooner" |
| **Random shop offers** | Once there are more than about 8 balls: 3 random offers per visit and a paid re-roll |
| **Daily run** | The same seed for everyone each day, with a local high-score table |
| **Unlocks** | New balls unlock across runs as you reach later rounds |
| **Run summary** | At game over: best shot, balls bought, rounds cleared, biggest dice roll |
| **Pause & settings** | Pause menu, volume, screen shake on/off |
| **More maps** | New pin layouts with their own pocket rows (a second map with angled wall guides already exists) |
| **Web and touch** | A browser build and touch controls for phones |
