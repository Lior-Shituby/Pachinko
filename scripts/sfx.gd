class_name Sfx
extends RefCounted
## Tiny helper for the sound slots. Every sound node in the game starts with an
## empty stream: drop a sound file into its Stream in the Inspector to hear it.


## Plays a sound node (AudioStreamPlayer or AudioStreamPlayer2D) if it has a
## stream. pitch_variation 0.1 = random pitch between 0.9x and 1.1x.
static func play(player: Node, pitch_variation: float = 0.0, volume_db: float = 0.0) -> void:
	if player == null or player.get("stream") == null:
		return
	player.set("pitch_scale", 1.0 + randf_range(-pitch_variation, pitch_variation))
	player.set("volume_db", volume_db)
	player.call("play")
