# Pachinko — Build Plan

Spec: [Project_idea.md](Project_idea.md). Godot 4.7, GDScript.

**Current version: v0.6.0 "Shop"** — see [SUMMARY.md](SUMMARY.md) and [CHANGELOG.md](CHANGELOG.md).

## Progress

- [x] Phase 1: ball + pegs + walls dropping correctly (no UI)
- [x] Phase 2: launcher with aim and power
- [x] Phase 3: pin bounce shift (anti same-aim) + pockets, scoring, HUD, game over
- [x] Phase 3+: health system + dark pin → Sudden Death run
- [x] Phase 3.5: ball arsenal (keys 1–6) — built, tested by you in-game; decide what stays and what goes
- [x] Phase 4: game feel (flashes, particles, shake, floating text, sound slots)
- Snapshot of everything so far: [SUMMARY.md](SUMMARY.md)
- [x] Phase 5: the twist — dice (aura pin → thrown die → roll → multiplier) — built + headless-tested, waiting on your in-editor test
- [x] Phase 6: shop + rounds — built + headless-tested, waiting on your in-editor test.
  Design: [spec](docs/superpowers/specs/2026-12-07-ball-shop-design.md)

## Later (not scheduled)

- Let balls roll (`lock_rotation = false`, counter-rotate the highlight). Today a ball landing
  almost exactly on a pin top can sit ~3 s until the stuck nudge (1–5 per 60 straight drops;
  dead pins from the bounce shift make it a bit more common).
- Pocket balance: in a random-shot game the 50-pt edge pockets got 22% of landings with 14% of
  the width. Edges may be too easy for their value.
- Ball balance: the pricing sim measured Block, Tomahawk, Rubber and Bomb within noise of
  Classic (no measurable extra points), so all four sit at the 25 floor. Only Splitter is
  clearly worth more (~3× Classic per shot (3.1× with random aim, 2.4× with the best aim)). Decide: buff those four, or accept them as cheap
  variety.
- Check target_growth: play or simulate whole runs; a player who buys well should reach round 5–7, one who never buys should lose around round 3–4. Rough sim numbers (median Classic round ≈ 465, two Splitters ≈ +106 per visit) suggest a good buyer may stall around round 4–5 with 1.35.
- New ball ideas: spec §9 ([design](docs/superpowers/specs/2026-12-07-ball-shop-design.md)).
- Sudden Death frequency depends on where the dark pin lands: one simulated game had 12 runs in
  44 shots (dark pin near the top-center, which almost every shot hits), others had 3.

## Controls

- Aim: mouse, or ←/→ (A/D). Fire: hold Space or left mouse to charge, release to shoot.
- Debug (Main → Debug → `debug_drops`): right-click = drop one free ball, Shift + right-click = burst.
- Debug (testing only): **SUDDEN DEATH** button under the score starts a run right away; **DICE PIN**
  puts an aura pin on the board; **END ROUND** sets HP to 0 so the round ends now. Hide them with
  HUD → Debug (select the HUD node in Main.tscn).

## Sudden Death (added to Phase 3)

```
NORMAL ──dark pin hit──▶ PENDING (launcher locked, falling balls land normally)
   ▲                        │ board clear
   │                        ▼
SWAP_OUT ◀──shot landed── SUDDEN_DEATH (one shot) ◀──slide done── SWAP_IN (track slides ←)
   │ slide done
   ▼
NORMAL + new random dark pin
```

- Bottom during the run: `DEATH | 200 | 500 | 1000 | 500 | 200 | DEATH`
  (Board → Pockets → `Sudden Death Pockets`; tick `Preview Sudden Death` to see it in the editor).
- The track: the new row slides in from the right while the old one leaves left (`Slide Time` 1.6 s).
  Rows are clipped to the walls, so they appear from behind the right wall.
