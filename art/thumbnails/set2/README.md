# Thumbnails, second set (2026-12-23)

Fifteen 1920 x 1080 thumbnails with real Roblox players: blocky R6 bodies, Studio's own head mesh, three Roblox-made hairs, painted shirt templates and simple inked faces. The hammers, bomb, court and goal are the game's own models. The first set's custom avatars (smooth clay bodies, airbrushed faces, white glow outlines, radial speed lines) looked machine-made, so none of that is used here.

| File | Idea |
|---|---|
| `01-everyone-wants-it` | The whole blue team is chasing you |
| `02-hold-this` | First person: one second left, and your friends are leaving |
| `03-look-up` | Only the hammer's shadow is in the picture |
| `04-me-vs-my-team` | You doing everything, your team doing nothing |
| `05-you-are-the-bomb` | Everyone leans in to look at you |
| `06-clang` | Two swings meet, inked like a comic |
| `07-one-step` | About to land on the ring |
| `08-common-to-exclusive` | Five steps, five hammer rarities |
| `09-zero-seconds` | Just after the fuse ran out |
| `10-lights-out` | One fuse, a lot of eyes |
| `11-photo-finish` | Last-second dive, shot like TV sport |
| `12-the-plan` | The team talk. One player has doubts |
| `13-get-back-here` | First person: you have the hammer |
| `14-stadium-frank` | A smug man is about to meet a hot dog |
| `15-dog-pile` | Everyone on top of the bomb |

## What the top games do (Roblox charts, 2026-12-23)

Looked at the thumbnails of 48 games near the top of the US computer chart. These are impressions, not click data: Roblox doesn't publish other games' click rates.

- **Real Roblox avatars.** Blocky bodies, catalogue hair and flat faces, in most games that show a player at all.
- **One situation you get at once**, usually with a joke or a threat in it (someone asleep beside a monster, a tiny player under a huge egg).
- **First person hands** turn up often, holding the thing the game is about.
- **Few words.** A name, a number or a short label.
- **They don't look alike.** Comic ink, in-game screenshots, flat colour splits and dark scenes all sit side by side.

## Testing them

Upload several that differ, let Roblox's thumbnail personalization share out the views, and judge by qualified play-through, not clicks alone. A small difference needs many thousands of impressions per picture before it means anything.

## Rebuilding

Scripts are in `art/scripts/thumbs/r6/`: `paint.py` (faces, clothes, whiteboard), `r6lib.py` (the R6 rig), `set2.py` (the scenes), `finish2.py` (grade, ink, captions). From `art/scripts/thumbs` in Git Bash:

```bash
export R6_WORK=C:/some/scratch/folder        # about 85 MB per picture
source r6/env.sh
python r6/paint.py "$R6_TEX"
source r6/prev.sh 30 5 01 05                 # quick previews
"$BL" -b --factory-startup -P r6/set2.py -- 01 05 --spp 36
python r6/finish2.py ../../thumbnails/set2 01 05
```

The hair meshes and textures (Brown Hair 62234425, Chestnut Bun 62724852, ROBLOX Girl Hair 48474294) are Roblox's, read through Studio. They live in `art/refs/roblox_avatar/`, which isn't committed.
