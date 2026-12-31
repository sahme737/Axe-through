## Upload order: what is still to do

The jets, workshop, posters and icons are up already. First run `python3 tools/studio/check_upload.py`: it must end with `OK`. Then one row after the other, from `ToyDogfight/upload`:

| # | Folder | .glb | Meshes in them | Pictures | What to look at before going on |
|---|---|---|---|---|---|
| 1 | `soft_test` | 1 | 4 | - | Four white shapes appear under their names (`soft_box_MMM` ...), 4 studs big, standing upright. The wedge rises to the same side as a Wedge part. Then delete them from the place |
| 2 | `soft` | 2 | 98 | - | 98 MeshParts, names kept (`soft.glb` 37, `round.glb` the rest). In the game: edges in every map are round |
| 3 | `furniture` | 32 | 230 | 43 | The sofa and the shelf goods wear the right part of their pictures |
| 4 | `smooth` | 21 | 210 | 81 | One plane and General Rook: nothing back to front, joints in place |
| 5 | `pictures_v3` | - | - | 3 | The new posters and portrait in the menu |
| 6 | `jets_small` | - | - | 12 | A Talon in the hangar looks as before |
| 7 | `fixes_1` | 23 | 193 | 19 | The second batch, everything of rows 2 and 3 that changed. Museum pyramid without dark holes, round lampshades in the toy store, bath rim without joints |
| 7 | `logo` | - | - | 2 | The name on the loading page (`logo`) and in the menu (`logo_letters`); plain letters stand there until then |
| 8 | `fixes_2` | 3 | 25 | 5 | Third batch, rooms: swim ring, basin and laundry basket as one surface each, smooth shop letters, warmer stair posts. The metal pictures in the same folder are the next row |
| 8 | `fixes_2`, the metal | - | - | 28 | Third batch, planes, workshop and bosses with darker metal: at graphics level 1 a Talon's intakes and the tools on the bench look like metal, not white; at level 21 nothing looks dull |
| 9 | `fixes_3` | - | - | 1 | Shafts of light in the museum and bathroom, and the glow of the street lamps outside the toy store: no edge from anywhere |

Rows 1 to 6 are up since 30 December, except `soft/round.glb`; row 7 holds it too and is up as well. Row 8 is still to do. Which id each of its files replaces: `LIST.md`. Upload all of row 8 before building the game again. Rows 1 to 6 together 56 .glb files (542 meshes) and 141 pictures. `.glb`: Import 3D, one file at a time (`smooth/models/*.glb`). Pictures: as **Images**, names unchanged (`smooth/textures/*.png`). After each row: read the ids, `paste_ids.py --from ids.txt`, build, look. How each step goes is below. Rows 5 and 6 replace ids that are in the game now; which ones is in `LIST.md`. They stay until the new ones are pasted.

Stop after row 1 if a shape lies on its side, is mirrored or has lost its name: then every later file would be wrong too.

## The work on the PC, step by step

How the first block (jets, workshop, posters: done) went, and how every other block goes. The code is ready: only ids are missing. Without ids the game looks as before. Menu names may differ a little.

**Before:** Studio signed in as `Robloxiany4r3c6y6x`. Open an **empty new place** for the imports, never the game. Upload only, publish nothing. Everything stays private (no "Distribute on Creator Store").

1. **Pictures.** create.roblox.com > Creations > Development Items > Images (or Decals): upload `pictures/*.png` (without `icon_star`, `icon_coin`: the menu draws those) and `textures/*.png`. Keep the file names as asset names: they say where a picture belongs. Note the ids; the order does not matter.
2. **Meshes.** In the empty place: Home (or Avatar) > Import 3D, one file after the other (the first block: from `meshes/`: `talon`, `talonMenu`, `manta`, `mantaMenu`, `workshop`, `stand`, `arrow`, `arrowMenu`, `grizzly`, `grizzlyMenu`). Settings:
   - Upload to Roblox **on**, Insert into Workspace **on**, Creator: me
   - Merge meshes **off** (one MeshPart per object; the names must stay `talon_wingL_Team` and so on)
   - File units **Studs**, scale 1; World forward **Front**, world up **Top** (the defaults: our nose looks to -Z, up is +Y)
   - No materials, no rig, collisions do not matter. The game sets size and place itself.
