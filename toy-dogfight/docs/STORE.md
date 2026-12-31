# Store page, setup and soft launch

Rewritten 2026-12-29 for the missions (`docs/OPS.md`). Battle, the old "Smash their base!", is now the second mode.

**[V]** = verified, with a source at the end (Roblox pages were read as copies stored between October and 27 December 2026; look at the live page before acting). **[R]** = our recommendation. **[?]** = could not be checked from here. Nothing here is published, bought or created; each step needs Syed's yes.

## Changes we want, in this order

Growth builds nothing. Owners decide; line numbers are from 2026-12-29.

1. **Change the banner on the fortress (now The Keep).** A tall banner with a black sign in a white circle, on a fort with sandbags, wire and anti-aircraft guns, reads at a glance like a Nazi banner, and the sign is a hat and a moustache. Nobody meant it; a parent or moderator will still see it. Make the sign Rook's plain chess tower in one flat colour (`docs/SCRIPT.md`): no circle, never red, black and white together. `src/server/Maps/ToyStore/Back.luau:466-471`.
2. **Take the real numbers off the planes.** A twin-tail jet with "15" on it and a long black twin-engine jet with "71" on it point straight at the F-15 and the SR-71. `src/shared/Jets.luau:321, 376, 394` and `730`. Call the jet "Talon"; the T-38 Talon is a real trainer, so a sillier name is safer still. "Dark Arrow" was a real British rocket. All from general knowledge **[?]**.
3. **Done: "TOY RAID" is now "OPERATION MIDNIGHT"** (approved script, 2026-12-29). The other two are OPERATION DEEP WATER and OPERATION BONEYARD. Posters with the old names painted in must not be uploaded. The new names have not been searched for clashes yet **[?]**.
4. **Bring the jet inside 20 minutes.** Replace the two gifts (150 at mission 3, 200 at mission 5) with one of 375 at mission 3. `src/shared/Config/Ops.luau:789`. Section 8 has the sums.
5. **Pass the mission's id on to the badges** (section 7), one small change, best before launch because old wins are easy to count but golden toys are not.
6. **Small words:** the gift button says "COME BACK SOON" after opening; "OPENED" pulls less (`src/client/Controllers/Goals.luau:148`). After a failed mission the last card can still say "YOU CAN BUY"; keep that for the very first mission only (`Results.luau:442`).
7. **The Big Pickle** has the fat green body and boxed tail of the first atom bombs. Give it a stalk instead of the tail box, and keep it out of all store art until then.
8. **A daily goal nobody can finish in missions:** "Get a hat trick 4 times" counts only in Battle (`Match.luau:170`; `Ops.luau` never sends `streak3`). Count it in missions, or say "in Battle" (`Config/Goals.luau:64`).

## 1. Know this first

- **A new public game does not reach children on day one. [V1]** It is first shown only to age-checked users of 16 and over. To reach 5-8 (Roblox Kids) and 9-15 (Select) it needs 100 unique plays from "highly engaged", age-checked users inside 60 days, a safety review and a full content rating. So our soft launch measures teenagers and adults, not our main audience.
- **The creator account needs [V1]:** age check (government ID at 18+), 2-Step Verification, good standing, and either 2 months in a row of Roblox Plus or Premium, or a one-time 1,000 Robux fee per game. The fee is refunded automatically after 90 days unless the game is taken down for breaking the rules. A 50,000 Robux fast review exists; we don't need it.
- **Chat is off by default for 5-8 and limited for 9-15. [V1]** Never make a feature depend on typing to someone.

## 2. Name: Pocket Air Force

Chosen by Syed on 30 December 2026. **Title on the store page: "Pocket Air Force: Jet Dogfight".** In the game and on the logo: Pocket Air Force. Never write "U.S.", and never use a wings badge or a roundel. Open question about "Air Force": section 7, step 2.

The ideas before that:

"Checked" means web searches for the exact words (28 and 29 December). Roblox's and Steam's own search could not be opened from here **[?]**. Before choosing, type the name into Roblox search, Steam, and the UK and US trademark registers. This is not legal advice.

| Idea | Clashes found | View |
|---|---|---|
| **Not On My Sofa** | None in one search | Our pick before. Indoors, cheeky, and it says who is fighting whom. The new script no longer has this line, and its tone is darker than this name: look at it again. Add "Toy Plane Missions" after it so searchers know what it is |
| **Sofa Squadron** | None in one search | Planes and indoors in two words. Safer, less funny |
| **Breakfast Squadron** | None | Our pick last week. The story now starts on a Sunday evening, so it fits less |

