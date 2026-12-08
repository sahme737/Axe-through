# Matching Axe Through's graphics in Roblox

The rebuild already applies everything in sections 1 to 4 from code (`default.project.json`, `src/shared/Config.luau`, `src/shared/Models.luau`). Sections 5 to 8 are the steps that need art work in Studio or Blender to close the remaining gap. Section 9 lists what Roblox can't match exactly.

Reference frames from the trailer are in [`reference/`](reference/). Put one next to a Studio screenshot from the same angle when you tune.

---

## 1. Lighting (Lighting service)

Set in `default.project.json`, so Rojo applies it on sync.

| Property | Value | Why |
|---|---|---|
| Technology | **Future** | Soft sun shadows and proper point lights for aura glow. Falls back to Voxel on weak phones. |
| ClockTime | 14.5 | High sun, short shadows slightly to one side, as in the trailer |
| GeographicLatitude | 35 | Tilts the sun so shadows fall toward the camera's lower-right |
| Brightness | 2.6 | Soft warm daylight (milestone 3: toned down from 3) |
| Ambient | (140, 140, 153) | Lifts shadow sides so nothing goes black |
| OutdoorAmbient | (158, 158, 168) | Slightly cool fill, matching the lilac haze |
| ColorShift_Top | (255, 240, 214) | Warm sunlit faces |
| EnvironmentDiffuseScale | 0.6 | Some sky bounce without washing out colours |
| EnvironmentSpecularScale | 0 | No reflections: the trailer is matte and painted-looking |
| GlobalShadows | true | |
| ShadowSoftness | 0.45 | The trailer's shadows are soft but defined |
| ExposureCompensation | 0.1 | A touch brighter, as in the footage |

## 2. Post-processing (children of Lighting)

| Effect | Settings | Notes |
|---|---|---|
| **Atmosphere** | Density 0.36, Offset 0.3, Color (209, 219, 235), Decay (191, 199, 224), Glare 0, Haze 2.2 | Gives the pale lilac-blue fade on distant trees and fields |
| **ColorCorrectionEffect** | Saturation 0, Contrast 0.05, Brightness 0.02, TintColor (255, 250, 242) | Milestone 3: the boost made everything look neon and cheap; the trailer is colourful but natural |
| **BloomEffect** | Intensity 0.3, Size 24, Threshold 1.6 | Only neon parts, sparkles and trails bloom; grass and paths should not |
| **SunRaysEffect** | Intensity 0.04, Spread 0.6 | Very faint; turn it off if it looks hazy on your monitor |
| **DepthOfFieldEffect** | FarIntensity 0.22, FocusDistance 30, InFocusRadius 45, NearIntensity 0 | Softens the far horizon a little. Optional |
| **Sky** | SunAngularSize 14, StarCount 0 | For the sky itself, upload a pale blue gradient skybox with soft white clouds (6 faces). The default sky is close but too saturated at the horizon |

Tuning order: Atmosphere first (it changes everything far away), then ColorCorrection Saturation, then Bloom Threshold.

## 3. Materials

- Use **SmoothPlastic** for everything: plants, ground, walls, pedestals. Roblox's textured materials (Grass, Cobblestone, Brick) add photo-like noise the original doesn't have.
- **Neon** only on the glowing things: crystal tips, the equipped pad, Frost/Royal/Ruby/Void/Celestial axe blades.
- If you want a slightly softer look than SmoothPlastic, make a **MaterialVariant** in MaterialService based on Plastic, with a flat mid-grey ColorMap, a flat normal map and Roughness 0.85, then set it as the override for Plastic.

## 4. Colour palette (sampled from the trailer)

