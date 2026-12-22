# Performance

Measure first: `tools/playtest/client_profile.client.luau` (through `execute_luau`, Client) reports script time per frame by function, frame times and draw calls, in a match or the lobby. Compare against `CameraModule` in the same report: it is Roblox's own code, so if it got slower, the PC did.

A desktop is roughly 4 to 8 times faster than a budget phone. Aim for a script total under 2.5 ms per frame on the desktop.

## What cost the most (2026-12-22)

| Was | Now |
|---|---|
| HUD, 1.2 ms a frame: `AbsoluteSize` read between UI changes | `Screen.size`, about 0.2 ms |
| Seven HUD designs built, one shown | Built when first picked (`Hud` `VARIANTS`) |
| Bomb: 15 parts placed one by one, a floor raycast every frame, even across the map | `BulkMoveTo`; the floor is looked up when the bomb moves; bombs out of sight are put away (`Config.Carry.DrawWithin`) |
| Exclusive hammers' moving parts every frame | 24 times a second at rest, only in view (`HammerSkins.Motion.IdleRate`) |
| The body turned to the camera every frame | Only when the camera has turned |
| Goals found by scanning the whole Workspace at every match state | Looked up in each arena |

## Bodies

A fighter is about 370 instances (450 before the bots' unused scaling values and WrapTargets were removed), 114 of them armour. Several in one frame stall the server and every client, so they come and go `Config.Match.BodyStagger` apart: at the start, at a goal reset and at the end. `Bots` keeps one finished rig per colour and copies it, and dresses the copy before it enters the world.

## Low spec

`client/Performance`: below 40 fps for 9 seconds, or graphics quality 1 to 3. Lights, bloom and haze off, particles thinned, and outlines only on the bomb carrier.

## Rendering

Light: 114 to 270 draw calls and 100 to 300 thousand triangles in a match, against Roblox's rough guide of 600 and 800 thousand for 60 fps on most devices.
