# Backlog

## Milestone 1: a 3v3 match against bots (in review)
See `docs/PLAN_M1.md`. Code done. Waiting on CI and Syed's Studio playtest for the physics feel.

## Shop: first monetization set (in review)
See `docs/PLAN_SHOP.md`. Bread currency and saving, shop with 6 hats, 6 colours, 3 boost trails, 3 dunk explosions, VIP pass, Bread bundles, free earned chest after each match. Waiting on: Syed creating the pass and products (ids into `Config.Shop`), sound picks for the new slots, and a Studio playtest.

## Next
- **Feel pass after the first playtest**: swim speed, boost strength, ball weight and bounce, jump height, camera distance (all in `Config.luau`).
- **Sounds**: candidates for every slot in `docs/SOUNDS.md`, which Syed previews and approves.
- **Meshes**: duck, hats, ball gores and funnel goals are generated (`tools/meshgen`, `assets/meshes`) and wired through `MeshKit` with part fallbacks. Waiting on the one Studio import on Syed's account (ask first), then paste ids into `Config.Meshes.Ids`. Still to wire: chevron panels, floodlight heads, crowd ducks (meshes exist). Still to model: desert mesas, net.
- **Water look**: waves, splashes, wakes and spray done (Water.luau). Still to do: caustics on the pool floor, a better underwater view.
- **Goal replays**: record ball and duck positions, then play them back from cinematic cameras with "Skip replay".
- **Goal explosion** and a kickoff camera sweep.

## Later
- Shop wave 2: season pass ("Pond Pass"), celebrations and quack sounds, more hats, colours, trails and dunks, rewarded ads, a subscription once retention is proven (see the monetization plan doc).
- XP and levels (saving is done: `PlayerData`).
- Lobby, matchmaking and private matches; 1v1 and 2v2 modes.
- Phone tuning (button layout, UI scale, performance on low-end devices).
- Store page, icon and thumbnails.
