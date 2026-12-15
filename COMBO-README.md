# Spectral knight: three-hit combo

Godot 4.7.2 integration for Kill-The-Man. J or left mouse button triggers a hit; press again within the existing combo window to chain the next hit. Mouse aiming, movement, jumping, dash and damage values are preserved.

16 transparent atlas poses: four idle poses and four poses per attack. First hit cuts downward, second rises, third has a held overhead anticipation. The body and blade use the sword's physics clock, so hitstop also holds the animation. Feet share a ground baseline; the blade grip follows the drawn hand. Dash afterimages capture the current AtlasTexture frame.

Timing: attacks 1/2 wind up for 0.06s; attack 3 for 0.24s. Each active phase is 0.08s, recovery 0.22s; combo chaining opens after 0.08s of recovery. Third-hit anticipation is configurable at Player > Visual > Sword > Finisher Windup Time. This adds 0.18s of anticipation compared with the first two hits.

Taking damage or dying cancels the current attack and clears the combo. Respawn clears old attacks. Player collider and damage zone sizes are unchanged.

Copy the included player/ files into the project, preserving paths. Open in Godot and let it import the PNG. This is raster pose animation, not a layered skeletal rig; directional aiming is still provided by the existing sword. Dedicated run/jump animation cycles are outside this update.

Validation: Godot 4.7.2 scene loading and main-scene smoke run, automated combo/pose/timing/buffering/cancellation/facing tests, real enemy-type physics overlap test (no windup damage; exactly one 2-damage finisher hit), and an OpenGL-rendered animation preview. Tests can run with: godot --headless --path . --script res://tests/test_combo.gd

Art generated with the built-in image generation tool using the existing player/body.png reference. The original static body asset is retained.
