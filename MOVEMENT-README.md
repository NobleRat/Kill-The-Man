# 1.5x model, jump and dodge update

The character, sword and attack zone are uniformly 1.5 times their previous size. The body collider is 42 x 96 instead of 28 x 64, anchored at the feet. Model scale remains 1.5 during facing changes, jump stretch and dash recovery. Movement speeds, jump height, dash duration and three-hit combo timings are preserved.

Eight new raster poses: takeoff, rising tuck, apex, falling extension, dodge anticipation, lunge, low dash, and landing/braking crouch. The controller follows actual velocity and floor contact. Double jump restarts takeoff. Ground landing and dodge recovery briefly crouch for 0.10 seconds. Airborne attacks take priority over jump poses; active dodge takes priority over attack recovery. Dash afterimages capture the dodge pose from the first frame. The sword is carried farther back during a dodge to avoid touching the ground.

Controls: Space/W/Up jump, Shift dodge, J/left click attack. Run the existing project normally. The original three-hit combo remains, including the delayed third strike.

Files are an update for the existing combo-enabled project. Merge player/ and tests/ while preserving paths; let Godot import the PNG. The model scale is MODEL_SCALE in player/player.gd; the matching collision dimensions are in player/player.tscn.

Validation: Godot 4.7.2 movement tests cover exact base size, collider size, jump phases, double jump, landing, dodge phases, recovery, facing, combo transition and respawn. Existing combo and real-overlap damage tests pass. Preview is rendered in Godot using the player movement controller. Test commands: godot --headless --path . --script res://tests/test_movement.gd and godot --headless --path . --script res://tests/test_combo.gd.

New sprite art generated using the built-in image generation tool, matching the current character atlas. This update supersedes the older combo README's statement that jump animation is outside scope.
