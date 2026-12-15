# Bomb Rush sound queue

## Audit at 8849ea8

Checked all 21 definitions in `src/shared/Config.luau:890-912` against `src/client/Fx.luau` and `ProgressUi.luau`. All have a consumer. No listening test. “Silent” below means no dedicated playback at the transition, even when another layer or default character audio can be heard.

- Fx 174–260 selects flat or positional playback. **playMine** filters by participant, even when the server broadcasts. Other characters' default body sounds are muted (263 onward). Own swing and guard are predicted (376–398). Fx 820–1276 handles Combat, Practice and Match events via Fx_Cue and droppable Fx_Play. Check `Combat.luau:25,478-512` before treating a cue as guaranteed.
- Keep the existing anchors. CountdownClick counts down, MatchStart whistles on Countdown → Live, MatchEnd buzzes at Results (Fx 1478–1506). Goal is shared with Practice and gated by distance when a root exists (1215–1222). Explosion covers the blast including explosion deaths. FuseTick is carrier-only at 1/2/4 Hz with transitions below 4 and 2 seconds (1323–1373). Pickup plays for the picker. Streak covers the streak announcement.
- SwingWindup covers local normal and slam starts. BashWhoosh covers own bash. ParryRaise covers own guard. Parry plays for both parties on a block, Bash for attacker and target on contact. SlamImpact is the slammer's landing. HammerHit + KOImpact are layered for the hitter and victim on non-explosion eliminate, including slam kills. No independent ordinary hammer contact event. Dash is the owner's burst. WallKick is the owner's boot plus Dash air. SkidLoop is the local sustained scrape and SkidChain the rising link sound (624–648, 985–1058, 1141–1198, 1424–1454).
- UIClick hooks GuiButton.Activated across PlayerGui (1510 onward). Keyboard shortcuts and state updates do not inherently activate a button. ProgressUi 189/298/310/338 reuses UIClick twice, Streak and MatchStart. No separate victory, quest or purchase sound bank.

## Proposed recording list

P0 protects decisions, P1 separates confusing actions, P2 adds polish, P3 is optional or deliberately muted. Times are proposed maximum seconds including tail. Each prompt uses this common prefix **Original arcade arena one-shot, dry mono, clear on phone speakers, no speech, music, clipping or leading silence.** Append the row prompt and length. Replace borrowed layers where listed. Keep the main cue on its original action.

### Possession and combat

