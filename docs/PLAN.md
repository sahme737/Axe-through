# Milestone 1 plan: playable rebuild

Owner: PM. Status: in progress. Sources: `docs/VIDEO_BREAKDOWN.md`, `docs/GRAPHICS_GUIDE.md`, `docs/reference/`.

## Goal

A Roblox place that plays and looks like the Axe Through trailer: walk out of the hub, carve through zones with orbiting axes, level up for more axes, bank Wins at the hub, buy axes / trails / auras, rebirth for power. It must save, run on phones and pass CI.

## Scope

In: the seven trailer beats (chop, level up for axes, zones, claim wins, unlock axes, trails and auras, rebirth), the trailer's camera, palette and HUD, saving, sound hooks with placeholder IDs, a first pass on pacing.

Out (see `BACKLOG.md`): game passes and dev products, badges, leaderboards, imported meshes and icons, chosen audio IDs, publishing.

## Acceptance criteria

Each one is checked by the tester (code review) or in a Studio playtest (marked **[Studio]**).

1. **CI**: every file compiles with `luau-compile`, `selene src` is clean, `rojo build` makes a place file. Every file starts with `--!strict`.
2. **Server authority**: damage, XP, Wins, purchases and rebirth are worked out on the server only. Every client remote is type-checked and rate-limited (`Config.RequestsPerSecond`). No remote takes an amount, price or level from the client.
3. **Chop** **[Studio]**: a new player walks out of the hub and breaks zone-1 plants inside the axe ring. Each break shows chunks, a floating "+XP" and fills the Level bar. Higher-HP plants block the player.
4. **Level up** **[Studio]**: "LEVEL UP" banner appears. Reaching Level 5 adds a second axe with a "+1 Axe! Total: 2" pop-up. The ring gets bigger as axes are added.
5. **Speed chain** **[Studio]**: every 10 breaks shows "Speed x1.4!", "x1.8!" and so on, the ring spins faster and the player walks faster. It resets to x1 after 2.5 s without a break.
6. **Zones**: 12 zones in the trailer's order of themes, HP `20 x 4^(zone-1)`. A sign with the zone's HP stands at each gate, and damaged plants show a health bar.
7. **Claim wins** **[Studio]**: Wins earned in the lane show as pending. Crossing into the hub banks them with "Return +N Wins". Leaving the game banks them too.
8. **Axe shop** **[Studio]**: pads show red (locked), orange (owned) or green (equipped), and each axe has a floating Power / price label. Stepping on a pad buys or equips the axe, and you can't buy one you can't afford.
9. **Trails and auras**: the purple menu lists the trailer's 9 trails with their rarities and multipliers. Buying works, equipping works, and the trail or aura shows on the character for other players too.
10. **Rebirth**: it is locked below the required level. Rebirth resets the player to Level 1 with 1 axe, keeps Wins and everything bought, and gives a multiplier of `1 + 0.8 x rebirths`.
11. **Saving** **[Studio, API access on]**: Level, XP, Wins, Rebirths, owned and equipped items survive a rejoin. A Studio session without API access runs without errors.
12. **Look** **[Studio]**: lighting and post-processing follow `GRAPHICS_GUIDE.md` sections 1 to 4. The camera is high-angle (35 to 45 degrees) and close. Put a screenshot next to `reference/frame_009.jpg` and compare.
13. **Phones** **[Studio device emulator: iPhone SE, iPhone 14, iPad]**: no HUD element overlaps the jump button (bottom-right) or the thumbstick area (bottom-left). Text is still readable at UIScale 0.5, and the side buttons and menus can be tapped.
14. **Audio**: there is a `Config.Sounds` table plus `Config.Music`, and an Audio controller with hooks for chop, level up, buy, bank wins, speed up, rebirth, UI click, error and music. While the IDs are empty, the game is silent and shows no errors. Chop sounds are rate-limited.
15. **Pacing**: the design-check targets below are within roughly 2x in a solo playtest.
16. **README** describes the systems and settings as built.

## Roll call