Avoid:
- **Toy Dogfight** (the old working title): too close to *Airfix Dogfighter*, and Airfix is a live Hornby trademark. Fine for testing, not for launch. No name with "Dogfighter", no box art in the style of a real kit brand.
- **Toybox Aces**, **House Fighters**, **Tiny Planes**: taken.
- Never put another game's, toy's, film's or real plane's name in the title, description or art.

"General Rook": not searched yet **[?]**. "Rook" is a common name for game characters, so keep it out of the title and the first line of ads until somebody has looked.

The name in letters, shown until the logo has loaded, stands in **two** places: `src/shared/Config/Ui.luau` (`Title`) and `src/first/Loading.client.luau` ("POCKET" and "AIR FORCE"). The logo itself: `logo` and `logo_letters` in `assets/ids.json`.

## 3. Words for the page [R]

Roblox asks for a first sentence that sums up the game, and no keyword stuffing **[V2]**.

**Title:** Pocket Air Force: Jet Dogfight

**Short (first line, ads, events):**
> They shot down your team. Grab two friends, get in your plane and take the house back!

**Long:**
> They shot down your team. Grab two friends, get in your plane and take the house back!
>
> On a quiet Sunday night General Rook ambushed your squadron. Your wingmen are his prisoners. He thinks you are finished. He is wrong.
>
> ✈ OPERATION MIDNIGHT: destroy his fortress in a dark toy store before dawn
> ✈ OPERATION DEEP WATER: free your team and sink his warship in a flooded bathroom
> ✈ OPERATION BONEYARD: chase him into the museum and face the T-Rex
> ✈ YOU ARE THE HERO: your own avatar stars in every film
> ✈ FLY AS THREE: with friends or with robots, always on the same side
> ✈ EARN NEW PLANES: jets, a flying wing, a flying saucer
> ✈ PICK YOUR MISSILE: homing ducks, angry bees, ice
> ✈ BATTLE: two teams, two bases, one giant house
>
> A mission takes about five minutes. Play on phone, tablet or computer.
> Every plane and missile is earned by playing. Nothing on sale makes you stronger.

- Only promise what is live. Cut the Battle line if Battle opens later, and "Nothing on sale..." until something is on sale. Add gamepad once somebody has tested one.
- Say "destroy", "take back", "team". Sound like an action film, not like a baby's toy. Leave out "war", "bomb", "kill", "army", "bomber" and "stealth", also in ads and tags.
- Don't write "best", "free Robux", "limited" or codes: Roblox lists "leading with giveaways" as a reason for less exposure **[V3]**.

## 4. Icon and thumbnails

Rules **[V4]**: icon square, at least 512 x 512, clear at 150 x 150. Thumbnails 16:9, ideally 1920 x 1080, up to 10. They must show the real game. No firearms pointed at the viewer or another character. Two to five active thumbnails switch on personalization.

**Look:** an action film in a real house at night: warm lamp against blue dark, sparks, smoke. The old "everything with eyes" is gone. The night workshop and the film stills set the mood; the posters are fine paintings but darker than the game, so they belong in the menu, not on the store page. **Brighten by about a third:** at 150 px dark blue on dark blue is a black square.

**Icon.** Three things, no words.
- **A, first choice:** General Rook from the chest up, dark coat, high collar, lit from behind; your red and white jet comes straight past him at the viewer, engine glowing.
- **B:** Rexy's open jaw from the side, the jet escaping between the teeth, warm light inside.
- **C:** the jet low over the water, The Black Tide burning behind it.

**Thumbnails, in order.** All taken in the game, at a real moment.
1. **Rexy** lunging in the museum hall, three planes breaking away. "IT'S AWAKE!"
2. **The Black Tide** listing in the whirlpool, guns still firing, a jet low over the water. "SINK HIS WARSHIP!"
3. **The Keep** coming down, searchlights falling, planes diving out of it. "DESTROY THE KEEP!" (after change 1)
4. **The workshop:** three planes under the lamp, one in new paint. "EARN THEM ALL!"
5. **Rook on the mantelpiece**, a dark shape against the fire. "HE TOOK YOUR TEAM."

