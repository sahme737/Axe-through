# Backlog

## Milestone 1: a 3v3 match against bots (in review)
See `docs/PLAN_M1.md`. Code done. Waiting on CI and Syed's Studio playtest for the physics feel.

## Shop: first monetization set (in review)
See `docs/PLAN_SHOP.md`. Bread currency and saving, shop with 6 hats, 6 colours, 3 boost trails, 3 dunk explosions, VIP pass, Bread bundles, free earned chest after each match. Waiting on: Syed creating the pass and products (ids into `Config.Shop`), sound picks for the new slots, and a Studio playtest.

## Tutorial and home screen (in review)
See `docs/TUTORIAL_HOME_PLAN.md`. First-join welcome card and guided tutorial (swim, boost, dive, jump, bump the ball, score a real goal with its replay), home screen with Play vs bots and Co-op (Easy / Medium / Hard), Play online, How to play and Invite friends, co-op squads, in-match Menu, loading card through teleports. Waiting on: Syed's Studio playtest (hoop positions, tutorial goal help, bot difficulty feel), sound picks for the new slots, then a live test of teleports and invites (they only work in the published game). Set the place's max players to about 8 in Creator Hub so people on the home screen don't block a 3v3. Round 2 (Dec 10): the home menu was rebuilt as a 3D showroom with a PLAY -> mode -> difficulty/squad flow after Syed called it lackluster; needs his look in Studio (camera shots, podium sizes, text over the bright stage).

## Goal celebrations (in review)
See `docs/PLAN_CELEBRATIONS.md`. After a goal: short banner, then the scorer's celebration cutscene for everyone (Quackuuu!, Quack Attack, Geyser Launch), then the replay. Skipping either is a majority vote with more than one person. Picked in the shop's CELEBRATE tab (free, TRY IT preview); bots pick at random. Waiting on: Syed's Studio look (poses, camera shots, timing), sound picks for `CelebShout`, `CelebQuack`, `CelebGeyser`, `CelebWhoosh`. Ideas next: premium celebrations in the shop (looks only), per-celebration crowd reactions.

## Expert review fixes (in review, Dec 10)
See `docs/PLAN_REVIEW_FIXES.md` and `docs/SPEC_WAVE2.md`. Wave 1 fixed what the 10-expert review found broken (match waits for a human, teleport save lock, anti-cheat, VIP re-check, AFK guard, tap targets, DIVE button, scoreboard, graphics quality tiers). Wave 2 added XP levels, match awards and the results podium, daily quests and streak, duck collection, ranked tiers vs labelled bots, server leaderboard, events, Play of the Game with camera flashes and SAVE CLIP, faces and comic words, better ball touch and aim assist, wall riding, Bonk, and a 4-step first session. Currency renamed to Splash Coins (save field stays `Bread`). Tester PASS; growth review fixes done. Waiting on: Syed's Studio playtest, sound picks for 23 new slots, and at the end creating badges and setting max players. Before publishing, re-submit the maturity questionnaire (Bonk is cartoon contact; clips save to the player's own gallery only).

## Review 2: pacing, feel and flow (in review, Dec 10)
Review doc: "Duckball full review: fun, retention and revenue". Batches A (faster, livelier matches) and B (flow fixes) are built on `claude/project-thread-8c9dio`; numbers are in README "Pacing and feel pass". Waiting on: Syed's Studio playtest of the ball, boost and goal downtime. Still open from B (need a Studio look): results text size on phones, NEW HAT on the tutorial finish card, a HOME / TRY AGAIN panel when a player on a reserved server has no duck. Also built (README "Review 2, second pass"): D touch controls, F anti-cheat hardening, E live prices, slower chest and the Starter Pack (hidden until Syed creates the 99 R$ product and its id goes in `Config.Shop.StarterPack`), C adaptive quality and outlines by tier. Still open: C whirlpool goal budget and a lighter duck for Low (graphics thread), crowd rebuild deferred to a kickoff on a tier change; E premium celebrations, dunks and trails (need art), coin pack repricing and VIP extras (Syed's call on Roblox), tap a dunk pill to preview; F ready check before a squad goes into Ranked.

## Smooth ball and jump timing (in review, Dec 10)
Syed played a similar game whose ball pushes and jump timing felt far smoother. Built on `claude/project-thread-8c9dio` (README "Smooth ball and jump timing"): the ball is simulated on the nearest player's client, own hits and pushes are instant, jump presses are buffered with coyote time. Needs a real-network playtest (Studio has no lag, so it can't show the difference): solo vs bots first, then two players fighting for the ball (watch for the ball popping when ownership changes hands). Open: which game Syed played, to match its numbers (ball weight, hit strength, jump arc).

## 1v1, 2v2 and 3v3 with online matchmaking (in review, Dec 11)
Syed asked for 1v1, 2v2 and 3v3 choices, Play Online against live players, and bots after 5 seconds when nobody is on. He picked layout A (Online screen with size rows). Built on `claude/project-thread-thgvja` (README "Match sizes and online matchmaking"). Needs the published game to test the cross-server part (MemoryStore + reserved servers): two people pressing 1 VS 1 within a few seconds should meet; one alone should get a bot after 5 s. Studio test on Syed's PC (Dec 10, 11 PM CT) passed: Online 1v1 search then bots, Vs bots 2v2, no script errors; its four display findings are fixed (loading card text, stale clock while searching, panel vs 3-2-1, pill contrast). Open: a "players searching now" count on the rows; party (squad) search for Online. Designer call: Online pays full rewards, and a solo search now often ends 1v1 against one Medium bot, which may farm easier than Vs bots Hard (scale Online rewards by people in the match?).

## Phase 2 (Syed, Dec 10)
- Friends bonus and invite rewards (review items 9 and 10).
- Private servers and party modes.
- The money and store page section of the review (section 6).

## Next
- **Feel pass after the first playtest**: swim speed, boost strength, ball weight and bounce, jump height, camera distance (all in `Config.luau`).
- **Sounds**: candidates for every slot in `docs/SOUNDS.md`, which Syed previews and approves.
- **Meshes**: duck, hats, ball gores and funnel goals are generated (`tools/meshgen`, `assets/meshes`) and wired through `MeshKit` with part fallbacks. Waiting on the one Studio import on Syed's account (ask first), then paste ids into `Config.Meshes.Ids`. Still to wire: chevron panels, floodlight heads, crowd ducks (meshes exist). Still to model: desert mesas, net.
- **Water look**: waves, splashes, wakes and spray done (Water.luau). Still to do: caustics on the pool floor, a better underwater view.
- **Goal replays**: record ball and duck positions, then play them back from cinematic cameras with "Skip replay".
- **Goal explosion** and a kickoff camera sweep.

- **Feel update (in review)**: shot juice, tricks and combos, near misses, quack/emotes/quick-chat, badges. Needs: badge ids from Creator Hub (icons in `assets/badges/`), sound picks for `CrowdGasp`, `Trick`, `Bonk`, `Emote`, `Quack`, and a Studio playtest of how strong the shake and callouts feel.
- **Retention ideas**: XP levels, awards, quests, streak, Golden Ball, server board and duck collection are built (review fixes above); play-with-friends bonus moved to phase 2.

## Later
- Shop wave 2: season pass ("Pond Pass"), celebrations and quack sounds, more hats, colours, trails and dunks, rewarded ads, a subscription once retention is proven (see the monetization plan doc).
- Cross-server matchmaking (a queue that fills a reserved server with real people), private matches; 1v1 and 2v2 modes.
- Phone tuning (button layout, UI scale, performance on low-end devices).
- Store page, icon and thumbnails.
