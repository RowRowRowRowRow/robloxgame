# Brief: progression system research (2026-12-13)

Two competing proposals, one by Claude and one by Codex (gpt-6.3-astra), done independently. **Research and design only: no code, no Studio, no assets.** Rowan picks or merges afterwards.

## Rowan's request (paraphrased closely)

> Make a progression system. Obviously leveling up, but I want a currency like coins as well, then hammer skins with unique effects, and MAYBE abilities you can buy with coins that replace the base dash ability. Don't add anything yet: do heavy research and come up with a progression system that is meaningful and fun to play, and that will get people both to come back every day and to keep playing games. Design it so playtime is high and players get instant dopamine instead of delayed gratification, but also keep players coming back for more every day. Just adding cosmetics for coins probably won't be enough to keep it interesting. If it's SLIGHTLY pay-to-win, that's okay if we add abilities.

## The game today (read README.md and docs/systems/*.md for detail)

- Bomb Rush: Roblox melee "carry the bomb into the enemy goal" sport. 2 Teams, 3v3 (bots fill), first to 3 goals or 3:00, sudden death on a tie. Matches run back to back from a lobby vote; there is a practice room.
- Combat: a hammer hit eliminates (3 s respawn). Swing (0.35 s wind-up, 16-stud cone), parry (0.25 s window), slam (air swing), Bomb Bash (carrier), **dash (8 s cooldown, refreshed on a K.O. or any goal; the slot Rowan wants abilities to replace)**, skid, slide-jump, wall kick.
- Already built: lifetime K.O.s, wins and goals in DataStores (`server/PlayerStats.luau`), a RUSH LEGENDS board in the lobby with the top 3 by wins standing on podiums. Per-match stats screen. Hammer, gauntlet and armour art (team-coloured).
- Server-authoritative; every remote type-checked and rate-limited. Pure rules in `src/shared/Rules` with Lune tests.

## What each proposal must cover

1. **Research first, with sources.** What makes progression work in successful Roblox games and in comparable session-based competitive games (for example arena/sport games, Blade Ball-likes, Brawl Stars, Rocket League, Fall Guys, Fortnite, Clash Royale). Daily-return mechanics (streaks, daily quests, login rewards, timed events, battle/season passes, limited shops), moment-to-moment rewards (per-K.O./goal payouts, level-up moments, unboxing), and what actually moves D1/D7/D30 retention and session length. Cite sources (URLs) and say how confident each claim is.
2. **Roblox platform rules that constrain the design:** paid random items (PolicyService, published odds), DataStore limits and key design (user IDs in keys), Developer Products vs Game Passes, any current Roblox guidance on engagement/monetization. Check current Roblox docs, not memory.
3. **The design:** levels/XP curve, coins (sources, sinks, numbers per match), hammer skins with unique effects (what "unique effect" means without changing balance), abilities that replace dash (at least 4 concrete ones, with numbers, and how they stay only SLIGHTLY pay-to-win and fair against free players and bots), daily/weekly loops, the instant-reward layer (what fires in the first 10 seconds, the first match, the first session), and the long tail (what a day-30 player is still chasing).
4. **Fit with the game:** which rewards come from playing well vs. just playing (K.O.s, goals, parries, wins), anti-farming (bot matches, AFK, alt accounts), how it shows in the lobby and HUD, and what Robux products (if any) it leads to.
5. **Risks:** where it could feel grindy, unfair or manipulative, especially for a young audience, and how the design avoids that while keeping the fun.
6. **A build order:** an MVP slice that could ship first, then later phases, each with rough effort.
7. **Self-scores (1-10)** for daily return, session length, instant gratification, fairness, and build cost.

## Output

- Claude: `docs/PROGRESSION_CLAUDE.md`. Codex: `docs/PROGRESSION_CODEX.md`. Each works alone and does not read the other's file.
- Markdown, skimmable: tables for numbers, short sections. Under ~5,000 words.
