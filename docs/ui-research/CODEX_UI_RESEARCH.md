# Bomb Rush UI research · Phase 1

**Make the next action obvious.** Today [Config](../../src/shared/Config.luau) offers only 2 Teams. Lead with **Ready · 3v3** and the countdown. One vote can start the match early, and doing nothing still lets the timer run out. Save “Choose a mode” for multiple options.

Keep the clear centre and score hierarchy of [Concept C](../references/hud/C-Hybrid-Sports-Arcade.png). In the [default live capture](../references/hud/results/claude-live.jpg), the carrier chip and the sentence below both announce enemy possession. Combine them into one line, e.g. **ENEMY · MALLET · 10.7s**. In the [fixture](../references/hud/results/claude-fixture.jpg), the bright Parry tile competes with the fuse. Give the fuse the strongest contrast and follow live ability states. Today carrying gives **Bash** and locks Parry and the equipped mobility slot.

## Voting and intermission

| Game and platform | Screen to inspect | Apply to Bomb Rush |
|---|---|---|
| [Piggy](https://www.pocketgamer.com/roblox/piggy/) · Roblox | Map vote, chapter grid | Keep the count attached to its mode name, including zero. Make the whole tile tappable. |
| [Tower Defense Simulator](https://www.online-station.net/pc-console-game/990703) · Roblox | Map lobby, “Vote For A Map” and Ready counter | Pair the action with participation feedback. Show a count without a required-player denominator, since one vote can suffice. |
| [Murder Mystery 2](https://www.lemon8-app.com/luvstruckrose/7365948333002834438?region=us) · Roblox | Lobby map vote, three raised pads | Give each mode a permanent place and a distinct silhouette. Keep the order stable as votes arrive so a second tap lands on the intended choice. |
| [Halo: The Master Chief Collection](https://halo.bungie.org/halobulletins/169) · Xbox One | Pre-match map and mode ballot, Warlord screenshot | Use aligned rows with a primary mode name, secondary team size and a single shared countdown. Leave rosters for VS. |
| [Overwatch 2](https://esportsinsider.com/overwatch-2-map-voting-explained) · PC / console | Three map cards with mode labels and tallies | Separate the selected outline from the total. Announce the winner only on server lock. Highest count wins, with ties resolved on the server. |

## From lobby to payout

| Game and platform | Screen to inspect | Apply to Bomb Rush |
|---|---|---|
| [Epic Minigames](https://progameguides.com/roblox/all-shine-locations-in-roblox-the-games-2024-all-experiences/) · Roblox | Lobby, Epic Minigames section of the guide | Keep utilities on the left edge so the hub stays visible. Retain text labels for Locker, Practice, How to Play, Settings and Stats. |
| [Blade Ball](https://chanhtuoi.com/xep-hang-blade-ball-p11609.html) · Roblox | Abilities tab, selected skill and price | Separate browsing from commitment. Show the selected ability’s effect and distinguish Try, On Trial, Buy and Equipped. Keep Skins and Quests one tab away. |
| [THE FINALS](https://www.superjumpmagazine.com/the-finals-open-beta-impressions/) · PC / console | Three-contestant team lineup | Make the team name and roster a single visual group in VS. Carry the same colours and order into the score strip. |
| [Rocket League](https://gamefabrique.com/games/rocket-league/) · Switch / PC | Match HUD, stadium screenshots | Put scores immediately beside a fixed-width clock. Shorten outer labels first when chat opens. |
| [Splatoon 3](https://nintendoeverything.com/how-to-play-rainmaker-in-splatoon-3/) · Switch | Rainmaker possession and checkpoint prompt | Pair pickup with a short instruction. Then let the carrier’s fuse and SCORE chevrons over eligible rings guide the run. |
| [BedWars](https://euphemos.org/2022/07/16/tips-on-roblox-bedwars-part-2-2/) · Roblox mobile | Touch HUD, desert arena | Preserve two thumb zones. Keep the fuse above the bottom edge and out of the right action cluster. |
| [Omega Strikers](https://www.148apps.com/omega-strikers/everything-you-need-to-know-right-now-about-omega-strikers/) · iOS / PC | Between-set ability summaries | Use a short effect line in the Locker. During play keep only the equipped verb, input and current availability in each fixed slot. |
| [RIVALS](https://tenor.com/view/roblox-rivals-gif-8405306486989370572) · Roblox | 3v3 defeat scoreboard | Lead with outcome and score, then aligned player rows. Outline the local row and mark MVP separately so both remain findable. |
| [Mario Strikers: Battle League](https://foreverclassicgames.com/reviews/2022/6/mario-strikers-battle-league-review) · Switch | Post-match statistics, 4–3 result | Keep comparable numbers in straight columns. Group goals, K.O.s, steals, parries and score above awards. Give personal earnings their own moment back in the lobby. |

## Shared constraints for phase 2

- **Vote lifecycle.** Follow [VoteUi](../../src/client/VoteUi.luau), `Config.ModeOrder` and server time. Show the 15 s countdown, allow changes while eligible, mark **Your pick** from the snapshot, then disable input, dim losers and show the locked winner through the 1.5 s delay. Keep tap, click, configured D-pad hints and practice Alt access. Voting from practice joins play.
- **Fit.** Keep `IgnoreGuiInset = false` and `ResetOnSpawn = false`. Pass the entire top-centre vote or score/possession group through [ChatClear.place](../../src/client/ChatClear.luau) below Roblox’s top bar. Its scale floor can still leave overlap. Collapse secondary copy or reflow before shrinking targets. Check chat open/closed at 844×390, 1366×768 and 1920×1080. Keep movement, camera drag, jump and all four existing touch buttons clear. Skip duplicate desktop tiles on touch.
- **Live play.** Draw from [HudView](../../src/client/HudView.luau). Show decimal seconds, a pause mark on a loose core and the same remaining time after a steal. Add **!** at critical time and respect reduced motion. Use four labelled scores for four teams and personal score versus leader/challenger with ties for FFA. Keep the top-right kill feed clear of scores. Reserve centre for countdown, goal, AFK or respawn cause and seconds, suppressing competing messages during VS and results.
- **Return loop.** Preserve the level, XP and coins badge above the rail, small in-match reward pops and Round Stats before payout. Place coin breakdown, XP fill and first-win or level-up feedback below the next vote. Check that the vote stays tappable with rewards or the Locker open.
- **Materials.** Follow [art direction](../art-direction.md) and `Config.Palette`. WarmWhite on Gunmetal, Orange and Blue for teams, Green and Violet for additional sides, CoreGold for the core and scoring, DangerRed only for danger. Pair colour with words or symbols. Use licensed Roblox fonts only. Build original shapes and icons with Frames, UIGradient and UIStroke. No copied artwork, invented asset IDs or uploads.

## Two directions

### A · Circuit Broadcast

Extend Rowan’s chosen HUD into a televised dusk match. Use a continuous Orange/Blue ribbon, parallel diagonal cuts and thin racing stripes, with heavy italic Gotham scores, level GothamBold labels and FredokaOne goal calls. Keep the clock in the middle, a compact possession line below, and a gold segmented fuse ring above three dark slanted ability tiles. The vote is a single wide **Ready · 3v3** ticket with the countdown at its end. With more modes, split it into adjacent tickets with count tabs and a white underline for your pick. Repeat the cuts on the menu tabs, VS bars and awards.

### B · Core Workshop

Treat the UI as chunky equipment from the arena. Use separate square Gunmetal plates, inset edges, small bolt dots and short neon trims. Set large upright FredokaOne numbers over GothamBlack labels. Two score plates flank a freestanding clock. A low horizontal bank of gold cells drains beside large fuse digits, with three compact square ability keys to its left on desktop. The vote is a raised **Ready** switch beneath a 2 Teams nameplate. Additional modes become stacked full-width rows with a geometric team diagram, recessed count and a labelled selection lamp. Reuse the rows for Locker items and the payout breakdown.

**Compare the same moments.** Circuit Broadcast keeps the familiar ribbon and ring. Core Workshop trades width for taller voting rows and frees the sightline above the fuse. On a phone with chat open, check whether a player can ready up, identify their pick after a tally change and read a stolen 0.6 s fuse without losing sight of the goal.
