# Project N64: Flight Simulator

Fictional civilian flight game, Godot 4.5.1, 640×360 PS2-inspired visuals. Not a real-world flight training tool.

## v0.16.1

Selectable C172-inspired prop plane and 737-800-inspired airliner, original procedural models, separate arcade handling profiles, synthetic engine loops, retractable jet gear and spoilers, smaller HUD, camera zoom, airport expansion, disjoint pavement geometry.

Keyboard: 1/2 select aircraft, Enter fly, M selector; W/S pitch, A/D roll, Q/E yaw, Shift/Ctrl throttle, Space brake, F flaps, G gear, B spoilers, C camera, +/- or wheel zoom, R reset, H airborne practice.

Controller: D-pad left/right select, Start fly; left stick pitch/roll, right stick X yaw, RT/LT throttle, A brake, X flaps, Y view, LB gear, RB spoilers, D-pad up/down zoom, Back selector, B runway reset, Start airborne practice.

Racing archived on `racing-archive`. Terrain and objects are visual only; ground contact uses a flat plane. Flight dynamics and sounds are stylized game approximations.

## v0.16.1

Third aircraft: original Citation-inspired business jet with twin rear engines, T-tail and fictional handling profile. External orbit camera: drag mouse or use arrow keys; V returns to chase. On controller, hold R3 and move right stick to orbit; right-stick rudder is suspended while R3 is held. Aircraft selector supports 1/2/3 and D-pad cycling. 

## v0.16.1

Shared model-bounds ground contact solver, animated-gear clearance, bounce, skid friction, fictional non-graphic damage and reset system. Contact checks cover all three aircraft and varied poses. Flat game ground remains the collision surface; buildings and mountains are still decorative.

## v0.16.1

Stylized independent visual fragments, variable cosmetic mesh sections, bounded ground bounce and flat resting poses, smoke/fire/flash visual effects, and full cleanup on reset. No real-world structural or combustion simulation.

## v0.16.1

Generic arcade debris retains bounded directional visual motion and slows gradually. Initial fragments preserve their positions unless floor correction is needed. Added motion regression checks; no real-world impact calibration.

## v0.16.1

Main visual fuselage stays intact, peripheral cosmetic groups can separate, camera follows the main shell, and the HUD reports bounded arcade slide motion until rest. The motion remains stylized and is not a calibrated aircraft accident model.

## v0.16.1

Eight selectable aircraft, including five original models: twin prop, regional jet, jumbo, fictional unarmed Falcon-X and Delta-X. Expanded world from 16 km to 160 km per side (100x area), with batched scenery and four additional decorative airfields. Flat ground contact remains; terrain and buildings are visual. Arcade settling improvements; not a real accident simulator. 1–8 select aircraft.

## v0.16.1

720p PS3-inspired visual mode, K lightweight fallback, procedural sky, local shadows, 40-sided fuselages, more distinct original aircraft silhouettes and details. Generic arcade ground animation retains planar game motion through transitions and slows over time. Main visual model remains together; no calibrated accident or structural model.

## v0.16.1

Independent local-axis game orientation with continuous pitch and roll, bounded rudder response, gradual runway steering and preserved velocity direction; fictional handling, not real aircraft training. Ninth aircraft: original unarmed Aurora-X cinematic jet. Model surface placement improvements and K graphics toggle. Nine aircraft selectable with 1–9.

## v0.16.1

Flush curved glazing and trim across the fleet, corrected fan and control-surface placement, mesh-vertex visual ground clearance with rear-wheel pose correction, improved mipmap filtering and relative camera tracking. Rendering fixes are intended to reduce ground shimmer and high-speed camera lag; not visually verified. The Aurora-X remains a fictional cinematic design.

## v0.16.1 — Editable aircraft

Open `project.godot` in Godot 4.5.1. Open any of the nine scenes in `res://AircraftModels/` directly in the 3D editor. The exterior is an ordinary PackedScene with individually editable MeshInstance3D parts and animation pivots. Gameplay loads these saved scenes instead of creating aircraft geometry on startup. You can add meshes or move and resize existing meshes; preserve animation pivots and their `aircraft_role` metadata. Keep `rear_wheel` metadata on rear wheel meshes for ground visuals. Imported replacement meshes can be added under the same pivots. To reshape an ArrayMesh at vertex level, use a mesh editor or replace it with an imported model. The explicit migration script only creates missing scenes; it never overwrites your edits. The GitHub build provides a full editable source artifact. The old generator is retained for migration only. The world and cockpit still use the existing runtime procedural construction.