| Use | Hex | RGB |
|---|---|---|
| Hub grass | `#96CD62` (shadowed `#76B24C`) | 150, 205, 98 |
| Cobble path | `#E5D6B6`, grout `#BEAC8C` | 229, 214, 182 |
| Stone brick | `#76726A` to `#928C82` | 118, 114, 106 |
| Hedge | `#60AA46` | 96, 170, 70 |
| Tree leaves | `#5CAC48` / `#488C3C`; purple trees `#AD7BD3` | |
| Tree trunk | `#8C562E` | 140, 86, 46 |
| Pad owned / equipped / locked | `#F99525` / `#63F08C` / `#E13B36` | |
| Blaze axe orange | `#FC6C19` | 252, 108, 25 |
| Thorn bush / spikes | `#56B25C` / `#F0C87A` | |
| Wheat | `#E8B048` on soil `#603E28` | |
| Cactus / flower / sand | `#58A391` / `#D65B6C` / `#E4CD97` | |
| Red mushroom | `#D63830` with cream `#FAF0E1` | |
| UI yellow | `#FFDD33` | |
| UI outline | `#140E1E` | |
| Level bar | fill `#82F55A` to `#3CBE28`, back `#1E461A` | |
| Panel purple | `#5C2C96` to `#381A60` | |

The full set, including every zone theme, is in `Config.ZoneThemes` and `Config.Palette`.

## 5. Meshes to model and import (biggest visual upgrade)

Right now every model is built from Roblox primitives (balls, blocks, cylinders, wedges). That gets the colours and proportions right, but the original has **faceted low-poly meshes**: canopies made of flat triangles, spiky thorn bushes, angular bricks. To match it:

**How to model**
- Blender, low poly (bushes and trees 150 to 600 triangles; axes 300 to 1,000).
- **Flat shading**: in Blender use Shade Flat (or Auto Smooth at 0°) before export so each face shows as a flat facet.
- Colour with a **palette texture**: one 256x256 PNG of colour swatches, and UV each face onto its swatch. Every mesh shares the same texture, so it uploads once and recolours easily. (Vertex colours can also import into MeshParts, but SurfaceAppearance ignores them, so the palette texture is the safer route.)
- Export **FBX** (or OBJ), import with **Studio's 3D Importer** (File > Import 3D). Set `CollisionFidelity = Box` on plants and props, and `RenderFidelity = Automatic`.

**If you find the original project**, export its meshes as FBX and import them directly. That is the fastest way to an exact match.

**Mesh list**

| Mesh | Replaces | Notes |
|---|---|---|
| Double-bit axe | `Models.buildAxe` | One mesh; tier colours via palette swaps or `MeshPart.Color` on separate blade/handle meshes |
| Thorn bush | `bush` style | Lumpy icosphere with 8 to 12 cone spikes |
| Puffball tree | `tree` style | Short trunk with a faceted sphere canopy |
| Wheat clump, reed clump | `grass`, `reed` | Flat blade fans |
| Cactus with flowers | `cactus` | |
| Onion bulb | `bulb` | |
| Crystal cluster | `crystal` | Use a Neon MeshPart for the glowing tips |
| Spike pod | `pod` | |
| Spiked mushroom | `shroom` | |
| Coral | `coral` | |
| Hub tree (large) | `Models.buildTree` | 3 to 4 faceted blobs on a trunk |
| Stone wall module (8 studs) + hedge top | `brickWall` | Tile it along walls |
| Cobble tile set (3 to 4 variants) | `tilePath` | Slightly bevelled, irregular |
| Pedestal | shop pedestals | |
| Flower, grass tuft | hub decor | |

**Swapping them in**: put the imported models in `ReplicatedStorage/Assets` and change the builder for each style in `src/shared/Models.luau` to clone the asset instead of building parts. Keep a part named `Body` as the `PrimaryPart` (the chop code relies on it).

**Performance bonus**: one MeshPart per plant instead of 6 to 11 parts cuts the part count roughly 8x (about 15K parts down to about 2K), which matters on phones.

## 6. Particles and trails

Built-in sparkle texture is used for now. For a closer match, upload these 3 textures (white on transparent PNG, 128x128) and set them on the emitters:

1. **Soft 4-point star** for hit sparkles and the aura
2. **Rounded square** for flying chunks (then chunks could become a ParticleEmitter instead of pooled parts)
3. **Soft ring** for the level-up shockwave

Current settings (in `src/client/Controllers/Effects.luau` and `src/server/Services/Cosmetics.luau`):

| Effect | Key settings |
|---|---|
| Hit sparkle | Emit 4 per plant, Lifetime 0.25 to 0.5, Speed 8 to 18, Size 1.6 → 0, LightEmission 1, Brightness 3, Drag 6, tinted to the axe edge colour |
| Chunks | 5 cubes per plant in the zone's main/accent colours, launched 14 to 28 studs/s upward, gravity 70, life 0.55 to 0.9 s, shrink in the last 40% |
| Aura | Rate 34, Lifetime 0.6 to 1.1, Speed 1.5 to 4, Size 0.4 → 1.3 → 0, LightEmission 1, Brightness 2, Cylinder shape outward, upward drift 4; plus a PointLight (Range 10, Brightness 1.5) |
| Trail | Two attachments at the feet 2.2 studs apart (a flat ground ribbon), Lifetime 0.7, LightEmission 0.7, transparency 0.15 → 1, width 1 → 0.3 |
| Level-up | Neon ring expanding 2 → 34 studs in 0.6 s, plus 45 golden sparkles |

For the light rays seen at level-up, add a ParticleEmitter with a thin vertical streak texture, `Orientation = VelocityParallel`, Speed 20, Lifetime 0.3, emitting 12 at once.

## 7. UI

- **Font**: the trailer uses a heavy rounded display face. The closest built-in Roblox fonts are **Fredoka One** (used now) and **Luckiest Guy**. Try both: set `Config.Ui.Font` to `Enum.Font.LuckiestGuy` for the headline captions.
- **Outlines**: UIStroke 3 to 4 px, colour `#140E1E`, LineJoinMode Round.
- **Icons**: the HUD uses emoji as placeholders (🏆 🔄 💨 ✨ 🪓). Draw proper icons (trophy, the round Rebirth badge, the blue Trails swirl, the gold Aura sparkle, the small axe for numbers), upload them as Images and swap the TextLabels for ImageLabels.
- **Buttons**: square, 10 px corners, a top-to-bottom gradient, a 3 px dark border, and a red "!" badge.
- **Scale**: the layout is built at 1280x720 and scaled with UIScale, so it matches the trailer's proportions on any screen.

## 8. Camera

`src/client/Controllers/CameraRig.luau`: pitch 32°, distance 24 (zoom 14 to 60), FOV 70, light smoothing. For the top-down "endless zones" shot, set the pitch to 60°.

## 9. What Roblox can't match exactly

- **No custom shaders.** No toon or cel shading, no custom outline shader, no colour-grading LUTs. You get ColorCorrection, Bloom, Atmosphere, SunRays and DepthOfField only.
- **Outlines**: if the original had outlines, the only built-in option is the `Highlight` instance. It looks fine on the player or a selected axe, but the number active at once is capped, so it can't outline every plant.
- **No motion blur.** The fast moments in the trailer blur; Roblox doesn't.
- **Fonts**: you can only pick from Roblox's font library. Custom fonts can't be uploaded, so a perfect match depends on whether Roblox has the original font.
- **Shadows and lighting vary by device**: Future lighting drops to Voxel or Compatibility on low-end phones, and very small parts may not cast shadows.
- **Particles are always camera-facing sprites** (or Trails/Beams). Flying 3D chunks need real parts (as done here) or mesh assets.
- **Video compression**: the trailer is heavily compressed, so fine detail (exact gradients, texture noise, small icons) can't be read precisely. Colours above are averaged samples and may be off by a few percent.
- **Part budget**: thousands of animated or colliding parts cost more on Roblox than in a custom engine. That's why the plant fields use static parts and a server-side grid instead of physics.
