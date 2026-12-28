# Polish pass: the spec

Three expert reviews of the finished first version (combat feel, match flow, coming back) merged into one build list. Syed approved building the recommended changes. Numbers live in Config. Every text below is the text to ship. Nothing here is sold, nothing sold gets stronger, no fake urgency.

## Contract (new names; code against these exactly)
| Name | Where | Meaning |
|---|---|---|
| `Again` | event C->S, no args | this player pressed FLY AGAIN during Results. When every seated human has, `EndsAt` is cut to now + 3 s |
| `Game "Moment" {kind, slot, other?, count?, parts?, room?}` | S->C to all | a skill callout, see B |
| `Game "Hit"` gains `id: number?` | | the shot that hit, so the shooter's client can time the mark with the tracer |
| `Game "Secret" {slot, id, count, total}` | to that player only | a stunt line found |
| `Game "Record" {list: {{key, value, old}}}` | to that player, just before Results | new personal bests |
| `Game "Results"` gains `titles: {[slot]: string}`, `moment: {slot, kind, other?, count?}?`, `rows[].parts` (made this match) and `rows[].damage` | | |
| `Game "Down"` gains `dealt: number?` | | to the downed player's screen: health they took off the plane that got them in the last 20 s |
| `MatchState.Surprise` | attribute, string | "" / "blackout" / "golden" / "rockets": which one this match has, set at match start |
| `MatchState.SurpriseAt`, `SurpriseEnds` | attributes, server time | |
| `MatchState.GoldenRoom` | attribute, string | room id while golden room runs, else "" |
| `MatchState.Timetable` | attribute, 1-3 | which steam/fan/door timetable; `Config.Match.RoomEvents` becomes three tables read through `RoomRules.events(timetable)` |
| `MatchState.AgainCount`, `AgainNeed` | attributes | for the "2 of 3 ready" text |
| `Slots/<n>.Mastery` | attribute 0-5 | mastery rank of the plane being flown (loaner included) |
| `Slots/<n>.Explorer` | attribute bool | wears the explorer look when equipped as a decal |
| New `ProfileView` fields: see the end of that type in `Types.luau`; `Layout.Secrets: {Types.SecretLine}` | | |
| Action `PickLook {id}`, `TryPlane {planeId}` | | spend a level choice; fly the loaner or a test flight next launch |

## A. Feel (combat reviewer)
1. Steering: `steerResponse` 12, new `steerRelease` 18 per axis when the wanted stick is smaller than the eased one or opposite. Drift after release must be under 6 degrees (test).
2. Touch aim help 8 degrees, strength 0.85, `serverMax` 8. Mouse and gamepad unchanged.
3. The aim circle sits at the current target's distance (30-120 studs, eased 10/s), 120 with no target.
4. Hit marks wait for your own tracer (by `id`, at most 0.2 s; never hold `Down`). One running damage total per target (7, 14, 21), pops on each hit, resets after 1 s. Hit sound pitch +3% per hit in a row, 8 steps.
5. Your own down: gold cross 1.6x for 0.45 s, camera kick 0.45, view punch 5 degrees over 0.25 s, "+2 TEAM" on the plate. Your own downs, captures and Moments are never blocked by the tutorial line or dropped from the queue; they replace the line for 1.5 s.
6. Being hit: kicks `hitTaken` 0.5, `bounce` 0.55, `bigHitTaken` 0.8; plane white 0.06 s (max 3 a second); health bar pops 1.12x and the lost part drains over 0.3 s. Reduced shake still turns kicks off.
7. ROLL is always on screen on touch, dimmed while cooling down, lit 1.5 s after any hit; rolls towards the stick, else by which half of the button was pressed. One-time hint after 3 hits taken: "Being shot? Tap ROLL" (the right key name on PC and gamepad). It must not touch the FIRE button.
8. Boost: `SURGE` 0.45, `fovResponse` 9, one kick 0.35, speed lines 0.25 s.
9. Vibration (`HapticService`, guarded): light on hit, medium on being hit, strong on down either way. Settings switch, on by default.
10. Loop's numbers stay. One-time hint when a Loop downs you: "Can't out-turn it? Boost away".

11. Late joiners: `Broadcast.luau` replays state with `late = true` (drops and tacks carry `age`): no banner, launch sound or old burst for those.

