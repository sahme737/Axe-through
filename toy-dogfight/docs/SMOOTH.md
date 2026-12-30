# Smooth: no more blocks (Syed, 2026-12-29 5:32 PM CT)

"why is everything so blocky with hard edges? i love the animation and idea and everything but its just too blocky. makes me feel like im in minecraft ... there has to be some way to make it smoother and well rounded. i love the villain... just everything overall needs to be less blocky."

Keep: the script, the shots, the animation, Rook's design, the night light. Change: the shapes. Goal: a collector's figure or an animated film, not a building set. Nothing on screen may read as a plain box with sharp edges.

## Two layers
**1. The soft kit, for everything.** A small set of uploaded meshes that replace Roblox's Block, Cylinder and Wedge everywhere: rounded boxes, drums with rounded rims, rounded wedges, tubes. Stretching a rounded box distorts its corners, so there is one per class of proportions (corner radius against each side); code picks the class from the size of the part. About 30 to 40 small meshes (60 to 200 triangles, smooth normals) shared by thousands of parts, so they cost little. One helper decides (`Shared/Soft.luau`); every builder goes through it (MeshKit, map builders, film pens, props). Without ids, or while the meshes have not arrived, the plain part stays. Collisions and all game rules stay on the same boxes as before.

**2. Sculpted models, for what you look at.** One continuous, rounded surface with modelled detail, painted textures (colour, normal, roughness, metalness) like the jets. The names of parts, joints, poses, sizes and hit boxes stay, so code and animation do not change. In order:
1. General Rook; Hatch and Maddox (all pilots of the squad)
2. The propeller planes and Rook's warplanes; pickups, missiles
3. Film stars: teacup, radio, jar, deck chair, music box, cage, the Golden Egg, T-Rex, Mother Duck, the shark fin
4. Mission targets: The Keep (guns, gate, core), The Black Tide, gunboats, searchlights, tanks, crane, alarm boxes
5. Big furniture and room pieces that fill the screen: sofa, lamps, taps, pillars, shelves' fronts

## Limits
Phones first: a figure 3,000 to 6,000 triangles, a plane 4,000 to 8,000, a prop 300 to 2,500, textures 1024 for heroes and 512 for props, shared where possible. Fewer draw calls than now: many parts become one mesh. Hidden faces are cut away. Total uploads at most about 150 new meshes and 60 pictures.

Uploads need Studio on Syed's PC, so ask him first. Everything up to that point happens without it.
