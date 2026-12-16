# Brief: the carrier's shield and its break (Codex, gpt-6.3-astra)

Read `CLAUDE.md`, `docs/art-direction.md`, `docs/systems/match-and-bomb.md` (Carrier shield), then `src/client/ShieldFx.luau`, `BombVisuals.luau`, `CombatCues.luau`, `CameraController.luau`, `ViewModel.luau`, `HudClaude.luau` (the live HUD: fuse ring), `HudView.luau`, `Hud.luau`, `Fx.luau`, `Performance.luau`, and `Config.ShieldFx`, `Config.Highlight`, `Config.Bomb`.

Rowan's request: a visual for losing your shield as the bomb carrier. "Make it original and obvious."

## What is wrong today
- The shield is a plain ForceField ball, the stock Roblox look. The break is a swelling ball and square particles.
- In first person the carrier sees neither: only a toast and a pitched-down Parry sound.
- Afterwards nothing shows that the carrier is now one hit from a K.O., to them or to hunters.

## What to build
You own the design. It must be something a player would remember as Bomb Rush's, built from our plates, energy core and industrial look: not a bubble, a generic glass-crack overlay or a plain red vignette. One direction to beat or use: the core projects a few floating angular armour plates that orbit the carrier; the hit blows them off, they tumble outward and clatter out, and the carrier's energy rim visibly fails.

Three states, each readable at a glance:
1. **Shielded**: clear but quiet. It must not hide the carrier's body, team colour, the swing or bash tells, or the view in first person.
2. **Break** (under about 0.6 s): the big moment.
   - Own first person: impossible to miss in the middle of a fight, at the edges of vision, without covering the centre of the screen, the reticle or the fuse. Include a camera kick through `CameraController.kick`.
   - Own third person, the attacker and bystanders: unmistakable at 60 studs, and clearly different from a parry, a K.O. and the bomb explosion.
3. **Exposed**: until the carrier loses the bomb or gets a fresh shield, both the carrier (on the HUD, beside or on the fuse ring, matching the Core Plate style) and hunters (on the body) can tell the shield is gone. Subtle enough to live with for the rest of a carry. The HUD also shows the shield while it is up, so its loss is a change the eye catches. The 1.2 s slow (`Config.Bomb.ShieldBreakSlow`) should read as part of the break.

## Rules
- Client only, plus tunables in `Config` (`Config.ShieldFx`). Use the existing `BR_Shield` attribute, `BombCarrier` tag and `shieldHit` cue. No gameplay, server, remote or timing changes. If something truly needs the server, report it instead.
- A carrier who joins or streams in late must show the right state, derived from the attribute and tag, not only from the cue. Handle: drop, score, K.O., explosion, respawn, a new pickup during the break, bots, practice, `ShieldHits` of 0 (no shield and no exposed state) and above 1 (a hit that does not break it: smaller reaction), switching between first and third person mid-effect, and a cue that never arrives or arrives before or after the attribute change.
- Colours from `Config.Palette`. DangerRed is for threats only. Not colour alone: shape or motion must tell the states apart for colour-blind players.
- Respect reduced motion if the client has that setting (no shake or large motion, still obvious). No full-screen flashes or strobing.
- Cheap: pool or reuse parts, no per-frame Instance creation, no new lights, a reduced version for `LowSpec`. Only one or two carriers exist at once. Effect parts: anchored, no collide, query or touch, no shadows, always cleaned up. No new assets or asset ids: build it from Parts, Beams, Trails, particles and Frames.
- HUD must fit phones and not overlap the chat or existing elements. Keep the toast only if it still earns its place.
- Sound: Rowan is recording one. Add `Config.Sounds.ShieldBreak` only if an empty id is already handled safely; otherwise keep the pitched Parry in a single, clearly marked place to swap.
- No commits, no Studio. Don't touch `BombRush.rbxl`, `build/`, or unrelated untracked files. `--!strict`, CRLF, short comments in the existing style.
- Add Lune tests for any pure logic (e.g. which state a carrier is in). Run `lune run tests/run` and `selene src` (binaries in `~/.rokit/bin`); both must be clean.
- Update the shield lines in `docs/systems/match-and-bomb.md` and `docs/systems/ui.md`.
- Finish with a short report: the idea in two sentences, files changed, decisions, test and lint results, and what must be judged by eye.
