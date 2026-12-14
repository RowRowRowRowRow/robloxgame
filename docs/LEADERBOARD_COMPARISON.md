# Leaderboard kit: Codex vs Claude (2026-12-13)

Brief: `docs/briefs/leaderboard-2026-12-13.md`. Sheet: `art/leaderboard/comparison.jpg`.
- **A. Codex (gpt-6.3-astra), "Split Wing":** `art/leaderboard/codex/`, `docs/LEADERBOARD_CODEX.md`.
- **B. Claude, "Standings Gantry":** `art/leaderboard/claude/`, `docs/LEADERBOARD_CLAUDE.md`.

## Scores (Claude's independent scoring, 1-10)
| Criterion | A Codex | B Claude |
|---|---:|---:|
| Readability | 8.5 | 7.5 |
| Originality | 8 | 6 |
| Material quality | 8 | 6 |
| Art-direction consistency | 8.5 | 7.5 |
| **Overall** | **8.3** | **6.8** |

(Self-scores: Codex 8.5, Claude 7.4.)

**A wins.** It has a much bolder silhouette: orange and blue hinged wings that split the board by
team. It also has real sports typography (RUSH ⚡ LEGENDS crown, TOTAL WINS plaque), the lobby's
lightning mark, chunkier podiums with big numerals, and richer surface detail. Its 31 x 9 screen
matches the current board's footprint.

Cons of A: the category plaque is a fixed mesh ("TOTAL WINS"). Our board shows three stats, so it
needs a SurfaceGui header or three plaques. The podium tops use the rubber look.

B is cleaner and more modular (a separate 16:9 freestanding display and wall unit, and a header
screen for the category). But it reads as a generic sci-fi monitor next to A, with flatter
materials and smaller numerals.

**Decision (2026-12-13):** Rowan picked A, Split Wing. It is in the game: the header plaque now reads ALL-TIME (the board shows three stats), and the kit stands at 0.85 scale so it clears the gallery balcony and stands. See `art/leaderboard/integration/export_board.py` and `Config.Art.Lobby`.