Start with 1, 2 and 4. **Video:** 20 to 30 seconds of play, not the film: Rexy wakes in the first 2 seconds, the collar breaks at the end. No voice-over or music with words **[V4]**; three uploads a month. Every sound needs Syed's ear first.

**Keep out of the art**
- Grizzly's nose gun or The Keep's turrets pointing at the viewer; The Big Pickle; pilots in the jam jar looking scared.
- Real plane numbers or markings; the old fort banner. No skull on the ship: Rook's plain chess tower.
- Duck, blocks and boats are generic. No letters, logos or brand colors on boxes, and no real kit-box style.

## 5. Genre and content rating

**Genre [V5 for the list, R for the choice]:** Action, no subgenre. Second choice: Shooter, no subgenre. Not "Vehicle Sim", which people open to fly calmly.

**Questionnaire [V6 for the topics, R for the answers].** Syed answers it himself, truthfully, looking at the finished game:

| Topic | Suggested answer | Why |
|---|---|---|
| App type | Game | |
| Violence | **Yes**: fantastical, animated, unrealistic reaction, **often**, seen directly | Planes fire pellets and missiles, forts blow up, a skeleton bites. Never "No" because it's cute |
| Against humans or not? | Read the live wording, and **take the stricter answer if in doubt** | Targets are planes, turrets, a ship and a skeleton. But pilots are people: in the opening film they parachute out and are shut in a jam jar. The new script (2026-12-29) is more serious: captured wingmen, revenge, threats. Nobody dies and nobody bleeds |
| Anybody hurt or killed? | No | Downed planes return in 4 to 5 s. Rexy ends up calm; Rook ends behind bars |
| Real weapons, armies, war | No real country or army | The guns, turrets, sandbags and jets do **look** military, so say so in a free text box. Changes 1, 2 and 7 make this answer safe |
| Blood, gore | None | The boss is clean museum bone, never a body |
| Fear | **Yes, mild and occasional** | An ambush in the dark, a calm threatening villain, museum lights go out, glowing eyes, a roar, a bite towards the camera. Last week's "None" no longer holds |
| Language, alcohol, gambling | None | The drink is tea |
| Crude humor | None | Keep burps out of the sounds or this changes |
| Purchases with Robux | No until a pass exists, then Yes | |
| Paid random items, paid item trading | No | The level choice is free and shows both looks |
| Social hangout, free-form creation, AI, media sharing, sensitive issue | No | |
| Chat, private servers | Yes, Roblox's own chat and invite-only servers | The four picture calls send no text |

**Expected: Mild** ("repeated mild violence"). Mild still allows Kids and Select; Moderate would lose ages 5-8 **[V1]**. What could tip it: realistic guns and jets, and the dark museum. The questionnaire decides, not us. A wrong rating can get game and account moderated, so redo it after adding passes, a weapon or a boss **[V6]**.

## 6. Policy and pressure check

| Topic | Result |
|---|---|
| Strength for sale | **Clean.** Planes and missiles cost earned coins or stars; no Robux way to either, and coins cannot be bought. Four passes, looks only, all id 0 and hidden. No developer products |
| **Battle** | **Clean for money, but not equal.** A 3,500-coin plane and a better missile do help against a newcomer. That is earned, not sold. Watch win rates by plane; never sell coins, or it becomes strength for sale at once |
| Paid random items | **Clean.** Every set lists its contents. The two-look level choice is random but free **[V7]** |
| **TRY: one mission a day per plane** | **OK.** No clock, no coins, nothing to lose, and the child's own plane comes back by itself. It does end on "TRIED TODAY", a small nudge to return or save up; for earned coins that's fair. **Never put TRY on anything that costs Robux** |
| Failing | **Clean.** It pays, nothing is lost, "You are getting closer!". One exception in change 6 |
| Daily things | Three goals and a flat gift, no streak. Unclaimed goals are paid anyway. "COME BACK SOON" is the only pushy line we found (change 6) |
| Coins needed | "300 to go" under the next plane: information, no urgency. Results wait for a press, and every third mission says "Great flying! All saved." Good |
| Ads | **None; keep it so. [R]** Ads may not urge children to buy or to ask a parent, and may not use "only" or "just" about a price **[V8]**. Same rules for our own shop words |
| Social links | **None in the game; keep it so.** Up to three may stand on the store page, where only 16+ see them **[V9]** |
| Group, like or favorite rewards | **None; keep it so. [R]** Roblox warns against large rewards for joining **[V10]**. No clear official line on likes **[?]** |
| Player text | **Clean.** Squad code and promo code only, never shown to others **[V11]** |
| Notifications | Not used. Only 13+ who opted in, and "false time pressure" is banned **[V12]** |
| Honesty | Robots and help quietly go easier on someone struggling. Fair for a children's game, but never claim every fight is even |
| Armies, real aircraft, brands | **Not clean yet:** changes 1, 2, 3 and 7 |

