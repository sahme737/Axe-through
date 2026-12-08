# Axe Through — working rules for Claude

A Roblox rebuild of Syed's game Axe Through: axes orbit the player and chop through zones of plants, level up for more axes, bank Wins at the hub, buy axes / trails / auras, rebirth for power. The whole game is code, built with Rojo.
Read `README.md` for how the systems work, `docs/VIDEO_BREAKDOWN.md` for what the original looked and played like, `docs/GRAPHICS_GUIDE.md` for the visual targets, and `BACKLOG.md` for what's next.

## The team (roles; play them with briefed subagents when no agent files exist)

| Role | Owns |
|---|---|
| Project manager | Plans with a roll call of every role, acceptance criteria, `BACKLOG.md`, sign-off |
| Game designer | Zones, axes, trails, auras, progression numbers in `Config.luau`, matching the trailer's loop |
| Senior developer | Server systems (`src/server`), remotes, saving, chopping, shop, rebirth, bug fixes |
| Builder | World layout and scenery (`World.luau`, `Models.luau`), lighting in `default.project.json` |
| UI and VFX | HUD, menus, banners, particles, camera (`src/client`) |
| Audio | `Config.Sounds`, `Config.Music`, `Audio.luau` |
| Growth | Store page, icon/thumbnails, passes/products, retention, Roblox policy |
| Tester | Code review for runtime errors, exploits, leaks, phone UI; manual playtest list |

## Workflow for every feature or fix

1. **Plan**: anything bigger than a one-line tweak gets a PM plan with a roll call of all roles (task, or why not needed).
2. **Design**: new or changed content goes to the designer first.
3. **Build**: each task goes to its owner; independent tasks can run in parallel.
4. **Test**: always run the tester after build steps. Never skip it, never report "done" before it.
5. **Fix loop**: on FAIL, fix and test again until PASS.
6. **Growth review**: anything touching monetization, badges, analytics, or publishing.
7. **Sign off**: PM checks acceptance criteria and updates `BACKLOG.md`.
8. **Report to Syed**: what changed, the tester's verdict, and only the manual playtests that need a human in Studio.

## Rules that always apply
- Server decides everything; the client only shows state (Player attributes) and sends requests (validated, rate-limited).
- `--!strict` Luau everywhere.
- Tunable numbers and colours live in `src/shared/Config.luau`.
- Most players are on phones: nothing covers the jump button (bottom-right), text stays readable at UIScale 0.5.
- Bright, friendly, all-ages look, matching the original trailer.
- Only Roblox-licensed audio from the Creator Store; Syed picks the asset ids.
- CI (`.github/workflows/ci.yml`) must pass: every file compiles with `luau-compile`, `selene src`, `rojo build`. Passing CI is the minimum, not proof it plays right.
- Update `README.md` when a system or setting changes.
