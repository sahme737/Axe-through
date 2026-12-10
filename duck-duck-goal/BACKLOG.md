# Backlog

## Milestone 1: a 3v3 match against bots (in review)
See `docs/PLAN_M1.md`. Code done. Waiting on CI and Syed's Studio playtest for the physics feel.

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
- Cosmetics shop: duck colours, hats (mohawk, goggles, pirate hat and more), boost trails, goal explosions. Ultra boosts and other monetization ideas (brainstorm with Syed first; growth review).
- Saving (cosmetics, stats, XP and levels).
- Lobby, matchmaking and private matches; 1v1 and 2v2 modes.
- Phone tuning (button layout, UI scale, performance on low-end devices).
- Store page, icon and thumbnails.
