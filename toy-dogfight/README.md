# Toy dogfight (working title)

A Roblox game: 6v6 toy plane dogfights inside a giant house. Each team has a silly toy fort in its own room: **smash theirs before they smash yours**. On the way you pop wind-up tanks and cork guns, wreck the breakfast and collect batteries that make your plane stronger for that match. Every minute there is a team job (guard the bomber, steal the plan, save the pilot from the jam jar, pop the boats, stop the toaster, catch the train). Earn parts, build new planes from kits. Bots fill empty seats.

## Open it
`rojo build default.project.json -o build/ToyDogfight.rbxl`, open the file in Roblox Studio, press Play. CI also attaches the built place to every run.
In Studio without a published place, saving works in memory only.

## Before publishing
Full list in `docs/STORE.md`. The essentials: Max Players **12** (not in the project file), Studio access to API services on, passes created and their ids pasted in `src/shared/Config/Shop.luau` (0 keeps them hidden), sounds in `src/shared/Config/Sounds.luau` (a first set is in, Syed still has to approve it by ear).

## How it works
- **`docs/MISSIONS.md` the game as it is now; it wins over the older documents.** Numbers: `src/shared/Config/Missions.luau`
- `docs/FIGHT.md` how fighting, escaping and warnings work
- `docs/LOOK.md` the look: light, colours, materials (never Roblox's Fabric), budget
- `docs/CONCEPT.md` what and why · `docs/DESIGN.md` rules and numbers · `docs/POLISH.md` the polish pass, which wins over DESIGN
- `docs/TECH.md` modules, remotes, attributes · `docs/SOUNDS.md` every sound slot · `docs/PLAN.md` acceptance and Syed's playtest list
- Every number to tune is in `src/shared/Config/`.

## Checks
`bash tools/check.sh` compiles, lints, type-checks, builds and runs `tests/` in a headless stand-in for Roblox. It has no physics joints, rendering or sound: feel and looks need Studio.
