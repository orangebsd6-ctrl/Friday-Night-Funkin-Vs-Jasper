# Native Chrome 3D stage

Compile the engine from the project root as usual, then set a song stage to
`chrome3d` in the chart editor. No mod folder, Lua, HScript, or extra assets are
required. `chrome` still refers to the older installed mod, if it is enabled.

The stage is registered through `backend/StageData.hx`. `PlayState` and all debug
and editor state files are unchanged. Its compiled shader intersects character
billboards and solid geometry using one camera. Characters have depth, remain
animated by the normal gameplay code, and appear in the floor reflections.

Camera sections steer the shared view. `orbitAmount` and `orbitSpeed` in
`ChromeWorld3D.hx` control its gentle orbit. The HUD uses the normal engine camera
and stays upright. Sunlight, clouds, solids, and the checkerboard are procedural.

Enable shaders in Options. With shaders disabled, the stage leaves ordinary
characters visible over a plain sky color. Standard sprite atlases are supported;
FlxAnimate characters retain their ordinary 2D renderer. Character-specific custom
shaders are not carried into the billboard textures. Keep the camera near the
default orbit: this is a billboard scene, not volumetric character models.

The renderer uses up to 64 distance-field steps per ray plus floor reflections.
It bounds each character frame cache to 24 entries and releases its bitmaps on
stage destruction. Test performance and texture compatibility on the target GPU.

## Validation

The engine passes its normal Windows release Haxe configuration with
`--no-output`, without temporary class-path overrides. The editor package/path
mismatch has been corrected: `CutsceneEditorState` declares `states.editors`, and
`MasterEditorMenu` imports that same class. This is a compiler/type check, not a
completed C++ build or rebuilt-game playtest.

The shader was separately compiled, linked, and rendered on the local NVIDIA
OpenGL driver at front and orbit camera angles, using BF and Dad atlas frames.
This verifies the scene shader, not a completed rebuilt-game playtest.
