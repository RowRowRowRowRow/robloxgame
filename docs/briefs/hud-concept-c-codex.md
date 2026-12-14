# Brief for Codex: build HudCodex.luau (Concept C gameplay HUD, Codex version)

Claude and Codex each build a version of the selected Concept C "Hybrid Sports Arcade" match HUD; Rowan compares them in Studio. You build ONE new file: `src/client/HudCodex.luau`. Do not edit any other file (Claude owns Hud.luau, HudView.luau and HudClaude.luau and is building its own version in parallel; don't read HudClaude.luau).

Read first:
- `docs/references/hud/Bomb-Rush-HUD-Claude.md` (the full design brief) and `docs/references/hud/C-Hybrid-Sports-Arcade.png` (the target image).
- `src/client/HudView.luau`: the View type you draw. Hud.luau builds a View every frame from live game state and calls your module. Your module only draws; never read State, remotes or Config gameplay rules.
- `src/client/Hud.luau` (how you're called), `src/client/ChatClear.luau` (use `ChatClear.place(gui, frame, uiScale, width, yOffset)` for the top-centre score ribbon so it clears the chat, like Hud's topBlock), `docs/art-direction.md`, `Config.Palette` in `src/shared/Config.luau`, `CLAUDE.md`.

Module contract (exactly):
```luau
local HudCodex = {}
function HudCodex.mount(gui: ScreenGui) end      -- once: build everything inside ONE Frame named "HudCodex" (full-screen, transparent) under gui
function HudCodex.setVisible(on: boolean) end    -- show/hide that frame (called every frame; make it cheap)
function HudCodex.update(view: HudView.View) end -- every RenderStepped: update properties only
return HudCodex
```
Require HudView as `require(script.Parent.HudView)` for types, Config as `require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config)`, ChatClear as `require(script.Parent.ChatClear)`.

Draw (adapt the image to our game):
1. Score ribbon top centre: slanted blue wing / navy clock / orange wing, racing stripes, condensed bold italic caps (pick a licensed Roblox font, e.g. Enum.Font / Font.new with a built-in family). Teams use their `Score.color`. Handle 2 teams like the image, 4 teams as four compact groups, FFA as your score plus the leader (ties!), never as two sides. `view.clock` can be "SUDDEN DEATH" or a countdown digit. Hidden when `view.active` is false.
2. Fuse ring bottom-centre above the tiles: navy disc, 12-segment arc draining clockwise from twelve o'clock with a partial segment, bold "5.4s"-style number, "YOU HAVE THE BOMB" skewed ribbon below. Only when `view.carrying` and `view.fuse`. Colour thresholds: warm white > 7 s, yellow <= 7, orange <= 4, red + warning symbol <= 2; restrained pulse unless `view.reducedMotion`. No ImageLabels with asset ids you invent: build segments from Frames (rotated thin frames, UIGradient tricks, or similar) — no uploads.
3. Possession for non-carriers: a compact chip (e.g. under the score ribbon) for "team"/"enemy" possession with carrier name and remaining fuse; for "loose" show remaining fuse with a pause symbol. Nothing for "centre"/"none".
4. Goal markers: while carrying, for each `view.goals` world position draw a small clipped navy "SCORE" tag with a cyan down chevron, projected with `workspace.CurrentCamera:WorldToViewportPoint` (offset upward a few studs; hide when behind the camera or clamp to screen edge with an arrow — your call). Pool the frames, don't allocate per frame.
5. Ability row bottom centre: three slanted parallelogram tiles Swing / Parry / Dash with icons built from UI shapes or unicode glyphs (no invented asset ids), title from `Ability.title` (BASH while carrying is usable, not locked), `Ability.key` hint, states: ready (Parry ready = bright cyan with dark ink like the image; others light), cooldown/missed/recovering = dark with a recovering fill `1 - left/total` and the seconds, locked = charcoal with padlock, off = dim. Only when `view.showAbilities`.
6. `view.hint` may be shown small or not at all.

Rules: `--!strict`, tabs for indentation, CRLF not required (git normalizes). No per-frame Instance creation (create in mount, pool markers). Use only Config.Palette colours plus the brief's hex values (Deep Navy #151B25, Steel Grey #414B5B, Warning Yellow #FFD447, Critical Red #FF414D). Must pass `selene src` (minimal std in roblox_min.yml; avoid unusual globals) and `rojo build`. Keep it under ~700 lines. Leave tests alone. When done, run `export PATH="$HOME/.rokit/bin:$PATH" && selene src/client/HudCodex.luau` and fix warnings, then summarise your design choices in 5 lines.