Balance is judged in 6v6 matches (all six planes 48-52%), not lone duels: Loop is meant to win a turning duel.

## B. Moments
Server decides, `Services/Moments.luau`, one table of rules. Shown by Feed, merged with the kill plate when both happen at once. All inside the 160 parts match cap.
| kind | when | pays |
|---|---|---|
| `double` / `triple` / `storm` | 2 / 3 / 4+ downs, each within 6 s of the last: DOUBLE DOWN, TRIPLE DOWN, TOY STORM | +2 / +4 / +8 parts |
| `payback` | you down the last pilot who downed you, within 60 s: PAYBACK | +2 parts, +50 score |
| `ender` | downed a pilot on 3+ (existing reward): STREAK ENDED | as now |
| `slipped` | your roll shook off a rocket: SLIPPED IT! | +25 score |
| `thread` | you down someone while under 20% health: BY A THREAD | +25 score |
| `last` | capture in the final 10 s: LAST SECOND | +50 score |
| `wingmates` | you and a friend or squad mate both hit the same plane that goes down: WINGMATES | +2 parts each, ribbon between you 3 s |
| medal names | when a medal lands, its name | as now |

## C. Round again fast, and a finish worth staying for
1. FLY AGAIN and `Again` (contract). Results "BUILD IT" becomes **SNAP IT ON** and builds the piece on the card, with the snap; the last piece shows KIT COMPLETE and **FLY IT**. A player at the workbench keeps the seat through warmup.
2. Last 10 s: big count in the middle top. "LIGHT ONE MORE ROOM" for a team behind by under 40.
3. End beat, 3 s, before the results cards: controls off, camera on the match's best pilot, RED WINS / BLUE WINS, confetti in the winning colour, the house's lights sweep to that colour. Then "MOMENT OF THE MATCH: Biscuit, TRIPLE DOWN".
4. Everyone leaves with something true: personal records (`records`: best downs, captures, score, streak, damage in one match) with a NEW BEST stamp; one title each (Switch master, Best helper, Hard to hit, Parts collector, Door guard, Rocket dodger, Ace; fallback "Good flying"). The losing screen leads with your best number, not with DEFEAT.
5. Quiet mercy: after 3 downs with no down or capture of your own, bots do 60% damage to you, only one may chase you, and your next launch carries a rocket. Bots only, never people; ends with your next down or capture. Down card: "You took 62 off them".

## D. No two matches the same
1. House Surprise at 2:00 with 5 s warning, chosen in rotation so the same never comes twice running:
   - `blackout` 20 s: the house lights go to moonlight; engines, trails, lit rooms and tracers glow. Never so dark that a phone can't see planes (outlines on enemies while it lasts).
   - `golden` 30 s: one room, the one nobody or the trailing team holds, scores triple and shines gold.
   - `rockets` 20 s: every launch and every pickup spot gives rockets.
2. Three timetables for steam, fan and door. Everything still a pure function of the clock.

## E. Reasons to come back
1. Loaner of the day: one plane you don't own, free for your first 3 matches a day. Home: "Today: fly LOOP free", and after them "Tomorrow: fly COMET free". All owned: that plane earns double mastery. Test flight at 4 of 8 pieces: one free match in that plane.
2. Mastery shows: rank on workbench cards and results; each rank changes the plane (1 stripe, 2 bronze plate, 3 trail tint, 4 gold plate, 5 gold wing tips).
3. House secrets: six stunt lines (Cupboard Run, Duct Dash, Up the Chimney, Under the Sofa, Behind the TV, Chair Threader), two or three server gates each to pass in order. "SECRET FOUND 2/6", +20 parts once each, all six: the Explorer look. SECRETS tab next to goals shows a silhouette and a hint. If the house lacks one of these gaps, the builder makes the gap or names a line that exists.
4. Level choices at 2, 4, 6, 8, 10 and every 5 after: pick one of two looks worth up to 1,200 parts. Never offered in flight.
5. Friends: wingmate marker, neighbouring shelves at launch, "You and Dana: 9 downs" on results, a weekly friend goal, one-tap TEAM UP.
6. Kit piece prices: Loop 24, Comet 40, Mallard 64.

## Measure
Analytics: matches in first session, share who press FLY AGAIN, return days, moments per match, surprise kind, secrets found.
