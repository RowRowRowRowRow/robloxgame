# Codex: research the best way to create and implement VFX for Bomb Rush

Rowan asked for research only: find the best way to create and implement the best VFX for Bomb Rush, and write it up. Do not change any game code.

## The game (read these first)
- CLAUDE.md, README.md, docs/art-direction.md (palette, scrap-tech arena sport at dusk, neon trim, playful not military), docs/systems/combat.md, docs/systems/match-and-bomb.md, docs/systems/movement.md, docs/PROJECT_STATUS.md.
- Current VFX code: src/client/Fx.luau (about 1500 lines), src/client/BombVisuals.luau, src/client/CombatCues.luau, src/client/KnockbackClient.luau, src/client/Performance.luau (low-spec mode), and the VFX numbers in src/shared/Config.luau. Everything in the world is built from code at server start; effects are created by script.
- Key moments that need great VFX: the energy core (glowing gold sphere in a hexagon cage) and its fuse running down, carrier highlight, hammer wind-up telegraph (enemy-only, danger red), swing hit and K.O. (ragdoll fling), parry flash and stun, whiff, dash i-frames, slide/skid, wall kick, slam (speed-scaled radius), Bomb Bash shove, abilities (Blink, Grapple, Shockwave), goal scored, core explosion (KABOOM), respawn, lobby/menu polish.

## Questions to answer
1. What does Roblox support for VFX today (late 2026)? Check current Roblox docs and recent creator material, not memory: ParticleEmitter (flipbooks, squash/stretch, new properties), Beam, Trail, Highlight, Attachments, SurfaceGui/BillboardGui effects, Neon/ForceField materials, Lighting post-effects, EditableImage/EditableMesh, MeshPart-based VFX (animated meshes, UV scroll tricks), any newer VFX features or the Roblox VFX tooling/plugins creators use. Note what is deprecated or replaced.
2. How do the best-looking Roblox action games make VFX (stylised anime/arena games are the benchmark)? Asset pipeline (flipbook textures from EmberGen/Blender/Photoshop, mesh VFX from Blender, texture atlases), the common "VFX module" architecture (pooled emitters, Emit(n) bursts, templates in ReplicatedStorage vs built in code), timing/layering rules (anticipation, impact frame, dissipation), camera shake and hit-stop, screen flashes.
3. Performance and readability: budgets for particles/beams per effect and per frame, mobile limits, how to scale with graphics quality (our Performance.luau), keeping effects readable in a fast melee game (team colours, danger red only for threat), avoiding visual noise.
4. Networking: server-authoritative game, client renders from snapshots. Best practice for replicating VFX (server fires a remote with event data, each client spawns locally; prediction for the local player's own swing; never replicate particle instances).
5. Asset creation options available to us: we have Blender (with an MCP), Roblox Studio MCP (can upload images/meshes via Open Cloud), ForgeGUI (image/3D generation, currently out of credits), Codex and Claude (can write code, draw vector/PNG art locally). What is the best pipeline for us to make flipbook textures, mesh VFX and particle textures at good quality without a VFX artist? Include licensing notes (Roblox Creator Store assets, free texture packs) and what to avoid.

## Deliverable
Write docs/research/vfx-research-codex.md (the only file you may create or edit):
- A short executive summary: the recommended approach in 5-8 bullets.
- Findings for each question above, with sources (links) for any claim about Roblox features.
- An audit of our current VFX code: what is good, what is weak, concrete gaps vs the benchmark.
- A prioritised plan: the top 10 VFX upgrades for Bomb Rush (moment, what it should look like, how to build it, assets needed, perf cost, effort S/M/L), and the architecture/pipeline changes to make first.
- Risks and open questions for Rowan.
Keep it tight and practical. Finish with a short report in your final message summarising the recommendation.
