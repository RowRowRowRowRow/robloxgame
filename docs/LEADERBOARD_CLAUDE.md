# Leaderboard kit: Claude's version ("Standings Gantry")

Brief: `docs/briefs/leaderboard-2026-12-13.md`. Everything is in `art/leaderboard/claude/`.

## Concepts
Three silhouettes (`renders/concept_*.png`, `renders/concepts_sheet.png`):
- **A Gantry**: an octagon-chamfered screen slung in splayed, angled legs under a raked visor that
  carries the category header. The most recognisable silhouette, and the legs give the "angled
  mechanical supports" a real job.
- **B Monolith**: a tall tilted terminal slab with cooling fins. It reads as a generic slab.
- **C Broadcast Wing**: a wide screen with raked side pylons. Strong, but too wide for the lobby's walls.

**Selected: A.**

## The kit (one collection, one FBX each in `exports/`)
| Module | What | Screen (SurfaceGui) | Triangles |
|---|---|---|---:|
| Freestanding | chamfered bevelled housing (2.6 deep, screen recessed 0.7), visor with orange/blue under-lights, splayed gantry legs with hydraulic struts, feet, rear brace | `Freestanding_Screen`: 16 x 9 studs, centre 9.5 up, faces Roblox +Z | 2,082 |
| WallMount | same housing on a back plate with four raked bracket arms (wall 4.8 behind the face) | `WallMount_Screen`: 16 x 9, faces +Z | 1,706 |
| Header | trapezoid light box: warm-white frame, gold top line, orange/blue end chevrons | `Header_Screen`: 7.6 x 1.5, faces +Z | 202 |
| Podiums | 1st (3.0 high, gold), 2nd (2.1, white), 3rd (1.5, orange): faceted warm-white pedestals, gunmetal lips, lit bands, extruded rank numerals | standing tops `Podium1/2/3_Top` | 4,012 |
| Signage | RUSH LEGENDS in extruded Impact on a bevelled gunmetal beam with raked end caps, orange/blue edge lights | none | 6,136 |

- Objects are named `<Module>_<look>__<look>` (screens and podium tops by their own names), so the
  game can restore colours by the brlib look key. Exported at 1 unit = 1 stud.
- Editable: `leaderboard_kit.blend`. The script `scripts/kit.py` rebuilds everything (`-- concepts`
  and `-- build`).

## Renders
`renders/selected_front|side|threequarter|playercam|kit.png` and `renders/claude_sheet.jpg`. The
screens are shown empty (dark glass with a faint blue glow), the way the game shows them before the
SurfaceGui fills them.

## Self-evaluation (1-10)
- **Readability 8:** a 16 x 9 screen at a 5.5-stud eye height from about 17 studs fills the view and
  sits square to the player. The header and sign read from across the lobby.
- **Originality 6.5:** the gantry legs and raked visor are deliberate, but a chamfered screen frame
  is a familiar sci-fi move.
- **Material quality 6.5:** clean palette use and real bevels. But it's mostly flat planes: the
  cheek panels and vents are simple boxes, and there's no surface breakup on the gunmetal.
- **Art-direction consistency 8.5:** palette, warm-white plates, restrained orange/blue lines and
  the hazard-free industrial look match the halls and Foundry.

**Weakest points:** the side view is plain, the podium numerals are small on the 3rd step, and the
header floats on two thin masts.