| Role | Task this milestone |
|---|---|
| Game designer | Check content and numbers against the trailer (done below). Hand the recommended Config changes to the senior dev, or approve them as they are. Sign off on pacing after the playtest. |
| Senior developer | Apply the Config changes the designer approves. Check criteria 2, 7, 10 and 11 in `src/server`. Add session locking to saving (uses `UpdateAsync` but ignores the old value), or log it to Next. Fix the tester's findings. |
| Builder | Check the 12 zone themes against the trailer frames (shapes, colours, ground, kerbs), plus hub layout, pedestals and lighting values in `default.project.json` (criteria 6 and 12). Tune by comparing screenshots side by side. |
| UI and VFX | Check the HUD against the trailer layout and the phone rules (criterion 13). Check the banner stack, the "Return +N Wins" toast, the level-up burst and chunk particles. Keep the number of floating numbers under the cap. |
| Audio | Add `Config.Sounds` (Chop, LevelUp, Buy, Bank, SpeedUp, Rebirth, Click, Error) and `Config.Music` with **empty IDs**, plus `src/client/Controllers/Audio.luau`. Hook them into the HUD events and start it from `init.client.luau`. Only Roblox-licensed audio from the Creator Store may be used, so Syed picks the IDs in Studio. Code missing an ID must do nothing. *(Status: the table, controller and hooks are already in the tree, so this task is now review and finish.)* |
| Growth | Pre-publish review (below). Nothing is published this milestone. |
| Tester | Always runs. Code review of every changed file for runtime errors, `--!strict` gaps, exploits (remotes, pad `Touched`, rebirth), connection leaks, and phone UI overlap. Writes the manual Studio playtest list for criteria 3 to 13. PASS or FAIL for each criterion, fix loop until PASS. |

## Design check (designer)

**Content vs trailer: matches.** Plant HP, XP curve (`50 x 1.6^(L-1)`), axe milestones, rebirth multiplier, speed chain, the 9 trail names, rarities and multipliers, the 10 zone themes and the pad colours all match the breakdown. Axes, auras and the hub Power numbers are our own, which is fine.

**How pacing was measured.** I ran a rough solo simulation. Damage per second on each plant in the ring is `power x trail x rebirth x axes x 1.15 x speed`. The ring reach is `orbitRadius + 1.6` (8.1 studs with 1 axe), and plants are 4.5 studs apart. Progress through a zone is limited by time to kill (the front of the ring to the body is about 6 studs) or by walk speed. The simulated player banks every 60 s, buys the next axe, trail or aura as soon as it can afford it, and farms the deepest zone where plants die in 6 s or less. It ignores the walk to the zone face and other players, so treat the times as roughly 2x either way.

| Milestone | Current Config | Target | With the recommendations |
|---|---|---|---|
| Reach zone 2 | well under 1 min | 1 to 2 min | well under 1 min, unchanged (fine: a quick hook) |
| First axe bought (Iron) | about 1 min (first trip back) | 1 to 3 min | about 1 min |
| Zone 5 | about 1.3 min | 3 to 5 min | about 2 min |
| First rebirth | **about 4 min** | 12 to 20 min | about 13 min |
| All 12 zones / best axe | **about 7.5 min** | 45+ min | about 45 min / 80 min |

**Verdict: the early game is fine, but everything after it is far too fast.** A player can see all the content in under 10 minutes. There are two reasons:
- Wins per plant grow x3 per zone, so one deeper trip pays for several shop tiers at once.
- XP per plant grows faster (x4.2) than plant HP (x4), so Level 25 for a rebirth comes after about 40 kills in zone 7.

The speed chain also multiplies damage by up to x5. That is in the trailer, so it stays.

**Recommended Config changes (recommendations, not applied):**

| Field | Now | Recommend | Why |
|---|---|---|---|
| `Config.Zones.WinsGrowth` | 3 | **2** | Shop prices go up x3.2 per tier. Income now grows more slowly than prices, so buying is spread out. Keeps the trailer's trail prices (240K, 1.4M, 8.6M) untouched. |
| `Config.Zones.XpGrowth` | 4.2 | **3.6** | Below HP growth, so levels come from power rather than just walking one zone deeper |
| `Config.Rebirth.BaseLevel` | 25 | **30** | Moves the first rebirth to about 13 min. Change it only together with the two rows above. |

