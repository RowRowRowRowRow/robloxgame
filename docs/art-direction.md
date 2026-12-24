# Art direction: scrap-tech arena sport

Bomb Rush is a televised sport played with an unstable energy core, in a world where competitive entertainment runs on cores like this. Arenas are built from salvaged metal, machinery and industrial platforms, and lit up with bright energy tech. Players are **contestants, not soldiers**: there are no guns and no military gear, and the mood is playful.

Touchstones are moods, not things to copy: the clean arena-sport feel of competitive shooters, the loud colour identity of ink-splat games, the broadcast presentation of car-football games, and Roblox's chunky, exaggerated style. We make our own shapes, names and art.

**Test:** the game should be recognisable from a small thumbnail. That means two strong team colours on a dark metal stage, with glowing energy trim.

## Palette

| Role | Name | Hex | Used for |
|---|---|---|---|
| Team A | Energy orange | `#FF7138` | Orange team: goal, floor half, trim, chips, bot bodies |
| Team B | Electric blue | `#38C8FF` | Blue team: as above |
| Team C, accent | Acid green | `#B7FF43` | Green team in 4 Teams; positive feedback (ready, +1) |
| Team D, accent | Neon violet | `#A77BFF` | Violet team in 4 Teams; Free-for-all mode identity; cosmetics |
| Structure | Gunmetal | `#252C38` | Walls, frames, machinery, UI panels |
| Neutral | Warm white | `#F2EBDD` | UI text, floor lines, signage, neutral highlights |

There are two reserved effect colours, outside the team set:

| Name | Hex | Used for |
|---|---|---|
| Danger red | `#FF3B30` | Only for threat: enemy wind-up flash, low fuse, K.O. |
| Core gold | `#FFD23F` | The energy core (bomb glow, carrier highlight, fuse bar), goals scored, parry |

Rules:
- **Orange vs Blue is the main match-up.** 2 Teams is always Orange vs Blue. 4 Teams adds Green and Violet.
- **Red means danger and nothing else.** No team is red.
- **Team colours stay off generic effects,** so a colour on screen always means a team or a state.
- **Avoid an all-grey, all-metal look.** Metal is the stage; team colour and energy light are the show. Large surfaces carry team colour (each half of the floor is tinted towards its team).

## Materials and shapes

- **Structure:** gunmetal `Metal` / `DiamondPlate` panels, chunky frames, exposed bolts, pipes, hazard stripes. Shapes are bulky and slightly oversized (Roblox-friendly), not sleek and realistic.
- **Arena floor** (2026-12-15): matte composite deck panels, not metal. The `ArenaDeck` MaterialVariant (`default.project.json`; 20 studs per tile) is modelled and rendered to maps in Blender by `art/scripts/arena_floor.py`, neutral so each half keeps its team tint. World's `deck` uses it for every pitch and the practice room. Its base material stays `DiamondPlate`, so grip is unchanged. MaterialVariant maps can't be set by game scripts: the place itself must hold the variant. Screenshot: `art/renders/ingame/arena_floor_deck.jpg`.
- **Energy:** `Neon` strips and rings in team colours or core gold, used sparingly as trim, so they read as light.
- **No two colours on one plane.** Flush faces flicker as the camera moves (z-fighting): leave 0.03 studs between them. For parts in code, see the note in `World.luau`. For models, `art/scripts/unfight.py check|fix <group>` finds and separates them in the exported FBX files; `br.export_fbx(..., flush=True)` does it on export.
- **Play-space surfaces stay simple and flat** so movement and readability aren't affected. Decoration sits outside the walls, or is flush and non-colliding.

## Lighting

**Dusk circuit** (since 2026-12-06): the match is played at the end of the day, in a stadium on the edge of a neon city. A low sun (`ClockTime` 17.45) and a violet-pink haze (`Atmosphere` density 0.36) give a warm dusk sky; floodlights on the corner pylons (`SpotLight`s) and neon trim carry the light. A procedural skyline of hazy violet-grey towers with neon window bands rings each pitch (`World` `skyline`, kept clear of every venue). Neon strips run along the foot of the walls in each half's team colour, and the kick-off spot sits in a warm neon ring. Full night was tried and rejected: the gunmetal floors went black and characters stopped reading. Characters must read clearly against the floor; that rule wins over mood.

Mild bloom (0.55) so neon glows. The practice room gets soft overhead fill lights; the lobby has only its two hall lamps and keeps its authored colours (`World.toneDown` skips `LobbyDecor`).

## Type

Big display text (GOAL!, titles, scores, timers, coins, prices, item names) uses Bangers, set in one place: `Config.DisplayFont` (`CoreKit.ROUND` in the client kit). Rowan picked it over FredokaOne on 2026-12-24. Its strokes are thin and it has no lower case, so keep it at about 14 px or more in design size and give it a dark outline over the world. Small UI text uses `GothamBold`/`GothamBlack` (Roblox draws both as Montserrat). Each level badge has its own font (`Config.LevelStyles`). Text is warm white on gunmetal panels.
