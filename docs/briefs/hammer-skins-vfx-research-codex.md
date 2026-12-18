# Brief (Codex): hammer models, skins and VFX research

18 December 2026 · Research only · Output: `docs/research/hammer-skins-vfx-research-codex.md`

## Goal

Rowan wants Bomb Rush's hammers to look and feel as good as the best melee cosmetics in games. **Visual effects matter most.** Find what makes hammer/melee skins and their VFX the most visually appealing and satisfying, why players want them, and exactly how we could build that into our own hammers in Roblox.

## Read first (don't repeat it)

- `docs/research/vfx-research-codex.md`: your earlier combat VFX audit and Roblox VFX feature notes. Build on it; cite it instead of restating it.
- `docs/references/hammer-rarity-reference.md`, `docs/art-direction.md`, `src/shared/Config.luau` (`Config.Palette`, hammer/skin entries).
- Current hammer and skin code: `src/client/HammerFx.luau`, `SkinFx.luau`, `RarityFx.luau`, `HammerPreview.luau`, `SwingAnim.luau`, `ViewModel.luau`, `src/client/Fx.luau`, `src/server/ArtAssets.luau`.

## Research (use live web search)

Study games inside and outside Roblox. Rowan's starting points: **Flee the Facility** (hammers and their effects) and **Fortnite** (pickaxes / harvesting tools, wraps, contrails). Add others that are strong references, for example: Roblox melee/hammer games (Murder Mystery 2 knives, Blade Ball swords, Bedwars, Arsenal melee, The Strongest Battlegrounds, Doors, Piggy), and outside Roblox: Overwatch (Reinhardt, Brigitte hammers), Valorant melee skins (the gold standard for skin VFX tiers), CS2 knives, Apex heirlooms, Fall Guys, Splatoon, Smash Bros (hammer item), Brawl Stars. Pick the ~10–15 most useful; depth beats breadth.

For **each game**, answer:
1. The single most visually appealing and satisfying part of its melee/hammer cosmetics (idle look, equip/inspect, swing trail, hit impact, kill/finisher effect, sound, UI reveal).
2. Why players want it: status, rarity signalling, feel/juice, collection, identity. Include evidence where you can (community reactions, prices, trade value, popularity).
3. How we'd put that into our hammers: which Roblox features (ParticleEmitter flipbooks, Beam, Trail, Attachment, Highlight, SurfaceAppearance, neon/emissive materials, MeshPart, AnimationConstraint/Transform posing, Sound/Audio API, camera kick, UI), what we'd model in Blender, rough cost, and mobile performance budget.

Also cover **hammer model design**: silhouettes and shapes that read well at our camera distance, what separates common from legendary visually, and a tiered VFX ladder (what each rarity adds: trail, idle aura, impact burst, kill effect, equip/inspect animation, sound layer).

## Deliverable

`docs/research/hammer-skins-vfx-research-codex.md`, in the style of your earlier VFX report:
- **Recommendation** first: the top 5–8 things to build, ranked by visual payoff per effort.
- A per-game table or sections (appeal → why → how for us).
- The rarity VFX ladder.
- 3–5 concrete original hammer concepts for Bomb Rush (name, model, idle, trail, impact, K.O. effect, sound), using our palette and art direction.
- An implementation plan mapped to our files (what changes where), with performance budgets.
- Sources as links.

## Rules

- **Research only.** Write only the deliverable file. Don't edit code or other docs.
- **Original work.** Extract principles. Don't copy another game's names, characters, models, textures or exact designs, and don't download or embed their assets.
- Keep claims honest: mark what you saw in a source vs. what you infer.
