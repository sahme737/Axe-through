# Where we stopped (2026-12-29, Syed paused the work)

**Why:** Syed found the cutscenes "very juvenile" and wants them bold and dramatic, like an action movie about revenge. The story part will probably be redone. Nothing gets built until he has answered on the new script below.

## State
- Game code f3390e7, all 51 test files pass. The four corrected jet pictures are in (ids in `assets/ids.json`).
- All jets, workshop, posters and icons are uploaded privately to his account and in the game. Asset Privacy is on there.
- Seen in Studio before the last round: all three missions won on High and Low without script errors, about 54 to 57 fps on his PC with integrated graphics.

## Not checked yet (changes of the last round)
- Seen in the build of f3390e7: five of five starts whole (the late-arrival case itself did not come up), orange clear on all four jets, tool wall visible.
- **To fix:** the bench lamp (0.8 in `HangarSet`) still burns the middle of the Talon's back, the Grizzly's inner wing and the Sprout's wings nearly white: go lower.
- Look again: Manta, Arrow and Grizzly had no panel lines about 3 s after swapping jets on the bench (pictures may still have been loading).
- Not seen yet: Looks page, bench on a phone, no writing on the wing undersides, the repainted patch on the Grizzly, the Manta's rear band in flight. The Grizzly's last picture (128009187948525) was still in Roblox's moderation.
- Film lamps at toystorm 11 and 17.5, rubberduck 8; bathroom spectator camera 1; hint beside the General's message on small phones.
- The tester's review of f485743..f3390e7 was stopped half way: run it again.
- The Grizzly's gun must be seen turning from a real button press.

## New script, waiting for Syed's yes (villain General Rook; squad mates Hatch and Maddox)
1. **Opening, The Ambush (30 s).** Caption "Sunday, 6:40 PM. The last quiet night." TOWER "All pilots, stand down. You earned it." TOWER "Contacts inbound. Dozens of them!" TOWER "They're in the house! SCRAMBLE!" HATCH "I'm hit! I'm going down!" MADDOX "Forget us! GO!" ROOK "Your squadron is finished." YOU "You took my team." YOU "Now I take everything."
2. **The Trail (8 s).** YOU "He left a trail. Big mistake." ROOK "Let them come."
3. **Operation Midnight (toy store).** YOU "Every one of his planes came from here." TOWER "That's a fortress. You'd need an army." ROOK "At dawn, we finish them!" YOU "He's not getting a dawn."
4. **Operation Deep Water (bathroom).** ROOK "Your pilot will come. They always do." HATCH "Then you should be scared." MADDOX "It's a trap! Turn back!" YOU "I don't leave my team behind."
5. **Operation Boneyard (museum).** TOWER "No fortress. No ship. Nowhere to run." ROOK "I built one army. I'll build another." ROOK "What... is that?" YOU "This is for my team." YOU "It ends tonight."
6. **Ending (12 s).** MADDOX "I told you to forget us." YOU "Never." ROOK "You think I gave the orders?" UNKNOWN VOICE "Rook has failed. Wake the others."

Each mission film ends on black with its title. Goes with it: Rook without biscuit badge, bathrobe and tea (dark officer's coat, lit from behind); darker attack, short slow motion when the window breaks, harder shake; no goldfish, receipt or duck-shark jokes; Rook's radio lines, flags and mission names in `Config/Ops`, `Config/Ui`, `Config/Goals`, the maps' signs and `GeneralModel`. Still bloodless: planes break, pilots parachute.

Places to change for the films: `src/shared/Config/Story.luau` (shots, words, limits of 6 words and 5 lines a film in `tests/story.luau`), `src/client/Story/*.luau`.