## v0.16.1 — Editable model attachment overhaul

All nine stock model scenes are rebuilt with swept, tapered visual control surfaces positioned from their existing wing outlines rather than disconnected rectangular blocks. Revised gear, winglet, engine and tail details. Existing flight and ground movement code unchanged; cosmetic wear and particle appearance ease in. Original v0.10.0 scenes remain in Git history. New scenes stay editable, and the migration tool still only generates missing scenes. Full folder-preserving ZIP is included in the Pages export.

## v0.16.1

Forgiving arcade landing assistance for upright gear-down models, no artificial bounce on contact, brief settling state, and smoother turning input ramp-in and release. Existing editable scenes preserved. This is a game accessibility/handling rule, not real-world landing or accident physics.

## v0.16.1

Restored staged, non-graphic cosmetic separation of a small number of editable mesh panels in the existing disabled game state. Main visual shell and existing motion/landing rules remain unchanged. This is an artistic effect rather than a structural failure simulation.

## v0.16.1 — Superjumbo

Added a tenth, original A380-inspired civilian double-deck airliner with four engines, full-length dual window rows, five animated gear assemblies, fitted control surfaces and fictional heavy handling. Press 0 in the selector or choose Superjumbo. Saved editable scene: AircraftModels/SuperJumbo.tscn. The other aircraft and damage rules are unchanged.

## v0.16.1

Larger scripted cosmetic mesh separation, independent of real failure mechanics; existing landing and motion unchanged. Terrain tiles, reduced high-frequency textures, adjusted camera depth and physics interpolation address visual jitter. Custom fictional sandbox spawn height in feet (0 = runway); H uses the chosen height or default airborne spawn. Separate Earth sightseeing viewer uses optional NASA Blue Marble global image with orbit and zoom; it is not real-world terrain, navigation or flight simulation. Existing ten editable models retained.

## v0.16.1 — Earth Flight

The separate NASA Blue Marble viewer is now a miniature-world sightseeing game with continuous forward movement, gradual steering, adjustable view height and pace, a toy glider indicator, pause, and an overhead globe toggle. A/D or arrows steer; W/S adjust view height; Shift/Ctrl change tour pace. Uses bundled NASA imagery offline, no real navigation, terrain collision, street-level imagery or real aircraft simulation. The ten-aircraft fictional sandbox remains separate.

## v0.16.1
Aircraft artwork has split trailing-edge sections for movable surfaces, increased fuselage mesh resolution, two civilian model variants (Coastal Jet and Cargo Jet), eased control visuals and an airborne contact-check optimization. Expanded decorative scenery spans a 120 km square with desert, forest and northern pale terrain. Flat contact world retained. This branch builds editable source ZIPs only, without replacing the main Pages game. Models regenerate in CI; check workflow completion before downloading the branch.

## v0.16.1
Game-tuned ambient wind and gusts, gradual neutral-pitch settling, additional speed-dependent arcade resistance, and weather status HUD. This is a fictional game handling effect, not a real-world flight model. Both web games remain deployed by main.

## v0.16.1
Stratos-X3 is an original unarmed fictional research jet with connected sculpted artwork, movable surfaces, detailed side pods and a game-only Mach 3 travel boost. Continuous land replaces the overlapping water underlay, and camera ranges/fog are adjusted for high-altitude views. Flight model remains arcade; no real aircraft performance is implied. CI bakes the editable model and checks its animation roles and game speed cap.

## v0.16.1
18 aircraft, including five new selectable models. Original visual cabin interiors by category, mouse/controller free-look, revised hangar. Stratos-X3 has a fictional Mach 30 arcade travel cap with eased acceleration and loss of bonus energy. Nova-X has a separate boost cap. The map loops for extreme-speed arcade aircraft instead of resetting on horizontal boundaries. No real-world flight performance is represented.

## v0.16.1
Controller bumpers now handle yaw; right stick handles camera without a click, R3 recenters, D-pad left/right handle gear/spoilers. Non-upright ground contact preserves the displayed pose and ends the arcade flight instead of snapping upright. Core visual model no longer auto-levels in the end-of-flight effect.
