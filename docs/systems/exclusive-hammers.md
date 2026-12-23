# Legendary and Exclusive hammers

The reference for the seven rigged hammers and any future one. Rowan approved them on 2026-12-21 from an interactive preview (`art/hammer_v2/preview/`, artifact link in `docs/handoff/hammer-upgrade-v2.md`).

Rules from Rowan:
- **A K.O. animation lasts 1 to 1.5 seconds**, floor mark and sounds included (2026-12-21). A test enforces it.
- No text on a kill.
- An Exclusive must clearly beat any Legendary, and each hammer's effects are original to it.
- Colours are baked in. No grey, stormy look.

## The seven

| Hammer | Moving parts | Swing style | K.O. (`Fx.<id>.Ko.Name`) |
| --- | --- | --- | --- |
| Split Orbit (`binary`) | Moons, planet, ring | Rolls on its shaft, two spiralling ribbons | Eclipse: the moons close, the sun goes dark, a constellation is left |
| Kiln Crown (`kiln`) | Brick courses, crown, bellows | Rocks back, slams, rebounds | Fired: a kiln builds round the victim and bursts; a glazed, crowned statue is left |
| Sky Fold (`prism`) | Gem, five paper blades | Diagonal cut with a follow-through | Origami: folds flat, flies off as a paper bird |
| Cloud Nine (`tempest`) | Puffs, bolts, sun | Hops, cracks down | Sunstrike: a cloud, one gold bolt, a rainbow |
| Core Breaker (`corebreaker`), Exclusive | Ten plates, core, clamps, face | Hangs back, then fires | Core Breach: its own plates seal the victim in, then breach |
| Rink Captain (`skipper`), Exclusive | Flippers, eyelids, cap, tail | Low slapshot | Freeze Frame: frozen, slapped away like a puck, shattered |
| Victory Lap (`victorylap`), Exclusive | Wings, star | A full turn into the hit | Podium Finish: the star laps the podium and lands on top |

Exclusives add a turning mark under the holder's feet, an edge glow for the killer, and their own equip, swing, slam and K.O. sounds.

## How it works

- **Models.** `art/scripts/hammer_v2*.py` build them in Blender. `hammer_v2_game.py` exports the slimmer Roblox versions (`art/exports/hammer/v2/<id>.glb`, 5.6k to 16k triangles, 11 to 27 meshes), one mesh per pivot and material, colours and shading baked into the corner colours. `hammer_v2_rigs.py` writes `src/shared/HammerRigs.luau` (where each part and pivot sits). Upload the GLB as a Model and put its id in `Config.Art.HammerIds` (Core Breaker: `HammerCoreBreakerId`).
- **Loading.** `ArtAssets.loadRigged` places and sizes every part from `HammerRigs`, so the importer's scale doesn't matter. If any part is missing it falls back to the standard hammer. `BR_Rig` on the model names the rig, `BR_RigPart` on a part its entry.
- **Moving parts and swing styles.** `client/HammerMotion`. The server welds moving parts and the grip with `Weld`s; clients move them through `C0`. Anchored copies (first person, locker turntable) are moved by `CFrame`. Swing styles are `Config.HammerSkins.Flair`: turns, tilts and hops on top of the shared poses. They never change when a hit lands.
- **Trails, particles, floor mark.** `client/SkinFx`. Slams and K.O.s: `client/HammerKo`, from the pieces in `client/FxKit`. Tuning and texture ids: `Config.HammerSkins.Fx.<id>`.
- **The victim.** The finisher plays on a frozen copy, and the real body is hidden meanwhile, except on the victim's own screen. Low spec has no copy, fewer pieces and no floor mark under the holder. Reduced motion shows only the floor mark.
- **Textures.** `python art/scripts/hammer_v2_bake.py`, then open `http://127.0.0.1:8792/bake.html`: it renders the preview's shaders to `art/exports/hammer/v2/fx/` (a 1024x256 trail strip and a 2x2 atlas per hammer). Upload as **Image**.

## Adding one

1. Write its model in `hammer_v2_more.py`, look at it with `art/hammer_v2/build.sh <id>`, then export, generate the rig and upload.
2. Add its texture row to `bake.html`, bake and upload.
3. Add its pose function to `HammerMotion`, a build and a slam to `HammerKo`, and its `Fx` and `Flair` entries in Config (and `ExclusiveSounds` for an Exclusive).
4. Add its id to `RIGGED` in `tests/hammer-skins.luau`.

## The lobby stand

`client/FeaturedCodex` builds the stand and its sign, `FeaturedCodexPage` the shop page, `FeaturedCodexAvatar` the avatar: a copy of yours that only you see. Tunables: `Config.Progress.Featured.Codex` (`Show` is the avatar's list of acts).

- **The copy is a live rig,** anchored at its root only. Before it enters the world its limbs go back to rest on their joints (layered clothing keeps the shape of the pose it first shows up in) and every accessory is welded on by its own attachment, so it doesn't matter which joint Roblox uses for that or whether it has arrived.
- **Its hammer** is welded and tagged like a real one, so `SwingAnim` gives it the hammer's own swing, moving parts and trail. Between swings `SwingAnim.arms` either holds it out to the side in one hand (`"rest"`, `Config.Swing.Rest`) or leaves the arms to an emote (`"free"`).
- **Turns:** it turns to its right to swing (`Turn`). Facing the viewer, the raised hammer goes through the crossbar. Checked every frame for a whole round: it stays out of the sign and the crest, and brushes a post for one frame.
- **Emotes** are made by creators and sold on the avatar Marketplace: Ice Skating (Hawk's UGCs), Spin Item! (Prime Time UGC), Air Guitar (Metal Attire Emporium), Hype the Crowd (MocapAnimations), Dramatic Bow (AnimDawgs). Rowan didn't want Roblox's default dances. Any game may play a Marketplace emote ([Roblox's docs](https://create.roblox.com/docs/characters/emotes)); a plain animation someone uploaded only plays in its owner's games, and Studio refuses it. One that doesn't load is skipped.
- **Finding more:** `AvatarEditorService:SearchCatalogAsync` with `Enum.AvatarAssetType.EmoteAnimation` searches them, and `InsertService:LoadAsset(<Marketplace id>)` holds the `Animation` whose id goes in `Show.Acts`. Look for ones made for a right-handed item.
- **Choke:** they're made for swords, and our hammer is much longer, so for each emote his hand slides up the shaft (`Choke`) and he turns a little (`Turn`). Both were picked by measuring every frame against the goal and the ice.
- **Collision:** a Humanoid turns its torso's `CanCollide` back on once it's in the world, so the avatar turns it off again. (Collision groups don't help: a player fresh in the lobby is still in `Default`.)
- **R6 bodies** can't be posed by `SwingAnim`: theirs only stands there, hammer out to the side.
