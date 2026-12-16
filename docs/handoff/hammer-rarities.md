# Brief: hammer rarities, locker showcase and many new hammers (Codex, gpt-6.3-astra)

Branch / worktree: `codex/hammer-rarities` in `../robloxgame-codex-hammers`

Reference video, recorded by Rowan: `.agent-logs/reference/reference.mp4` in this worktree (a copy, because your sandbox can't read the Videos folder). `ffmpeg.exe` and `ffprobe.exe` are in the same folder.

Files you may change:
- Stage 1: `docs/references/hammer-rarity-reference.md`, `docs/proposals/hammer-catalogue.md`, `src/shared/Config.luau`, `src/shared/Rules/**`, `src/client/**`, `tests/**`, `docs/systems/hammer-skins.md`, `docs/systems/ui.md`
- Stage 2: also `art/**` and `src/server/ArtAssets.luau`
- Both: the `## Codex report` section at the end of this file

Do not touch anything else. If another file needs a change, say so in the report.

## What Rowan asked for (their words)
> i want to add hammer rarities, and associate colors with them, making it distuingishable. i sent a refrence, send to codex and tell it to study and replicate it, but with our style of the game. i want the hammer model to be showing when the locker is opened as well as a popping title for its rarity and a color that associates with its rarity. common, rare, epic, legendary, and exclusive. also tell it to keep in mind the different hammer models that could be made copying those swords. i want alot more hammer skins, and funny ones like a "hot dog" sword could be in the game as well.

Rowan chose you to watch the video because you are better at it. Claude has not watched it and knows nothing about its contents, so nothing in this brief describes it. If the video and a guess of ours below disagree, follow the video and say so.

The work has two stages, run one after the other in the same session. Do only the stage the prompt names.

## Stage 1: study, rarities and locker

### 1a. Study the video first
Watch all of it, start to finish, frame by frame where something animates. Write `docs/references/hammer-rarity-reference.md`:
- each screen and what the player does on it, with timestamps
- layout: where the weapon model, name, rarity title, list or grid, price and buttons sit, with rough proportions
- how each rarity looks: colour, gradient, outline, background, glow, animation, and timing of anything that pops
- how the weapon model is presented: angle, rotation, lighting, framing
- every sword you can make out: timestamp, rarity if shown, silhouette, theme, and what makes it appealing
- what you could not make out. Mark guesses as guesses.

Keep extracted frames under `.agent-logs/`, which git ignores.

### 1b. Design the catalogue
In `docs/proposals/hammer-catalogue.md`, list the new hammers to model in stage 2: at least 16, spread over the rarities, with several funny ones. A hot dog hammer is required. Take ideas from the swords in the video, reworked as hammers in our style. Capture what makes each one appealing, but give it our own name and shape, and don't copy another game's names, logos or textures. For each: id, name, rarity, silhouette, parts and materials, trail and hit colours, blurb, and which sword inspired it. Higher rarities should look more impressive at a glance, through shape as well as colour.

### 1c. Build rarities and the locker
- Five rarities, in order: Common, Rare, Epic, Legendary, Exclusive. One source of truth in `src/shared/Config.luau` (order, title, colours). Colours must be easy to tell apart, also for colour-blind players (the title text always shows too), and come from `Config.Palette` where one fits. `DangerRed` is reserved for threats. Say in your report where a rarity colour could be mistaken for a team colour and how you avoided it.
- Opening the locker shows a large, real 3D hammer model straight away, starting with the equipped one, plus its name and a rarity title that pops in with its rarity colour. Selecting another hammer swaps the model and pops the title again. Every entry in the list or grid also shows its rarity colour.
- Every skin needs a model in the showcase, including those that only repaint the standard hammer, and a sensible fallback if art has not loaded.
- Follow the reference's layout and feel, in our style: read `docs/ART_DIRECTION.md`, `docs/art-direction.md`, `docs/systems/ui.md`, and reuse `CoreKit`, `ArtTemplates` and the `turntable` in `src/client/RewardUi.luau` (share it, don't duplicate it).
- Keep what works today: equip, buy, not enough coins, `source` items, loading state, live refresh without losing the selection, gamepad selection, narrow phones and short screens. The Abilities and Quests panels share `openProgress` in `src/client/MenuUi.luau` and must not change.
- The list must stay usable with 25+ hammers. Stop animation when the panel closes, and don't keep 25 live 3D views running.
- The server still decides ownership, price and equips. Saved profiles and existing item ids must keep working. Core Breaker stays Exclusive, day 7 only and never sold.
- Only put skins in the shop that exist. Stage 2's hammers are added to Config in stage 2.
- Add tests: every skin has a valid rarity and style, `SkinOrder` matches the skin items, and any pure sorting or layout logic.

