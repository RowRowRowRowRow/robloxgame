# Thumbnails, fourth set (2026-12-24)

Ten new ideas in the drawn look of the third set (blocky players, thick ink, huge props, speed lines, no words). What's new: every picture has its own background colour, and "bacon", the default avatar most players read as "me", joins the cast. The hammers, bomb, parry, slam disc, wall kick, skid and Bomb Bash are all in the game.

- `*.png`: 1920 x 1080, for the thumbnail carousel.
- `square/*.png`: 1024 x 1024 cuts of the same pictures.

| File | Idea | What it promises | Background |
|---|---|---|---|
| `01-face-off` | Orange and blue nose to nose, one lit bomb between them | Which side are you on? | Orange / blue split |
| `02-nope` | You stop a giant hammer with one hand and a smirk (the parry) | You can shut anyone down | Gold |
| `03-slam-zone` | You from above, about to land on someone stood in the red disc | The big hit is yours | Indigo and red |
| `04-do-not-sneeze` | Cross-eyed at a fuse on the end of his nose | One second left | Violet |
| `05-that-one` | Your hand takes the seal hammer from a rack of dull ones | I want that | Coral |
| `06-plunger-to-crown` | Sad with a plunger, then grinning with a crown and the Kiln Crown | That will be me | Grey / magenta |
| `07-bomb-bash` | First person: you ram the bomb into somebody | This feels good to do | Pink |
| `08-off-the-wall` | Kicking off a wall with the bomb as a hammer hits below | You can move like this | Yellow and violet |
| `09-limbo` | Sliding under a swing with the bomb | A near miss | Teal |
| `10-right-behind-me` | He heard something | Can I survive that? | Crimson and black |

## Why these ten

Roblox's sport chart and its newest hits were scanned on 2026-12-24 (about 45 games). Blue sky, green grass and snow were on most sport tiles, almost nobody used flat gold, violet or coral, and one game showed a hammer. The ideas each use a different formula (face-off, impact, size gap, face, hands, change, danger), so Roblox can learn which one works. This is a reading of other games' pictures, not click data: nobody can promise a click rate.

`15-look-up` in the first set is the same slam moment in the old clay style; use one or the other.

## Testing them

Roblox personalizes between 2 and 5 active home thumbnails, so don't upload all ten at once. A first round with five different feelings: `02`, `04`, `05`, `07`, `10`. Leave them for at least 7 days, then swap the weakest for one of the others.

`02`, `03`, `07` and `09` show or imply a hit. There is no blood or wound, but if moderation refuses one, `04`, `05` and `06` are the safest.

## Rebuilding

Scripts are in `art/scripts/thumbs/r6/`: `paint4.py` (new faces, the bacon player's clothes and hair), `set4.py` (the scenes), `finish4.py` (backgrounds, ink and square cuts), on top of the third set's files. From `art/scripts/thumbs` in Git Bash:

```bash
export R6_WORK=C:/some/scratch/folder        # about 150 MB per picture
source r6/env.sh; export BL
python r6/paint.py "$R6_TEX"; python r6/paint3.py "$R6_TEX"
python r6/paint4.py "$R6_TEX" path/to/avatars/bacon "$R6_AVATAR"
bash r6/loop4.sh 01 05                       # small previews on one sheet
TMO=3000 bash r6/prev4.sh 100 24 01 05       # full size
N=3 bash r6/fin4.sh ../../thumbnails/set4 01 05
```

`path/to/avatars/bacon` comes from the roblox-thumbnails skill: `py scripts/get_avatar.py bacon --out avatars`. Its hair and clothes are Roblox catalogue items; the hair is saved to `art/refs/roblox_avatar/`, which isn't committed.
