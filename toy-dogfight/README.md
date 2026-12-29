# Toy dogfight (working title)

A Roblox game: planes at war inside a giant house. The main game is **missions for up to 3 people** against the cold General Rook, who shot down your team in an ambush: OPERATION MIDNIGHT (destroy his fortress, The Keep, in a toy store at night), OPERATION DEEP WATER (free your team and sink his warship, The Black Tide, in a flooded bathroom) and OPERATION BONEYARD (take back the Golden Egg and face the T-Rex in the museum). Short films tell the story like an action movie, with the players' own avatars; every word is in `docs/SCRIPT.md`. Missions pay coins and stars for whole planes (Talon-7, Night Manta, Grizzly, Dark Arrow, the Saucer), missiles, hats and paints. Beside it stays **Battle**: 6v6, smash their base before they smash yours. Bots fill empty seats.

## Open it
`rojo build default.project.json -o build/ToyDogfight.rbxl`, open the file in Roblox Studio, press Play. CI also attaches the built place to every run.
In Studio without a published place, saving works in memory only.

## Before publishing
Full list in `docs/STORE.md`. The essentials: two places, missions with Max Players **3** (the start place) and Battle with **12**, their ids in `src/shared/Config/Places.luau` (0 = one server does both, as in Studio), Studio access to API services on, passes created and their ids pasted in `src/shared/Config/Shop.luau` (0 keeps them hidden), sounds in `src/shared/Config/Sounds.luau` (a first set is in, Syed still has to approve it by ear).

## How it works
- **`docs/OPS.md` missions, menu, shop, story: the newest document, it wins over all others.** Numbers: `src/shared/Config/Ops.luau`, `Story.luau`, `Kits.luau`
- `docs/MISSIONS.md` the Battle mode. Numbers: `src/shared/Config/Missions.luau`
- `docs/FIGHT.md` how fighting, escaping and warnings work
- `docs/LOOK.md` the look: light, colours, materials (never Roblox's Fabric), budget
- `docs/CONCEPT.md` what and why · `docs/DESIGN.md` rules and numbers · `docs/POLISH.md` the polish pass, which wins over DESIGN
- `docs/TECH.md` modules, remotes, attributes · `docs/SOUNDS.md` every sound slot · `docs/PLAN.md` acceptance and Syed's playtest list
- Uploaded models and pictures: ids live in `assets/ids.json`, written into the code by `tools/paste_ids.py`; empty ids fall back to models made of parts
- Every number to tune is in `src/shared/Config/`.

## Checks
`bash tools/check.sh` compiles, lints, type-checks, builds and runs `tests/` in a headless stand-in for Roblox. It has no physics joints, rendering or sound: feel and looks need Studio.
