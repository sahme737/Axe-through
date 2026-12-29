## The work on the PC, step by step

The code is ready: only ids are missing. Without ids the game looks as before. Do one block, look at it, then the next. Nobody has tried these steps in Studio yet; menu names may differ a little.

**Before:** Studio signed in as `Robloxiany4r3c6y6x`. Open an **empty new place** for the imports, never the game. Upload only, publish nothing. Everything stays private (no "Distribute on Creator Store").

1. **Pictures.** create.roblox.com > Creations > Development Items > Images (or Decals): upload `pictures/*.png` (without `icon_star`, `icon_coin`: the menu draws those) and `textures/*.png`. Keep the file names as asset names: they say where a picture belongs. Note the ids; the order does not matter.
2. **Meshes.** In the empty place: Home (or Avatar) > Import 3D, one `.obj` after the other from `meshes/`: `talon`, `talonMenu`, `manta`, `mantaMenu`, `workshop`, `stand`, `arrow`, `arrowMenu`, `grizzly`, `grizzlyMenu`. Settings:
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