## 7. Setup checklist (Syed, in the Creator Dashboard)

**Two places in one experience.** Labels are partly from general knowledge **[?]**. Teleports between our own places are allowed **[V20]**.

1. [ ] Account: age check, 2-Step Verification, Plus/Premium for 2 months or 1,000 Robux **[V1]**. Decide person or group as owner first; a group is better if anyone else will ever help **[R]**
2. [ ] Upload the two logo pictures and paste their ids (`tools/studio/STEPS.md`, row 7). **Before publishing:** whether "Air Force" may be used in a title is unresolved, https://www.trademark.af.mil/Contact-Us/FAQ/ .
3. [ ] Publish from Studio as **private**. This first place is the **missions** place and must be the start place: a new child flies straight into the first mission
4. [ ] Add a second place to the **same** experience, for **Battle**
5. [ ] **Maximum players: 3** for missions, **12** for Battle. Set it on each place. Server fill: Roblox optimized **[R]**
6. [ ] Copy both **place ids** (not the experience id) into `src/shared/Config/Places.luau`: `Ops =` and `Battle =`
7. [ ] Build again and publish the **same build to both places**. From then on every update goes to both, or saves and prices disagree
8. [ ] **Studio access to API services: on** (Studio needs it for real saves). HTTP requests, third-party teleports and sales: off **[R]**
9. [ ] Devices: phone, tablet, computer; console only after a gamepad test
10. [ ] Genre, content rating, description, icon, thumbnails (sections 3 to 5): once for the experience
11. [ ] Test live and private, because **teleports don't work in Studio**: menu to Battle and back; a second person choosing another mission; coins and planes the same on both sides

- **One id is not enough.** With 0 and 0, one server does both, and whoever starts first decides. Then the limit must be 12. Don't launch like that.
- **Friends and Battle:** the code sends each player alone (`Match.luau:589`), so three friends who press BATTLE may land on different servers. Test it; until then don't write "squads stay together" for Battle.
- Use a separate test copy for save tests. Never rename `Save.store`: that wipes everyone.
- `Shop.Squad.size` is 4 but a mission holds 3. Say "three" in all store text.

**Private servers [V13]:** the game must be public first. **Leave "Requires Robux" off for the soft launch [R]**: friends playing together help us more. Changing the price later cancels all subscriptions.

### Badges

Free, optional **[V14]**: 512 x 512 image, cropped to a circle. Five a day are free, then 100 Robux each. Paste each id in `src/shared/Config/Shop.luau`, `Badges` (line 51). Medals already earned are awarded on the next visit.

**Works today** (paste an id, nothing to build). Day one: the first five.

| Id in the code | Badge name [R] | Text, and when it fires |
|---|---|---|
| `firstOp` | He Picked the Wrong House | Win your first mission |
| `firstDown` | First Strike | Shoot down a plane |
| `opHard10` | Unbreakable | Win 10 missions on Hard or Legend |
| `op25` | House Hero | Win 25 missions |
| `mvp10` | Star Pilot | Be MVP 10 times (missions or battles) |
| `down100` | Sharp Shooter | Shoot down 100 planes |
| `down1000` | Sky Boss | Shoot down 1,000 planes |
| `smash1000` | House Wrecker | Smash 1,000 household things |
| `toy500` | Tank Hunter | Destroy 500 enemy targets (wind-up tanks and cork guns; The Keep's turrets and the gunboats don't count) |
| `dodge25` | Barrel Roller | Roll away from 25 rockets |
| `firstKo` | Fort Flattener | Battle: your hit finishes a base |
| `firstJob` | Team Player | Battle: win a team job |
| `firstPrize` | Train Catcher | Battle: win the train race |
| `job50` | Always Helping | Battle: win 50 team jobs |
| `win25` | Winning Habit | Battle: win 25 battles |

**The story badges.** Built, ids still 0. They tell the story better than counts do.

