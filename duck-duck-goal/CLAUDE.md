# Duck Ball — working rules for Claude

Duck Ball (renamed 2026-12-10; it began as a Roblox rebuild of Syed's game Duck Duck Goal): rubber ducks play 3v3 ball in a stadium pool, swimming, boosting, diving and jumping to knock a giant beach ball into the other team's funnel goal. The whole game is code, built with Rojo, in this `duck-duck-goal/` folder (its own Rojo project inside the Axe-through repo).
Read `README.md` for how the systems work, `docs/VIDEO_BREAKDOWN.md` for the original, `BACKLOG.md` for what's next.

The team, workflow and rules are the same as the repo's root `CLAUDE.md` (Axe Through). Apply them here, with these differences:
- Files: server `src/server/Services`, client `src/client/Controllers`, shared `src/shared` (`Config.luau` holds every tunable).
- Build for PC and tablet first (keyboard, gamepad, touch), then tune for phones. Touch buttons sit bottom-right; nothing else goes there. Until the phone pass, the HUD's UIScale floor is 0.65 (not 0.5) and the smallest text is 15-16 px; the phone pass must meet the 0.5 rule.
- The duck's own movement runs on its owner's client (network ownership). The server owns the ball, the boost meter, the rules and the scores, and sanity-checks duck speed.
- Sounds: every id stays empty until Syed has previewed and approved it (`docs/SOUNDS.md`).
- CI: the `duck-duck-goal` job in `.github/workflows/ci.yml` must pass.
