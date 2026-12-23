# Thumbnails, third set (2026-12-23)

Fifteen pictures in the styles Rowan picked from the Roblox front page (Snipe For Animals, Volleyball Legends, Huss Valley, Blade Ball, and a grey test-dummy tile). The styles are references only: every scene, pose and prop here is our own, and the hammers, bomb and goal colours are the game's.

- `*.png`: 1920 x 1080, for the thumbnail carousel.
- `square/*.png`: 1024 x 1024 cuts of the same pictures, for the game icon. The five references are all square tiles, so each scene was laid out to work both ways.

| File | Idea | Look |
|---|---|---|
| `01-behind-you` | He hasn't looked up yet | Drawn: thick ink, studs, speed lines |
| `02-last-thing-you-see` | A hammer face, very close | Drawn |
| `03-bonk` | Bonk | Drawn |
| `04-home-run` | You are the ball | Drawn |
| `05-loose-ball` | Two dives at one bomb, from the rafters | Painted: brush shadows, court lines |
| `06-inside-the-goal` | What the goal sees | Painted |
| `07-exclusive` | The Kiln hammer, over the shoulder | Painted |
| `08-batter-up` | A thunder hammer and a very big bomb | Sticker: soft 3D, black outline, white edge |
| `09-all-mine` | Everyone wants it. He is cuddling it | Sticker |
| `10-sweet-tooth` | Lollipop hammer | Sticker, winter |
| `11-special-delivery` | It's the thought that counts | Sticker, winter |
| `12-found-you` | You, in the hammer's reflection | Glossy toy, winter |
| `13-bombman` | A snowman with a problem | Glossy toy, winter |
| `14-high-noon` | Test dummy against the red one | White studio |
| `15-crash-test` | The dummy loses | White studio |

`10` to `13` have Santa hats or snow, so swap them out after the holidays. The other eleven work all year.

## What the references share

One or two characters, very large. Extreme angles. The weapon or ball as big as a person. Hard outlines, flat bright colour, white speed lines, a plain floor and sky. No words at all.

## Rebuilding

Scripts are in `art/scripts/thumbs/r6/`: `paint.py` and `paint3.py` (faces, clothes, floors), `r6lib.py` and `kit3.py` (rig, hats, props, snow), `set3.py` (the scenes), `ink3.py` (the drawn look), `finish3.py` (each picture's finish and its square cut). From `art/scripts/thumbs` in Git Bash:

```bash
export R6_WORK=C:/some/scratch/folder        # about 95 MB per picture
source r6/env.sh; export BL
python r6/paint.py "$R6_TEX"; python r6/paint3.py "$R6_TEX"
bash r6/loop3.sh 01 05                       # small previews on one sheet
"$BL" -b --factory-startup -P r6/set3.py -- 01 05 --spp 28
bash r6/fin3.sh ../../thumbnails/set3 01 05
```

`12` needs its reflection first: render `12a`, then `python r6/finish3.py x mirror`. The hair meshes come from `art/refs/roblox_avatar/`, which isn't committed (see the second set's README).