- Health replaces the ball count: 100 HP per round, each ball costs 5 HP (= 20 balls). No pocket
  gives bonus balls any more, so HP is not won back during a round. A Death area costs 50% of max
  health (50 HP). The round ends when health can't buy a ball and nothing is still falling.
  (The bonus-ball code is still there; every pocket's `bonus_balls` is just 0.)

## Ball arsenal (Phase 3.5)

| Key | Name | Scene | Price | Stock / visit | What it does |
|---|---|---|---|---|---|
| 1 | Classic | scenes/Ball.tscn | free | unlimited | The standard ball |
| 2 | Block | scenes/balls/BlockBall.tscn | 25 | 3 | 14 px square, rotates so it tips off pins |
| 3 | Tomahawk | scenes/balls/AxeBall.tscn | 25 | 3 | ~24 px axe (handle + blade shapes), head-heavy, thrown with 14 rad/s spin |
| 4 | Rubber | scenes/balls/RubberBall.tscn | 25 | 3 | Bounce 0.6 (vs 0.25) |
| 5 | Bomb | scenes/balls/BombBall.tscn | 25 | 3 | On its 3rd pin hit: pushes balls within 240 px away, then keeps falling |
| 6 | Splitter | scenes/balls/SplitterBall.tscn | 80 | 2 | On its 2nd pin hit: splits into 3 pieces (2 extra are free) |

- Pick with keys 1–6 (number row or keypad). The arsenal shows at the top center (with `×N` owned
  on each special); the launcher shows the loaded type.
- Specials are limited: you start a run with 0 and buy them in the shop. A special shot still costs
  5 HP. At 0 owned the chip greys out, its key does nothing, and the launcher goes back to Classic.
- The list lives on Launcher → `Arsenal` (BallType entries: name, scene, color, icon, `limited`,
  `price`, `stock_per_visit`, description). Remove an entry to drop a ball; key numbers follow the
  list order.
- "Hits" = distinct pin hits (the same pin within 0.15 s counts once).
- Splitter in Sudden Death becomes 3 balls in the Sudden Death row: 3 chances at the rewards and
  at the Death areas. The run ends when all of them have landed.

## Dice (Phase 5 — the twist)

```
Score passes 500–1000 pts ──▶ AURA: one pin glows (d6 60% · d12 30% · d20 10%)
Any ball hits it ──────────▶ DIE_LOADED: the next shot is a thrown die (a square, rarity color)
The die lands in a pocket ──▶ ROLLING: game pauses, screen darkens, die tumbles, numbers spin
Result ────────────────────▶ flash + rays + burst: d20 orange LEGENDARY / d12 purple EPIC / d6 blue RARE
Next ball to land ─────────▶ points × roll (Sudden Death prizes too; Death damage × roll too)
                             then the next aura pin is 500–1000 pts later
```

- The die costs a normal 5 HP, scores its own pocket without the multiplier, and never uses up a
  special ball.
- The multiplier is the rolled number (a 1 is ×1). It multiplies points and Death damage.
- Aura pins are timed on the **total** score (the one that never goes down).
- One dice cycle at a time; the aura pin stays until hit and is never the dark pin.
- HUD line under the buttons shows the dice state ("DICE PIN IN 340 PTS", "x17 ON THE NEXT LANDING"…).
- Test button: **DICE PIN** (next to SUDDEN DEATH) places an aura pin now.
- Tuning: Main → Dice (points between pins, rarity weights); ui/DiceRoll.tscn → Overlay (roll/hold
  times, dim color, die size); Launcher → `Dice Scene`.

## Shop + rounds (Phase 6)

```
ROUND n: HP = 100, round score = 0, target shown
   │ fire balls; every landing adds to round, current and total score
   │ HP < cost of a ball AND nothing still falling
   ▼
round score ≥ target? ──no──▶ GAME OVER (total score + round reached)
   │ yes
   ▼
ROUND CLEARED banner (1.5 s) ──▶ SHOP (game paused) ──START──▶ ROUND n+1
```

- Three scores: **Total** (never goes down, the final result, sets when aura pins appear), **Current**
  (spendable, the big HUD number) and **Round** (this round only, `312 / 560` + progress bar).
- Only points earned this round count toward the target. Spending never changes it.
- Carries to the next round: current/total score, owned balls, the board (bounce shifts, dark and
  aura pin), a pending dice multiplier, an unfired Sudden Death. HP is refilled.
- The shop (ui/Shop.tscn) opens with the game paused: one row per special ball (icon, name,
  description, price, owned, stock left this visit, BUY). No selling, no undo. START or Space/Enter
  begins the next round.

Round targets: `round_1_target` 300, × `target_growth` 1.35 per round, rounded to 10:
300 · 410 · 550 · 740 …

**Prices** (measured by the sim; stock per visit in brackets): Block 25 (3) · Tomahawk 25 (3) ·
Rubber 25 (3) · Bomb 25 (3) · Splitter 80 (2). A ball's price follows how many more points per
shot it earns than Classic: `max(25, round_to_5(1.5 × value))`. Block, Tomahawk, Rubber and Bomb
measured within noise of Classic, so they sit at the 25 floor; Splitter is ~3× Classic per shot (3.1× with random aim, 2.4× with the best aim).

**Where to tune**

| Where | What |
|---|---|
| Main → Rounds | `round_1_target`, `target_growth`, `round_clear_delay` |
| Main → Debug | `debug_start_points` (start with money, to test the shop) |
| Launcher → Arsenal entries | `limited`, `price`, `stock_per_visit`, `description` |
| HUD → Debug | `show_end_round_button` |
| `tools/price_sim.gd` | Re-measures the prices and `round_1_target` |

Run the sim (about 5 minutes; same seed = same table):

```
godot --headless --path . --fixed-fps 60 -s res://tools/price_sim.gd
```

Add `-- --seed=N` for another seed, `-- --quick` for a short smoke run (too noisy to use for prices).
Method and the last measured table: spec §6. Ideas for future balls: spec §9.

## Game feel (Phase 4)

| Moment | What happens |
|---|---|
| Any pin hit | Pin flashes white and pops 25% bigger for 0.18 s |
| Pocket catch | Pocket glows; floating "+points" (gold + bigger for 100+) |
| Pocket worth 50+ | Particle fountain in the pocket's color + small shake; bigger for 100+ and Sudden Death prizes |
| Death area | Red burst, heavy shake, red screen flash, floating "-50 HP" |
| Dark pin hit | Purple burst at the pin, shake, purple screen flash |
| Bomb explodes | Shake (plus its blast ring) |

**Sound slots** (12) — all empty; drop a sound file into the node's `Stream` in the Inspector:

| Scene | Node | Plays on |
|---|---|---|
| Ball.tscn (all ball types) | HitSound | Every hit; random pitch ±15%, louder for faster hits |
| Launcher.tscn | FireSound | Each shot |
| Pocket.tscn | ScoreSound / DeathSound | Scoring catch / Death catch |
| Board.tscn | SlideSound / DarkPinSound | Track slide starts / dark pin hit |
| balls/BombBall.tscn | BlastSound | Explosion |
| balls/SplitterBall.tscn | SplitSound | Split |
| ui/HUD.tscn | GameOverSound | Game over |
| Board.tscn | AuraPinSound | Aura pin hit |
| ui/DiceRoll.tscn | TickSound / ResultSound | Each number flip while rolling / the result |

Tuning: Peg.tscn → Hit flash; Main → Camera2D (ShakeCamera: offsets, decay, triggers); Main →
Screen shake (bomb / dark pin); Pocket.tscn → Effects (burst thresholds); HUD → Screen flash;
Main → Effects (text colors).

## Files

```
res://scenes/         Main, Board, BoardWallGuides, Ball, Peg, Pocket, Launcher (.tscn)
res://scenes/balls/   BlockBall, AxeBall, RubberBall, BombBall, SplitterBall, SplitterPiece, DiceBall
res://ui/             HUD.tscn, DiceRoll.tscn, Shop.tscn
res://scripts/        one .gd per scene + game_manager, pocket_data, pocket_row, ball_type,
                      arsenal_bar, blast_effect, shake_camera, effects, floating_text,
                      burst_particles, sfx, dice_info, dice_roll, shop
res://scripts/balls/  block_ball, axe_ball, bomb_ball, splitter_ball, dice_ball
```

## Scene trees

```
Main (Node2D) ── main.gd   (wires scenes, runs the Sudden Death flow and the round/shop flow)
├─ Camera2D ── shake_camera.gd
├─ Board      (Board.tscn)
├─ Launcher   (Launcher.tscn)
├─ Effects ── effects.gd                 (floating text)
├─ HUD        (HUD.tscn)
├─ DiceRoll   (DiceRoll.tscn: CanvasLayer 5 ── Overlay ── Burst, TickSound, ResultSound)
└─ Shop       (Shop.tscn: CanvasLayer ── shop.gd, builds one row per special ball)

Board (Node2D) ── board.gd  [@tool: layout updates live in the editor]
├─ Walls    side walls, ceiling, angled guides — built in code
├─ Pegs     Peg instances (one is the dark pin)
├─ Pockets  [clipped to the walls] PocketRow ── Pocket instances + divider bodies
├─ Balls    live balls
└─ SlideSound, DarkPinSound

Ball (RigidBody2D) ── ball.gd
├─ CollisionShape2D (CircleShape2D)
└─ HitSound (AudioStreamPlayer2D)

Peg (StaticBody2D) ── peg.gd
└─ CollisionShape2D (CircleShape2D)

Pocket (Area2D) ── pocket.gd
├─ CollisionShape2D (RectangleShape2D)
├─ Burst (CPUParticles2D, burst_particles.gd)
├─ ScoreSound (AudioStreamPlayer2D)
└─ DeathSound (AudioStreamPlayer2D)

Launcher (Node2D) ── launcher.gd
└─ FireSound (AudioStreamPlayer2D)

HUD (CanvasLayer) ── hud.gd
├─ ScoreBox ── ScoreLabel               (current score)
├─ RoundBox ── RoundLabel, RoundBar     (ROUND n · score / target)
├─ HealthBox ── HealthLabel, HealthBar, BallsHint
├─ ArsenalBar (ball picker), SuddenDeathButton, DicePinButton, EndRoundButton (tests)
├─ ScreenFlash (full-screen color flash)
├─ Banner ── BannerTitle, BannerText     (Sudden Death messages)
├─ GameOver ── Dim, Panel ── Title, FinalScore, RoundReached, RestartButton
└─ GameOverSound (AudioStreamPlayer)
```

## Decisions

1. The round ends (cleared or game over) only after the last ball in play has landed.
2. The ball reports peg hits to the peg it touched (`on_ball_hit`), not one detector per peg.
3. Pockets are `Array[PocketData]` lists edited in Board's Inspector (points, bonus balls (all 0
   now), width, color, Is Death, Damage Percent).
