# Featured stand v2 (Codex): an original Blender build

Rowan's feedback on v1: both stands copy the reference image too closely (your avatar on a round dais, a framed NEW ITEM poster sign, a BUY pedestal box, a floating title with a NEW! badge). Redo **your** stand (`Config.Progress.Featured.Version = "codex"`) as an original piece, modelled in Blender, so it looks much better than v1.

## Be original

- Don't use any of these from the reference: round dais, framed poster sign, BUY box pedestal, floating title with a NEW! badge.
- Don't overlap with Claude's v2 either. Claude is building a parked **ice-resurfacer vehicle** with the avatar riding on it. No vehicles.
- Theme: **Rink Captain**, an Exclusive hammer ("The crowd taught it to clap."). Ice rink, hockey, crowd, captaincy. Exclusive colour is orchid pink (`Config.Palette.Orchid`). The lobby is the rooftop oval (violet, gold, orange and blue accents; `docs/art-direction.md`).
- Pick one strong idea. Write it up in 3 to 5 lines at the top of your script.

## Keep (the backbone)

- The player's own avatar holding Rink Captain (`client/FeaturedCodexAvatar.luau`). You may re-pose or re-stage it.
- An E prompt that opens your page (`client/FeaturedCodexPage.luau`). It buys, shows OWNED, and has TRY IT.
- The price and an OWNED state, readable from the spawn side. Put the text on SurfaceGuis on model parts, not baked into the mesh.
- If your page echoes the reference's look, restyle it too.

## Pipeline (already wired up, don't change it)

- **Blender:** `"C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b -P art/scripts/featured_codex.py`. Use `art/scripts/brlib.py`; see `barricade.py` for an example.
- **Frame:** the stand's base (floor centre) at the origin, Z up, the front facing Blender **-Y**. Keep it about 16 studs wide or less (1 Blender unit = 1 stud) and about 14 tall.
- **Part names:** `<Piece>__<look>`. Use one mesh object per piece and look, and keep it to about 40 objects or fewer. Looks are the `FOUNDRY_LOOK` keys in `src/server/ArtAssets.luau`: `paint_orange paint_blue paint_white paint_violet paint_mint paint_pink paint_gold dark steel brushed brass rubber void glow_gold glow_orange glow_blue glow_white glow_green glow_violet glow_pink glow_mint ice glass chrome vinyl concrete panel roof`. `glass` draws see-through.
- **Anchors** (where code places the avatar, text and prompt): add small boxes named `Anchor<Name>__void`, for example `AnchorAvatar__void` or `AnchorPrice__void`. Code finds them by name and can hide them.
- **Export:** write the FBX to `art/exports/featured/BR_FeaturedCodex.fbx` with brlib's `export_fbx`. Print the exported world bounds (min and max X, Y, Z), because Claude needs them for `Config.Art.Featured.Codex.size` and `centre`.
- **Renders:** two or three Cycles renders to `art/renders/featured/codex_*.png`, at least one from the spawn side.
- **In game:** the server loads it into `ReplicatedStorage.ArtAssets` as `FeaturedCodex`, already coloured, scaled and centred on the base (Roblox: Y up, front toward -Z, which is `base.LookVector`). In `FeaturedCodex.luau`, clone `Art.get("FeaturedCodex")` and `PivotTo(base * CFrame.Angles(0, turn, 0))`, where `turn` is `Config.Art.Featured.Codex.turn`. Keep the code-built stand as the fallback when the model is missing.

## Rules

- Only edit `src/client/FeaturedCodex.luau`, `FeaturedCodexAvatar.luau`, `FeaturedCodexPage.luau`, `art/scripts/featured_codex.py`, and new files under `art/exports/featured/` and `art/renders/featured/`. Don't touch `src/shared`, `src/server`, other client files, `build/`, or git.
- Don't upload anything. Claude uploads the FBX and sets the id.
- Run `selene src` (via `~/.rokit/bin`) before you finish.
- **Report:** the concept, the files you changed, the bounds, and anything Claude should know (anchor names, `turn`).
