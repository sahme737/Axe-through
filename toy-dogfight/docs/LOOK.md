# The look: plan for a higher quality house
Syed: "make the game graphics and environment higher quality. non ai slop. need it to be very cool looking and fun."
Slop is: repeated props, even spacing, single flat colours, generic shapes, wrong materials, everything equally bright, nothing with a story.

Based on: the notes from the Studio pictures (High, build ae9c800; the pictures themselves had not arrived), reading every `src/server/House` file, and 18 Blender renders of the real part lists: all rooms, both forts, six views from the real chase camera. Blender is good for layout and colour, not for Roblox glare. Lines marked (Studio) must be looked at in Studio before anyone builds on them.
Not looked at: the workbench, menus, train and pickups. No uploads: only parts, Terrain, lights, beams, particles, SurfaceGui and Roblox's own materials and textures.

## 1. The look in five sentences
1. **Light:** late afternoon just after rain; low gold sun falls through the window bars in long stripes, the shade is cool, and each room has two or three warm lamp pools with real darkness between them.
2. **Rooms:** the kitchen is grey-green and copper over a sunlit chequered floor, the hall is honey and dark plum with coloured glass light, the living room is deep bottle green lit by the fire and the television.
3. **What glows:** the fire, lamp bulbs, the television, the stained glass, the forts' fairy lights, muzzle flashes and hits. Nothing else is Neon.
4. **What stays quiet:** walls, cabinets, carpets and ceilings are mid to dark and greyish, so strong red, strong blue and gold belong only to planes, forts, toys and pickups.
5. **Story:** every room looks as if a family ran out ten minutes ago and the toys took over; every shelf has one thing out of place and no prop appears twice in one view.

Colour rules for everyone: large surfaces at most 35% saturation and 55% brightness (HSV), ceilings at most 80%. No white over 226 except team badges. A row of similar things has uneven gaps, one odd size and one odd one out.

## 2. The changes, by how much a player notices
"Now" counts are from the headless build. Solid parts (`q = true`), `Layout` positions, names and attributes (`Smash`, `RoomLight`, `KettleSpout`...) stay as they are unless a line says so.

**1. Light with contrast.** builder: `default.project.json`, `HouseBuilder.aimSun`; vfx: `Config/Effects.Quality`, `Quality.luau`, `Effects.stepMood`
- Cause of the flat, washed look: `Ambient` 0.8 lights every corner before a lamp does anything, then sky 1.0 and exposure +0.45 push white over the top.
- **Now in the game, chosen by eye in Studio (the first values below were far too dark: 40% of the kitchen nearly black):** Ambient (0.82, 0.78, 0.72), OutdoorAmbient (0.58, 0.58, 0.60), Brightness 8, ExposureCompensation 0.18, latitude 82, clock 10.63, grade 0.08/0.08, ambientMix 0.12. Depth comes from the strong sun, not from dark corners. Greens and dark cloth had to be lifted too. Blender previews cannot judge this.
- First try, too dark: Ambient (0.42, 0.41, 0.45), OutdoorAmbient (0.40, 0.42, 0.48), Brightness 3.2, ExposureCompensation 0.12, EnvironmentDiffuseScale 0.5, SpecularScale 0.6, ShadowSoftness 0.2. Bloom intensity 0.25, threshold 2, so only glowing things bloom. Grade contrast 0.12, saturation 0.05. Atmosphere density 0.2, haze 1.
- Sun direction about (0.35, 0.55, 0.76): the stripes then reach about 150 studs into the room. Check with `Lighting:GetSunDirection()` (Studio).
- **Low must keep what it has now** (ambient 0.8, exposure 0, brightness 1.8, sky 0.35), as it already looks right: retune its multipliers to the new base and add an `ambient` tier; `stepMood` starts from that tier instead of the value it reads at start.
- `SunRaysEffect` intensity 0.05, High only. Cost: 1 instance.

**2. Planes that read from behind.** graphics: `PlaneModel`, `Paints`; vfx: `RemotePlanes`, `Effects`
- Measured from the chase camera with empty paint: only 34 to 46% of a plane is team colour and 32 to 46% is cream. That is why it vanishes against tiles and crockery, and may be why red looks pink from the front.
- Upper wings, tailplane and fin become team colour; the paint you own stays on the body, cowling and underside. Two cream chevron bands (0.9 stud, slanted) on the outer third of each wing. Goal: 60% team, at most 20% cream, on all six planes and every paint. The bought paint must still be clear on the workbench: designer agrees before it is built.
- Red (214, 26, 38), blue (20, 88, 240), reflectance 0.04 instead of 0.1 (a reflected sky turns red pink).
- One soft PointLight above your own plane (range 12, brightness 0.6, no shadows, Medium and High).
- Nearest four enemies in sight: thin team-colour outline (Highlight, fill off, Occluded, High and Medium).
- Try camera distance 21 instead of 24 on phones: 14% bigger. vfx tests it after FIGHT.md is in. Cost: 0 parts, 5 instances.

