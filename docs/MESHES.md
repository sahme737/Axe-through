# 3D models (milestone 3)

The trailer's look comes from faceted low-poly models. They are generated in code by `tools/meshgen/`, so they can be tuned and regenerated at any time:

```
pip install numpy scipy
python tools/meshgen/gen.py
```

This writes:
- one OBJ per piece in `assets/meshes/`, plus the combined `assets/meshes/AxeThroughMeshes.obj` (58 pieces, about 14,600 triangles in total)
- `src/shared/MeshData.luau` (each piece's size and centre), which the game uses to place pieces

`python tools/meshgen/check.py` then checks every OBJ: each part closed and outward-facing, no zero-area faces, and prints triangle counts per model.

Each model is split into single-colour pieces, for example AxeBlade, AxeEdge, AxeHandle and AxeMetal. The game colours each piece, so every axe tier and zone theme reuses the same meshes.

Until the meshes are uploaded, every `Config.Meshes` id is empty and the game uses the old part-built models. Nothing breaks.

## One-time upload (Syed, in Studio)

1. Open AxeThrough.rbxl. Go to **Home → Import 3D** and pick `assets/meshes/AxeThroughMeshes.obj`.
2. Keep the default import settings (scale 1, up axis Y), but untick anything that merges meshes. Then click **Import**. This uploads the meshes to your account and puts a model named `AxeThroughMeshes` in Workspace.
3. Open **View → Command Bar**, paste the script below and press Enter. It prints a ready-made `Config.Meshes` block in Output.
4. Send that Output text to Claude, or paste it over the `Config.Meshes` block in `src/shared/Config.luau`. Then delete the imported model from Workspace.

```lua
local model = workspace:FindFirstChild("AxeThroughMeshes") or game.Selection:Get()[1]
local lines = { "Config.Meshes = {" }
local found = {}
for _, d in model:GetDescendants() do
	if d:IsA("MeshPart") then
		found[d.Name] = d.MeshId
	end
end
local names = {}
for name in found do table.insert(names, name) end
table.sort(names)
for _, name in names do
	table.insert(lines, string.format('\t%s = "%s",', name, found[name]))
end
table.insert(lines, "} :: { [string]: string }")
print(table.concat(lines, "\n"))
print(#names, "meshes")
```

If the count isn't 58, the importer merged or renamed some pieces. Re-import with merging off.

## How the game uses them

- **Loading.** At startup the server creates one template MeshPart per id with `AssetService:CreateMeshPartAsync` and puts them in `ReplicatedStorage.MeshTemplates`. Clients clone from that folder.
- **Building.** `Models.luau` builds axes, plants, trees, flowers and grass tufts from these pieces. Each builder falls back to the old part version if any of its pieces is missing.
- **Collisions.** Plants keep their invisible `Body` collider, so meshes never change collisions. Plant meshes don't collide, and only tree trunks do.
- **Sizes.** Overall scales are in `Config.MeshScale` (Axe, Plant, Tree).

## Plant monsters (separate set)

The monsters have their own generator, so they never clash with the main set:

```
python tools/meshgen/gen_monsters.py
```

This writes `assets/meshes/monsters/*.obj`, the combined `assets/meshes/AxeThroughMonsters.obj` (69 pieces, about 48,600 triangles: 10 sculpted, smooth-shaded monsters of about 4,300 to 5,200 triangles each with Body / Accent / Eyes / Pupils / Mouth / Brows, most with Teeth, plus MonsterCrown, SapBlob and Pea), and `src/shared/MonsterMeshData.luau`. It also runs its own mesh check. Unlike the faceted main set, the monster OBJs carry smooth vertex normals (`vn`), so `check.py` doesn't apply to them; keep Roblox's imported normals. Regenerating needs `pip install numpy scipy scikit-image trimesh fast-simplification` (pymeshlab is used if installed). `--only Wheatling,Chilly` rebuilds just some monsters.

Upload them the same way as above, using `AxeThroughMonsters.obj`. In the Command Bar script, change the first line of the output to `Config.MonsterMeshes = {` and paste the result over `Config.MonsterMeshes` in `Config.luau`. The script expects 69 pieces. Until then, the monsters use a part-built stand-in, so nothing breaks.