| Id in the code | Badge name [R] | Text, and when it fires |
|---|---|---|
| `winToystorm` | Before Dawn | Destroy The Keep, any level |
| `winRubberduck` | No One Left Behind | Sink The Black Tide, any level |
| `winBigbones` | It Ends Tonight | Beat the T-Rex, any level |
| `legend1` | Legend | Win a mission on Legend |
| `golden1` | Sharp Eyes | Your squad finds a golden toy |
| `pilots10` | Safe Hands | Bring 10 pilots to Mother Duck |
| `stars15` | Saucer Pilot | Earn 15 mission stars; comes with The Saucer |
| `stars27` | Every Last Star | Earn all 27 mission stars |
| `friends1` | Three Amigos | Win a mission with a friend in the squad |

- `pilots10` fires once `Services/Ops.luau` counts the pilots brought home: `ctx.Goals.count(p.n, "pilot")` beside `Ops.count(p.n, "brought")`.
- Beaten, Legend and star badges are read from the saved missions, so old wins count too. Somebody who helped only a little gets a star, but has beaten nobody. The friend must be flying, not watching.

### Things to sell: not in the first soft launch [R]

An id of 0 stays hidden. Prices are starting points, not verified.

| Name | Make it a | Price [R] | Paste the id in `Config/Shop.luau` |
|---|---|---|---|
| VIP (six looks and a mark by the name) | Pass | 249 | `Passes.vip.id` |
| Picnic set | Pass | 79 | `Passes.set_picnic.id` |
| Sweet shop set | Pass | 79 | `Passes.set_sweets.id` |
| Kitchen drawer set | Pass | 99 | `Passes.set_kitchen.id` |

- Path: Monetization, then Passes. Use the ⋯ menu, "Copy Asset ID" **[V15]**. Roblox advises passes for things bought once **[V15]**.
- **Never sell:** coins, planes, missiles, TRY tickets, a retry, stars, or The Saucer. All of them carry strength or play on failing.
- Check in a live private test: buy, leave at once, rejoin, the look is there. Buy again: refused.
- **Promo codes:** `src/server/Services/Shop.luau`, `Shop.Codes`. Free gifts only, with a real end day if we state one.

## 8. The first session

**Computed on 2026-12-29 from `Config/Ops.luau`, `Goals.luau`, `Kits.luau` and `Economy.opPay`, by hand and a small script; nobody has played it.** Average child: Easy, one star a win, watches the films, doesn't open the daily gift, claims no goals. A mission with its screens is 5.25 minutes, the assumption in `docs/OPS.md`; the first has 38 s of film on top.

| After mission | Minute | Earned in all | What it buys |
|---|---|---|---|
| 1 Midnight | 6 | 295 (200 for the win, 40 first flight, 30 medals, 25 level) | **Quackers, 150** |
| 2 Deep Water | 11 | 515 | saving, or bees |
| 3 Boneyard | 16 | 930 | **Dart or Bumble, 450** |
| 4 first on Hard | 22 | 1,245 | **Talon-7, 1,000**, if saved for |
| 5 second on Hard | 27 | 1,790 | |

| Target | Now | Verdict |
|---|---|---|
| One small purchase in the first 5 minutes | about minute 6; about 5 if the film is skipped. Works after a lost mission too (200 coins) | **Just misses.** Accept it: the wait is film and flying, not saving |
| First bought plane in 15 to 20 minutes | Dart at minute 16 with Quackers bought | **Met** |
| First jet in 15 to 20 minutes | minute 22 without a fail. **Minute 27 with one or two fails, or if Dart is bought first** | **Too slow** |

- **Why it matters:** the menu and results always show the **cheapest** plane as next, so most children buy Dart and reach the jet, the one from the posters, at minute 27. Many first sessions are over by then.
- **Fix (change 4):** one gift of 375 at mission 3. Then a child with Quackers has 1,005 after mission 3 and chooses at **minute 16**: jet now, or Dart and save. With a lost mission it is minute 22. It costs 25 coins more in all, so the long run hardly moves. The tests and tables that expect 150 and 200 need changing with it.
- Opening the gift (60) or one goal (40 to 90) helps, but don't count on a child finding them.
- Don't raise mission pay instead: it speeds up everything after.

**Good:** no menu on the first visit, something breaks within seconds, few words of teaching, a present after the first mission whether won or not, SKIP from the first second.

**What could make people leave, biggest first [R]**

