# Axe Through: what the trailer shows

Source: `Axe.mp4` (20 s, 1280x720, 60 fps). Frames were pulled at 2 per second; the most useful ones are in [`reference/`](reference/), with a 1-per-second overview in [`reference/contact_sheet.jpg`](reference/contact_sheet.jpg).

The trailer has seven captioned beats: **Chop through thorns**, **Level up for more axes**, **Endless zones**, **Claim your wins**, **Unlock new axes**, **Trails & auras**, **Rebirth for power**, then an end card ("AXE THROUGH, Play free in your browser").

## Core loop

1. You walk out of a walled hub into a long lane of **zones**. Each zone is a dense field of one kind of plant.
2. Your **axes orbit you in a ring** (handles pointing at you, double blades outward). Anything inside the ring takes hits. The plants are solid, so you literally carve a path: "chop through".
3. Every plant broken pops a floating **"🪓 +239K"** (XP) and fills the green **Level bar** at the bottom ("3.35M/3.3T").
4. Breaking plants back to back builds a **speed chain**: "Speed x1.4!", "x2.2", "x3.0" ... "x4.2!" stack in the middle of the screen. The ring spins faster and you move faster. Stop and it resets.
5. **Levelling up** shows "LEVEL UP! Level 54 ▸ 55" and, at milestone levels, "+1 Axe! Total: 6". Bottom HUD shows "Next Axe: Level 55" then "Level 80".
6. Wins earned in the field are only banked when you **walk back to the hub**: "Return +3 Wins", later "+1.68K Wins", "+4.13K Wins". Wins are the trophy number top-left (220K).
7. In the hub, **axes stand on pedestals** in front of a stone wall. Each has a big floating label ("13K Power" / "EQUIPPED", "32K Power" / "370K Wins"). The pad in front is **orange = owned, green = equipped, red = not bought**. Walking onto a pad buys or equips ("Bought Frost Axe!").
8. **Trails** menu (purple panel, 3-column cards): Breeze (Common x1.25 Axe Power), Ember (Uncommon x1.5), Aqua (Rare x2), Volt (Epic x2.75), Prism (Legendary x3.75), Nebula (Mythic x5), Nebula II x7 (240K Wins), Nebula III x9.8 (1.4M), Nebula IV x13.7 (8.6M). "Trails boost your Axe Power. Buy them with Wins."
9. **Aura** button (gold) gives a glowing sparkle cloud around the character.
10. **Rebirth** sends you back to Level 1 with 1 axe, for a permanent multiplier: "Rebirth 7! Power x6.6". The HUD showed "Rebirth: x5.8" before, so the multiplier is **1 + 0.8 x rebirths**.

## Numbers read off the footage

| Thing | Values seen | Rule used in the rebuild |
|---|---|---|
| Plant HP by zone | 20, 80 ... 328K, 1.31M | `20 x 4^(zone-1)` (zone 8 = 328K, zone 9 = 1.31M: exact match) |
| XP to next level | Level 1: 50; Level 54: 3.3T; Level 55: 5.3T | `50 x 1.6^(level-1)` (exact match) |
| Axes owned | 1 at Level 1 (next at 5); 6 at Level 55 (next at 80) | milestones 1, 5, 12, 22, 35, 55, 80, 110 ... |
| Speed chain | +0.4 per step: 1.4, 1.8, 2.2 ... 4.2 | +0.4 every 10 plants, resets after 2.5 s idle |
| Rebirth multiplier | x5.8 → x6.6 at rebirth 7 | `1 + 0.8 x rebirths` |
| Axe power tiers | 900, 2.2K, 5.5K, 13K, 32K, 80K | about x2.5 per tier |
| Axe prices | 370K, 1.2M Wins | about x3.2 per tier |

## Zones seen (in order of appearance)

1. Green **thorn bushes** with yellow spikes on brown soil
2. **Lilac / purple puffball trees** (pink-purple)
3. Orange **wheat spikes** in a desert pen with teal cacti and pink flowers around it
4. Pale **onion bulbs** on dark soil
5. Pale grey-green **reeds** in a lane with bright lime kerbs (top-down shot)
6. Dark **crystal thorns** with violet glints
7. Tan **spiky pods** with pink spots on orange-brown dirt
8. **Red spiked mushrooms** with cream spots
9. White-lavender **frost coral**

## Camera

Third-person, high angle (roughly 35-45 degrees down), quite close: the character sits just below centre and the ring fills about a third of the screen width. FOV looks like a normal ~70. It follows tightly with a little lag. There is one more top-down shot (~60 degrees) in the endless zone section.

## Art style

- Low-poly, flat-shaded, chunky shapes. No textures on props, colour comes from flat materials.
- Bright, saturated palette, slightly warm. Grass is a light yellow-green (~#A5D56F), paths are cream cobbles (~#E5D6B6), walls are grey brick (~#76726A) topped by a hedge.
- Strong overhead sun with soft shadows; distant scenery fades into a pale lilac-blue haze.
- Light bloom on bright items (axes, sparkles, trails).
- The character is a standard blocky avatar, so Roblox avatars fit the style directly.

## UI

- Heavy rounded display font, white or yellow with a thick black outline. Headline captions mix white and yellow words.
- Top-left: trophy icon + Wins. Top-right: settings gear.
- Left: three square gradient buttons (Rebirth, Trails, Aura) with red "!" badges.
- Bottom-centre: green Level bar with "Level N" left and "xp/needed" right; above it "Next Axe: Level N" (left, green), "Total Axe: N" (centre), "Rebirth: xN" (right, purple), and "Speed xN" above that.
- Centre: stacking yellow pop-ups ("Speed x3.4!"), "Return / +N Wins", green "Bought X!".
- Big red "20 HP ⇓⇓⇓" markers float over the next zone.
- Damaged plants show small green health bars.

## VFX

- Chunks of the plant's colour fly out when it breaks (teal cubes from cacti, red and cream bits from mushrooms).
- White/cyan sparkle on hits (stronger with the Frost Axe).
- Floating "🪓 +N" numbers rise and fade.
- Level-up: golden burst and light rays around the player.
- Trail: a glowing coloured ribbon on the ground behind the player.
- Aura: bright yellow sparkles swirling around the body.
- Equipped pad glows green.
