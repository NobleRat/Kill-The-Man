# Walk and idle flame update

Adds an eight-frame alternating walk cycle and a new eight-frame idle loop with changing flame tongues. The previous four idle poses remain in the combat atlas; the new idle cycle uses eight distinct frames at 0.09 seconds per frame. No added glow or lighting. Character remains at the existing 1.5x model scale.

The walk cycle advances with actual horizontal distance: one cycle per 160 world pixels. Acceleration and deceleration naturally change cadence. No displacement or wall contact returns to idle. Knockback does not trigger walking. Blade grip and foot baseline are matched for each frame. Walk Cycle Distance is adjustable on Player > Visual > Body.

Existing animation priorities remain: dodge, combat, airborne jump/fall, landing or dodge recovery, then walking/idle. Flame time continues through other states so repeated short movements do not always restart the same idle flame frame. Jump, dodge, damage, collision sizes and combo timing remain unchanged.

Install these player/ and tests/ files over the current movement-enabled project, preserving paths; allow Godot to import the new atlas. Tests: godot --headless --path . --script res://tests/test_walk_idle.gd. The existing test_movement.gd and test_combo.gd also pass under Godot 4.7.2. Walk tests cover both directions, eight-frame coverage, speed-independent gait distance, real wall contact, grip alignment, and transitions into jump/combat/dodge.

The included GIF is rendered by Godot; its two panels show idle and moving characters at the same scale. Art generated with the built-in image generation tool using the current character atlas as reference.