4. Portrait: 720×1080 game area, window opens at 600×900.
5. Physics layers: 1 = world (pegs, walls), 2 = balls.
6. Godot ADDS ball bounce + peg/wall bounce (capped at 1). Defaults 0.25 + 0.25 → ~5 s average fall.
7. Stuck failsafe is distance-based (stays within 6 px for 3 s), so it also catches balls jittering on a peg top.
8. Maps: Board.tscn = classic, plain bouncy walls (default). BoardWallGuides.tscn = same board
   with angled wall guides (inherits Board.tscn, `wall_guides = true`). Pick one with Main's `Map` slot.
9. Classic map: side walls touch the outermost pins (`fit_walls_to_pegs`), so no ball falls straight
   down a wall. A pin must touch a wall or leave ≥ `min_wall_gap` (20 px) — anything between traps balls.
   The guided map keeps the old walls (`fit_walls_to_pegs = false`); its guides close that lane instead.
10. Pin bounce shift (anti same-aim): every 3rd hit a pin's bounce jumps to a random value in
    0.0–0.6 (≥ 0.15 away from the old one). Springier = orange ring, deader = grey, pulse on change.
    Same-ball touches within 0.15 s count once. Tune in Peg.tscn → Bounce shift. The dark pin doesn't shift.
11. Normal pockets (left→right): 50 | 5 | 10 | 20 | 100 | 20 | 10 | 5 | 50,
    narrower = higher value. Balls count once they're halfway down a pocket.
12. Sudden Death: the track only slides once the board is clear, so no falling ball lands in a Death
    area by surprise. Launcher shows a red ring while locked. The run is exactly one shot.
13. Tunables live in the Inspector: layout + pockets + slide time on Board, bounce/friction on
    Ball.tscn and Peg.tscn, `max_health` / `health_per_ball` on Main.
14. Rounds: `GameManager` owns the round state (`PLAYING`, `ROUND_CLEARED`, `SHOP`, `GAME_OVER`); Main
    opens the shop and starts the next round. Special balls are limited stock; Classic is free.
    Ball prices and `round_1_target` are Inspector values, set from the pricing sim (spec §6). `target_growth` (1.35) is still an untested draft.