**3. A real garden.** graphics: `House/Garden.luau`, rewritten
- Now 506 parts, 891 instances of balls. Replace ground, hedge, hills and tree crowns with **Roblox Terrain**, which is lumpy, lit, textured and costs no instances. `FillBlock` lawn (Grass), a Mud path, hedge from overlapping `FillBall` of 14 to 22 studs (LeafyGrass), hills from 90 to 160 stud balls sunk two thirds. Terrain colours: LeafyGrass (74, 98, 52), Grass (112, 134, 66). (Studio: size of the leaf texture, phone frame rate.) The headless test has no Terrain: guard it.
- Three depths. **Near glass:** a window box with nine geraniums and one apple branch with about 25 separate leaves crossing one kitchen bay. **Middle:** three apple trees, not eight: trunks from 5 bent rods with roots, crowns from 6 to 9 terrain balls of different size with sky gaps. A tree house with a lit window and a rope ladder; a washing line with giant socks and dungarees; the shed, door ajar, a kite stuck on its roof. **Far:** hazy hills, one church spire, a row of roofs.
- Sun after rain: no falling rain (keep the part `RainOutside`, rate 0), two puddles (Glass, reflectance 0.3), drops running down the panes stay, a pale rainbow of 6 curved Beams over the hills, Clouds at 0.5 cover.
- Fallback if Terrain disappoints: crowns from tilted LeafyGrass blocks, no balls. Budget 170 parts.

**4. A plane going down is an event.** vfx: `Effects.burst`, `Config/Effects.Burst`
- Now: a white ball of radius 6 for 0.14 s, 9 puffs, no light and no ring. Too small and too short to see.
- 0 s: flash ball radius 9 for 0.12 s, plus the pooled light (range 40, warm). 0 to 0.35 s: a cream ring growing from 4 to 26 studs, 1.2 thick, facing the camera. 0.05 s: 14 fat cotton puffs, cream with a team-colour core, growing 3 to 9 and gone in 0.9 s. Then the kit pieces, each on a thin puff trail for 0.6 s, one wing spinning like a sycamore seed, and the pilot's parachute.
- Your own kill: the ring is gold and there is a second one 0.1 s later. "Less flash" keeps ring and puffs, drops flash and light. Never fire or black smoke. Pool of 6 rings; Low uses 6 puffs and no trails.

**5. The living room rug becomes a play town.** builder: `Living.rug`
- Now one red plane, on which red toys vanish. New: the road-map carpet every child had. 176 x 124, base sage carpet (112, 124, 98); roads of warm grey (128, 122, 116) with cream dashes, one roundabout, a pond, a car park, six house blocks in muted brick and ochre, and a **runway** pointing at the sofa fort with "12" and threshold bars. One corner is folded over, one biscuit is on the roundabout. All Carpet, flat, no shadows. 95 parts (now 107).
- Hall runner and stair carpet: burgundy to dark plum-brown (70, 48, 56), pattern in wool and ochre only.

**6. Paint that is not one colour.** builder: `Kit.L`, `Props.panel`, `Shell`, `Kitchen`
- Quieter base colours: sage (92, 116, 110), sageDark (62, 80, 75), forest (60, 80, 68), ochre (198, 164, 112), ceiling (206, 198, 182), white (224, 219, 206), marble (212, 208, 200), tile (220, 216, 204), china (226, 222, 212).
- Kitchen in two tones: base units bottle green (48, 68, 62), wall units sage. Every door varies in shade by 4 to 7%, never two equal neighbours. One in eight tiles is slightly off colour, one is cracked, one has a painted hen.
- Wear where hands go: a pale rubbed strip under the most used pulls, scuffs on the hall panels at child height, a pencil height chart on the kitchen door frame. 40 parts.

