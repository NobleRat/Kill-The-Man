# Continuous transitions for the selected walk

The approved 12-frame artwork is unchanged (SHA-256: 1cef471b1dd83e1c7bf18351361b61bab81902f6f7fc6fc27885be0ed45692c7). The controller now retains the fractional walk phase instead of rounding it to a single frame. A whole-body motion shader aligns neighboring poses using precomputed bidirectional motion vectors, then blends the aligned samples with correct transparency. Sword-hand position and foot baseline advance continuously too, including the last-to-first transition.

This is runtime interpolation, not 24 newly drawn frames. At 60 physics updates per second and normal speed, a 210-pixel cycle receives about 38 intermediate pose updates. The existing atlas still supplies all original armor, flame, colors and proportions. The method smooths transitions; details that become occluded can soften briefly between poses. It does not invent a newly drawn anatomical gait.

Idle, jumping, dodge, combo timing, 1.5x model scale, collision and movement speeds are unchanged. Hit-flash and tint uniforms are carried into the walking shader. The motion field is a native Godot resource referenced by preload, so it is included in exports and requires no Python at runtime.

Validation under Godot 4.7.2: walk interpolation, walk/idle, full-body, movement and combo tests passed. Rendered all twelve original endpoints and loop boundaries: mean per-channel differences below 0.0001 on the 0-255 scale; all midpoint renders differ from their starting poses. The gameplay comparison was rendered with the compatibility backend, showing the old stepped cycle on the left and continuous transitions on the right.

The update archive contains the project-relative controller, shader, numerical motion resource, regression test and this README. An installation backup preserves replaced files. The experimental generated art was discarded and is not part of this update.
