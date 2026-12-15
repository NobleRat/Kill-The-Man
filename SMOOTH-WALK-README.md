# Softer walking revision

Walking now uses a continuously articulated 2D rig textured from the existing character atlas. The legs alternate half a cycle apart; each has a planted phase and a smooth lifted return. The knees bend continuously, feet remain level, and the torso and sword hand have a small continuous bob. This replaces the visibly discontinuous whole-body walking poses. Idle retains its existing eight flame frames; jumping, dodge and the delayed three-hit combo retain their sprites and timing.

The model scale, collision dimensions, movement speed and distance-driven gait settings are unchanged. Walking uses the existing spectral_walk_idle.png as its texture; no new generated raster art is needed. A generated replacement sheet was explored but not selected for installation.

Files: updated player/combo_visual.gd, new player/walk_rig.gd, revised tests/test_walk_idle.gd, new tests/test_smooth_walk.gd. Copy these paths into the current project. Godot imports the scripts automatically.

Validated under Godot 4.7.2: continuous foot and hand trajectories, alternate leg phase, foot ground clearance, updates between old frame boundaries, restoration of idle/combat/dodge sprites, all walk/idle tests, movement tests and combo/damage tests. The GIF compares the previous frame cycle (left) with the continuous gait (right), rendered in Godot at the same speed and scale.
