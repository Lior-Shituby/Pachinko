# Changelog

Version numbers follow the build phases (v0.3.5 = Phase 3.5). v1.0 = first release.

## v0.6.0 — Shop (2026-12-07) · current

- **Rounds.** Each round gives 100 HP (20 shots) and a points target: 300 · 410 · 550 · 740 …
  (`round_1_target` × 1.35 per round, rounded to 10). Reach it → ROUND CLEARED → shop → next
  round. Miss it → game over, showing the total score and the round you reached.
- **Three scores.** Total (everything ever earned, the final result), Current (spendable, the
  big HUD number) and Round (this round only, `312 / 560` with a progress bar).
- **No bonus balls.** Every pocket's bonus is 0, so HP can't be won back. A Death area (−50 HP)
  is now a real gamble.
- **Limited special balls.** You start with 0 of each; Classic is free and unlimited. A special
  shot still costs 5 HP and uses one ball. At 0 the chip greys out (`×0`), its key does nothing
  and the launcher falls back to Classic. The thrown die never uses one up.
- **The shop.** Opens between rounds with the game paused. Block 25 · Tomahawk 25 · Rubber 25 ·
  Bomb 25 · Splitter 80; stock per visit 3 each, Splitter 2. START (or Space/Enter) begins the
  next round.
- **Pricing sim** `tools/price_sim.gd`: a seeded headless run that measures each ball's extra
  points per shot against Classic. Its measurements informed the prices and `round_1_target` (300; the seeded run suggests 280, 300 is the average of the two unseeded runs (330, 260), see spec §6).
- Test button **END ROUND** (sets HP to 0). Main → Debug `debug_start_points` starts with money.
- The aura pin now follows the total score.

## v0.5.0 — Dice (2026-12-07)

- **Dice twist.** Every 500–1000 points an aura pin appears carrying a d6 (Rare, blue, 60%),
  d12 (Epic, purple, 30%) or d20 (Legendary, orange, 10%). Hitting it makes the next shot a
  thrown die; when the die lands the game pauses for a full-screen roll; the next ball to land
  scores × the roll (Sudden Death prizes and Death damage included).
- Test button **DICE PIN**; HUD dice status line; 3 new sound slots.

## v0.4.0 — Game feel

- Pin flash on every hit, pocket glow, floating "+points / +HP / −HP" text.
- Particle bursts and screen shake for pockets worth 50+, scaling with value.
- Death: red burst, heavy shake, red screen flash. Dark pin: purple burst. Bomb: shake.
- 9 empty sound slots; pin hits get a random pitch.

## v0.3.5 — Ball arsenal

- Six ball types on keys 1–6: Classic, Block, Tomahawk, Rubber, Bomb, Splitter.
- Arsenal bar at the top of the screen; the launcher shows the loaded type.
- Bomb blast radius doubled to 240 px after testing.

## v0.3.1 — Health and Sudden Death

- Health replaces the ball count: 100 HP, 5 HP per ball, bonus balls refill 5 HP each.
- Dark pin → Sudden Death: the bottom row slides out like a track for
  `DEATH | 200 | 500 +2 | 1000 +3 | 500 +2 | 200 | DEATH`, one shot, Death = −50% max HP.
- Test button **SUDDEN DEATH**.

## v0.3.0 — Scoring

- Pockets with points and bonus balls, HUD, game over and restart.
- Pin bounce shift: every 3rd hit a pin's bounce changes, so the same shot can't be farmed.

## v0.2.0 — Launcher

- Aim (mouse or keys), hold to charge, release to fire; dotted flight preview.

## v0.1.0 — Board

- Generated 14 × 12 staggered pin field, walls fitted to the pins, stuck-ball nudge.
- Second map with angled wall guides.
