# Project N64 — v0.8.0

An original N64-era arcade driving game in development. This first milestone is a car-model inspection garage, not a driving demo.

## 1999 Nissan Skyline GT-R (R34)
Original low-poly interpretation based on the production car's proportions, with blue default paint, angular headlights, four round taillights, six-spoke wheels, flared fenders and raised rear wing. Dimensions referenced from Nissan's 1999 technical specifications; small details are stylized. The reusable scene is `car.tscn`; its procedural geometry is in `car.gd`.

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

Web export files use a commit-specific name to prevent stale browser cache mixing builds. The root index is the latest launcher.

V0.3.0 refines the roof, windshield rake, fender shoulders, hood and spoiler. Garage starts with a stationary inspection camera.

V0.4.0: reference-based body station loft, forward cabin, recessed multi-piece front fascia and taller reflector headlamps. Reference: https://www.nissan-global.com/EN/HERITAGE_COLLECTION/skyline_gt-r_1999.html . Hand-modeled approximation, not a scan.

V0.5.0: upturned front lower bumper, shorter lip, sculpted painted rear bumper, recessed plate surround, thinner rear lamp housings.

V0.6.0: shorten the rear overhang by 0.43 m for the requested stylized silhouette, keeping the 2.665 m wheelbase and front geometry. Overall body length is now approximately 4.17 m rather than stock 4.60 m.

V0.7.0: rear bumper extends approximately 0.12 m, lower edge curves inward, rear fascia uses horizontal contour bands, spoiler has angled thin supports. Wheelbase and front unchanged. Stylized body, not an exact scan.

## v0.8.0 — Coastal Circuit
First driving prototype: closed paved loop, four-wheel raycast spring/damper suspension, force-limited tire grip, chassis roll and pitch, moving wheels, chase and right-hand-drive cockpit cameras. W throttle, S brake/reverse, A/D steer, Space handbrake, C camera, R reset, G garage. Controller left stick, RT/LT, A handbrake, Y camera, B reset. Speed measured from world velocity in mph. No AI yet. Web Compatibility renderer retained; handling and browser performance require testing.
