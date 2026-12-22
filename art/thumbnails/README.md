# Ad thumbnails

Ten 1920 x 1080 thumbnails, rendered in Blender (Cycles) from the game's own models: the Relay armour kit, the v2 hammers, the v3 bomb, the Four Presses court, the goal and the hammer effect textures. Made for these images only: the avatars' faces and plain body blocks, and the explosion, sparks, lightning, confetti and backdrops.

| File | Idea | Why it should get clicks |
|---|---|---|
| `01-last-second` | First person: you hold the lit bomb, an enemy swings | Puts the viewer in the game. Several bomb games on Roblox use the same first-person view |
| `02-dunk` | Leaping at the enemy goal with the bomb | Shows the goal of the game in one picture |
| `03-big-hammer` | Giant hammer over a panicking carrier | Size contrast, and you want to see what happens next |
| `04-parry` | Hammer meets hammer, orange against blue | Rivalry and the team colours; the only one with a word on it |
| `05-seal-hammer` | Smug player with the Rink Captain | Odd and funny: "why is there a seal on it?" |
| `06-explosion` | Walks away from the blast | Joke pose, strongest light |
| `07-chase` | Everyone wants the bomb | The game in one picture: you run, they chase |
| `08-collection` | The seven Legendary and Exclusive hammers | Things to collect |
| `09-thunder-slam` | Cloud Nine swung at the lens | Big prop near the camera, as in the top volleyball and sword games |
| `10-one-second-left` | Close-up, sweating beside the bomb | One face, one feeling, easy to read when tiny |

### Everyday-player versions

`03b`, `05b`, `07b`, `08b` and `10b` are the same scenes with an original everyday player in place of the armoured one: swept brown hair, a team-orange hoodie with a bomb badge, joggers. The hair and clothes are our own models, not a Roblox catalogue avatar. In a match players wear the armour and the helmet hides their hair, so the armoured versions are closer to what a match looks like.

## What the research says (2026-12-22)

There is no public data that measures which thumbnail traits cause clicks. The best source counts traits in games that already do well.

- **905 chart games counted** ([clipclip](https://clipclip.io/guides/roblox-thumbnail-ctr), sells a thumbnail maker): 72% show a character or creature, 66% are polished 3D renders, 57% have no words besides a logo, 29% have one to three. An expressive face is in 51% of the busiest quarter and 29% of the quietest.
- **Roblox's own tests** ([thumbnail docs](https://create.roblox.com/docs/production/publishing/thumbnails)): showing each player the thumbnail that suits them gave +8.5% qualified play-through on average, up to +50% for some games. So several different ideas beat one "best" image.
- **Seen on Roblox's search pages** for bomb, hammer and volleyball games: one large avatar, one oversized prop close to the lens, a plain bright background, few words.

Roblox's rules used here: 16:9, under 3 MB, nothing important along the bottom edge, no violent contact (no hammer touches anyone), no promotional claims, and only things that are in the game.

## Running the test

1. Put all ten in one campaign (the [Ads Manager docs](https://create.roblox.com/docs/production/promotion/ads-manager.md) allow 25 and say they are shown evenly).
2. Judge by **plays per impression** and cost per play, not clicks alone. Plays can take 48 hours to show up.
3. Switch off the weakest, then make variations of the best two.
4. Use the best two to five as the game's Home thumbnails, where Roblox picks per player.

## Rebuilding

Scripts are in `art/scripts/thumbs/`: `faces.py` (faces), `thumblib.py` (loading, posing, effects, render), `scenes.py` (the ten scenes), `finish_all.py` (grading and type), `card_test.py` (real card sizes).

Set `THUMB_WORK` to a folder for the render passes (about 83 MB per image) and `THUMB_FONTS` to a folder holding `LuckiestGuy-Regular.ttf` (Roblox Studio has it in `content/fonts`). From `art/scripts/thumbs`:

```bash
blender -b --factory-startup -P scenes.py -- 05 --frame              # print picture positions, no render
blender -b --factory-startup -P scenes.py -- 05 --pct 25 --spp 6     # quick preview
blender -b --factory-startup -P scenes.py -- 05 --spp 48             # final; add --save to keep a .blend
python finish_all.py 05

# everyday-player version (03 05 07 08 10)
blender -b --factory-startup -P scenes.py -- 05 --casual --spp 48
python finish_all.py 05b
```