Optional, if the playtest still feels fast: double `Config.Axes[*].Cost` from the Copper Axe up (Iron stays 50 so the first purchase still comes in about 1 min). Or set `Config.Speed.Max` to 4.2, the highest value seen in the trailer.

**Design risks for later:**
- Plants are shared by everyone on the server. A strong player clears zone 1 for newcomers, and a crowded server makes contention worse. Consider per-player plants or more respawn, and test it with 4 or more clients.
- Content ends at zone 12, but the trailer says "Endless zones". `Zones.Count` can be raised, but each zone adds about 170 parts-built plants, so check performance first.

## Growth review (growth)

Nothing ships this milestone. Before publishing:

**Store page and assets**
- Icon: 512x512 and original, made from our own Roblox build (an avatar with a ring of glowing axes over a thorn field). Bold "AXE THROUGH" text, nothing else. No Robux, Roblox logos or fake UI.
- Thumbnails: 3 to 5 at 1920x1080, captured from **this Roblox place** (chopping, the hub shop, the trails menu, rebirth). **Don't** use frames from the old Steam or browser trailer. They show another engine and the "Play free in your browser" end card, and would mislead players about what they get. Use them only as internal art reference (`docs/reference/`).
- Description: what the loop is, plus "rebuilt for Roblox by the original creator". Don't mention Steam or the browser, and don't link off-platform.
- Video thumbnail (optional): a new capture from Studio, not the old trailer.

**Roblox policy and settings**
- Fill in the Maturity & Compliance (content maturity) questionnaire. The content is cartoon plant-chopping with no violence against characters, so it should come out Minimal or Mild. Answer honestly.
- Turn on **API Services** (DataStore) in Game Settings > Security for the live place, check that saving works in a private server, then make the place public. Bump `Config.DataStoreName` before launch to clear test saves.
- Audio: only Creator Store sounds licensed for Roblox use (Syed picks them). Check each one plays in the published place, since private audio silently fails.
- Turn on Allowed Devices for phone, tablet, desktop and console only after the console UI is tested. Phones are a must on day one.
- Experience Guidelines / Terms: no promises of real-world value, no "free Robux" wording.

**Monetization ideas (FUTURE, not this milestone; each needs a designer spec and a growth review)**
- **2x Wins** game pass: multiplies banked Wins, fits "Claim your wins".
- **Auto-Rebirth** pass: rebirths automatically at the required level.
- **Extra trail slot** pass (two trails stack, or the second at 50%), plus **+1 Axe** pass (one permanent extra axe).
- Dev products: Wins packs that scale with the player's best zone, and a 15-minute 2x XP boost.
- Keep it fair: everything bought can also be earned by playing, and there is no paid-only exclusive power above the top free tier at launch.

**Retention and analytics ideas (FUTURE)**
- Daily login reward (Wins scaled to best zone), a small "first rebirth" badge set (zone 5, zone 10, rebirth 1 and 10), and a group-join reward.
- Global leaderboards for Wins and Rebirths, and in-server `leaderstats`.
- AnalyticsService funnel: join, first chop, Level 5, first bank, first axe, first trail, first rebirth. Use it to tune the pacing table above with real data.
- Track D1/D7 retention and session length from the Creator Dashboard. The first target is a median session of 10 minutes or more.

## Sign-off (PM)

- **Tester**: round 1 FAIL (5 major, 5 minor), round 2 FAIL (1 major, 4 minor), round 3 **PASS**. Its 4 leftover minor items were fixed afterwards (stricter save-lock check, skip chopping on any single over-speed tick, one final save per player on shutdown, a race in the client loading wait).
- **CI**: luau-compile, selene and rojo build pass.
- **Met in code**: criteria 1, 2, 6, 9, 10, 14, 16.
- **Needs Syed in Studio**: criteria 3, 4, 5, 7, 8, 11, 12, 13, 15 (playtest list in the PR description).
- **Roll call**: designer (pacing applied), senior dev (saving, anti-farm, fixes), builder (zones, hub, lighting), UI/VFX (HUD, phone pass, plant view), audio (hooks, ids pending), growth (pre-publish review, nothing published), tester (3 rounds) all reported.