## Stage 2: the hammers
- Model the catalogue in Blender, following `docs/ASSET_SPECIFICATIONS.md`, `docs/systems/hammer-skins.md`, and every limit in `docs/briefs/core-breaker-codex.md` under "Hard limits" (shaft, grip, origin, head size, team-glow parts, part roles, triangle and object counts). `art/scripts/hammer_core_breaker.py` is the pattern. Gameplay reach never changes.
- Every hammer must be a new silhouette, not a recolour. Share helper code between them.
- Deliver scripts in `art/scripts/`, `.blend` files in `art/blender/`, one FBX per hammer in `art/exports/hammer/`, and renders in `art/renders/hammers/`: one hero per hammer, one line-up of all of them grouped by rarity, and one silhouette sheet. Look at the renders and fix weak ones.
- Wire each into `Config` (item, rarity, price or source, style, `Models`, and an asset id of 0) and `ArtAssets`. Until an id is filled in, the hammer must not be for sale or shown in the locker. Claude uploads the FBX files and fills in the ids.
- Blender is `C:/Program Files/Blender Foundation/Blender 5.3/blender.exe`, headless only. Don't touch an open Blender window.
- Write `art/reports/hammers.md`: a table of objects and roles, triangle counts, bounds against the standard hammer, proposed prices, and anything weak or unresolved.

## Rules for both stages
- Read `CLAUDE.md` first. Source files are CRLF. Claude works in the main checkout and won't edit your worktree.
- `export PATH="$HOME/.rokit/bin:$PATH"` (Git Bash), then `lune run tests/run` and `selene src` must pass. Don't rebuild `build/`.
- No commits (the sandbox can't commit in a linked worktree, so Claude commits for you), pushes, uploads or Studio. Don't touch untracked files you didn't create.
- If something blocks you (the video won't decode, Blender won't run), stop and say exactly what failed. Don't work from guesses about the video.
- Append `## Codex report` to this file and finish with the same short report: what the video shows, files changed, decisions and prices Rowan should check, test and lint results, and what is unverified.

## Codex report

**Stage 1 complete** on `codex/hammer-rarities`. No Stage 2 assets or shop entries, commits, build, uploads or Studio changes.

- Reviewed all 349 frames (12.78 s). The clip shows diagonal thumbnails, a three-column scroll and coloured hover details. The right pane stays empty. The rotating model and 0.30 s title pop are additions requested for Bomb Rush.
- Added `docs/references/hammer-rarity-reference.md` and `docs/proposals/hammer-catalogue.md`. Updated `docs/systems/hammer-skins.md`, `docs/systems/ui.md` and this brief.
- Updated `Config.luau`, `MenuUi.luau` and `RewardUi.luau`. Added `LockerRules.luau`, `LockerUi.luau` and `HammerPreview.luau` for the responsive grid and single shared turntable with painted fallback.
- Mint Rare and periwinkle Epic could resemble Blue or Violet. Separate swatches, written titles, one to five marks and neutral preview accents distinguish them. DangerRed stays reserved.
- Existing prices and IDs are unchanged. Core Breaker remains Exclusive, day 7 only. Review the 20 proposed designs including Stadium Frank, coin prices of 500 / 1,200 / 3,000 / 5,000 from Common through Legendary, and two event-only Exclusives.
- Updated `tests/hammer-skins.luau` and `tests/run.luau`, added `tests/locker.luau`. Lune passed 293 tests. Selene reported zero errors, warnings or parse errors.
- Studio verification remains for live art and framing, font fit, touch, gamepad and server transactions. No other open issues or disagreements.

**Stage 2 complete** on `codex/hammer-rarities`. Stage 1 was accepted at `b1af8ab`. No client edits, uploads, commits, build or Studio session in Stage 2.

- Built and critiqued Stadium Frank and Split Orbit first. Raised yellow mustard, a projecting sausage and split sesame bun make the hot dog readable. Opposed crescents frame Split Orbit's illuminated satellite.
- Added `art/scripts/hammer_catalogue.py` and `hammer_sheets.py`, 20 blends, 20 FBXs and 20 heroes. Reviewed the [line-up](../../art/renders/hammers/lineup.png) and [silhouettes](../../art/renders/hammers/silhouette.png). [Art report](../../art/reports/hammers.md) lists every mesh, role, price and measurement.
- Updated `Config.luau` and `ArtAssets.luau`. All IDs are zero. Review 500 / 1,200 / 3,000 / 5,000 coins from Common through Legendary. Upload IDs enable only those 18 skins. Rink Captain and Victory Lap stay hidden and unobtainable even with IDs. Core Breaker stays day 7 only.
- Blender 5.3.1 reimported all 20 FBXs against saved blends. Maximums were 4,752 triangles, 14 meshes and 114.49% of standard in any direction. All idle heads cleared centre.
- Extended `tests/hammer-skins.luau` for release gates and importer-to-locker colours. Lune passed 295 tests. Selene reported zero errors, warnings or parse errors.
- `HammerFx.luau:106` and `ViewModel.luau:469` can tint gold Neon cores to team colour in first person. Check this, live import, framing, swings and transactions in Studio. No other open issues or disagreements.

**Follow-up** after Studio acceptance of the original locker
- `LockerUi`, `HammerPreview` and `LockerRules` now show lazy, static diagonal card models. One build per frame, at most five nearby rows, flat swatches until art arrives and text only on short cards. No Config or asset ID changes.
- `HammerFx.dress` preserves gold cores in first person. Updated `tests/locker.luau`, `tests/hammer-skins.luau` and both UI and hammer skin system docs. Lune passed 309 tests including Core Breaker, Split Orbit, fallback lights and 23-card scrolling. Selene was clean.
- Checked projected framing on 22 Blender models at seven sizes. Studio appearance and low-end device performance remain unverified for this follow-up. No build, commit or disagreements.
