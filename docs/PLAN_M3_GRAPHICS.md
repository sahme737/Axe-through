# Milestone 3: graphics overhaul (match the trailer)

Syed, 2026-12-08: "graphics are nothing like the video ... needs a major overhaul ... very sleek and high quality. even the trees look very bad and basic."

## What the trailer actually looks like (frame review)

- **Built from real 3D models.** Faceted low-poly shapes, bevelled edges, matte painted look. Nothing is a plain ball or block.
- **Axes are the hero.** Huge orange double-bit axes with curved, spiked blades, a white edge band, and dark handles with metal bands. They sit like wheel spokes around the player, nearly as long as the character is tall.
- **Plants:**
  - Thorns: chunky faceted green bushes with big gold cone spikes.
  - Lilac: slim pink-blossom trees on thin trunks, with dark purple soil showing between them.
  - Wheat: dense orange-gold leaf fans.
  - Later zones: spiky pods on stalks, and red mushrooms.
  - In general, taller and thinner than ours, with a clear silhouette and ground visible between plants.
- **Trees:** a tall brown trunk and one big faceted canopy (stacked dome layers) in deep natural green, with some soft purple ones. They cast soft shadows.
- **Hub:**
  - rounded irregular cobblestones with dark grout
  - bevelled grey stone-block walls under a thick, rounded, segmented hedge
  - stone gate pillars with caps and ball tops framing the lane
  - shop axes standing upright on posts along the wall, with coloured pads in front
  - 5-petal flowers on stems and grass tufts on the lawn
- **Light:** soft warm daylight in natural, slightly muted colours, with haze and distant hills and trees fading into the horizon. Shadows are visible and soft.
- **Camera:** about 30–35° down and close, so the character is large and plants fill the foreground.
- **Effects:** chunky glowing debris, a glow ring at the player's feet, and big bold "+359K" pop-ups with dark outlines.

## Where we are

Everything is Roblox Ball, Block and Cylinder parts in SmoothPlastic, with Saturation +0.28. Trees are stacked shiny balls, plants are blobs, the path is flat white tiles, and the camera sits high and far. Side-by-side comparisons are on Syed's PC in `playtest\compare-01..06.png`.

## Phases

1. **Phase 1, code only:**
   - matte look (no specular)
   - natural palette, saturation back to about 0
   - warmer, softer light with haze
   - distant hills and tree line
   - lower, closer camera
   - bigger chunk particles and bolder pop-ups
2. **Phase 2, models (about 25):**
   - axes for every tier, recoloured per tier
   - zone plants (10 styles)
   - 3 trees
   - hedge segment
   - cobblestone set
   - wall block
   - gate pillar
   - shop post and trophy
   - flower and grass tuft
   - Source: Syed's pick on the decision card. Recommended: generated here as flat-shaded low-poly meshes, imported once in Studio to his account, with ids in `Config.Meshes`. The code falls back to parts when an id is 0.
3. **Phase 3, rebuild with the models:**
   - hub layout: cobblestone paths, wall plus hedge, gate pillars at the lane, and upright shop displays along the wall with a "Win Shop" sign
   - plant spacing so soil shows between plants
   - side-by-side Studio check against the trailer

## Roll call

| Role | Task |
|---|---|
| PM | This plan, acceptance criteria, backlog, sign-off after each phase |
| Game designer | Art direction sheet per zone: silhouette, height, colours from the trailer; plant spacing that shows soil without opening gaps in the collider wall |
| Senior developer | Mesh loading with part fallback (`Models.luau`), keep colliders and chop logic unchanged; no gameplay changes |
| Builder | Phase 1 lighting, palette, distant scenery; Phase 3 hub/shop/gate rebuild |
| UI and VFX | Camera, chunk particles, foot glow, bold pop-ups; keep phone rules (jump button clear, readable at UIScale 0.5) |
| Audio | Not needed (no sound changes) |
| Growth | Fresh thumbnails/icon from the new look once Phase 3 lands (later) |
| Tester | Code review after each phase; Studio side-by-side screenshots against trailer frames on Syed's PC; phone check; part/instance count and frame-rate check |

## Acceptance criteria

- Side-by-side with trailer frames at 1, 2, 5, 9, 11, 14 and 17 s, each element reads as the same style: axes, plants, trees, hub, light.
- No plastic shine, and no neon except glowing axe tiers and effects.
- The phone holds 60 fps in zone 1 on the iPhone 14 emulator, and the instance count does not go up by more than 20%.
- No gameplay or saving changes. CI green, tester PASS.
