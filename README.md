# Project N64 — v0.1.0

An original N64-era arcade driving game in development. This first milestone is a car-model inspection garage, not a driving demo.

## Apex GT
Original wedge-shaped sports coupe, flat-shaded polygonal body, wheel arches, five-spoke rims, glass panels, lights, bumper details and rear wing. The reusable scene is `car.tscn`; its procedural geometry is in `car.gd`.

## Controls
- A/D: orbit; W/S: zoom.
- Left mouse drag: orbit and tilt; scroll: zoom.
- C: cycle paint; R: reset view; Space: toggle auto orbit.
- Controller: left stick orbit/tilt, right stick vertical zoom, A paint, B reset, Y auto orbit (standard Godot mappings).

## Engine
Godot 4.5.1 stable, Compatibility renderer, 320×240 viewport, single-threaded Web export. No external asset dependencies.

## GitHub Pages
In repository Settings → Pages, choose **GitHub Actions** as the source. The workflow builds and deploys on every push to main, or can be run manually. The build job also performs a headless smoke test. No paid runner required.

Expected URL once Pages has been enabled and deployment succeeds:
https://stewartchris2048-blip.github.io/Project-N64/

Car visuals and browser performance need on-device testing. Roads and driving physics are deliberately deferred.