| Priority | Event and current coverage | s | Purpose | Generation prompt |
|---|---|---:|---|---|
| P0 | drop, silent (1199) | .32 | Loose bomb nearby | Heavy hollow ball clunks twice on steel, falling electric chirp |
| P0 | respawn, silent (1274) | .42 | Bomb available again, not player spawn | Magnetic coil rises into one centred glass ping |
| P0 | Other player's pickup, picker alone hears Pickup | .20 | Nearby possession change | Distant magnetic socket snaps shut, short warm hum |
| P0 | shockwaveStart borrows ParryRaise (1128) | .23 | Read the ring before release | Rubber membrane tightens rapidly under a rising low buzz |
| P0 | shockwave borrows SlamImpact (1135) | .38 | Push without hammer hit | Wide compressed air pop spreading to a soft low puff, no clang |
| P0 | blinkStart borrows Dash (1065) | .14 | Shimmer tell | Tiny reverse crystalline inhale, cut clean before peak |
| P1 | blink borrows Dash at endpoint (1085) | .21 | Relocation | Pinched glass snap opening into two fading sparkles |
| P1 | grapple borrows WallKick (1100) | .16 | Anchor caught | Small spring latch bites metal with a taut wire twang |
| P2 | Reel travel, latch only | .45 | Pull duration, stop early | Fine cable sliding through a pulley, smooth short ratchet |
| P1 | grappleMiss borrows Dash (1120) | .18 | Retry soon | Loose cord retracts into a dry plastic zip |
| P1 | parryMiss silent (1040) | .23 | Guard spent | Thin shield fizz collapses downward, no success chime |
| P2 | parryCancel silent (1034) | .09 | Quiet voluntary release | Soft cloth fold with a faint electric tail |
| P2 | swingCancel stops tell, no accent (832) | .10 | Cut interrupted charge | Air suction pinches shut abruptly |
| P1 | Hammer whiff borrows Dash (987) | .24 | Recovery | Heavy paddle cuts empty air, falling hollow flutter |
| P2 | Bash whiff same whiff | .19 | Failed charge | Padded shoulder rush slows with a shoe scuff |
| P2 | Slam whiff same whiff plus landing when resolved | .16 | Tail only if needed | Dry dust settling in two tiny grains |
| P1 | Own slam start shares SwingWindup | .28 | Separate overhead attack | Rising weighty metal sweep above a short air intake |
| P1 | Incoming swing, visual only for defender | .24 | Directional warning | Short narrow blade of air with wooden handle creak |
| P1 | Incoming slam, visual only before landing | .28 | Overhead warning | Low descending wind funnel with a taut metallic overtone |
| P1 | Incoming bash, BashWhoosh owner only | .18 | Charge warning | Close rushing padded cloth with a low electric rasp |
| P2 | Other guard start, local ParryRaise only | .13 | Nearby guard | Muted glass plate slides up into place |
| P2 | Parry stun shares Parry | .17 | Attacker feedback | Brief rubber wobble dropping in pitch |
| P2 | Bash stun shares Bash | .15 | Target feedback | Low padded resonance dipping away |
| P2 | Slam landing for nearby non-caster, no SlamImpact | .25 | Floor contact | Distant floor plate flexes once with a gravel tail |
| P2 | Victim K.O. shares hit pair or blast | .32 | Personal down state | Soft descending filtered synth sigh, no alarm |
| P2 | Player returns, silent | .30 | Regain control | Gentle ascending air bloom ending in a clear soft tick |
| P3 | Spawn protection ends, silent | .12 | Optional local cue | Bubble film dissolves in a tiny soft hiss |
| P1 | Dash-slot K.O. reset, silent under kill | .15 | Ability ready early | Tight spring returns with one bright upward pluck |
| P3 | Normal cooldown or recovery ready, silent | .08 | Optional local accessibility cue | Very quiet rounded wood tap with no ring |

The whiff payload currently lacks attack kind. Keep one replacement until the server supplies it. For incoming tells, consider only threats already indicated to that listener. Never add hidden position information. Keep other players' routine movement, friendly attacks and remote Dash muted. Preserve the common Parry and hit layers across attack variants. Goal resets already have a horn.

### Movement, match and Practice

| Priority | Event and current coverage | s | Purpose | Generation prompt |
|---|---|---:|---|---|
| P2 | Skid start, loop only | .12 | Weight transfer | Sneaker grips then slides on a grooved plate |
| P1 | Skid jump borrows Dash (1428) | .19 | Lift | Light sole release and quick airy upward flick |
| P2 | Skid land, loop and chain where eligible | .13 | Ground contact | Cushioned double sole slap with tiny grit |
| P3 | Skid end or refusal, loop stops | .09 | Optional stop | Rubber sole settles with one muted rub |
| P2 | Wall kick air borrows Dash (648) | .18 | Preserve boot thunk | Tight sideways gust with fast tapered tail |
| P2 | photoFinish silent over Goal (1251) | .36 | Close finish | Camera iris snaps then a glass streak rises |
| P3 | Practice score shares Goal | .48 | Quieter local reward | Two playful short brass notes with a small hall tail |
| P2 | sparring on, silent (1263) | .17 | Dummy active | Tiny mechanical switch clicks up with bright spring |
| P2 | sparring off, silent | .17 | Dummy safe | Switch clicks down with a damped return |
| P3 | Dummy returns, silent | .24 | Target ready | Toy mechanism unfolds with a soft pop |
| P3 | Practice entry or exit, no portal sound | .30 | Venue transition | Soft tunnel swish with rounded edges, reversible |
| P2 | Vote opens, silent | .25 | Lobby choice | Two spaced mellow wooden notes rising |
| P2 | Vote cast or change, button click at most | .12 | Accepted choice | Small tile fits into a slot with a clean snap |
| P2 | Vote locked or winner shown, silent | .30 | Choice final | Two muted drum taps and a warm pluck |
| P2 | AFK warning, silent | .31 | One gentle notice | Two soft rounded knocks at equal pitch |
| P3 | AFK toggle or lobby return, click or text only | .18 | Status changed | Short fabric shuffle into a subdued click |
| P3 | Win, shared MatchEnd | .55 | Optional result accent | Warm three-note upward brass answer to buzzer |
| P3 | Loss or draw, shared MatchEnd | .36 | Neutral ending | Two soft even mallet notes settling together |