**7. Materials that match the thing.** builder: `Hall.coats`, `Mess`, `Kitchen`; graphics: `Config/Models.Fur`
- Likely cause of "wooden" coats and teddy: Fabric stretched over a sphere mesh (`Kit.egg`, MeshKit `ball`). Test one coat first (Studio). If so, the rule is: textured materials only on boxes, cylinders and wedges; every egg is SmoothPlastic.
- Coats become four different garments: yellow raincoat (SmoothPlastic, reflectance 0.12), duffel with toggles, quilted child's coat with mittens on a string, long tweed one with a newspaper in its pocket. Folds from 3 thin tilted boxes each. Teddy: SmoothPlastic fur, stitched seams, one patched ear. +30 parts.

**8. Television that is on.** builder: `Living.television`; vfx: picture in `Ambience`
- A SurfaceGui on `Screen` (LightInfluence 0): a cartoon in flat shapes, a cat in a bathtub chasing a paper plane over scrolling hills, from about 25 Frames with UICorner and UIGradient. 12 frames a second; Low shows a still. Colours muted, so a plane crossing it is a clear dark shape. When a fort loses a stage the cat hides under the tub for 3 s.
- Rounded wooden 1970s casing, two knobs, bent aerial with foil on it, a drawing taped to the side. +12 parts, 30 GUI instances.

**9. No picture twice.** builder: `Props.picture`
- Now 24 pictures from 3 designs, 314 parts. New: 14 pictures, 14 designs, 180 parts: the cat as an admiral; family portrait with one googly-eyed potato; blueprint of the red fort; jigsaw with a missing piece (it lies on the games table); a plane kit poster with sunburst and diagonal banner (our own planes, no brand); moon map; pressed leaf; a fish labelled "bird"; child's plane drawing; best-in-show carrot; empty frame with only a nail and a dusty outline; three small oval ones. Four hang crooked by 2 to 6 degrees. Real wall between them.

**10. Kitchen shelves with a life.** builder: `Kitchen.cabinets`, `counterThings`
- Now about 27 near-identical jars in rows, five equal pans on a rail. New per shelf: 3 groups with gaps. Bread bin with a loaf poking out, old scales with a toy soldier on one side and a grape on the other, cookbooks leaning, a radio, a cat-shaped jar, egg basket, teapot in a knitted cosy, one jar on its side with its beans run along the shelf. Pans: a sieve, a jelly mould, one big pan, one empty hook.
- The big plain wall unit (x -342 to -274) is the **pilots' wall**: four child's drawings of planes under magnets, a tally of wins in crayon, a sticky note. 45 parts, paid for by the jars.

**11. Under the stairs.** builder: `Hall.stairs`, `Shell`
- Close the saw-tooth underside of the second flight with one sloping plaster board, two stringers and a bead (6 parts), hugging the steps so no flying space is lost.
- Blank wall under the landing: a **den**. A blanket over two chairs, fairy lights (6 bulbs), a torch glowing through the cloth, a cardboard sign with a crossed-out sock, comics. 45 parts, no new light with shadows.

**12. Air you can see, speed you can feel.** vfx: `Ambience`, `Effects`, `Config/Effects`
- Six wide, faint Beams from window bays to the floor along the sun direction (transparency 0.93 to 1, warm). Dust only inside them, gold, `LightEmission` 0.6; it swirls when a plane passes within 12 studs. High and Medium.
- Speed: thin wing-tip lines above 70% speed; view widens in a dive by up to 4 degrees; cloth, papers and flames within 10 studs shiver as you pass; soft skid puff when you skim a table.

**13. Duct, hood and table legs.** builder: `Shell`, `Kitchen`
- Duct (plain brown box): seams every 12 studs with rivets, one dented patch plate, an oval inspection hatch, a green copper stain at the bends, a stencilled arrow, a sock caught in the grille. +25 parts.
- Hood: darker sage than the cupboards, copper band, smoke stain above the pans; hood lights 1.7 to 1.0. Table legs: square block, ball, long shaft in 3 close radii, ball foot; steps under 15% between neighbours. +16 parts.
- Thin white line left of the fireplace: probably the white frame round the log store (`Living.fireplace`, the loop over `holes`), which stands 1.4 proud of the chimney side. Paint it forest and sink it flush.

**14. Books and plants with less noise.** builder: `Living.bookcase`, `Props.books`, `Props.plant`
- Now 559 parts in two bookcases, all shelves equally full. Every third bay holds one big thing: ship in a bottle, a boot, a plaster foot, a stack of board games, a sleeping toy pilot. Upper shelves: runs of matching volumes as one block with 2 groove strips. 420 parts.
- 10 plants, not 14, each its own shape: one huge droopy one, one bald cactus in a party hat, one propped up with a pencil. 300 parts (now 426).