| Risk | Why | What we would do |
|---|---|---|
| **Steering on a phone** | Walls everywhere, small screen | Watch `Crashes`; steering speed, wall help |
| **38 seconds before flying** | Lovely the first time, long for a six-year-old | Count SKIP; if over half skip, cut the opening to 15 s |
| **Three missions, then again** | At minute 16 all three are done | Hard adds health and planes, little new. A new mission every 4 to 6 weeks, or one new thing per level |
| **Too dark** | Night in the toy shop and museum, small phone in daylight | Test outdoors on a cheap phone |
| **A stranger leaves** | Two seats turn into robots mid-boss | Already filled by robots; check it feels fair |
| **Battle for beginners** | Bought planes against Sprout | Keep it the second mode; watch wins by plane |
| **Loading** | The page may stay up to 25 s | Under 8 s on a mid-range phone |

**Share and invite:** the clip is Rexy waking up. INVITE never as a pop-up and no reward for sending; playing together already pays 10%.

## 9. Soft launch

Opt-in and small, in this order. Move on only when the gate is met.

| Stage | Who | Length | Gate |
|---|---|---|---|
| 0. Studio and private | Syed, his phone, one PC | until fixed | Steering feels good, changes 1 to 3 done, saves survive a rejoin |
| 1. Friends | 6 to 12 invited, a phone in at least half the hands | one evening: squads of three, then one full Battle | Teleports work, phone at 30 fps or more, most press NEXT MISSION unasked |
| 2. Public, quiet | 16+ only, no ads, nothing for sale | 1 to 2 weeks | 200+ first sessions; the table below out of red |
| 3. Small push | a small ad budget Syed sets; aim for the 100 qualified plays | 2 weeks | 7-day return known; Kids and Select review passed |
| 4. Open | all ages allowed by the rating; looks and VIP on after a week | | Numbers hold with younger players |

**Do not compare week 2 with stage 4:** the audience changes from 16+ to children. Treat stage 4 as a new test.

### Numbers and what each would make us change

Targets are **our starting guesses [R]**, not Roblox figures. Roblox compares a game with similar ones once it has 100+ players a day **[V17]**; then use those. Under about 200 first sessions a share can be off by 7 points either way.

| Number | Where | Green | Red | If red, change |
|---|---|---|---|---|
| Left in the first 60 s | Roblox, first play bounce **[V3]** | < 15% | > 25% | Load time, then the opening film |
| Finished one / pressed Fly | funnel | > 70% | < 50% | Steering, then Midnight's first two minutes |
| Second one / finished one | funnel | > 65% | < 50% | Results length, the next goal |
| Hit a plane, smashed something | `First`, with seconds | > 80% in minute 1 | < 65% | Aim help, a slower first target |
| First purchase | `First` buy, `Bought` | > 60%, before mission 3 | < 40% | The "YOU CAN BUY" card, prices |
| Missions won on Easy, first try | `OpEnd` | 75-90% | < 65% | That boss's health and turns |
| Where they fail | `OpEnd`, failed step | spread out | half at one step | That step |
| Length of a mission | `OpEnd` seconds | 180 to 260 | > 300 | Phases, not health |
| People per mission | `OpStart` | 1.5+ on average | nearly all 1 | Server fill, invite place |
| Missions in the first session | `SessionMatch` | 3+ on average | < 2 | Pace to the jet (section 8) |
| Wall crashes, first mission, phone | `Crashes` | < 8 | > 15 | Steering, wall help, camera |
| Battles ended by a fallen base | `MatchEnd` | 40-60% | < 25% or > 75% | Base health |
| Battles won per plane | `MatchResult` | 45-55% | > 60% | That plane's numbers |
| Next day return | Roblox retention | > 15% | < 8% | Second plane timing |
| 7-day return | Roblox retention | > 5% | < 2% | New content sooner |
| Frames, memory, crashes | Roblox performance, low-end phone | 30 fps+ | < 25 fps | Quality steps, map detail |
| Likes | store page | > 80% | < 65% | Read comments; fix the top complaint |
| Buyers (stage 4) | Roblox monetization | 1%+ | - | The looks and previews. Never pressure, never power |

**Stop and go back to private** if saves are lost, a purchase is not delivered, or a serious cheat spreads.

### The first week, day by day

