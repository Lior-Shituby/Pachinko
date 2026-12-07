You're helping me build a 2D pachinko game in Godot 4.x using GDScript.
Use Godot 4 syntax only (no Godot 3 APIs such as `yield`, `KinematicBody2D`, or `export var`).

## The game
A vertical pachinko board. The player launches balls from the top. They bounce
down through a field of pegs and land in scoring pockets at the bottom. It should
feel juicy and satisfying, not like a physics demo.

Twist: [TWIST: describe your unique mechanic here]

## Core mechanics
- Launcher at the top: the player aims left/right (mouse or arrow keys) and holds
  to charge power, release to fire. Show an aim indicator.
- Ball supply: start with 50 balls. Display the count. Game over at 0 with a
  restart button.
- Peg field: staggered grid of pegs, generated in code from parameters
  (rows, columns, spacing, offset) so I can tweak the layout easily.
- Pockets at the bottom with different point values (higher in harder-to-reach
  pockets). Some pockets award bonus balls.
- Side walls and angled guides so balls don't get stuck. Add a stuck-ball
  failsafe: if a ball barely moves for 3 seconds, give it a small random nudge.

## Physics
- Balls: RigidBody2D with CircleShape2D, continuous collision detection on.
- Pegs and walls: StaticBody2D.
- Use PhysicsMaterial for bounce/friction and expose those values with @export
  so I can tune them in the Inspector.
- Allow many balls on screen at once without slowdown; free balls that leave
  the board.

## Game feel
- Pegs flash/pulse briefly when hit.
- Small particle burst + screen shake when a ball lands in a high-value pocket.
- Floating "+points" text at the pocket.
- Hooks for sound effects (AudioStreamPlayer2D nodes with empty streams I can
  fill in later), with slight random pitch variation on peg hits.
- Clean, colorful look using simple shapes/draw calls. No external art needed.

## Structure
- Separate scenes: Main.tscn, Board.tscn, Ball.tscn, Peg.tscn, Pocket.tscn,
  Launcher.tscn, HUD.tscn.
- One GameManager autoload for score, ball count, and game state, using signals
  (no scripts reaching deep into other nodes).
- Keep tunable values as @export variables, not hardcoded.
- Folders: res://scenes, res://scripts, res://ui.

## How to work
1. First, give me a short plan: the scene tree for each scene and what each
   script does. Wait for my OK before writing files.
2. Build in phases, and stop after each so I can test in Godot:
   - Phase 1: ball + pegs + walls dropping correctly (no UI)
   - Phase 2: launcher with aim and power
   - Phase 3: pockets, scoring, ball count, HUD, game over
   - Phase 4: game feel (flashes, particles, shake, floating text)
   - Phase 5: the twist
3. Don't rename or move existing files. Tell me and I'll do it in Godot.
4. After each phase, tell me exactly what to open and press to test it,
   and which @export values are worth tweaking.