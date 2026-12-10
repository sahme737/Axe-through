# Backlog

## Milestone 1: a 3v3 match against bots (in review)
See `docs/PLAN_M1.md`. Code done. Waiting on CI and Syed's Studio playtest for the physics feel.

## Shop: first monetization set (in review)
See `docs/PLAN_SHOP.md`. Bread currency and saving, shop with 6 hats, 6 colours, 3 boost trails, 3 dunk explosions, VIP pass, Bread bundles, free earned chest after each match. Waiting on: Syed creating the pass and products (ids into `Config.Shop`), sound picks for the new slots, and a Studio playtest.

## Tutorial and home screen (in review)
See `docs/TUTORIAL_HOME_PLAN.md`. First-join welcome card and guided tutorial (swim, boost, dive, jump, bump the ball, score a real goal with its replay), home screen with Play vs bots and Co-op (Easy / Medium / Hard), Play online, How to play and Invite friends, co-op squads, in-match Menu, loading card through teleports. Waiting on: Syed's Studio playtest (hoop positions, tutorial goal help, bot difficulty feel), sound picks for the new slots, then a live test of teleports and invites (they only work in the published game). Set the place's max players to about 8 in Creator Hub so people on the home screen don't block a 3v3. Round 2 (Dec 10): the home menu was rebuilt as a 3D showroom with a PLAY -> mode -> difficulty/squad flow after Syed called it lackluster; needs his look in Studio (camera shots, podium sizes, text over the bright stage).

## Goal celebrations (in review)
See `docs/PLAN_CELEBRATIONS.md`. After a goal: short banner, then the scorer's celebration cutscene for everyone (Quackuuu!, Quack Attack, Geyser Launch), then the replay. Skipping either is a majority vote with more than one person. Picked in the shop's CELEBRATE tab (free, TRY IT preview); bots pick at random. Waiting on: Syed's Studio look (poses, camera shots, timing), sound picks for `CelebShout`, `CelebQuack`, `CelebGeyser`, `CelebWhoosh`. Ideas next: premium celebrations in the shop (looks only), per-celebration crowd reactions.

## Next
- **Feel pass after the first playtest**: swim speed, boost strength, ball weight and bounce, jump height, camera distance (all in `Config.luau`).
- **Sounds**: candidates for every slot in `docs/SOUNDS.md`, which Syed previews and approves.
- **Meshes**: duck, hats, ball gores and funnel goals are generated (`tools/meshgen`, `assets/meshes`) and wired through `MeshKit` with part fallbacks. Waiting on the one Studio import on Syed's account (ask first), then paste ids into `Config.Meshes.Ids`. Still to wire: chevron panels, floodlight heads, crowd ducks (meshes exist). Still to model: desert mesas, net.
- **Water look**: waves, splashes, wakes and spray done (Water.luau). Still to do: caustics on the pool floor, a better underwater view.
- **Goal replays**: record ball and duck positions, then play them back from cinematic cameras with "Skip replay".
- **Goal explosion** and a kickoff camera sweep.

- **Feel update (in review)**: shot juice, tricks and combos, near misses, quack/emotes/quick-chat, badges. Needs: badge ids from Creator Hub (icons in `assets/badges/`), sound picks for `CrowdGasp`, `Trick`, `Bonk`, `Emote`, `Quack`, and a Studio playtest of how strong the shake and callouts feel.
- **Retention ideas not built yet** (pitched 2026-12-10): XP levels, match awards for every player, daily quests and a streak calendar, Golden Ball kickoffs, server board with a crown, fun mode rotation, earned duck collection, play-with-friends bonus.

## Later
- Shop wave 2: season pass ("Pond Pass"), celebrations and quack sounds, more hats, colours, trails and dunks, rewarded ads, a subscription once retention is proven (see the monetization plan doc).
- XP and levels (saving is done: `PlayerData`).
- Cross-server matchmaking (a queue that fills a reserved server with real people), private matches; 1v1 and 2v2 modes.
- Phone tuning (button layout, UI scale, performance on low-end devices).
- Store page, icon and thumbnails.