**15. Foreground heroes.** graphics: `ToyModel` or a new `HeroProps`, placed by the builder
- Three large, finely made things close to flying lines: the kettle (dent, soot at the base, rope handle), a half-built plane kit on the games table (box lid with our art, sprue, glue tube, instructions), a jam jar of paintbrushes by the living fort. At most 60 parts each, decoration only.

## 3. One moving moment per room
| Room | Moment | How | Owner |
|---|---|---|---|
| Kitchen | A giant cat sits outside on the window ledge. Its head and pupils follow the nearest plane; fly close and a paw bats the glass, leaving a print that fades | 45 parts, 3 moving groups, client only, no hits, at most once every 8 s | graphics model, vfx motion |
| Hallway | The long coat is hiding a toy bear: one boot taps, the hat lifts, two eyes look out, it shuts again when you look back | 12 extra parts; triggers within 30 studs, every 20 s at most | builder parts, vfx motion |
| Living room | The television cat reacts to the match (item 8); popcorn hops from the bowl when a fort is hit | GUI only, 6 loose popcorn | vfx |
| Garden | Socks flap on the line; a snail crosses the terrace once a match | 8 swaying parts | vfx |
They stop beyond the `Ambience.range` of the quality level. Low: cat and coat only, at 15 frames a second.

## 4. Budget
About 29,000 instances in play today; the house is 8,327 parts and 9,598 instances of that. Limits: +10% on High, nothing extra on Low.

| Pays | Parts | Costs | Parts |
|---|---|---|---|
| Garden balls to Terrain | -336 (-690 instances) | Wear, duct, legs, stairs, den | +132 |
| Pictures | -134 | Coats, bear, television | +54 |
| Books and plants | -265 | Cat, garden movers | +53 |
| Drops glued to the panes (particles do it) | -64 | Three heroes | +180 |
| Rug, jars and pans | -40 | Pilots' wall and shelf stories | +90 |
| **Together** | **-839** | **Together** | **+509** |

So the house ends about 330 parts lighter; `tests/house.luau` keeps its cap of 9,000, and the builder lowers it to 8,300 at the end.
- Shadows: 1,413 house parts cast one now. None for things above 100 studs, inside cupboards or under 10 studs long, unless they stand on the table or in a sun stripe. Goal 1,000. Lamps with shadows stay at 3: fire, hood, lantern.
- No new room lights: 25 today, move them to make pools. New: one light on your own plane.
- `Kit.fine()` tags pure dressing "Fine"; on Low the client takes those models out of the world (vfx, `Quality`).
- Any step that costs more than 3 frames a second on Syed's phone is cut back before the next one starts.

## 5. Order of work
1. After FIGHT.md is merged: items 1 and 6 together (light and colours), since everything else is judged in that light.
2. Items 2, 3 and 4 in parallel: planes, garden, burst. This is where the game changes most. Show Syed here.
3. Items 5, 8, 9 and 10, then 7, 11 and 13, then 12, 14 and 15 with the moving moments.
Each step: `bash tools/check.sh` (house, rooms, secrets, routes), pictures, then the tester.

## 6. Before and after
Same camera, 1280 x 720, HUD hidden, no players moving, once on High and once on Low; Studio pictures decide, Blender only previews. Names are in `tools/blender/house_views.json`, field of view as listed there.
- Rooms: `kitchen_door`, `kitchen_window`, `kitchen_range`, `hall_door`, `hall_stairs`, `hall_coats`, `living_arch`, `living_window`, `living_tv`, `living_fire`.
- From the chase camera (builder adds these; field of view 72, red plane 24 studs ahead, a blue one beyond it). from / at:
  - `chase_kitchen` (-87, 65, 45) / (-139, 59, 33); `chase_window` (-247, 67, -83) / (-231, 60, -31)
  - `chase_living` (76, 75, -24) / (129, 64, -15); `chase_books` (241, 69, 91) / (217, 62, 43)
  - `chase_hall` (0, 68, 114) / (0, 59, 60); `chase_stairs` (0, 65, -114) / (0, 58, -60)
- A plane going down at 0.1, 0.3 and 0.8 s, from 40 studs.

Pass when:
- Less than 1% of the picture is pure white on High, windows and lamps aside.
- Shrunk to 320 x 180 and in grey, both planes are found within a second in all six chase views, by someone who has not seen them.
- No prop or picture design appears twice in one view, except chairs, cupboards and tiles.
- Asked "what happened in this room?", a person can tell a story from one picture.
- Low looks no brighter and runs no slower than today.