| Day | Look at | Decide |
|---|---|---|
| 1 | Errors, lost saves, failed teleports, frame rate, left in the first 60 s | Stay open or go back to private |
| 2 | `First` and `Crashes` on phones | One change to steering or the first minute, not both |
| 3 | `OpEnd`: wins and failed steps per mission | The one step that stops most people |
| 4 | Finished one, second one, `Bought` | Results screen, prices |
| 5 | `OpStart` people, `SquadJoined` | Whether friends find each other |
| 6 | Watch five strangers play without helping. Ask: "What were you trying to do?" and "What was funny?" | Whether the goal is clear and the joke lands |
| 7 | Next day return, missions in the first session, comments | Go on, or another week |

Change one thing at a time and leave it for two days.

### Is the analytics good enough?

**Yes for stages 1 and 2.** The three gaps of 2026-12-28 are closed: `First` sends seconds, `Job` says whose it was, `MatchEnd` counts people. Two would still help: **SKIP pressed, by film**, and **TRY used, and whether the plane was bought later**.

`MatchEnd`, `Job`, `OpStart` and `OpStep` are sent once per server in one player's name: count them, never split them by device or age. Events arrive only from the published game, so check them in stage 1.

## Sources

- V1 [Kids and Select](https://create.roblox.com/docs/en-us/production/publishing/kids-and-select.md), and V2 for the 1,000 Robux figure
- V2 [Publish games and places](https://create.roblox.com/docs/production/publishing/publish-games-and-places)
- V3 [Discovery](https://create.roblox.com/docs/discovery.md), [Discovery FAQ](https://create.roblox.com/docs/en-us/discovery-faq.md)
- V4 [Icons](https://create.roblox.com/docs/production/promotion/game-icons), [Thumbnails](https://create.roblox.com/docs/production/publishing/thumbnails)
- V5 [Genres](https://create.roblox.com/docs/production/publishing/experience-genres)
- V6 [Content maturity](https://create.roblox.com/docs/production/promotion/content-maturity.md), [Ratings](https://en.help.roblox.com/hc/en-us/articles/8862768451604-Content-Maturity-Ratings)
- V7 [Paid random items](https://create.roblox.com/docs/en-us/production/monetization/paid-random-items.md)
- V8 [Advertising Standards](https://en.help.roblox.com/hc/en-us/articles/13722260778260-Advertising-Standards), [Community Standards](https://about.roblox.com/community-standards)
- V9 [Social media links](https://create.roblox.com/docs/production/promotion/social-media-links.md)
- V10 [In-game community prompts, Roblox staff post](https://devforum.roblox.com/t/prompt-players-to-join-communities-from-in-experience/4135599)
- V11 [Text filtering](https://create.roblox.com/docs/ui/text-filtering)
- V12 [Experience notifications](https://create.roblox.com/docs/production/promotion/experience-notifications)
- V13 [Private servers](https://create.roblox.com/docs/en-us/production/monetization/private-servers.md)
- V14 [Badges](https://create.roblox.com/docs/production/publishing/badges.md)
- V15 [Developer products](https://create.roblox.com/docs/en-us/production/monetization/developer-products.md), [Passes](https://create.roblox.com/docs/production/monetization/passes.md)
- V16 [Invite prompts](https://create.roblox.com/docs/production/promotion/invite-prompts)
- V17 [Analytics](https://create.roblox.com/docs/production/analytics.md)
- V18 [Funnel events](https://create.roblox.com/docs/production/analytics/funnel-events)
- V20 [Teleport between places](https://create.roblox.com/docs/projects/teleport) (search listing, page not opened)
- V19 [Smiley Company trademarks](https://trademark.justia.com/owners/the-smiley-company-sprl-2579936) (search listing, page not opened)
- Names: [Toybox Aces](https://store.steampowered.com/app/3373080), [House Fighters: Total Mess](https://rawg.io/games/house-fighters-total-mess), [Tiny Planes on Roblox](https://www.destructoid.com/tiny-planes-codes/), [Airfix Dogfighter](https://wikiwand.com/en/articles/Airfix_Dogfighter), [Hornby trademarks](https://trademark.justia.com/owners/hornby-hobbies-limited-49141), biscuit-named games such as [Biscuit Battle](https://manpreetdev.itch.io/biscuit-battle)
- Aircraft: [DH.88 Comet](https://www.wikipedia.com/wiki/DH.88_Comet). The Grumman Mallard is from general knowledge; no page was opened for it **[?]**
- Dashboard places for maximum players, API services and HTTP requests are from general knowledge **[?]**: labels may have moved
