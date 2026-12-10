# Plan: expert-review fixes and level-up (Dec 10)

Source: the 10-expert review (doc "Quack League: full expert review"; copy at /mnt/project-files/DuckDuckGoal/review/QUACK_LEAGUE_EXPERT_REVIEW.md).
Syed's picks (Dec 10, 8:09 AM CT): fix everything broken (section 1); rename the Bread currency (he does badges + max players at the end); build wins 1-8 and 11-12 (9 friends bonus and 10 private servers/party modes are phase 2); #7 uses CAMERA FLASHES during the replay instead of stadium colour flashes; all of section 4 (feel); all of section 5 (graphics/perf); section 6 (money/store) later; section 7's "Add" items yes.
Branch: claude/project-thread-bm9k3u off the combined head (jeyhpb 8746d12). Base is newer than the review (ball tuning, dribble carry, forward leaps, strips into the pool), so every line number in the review must be re-checked.

## Roll call
| Role | Task |
|---|---|
| PM | This plan, acceptance criteria, BACKLOG, sign-off |
| Game designer | Wave 2 spec: first session, awards, XP/levels/quests/streak, Bonk, buzzer-beater, comic words, Golden Ball, crown/weekly board, duck collection, ranked, bot rebalance numbers, arena moods, kid-wellbeing rules |
| Senior developer | Wave 1 server flow + anti-cheat + saving; wave 2 server systems (analytics, progression, ranked, hit validation) |
| Builder | Arena perf (fewer texture instances, shadows), arena moods lighting |
| UI and VFX | Wave 1 phone pass; wave 2 results screen, comic words, duck expressions, replay camera flashes, ball heat trail, quality tiers for effects |
| Audio | New EMPTY sound slots only (squeak, dive in/out, strip whoosh, suction hum, last-10 tick, buzzer, bonk, camera flash); Syed picks ids |
| Growth | Review analytics events, starter reward, Kids/Select-safe content; rename currency |
| Tester | After every wave: runtime, exploits, leaks, phone UI; fix loop to PASS |

## Wave 1: fix what's broken
A. Server flow and anti-cheat (senior dev): bots match waits for a human duck; first human on an Online server gets a fresh kickoff; release save lock before teleport + fast retry; goal credit survives bot replacement; sentBoost reset; server-enforced boost meter, tighter speed/spike limits, victim clamp; VIP re-check; AFK reward guard; keep unknown owned ids; block buying on temp profiles; invite spam cap; neutral decline toast; Badges/Ball stale keys; boost attribute quantized.
B. Phone UI (UI): 44 pt tap targets on touch; DIVE button + ball-cam toggle; text floors on scoreboard/results; REPLAY badge not hidden (hide shop counter + MENU in Replay/Goal); tap anywhere to skip replay; mode chip instead of LOCAL MATCH; goal banner sub-line min size; left-thumb zone clear; one shared touch check; scoreboard updates in place; tutorial dive hint for touch; Replay dead-track pruning.
C. Graphics and perf (builder + VFX): Quality module (Low/Med/High); far fewer Texture instances; goal emitters gated (on-screen, not in menu, tiered); duck water fx tiered; shadows off on stands/scenery; fireworks/crowd cheer tiered; Highlight outlines on ball (white) and ducks (team); lighter foam; dim rib strips 30%; softer goal reflection; Juice/Celebrations hidden when not InMatch; Effects per-duck cleanup check; MenuStage DoF tiered; loops idle in menu.
D. Currency rename (after Syed picks): display name + icon from Config; saved field stays.
Acceptance: all review section-1/5 items addressed or explicitly deferred with reason; CI-equivalent checks pass (luau-compile every file, selene 0 errors, rojo/JSON sanity); tester PASS.

## Wave 2: level-up features (designer spec first)
First session fast path (tutorial in place -> Easy bots match; done at first goal), starter hat + guaranteed first chest item, first 3 matches Easy, Easy pays 0.7; AnalyticsService funnels and economy events; real results screen (3D podium, MVP, per-player awards, personal highlight, PLAY AGAIN / HOME with countdown); Play of the Game + Save clip (CaptureService); Quack Bonk; buzzer-beater; comic words; duck expressions; replay camera flashes + ball heat comet trail; XP/levels on nameplate, 3 daily quests, forgiving 7-day streak; sunset/night moods; Golden Ball timed event; server crown + weekly board; earned duck collection; ranked (bots labelled); head-dribble trick credit; feel: client-detected hits validated by server, air-boost aim assist, wall riding, suction grace after clears, bot rebalance (Easy 0.85, Medium dash 0.5 + reaction delay, Hard dives/strips/air); kid adds: ease bots when 3+ ahead, auto-skip replays for a team conceding repeatedly, free earnable name-tag style.
Acceptance per feature in the designer spec; tester PASS; README/BACKLOG updated.
