# Toy plane dogfight (working title) — rules for Claude

Its own Rojo project inside the Axe-through repo. Read `docs/CONCEPT.md` (what and why), `docs/TECH.md` (contracts and file owners), `docs/DESIGN.md` (rules and numbers), `docs/PLAN.md` (tasks and acceptance), `BACKLOG.md`.

Team: the ten `dogfight-*` agents in the repo's `.claude/agents/`. Workflow: PM plan with roll call, designer, builders in parallel, tester (never skipped), fix loop, growth review, PM sign-off, report to Syed.

Rules: server decides everything · `--!strict` · tunables in `src/shared/Config/` · positions in `Layout.luau` · phones first (nothing under the thumbs, readable at UIScale 0.5) · bright and all-ages, no blood, no real armies · Syed judges every sound by ear (the first set is provisional, his OK 2026-12-28) · nothing sold makes you stronger · never publish, upload or use Syed's PC without asking.

`bash tools/check.sh` must end with "All checks passed." It is the minimum, not proof it plays right.
