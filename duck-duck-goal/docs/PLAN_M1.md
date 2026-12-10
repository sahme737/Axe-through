# Milestone 1 plan: a full 3v3 match against bots

Owner: project manager. Source of truth for the look and feel: `docs/VIDEO_BREAKDOWN.md` and `docs/reference/`.

## Decisions from Syed (2026-12-09)
- The original models are lost, so everything is rebuilt from the video.
- The code lives in `duck-duck-goal/` inside the `sahme737/Axe-through` repo, as its own Rojo project.
- Matches are 3v3, and bots fill the empty spots.
- Build for PC and tablet first (keyboard, gamepad and touch), then tune for phones.
- Boost refills on its own.
- Monetization (duck cosmetics, ultra boosts and more) comes after M1, once we've brainstormed it.
- No original sounds. I pick candidates close to the video, and Syed previews and approves each one before it goes live.

## Scope
In: one stadium pool arena with ramps, two funnel goals, stands, crowd and desert scenery. Swim, boost, jump, air dodge, dive and resurface. A beach ball with buoyancy and punchy hits. Kickoff countdown, a 3:00 clock, golden-goal overtime and a results screen. Bots with attacker, support and keeper roles. Scoring: goals, assists, shots, saves and points. HUD: score pill, clock, boost dial, shot feed, DUNCK banner, scoreboard and touch buttons. Ball cam. Effects: team rings, name tags, ball landing marker, splashes, boost spray and an underwater look.

Out (later milestones): goal replays, cosmetics and shop, saving, matchmaking or lobby, generated mesh models (duck, beach-ball gores, funnel, stadium pieces), phone tuning, live sound ids (waiting on Syed's picks).

## Roll call
| Role | Task in M1 |
|---|---|
| Project manager | This plan, acceptance criteria, `BACKLOG.md`, sign-off |
| Game designer | All tuning in `Config.luau`: arena size, physics, boost, match rules, scoring, bot skill |
| Senior developer | Server: arena collision, ducks and network ownership, ball, goals, match state, bots, remotes with validation |
| Builder | Arena look: tiled pool, sand ramps, chevron banners, dome ribs, stands, floodlights, jumbotron, desert mesas, lighting |
| UI and VFX | HUD, DUNCK banner, results, scoreboard, touch controls, camera, rings, tags, splashes, underwater |
| Audio | List of sounds the video needs, candidate ids for Syed to preview. Nothing goes live unheard |
| Growth | Not needed for M1: nothing is sold and nothing is published. The store page and monetization come in M2 |
| Tester | Code review for runtime errors, exploits and leaks, plus the manual playtest list |

## Acceptance criteria
1. A solo player who presses Play gets a 3v3 match against 5 bots within a few seconds.
2. The duck floats, swims relative to the camera, boosts (and the meter drains and refills), jumps, air-dodges, dives and pops back out.
3. The ball floats, bounces off the walls and flies when hit. A hit at speed sends it far.
4. A ball that enters a funnel scores for the other team: DUNCK banner, score update, then kickoff.
5. The clock runs from 3:00. A tie goes to golden-goal overtime. The results screen shows the winner and the stats, then a new match starts.
6. Bots chase, shoot, defend and score on their own.
7. Every file compiles, selene passes and `rojo build` works (CI).
8. The tester's review passes with no runtime-error or exploit findings left open.