3. **Read the ids.** View > Command Bar. Paste `tools/studio/print_ids.luau`, put the picture ids between its brackets, Enter. Save the `name = number` lines from the Output window as `ids.txt`.
4. **Into the game.** In `toy-dogfight`: `python3 tools/paste_ids.py --from ids.txt`. It fills `assets/ids.json` (the only place for ids; you can also edit it by hand and run the script without `--from`), then writes `Config/Models`, `Config/Theme` and the SurfaceAppearances in `src/shared/Skins`. It also says what is missing and refuses the same id twice.
5. **Build:** `rojo build default.project.json -o ToyDogfight-jets.rbxl`, open it, press Play. With half of a jet uploaded the version from parts stays, whole; the bench switches piece by piece.

**Look at this first in Studio:**
- Output: no `[MeshKit] ... failed to load`. "Not authorized" means the place does not belong to the account that owns the files.
- One Talon in the menu: nose to the right, no parts poking out of the hull, team colour on the wing tips, number 07 not mirrored.
- Turn Quality to Low: jets still have their pictures.
- Shop and prize windows are small 3D views (ViewportFrame): check that the pictures show there too.
- Take one id out of `assets/ids.json`, run the script, build: everything goes back to parts.

**Good to know:** a bought paint is the colour of the baked hull; scratches, panel lines and numbers stay on top, its pattern does not show. Stickers, hats, fans, fires, bomb doors and lamps are still parts. The Manta shows neither fans nor its pilot. New files from the art tools: `python3 tools/paste_ids.py --slots <upload>/MODELS.txt` adds their names.

## Rounded kit and furniture (docs/SMOOTH.md)

Same way as above (steps 2 to 5), from `<upload>/soft` and `<upload>/furniture`. Nobody has tried these in Studio yet. Each block works alone; a map waits a few seconds for its meshes and keeps its parts when they are late.

1. **`soft/soft.glb`**: 37 small meshes without pictures (`soft_box_...`, `soft_drum_...`, `soft_wedge_...`, `soft_ball_...`). They replace the sharp Roblox shapes in every map, so this one file changes the most. Merge meshes off, keep the names.
2. **`furniture/<set>.glb`** and the pictures beside them. Several sets share one picture, so the picture names differ from the mesh names; `assets/skins.json` is the list. Upload every picture that is in the folder; a map that is missing there (often `_Normal.png`) is missing on purpose. Best order, meshes and their pictures:
   - House: `table` (`table_`), `seats library` (`sofabooks_`), `living kitchen` (`livingkitchen_`), `garden` (`garden_`), `cloth` (none), `hallway tracks rooms` (`housethings_`), the team forts `fort` (`fort_`); for the films `keepsake` (`keepsake_`)
   - Toy store: `store` (`store_`), `shelfA shelfB shelfC storeplaza` (`goods_`), `storeedge storeback` (`storeends_`)
   - Museum: `halls` (`halls_`), `planets bones egyptthings halls2` (`museumthings_`), `egyptwall museumshell` (`museumwalls_`)
   - Bathroom: `halls`, `tubs harbour dressing northwall` (`bathing_`), `bathwalls airing` (`bathrooms_`)

   The groups of small things save the most frame rate. A map uses them only when all of its furniture sets are there, so finish a map before judging it. **Meshes and pictures must come from the same day's folder**: an older mesh with a shared picture shows the wrong part of it.
3. Pictures upload as images under their own file names; ids go through `print_ids.luau` and `python3 tools/paste_ids.py --from ids.txt` like the others.

**Look at first:** the sofa in the living room stands on the floor, its cushions on the same side as in the version from parts (axes right); books have pages towards the front; no part shows through a mesh; the cup still breaks and the jar still shuts; a plane still bumps into the same places as before.
Back to parts: empty the ids of one set in `assets/ids.json`, run the script, build.
