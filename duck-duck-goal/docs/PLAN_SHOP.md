# Plan: first monetization set (shop, cosmetics, celebrations)

Approved by Syed on 2026-12-10 from the monetization plan ("Duck Duck Goal monetization plan" doc). His extra ask: **celebrations people buy must be visible to everyone and look super cool.**

## Rules
- Sell looks, never power. Nothing bought changes speed, boost, jump, dive, ball power or the duck's collision sphere. Hats are visual parts only (no collision, massless).
- No paid random items. The post-match chest is earned only and has no Robux path.
- No trading.
- Server decides everything: prices, ownership, coin rewards, receipts. The client only shows state and sends requests (validated and rate-limited).

## Roll call
| Role | Task |
|---|---|
| Project manager | This plan, acceptance criteria, BACKLOG update, sign-off |
| Game designer | `Config.Shop`: items, Bread prices, match rewards, chest odds, bundles, VIP perks |
| Senior developer | `PlayerData` (DataStore load/save with retries, session lock, autosave, BindToClose), `Shop` (buy, equip, receipts, VIP pass, rewards, chest), the goal hook in `Match`, remotes |
| Builder | New hats in `DuckModel` (crown, cowboy hat, propeller cap, viking helmet) and special finishes (chrome, glow, galaxy, gold), restyle a duck mid-match |
| UI and VFX | `ShopUi` (Bread counter, shop menu with a live duck preview, results reward card and chest reveal), `Celebrations` (3 dunk explosions and 3 boost trails, drawn on every client) |
| Audio | New sound slots (`DunkConfetti`, `DunkBubbles`, `DunkFireworks`, `ChestOpen`, `Purchase`) left empty until Syed approves ids |
| Growth | Product ids stay 0 until Syed creates the pass and products on his account (ask first); private servers are a Creator Hub setting; policy check (no paid random items, kid-safe names) |
| Tester | Review for runtime errors, exploits (remote validation, receipt idempotency, data loss), leaks, phone layout; manual playtest list |

## Design (the numbers are in `Config.Shop`)
- **Currency: Bread.** Earned per match: 25 for playing, +25 for a win, +10 a goal, +5 an assist, +5 a save, +2 a shot, +15 MVP, capped at 150. VIP earns 1.5x. A player must have been in the server for 60 s to earn.
- **Free chest** after every match: 25% chance of a hat, colour or trail you don't own (cheaper items more likely), otherwise 20 to 60 Bread.
- **Hats (6):** Mohawk 300, Propeller Cap 450, Cowboy Hat 600, Pirate Hat 750, Viking Helmet 1,000, Crown 1,500. Goggles and no hat are free.
- **Colours (6):** Bubblegum 200, Mint 200, Midnight 400, Lava Glow 800, Chrome 1,200, Galaxy 1,500. The seven M1 colours are free. Gold is VIP only.
- **Boost trails (3):** Rainbow 600, Bubbles 900, Fire 1,500.
- **Dunk explosions (3):** Confetti Cannon 1,000, Bubble Burst 1,500, Fireworks 2,500.
- **Bread bundles (developer products):** 80 R$ = 500, 200 R$ = 1,400, 450 R$ = 3,500, 1,000 R$ = 8,500.
- **VIP pass (game pass), 299 R$:** gold duck colour, gold name tag, 1.5x Bread.
- **Bots** wear random shop items, so players see what's for sale in action.

## Celebrations are seen by everyone
- The scorer's dunk explosion is chosen by the server at the goal and sent to every client with the goal mouth position and the scorer's name. Every client draws it, and a pill names it ("Quackles · FIREWORKS DUNK").
- Boost trails are a duck attribute, so every client draws every duck's trail while it boosts.
- Hats and colours are parts on the server-built duck model, so they replicate to everyone and appear in the goal replay.

## Acceptance criteria
1. Bread shows top-right; finishing a match pays Bread with a breakdown and opens a free chest.
2. The shop opens from the Bread button; items can be bought with Bread and equipped; the preview duck shows hats and colours.
3. Equipping a hat or colour mid-match changes the duck for everyone without breaking its physics.
4. A goal by a duck with a dunk explosion plays it for every player; boost trails show for every player.
5. Bread, owned items and equipped items save and load (DataStore), survive a rejoin, and a failed load never overwrites saved data.
6. Bundles grant Bread exactly once per receipt; VIP grants its perks; with ids at 0 the buttons say "Coming soon".
7. Nothing in the shop changes gameplay; touch buttons and the replay skip pill stay uncovered.
8. CI passes.