### Interface and progression

| Priority | Event and current coverage | s | Purpose | Generation prompt |
|---|---|---:|---|---|
| P1 | First win borrows MatchStart | .52 | Avoid false kickoff | Warm bell arpeggio in three steps, no whistle |
| P1 | Level up borrows Streak | .62 | Distinct progress | Four bright marimba steps with a soft glass crown |
| P2 | Action pop borrows UIClick | .10 | Small earned amount | One small token lands on felt |
| P2 | Steal shares pop and pickup | .18 | Possession credit | Two quick opposing plucks ending high |
| P2 | Relay shares pop | .20 | Assist credit | Matched soft notes passing low to high |
| P2 | Payout rows including quest completion share UIClick | .10 | Count-up pulse | Single short porcelain bead tick, pitchable |
| P2 | Quest complete, row only | .30 | Milestone | Paper stamp then a rounded rising bell |
| P3 | XP fill, no independent cue | .33 | Progress | Smooth quiet rising synth bead, no endpoint |
| P3 | Unlock or free pick, level or button only | .28 | Item available | Small case latch opens with a satin shimmer |
| P2 | Calendar, playtime or code success, no result sound | .29 | Confirm saved gift | Soft packet opens with two light token taps |
| P2 | Shop buy, click only | .24 | Confirm server purchase | Felt pouch closes over a single metal disc |
| P3 | Equip or trial change, click at most | .14 | Selection fitted | Compact buckle seats with a low snap |
| P3 | Reroll, click only | .18 | New option | Quick paper card turn, dry ending |
| P2 | Denied action, invalid claim, save error or Notify | .21 | Gentle feedback | Two low muted wooden taps, no harsh buzz |
| P3 | Menu open, close, navigation, settings or rebind share click where activated | .08 | Keep shared unless focus needs feedback | Soft fingertip tap on a rounded key |
| P3 | Reward skip or close, proposed | .10 | Stop count cleanly | Tiny page tuck with soft felt stop |

## Future cues and acceptance

These are conditional on parallel proposals and absent from the audited build. Keep Classic's base mix. Use identical warning timing and volume for all skins.

| Priority | Event | s | Purpose | Generation prompt |
|---|---|---:|---|---|
| P0 | Carrier shield breaks | .30 | Confirm absorbed hit without K.O. | Laminated crystal cracks into a short hollow pulse, no body thud |
| P3 | Ember confirmed hit | .16 | Cosmetic tail | Tiny coal crackle and warm hiss |
| P3 | Frost confirmed hit | .16 | Cosmetic tail | Two fine ice crystals tinkling apart |
| P2 | Thunderclap confirmed K.O. | .25 | Cosmetic tail | Compact electric snap with distant soft thunder |

Start with drop, return and the two ability tells. Add keys to Config.Sounds and route through Fx with existing settings and variation. Keep important transitions reliable or deduplicate authoritative state changes against FX. Never infer a score or K.O. from animation. Suppress duplicate owner echoes, cap simultaneous tails and stop payout ticks on skip. Keep vote counts, countdown updates between ticks, HUD refreshes, other footsteps and repeated warnings silent. Test muted play, phone speaker and headphones in crowded 4v4. Check that the fuse stays audible, no Practice horn leaks, no false kickoff follows rewards and no borrowed cue plays underneath its replacement.
