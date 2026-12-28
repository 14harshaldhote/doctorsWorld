# Doctors World: development guide

Doctors World is an original low-poly 3D story game for iPhone and iPad, built
with [Godot 4.7](https://godotengine.org) in GDScript. Everything you see is
made in code: characters, furniture and buildings are faceted meshes built from
simple shapes, so there are no model or texture files to manage.

The story and full feature plan live in the plan document ("Doctors World v2
plan"). This file covers how to build, run and test the game.

## Stages

| Stage | What it adds | State |
| --- | --- | --- |
| 1. Avatar and lobby | Godot project, avatar creator, title and name screens, walkable lobby, CI | Done |
| 2. Intro story | Story engine (replies, trust, moods), talking animation and voices, graduation, job letter and first-morning cutscenes, Dr. Iyer's welcome, lobby conversations and banter | Done |
| 3. Training | Day 2 skills lab: six scored, explained practice tasks (scrub in, monitor, history, instruments, IV line, stitching), trainers, best scores, Day 1 to Day 2 | Done |
| 4. First operation | Day 3: Rohit's consent with his mother, scrubbing in, the time-out, instrument calls with Tom, incision, a complication called by Dr. Khan, the swab count, stitching, the talk with his family and Dr. Iyer's debrief; won, struggled or failed (Dr. Iyer takes over) | Done |
| 5. Hospital life | Days 4 to 8 on the surgical ward: five patient stories (Lakshmi, Kunal, Aarav, an unknown rider, Mr. Fernandes), examining patients and reading X-rays as new skills, the bed-shortage politics with Mr. Malhotra, an on-call night, Dr. Rao's review and promotion to Junior Resident; an automated run from a new game to promotion | Done |
| 6. Polish | Settings (music, effects and voice volume, text size, reduce motion, colour-blind-safe monitor, battery saver), music for each place and a promotion fanfare, interface sounds and monitor beeps, screen fades and animated cards, confetti, room for the iPhone notch and home bar, and merged meshes so older iPhones draw about half as much | Done |
| 7. Junior Resident | "Eight months later": Days 9 to 13 as a Junior Resident. The team walks into a real operating theatre and the department's seminar room. Three new operations: a cut hand in the minor theatre, a keyhole gallbladder (fill the belly with gas, read the camera) and a stuck hernia whose bowel you must judge. Each case is random within its difficulty (easy; hard, with hints that cost points; extreme, with stacked problems and no hints) and shaped by what you asked on the ward. Also a missed aneurysm, Dr. Sethi taking the credit at the department meeting, a VIP's mother against an emergency, and the review that makes a Senior Resident | Done |
| 8. Senior Resident | "A year later": Days 14 to 18 as a Senior Resident with an intern of your own (Dr. Zoya Qureshi). A new puzzle, checking her drug chart (`ChartTask`, `ChartView`), whose wrong lines can come from what you missed on the ward and carry into theatre. Two new operations: hip fixation with Dr. Bhatt (read the X-ray, aim a guide wire, measure, drill, plate) and an emergency laparotomy for a torn spleen (find the bleeding corner, save or remove the spleen, clamp clear of the pancreas). Also a son who wants to sign for his capable mother, a night in charge where your teaching decides when Zoya calls you, the M&M meeting, the budget vote and the review that makes a Surgeon | Done |
| 9. Surgeon | "Three months later": Days 19 to 23 as a Surgeon with a list and a team of your own. You pick the scrub nurse and the anaesthetist (`team_swap`), and each pick changes the operation: a tired nurse loses a swab in the count, a quick anaesthetist who wasn't told about her asthma meets a wheeze, waiting for the careful one makes the bowel worse. A new operation, an open belly for a blocked bowel (find where fat loops turn flat, read what an old swab has done, cut the scar band). Dr. Rao's 2004 swab and the choice to tell her, hide it or let him tell it. A new puzzle, triage at a bus crash (`TriageTask`, `TriageView`, START rules, borderline numbers on hard and extreme). Dr. Rao retires and the interview makes a Head of Department | Done |
| 10. Head of Department and the ending | "Six months later": Days 24 to 28 as Head of Department. A strike vote, Dr. Sameer Kapoor of CarePlus touring the ward, and Mrs. Sinha back from Dr. Sethi's day-case pilot with a bile leak: her history (the penicillin allergy) and a new keyhole operation (wash out, find the fresh trickle, read the leak: a slipped clip, a duct in the liver bed or a burn on the main duct, each with its own fix). Dr. Sethi's request to keep it quiet until the vote. A new puzzle, strike-day nurse cover (`RotaTask`, `RotaView`). The agency offer, the picket line, the board vote that makes you Chief of Medicine (`Ward.REVIEWS` 27), then the last day: your Head of Surgery, your own intern's first morning and Dr. Iyer and Grace telling you where everyone ended up | Done |
| 11. Chief's days, for ever | Day 29 onwards, generated by `ChiefDays` (story in `story/chief.json`, written by `tools/chief_story.py`). Days 29 to 35 are the casebook: one patient a day, mostly people met before (Mrs. Banerjee, Mr. Malhotra's son Dev, Tom, Salim from the crash, Mrs. Mehra, a CarePlus day case, Sister Grace), each a history plus one of the story's operations with the patient swapped in (`Procedures.for_patient`). Every day has a hard call that moves the hospital's standing (`Standing`: staff, money, public trust), which feeds the morning's news, theatre pressure and a board report every fifth day. From Day 36 the days never end: a fresh staffing rota or highway crash from bigger seeded pools, a teaching case in the simulator, a recurring call (never the same two days running, with three variants each). Every ten days is a new tier: harder theatre (`OperationTask` `intensity`), no easy puzzles, more rota-and-crash days, a stricter board and a little ground lost each morning. Milestone days at 50, 75, 100 and every 50th. Every day of the career, Day 1 included, ends on a card (`StoryOverlay.end_card`, `DayHooks`) with the winning run, the next goal and a line about tomorrow; tap to go on. Cases lean harder as the career goes on and after a run of wins, gentler after a lost patient (`DayHooks.weights_for`) | Done |
| 12. No two weeks the same | More variety for the endless days, all in `ChiefDays`. Fourteen recurring hard calls (`ROUNDS_CALLS`, three openings each by `rounds_a/b/c`); none comes back within `CALL_GAP` days, worked out once per doctor and cached (`call_for` and `sim_for` are loops, not recursion, so Day 5000 is as cheap as Day 50). From Day 43 each week (`week`, `event_for`) is ordinary or an event from `EVENTS`: the rains (crashes every other day, more busy days), festival week (a new crash, `festival_triage`) or an outbreak (a new rota full of the stomach bug, `outbreak_rota`, every day). The first four weeks bring all three events and one ordinary week; after that each four is a seeded shuffle, never the same twice running. An event changes the puzzle's case, its talks and page, the day card's heading, the teaser the evening before, the morning news (`event_*` flags) and the day's last line, and costs a point a morning from its own meter. Eight walk-in patients (`CASEBOOK` entries with `walkin: true`) come on Day 37 and every fourth day after, in an order seeded by the doctor's name; each is a history and an operation at the day's difficulties, and joins the simulator's cases after their day. The board's wrong-age note now names the casebook patient. Story in `tools/chief_story.py`; the new cases and histories are in `story/cases.json` | Done |
| 13. Reminders, privacy and thanks | Reminders on the phone to bring the player back (`Reminders`, `ReminderBackend`, `ReminderAsk`): a page about the day waiting (the story day, the casebook patient, a walk-in, a hard week starting, a milestone, the board report or the day's hard call), then a run to save or a slipping number, then two gentle nudges, then silence. One a day at the hour the player usually plays (kept between 10:00 and 20:00), none after a week away, and every launch and save replaces the plan. Off until the player says yes: the game asks after Day 1 and once more after the first review (`Reminders.should_ask`), the phone then asks for permission, and Settings has an on/off row. The iOS side is `addons/dw_reminders` (see Reminders below). Settings > About opens the privacy policy and the acknowledgements (`AboutTexts`, `ReaderPanel`): thanks, every part of Godot with its copyright holders, and every licence text. The policy is also in [docs/PRIVACY.md](PRIVACY.md) for the App Store | Done |
| 14. Training through the career, and fewer ways to get stuck | A drill between every day from the end of Day 3 to the start of Day 28 (`Drills`, `DrillCard`, `SkillsLab` with a `drill` station): the save moves to the next morning as soon as a day ends, with `Drills.FLAG` set, and `Main.show_hospital` opens the skills lab for one station (monitor, IV line, stitching, instruments, scrubbing in, in turn) before the day. A card shows a true story (`TrainingFacts`, six per station) and the XP on offer; the first score pays `Drills.xp` (for turning up, each star and a new best, times 1 + half the rank) and clears the flag; Skip goes straight on. Every Day 2 score card ends with a story too (`TrainingView.fact`). Fixes from a playthrough audit: a day started again after the game closed halfway goes back to that morning (`PlayerProfile.begin_day`, the `morning` snapshot in the save), so a review can no longer promote twice and XP can't be earned twice; the ward's and theatre's place to go counts from a tap on its bed or person or the floor beside it, or from walking up to it, and its tag is pinned to the screen's edge with an arrow when the place is off screen or under a panel (`LobbyHud.set_tag(..., pin)`, `tag_hit`) | Done |
| 15. Turning up pays, new patients, a card that talks | XP for opening the game on a new real-world day (`DailyReward`: 10 XP, plus 5 for each day in a row up to a week, times 1 + half the rank; `PlayerProfile.last_played` and the counter `day_streak`), on a `WelcomeCard` over the day's screen, which waits for it. The XP goes into the morning snapshot too, so a day that starts over keeps it. The history station joins the drills (`Drills.ORDER` has six stations) with a practice patient each time it comes round (`Drills.HISTORY_CASES`, four new cases in `story/cases.json`, all acted by Dr. Iyer). The trainer reads the drill card aloud: the opener, then the true story (`DrillCard._read_aloud`); the facts and openers moved to `story/facts.json` so `tools/make_voices.py` records them (`fact_lines()`) | Done |
| 16. Nobody walks through anybody, voices that sound like people | One walking system for everyone (`Crowd`): every walk plans its way round furniture and round anyone standing still (`WalkArea.find_path` with people), steps aside or waits for anyone in the way on every frame, ends beside someone instead of inside them, and gets up off a bed or out of furniture before it sets off. The stitch trainer's spot moved out of the lab wall. `test_crowd.gd` plays the first days and two ward weeks frame by frame and fails on any overlap. Story lines are acted: each sentence is made on its own with its own pace and pitch and put back together with small pauses, gently shaped by the line's mood (`MOODS` in `tools/make_voices.py`). The first two weeks of dialogue were rewritten to sound spoken | Done |
| 17. The career map, a rival and letters | The Career button (it replaced the Casebook corner button) opens `CareerMap` over the paused game: every rank as a stop (`Career.STOPS`: done, here with the goals for the next stop, or locked with a teaser), the roads a Senior Resident will choose between (only Surgery open), the never-ending days, and the race with Dr. Varun Khanna (`Rival`). Letters from patients (`Letters`, `story/letters.json`) arrive as their day ends, the first letter in a slot whose condition holds; the Letters page is a wall of every slot, sealed, empty or arrived, and reading one marks it read. The end-of-day card adds a line about the race and one about the post. The ward, theatre, skills lab and lobby now stop their clocks while any menu is open | Done |
| 18. Crises | Eight hospital crises played as puzzles (`CrisisTask`, `CrisisView`, built by `Crises` in game/training/crises.gd): a power cut in theatre, two patients with the same name, an angry family after a death, the family's blood donors, an insurance form, a snakebite, dengue triage with two units of platelets, and an inspection in thirty minutes. Each is rolled from a seed at easy, hard or extreme. They come on Days 10, 14, 15, 16, 17, 20, 24 and 26 (the beat before each day's last), then every third Chief's day from Day 36 in a seeded order. The coach's lines are in `story/crisis_lines.json`, the talks before and after in `story/crises.json` | Done |
| 19. Daily hooks | On the career map's Today page: the 60-second case (`DailyCase`, six quick emergencies in `QuickCases`, one a day, the same for everyone, played with `CrisisTask` against one minute), the weekly mystery (`WeeklyMystery`, `story/mysteries.json`, one clue a weekday and one guess a week), and 20 badges on the Badges page (`Badges`) | Done |
| 20. Tighter start | Six more quick cases (asthma, fits and eclampsia, head injury, poisoning, sepsis, heat), eight more mysteries, four more badges; Day 2 needs four stations (`SkillsLab.NEEDED`), not six; filler trimmed from the longest speeches; quick cases as story beats on Days 21, 23 and 27; a two-card cold open; the Today page from meeting Dr. Iyer on Day 1; Varun's first message on Day 1's card | Done |
| 21. Lines that sound like people, and a share card | junior, senior, surgeon, hod and the Chief's days (`tools/chief_story.py`, which writes `story/chief.json`: edit the script, never the JSON) rewritten in a spoken voice, about 1,300 lines; the young characters (Zoya, Ira Saxena, Dev, Arif, Ananya) talk Gen Z and the seniors get more sarcastic; the 60-second case can be shared (`Share`: a wa.me link plus the clipboard, swappable `Share.opener` / `Share.copier` for tests; `DailyCase.share_text` from the counters `daily_case_marks`, `daily_case_seconds`, `daily_case_slow`; case numbers from `DailyCase.FIRST_DATE`); screenshots 167-169. 1.11.1: no emoji anywhere in the game (the share card's marks are words, `DailyCase.MARK_WORDS`), checked by `test_nothing_in_the_game_uses_emoji` | Done |
| 22. Casualty and the clock | `game/shift/`: `ShiftSim` (arrivals by the hour, four cubicles, six seats, worse/crash/leave, tests coming back), `ShiftDay` (load by day and tier, the career's `hospital_seed`), `ShiftPatient`, `Conditions` (`story/conditions.json`), `NameMaker`, `PatientLook`, `ShiftBot`; `CasualtyRoom` behind the ward's door, `PatientPanel` (the card); the free clock (`Ward.CLOCK_RATE`), late beats, the `sign_off` beat; sealed saves (`SaveStore` v3: HMAC over the body, `.install` secret, three backups, `save.tampered.json`), `ClockGuard` on the daily XP, case and mystery, check codes on shared results (`DailyCase.check_code`, `check_shared`), `FrameBudget`; the macOS preset and CI job; screenshots 170-174 | Done |
| 23. The doctor's phone | `PhonePanel` over the game (Phone button, a swipe up from the bottom, P on a Mac; the clock keeps running, 30 fps while it's up): Chats with two-reply answers, Calls (`ring`, answer, decline, rang out; lines spoken in the caller's voice, the doctor's replies only shown), Lab results (the story's reports and casualty's live ones), the Pager (today's pages), the Feed and Photos (`PhotoCard`, pictures drawn in code). `PhoneBook` reads `story/phone.json` (contacts, 144 messages, calls, posts, photos, reports, each on a day and time with a story condition) and keeps what was read, answered and picked up in `profile.phone`, checked on load (`PhoneBook.clean`). `PhoneWriter` writes the game's own: Varun's reels, the family's evenings (gentler after a death), the batch group on the race, the hospital page and the paper after Day 28, and a thank-you from someone casualty sent home. New messages show as a banner and a number on the Phone button; the end-of-day card says who is about to text. Screenshots 175-182 | Done |
| 24. Patients that never run out | `story/conditions.json` grows to 57 illnesses common in India (each with a `weight`, the `from_day` it opens on, a family's `plain` words, optional `jobs`, `with`, `told_by` a parent or colleague, and a `late` stage); `story/patients.json` holds the parts (`PatientParts`): ten patient voices (`PatientVoices`), twelve tempers, jobs, who comes with them, the mixes and twists (`extras`), the invented outbreak (`Outbreak`) and coming back (`returns`); `PatientMaker` builds each case from one seed; returning patients from `profile.patients` (`ShiftDay.remember`, `past`, `clean_patients`); answers read aloud from clips joined sentence by sentence (`VoiceBank.sentences`); four more communities in `NameMaker`; the card shows who they are, what's known and who answers; toasts sit beside the card; screenshots 183-187 | Done |
| 25. Mistakes and deaths | `story/mistakes.json` read by `Fates` (game/shift/fates.gd): the chances, whose fault a death is (`Fates.FAULTS`), the conditions that can come in beyond saving, the lab's critical calls and wrong results, the read-back, the forgotten bed, the family's lines and Iyer's M&M messages. `ShiftSim` rolls them from its own `fate` stream (`plan_fates`, `_harm`, `_die`, `_result_back`, `repeat_test`, `treat_alert`, `answer_readback`, `_hold_over`); the card gets the lab's call and the read-back (`PatientPanel`); a death opens the relatives' room (`FamilyCard`) for a patient the doctor saw, and every death goes on the wall (`profile.wall`, `WallPanel`, the "The wall" tag by the desk). Day 5 loses Mrs. Saroja Raman whatever is done (`saroja_round`, `saroja_son`, `saroja_wall`). The phone gets Maps (`HospitalMap`). Screenshots 188-193 | Done |
| 26. The director and feelings | A pacing director (`Director`, `story/feelings.json`) that keeps a tension number for the shift and gives it breathers, emotional and silly moments, lifts that remember the doctor's choices, colleagues' asks (`Lives`), three sarcastic songs and the phone's radio, and the goat. See The director and feelings below. Screenshots 194-199 | Done |
| 27. Life outside the wards | An evening after every ward day from Day 4 (`Evening`, `story/life.json`, `Life`): chai in the canteen, the hostel room, a video call home, eating, studying, scrolling, bed; sleep and hunger reach the next day's theatre (`OperationTask.tremor`); Mum texts after days without a call and then walks onto Ward 4; five parties with a game each (`game/ui/games/`: carrom, antakshari, dance-off, speech) and the pager going off; Varun in person, voiced. See Evenings and parties below. Screenshots 200-215 | Done |
| 28. Speed | Characters nobody can see skip their posing (`AvatarRig._on_screen`, joints looked up once per build) and breathe and blink on their own beat; the voice list is read on a background thread at boot (`VoiceBank.warm`); the phone's messages are rebuilt only when something they are made from changes (`PhoneBook._state_key`); Space or Return moves a talk on (`ui_accept`) and 1 to 9 pick a reply (the `reply_1` to `reply_9` actions; the game reads no raw keys); the casualty toast refits when a Mac window is resized; `tools/profile.gd` and `tools/soak.gd`. See Performance below | Done |

The earlier SwiftUI and SpriteKit prototype is kept on the git branch
`swift-prototype`.

## Run it on your computer

1. Install Godot 4.7.2 (standard build, not .NET) from
   [godotengine.org/download](https://godotengine.org/download).
2. Open Godot, choose **Import**, and pick `project.godot` in this folder.
3. Press **Play** (F5, or Cmd+B on a Mac).

Controls on a computer: click the floor to walk and click a person to talk
(in the lobby and the skills lab WASD and the arrow keys walk too). In a
conversation, Space or Return does what a click does and 1 to 9 pick a reply.
P brings the phone up and puts it away; Esc puts it away, closes the
settings or the career map, or pauses. On a phone or tablet: tap, and swipe up from the bottom of the screen for the
phone.

## Run it on a Mac

Every push to `main` builds a Mac app in CI (the **DoctorsWorld-mac**
artifact on the run's page): one app for Intel and Apple silicon, ad-hoc
signed, because there is no paid Apple Developer account to sign it
properly. To open it:

1. Download the artifact, unzip it (twice: GitHub zips the zip), and drag
   **Doctors World.app** into Applications.
2. Double-click it. macOS says it can't check the developer; click **Done**.
3. Open **System Settings > Privacy & Security**, scroll down to the line
   about Doctors World and click **Open Anyway**, then confirm.

After that it opens like any other app. To build it yourself instead: in
Godot, **Project > Export**, pick the **macOS** preset and click
**Export Project** (Godot's 4.7.2 export templates must be installed).
The Mac App Store would need the paid account; the game doesn't use it.
The save lives in `~/Library/Application Support/Godot/app_userdata/Doctors World/`.

## Run it on your iPhone or iPad

You need a Mac with Xcode 26 or newer, because Godot 4.7's iOS library is
built with the iOS 26 SDK. There is no simulator build (Godot's simulator
library is Intel only), so run it on a real iPhone or iPad.

1. In Godot, open **Editor > Manage Export Templates** and download the
   templates for 4.7.2.
2. Open **Project > Export**, pick the **iOS** preset, and set
   **App Store Team ID** to your Apple team ID (Xcode shows it under
   Settings > Accounts; a free Apple ID works). Change the bundle identifier
   `com.harshaldhote.doctorsworld` if Xcode says it is taken.
3. Click **Export Project**. The preset writes an Xcode project into
   `build/ios/`.
4. Open `build/ios/DoctorsWorld.xcodeproj`, choose your team under
   **Signing & Capabilities**, plug in the device and press Run.
5. The first time, turn on **Developer Mode** on the device (Settings >
   Privacy & Security), and trust your developer profile under Settings >
   General > VPN & Device Management.

Export again after every update, and let it replace the old `build/ios/`:
nothing in there needs editing by hand. Godot 4.7.2's iOS library calls two
functions it doesn't have ("Undefined symbol: _SDL_IsIPad" and
`_SDL_IsAppleTV`), so `addons/dw_ios_link` adds them to every export, and the
preset has the microphone and photo sentences that Apple wants even from a
game that uses neither. Warnings about `AudioUnit`, `CoreAudioTypes`,
`UIUtilities` or `SwiftUICore` can be ignored.

With a free Apple ID the installed app expires after 7 days; run it from Xcode
again to renew. The paid Apple Developer Program would remove that limit and
enable TestFlight; the game doesn't use it for now.

### Testers' phones, without a paid account

A free Apple ID installs on other people's phones the same way: plug the
tester's iPhone into the Mac, pick it as the run destination in Xcode and
press Run. The first time, the phone needs Developer Mode on and the profile
trusted (step 5 above), and the tester must unlock it while Xcode installs.
Apple limits a free ID to a few devices and a few apps a week, and each
install stops opening after 7 days, so plan to plug the phones in again
weekly. Settings on the phone are kept between installs; the save file is
too, unless the app is deleted. Nothing is uploaded anywhere: there is no
server, so a tester's save stays on their phone.

For a long test on an older iPhone, turn on Settings > Graphics > Battery
saver (phones before the iPhone 11 start on it) and watch for warmth and
battery drain during a full ward day; the engine can't read the phone's
heat, so that check is done by hand.

## Run it on an Android phone

The "Android" export makes one APK for every phone with Android 7 or later
(64-bit and old 32-bit ones). It is about half a gigabyte, nearly all voices.

1. In Godot, **Editor > Manage Export Templates**, download the templates for
   4.7.2. In **Editor > Editor Settings > Export > Android**, set the paths of
   Java 17 or later and of the Android SDK (Android Studio installs both).
2. Make a signing key once, keep it outside this folder and keep a copy.
   Android only updates an app that is signed with the same key; a build with
   another key has to be uninstalled first, and the save goes with it.

   ```sh
   keytool -genkeypair -keystore ~/doctorsworld.keystore -alias doctorsworld \
     -keyalg RSA -keysize 4096 -validity 10000 -dname "CN=Doctors World"
   ```
3. Build, with the key in the environment and never in the project:

   ```sh
   export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=~/doctorsworld.keystore
   export GODOT_ANDROID_KEYSTORE_RELEASE_USER=doctorsworld
   export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=...
   mkdir -p build/android
   godot --headless --path . --install-android-build-template \
     --export-release "Android" build/android/DoctorsWorld.apk
   ```

   Godot copies its own Android project into `android/` (never in git) and
   builds it with Gradle, which fetches what it needs the first time.

It is the same game as on an iPhone. What only the phone itself can do is in
`addons/dw_android`, in plain Java, added to the build by its export step:

- `Sight.java` and `Page.java` run Google's room finder (ARCore) and write
  every camera picture, the phone's place, the room and the light into the
  same file as `table_ios.cpp`, byte for byte (`TableLink` reads both).
- `Things.java` finds what stands in front of the ward. It is `things.cpp`
  over again; `tests/android` compares the two.
- `Finder.java` notices people, cats and dogs (`people.tflite`, run with
  LiteRT), as Vision does on an iPhone.
- `Reminders.java` and `Reminder.java` are the reminders, also after the
  phone was switched off.
- `Buzz.java` is what the hand feels: clicks where the phone has them, its
  plain motor everywhere else.

The game's side of all this is `PhoneSide`: the same words go to an iPhone
through environment variables and to an Android phone through a plugin. Phones
that ARCore doesn't know, and those that say no to the camera, get the drawn
rooms. The back button closes what is open, goes one screen back or pauses,
and only leaves the game from the first screen (`Main.go_back`). A phone with
less than about 6 GB of memory starts on Battery saver.

`tests/ios/phone_tour.gd` (below) plays the camera scenes on an Android phone
as well, or on Android's pretend phone with its pretend room
(`-camera-back virtualscene`, and Google's ARCore for the emulator).

Raise `version/code` with every build that testers get, together with the
iOS and Mac build numbers (`tests/unit/test_about.gd` checks they agree).

## Project layout

```
project.godot           Project settings (landscape, 1688x780 canvas, Compatibility renderer)
export_presets.cfg      iOS (Xcode project only, so CI needs no signing), Mac and Android
game/main.gd            Screen flow: title, name, look, opening, Day 1 lobby, Day 2 skills lab,
                        Day 3 theatre, the ward from Day 4; loading and saving
game/core/              Rules with no visuals: profile (best training scores, the rank
                        held), avatar look, XP curve, ranks, saves, seeded random numbers,
                        walkable floor and paths, patient vitals, GameSettings
game/avatar/            LowPoly mesh helpers, AvatarRig (the jointed, animated
                        character with gestures, gaze and lip movement), Props
                        (things people hold),
                        StaticBatch (merges meshes that never change)
game/audio/             Sound effects, synthesised in code,
                        Music (crossfading tracks, the fanfare, ducking) and
                        Speech (plays the recorded lines, and nothing else)
game/ui/                UiKit (colours, fonts, buttons, text size, safe area,
                        animations), title, name and avatar creator screens,
                        settings, lobby HUD, conversation screen, story overlay
                        (fades, title cards, the letter, confetti), icons, the
                        patient monitor and the instrument ring (reused in
                        operations)
game/ui/training/       One screen per training task, on a shared TrainingView
                        (instructions, coaching, score card), including ExamView
                        (spots on the patient) and ScanView with XrayFilm
game/ui/surgery/        OperationView: the operation screen (monitor, team meter,
                        instrument ring, time-out board, decisions, score card)
game/training/          The training tasks' rules and scoring (no visuals), the
                        instruments, ExamTask (examining a patient) and ScanTask
                        (reading an X-ray)
game/training/stations/ The six stations in 3D: sink, monitor bed, history chair,
                        instrument trolley, practice arm, suture pad
game/surgery/           Procedures (every operation as data), OperationTask (plays
                        any of them: time-out, calls, traced, held and filled
                        actions, decisions, complications, the count, difficulty,
                        hints, scoring) and OperatingTable (the table, the wound,
                        the keyhole view and the first-person hands in 3D)
game/story/             StoryBook (loads story files), StoryRunner (steps,
                        replies, trust), StoryPlayer (puts a story on stage),
                        Opening and its sets (graduation hall, home, morning)
game/world/             StageLighting, the hospital front, the Day 1 lobby, the Day 2
                        skills lab, the Day 3 ward and Theatre 2, and Ward (Days 4 to
                        8 and after) with WardBed and Lightbox; WardStory (Days 9
                        to 13 as data), TheatreSet (the operating room the ward's
                        team walks into) and SeminarRoom (meetings and reviews)
story/                  The words: cast, opening, Day 1 conversations, banter, training
                        conversations, patient cases (cases.json), the theatre day
                        (theatre.json), the ward days (ward.json), the Junior
                        Resident's days (junior.json), the Senior
                        Resident's (senior.json) and the Surgeon's
                        (surgeon.json), and the Head of Department's
                        days and the ending (hod.json)
assets/fonts/           Fredoka and Nunito (SIL Open Font License)
assets/music/           The music, made by tools/make_music.py
assets/voices/          Recorded voices, made by tools/make_voices.py (Chatterbox Turbo, MIT)
tests/                  The test runner and unit tests
tools/                  What plays the game by itself for the tests (Autoplay,
                        AutoPlayer, ShiftBot), the screenshot tool used by CI,
                        the checks, the music, voice and icon makers. Neither
                        tests/ nor tools/ goes into the app
```

## Writing story

Conversations and cutscenes are JSON files in `story/`, one per chapter. A
conversation is a list of steps:

```json
{"say": "iyer", "text": "{called}? You're late.", "mood": "focused", "gesture": "fold_arms"}
{"choose": [{"tone": "Be honest", "text": "...", "trust": {"iyer": 5}, "flag": "honest_with_iyer"}]}
{"do": "walk", "who": "you", "to": "entrance"}
{"if": "asked_nair_wait", "then": [...], "else": [...]}
```

A reply with `"if": "flag"` is only offered while the flag is set (`"!flag"`
for unset), and `"again": true` brings the same choice back after it, which
makes question lists ("Ask Rohit", "Allergies"...) that end with a reply that
moves on. Every choice needs at least one reply without `if` or `again`.

`{name}`, `{first}`, `{last}`, `{called}` and `{title}` fill in the player's
name. The full list of keys is at the top of `game/story/story_runner.gd`, and
`tests/unit/test_story.gd` checks every file against the cast, the gestures
and the actions each scene knows, so a typo fails the build. The export preset
includes `story/*.json`, and CI checks the exported game carries them.

**Nobody says it twice.** A line heard on an earlier day of the career is
skipped (`PlayerProfile.said`: a short key per line's words, as written, and
the day it was first said; the same words from someone else count as heard,
and a wordless beat such as `"..."` never does; it isn't in the morning
snapshot, because a day that starts over only skips lines from earlier days
anyway). A line marked
`"again": true` is said every time: keep that for an instruction a repeated
task can't do without. Scenes that come round often (the Chief's mornings,
the simulator, rotas, crashes, the board report) use pools:

```json
{"one_of": [[{"say": "iyer", "text": "First visit."}], [{"say": "iyer", "text": "Second visit."}]]}
```

plays the first variant whose opening line hasn't been heard, and nothing
once all of them have, or its `"else"` steps if it has them. A choice must
never come on screen with nothing said before it, so a talk that comes round
for ever (a hard call, the board's report) ends its pools with a short
call-out that may repeat, like an instruction: a pool's `"else"`, or a
`{"quiet": [...]}` step just before the choice, which plays only when
nobody has said anything yet in this talk. Their lines carry `"again": true`
(the validator insists), and neither counts as news.
`StoryRunner.has_news(profile, steps)` says whether a talk would say anything
new anywhere, and `StoryRunner.opens_with_news` whether it says something
new before its first choice (a reply branch the player may never pick
doesn't count): the evening uses the second so a colleague with no new chat
to open on isn't offered over chai, a call home that has been had isn't had
again (the last resort is a text card, `quiet_call` in `story/life.json`),
Mum only walks onto the ward while her visit is new, and Mani waves instead
of repeating a hello. `tests/unit/test_no_bare_choice.gd` plays every hard
call six times and the board report ten times and checks a line comes
before each choice. The Chief's generated hard calls
each come once before any comes back. Outside the runner the same rule
holds: a replayed hospital crisis (`story/crisis_lines.json`) tells its
brief, right answers and endings afresh (`key~2`, `key~3`, then the
crisis's `brief_again` lines) and then falls back on the coach's short
call-outs under `_again` (`Crises.line`); each skills-lab drill has its own
opener (`story/facts.json` `openers`, one per drill a trainer runs); a
feelings moment comes once a career; the Chief's rota and crash puzzles
tell their briefs and endings the same way (`"extreme~2"` in
`story/cases.json`, then the case's `again` call-outs, `TriageTask.told`
and `RotaTask.told`); an Antakshari jibe heard at one party
is never used at another (silence beats a repeat); and the simulator's end
lines (`ChiefDays.SIM_WON` and friends) are said in turn, ending on a short
call-out (`OperationTask.told`). Game call-outs (instrument names, counts,
operation steps, triage readings, rota rows, the daily case's coach, a
wrong answer's explanation) are the game's controls, not story, and do
repeat; so do songs, as songs do. `tests/unit/test_no_repeat.gd`,
`test_crises.gd` and `test_drills.gd` hold the rules.

**After hours** (from Day 9). `story/nights.json` and
`story/after_hours.json` are written once with stand-ins (`flirt`, `mate`,
`spouse`, `rep`, `junior`, `rad`) and `{tokens}` that change with the
doctor's gender (asked once on the name screen, `PlayerProfile.gender`).
`AfterHours.resolve()` turns them into real cast ids and finished lines
before anything plays, so the runner, the voices and the phone never see a
stand-in; a step with `"side": "man"` or `"woman"` is kept on that side only.
`nights.json` says where each talk plays (ward beats, evenings, the phone)
and lists the endless scenes from Day 30: one every five to eight days
(seeded), the first in the list whose `if` holds and whose `after` scenes
are `days` old, each once. Intimacy is never shown: a card says what
happened. `tests/unit/test_after_hours.gd` checks both sides are whole.

Patient cases live in `story/cases.json`. A history case (the default
`kind`) has the patient, who plays them, how many questions you get, and each
question with its answer, the fact it adds to the notes, its weight (`key`,
`useful` or `none`) and, for key questions, why it matters. An `exam` case has
spots on the patient's body (`"at": [joint, x, y, z]`, a point in that joint's
own space, so the buttons follow them as they breathe), each with a finding,
a weight, and `gentle`, `sore` or `"act": "pressure"` where it matters, plus
the diagnoses to choose from. A `scan` case names the object really on the
film and the answers.

## The ward

`game/world/ward.gd` runs Days 4 to 8, and an ordinary day after that. Each
day in `Ward.DAYS` is a list of beats: a conversation (`talk`), a place to
walk to (`go`: a bed, the trolley, the desk or the X-ray viewer), tasks with a
case (`tasks`), the conversation after them (`after`), a pager line (`page`)
and a time card (`card`). A beat with `if` only runs when the flag is set, so
the rider leads to Mr. Salim's morning only if he was treated on the ward.
Where people stand for each beat is set in `_stage_day` and `_stage_beat`.

Ward conversations can use the actions `arrive` (walk in from the door to a
place), `leave`, `put` (place someone at once), `card` (a time card) and
`page` (a pager line). A place is a bed id with a mark, such as
`trolley:head`, `bed2:sit` or `bed6:other`, or the desk and the family
corner.

Rank is no longer worked out from XP. XP sets the level, and the rank only
rises when someone promotes you (`PlayerProfile.promote()`), which Dr. Rao
does at the reviews on Day 8, Day 13 and Day 18, and the board does at the
interview on Day 23 and the vote on Day 27 (`Ward.REVIEWS`).

From Day 9 the days come from `game/world/ward_story.gd`, so new chapters
are data, not code. `WardStory.DAYS` uses the same beats plus:

- `where: "seminar"` for a beat in the seminar room, with a `slide`;
- `at` to move the clock on, and `card` before a conversation;
- `put`, `put_talked`, `put_back` and `put_end` to place people as the beat
  starts, after the first conversation, back from theatre and at the end
  (`["mehra", "side:sit", "!mehra_home"]`: a condition is optional);
- a task `["operate", "hernia"]`, which walks the `team` (lead, scrub nurse,
  anaesthetist) into theatre for a `brief`, then plays the operation.
  `op_flags` hands the team what the doctor found on the ward
  (`{"ate_known": "raju_history_meal"}`), and `levels` lists the
  difficulties the case can be: one is picked from a seed made of the
  career, the day and the case, so it stays the same until the day is
  played again;
- a task `["chart", "gomes_chart"]` for a drug chart, with `chart_force`
  deciding lines from flags (`{"warfarin": "!gomes_history_medicines"}`:
  the warfarin line is wrong if nobody asked about her tablets);
- `team_swap` to put the doctor's own picks into the team
  (`[[1, "neha", "team_neha"]]`: Neha scrubs if `team_neha` is set). The
  operation names whoever is there (`scrub_name()`, `anaesthetist_name()`);
- a task `["triage", "bus_triage"]` for sorting casualties at a crash;
- a task `["rota", "strike_rota"]` for strike-day nurse cover, with a
  `coach` (who stands with you at the desk);
- `card` together with `go`: the time card plays, then the doctor walks to
  the place and the beat's conversation starts there (the last evening at
  the X-ray viewer). A talk at the X-ray viewer turns both people to each
  other and uses its own camera, since the viewer stands by the end wall.

`WardStory.NIGHTS` lists days that are night shifts, and a cast entry's
`later_roles` changes the role shown from a day on (Dr. Sethi becomes a
consultant on Day 14). A drug chart sets `<case>_done`, `<case>_right` and
`<case>_missed_<line>` for each wrong line left on it.

After an operation the ward sets `op_<patient>_done`, `op_<patient>_won`
(or `struggled`, `failed`) and one flag per thing that happened
(`op_raju_chose_warm`, `op_farida_gas`), so later conversations remember it.
Conditions in WardStory may join flags with `&` and `|`. `TIME_JUMPS` puts a
card such as "Eight months later" before a day, and `STAGING`, `DAY_LINES`,
`END_LINES`, `DAY_FLAGS` and `DAY_CASES` hold the rest of each day. Story
conversations for these days are in a chapter listed in `WardStory.CHAPTERS`.

## Operations

`game/surgery/procedures.gd` holds the appendix, the wound, the gallbladder,
the hernia, the hip, the spleen, the blocked bowel and the bile leak as data. Each has steps (what Tom hands over, what the doctor
does), a time-out board, a pool of complications and, for some, insides that
vary (`variants`: the hernia's bowel is pink, dusky or dead). A step id must
never match a complication id; a test checks it.

Difficulty changes the same operation. On **easy** the board is right, the
insides are the gentlest, a hint shows by itself under each step and
problems hurt the patient slowly. On **hard**
the board may be wrong, the insides are a coin toss, and the doctor can ask
the lead surgeon for a hint at 5 points each. On **extreme** the board is
wrong, the insides are the worst, a second problem lands on top of the first,
the patient worsens faster and there are no hints. A case is laid out from a
seed, so the same seed gives the same case. `unknown_brings` ties a
complication to something the team wasn't told (`{"warfarin_known":
"bleeding"}`), and `view_centre` moves the close-up camera so the work sits
between the screen's panels.

A step can change with an earlier decision: `tool_after`, `call_after`,
`hit_after`, `hint_after`, `instruction_after` and `start_after` map a
decision's option to what that step uses instead (`"tool_after": {"drain":
"forceps"}`: if the doctor chose to drain the bile leak, the next step is done
with forceps, not the clip applier). `OperationTask._by_choice()` reads them.
The bile leak picks its variant (`stump`, `bed` or `duct`) while the case is
laid out, so the place to tap and what the camera shows agree with it.

## Drug charts

`ChartTask` (in `game/training/`) reads a `"kind": "chart"` case from
`story/cases.json`: the patient card, and lines that each have a right and
a wrong version (`"subtle": true` for the harder ones). The seed and the
difficulty pick which lines are wrong: two plain ones on easy, plus one
subtle on hard and two on extreme. Flag a line with a reason and the intern
agrees, half agrees (right line, wrong reason) or explains why it was right.
Hints come from Dr. Iyer (5 points each on hard, none on extreme).

## Triage

`TriageTask` reads a `"kind": "triage"` case: a place, the nurse who runs
the line (`actor`), what she says as each tag is given, and casualty
templates. Each template says whether they walk, breathe, breathe once the
airway is opened, and the ranges for breaths a minute (`rate`) and nail bed
refill (`refill`) on each difficulty, so hard and extreme can put a number
right on the line (30 breaths is yellow, 31 is red). The seed picks six,
eight or ten of them, always with a red, a yellow and a green. The START
rules decide the true tag (`start_tag`) and which checks it takes to know
(`needed_checks`): a check past that wastes time, and a right tag without
its deciding check counts as a guess. Tagging someone red as yellow or green
is under-triage, and the ward sets `<case>_under` and `<case>_under_<id>`.
Easy shows the rules on a card; hints cost 5 points on hard; extreme has
none.

## Strike-day cover

`RotaTask` reads a `"kind": "rota"` case: who is left to work (`staff`:
each with a `capacity` that can differ by difficulty, whether they can run a
drip, and `student` or `from` for people who only appear on hard or
extreme) and patient templates (`load` from 1 to 3, and `iv`, `infectious`,
`fragile` or `confused`, each with an `about` line Grace says when you pick
them). The seed picks six, eight or ten patients whose total load fills the
staff to a set tightness, and `RotaTask.solve()` checks there is always a
way to cover them. The rules (`RotaTask.RULES`): nobody carries more than
their limit, drips only with a nurse who can run them, an infected patient
never shares a nurse with a fragile one, a confused patient's nurse carries
4 or less, and a student never takes a patient weighing 3. Signing scores the
rota: 12 points off for each rule broken, 15 for each patient left without a
nurse. The ward sets `<case>_right`, `<case>_<rule>` for each broken rule and
`<case>_gap` for anyone uncovered, and the midday report reads them back.
Easy shows the rules and marks a patient coral when they break one (with a
warning from Grace); a hint (5 points on hard, none on extreme) names a
placement that still leads to a full cover, or says which one to move.

## Settings and accessibility

`GameSettings` holds the settings for the device (not the career) in
`user://settings.json`, written the same safe way as the save. Main loads them
at start-up; the Settings panel (from the title screen and the pause menu)
changes them live and saves on Done.

- **Volumes:** the Music, Effects and Voices audio buses, made at run time.
  Zero mutes a bus, and sound effects and voices are not even started.
- **Spoken lines:** off, highlights (from the start) or everything; **Talking speed:** slower, normal or faster
  (`read_aloud`, `speech_speed`). The player's doctor is never voiced, so
  there is no voice choice for them. See Spoken lines below.
- **Text size:** `UiKit.set_text_size()` records each label's design size, and
  `UiKit.refresh_text()` resizes every label on screen when the setting
  changes. Body text grows by up to a quarter; headings of 28 and over stay as
  they are so screens still fit. Panels grow around the text, score cards
  scroll when they would be taller than the screen.
- **Reduce motion:** cameras cut instead of gliding (`UiKit.motion_weight()`),
  no button dips, pops or confetti, a quicker fade between screens, and the
  title camera stays still.
- **Colour-blind-safe monitor:** blue and orange instead of green and red,
  with up and down arrows beside numbers out of range and a tick or cross on
  the answer cells, so colour is never the only clue.
- **Graphics:** Battery saver runs at 30 frames a second at three quarters of
  the 3D resolution without anti-aliasing. iPhones before the iPhone 11 and
  iPads before the 8th generation start on it.
- **Reminders:** off or on (`reminders`), shown only where the device can
  show them. See Reminders below.
- **About:** the privacy policy and the acknowledgements, read in a
  `ReaderPanel` over the settings. Their words are in `AboutTexts`; the
  policy is copied word for word into `docs/PRIVACY.md` (a test checks), so
  change both together.

## Drills between days

`Drills.before_day(day)` names the station practised before a day (Days 4
to 28, `ORDER` in turn), or "" for none. `Main._close_day` advances the save
and sets `Drills.FLAG` when a drill is due; `Main.show_hospital` sees the
flag and opens `SkillsLab.new(profile, station)`, which skips the Day 2
story, stands the doctor at the station with its trainer and shows a
`DrillCard`. The task's seed comes from `Drills.seed_for`, so a drill is the
same until it is played. The first score pays `Drills.xp(rank, stars,
new_best)` once and clears the flag; retries are practice. `drill_finished`
(Done, Skip, or leaving after a score) takes Main on to the day.

True stories live in `story/facts.json` ("facts", six per station, read by
`TrainingFacts`; "openers", one line per trainer, read by `Drills.opener`).
Day 2 shows fact n on the nth go at a station; the drill before a day shows
fact `Drills.visit(day)`, so no story repeats between Day 2 and Day 28.
Keep them true and short (under about 250 characters): they are on screen
next to the score, and the trainer reads them aloud on the drill card, so
run `tools/make_voices.py` after changing one.

The history drill picks `Drills.history_case(day)` from `HISTORY_CASES`,
practice patients in `story/cases.json` with the same shape as
`training_history` (four key questions with a `why`, three useful, two
that waste a question). `SkillsLab.open_task` passes the case to
`TrainingTask.make` only in drill mode, so Day 2 keeps Mr. Kumar.

## People moving

Every walk goes through `Crowd`: `Crowd.plan()` finds a way round the
furniture and round anyone standing still (people's spots go into
`WalkArea.find_path` as solid for that search), and `Crowd.advance()` moves
the walker one frame, turning aside (right first, so two people pass on the
same side) or waiting for anyone within `GAP` (0.5 m between centres). A walk
blocked for `REPLAN_AFTER` finds another way once; blocked for `GIVE_UP`, or
nearly there, it ends where it is. Someone who has stopped where a walk ends
moves its end beside them. `Crowd.make_room()` moves anyone put down on top
of someone. The ward's theatre and seminar room sit on other floors, so the
ward's walk area only applies to people on its own floor. `Crowd.problems()`
lists every overlap on a frame; `test_crowd.gd` uses it on whole days.

## The career map

`CareerMap` (game/ui/career_map.gd) is opened by `LobbyHud.open_career()`
from the Career corner button in every scene with a HUD; `menu_open()` is
true while it is up, so the scene stops its clock (`update` returns early)
and ignores taps. Closing it emits `menu_choice("save")`, so a letter read is
saved straight away. The HUD's amber badge counts unread letters
(`refresh_letters`).

- `Career.stops(profile)`: one stop per rank, `done`, `here` or `locked`; a
  locked stop shows its `teaser`. `Career.goals(profile)` lists the next
  review (from `DayHooks.REVIEW_DAYS`) and level for the stop the doctor is
  on, or a Chief's board report and next milestone, plus the best run and
  how many letters are on the wall. `Career.ROADS` are the roads at Senior
  Resident; only Surgery is open.
- `Rival` is Dr. Varun Khanna, a batchmate at CarePlus on the same rung of
  the ladder. The race compares XP earned in a "month": Days 4-8, 9-13,
  14-18, 19-23, 24-27, then every ten days from 28 (`STRETCHES`,
  `CHIEF_STRETCH`). `Rival.begin_day` (called by `Ward._begin_day`) starts a
  month's count from the doctor's XP that morning (`rival_base`) and settles
  the month before into `rival_won`, `rival_lost` or `rival_tied`. A
  promotion's top-up is added to `rival_base` in `Ward._promote`, so reviews
  never decide a month. Varun earns `PACE` a day plus a day's line from
  `DAYS` (picked by a hash of the day, so it is the same for everyone), and
  `LOSS_PUSH` for each patient the player loses (`DayHooks.record_operation`).
  A career that reaches the race partway through a month races from that day
  (`rival_since`). The counters are part of the day's morning snapshot, so a
  day played again counts nothing twice.
- `Letters` reads `story/letters.json`: `slots`, each with an `after` day and
  a list of `letters`, each with a `when` condition (`WardStory.holds`
  syntax; empty means always), `from`, `title` and `body` (`{called}` is the
  doctor's name). The first letter whose condition holds is the one that
  comes, once the doctor is past the slot's day; no match means nobody wrote.
  `Letters.post_line` is the end card's line for the letters arriving as a
  day ends. Reading sets `letter_read_<slot>` in the flags and in the
  morning snapshot. Square brackets in a letter are shown as written.

To add a letter, add a slot (in day order) or another letter to a slot,
with a condition on a flag the story really sets; `test_career.gd` checks
both.

## Crises

`Crises` (game/training/crises.gd) builds each crisis from a `SeededRandom`:
the title, the spot, the card of facts, and the steps. `CrisisTask` plays
them; `CrisisView` shows the facts on a card under the header and the step
on the right. A step is one of three kinds:

- `one`: pick one option (`options`, `answer`).
- `each`: give every item one of the `choices`; a choice with a `limit` runs
  out (dengue's two units of platelets). Marked by the share right.
- `some`: pick the items that fit. With `need`, enough safe ones (each
  unsafe pick costs half a needed one); with `budget`, `costs` and `values`,
  the best plan that fits (`CrisisTask.best_plan`, a search over every set):
  a job only counts with the job it `needs`, and a `critical` job left out
  costs `CRITICAL_MISSED`. Otherwise the right set, wrong picks cancelling
  right ones.

`urgent` steps get a clock on hard (30 s) and extreme (18 s); whatever is
picked when it runs out is the answer. Hints are free on easy, cost
`HINT_COST` on hard and don't exist on extreme. Each step names the coach's
line keys (`right`, `wrong`, `hint`) in `story/crisis_lines.json`, under the
crisis, with `brief_<level>`, `end_all`, `end_some` and `end_none` (and
`over_budget` for the inspection); every line is spoken by the crisis's
`ACTORS` entry and recorded like any story line, so no `{called}` in them.

On the ward a crisis is a beat (`Crises.beat`): `Ward._beats_for` puts it
before the day's last beat on the story days (`STORY_DAYS`) and
`ChiefDays.beats` before the last beat every `CHIEF_EVERY` days from
`CHIEF_FROM`, in rounds of all eight (`Crises._order`, seeded by the
doctor's name, never the same one twice running). A beat with `gowned`
dresses those people for theatre and undresses them after (`_leave_theatre`).
Flags are `crisis_<id>_done`, `crisis_<id>_right` and
`crisis_<id>_missed_<step>`; `DayHooks.record_crisis` counts `crises` and
`crises_right`, and on a Chief's day the town's trust moves with the result.

To add a crisis: a builder in `Crises.build`, an entry in `IDS`, `BEATS` and
`ACTORS`, its lines and talks, and a place in the schedule. `test_crises.gd`
plays every crisis at every level over forty seeds, right and wrong, and
checks every line key it can reach is written.

## The daily case, the weekly mystery and badges

All three live on the career map (`CareerMap`): the Today page and the
Badges page. The Career button carries a mint dot (`LobbyHud.today_dot`)
while `CareerMap.today_waiting` (from `Ward.FIRST_DAY`, the day's case or
the week's guess is still to do).

- `QuickCases` (game/training/quick_cases.gd) builds twelve quick emergencies
  (sugar, allergy, stroke, chest pain, a baby with diarrhoea, burns, asthma,
  fits, head injury, poisoning, sepsis, heat), each
  three `one` steps whose answers come from rolled facts. `Crises.build`
  hands any id starting `quick_` to it; the lines are the `quick` group in
  `story/crisis_lines.json`, spoken by Dr. Iyer.
- `DailyCase` picks the day's case (rounds of six, each a seeded shuffle,
  never the same case two days running), the seed and the level (easy
  Monday to Wednesday, hard Thursday and Friday, extreme at the weekend),
  and sets `CrisisTask.time_total` to 60: when it runs out every step left
  is locked. `record` keeps the counters `daily_case_date` (as 20261119),
  `daily_case_streak`, `daily_case_best`, `daily_case_score`, `daily_cases`
  and `daily_cases_perfect`, pays XP and copies them into the morning
  snapshot. Leaving early hands the case in as it stands.
- `WeeklyMystery` reads `story/mysteries.json`: a week is Monday to Sunday
  (`week_of`), clue N opens on weekday N, `for_week` steps through the list
  by three so all come once before any repeats. One guess a week
  (`mystery_week`), worth `TOP_XP` less `CLUE_COST` per open clue after the
  first. Not voiced.
- `Badges.ALL` is [id, name, line once earned, how to earn, rule]; a badge
  is the flag `badge_<id>` and is kept for good. `Badges.check` runs as a
  day ends, after the case, after the guess and when the page opens.

Stage 20: `Crises.STORY_DAYS` also puts three quick cases on the meeting
days (21 heat, 23 asthma, 27 sepsis) as ordinary crisis beats, with no
minute on the clock; the ward passes `{"story": true}` so the patient is the
one the talk around it names. The Today page opens with the flag
`met_iyer` (`CareerMap.today_open`). Badges keep their flags in the morning
snapshot (`Badges.keep_flag`), and `all_quick` needs the flag
`ever_right_<case>` for all twelve (set by a perfect daily case).

`test_daily.gd` plays every quick case at every level over forty seeds,
checks the medicine, the dates on real weeks, the streak, the one guess,
the badges, and the Today page end to end.

## A new day

`DailyReward.claim(profile)` runs at the top of `Main.show_hospital`: the
first open on a new local date pays `xp_for(streak, rank)`, moves the streak
on (or back to one after a gap) and returns what to show; `Main.welcome_back`
puts a `WelcomeCard` over the screen and disables the screen's processing
until the card closes. One missed day is forgiven, once in `FORGIVE_EVERY`
days (the counter `day_forgiven`). Once there is a diary page the card is
"Last time at Riverside" (`Recap.of`): two sentences from the last page, the
question of the newest open story and what is waiting now. The career's first session only notes the date. Tests
set `DailyReward.today_override`.

## Reminders

`Reminders.plan()` works out up to four reminders (`DAYS_AHEAD` 1, 2, 4
and 7 days after the last session) and `Reminders.payload()` turns them into
a few lines of text. `ReminderBackend` hands that text to the phone by
setting the `DW_REMINDERS` environment variable. Main writes a new plan at
start-up, on every save and when the game goes to the background, and
remembers the hour each session starts (`GameSettings.play_hours`).

The phone's side is `addons/dw_reminders/reminders_ios.cpp`. The editor
plugin in the same folder adds it to the exported Xcode project's generated
C++ file (`add_apple_embedded_platform_cpp_code`) and links
UserNotifications, so there is nothing to build by hand and it works with
any Godot version. Every two seconds it reads `DW_REMINDERS`; a new value
clears every pending reminder and schedules the new ones with
UNUserNotificationCenter, and an `ask` line shows the phone's permission
prompt first. It writes `granted`, `denied` or `undetermined` back to
`DW_REMINDERS_STATUS`, which the game reads for its question and its
Settings row. The plugin must stay switched on in `project.godot`
(`[editor_plugins]`); CI checks that the code reaches the Xcode project and
the app. On a computer there's nothing to send to, and tests use a fake
(`tests/unit/fake_reminders.gd`).

To try it on a device: finish Day 1, say **Page me**, allow notifications,
then change the phone's clock forward a day (or wait).

Edges of the screen: `UiKit.keep_off_edges()` moves a control in by the
device's safe area (the notch, rounded corners and the home bar), the same on
both sides so turning the phone round changes nothing. Screens call
`UiKit.keep_children_off_edges()` once built; backgrounds that fill the screen
are left alone. The screenshot tool pretends to be a notched iPhone
(`UiKit.inset_override`) so the shots match the device.

## Music and sound

The six music tracks (title, hospital, theatre, night, emergency, sad), the
fanfare and the music of the three songs (`song_night`, `song_dal`,
`song_roast`, timed by `story/songs.json`) are composed and synthesised by
`tools/make_music.py` (Python
with numpy, and ffmpeg for the Ogg Vorbis files), so there are no third-party
recordings. Each loop is a minute or more, in stereo, with a reverb; anything
that rings past the end of a loop wraps round to its start, so the loops join
without a seam. Loudness is set the way a phone speaker hears it (above about
250 Hz), a little under the old tracks, so speech stays clear. Run it again
after changing a tune (about two minutes):

```sh
python3 tools/make_music.py            # all tracks
python3 tools/make_music.py sad night  # some
```

Scenes ask for a track with `Music.cue()`; Main owns the one Music node, which
crossfades between tracks, dips the music under the promotion fanfare, and
dips it under spoken lines (`Music.duck_for_speech()`, a gain effect on the
Music bus). A ward beat can name its own music (`"music": "emergency"` for a
crash call), which plays until the beat ends, and a conversation can change
the music for as long as it lasts with `{"do": "music", "track": "sad"}`.
Sound effects (`Sfx`) are made in code at run time.

## Spoken lines

Every line is read aloud from recordings made ahead of time with natural
voices. Nobody ever speaks with a computer's voice: a line that has no
recording yet is typed out in silence, the mouth moves, and that is all. The
device's own text-to-speech is switched off in the project settings and
nothing asks for it.

### Recorded voices

`tools/make_voices.py` makes them with Chatterbox Turbo by Resemble AI (MIT
licence), a free, open voice model that acts and runs offline on an ordinary
computer (`tools/act_voice.py`). It copies each character's voice from a
short recording of them, `tools/voice_refs/<who>.ogg`. Those recordings were
made once with Kokoro (Apache 2.0): each character is a blend of Kokoro's
voices with an Indian voice at its heart (see `VOICES` in the script), so
nobody else's game sounds like this one. Changing a recording remakes that
character's clips. Arjun and Pooja come through a phone, everyone else gets
a faint room, and all of them are levelled to the same loudness. The
player's doctor (`you`) gets no clips: they are never voiced.

Every line is directed (`tools/voice_direction.json`, `{text: {"style",
"say"}}`). The style is how it's played: `plain` (instructions, facts,
calm), `lively` (happy, worried, scared, urgent, angry), `dry` (deadpan:
sarcasm said flat, dry jokes, stern), `mock` (sarcasm said big), `soft`
(gentle, sad, weak) or `tired`. The model takes its manner from the
recording it copies, so each style is the character's own recording
reshaped with Praat (`STYLES`: how far the tune moves and how much slower),
made once into `~/.cache/doctorsworld/refs`. `say` is the line as
performed, with `[sigh]`, `[chuckle]`, `[laugh]`, `[gasp]`, `[groan]`,
`[sniff]`, `[clear throat]`, `[cough]` or `[shush]` where a person would
make that sound; its words must be the line's words exactly. A line with no
direction is played by its mood (`MOOD_STYLE`). The voice is given numbers
as words, the way people say them (`spoken_numbers`: a pulse of 144 is "one
forty-four", 2004 "two thousand and four"), since it reads bare figures one
digit at a time, and the few words it says wrongly as written are respelt
for it (`RESPELL`: Rai, Dhillon, tetanus, and Indian names, places and
food such as Patil, Pune, paratha and laddoos; each respelling was checked
by listening to the sounds the voice made with and without it). Dead air inside a line longer
than 1.6 s is cut to 0.8 s (`close_gaps`; a line with "..." keeps its
pauses).

Every clip is then checked by machine (`tools/check_voices.py`): the words
heard (Whisper small.en; nine in ten words at least, every name, everyday
words heard as spelt, names may sound a little different; "Hm" may come out
as a hum), the voice (a voice encoder compares it with the character's
recording), glitches (long silence before, after or inside, too fast or too
slow) and the tune (a line that barely moves fails; a lively or mocking one
has to move a lot). The transcriber hears each clip unprompted first; only
if the words fail does it hear it again told the line's names (it writes
Hegde as "Hector" otherwise). Where each word really ends, as heard, goes
into the manifest for the subtitles and lips. A clip that fails gets
another take (a different performance of the same direction,
`tools/voice_takes.json`), up to five. The very few lines whose every take
the transcriber mishears the same way though a second listener (SenseVoice)
and the sense say it's right ("trimmed to size" heard as "trim to size")
are listed with what it hears in `tools/voice_heard_ok.json` (for the
ElevenLabs ones, its phonemes were read back with a second model).

A character whose lines all land on the same tune still sounds like a
machine when each line passes on its own. `tools/pick_takes.py` measures
the tune of each whole line (four words or more) and how alike it is to the
rest of that character's lines; for the most alike it tries a few more
takes and keeps the one least like the rest that is no flatter and passes
the checker, as take 11 or more in `tools/voice_takes.json`. Fifteen
characters went through it (Tom, Sethi, Rao, Zoya, Farida, Deepa, the Dean,
Gomes, Mehra, Raju, Sinha and the patient voices `pf_mid_sharp`,
`pm_old_gruff`, `pm_mid_warm`, `pm_mid_sharp`), and about 430 lines took a
livelier take.

The full Chatterbox model (also MIT, same author) has an emotion dial that
Turbo lacks. The characters in `FULL` (in `tools/act_voice.py`) are acted by
it, with `DIAL` setting how far each style turns the dial; only their whole
story lines of six words or more, since it mumbles very short ones
("Breathing." came out as two made-up words). It is about six times slower
and makes no sighs or chuckles, so it is only for characters it clearly
suits. Its clips are named apart from Turbo's, so moving a character
remakes their lines. Sister Priya is in `FULL` (1.22.0): all 1,433 of her
whole lines of six words or more; her shorter lines and the pieces around
the player's name stay with Turbo. Making a whole character takes a day of
CPU, so it is done ahead of time into a holding folder and brought in with
one full `make_voices.py` run (never `--only`, which deletes clips other
characters' takes still use), then `check_voices.py --retake` until all pass.

Every voice in the game may be sold with it: Chatterbox and Kokoro are free for
any use. Some characters were ElevenLabs voices once (the family, Mr. Nair, the
Thomases, the Fernandes family, Rubina Ali, the complaint relatives and the
casualty boy until 1.38.2, Neha and Dr. Bose until 1.45.0). Those came from its
free plan, which doesn't allow selling, so none of them is left.

The way in for recordings made elsewhere is still there, for a voice whose
licence allows it: a recording in
`tools/voice_eleven/<who>/<first 12 of the sha1 of the line as written>.ogg`
is played by `make_voices.py` in place of the acting voice's take (same trim,
room and level); pieces (numbers, the words around a name) stay with the acting
voice. The checker holds it to everything but the likeness, and never retakes
it: a failure is listed for a person to listen to. Whoever made it goes on the
About screen, and `test_voices_may_be_sold` has to be told about it.

**How natural it sounds.** Right words aren't enough. Two models trained on
what listeners said about recordings, UTMOS and Microsoft's DistillMOS, give
every clip a mark out of five for sounding like a person. Most characters
sit at 4.3 to 4.5. In 1.38.2 all 12,692 recordings were marked: whatever
both put low was performed again, and of several takes the one that both
liked best, with all its words right and its tune still alive, was kept
(`tools/voice_takes.json`). The family's ElevenLabs lines were the lowest in
the game, so they moved to the acting voice. A line that sounded dull in
every voice was rewritten.

**One take for back-to-back lines.** When one character says two or three
lines in a row, made one at a time they could come out as two people
taking turns. `tools/scene_takes.py` finds every such run in `story/*.json`
(not lines with the player's name, ElevenLabs lines, the player's own, or
pools the game picks one line from), performs it as one passage in the
style most of its words are directed in, and cuts it back into its lines
at the pauses Whisper hears. Every piece goes through the checker; a run
whose pieces don't all pass is performed again, a few times, and otherwise
keeps its separate takes. Pieces sit in
`tools/voice_scenes/<who>/<first 12 of the sha1 of the line>.ogg`
(`takes.json` notes what each run was made from, so a second run only
makes runs whose words or direction changed) and `make_voices.py` plays
them like the ElevenLabs recordings. The checker holds a piece to
everything, likeness included; a piece that fails there is dropped and the
line goes back to its own take.

```sh
python3 tools/scene_takes.py --list     # the runs, nothing made
python3 tools/scene_takes.py --jobs 2   # then a full make_voices run
```

- What is said comes from `story/*.json` (every line and reply),
  `story/cases.json` (every answer and finding), `tools/task_lines.json` and
  `tools/voice_lines.json`. `tools/task_lines.gd` plays each skills lab
  station down every branch (every step too early, every order, every
  angle, every answer) and lists every line its coach can say;
  `tools/voice_lines.gd` runs the test suite and then every operation and
  ward day again well, shakily and badly while `Speech` notes each line it
  is asked to say (the theatre and ward coaching).
- Every line is acted the same way as the story (below), so coaching never
  sounds flatter than the scene around it.
- The player's name ({called}). Every line with it is recorded whole saying
  "Doctor", and also in two pieces: the words before the name and the words
  after it (each piece keeps the pause next to the name). Every name in
  `tools/name_bank.txt` (about 685: common Indian surnames and first names
  from every region, and common names from elsewhere) is recorded as "Doctor
  Verma." in the voice of everyone who uses the player's name; one name's
  recordings sit in one file, `assets/voices/names/*.ogg`, one after the
  other with silence between, and the manifest's `names` says where each
  voice's take starts and how long it lasts (`RecordedVoice` plays a
  stretch of a file with `from`). `VoiceBank.find` drops the player's name
  between the pieces when it was recorded in that voice, and plays the
  whole "Doctor" line when it wasn't. `Speech.address` decides what the
  screen shows: the name when the speaker's voice can say it (or voices
  are off), else "Doctor", so the words on screen are the words heard.
  `StoryRunner.fill(text, who)`, the theatre's lines and the radio requests
  go through it. A name can only be dropped in at a pause, so every spoken
  line puts {called} at the start of a sentence or after a comma, and ends
  it there (test_spoken_names checks the story). New names go in the list
  as written (a respelling after a bar is only for the old Kokoro voice,
  which needed them); the recordings are kept in
  `~/.cache/doctorsworld/names` between runs. Nobody else says the
  player's name ({name}, {first}): a recording can't. A line from code with numbers in it is recorded whole as it was
  heard; for numbers it never said, the words between the numbers plus clips
  of each number on its own are kept too, and `VoiceBank` joins them up
  ("Heart rate" + "88" + "and slowing"). Training lines are written so their
  numbers come from a short list (rounded angles, counts), so each is one
  whole recording.
- Clips are named by what they say: a second run makes only what changed and
  deletes clips no line uses. `assets/voices/manifest.json` lists them by who
  says them and the line's words (lower case, no punctuation, `{called}` and
  `#` for numbers); exports include it through the preset's include filter.
- Words the model says wrongly are spelt as they are said in `RESPELL` (in
  `tools/act_voice.py`), found by the checker. Names are given as written:
  this model says Indian names better that way than respelled.
- Casualty's made-up patients speak in ten voices of their own (`pm_*` and
  `pf_*` in `VOICES`): every line in `tools/patient_lines.json` (written by
  `tools/patient_lines.gd` from `PatientVoices.catalogue()`) is acted in
  each voice that could say it, and the game joins an answer from them.

```sh
pip install chatterbox-tts praat-parselmouth faster-whisper cmudict   # and ffmpeg
# (the voice model, about 2 GB, downloads itself the first time)
godot --headless --path . -s res://tools/task_lines.gd    # after changing a skills lab station's lines
godot --headless --path . -s res://tools/voice_lines.gd -- tools/voice_lines.json   # after new code lines
godot --headless --path . -s res://tools/patient_lines.gd   # after changing conditions.json or patients.json
python3 tools/make_voices.py                  # everything that changed (two workers; a stopped run carries on)
python3 tools/check_voices.py                 # check every new clip
python3 tools/check_voices.py --retake        # the failures get another take...
python3 tools/check_voices.py --names --retake   # ...and the recorded names...
python3 tools/make_voices.py                  # ...made here; check again until nothing fails
python3 tools/check_voices.py --rejudge       # after changing the rules: judge the words again from what was heard
python3 tools/check_voices.py --again         # and listen again to whatever fails now
python3 tools/make_voices.py --only iyer      # one character again
python3 tools/pick_takes.py tom,sethi         # livelier takes for samey characters; then make and check again
python3 tools/make_voices.py --sample iyer "A line to try." --mood happy
python3 tools/make_voices.py --engine kokoro --model DIR --refs   # remake the cast's recordings
godot --headless --path . --import
```

At run time `Speech.say()` asks `VoiceBank.find()` first and plays the parts
through a `RecordedVoice` on the "Spoken" bus, which sends to Voices. The speed
setting plays the clip faster or slower and a pitch shift on that bus keeps
the voice's pitch. Words are reached on a clock from each clip's word times,
so the text and the lips keep pace with it.
`test_recorded_voices.gd` checks every story line has a recording, and
`test_task_voices.gd` that every training line has one whole recording, that
`tools/task_lines.json` matches the code, and that the first two days, played
through every screen, ask for nothing unrecorded.

The old way, kept for the cast's recordings (`--engine kokoro`): Kokoro
reads every sentence with the same tune whatever the mood, so `performed()`
made each sentence on its own with a slightly different pace and pitch and
joined them with pauses (`PAUSES`, `MOODS`). It still sounded read, not
acted, which is why the game's lines are now made with Chatterbox Turbo.

### Who speaks, and when

- `Speech` plays one line at a time; a new one cuts off the one before.
- `SpokenLine` paces one typed line to its recording, word by word, so the
  text never runs ahead. A line without a recording is typed at reading pace,
  and `AvatarRig.say_syllable()` moves the lips.
- `ConversationUi` and `TrainingView` (coach lines, patients answering in
  exams and histories) use it.
- The player's doctor is never voiced: `Speech.say()` returns 0 for `you`, a
  chosen reply is only shown.
- Chatter in the lobby has recordings of its own (`banter_lines()` in
  `tools/make_voices.py`) and is only heard up close: `Lobby.banter_volume()`
  sets it from the player's distance to the speaker, soft within
  `BANTER_NEAR`, fading out by `BANTER_FAR`, silent beyond (mouths still
  move), and softer again while the player is in a conversation. The crowd at
  the door is `assets/voices/crowd.ogg` (`tools/make_crowd.py`), real recorded
  voices laid over each other until no word can be made out.
- Tests put a stand-in in the recordings' place (`Speech.use_stand_in()`,
  `tests/unit/fake_speech.gd`) that keeps time for any line. The screenshot
  tool turns speech off (`Speech.enabled`) so shots don't wait on voices.
- `test_recorded_voices.gd` fails when a line that should have a recording
  has none. New lines for a character whose voice can't be made right now stay
  silent; they never get another voice.

## Casualty and the clock

From Day 4, `Ward._start_shift()` makes the day's `ShiftSim` (`ShiftDay.make`).
It runs on the main thread, catching up with `profile.minutes` whenever they
move (`Ward._catch_up`), which costs about 0.4 ms per hospital hour; there is
no background thread to go wrong. The clock moves at `Ward.CLOCK_RATE`
hospital minutes a second only while the doctor is free (walking, no
conversation, task or menu, and the game in front), and each action on the
card spends minutes of its own (`ShiftSim.ASK_MINUTES` and so on). A story
beat reached more than `Ward.LATE_AFTER` minutes after it paged is late and
costs `Ward.LATE_XP`. `CasualtyRoom.sync()` builds at most one body a frame;
people already waiting sit down, newcomers walk in from the door. The HUD's
crowded tags (`LobbyHud.start_crowd`, `set_tag(..., crowded)`) make way for
each other, sickest first, and keep off the doctor.

## Patients that never run out

Every casualty patient is made on the spot from parts, and the medicine is
never made up at run time: every answer, finding, result and plan comes from
the checked library. `ShiftSim.make_patient()` takes one draw from the
arrivals stream to seed a `SeededRandom` for everything about who the
patient is, so the day's arrivals and their times never depend on it, and
`PatientMaker.build()` does the rest in about a tenth of a millisecond:

- The illness (`Conditions.pick`, by `weight`, only those whose `from_day`
  has come and that fit a returning patient's age and sex) and its stage:
  some arrive `late`, further along and worse (a burst appendix, cerebral
  malaria, DKA that waited two days), with their own answers, findings,
  results, start and pace.
- How they tell it: each illness has two `versions` besides its own words
  (the same illness and findings, other answers, and their own late answers
  where it has a late stage). `PatientMaker.version_of` picks one from the
  patient's name and illness, not the dice, so the rest of the day doesn't
  move and someone who comes back tells it the same way.
- A mix or twist (`extras` in `story/patients.json`, 40 percent of those
  that fit): warfarin, a pregnancy, years of steroids, weak kidneys, the
  drinking, a penicillin allergy. A known one is on the card in amber; a
  hidden one has to be caught by asking, examining or testing. Each fit
  brings its own checked right plan and the usual right plan becomes the
  trap, with two of the usual wrong ones.
- Who they are: a job for their age and sex (the illness's own list when
  it has one), who came in with them (a relative shares their surname), a
  temper (`personalities`: how they open, a last word after "Anything
  else?", patience) and a voice that fits the speaker's age and sex and
  shares a tone with the temper. A small child's illness is told by a
  parent, heat stroke by the colleague who brought them in.
- Names (`NameMaker`) come from 17 communities, each with its own first
  names (some only for the young or the old), surnames and home towns, and
  never a name from the cast.

`PatientVoices.catalogue()` lists every line a patient can say in every
voice that could say it; `tools/patient_lines.gd` writes it to
`tools/patient_lines.json` and `make_voices.py` records it. An answer is a
hello, an opening line and the illness's answer joined together, and
`VoiceBank.find()` plays it from those clips: it splits the line at the ends
of sentences and covers it from the start with the longest run that has a
clip. `test_patients.gd` makes 1,500 patients and checks every word of
every answer is in the catalogue for that voice, and that every catalogue
line has a clip.

Patients come back. A decision records the patient in `profile.patients`
(`ShiftDay.remember`: name, community, home, age, look, voice, temper, job,
illness, outcome; the newest 40). On a later day (within
`ShiftDay.RECALL_DAYS`) an arrival is sometimes one of them instead
(`returns.chance`): with something new, back with the same trouble further
along if it went wrong (`complication`), or, if cured, dropping in with
sweets for a little XP (a "visit" event). Each comes back at most once until
seen anew (`note_return`). The records are in the morning snapshot and are
checked field by field on load (`clean_patients`).

Every `outbreak.every` days from `outbreak.first_day` an invented fever goes
round for `outbreak.lasts` days (`Outbreak.kind_on`, in an order set by the
career's hospital seed). It is labelled invented everywhere: its name, the
line under the patient's name, a coral label on the card, every
explanation, and the district health office's post on the phone's feed.
What the doctor does about it is real: isolate, support, sample and report
the cluster. Outbreak patients are never remembered.

## Mistakes and deaths

`story/mistakes.json` holds the rules and every line; `Fates` reads it once
and keeps it, and `ShiftSim` rolls the dice from its own `fate` stream, so
who walks in on a day (the `arrivals` stream) never depends on a mistake.
Patients made for a mistake (the doomed one, the forgotten bed) are made by
`ShiftSim._make_aside`, which borrows a seed from `fate` and leaves the
arrivals stream and `recent` as they were.

Every death has a fault, which the wall shows and the family scene says:
`you` (a plan that did harm), `wait` (crashed before a doctor got there),
`lab` (a wrong result, treated), `team` (a drug nodded through to the wrong
cubicle) and `nobody` (beyond saving whatever was done). How it happens:

- A crash kills with `chances.crash_death`, otherwise the patient goes up
  to intensive care as before.
- A harmful plan, a wrong result treated or a nodded read-back makes the
  patient 25 points sicker (`ShiftSim._harm`), and with
  `chances.harm_death` they die 30 to 90 minutes later.
- From `doomed_from_day`, `doomed_shift` of shifts bring someone in beyond
  saving (one of `doomed`'s conditions, very sick). The right plan still
  ends in a death 40 to 120 minutes later, at fault `nobody`.
- A test whose real result is critical for the illness (`critical`) makes
  the lab ring. Otherwise, with `lab_error`, a blood test or a gas comes
  back wrong (`lab_errors`: a burst sample, someone else's tube, a typo) and
  the lab rings about that. The card offers Repeat (the true result comes
  back after the test's minutes; a caught error is worth
  `ShiftSim.POINTS_CAUGHT`) or Treat (right for a real result, harm for a
  wrong one). Deciding without answering counts as ignoring it.
- After a right plan, with `readback_error`, Sister Priya reads it back for
  another occupied cubicle. Correct her and nothing happens; nod and the
  other patient is harmed (fault `team`) and this one waits.
- From `forgotten_from_day`, `forgotten_bed` of shifts start with a yellow
  patient the night's handover left out: already waiting an hour or two,
  shown as "No notes" on the board until seen.

At about half a day in casualty, a careful doctor loses about one patient
in twenty shifts (nobody's fault), an average one about one in four or five
and a careless one about one in three; `test_how_often_patients_die` checks
those bounds with the seeded bot.

A death is noted by `ShiftDay.note_death`: the name goes on `profile.wall`
(`Fates.wall_entry`; at most `Fates.WALL_KEEP`, in the morning snapshot, so a
restarted day takes its deaths back down; checked field by field on load by
`Fates.clean_wall`), the patient's record becomes "died" and never walks back
in, and the day counts `deaths` and `deaths_<fault>`. If the doctor saw the
patient, `Ward` opens a `FamilyCard` (at most two waiting) once the doctor is
free: the relative is whoever came in with them or a relation picked by age
(`FamilyCard.family_of`), speaking in a recorded patient voice
(`PatientVoices.catalogue` records the family lines for every voice). How the
doctor tells them is counted (`told_plain`, `told_jargon`, `told_nurse`) and
moves Sister Priya's trust. A death of someone nobody saw is only a toast.
The wall is the "The wall" tag by Ward 4's desk (`Ward.WALL_SPOT`), which
opens `WallPanel`. For a death at fault `you`, `lab` or `team`, Dr. Iyer
sends an M&M message that evening (`PhoneWriter.mortality`, lines in `mm`).

Day 5 has the first death on purpose: Mrs. Saroja Raman, 78, in bed 6, with
her son Venkat (`saroja_round`, `saroja_son`, `saroja_wall` in
`story/ward.json`). She dies whatever is done; how the son is told sets
`saroja_told_plain`, `_jargon` or `_priya`, and `Ward.STORY_DEATH` puts her
on the wall.

The phone's Maps app (`PhonePanel.PLACES`, drawn by `HospitalMap`) shows
the hospital's places and lights where the doctor is (`LobbyHud.live_place`,
set by each place) and where the story wants them next.

## The director and feelings

`story/feelings.json` holds the director's numbers (`director`), the
emotional moments (`moments`), the silly ones (`silly`) and the breathers
(`lifts`); `Feelings` reads it. `Director` (in `ShiftSim.director`, made by
`ShiftDay.make`) is stepped once a hospital minute after the world and adds
its own events to the minute's list. It keeps `tension` (0 to 100): each
event pushes it by `director.tension` (a red arrival, someone worse, a crash,
a death) and it settles by `decay` a minute, more slowly while people wait
(`busy_hold`). From that:

- A **breather**: once the shift has been `hard` and drops below half of it,
  no trouble for `breather_minutes`, the patient nobody can save
  (`ShiftSim.doomed_at`) held back until after it, and a `lift` event
  (`lift_max` a day) some minutes later. A lift may remember the doctor's
  choices with `if`/`unless` on the story flags (`Feelings.holds`: `a`, `!a`,
  `a|b`, `a&b`); those that remember are `Feelings.MEMORY_WEIGHT` times as
  likely. A lift with a `song` plays it, with its line as the radio's request.
- **Trouble**: from `trouble_from_day`, after `quiet_minutes` calm with at
  most one waiting, a yellow or red arrival (`trouble_max` a day,
  `trouble_gap` apart), made by `ShiftSim.make_aside_from(director.rng, ...)`
  so the day's own arrivals never change (`ShiftPatient.trouble` is true).
- **Silliness**: a serious scene (a red arrival, a crash, a death) rolls
  `silly_chance` once per patient, at most `silly_max` a day and `silly_gap`
  apart, and the `silly` event follows a few minutes later. The ward shows it
  only to a doctor in casualty: a toast, a line in someone's voice, a sound,
  or the goat (`Goat`, which walks itself across the walkway and frees
  itself). Each silly moment and each breather is seen once in a career
  (`Feelings.mark_extra` keeps the day in the counters, and
  `Feelings.seen_extras` fills the director's `used` each morning).
- A **moment**: `Director.plan` gives `moment_chance` of days from
  `moment_from_day` a minute in `moment_window`. When it comes and the shift
  is calm (`moment_calm`), `Feelings.pick_moment` picks one not had in the
  last `Feelings.MOMENT_REST` days that fits someone here (`fit`: sex, ages,
  `alone`, `admitted`) or a colleague's (`kind: staff`), preferring someone
  in a cubicle; nobody fits and it looks again 20 minutes later. "papers"
  comes early, for an old man going up to the ward.

`WardFeelings` (made by `Ward`) shows it all. A moment opens a `MomentCard`
once the doctor is free (a patient's only in casualty, dropped if they go);
the clock stops while it's open. `Feelings.choose` counts it
(`moment_<id>` is the day, so it rests; `moments`), moves trust, sets the
choice's `flag`, and keeps a phone message for later (`payoff`: from a cast
contact, the social worker, or a relative named by `NameMaker` whose chat is
the message itself) with `PhoneBook.keep`. Lines say `patient`, `relative`
(a voice chosen by `voices` or `Feelings.RELATIVE_VOICES`, whoever came with
them if they fit) or `kid` (`boy` or `girl`); `{patient}`, `{where}`, `{his}`, `{His}`, `{him}` and `{he}`
are filled by `Feelings.fill`. The patient and relative lines are
recorded in every patient voice that could say them (`Feelings.patient_lines`,
through `PatientVoices.catalogue`).

**Colleagues' lives.** `story/arcs.json` gives each colleague needs (`people`)
that drift every three days from the career's hospital seed, and arcs: who,
the conversation (`talk`, in `story/lives.json`), the stretches of the story
it can happen in (`chapters`), how it weighs the needs, how many days later
the message comes (`after`) and what it says for each answer (`payoff` with
`if`). `Lives.today` picks the arc whose colleague wants it most over
`threshold`, from `first_day`, `gap_days` after the last, with time for its
message before the story jumps ahead. Nothing about needs is stored; the
counters `lv_<arc>` (the day they asked) and `lv_last` are, in the morning
snapshot. On a day with one, `WardFeelings` waits for the doctor standing on
Ward 4 with nothing on after `talk_from` (and not in a hard stretch); the
colleague walks up (mode `side`, through the door if they weren't there),
the conversation plays, and they go back. The message is written by
`Lives.items`, through `PhoneWriter.items`.

**Songs.** `story/songs.json` has the station, the songs (`title`, `by`,
`track`, `bpm`, `intro`, `bars_per_line`, `outro`, and `lines` with who sings
each) and the radio's `requests`. A line starts every `bars_per_line` bars
after `intro` (`Songs.line_start`); the music (`assets/music/song_*.ogg`,
made by `tools/make_music.py` from the same numbers) lasts `Songs.length`.
`SongPlayer` plays one: the request first in RJ Bunty's voice, then the music
with each line said in its singer's recorded voice on its bar. Only one plays
anywhere (`SongPlayer.active`); the background music steps back
(`Music.hold_for_song`) and stops ducking for lines while it plays.
`LyricsBanner` shows the words along the bottom with a Stop button and takes
no other taps. The night nurses sing after 23:30 on a night shift on the ward
and the canteen's jingle plays at lunch one day in `WardFeelings.DAL_EVERY`
(and the first time); a conversation, a task or a card stops a song. The
phone's Radio app plays any of them and the day's request
(`Songs.request_for`), and stops when the phone goes away or rings.

The screenshot tool sets `WardFeelings.hold`, so nothing comes round by
itself in the other shots.

## Evenings and parties

`story/life.json` holds the rules (`first_day`, `start`, `wake`,
`good_sleep`, `worst_sleep`, `hungry_sleep`, `home_every`), the evening's
activities with their costs on the clock, the canteen (`staff` per stretch of
the story, `chai` talks and `tips` per colleague, `mani`), the hostel
(`eats`, `walks`, `studies`, `scrolls`), `sleep_lines`, `mum_texts`, the
calls home (`calls`, each a talk in `story/evenings.json`, some with an
`if`), and the parties. `Life` reads it; everything it keeps is a profile
counter (names at the top of `game/core/life.gd`), so it is in the morning
snapshot and nothing runs per frame.

**When.** Every finished day on Ward 4 from `first_day` that isn't a night
shift has an evening (`Life.has_evening`). `Main._close_day` calls
`Life.day_closed`, which marks it due (`life_due`) with the minute the doctor
left; `Main.show_hospital` plays it first while `Life.evening_due` holds, so
a save from before evenings existed, or a day restarted from the title, is
never owed one. Closing the game mid-evening starts it again: nothing is kept
until `Life.go_to_bed`.

**The evening.** `Evening` (game/world/evening.gd) builds an `EveningSet`
(the canteen, the hostel room, and the party places, all from shared
pieces with the same `you`, `g1`..`g7` and `door` spots and `wide`, `talk`,
`game` shots; a shot may set `offset` and `lift` for the camera's h/v
offsets, and `play_spots` says where the doctor and the rival stand for a
game). `EveningPanel` lists what there's time for and "Go to bed".
`choose(id)` does one: chai with one of tonight's two colleagues
(`Life.staff_tonight`, `Life.had_chai`: a talk, a little trust, and their
tip for the next day's kind, `Life.kind_of`, shown again in the morning),
the radio (the "roast" song through `SongPlayer`), the walk to the hostel,
the call home (`Life.call_for`: a lost patient, a promotion, Mum's visit or
the first call first, then the ordinary ones in turn; `CallFrame` dresses
the screen as a video call with the family built off-camera at
`EveningSet.FAMILY`), food, study or scrolling. `go_to_bed()` ends it with a
lights-out card. Tests drive it with `update(delta)` and
`play_until(condition, reply, skill, seconds)`.

**Sleep.** `Life.sleep_hours(bed, ate)` counts to the alarm (`wake`), less
`hungry_sleep` on an empty stomach. Short nights add up: `go_to_bed` keeps
the sleep owed (`life_debt`, tenths of an hour: `debt_carry` of what was
owed, plus the night's shortfall below `need_sleep`, at most `debt_most`; a
long night pays some back) and what was owed going into the night
(`life_debt_in`; the same night played over starts from that again).
`Life.rested` is last night's hours less `debt_weight` of what was owed
going in. The next morning `Life.morning` gives a toast with the hours, a
line for how rested the doctor is (`sleep_lines`, a few per band, picked by
the day) and, once a run of short nights is owed, a word about it
(`debt_lines`), and the tip. `Life.tremor` (0 at `good_sleep` hours of rest
or more, 1 at `worst_sleep` or less) is handed to `OperationTask.tremor`,
which wobbles the scalpel and the needle by up to `TREMOR_REACH`;
`OperationView` says so in its kicker from `OperationTask.SHAKY`. The same
number drives spills, tired lapses, slips and faints, so one late night only
shakes the hands a little and a week of them brings the rest. Run over the
sleep of recorded careers, a careful player never owes enough to notice, and a
player at every party and cricket night gets about one tired day in five.

**Pop-ups.** Casualty's routine news folds while one of its kind is still
waiting to be shown (`Ward._queue_notice`, `Ward.notice_text`: "Results back
for Mr. Baig and Ms. Rao."), a result for the patient whose card is open
isn't shown at all, a result that comes in while the doctor is in casualty
goes on the cubicle's name tag ("2 · Mr. Baig · results back",
`Ward.cubicle_tag`, cleared when the card opens) instead of a pop-up, a full casualty is mentioned once a day in one of
`diverted_lines` (`story/feelings.json`), the missed-patient handover is put
a different way on different days (`Fates.handover_line`), and a colleague's
tip is put up in the morning only the first time it is given
(`life_tipped_<code>`).

**Home.** `Life.days_without_home` counts from the first evening, so a career
from before evenings isn't owed calls. From two days, each morning keeps a
nag counter and `Life.items` gives Mum's message for the phone (each text
once a stretch: she escalates, never repeats). Past `home_every` days
`Life.mum_due` holds and `WardFeelings` sends Mum up to Ward 4 like a
colleague's ask (`start_mum`, talk `lf_mum_visit`, with a line from Sister
Grace when she's on the ward); `Life.mum_came` counts it.

**Parties.** Each party in `parties` has a `day` (fixed), an `arc` (Dr.
Khan's reception: the first free evening after her `khan_wedding` ask), or
comes round in `repeat` (from Day 31, every 7 days). It names its place
(`where`), the talk, its `guests`, the game (`carrom`, `antakshari`,
`dance` or `speech`) and `against` whom, `bed`, `xp`, and for a pager night
the flag for leaving (`left`, with `left_bed`). The talk's steps can say
`{"do": "game"}`, `{"do": "page"}` (the pager card over the scene, from
`pages`, with the `left_cards` card after if the doctor goes) and
`{"do": "arrive", ...}` (someone walks in late: Varun at Dr. Rao's
farewell). `Life.went` gives trust with every guest who has a meter and the
XP; `Life.skipped` takes a little. The game's result sets
`Life.result_flag(id, result)` for the talk's `if`.

**The games** (game/ui/games/) extend `MiniGame`: a card on the right with
the title, one line on how to play, a score line, the play area (which
scrolls only if it can't fit) and "Sit out" (a loss). Time passes only
through `tick()`, and `auto_step(skill)` plays a move for the tests and the
screenshot tool. `CarromGame` runs fixed-step physics on a 2x2 board, three
strikes each, ties to the doctor. `AntakshariGame` offers three songs (one
right, one already sung or wrong, one with the wrong letter) against
`seconds`; the other side forgets the words `miss` of the time, and ties go
to them. `DanceGame` plays `assets/music/party.ogg` (made by
`tools/make_music.py party` at the game's BPM) and judges taps against the
heard audio time, falling back to the frame clock if the two drift apart by
more than `DRIFT`. `SpeechGame` plays a speech from `speeches`, a line at a
time from three; the points give `great`, `ok` or `flop` against its
thresholds.

## The phone

`story/phone.json` holds the phone's people (`contacts`: a name, a colour, a
`group` of members, a `page` or `handle` for the feed) and everything that
arrives: `chats` (`id`, `chat`, `from`, `day`, `at` as "HH:MM", up to "32:00"
for a night, `text`, `photo` with `caption`, `reply` with two options,
`deleted`, `when`), answers (`answer_to` a message, `pick` one of its
replies, `delay` in minutes after the doctor answers), `calls` (`lines` and
`after` per reply, each `{"say", "text"}` with a cast id so the caller speaks
in their own voice; `busy` for a call nobody can pick up; `missed`, the
message left when nobody does), `feed`, `photos` and `lab`. A `when` is a
story condition (`flag`, `!flag`, `&`, `|`) plus `rank>=N`, `r:<id>=<pick>`
(that message was answered with that reply) and `c:<id>=a` or `=d` (that
call was answered, or wasn't). `test_phone.gd` checks every flag named is
one the game sets, every photo is one `PhotoCard.KINDS` draws and every
speaker is in the cast.

Something arrives when its day has passed or its time has come today, so a
day that ends early hands the rest over the next morning. A call rings on
its day once the doctor has been free for `LobbyHud.CALL_AFTER_FREE`
seconds, never in a conversation, task or menu, and counts as missed after
`LobbyHud.RING_FOR` or when its day goes. Text can use `{name}`, `{first}`,
`{last}`, `{called}` and `{title}`.

`profile.phone` keeps read marks (`seen`, a stamp per chat or app; `*` is a
floor set the first time a career meets the phone, so an old save starts
with only today unread), `replies`, `calls`, the day notes (`days`, written
by `PhoneBook.note_day` as a day ends) and `kept` (thank-you messages, which
depend on a live casualty). It is outside the morning snapshot, so a
restarted day keeps what was read and said. `PhoneBook.clean` checks every
field on load: shapes, ids, numbers and caps. `PhoneWriter` makes its
messages from `hash("what|name|day")`, so a career always sees the same ones,
for the last `PhoneBook.WINDOW` days only. `PhoneBook.items()` works
everything out at most once a frame (about 1.5 ms on a desktop for a Day 20
career) and the HUD looks again once a second.

## Honest saves

`SaveStore` writes version 3 saves sealed with an HMAC-SHA256 of the body,
keyed with `SaveStore.PEPPER` and a per-install secret in `user://.install`.
A broken seal, an unsealed save after the install has sealed one, or a save
copied from another install is moved to `save.tampered.json`, and the newest
good backup (`save.bak1.json` to `save.bak3.json`) loads instead, with a line
on the title screen (`Main.notice_for`). `SaveStore.make_plausible` caps
experience at a generous bound for the day. `ClockGuard` keeps the latest
date seen; while the phone's date is earlier, `DailyReward.claim`,
`DailyCase.record` and `WeeklyMystery.guess` pay nothing. Shared results end
with `DailyCase.check_code`, and `DailyCase.check_shared` checks a pasted
one. This stops editing saves and dates; someone who takes the app itself
apart can get round any of it, as with every offline game.
`test_the_game_has_no_back_doors` keeps networking, outside code and debug
keys out of `game/`.

A new career never touches the one being played until it is ready
(1.38.3). **New career** asks first when there is one (`LeaveCareerCard`);
what the player then makes is held in `Main.starting`, and only the look
screen's Done puts it in place (`Main._begin_career`), after the old one's
diary has gone to `Legacy` and the old save to `save.previous.json`
(`SaveStore.keep_previous`, never read by the game). Going back, or closing
the game halfway, leaves the old career as it was. A played career that was
never finished being made (a fault before 1.38.3) is claimed when it loads
(`PlayerProfile.claim_unnamed`): Continue shows, and it is asked for the
missing name.

## Physics (stage 29)

The project runs the Jolt physics engine (`physics/3d/physics_engine` in
`project.godot`). Physics is kept small so the iPhone SE stays smooth: a few
bodies at a time, and each goes to sleep once it settles. Game rules never
wait on physics. Everything that decides an outcome (the chest, the arrest,
who collapses, whether a tired doctor knocks something over) is plain seeded
game code, so it plays the same on every device and in tests, where physics
never steps.

- **`PhysicsWorld`** (`game/physics/physics_world.gd`): static boxes for the
  solid parts of a room. Rooms are built in code, so each adds its own:
  casualty has a floor slab, walls, benches (seat and back), trolleys,
  curtains and the triage desk; Ward 4 has its floor, walls and the nurses'
  station. Layers: room 1, limp bodies 2 (hit only the room), loose things
  4 (hit the room, bodies and each other).
- **`Ragdoll`**: ten rigid bodies joined at the shoulders, elbows, hips,
  knees and neck. While it holds a character, `AvatarRig` stops posing and
  follows the bodies. `lay_flat(floor_y, spot, way)` rolls the body onto its
  back at a chosen spot, which is also the fallback when a fall hasn't
  settled in time.
- **`SpringChest`**: the chest under CPR as a damped spring in fixed
  1/120 s steps. Holding about 0.2 to 0.3 s gives 5 to 6 cm; a tap is too
  shallow; leaning on it cracks ribs.
- **`LooseProp`**: a tray, a glass of chai or a stack of files, held still
  until knocked; it falls, makes its sound where it lands and settles.
  `put_back()` returns it each morning.
- **`Spills`**: at most one spill a day, only when tiredness
  (`Life.tremor`) is 0.45 or more, one roll per approach to a desk. The
  nurse who is there says something (`story/physics.json`); lines never
  repeat across days (`PlayerProfile.fresh_telling`). Casualty's lines are
  text only.

### Code blue

From Day 6, `ShiftSim.plan_fates` may pick a minute when someone waiting in
casualty collapses (`COLLAPSE_CHANCE`, at most `MOST_CODES` a day). A patient
whose illness crashes them also arrests in front of you when you are free in
casualty (`responders`); anywhere else the crash team takes it as before.
An arrest waits `ARREST_WAIT` minutes on the ward clock for you to start.

`Ward._code_blue` sets mode `"code"`: the patient goes limp (`CasualtyRoom._go_down`
pushes them off the bench or the trolley), you run to them, and once the
body settles (or after `CODE_SETTLE` seconds) `CasualtyRoom.roll_flat` finds
clear floor (`clear_spot`, turning the body if a bench is in the way) and
`CprSpot.kneel_by` kneels you beside them. `CprView` is the CPR task seen
through your own eyes (arms, gloves, the chest moving). Done calls
`ShiftSim.resolve_arrest`: "revived" goes to intensive care, a death you ran
yourself still brings the family.

Checks: `tests/unit/test_code_blue.gd`, `tests/unit/test_spills.gd`,
`tools/physics_check.gd` (bodies fall and settle in real physics),
`tools/code_blue_look.gd OUT` (pictures of each step, fails on anything
wrong) and the `codes` part of `tools/device_audit.gd` (a whole code blue
played with real touches on every screen shape).

### Trolley run (stage 30)

From Day 5, when you get a red casualty patient's plan right and they have
to go up (theatre, the cath lab or intensive care), `ShiftSim._maybe_run`
may find Bablu the porter on his chai break (`RUN_CHANCE`, at most
`MOST_RUNS` a day, never with a lab readback pending). The card says so and
its button reads "Push the trolley". `Ward._start_run` moves you to
`TrolleyCorridor`, a corridor built in code far below the ward
(`CORRIDOR_AT`), and plays `TrolleyTask` through `TrolleyView`.

`TrolleyTask` (task and station id `"run"`, because `"trolley"` is already
casualty's admissions bed) is plain seeded code in fixed 1/120 s steps: a
heavy trolley that is slow to start and slow to stop, steering that only
bites once it rolls, a wonky wheel, and drift on wet floor. The corridor is
44 m with two swing doors; `_lay_out` places 4 to 6 things (people who step
out, dawdlers, chatting pairs, drip stands, a wheelchair, a wet patch with
its sign), kept `SPACING` apart and clear of the doors so there is always a
trolley's width somewhere. People step aside for a trolley that slows
near them; a hard hit knocks someone down (a `Ragdoll` in the corridor).
Jolt only moves what you knock (`LooseProp` drip stand and sign).

Touch: hold to push, slide sideways to steer, pull back to brake; keys are
the `push`, `steer_left` and `steer_right` actions. Priya calls out what is
coming (`TrolleyTask.LINES`). The score is half time against Bablu's 16 s
and half care (bumps, walls, ramming the lift). A slow run makes the
patient worse (`ShiftSim.resolve_run`); a quick one earns a toast.

Checks: `tests/unit/test_trolley.gd`, `tools/trolley_look.gd OUT`
(pictures of a whole run from the card back to casualty) and the `runs`
part of `tools/device_audit.gd` (an easy corridor on Day 12 and a busy one
on Day 30, with real touches on every screen shape).

### Car-park cricket (stage 31)

From Day 6, an evening without a party can have gully cricket in the car
park behind the canteen (`CricketNights.on`: the first such evening if you
have never played, then about one in three, seeded per career). It is a row
on the canteen's list until ten o'clock and takes 45 minutes
(`story/life.json` activities). `Evening._start_cricket` moves everyone to
`CarPark` (built in code: walls, the Ward 4 block with its windows, parked
cars, the MS's car, an ambulance, scooters, a dustbin for a wicket), shows
the rules on a card, then plays `CricketGame` (a `MiniGame`).

`CricketMatch` is plain seeded code in fixed 1/240 s steps, not Jolt: the
ball's flight with a little drag, bounce, skid and roll; swing, pace and
spin per bowler (Tom fast, Varun swing, Bablu off-spin); timing and reach
decide a clean hit, an edge or a miss; four fielders who react, run, catch,
drop, take it one tip one hand or let it through their legs. One over, one
wicket, a target that rises with the days, and car-park rules
(`_rules`): a wall on the full is six, along the ground four, over the wall
or into a ward window out, a car two, the MS's car four, the ambulance a
dead ball, nothing behind. Jolt only moves what the ball knocks (the
dustbin, a `LooseProp`), and a car you hit flashes and sounds its alarm.

Touch: press as the ball arrives (that is the swing), flick to aim; up the
screen is straight, a long flick lofts it, a short touch pats it back. Keys:
Space swings, the steer keys aim, Up lofts. The score card sits small at the
top left and the call-outs in a ticker at the bottom left, clear of the
pitch. Call-outs repeat like a scoreboard; the intros, the endings and the
MS's car the next morning (`CricketNights.morning`, from `Life`) are story,
told once each per career (`PlayerProfile.fresh_telling`), with a short
plain line after that. Counters: `cricket_played`, `cricket_won`,
`cricket_ms_car`. Cricket lines are text only (Bablu, Ganesh and Irfan
have no voices).

Checks: `tests/unit/test_cricket.gd` (the rules, the bowlers, catches,
timing, the robot's win rate by skill and day, the evening flow, no-repeat
lines), `tools/cricket_look.gd OUT [BOWLER]` (pictures of a whole evening
from the canteen's list back to it) and the `cricket` part of
`tools/device_audit.gd` (a cricket night on Day 10 and Day 30 on every
screen shape: the row and both cards tapped, every ball met with a real
press and flick, the card and ticker inside the safe area). `tools/soak.gd`
and the `days` part play cricket whenever it is on.

### Physical surgery (stage 32)

Every operation (`OperatingTable`, Theatre 2 and the ward's theatre) has a
`SurgeryPhysics` layer, all plain code in fixed steps:

- **Skin that gives.** The skin window is a `TissueSheet`: a 21 by 15 grid of
  points on springs to rest and to their neighbours, held at the drapes. The
  scalpel while tracing, the needle while a stitch is pulled and every tap
  press it in; the dent spreads, darkens in the dip and wobbles back past
  flat before it settles (and stops costing anything once it has).
- **Fluid that pools.** A bleeder, a burst appendix and a bile leak fill the
  wound with a `FluidPool` (blood, pus or bile): cells inside the wound's
  oval whose fluid runs downhill to the low side, topped up by the source.
  The suction pulls up only what is within its reach, so held over a dry
  patch it waits for the fluid to come to it. The hold button puts the tip
  on the deepest part; pressing a finger into the wound holds the suction
  there instead, and follows the finger (`OperationView._suck_at`): where
  it's deep the hold counts faster (`OperationTask.hold_rate` up to 1.35),
  over a dry patch slower (0.6). Once the complication is dealt with the
  team mops up the rest.
- **Stitches you pull tight.** A plain tap ties a stitch as before
  (`TAP_TENSION`). Press on the cut and drag away instead, and the thread
  (`SutureThread`, a Verlet chain from the stitch to the needle holder)
  pulls tight: tension is the drag over `PULL_FULL` (3 cm). Under `LOOSE`
  it gapes, past `TEAR` it cuts through the skin (a snap, a little
  stability, the stitch goes in again). Loose and torn stitches cost stitch
  points; a word about each pulled stitch shows for a moment where the
  instruction is (text only, so nobody needs new recordings).
- **Instruments with weight.** The right hand follows on a spring whose
  stiffness depends on what it holds (`OperatingTable.HEFT`): a scalpel
  keeps up with a quick finger, a retractor or a drill trails and settles.
- **Parts that give.** Whatever is tapped inside squashes and wobbles for a
  moment.

New sounds: `snap` (a stitch tearing) and `gurgle` (suction). Checks:
`tests/unit/test_surgery_physics.gd`, `tools/surgery_look.gd OUT` (the
delayed appendectomy: the dent under the blade, the pus, a finger on the
suction, stitches pulled and one torn) and the `ops` part of the device
audit, whose robot now pulls every other stitch and holds the suction with
a finger (`AutoPlayer.physical`, in tools/) on every screen shape.

### Monsoon (stage 33)

On the dengue day (Day 15) and in the Chief's monsoon weeks
(`ChiefDays.event_for == "monsoon"`) it rains on Ward 4 (`Monsoon`, built in
`Ward._start_rains`):

- **Rain and leaks.** Streaks run down every window, the glass goes grey
  and the light dims. Two leaks drip into steel buckets (each a walk
  blocker); every drop that lands raises the water a little and plinks.
- **Puddles.** Water walked in at the door (always one there, with the
  yellow sign beside it), more in the aisle and round each bucket: pale,
  glassy and see-through so they read as wet floor.
- **Slippery floors.** Stop on a wet patch and the feet carry on a little
  (`CARRY`, gripping back at `GRIP`). A doctor who slept badly
  (`Life.tremor` at least `SLIP_FROM`) can lose their footing walking into
  a puddle: a sideways slide and a wobble, once a day, with a line about it.
- **The sign.** Walk into it and over it goes (a `LooseProp`, stood with
  its middle half-way up).
- **The trolley run** on a rainy day always has a wet stretch
  (`TrolleyTask` `in_the_rains`).

The walking camera never leans more than `Ward.LEAN_MOST` (3 m) from the
doctor towards the next place, so the doctor stays on screen anywhere on
the ward (the place's tag points the way when it is out of view).

Lines (`story/physics.json` "monsoon": mornings, slips, the sign) are text
only and told once each per career. New sounds: `rain` (a two-second loop
that crossfades into itself) and `plink`. Checks:
`tests/unit/test_monsoon.gd` and `tools/monsoon_look.gd OUT` (the rainy
ward, a drip into a bucket, a slide, a tired slip and the sign going over,
each checked to be on screen).

### Crowd at the door (stage 34)

On the "family at the door" crisis (Day 24, then in turn with the other
crises) half the colony is in the ward's doorway (`DoorCrowd`, started in
`Ward._stage_beat`): six relatives and the hospital's guard, the glass door
pushed wide, the family on their bench.

- **Bodies that shove.** `CrowdPush` moves them: round bodies that push
  apart, each pulled to a spot that creeps from the door towards the desk
  as the pressure rises, with shoves from the back. Fixed steps and a
  seeded random, so every phone plays it the same.
- **The card moves them.** While the crisis card is open the crowd reads it
  (`DoorCrowd.read`): a right answer eases the pressure (`EASE`), a wrong one
  leans them in (`LEAN_IN`), and a wrong call when someone picks up a
  weapon (step s4) breaks the line: they surge in, anyone hit hard goes
  down for a moment, and the drip stand and the dustbin (placed on the way
  a surge goes, clear of the doctor's way to the desk) go over.
- **The moment after.** When the card closes the camera looks at the door
  for `Ward.CROWD_MOMENT` from one wide view (`CROWD_VIEW`), then Grace's
  closing talk plays. How it went matches her lines: every answer right is
  "calm", anything less "rough", the broken line "burst".
- **They leave.** After the talk they go one after another through the door,
  the murmur fades and the door swings shut. Whatever fell stays fallen for
  the day. One line for the walk after, by how it went (`story/physics.json`
  "crowd", text only, told once each).

New sound: `murmur` (a one-second loop of wordless voices, cheap to make).
The dustbin now tips over when knocked (hit high on its side), here and in
car-park cricket. Checks: `tests/unit/test_door_crowd.gd` and
`tools/crowd_look.gd OUT calm|burst`.

### The doctor's body (stage 35)

The player's doctor has a body of their own (1.25.0). Two layers:

- **A capsule in the physics (`DoctorBody`).** The path finder (`WalkArea`,
  `Crowd`) still picks every walk; the last step goes through the body
  (`move()`), which slides along anything solid. Every blocker of a floor's
  walk area is a solid box (`PhysicsWorld.from_walk_area`, a blocker's
  `height`; 0 for a loose thing's own space). The capsule (r 0.22) is
  slimmer than the walking radius (0.28), so ordinary walks never touch a
  wall. A stuck guard lets the walk through after `STUCK_AFTER` of getting
  nowhere (`ghosted` counts those; the soak reports it and wants 0). Ward,
  casualty, lobby and skills lab all have one; scenes that put the doctor
  somewhere are jumps the body follows (`sync()`).
- **People and loose things.** `people()` bumps someone within `BUMP_GAP`
  at `BUMP_SPEED` or more (they step back, turn and look; the doctor's
  stride checks); at most one line a day from `story/physics.json` "bumps",
  each once a career. The named people's own lines ("said": Grace, Priya,
  Tom, Dr. Iyer, Zoya, Dr. Sethi) are voiced (`bump_told()` hands the toast
  its clip); staff, patients and visitors draw on text-only pools. Floor props (`LooseProp`: the drip stands
  by the nurses' station and casualty's middle curtain, the crowd's dustbin)
  are pushed every physics frame they're touched (`push()`, matching the
  doctor's speed at hip height, with drag). Still and leaning past
  `PROPPED` counts as knocked (lying down or propped on a bed).
- **Weight (`DoctorWeight`, `rig.poser`).** Runs on top of the character's
  own posing: `before()` measures the motion and moves the feet on,
  `after()` leans the body from the ankles (`Balance`: into a start, back
  on a stop, into corners, a tired sway from `Life.tremor`, shoves from
  bumps and slips, arms out past `REFLEX_FROM`), bends the legs onto planted
  feet (`FootPlant` + `TwoBone`: the stride follows distance, not time),
  and swings the coat's tails, stethoscope, ID card and long hair
  (`SpringChain` on rig joints `CoatTail`, `StethoSwing`, `BadgeSwing`,
  `HairSwing`, `HairTip`, built for everyone, swung only for the player).
  Sitting, lying, out cold or in a ragdoll it hands the body back.
- **Tired spills by hand.** `Spills.check` still rolls; on a spill the doctor
  stumbles (`stumble_into`) and the touch lands `REACH_TIME` later on the
  ward's clock (`tick()`), knocking the prop away from the doctor. A wet
  floor slip kicks the balance (`slip()`) instead of the old rock.

About 0.05 ms a frame on the cloud runner. Checks:
`tests/unit/test_doctor_body.gd`, `tests/unit/test_doctor_weight.gd`, and
`tools/doctor_look.gd OUT` (a bump, a drip stand rocked and run over, a
walk close up, a tired stumble). The weight tests pose by calling
`rig._process()` by hand, since the test runner never draws a frame.

### Falls (stage 36)

The doctor can go down for real (1.26.0), at most once a day (`fall_day`),
and only with nothing on screen: `Ward._fall()` refuses during a card, a
talk, a task, a patient panel, the phone or the menu, and away from the
ward and casualty. Two ways down:

- **A slip.** A wet-floor slip (`Monsoon`) from a doctor at `FALL_FROM`
  tiredness or worse is a fall `FALL_CHANCE` of the time (`_fall_rng`,
  seeded per hospital and day), pushed along `Monsoon.slide_way()`.
  `DoctorFall` starts a ragdoll and trips it (`Ragdoll.trip()`: legs
  forward, chest back), eyes open.
- **A faint.** Planned each morning (`_plan_falls()`): only after a night
  at `FAINT_FROM` tiredness with no dinner (`Life.ATE`), at least
  `FAINT_GAP` days since the last, on `FAINT_CHANCE` of those days, after
  `FAINT_AFTER` seconds of walking. Knees go, body folds forward, eyes
  shut. Since 1.27.0 a faint starts with a warning and has its own scene
  (`Faint`, see "Senses and fainting" below); `_fall()` is left for slips.

`DoctorFall` runs on the ward's clock (`tick()`): falling (until the body
settles, `LEAST_DOWN` to `MOST_DOWN`), lying (`LIE` per kind), then getting
up. Getting up moves the doctor's place to where the hips lie, facing the
feet (on the back) or the head (face down), lets the ragdoll go, and blends
the fallen pose into a kneel on one knee (`KNEEL`) and then into standing.
The joints' own scales are kept (the head is drawn bigger than life). The
story's timers wait while a fall is under way. `stop()` hands the doctor
back at once, standing (a new day calls it). Lines: `story/physics.json`
"falls", a narration once a career (text), then a line from Grace or
Priya if they're on the ward (voiced; `told_with_voice()`).

Checks: `tests/unit/test_doctor_fall.gd` and `tools/fall_look.gd OUT`
(a slip, getting up, standing, then a faint the next day).

### Hands (stage 37)

The doctor's arms can reach for things (1.26.0). `ArmReach`
(`game/physics/arm_reach.gd`) is one arm going to one point: it rises
(`rise`), holds (`hold`, or until `let_go()` when below zero), and goes
back (`back`). The point stays put in the room, or rides along with a
node (`on`, e.g. a swinging door) or with the body (`stays = "body"`).
`DoctorWeight.reach(point, side, on_touch, hold)` starts one (a new reach
replaces the same arm's) and poses it with `TwoBone` after the walk pose;
`on_touch` is called once when the hand gets there. The tired stumble's
steadying hand is now a reach too.

Three things use it, all in `Ward` (`_tick_hands()`):

- **Doors.** `SwingDoor` (`game/physics/swing_door.gd`) is a spring on the
  door's hinge: `push()` kicks it open, it swings out, holds `STAY`
  seconds, swings back and knocks against the frame. The east end walls of
  the ward and casualty are now `SwingDoor.doorway()`: a wall with a gap,
  a lintel and a short dim corridor behind, so the door has room to swing.
  Walking to casualty and back, the doctor reaches for the door's push
  plate once within `DOOR_REACH` of it, and waits (at most
  `DOOR_WAIT_MOST`) until it is `DOOR_THROUGH` open. A tap elsewhere
  cancels the walk as before. The crowd at the door keeps it shut.
- **The counter.** Arriving at the nurses' desk, the right hand rests on
  the counter top (`COUNTER_TOP`) until the doctor walks off.
- **A grab.** A wet-floor slip (`_slipped()`) reaches for the nearest bed
  or the counter within `GRAB_REACH` (`grab_spot()`) with a short lurch
  towards it. If the slip would have been a fall, a grab saves it
  `GRAB_SAVES` of the time, with a line from `story/physics.json` "hands"
  (`saved_bed`, `saved_counter`; each once a career, text only).

Checks: `tests/unit/test_hands.gd` and `tools/hands_look.gd OUT` (door push,
hand on the counter, a grab at a bed; render with `--fixed-fps 60` on a
busy machine).

### Senses and fainting (stage 38)

What the doctor's own body does to what the player sees and hears
(1.27.0). Three parts:

- **`SensesView`** (`game/ui/senses_view.gd`, a CanvasLayer at layer 0,
  added by `Ward`) shows levels from 0 to 1. The picture goes through
  `game/ui/senses.gdshader`, which reads the screen with
  `hint_screen_texture, filter_linear_mipmap` (works in the Compatibility
  renderer): `blur`, `edge_blur`, `ghost` (doubled), `grey` (edges first),
  `wash`, `dim`, `tunnel` (with a dark grey murk outside it), `sparkle`
  (specks at the tunnel's rim), `pulse` (a headache's throb), `lids` and
  `lid_glow` (eyelids, dark red when shut) and `black`. The HUD's layer is
  1, so every panel, button and line of text is drawn after it and stays
  sharp. With nothing to show the rect is hidden and costs nothing. Sound:
  `muffle` puts a low-pass filter on the Music, Effects and Voices buses,
  `deaf` (or `black`) also turns them down; both are found or made on
  each bus, marked `SensesView.MARK` (`Music._bus_gain` skips them). The
  body's own `heart` (thumps at `heart_rate`) and `ringing` (a two-second
  loop) are made in `Sfx` and play on Master, so they stay clear.
- **`Senses`** (`game/core/senses.gd`) decides the everyday levels: tired
  lapses (from `LAPSE_FROM` tiredness, every `LAPSE_EVERY` seconds while
  walking free), `shock()` after a tough moment (halves every
  `STRESS_HALF` seconds; `Ward.SHOCK` sets how hard: telling a family, a
  story death, a code blue lost, a death paged in, the crowd at the door,
  a failed operation), and `racing` (the ward sets it while a code blue
  runs). `extra` (a faint, stars after a slip) is merged by taking the
  most of each. While a task, a card or a code is up the ward passes only
  the heart and a little of the dull ears (`Ward.for_work()`), so nothing
  covers what must be tapped.
- **`Faint`** (`game/physics/faint.gd`) replaces the old instant faint
  (the plan in `_plan_falls()` is the same): a `WARN` second warning (the
  walk slows, `Balance.woozy` sways, levels ramp), a tap between
  `SIT_FROM` and `SIT_UNTIL` sits the doctor down (`DoctorFall.sit()`,
  pose `SIT`, `get_up()` after `SIT_STAY`), else out for `BLACK` seconds
  (`DoctorFall` with `hold`, laid on the back with room beside it,
  `Ward.lying_way()`), then `EYES` seconds through the doctor's own eyes
  (`Ward._place_eyes()`; a `Ceiling` with fans, tubes and a stain is built
  over the ward or casualty the first time and shown only then, a fan
  moved into view), then up slowly (`slow`) and an `AFTER` second haze.
  Someone kneels beside the doctor (`KneelBeside`, a rig poser that turns
  the head to look at the doctor's face; worried while there, their own
  mood back after). The eyes view's up points away from them, so their
  face leans in the right way up (it is upside down the other way).
  Grace or Priya if on the ward,
  casualty's triage nurse, else a nurse from the next ward who leaves by
  the door. They walk back once the doctor is up, unless the story sends
  for them first. A new day (`_end_faint()`) hands everyone back at once.
  Lines: `story/physics.json` "falls": `faint` and `faint_said` while
  coming round, `sit` and `sit_said` after sitting down.

Theatre: `OperatingTable._tremble()` shakes the first-person hands about
nine times a second from `OperationTask.SHAKY` tiredness (gentler with
Reduce motion); where the work lands was already shaken by the task.

Checks: `tests/unit/test_senses.gd`, `tests/unit/test_faint.gd`, and
`tools/faint_look.gd OUT` (render with `--fixed-fps 60`): the warning, out,
coming round, getting up, sitting it out, a tired moment, a tough moment,
stars, and a faint in casualty.

## Everything is remembered (1.28.0)

The record (`game/core/record.gd`) is the career's memory: `profile.record`,
small entries `{"d": day, "k": kind, ...short fields}` (at most 4,000; part
of the morning snapshot, so a day played over starts it again). Most of it
is written in one go when a day is really over: `Record.close_day()` diffs
the counters against the morning snapshot (casualty seen, right, tests,
codes run and saved, deaths, spills, falls) into a `day` summary with the
evening (`w` what was done, `n` chai with, `p` the party, `b` bedtime, `a`
ate, `v` grief), a `death` per new name on the wall, `rank` on a promotion
and a `flag` per story answer (`Record.story_flag()` leaves out the game's
own flags). A few things are noted as they happen: `code` (who, `s` came
back), `op` (title, outcome, patient; `DayHooks.record_operation`), `told`
(how a family was told), `nick` (a new nickname). Closing a day again (the
same night played over) replaces what closing wrote.

Grief (`Life`, `story/life.json` "grief"): `Life.grieve()` with
`Life.death_grief(ran, seen, fault)` from the ward's "died" event and the
story's own death. At bedtime `Life.go_to_bed(..., done)` costs
`grief_minutes()` of sleep (`LOST`, which `slept()` and the sleep debt
read), then the evening's activities ease it (`eases`) and the night keeps
`keep` of it; a night shift's close fades it too. `GRIEF_IN` makes the same
night played over start from the same grief. The morning line
(`grief_lines`, never twice) rides on the sleep line, one toast.

The diary (`game/core/diary.gd`, `story/diary.json`): `Diary.write(profile,
day, evening)` closes the day and composes the page, at
`Evening._end_night()` or in `Main._close_day()` for a day with no evening.
Order: Days 1-3's own pages, a promotion, up to three of deaths (pool by
how close: `death_ran` for a code run, `death_told_<telling>`,
`death_fault`, `death_heard`; `deaths_many` past two), codes won back and
operations, up to three story answers (`flags`, after-hours tokens filled
per side), casualty (`tests_many`, `casualty_sharp`/`rough`), a spill or a
fall, the evening, a late bedtime, then a closing by grief band. `pick()`
tries a pool's sentences in a per-career shuffled order, never-used first,
then least recently used (`profile.heard["diary"]`), and skips any sentence
already written on an earlier day (`profile.said`, as the story does), so
nothing is written twice; when everything is used up, the page falls back
to one numbered sentence for the day. Death sentences always carry the
full name, which is how `Diary.about()` finds a name's sentence for the
wall (`WallPanel`, tap a row).

The locker: `Diary.morning()` on a ward morning puts the next page of
`locker` in the diary (`{"d", "p"}`, not part of the morning snapshot) once
its day has come, one a morning, and returns its line for a toast; the
nickname waits on a morning a page turns up. Phone: the Diary app
(`PhonePanel._diary_page()`: casebook, locker pages, a page per day;
`Diary.unread()` puts a dot on the icon).

The nickname (`game/core/nickname.gd`, `diary.json` "nicknames"): from Day
6, at most every 5 days, `Nickname.fits()` scores the last five day
summaries; a name never had beats one had before. Priya or Tom (whoever is
on the ward) says it once (voiced, `fresh_telling`), else a quiet toast.

Checks: `tests/unit/test_diary.gd` (the book, every answer has a line and
every line an answer, a 156-day career with no sentence written twice,
grief, the locker, the nickname, the wall and the phone),
`tests/unit/test_life.gd` (the page at bedtime). `tools/playthrough.gd`
writes the career's diary, nickname and grief into its JSON.

## Ward 4 on your table (1.34.0)

The same ward, seen from outside. Nothing in the simulation knows about it:
only the camera changes, so taps, walking, talks and tasks work as they are.

- **`TableView`** (`game/world/table_view.gd`) owns the model's base and
  plates, the drawn desk, the walls that step aside, and the camera. The
  ward's metres are the table's times `SCALE` (40): the real camera sits at
  `anchor.inverse() * pose` scaled up, so the drawn model is about 45 cm wide.
  `blend` flies between the ward's own shot and the table's; `hold()` sets
  the environment, sky and lens each frame; `phone_seat()` is the phone's
  pose, `drawn_seat()` an orbit (drag, pinch, wheel) round the drawn desk.
  Story shots, tasks and the doctor's own eyes take the camera back, and
  `cut()` drops the table at once for a faint.
- **`WardTable`** (`game/world/ward_table.gd`) is the glue: the buttons
  (`TableBar`), `_listen()` (thoughts from `story/table.json` when the
  camera is within `LEAN` metres of a face for `DWELL` seconds, once each a
  career, silent), the cat (`TableCat`: 14 places by day and
  `hospital_seed`) and the drags that turn the model instead of tapping it.
- **`TableLink`** (`game/core/table_link.gd`) talks to the iPhone side,
  `addons/dw_table/table_ios.cpp`, the same way the reminders do: orders go
  out in the environment variable `DW_TABLE` ("DW1 look 1688 780 2 FILE",
  "DW1 on ...", "DW1 off"), the state comes back in `DW_TABLE_STATE`
  and the pose in `DW_TABLE_FRAME`. The camera's picture is a small file in
  the caches folder (a 256-byte header, then brightness, then colour) that
  is written over many times a second and deleted when the model goes away.
  ARKit is reached through the Objective-C runtime, so there is no
  third-party plugin and iOS 15 still works. `export_plugin.gd` links it in.
- No ARKit, no camera, or permission refused: `TableView.reason` becomes
  "denied" (or nothing) and the drawn desk is used. The game must never be
  different for it.

An iPhone's lens isn't quite centred, so the phone's camera is a `FRUSTUM`
one. Godot's `project_ray_*` ignore the offset; `LabStation.ray_to_height()`
corrects for it. Use it for anything tapped on a floor.

Checks: `tests/unit/test_table.gd`, the `table` part of `device_audit.gd`
and `tools/table_look.gd`. `FakeTableLink` pretends to be a phone held over
a table; set `TableView.link_override` before making the ward. The real
camera only runs on a real phone: CI compiles the C++ and checks that the
app carries ARKit and the camera sentence, nothing more.

## The theatre from the inside (1.35.0)

The same operation, stood in. `OperationView` owns it all: `step_in()` makes
an `InsideTheatre`, `step_out()` frees it and puts everything back. The
operation task doesn't know, apart from three numbers it is handed
(`fetching`, how much slower a call gives up; `ease`, how fast the patient
worsens while the doctor is away from the table; and `role()`).

- **`InsideTheatre`** (`game/world/inside_theatre.gd`) is a child of the
  scene at the operating table's place: table foot at the origin, the
  patient along x, the doctor's side +z. It places the team, the
  `InstrumentTrolley` and the raised monitor, and holds the rules by rank
  (`may_take`, `ask`), the signs, and what the team says about how you
  behave (`story/inside.json`, once each a career).
- **`InsideView`** (`game/world/inside_view.gd`) is the eyes. `drawn`: a
  floor with a walk area, a pad, WASD and drags, inside the theatre's own
  walls. Otherwise the phone's pose through `TableLink`, with the theatre at
  `anchor` and `life` or `size` times smaller than life (see "It has to feel
  like their own room"). Go through `in_room()`, `eyes()` and `floor_plan()`
  between its places and the room's; never add to `anchor` by hand.
  `hold()` takes the scene's camera over last thing in each frame, so every
  tap still projects through one camera.
- **`GlovedHands`** are the hands, **`InsideBar`** the bubbles, signs, pad
  and hints.
- **`RoomGuard`** (`game/world/room_guard.gd`) watches the phone in a real
  room and says when to stop; `RoomCard` is what it says. `waits()` holds the
  operation. See [SAFETY.md](SAFETY.md).
- **`PracticeTheatre`** (`game/world/practice_theatre.gd`) is the one on the
  title screen: a copy of the save that shares only what has been said.

Anything new in it has to work drawn and on a real floor, and never need the
player to step back or hurry.

### What it knows about the room (1.36.0)

An ordinary iPhone gives level and upright outlines, loose points with
numbers, light, tracking, heat and battery (ARKit), and where people, cats
and dogs are in the picture (Vision). Nothing here needs a depth sensor or a
newer phone, so every phone plays the same game. All of it comes through
`TableLink` with each picture; `addons/dw_table/table_ios.cpp` writes it.

- **`RoomAnchor`** keeps the bed still: it waits until the measured floor
  holds, then settles with it along the line it is looked at.
- **`RoomMap`** keeps 10 cm squares: floor, a thing, ground that is lower, or
  not seen. `settle()` picks the floor when the phone has several (a shiny
  one has its reflection as well), `is_uneven()` is for outdoors.
- **`FloorFit`** looks for a place for the bed and a strip beside it a few
  tries at a time; **`FloorPlan`** draws the squares.
- **`InsidePlaces`** stands the team and the trolley on clear floor.
- **`RoomPeople`** turns what Vision found into people and animals with a
  place on the floor, and which of them are near.
- **`DroppedTool`** (`game/physics/dropped_tool.gd`) falls onto that floor.

### Casualty's patients at the bedside (1.37.0)

`Ward.step_to_bedside()` makes an `InsideCubicle` (`ward.bedside`) and
`leave_bedside()` frees it. The medicine stays the ward's: every question,
examination and test goes through the same calls as the patient's card, for
the same minutes, and the card itself is the chart on the bed.

- **`InsideCubicle`** (`game/world/inside_cubicle.gd`) is the bed's own space:
  the head at -x, the doctor at +z. It shares `InsideView`, `RoomGuard` and
  `RoomKeeper` with the theatre. In a real room only layer `LAYER` is drawn,
  so the ward's own patient is lent to it (`_mark_mine`), tucked in to the
  waist and given back (`_give_back`) when the bed moves on.
- **`CubicleSet`** is what stands there (bed, blanket, monitor, trolley, the
  camp's canopy and banner), **`CubicleBar`** the signs, lists and name.
- **Walls.** `FloorFit.head` says where the bed's head is; places with it to
  one of `RoomMap.walls()` are tried first and win unless they are taken or
  far from where the phone points.
- **Seats.** `RoomMap.seats()` finds level things 33 to 58 cm up. A relative
  walks round the bed to the nearest and gives it back to its owner.
- **Light.** `RoomLight` borrows the scene's lamps and sky and moves them with
  the phone's lux and kelvin. It must be given back (`give_back`) whenever the
  usual shot returns.
- **Sound.** `Sfx.play_at()` plays from a place, `Speech.come_from()` turns the
  voice bus towards an ear (never all the way).
- **CPR.** When a heart stops, `_start_cpr()` calls `kneel()`: the bed's space
  turns and moves so that the body lies where the bed stood, `CprSpot` draws
  the arms from the phone's own shoulders (`arms_from`), and `CprView` carries
  on as ever. Somebody already in the bed stays on it. `stand_up()` ends it.

Each remark about the player's room is made once in a career (flags
`bedside_KIND_N`). Checks: `tests/unit/test_cubicle.gd`, the `beds` part of
`device_audit.gd`, `tools/cubicle_look.gd` (`room`, with `home`, `outside`
or `floor`) and `profile.gd -- bedside,home`: about 1 ms a frame of the game's
own code, drawn or in a real room.

### Ward 4's story patients at the bedside (1.38.0)

`Ward.step_to_round()` makes an `InsideRound` (`ward.rounds`) for the bed the
story has the doctor at, and `leave_round()` frees it. Which bed that is comes
from `Ward.round_bed()`: a talk, a history, an examination or a crisis at a bed
with somebody in it, and nothing else going on (`round_free()`). The choice is
kept with casualty's (`GameSettings.bedside`), and `_talk()` steps to the bed by
itself from then on. In a real room the talk's lines are held (`_held_steps`)
until the bed is on the floor.

- **`InsideBed`** (`game/world/inside_bed.gd`) is what casualty's bed and the
  ward's have in common; `InsideCubicle` and `InsideRound` extend it.
- **`InsideRound`** (`game/world/inside_round.gd`) takes the place of the
  `WardBed` (hidden, and `turned`: the doctor on the patient's right, everybody
  else on the other side, and back again when it is left). `PLACES` are the
  places people stand, `clear_place()` moves them off the player's furniture,
  `way_in()` is where the story's people come from in a real room, and
  `_fetch()` brings over whoever speaks from across the ward.
- **The talk** is `ConversationUi` as ever. With `elsewhere` on, its line is
  drawn beside whoever says it (`InsideBar.speak`), a tap goes on and a drag
  turns the head. `TrainingView.elsewhere` does the same for a trainer.
- **Examining.** `_tick_lean()` examines what the phone looks at from under
  `LEAN` metres, held for `LEAN_FOR` seconds. Taps work as well, and are the
  only way on the drawn ward.
- **Sitting.** `_tick_sitting()` wants the phone `DOWN_BY` lower than it was
  held, or under `SITTING` metres, for `SIT_FOR` seconds near the bed. What is
  noticed is in `story/inside.json`, "round": one line for each person, once in
  a career, and `TRUST` more trust.
- **`AvatarRig.at_rest`** (the mark `bed6:rest`) is somebody who has died: eyes
  closed, nothing moves. Sitting down then is for whoever came with them.
- **First words.** A case with `"opens": "patient"` in `story/cases.json` starts
  with the patient's own line, in their own voice, not the trainer's.

Checks: `tests/unit/test_round.gd`, the `rounds` part of `device_audit.gd`,
`tools/round_look.gd` (`4:lakshmi,5:kunal` and `room`, `home`, `outside`,
`iphone`, `quick`, `all`) and `profile.gd -- round`: about 1.4 ms a frame of the
game's own code, the talk included.

### It has to feel like their own room (1.38.1)

The first person to try all this on a real iPhone sat at a desk, held it up to
a wall and saw a wall. These are the rules since then. They hold for the
theatre, casualty's beds, Ward 4's beds and the ward on the table alike.

- **Something is there from the first picture on**, small enough to be seen
  whole, gliding along with where they look (`_ask()`).
- **It stands on one real thing, or it doesn't stand yet.** A desk, a bed or a
  bench: it lands there as a model. A floor (0.85 m or more under the phone):
  it grows as large as life first (`on_their_feet()`). Nothing lands by itself
  on a guess (`lands()`); "Start here" is there for whoever doesn't want to
  wait, and then the scene goes to the real surface along their line of sight,
  growing as it goes, so that nothing is seen to move (`_land_on()`).
- **Surfaces within seconds.** ARKit takes 4 to 15 seconds to call something a
  table. `LooseLevel` (`TableLink.loose`) finds level things from the loose
  points it sees long before that. The camera keeps the room for three seconds
  after "off" (`KEEP_FOR`), so the next scene knows it at once.
- **Once down it stays, like a line in Apple's Measure.** They walk round it,
  look elsewhere and come back, and it is on the same spot, as large as it was,
  facing the way it faced. Only its height is still put right (`_keep_it_there`),
  and a bed that turns out to stand in a cupboard moves over in the first six
  seconds, unless they have walked. Only the player moves it from then on.
- **Two fingers** (`TwoFingers`) make every scene larger or smaller where it
  stands, turn it and slide it. They are read in `_input()`, before any button,
  list or talk box: on a real iPhone every control keeps the touches that land
  on it, and at a ward bed the talk box covers the whole screen. Whoever had
  begun to press something is told to `let_go()` (group `pressed`), and whoever
  lies over everything says so with `covers()` (group `covers`): a menu, a card,
  a chart, the score, and CPR, which takes two hands. A pinch is never straight,
  so it turns and slides nothing until the fingers clearly mean it (`ROUND`,
  `ALONG`). What was as large as life becomes a model while they hold it
  (`_in_hand()`) and people to stand among again when it is near life size as
  they let go (`_settle_by_hand()`). A size made by hand is kept. Tests send
  fingers the way a phone does: `AutoPlayer.push_fingers()`.
- **Nothing of ours that isn't there.** No walls, no floor, no box, and
  nothing that hangs from a ceiling: `TableView.leave_out_the_shell()` for the
  ward, `OperatingTable.lamps` and `InsideTheatre`'s standing lamp for the
  theatre. AR runs on iPhones and iPads only.
- **On their desk when they sit, round them when they stand.** `small` is a
  model on a desk: `DeskTop` finds the desk, a clear spot on it and how big
  that is, `size` is `TableLink.bigger`, the number of times bigger the room is
  taken to be, so everything else can go on in metres. In a room too tight for
  the whole theatre everybody first stands closer (`_squeezed`), then it comes
  small.
- **On a table the ward gathers round its desk** (`WardRing`). Ward 4 is twenty
  metres of beds in a row, and in one picture everybody in it was the size of a
  match. In the ring they are about twice as large, and casualty does the same.
  Nothing in the ward knows: the nodes are moved over just before a picture is
  drawn (`gather()`) and back right after it (`scatter()`), before the day, the
  walking or the physics look. `seen()` says where something in the ward shows,
  `meant()` which place on its floor a tap is for. Name tags stand over the
  whole of it on thin lines (`LobbyHud.tags_over`).
- **Everything the usual screen says is there too**, on one card at the top
  left (`OperationView`, `InsideBar`), which shrinks when nothing on it is new.
  Signs and bubbles keep off faces (`InsideBar.faces`).
- **In and out** is one move, `Crossing`; coming back starts afresh
  (`start_over`) after a call or another app.

**Viewing angle.** A phone is held at the chest and pointed a little down, and
its window is only 31 to 41 degrees high. So a scene to stand in is as many
times smaller than life as the phone is lower than the doctor's eyes (`life`,
1.0 to 1.6): the phone is then exactly where the eyes would be, and the floor
stays the floor. A model on a desk has its middle 30 to 45 degrees down
(`DeskTop.clear_spot`). `tools/angle_check.gd` measures it for every scene, at
six heights and on two screen shapes, and says what is out of the limits:

    godot --headless --path . -s res://tools/angle_check.gd -- theatre
    godot --headless --path . -s res://tools/angle_check.gd -- casualty
    godot --headless --path . -s res://tools/angle_check.gd -- round

**The camera's picture** is copied on a thread of its own, into the half of the
file the game isn't reading, 16 points at a time (`halve_rows`). `CameraPace`
hands over less of it when the phone is hot or can't keep up: the whole
picture, half of it, or half of it 30 times a second.

**What can happen, and what the game does about it:**

| | |
|---|---|
| Camera not allowed, or no AR on this device | the drawn theatre or ward, with a word about Settings |
| Camera slow to start | the usual view stays until there is a picture |
| No floor or desk seen, a wall, a ceiling, a dark room | the scene is there in front of them, small, and "Start here" plays it |
| A desk too small, a room too tight | smaller, then a model; "Move it" tries again |
| Things on the desk or the floor | a clear spot beside them |
| Phone unsure of its place | their room shows through; after a while it waits |
| The phone's map jumps | the scene goes along with it, unseen |
| The floor turns out higher or lower | it settles along the line of sight |
| Finger over the camera, phone laid down | it says so and waits (`covered()`) |
| A call, another app, the phone in a pocket | everything starts afresh where they are |
| Walking fast, backwards, too far, towards something | it stops, the room shows, a card says why |
| People, cats, dogs | drawn in front of the scene; sharp things go down |
| Hot phone, flat battery, slow phone | a simpler picture, a word, a rest |
| Turned away from it | a sign at the edge of the screen points back |
| Outdoors | bolder signs, darker shadows, and the ground has to be flat |

### What the hand feels

`Feel` (`game/core/feel.gd`) says what every moment feels like on an iPhone's
haptic engine: a crisp tick for a button, a snap for a stitch, two dull beats
for a heart, the charge that builds up and the jolt after it. `Feel.MOMENTS`
holds them as beats of [when, for how long, how hard, how crisp].

- `Sfx.play()` brings the feel of the same name along, softer when the sound is
  turned down, and with the sound off too.
- `Feel.play("place")` is for what makes no sound, or feels different from how
  it sounds. Of two things at the same moment only the harder one is felt.
- `Feel.hold()`, every picture, is for what goes on under the finger: the
  blade, the thread, the suction. `OperationFeel` does that in an operation.

Only what the player's own hand does is felt, and what matters right now. Rain,
sirens and other people's talk never are, and nothing long: it gets tiring.
Settings > Comfort > Vibration turns it off, and Reduce motion makes it softer.
An iPad and a Mac have nothing to move and play the same game without it.

The phone's side is `addons/dw_feel/feel_ios.cpp` (Core Haptics, in plain C++
like the table's). Orders go through the environment variable `DW_FEEL`, and
`DW_FEEL_STATE` says how it is: `none`, or `engine`/`taps`, how many were played
and how many went wrong. `tests/ios/feel_bridge_test.mm` runs it on a Mac with
a pretend engine and Apple's own patterns.

### The app's icon

`tools/make_icon.gd` draws all of them (normal, dark, tinted, and the Mac's
with its rounded corners) from the same shapes, so they can be made again:

    xvfb-run -a godot --path . -s res://tools/make_icon.gd

### Trying it on a real iPhone

`tests/ios/phone_tour.gd` plays the four scenes by itself while somebody holds
the phone for two minutes (they are asked to walk round the ward, look
away and stretch it), then leaves the game to them. It writes how
smooth each second was, the phone's heat, what the lens sees and what stands
where to `user://tour/log.txt`, with a few pictures. It is never part of the
game: make a copy of the project, copy it to `game/`, copy
`tools/autoplay.gd` and `tools/auto_player.gd` there too, add it to
`[autoload]`, and give the copy a name and bundle id of its own. (A simulated
iPhone is no help: its ARKit has no camera, and it draws a frame in seconds.)

### Trying it on real walks

`tools/walk_check.gd` plays real walks through all this and says how far the
bed slid and when the game would have stopped people. `tools/room_check.gd`
says which things were noticed, and how soon. Both take a folder of walks:

    godot --headless --path . -s res://tools/walk_check.gd -- FOLDER [outside]
    godot --headless --path . -s res://tools/room_check.gd -- FOLDER

The walks are recordings from Google's Objectron set (`geometry.pbdata` in
its chair and bike folders, under the Computational Use of Data Agreement).
They aren't in this repository. Each needs two files, `NAME.json` (how the
phone moved, its tracking, its light and the level planes in every frame) and
`NAME.room` (the outlines and points every few frames); `tools/real_walk.gd`
reads them and shows what goes where. With 1.38.1, 56 of 60 walks found a
place for the bed; of the 12 whose real floor is known, the middle one slid
2.5 cm and 11 less than 7. "floor" is the real floor's height
where it could be worked out from the film alone, and null elsewhere.

`tests/ios/table_bridge_test.mm` runs the iPhone part on a Mac: the numbers
it writes, and Vision's finder on real photos. CI runs it on every push, on
an Intel Mac (`macos-15-intel`), where it also builds the iPhone and Mac
apps.

Checks: `tests/unit/test_inside.gd` and `test_real_room.gd`, the `inside` part of `device_audit.gd`,
`tools/inside_look.gd` (pictures, drawn or `room`, `outside`, `table` for
the table from every side, and `safety` for the cards) and `profile.gd -- operation,inside,room`: about 1.2 ms a frame of the
game's own code in a real room, 0.3 for the usual view.

## Long stories, files and carrying on (1.39.0)

**Threads** (`game/story/threads.gd`) are stories told over many days, a scene
at a time, anywhere in the hospital. `story/threads.json` says when, where and
who: each part has `days`, what it `after`s, a `gap` in days, conditions, the
beat it becomes on the ward (`go` a place, or `where` a room) or the evening it
is told in, and the `note` the phone keeps. `story/thread_talks.json` holds the
scenes, about ten lines each, for either side. A day takes one ward part at
most (`Threads.today`), and an evening one (`Threads.tonight`). A career that
is already past a part's days gets it later (`late`). Read the parts in order
with `test_threads.gd`, which plays every one of them to its end on both sides,
with every answer.

`Threads.tonight` offers the open evening part whose days run out soonest, so
a scene that can wait never pushes out one that can't. The scenes are recorded
for both sides like the after-hours story (`TWO_SIDED` in
`tools/make_voices.py`), and `test_threads.gd` checks that no line is without
its voice.

- **Rooms** (`StoryRoom`): records, morgue, tanks, store, theatre four, stairs,
  office, quiet room, ambulance bay. `{"do": "room", "what": ...}` makes a room
  do something (a drawer slides out, a wall gets painted). `lift` is the back
  stairs after the minister's visit: painted, dry, with the lift standing open
  (`Threads.tonight` picks it by itself).
- **Things in hands** (`Props.ITEMS`): what is carried on both arms (`IN_ARMS`)
  hangs on the chest with the arms round it. A scene that hands something out
  takes it back at the end, also when it is skipped.
- **Files** (`CaseFiles`, `FilesPages`, `story/files.json`): the phone's app of
  150 short mysteries. Three come each morning (never more than six waiting),
  one more a day can be asked for. The first answer in the list is the right
  one; the phone shuffles them the same way each time. A file with `after`
  comes the morning after that scene. Answers stay when a day goes back.
  The Listen button (`CaseFiles.aloud`, `PhonePanel.read_aloud`) has the old
  records clerk read a file, and how it ended once it's answered. It's only
  there for files whose recordings exist.

**Carrying on.** `Bookmark` keeps the career as it was at a quiet moment
together with the ward (`WardPlace`), casualty (`ShiftKeeper`), theatre or the
evening, packed into the save. A game closed halfway carries on from the last
mark, and a mark that can't be read is ignored: the day starts from the
morning. What is given for coming in, letters and files uses
`PlayerProfile.keep_xp`, `keep_counts` and `keep_flag`, which write into the
marks too.

Checks: `test_threads.gd`, `test_case_files.gd`, `test_bookmark.gd`,
`test_daily_reward.gd`.

## It really stands in the room (1.40.0)

What the camera scenes had left of a sticker:

- **Real things in front** (`InFront`, `in_front.gdshader`): with every picture
  the phone sends the outline of the people and hands in it and how far away
  each point of them is (`TableLink.near`, 256 x 192, from ARKit's person
  segmentation with depth). One sheet, drawn before everything else, puts the
  camera's own picture of them back at that distance and writes the depth, so a
  hand over the bed covers it and somebody behind the bed is covered. Nothing is
  kept. On a hot or slow phone (`easy`) it is off and people get the oval window
  they had before. `tools/fake_table_link.gd` pretends them (`bodies`);
  `tests/ios/sdk_check.m` lets GitHub's Mac check Apple's numbers.
- **Beds are wheeled in** (`BedRoll`): the one before goes, the next comes with
  whoever lies in it, the relative walks beside it and the monitor is pushed up.
  No signs while it rolls. With less motion it is simply there.
- **Shadows** (`GroundShadow`, `assets/shadows`): what a room's lamps leave under
  the bed, the trolley, the chairs and the people, worked out beforehand by
  `tools/make_shadows.gd`. Run that again when one of them changes its shape.
- **Marks** (`Mark`, `InsideBar`): a sign over a thing is a small round picture.
  Its words come out while they are new, one sign after the other, and then only
  for the one in the middle of the view. The card about the patient becomes their
  name after six seconds. How to get about is explained twice in a player's life
  (`GameSettings.explained`) and after that only to somebody who stands there and
  does nothing.

## A clearer theatre, and older things made anew (1.41.0)

- **The board** (`HeldBoard`): inside the theatre the scrub nurse holds up what
  the doctor has to know before the next step, on a white board, instead of a
  panel on the glass. It turns to whoever reads it, comes up and goes down in
  half a second, grows when the letters would be under 13.5 points, and stays
  off faces and off the wound. The answers stand below, without a box.
- **One card** (`operation_view.gd`, `_state`): what the usual theatre says in
  its top left corner is said in one place, drawn or over the camera.
- **What they wear** (`TheatreWear`): a cap with a knot, and a mask in pleats
  that follows the face, the nose and the beard under it. Hands are one mesh
  with a palm, four fingers and a thumb (`AvatarRig._hand`).
- **Under the skin** (`Tissue`): the edge of the cut in its layers, bowel, tubes
  and organs, all from the same few functions, wet where they are wet. Godot's
  front faces are clockwise seen from outside: a shape made the other way round
  is invisible. Tubes stand on their middle, so a push bends them.
- **Soft things** (`LowPoly.soft_box`, 44 triangles, and `LowPoly.pleats`): mattresses, pillows
  and blankets with their edges taken off, curtains in folds. `WardBed` builds
  the bed, the cupboard and the panel over it for every ward
  (`furniture()`, `cupboard()`, `bedhead()`).
- **X-rays**: the child's two films are worked out by `tools/make_xrays.py`
  (every part of the body adds its thickness; the film is made from the sum)
  into `assets/xray`; `XrayFilm` puts the battery or the coin on them. Over the
  hip (`XrayScreen`, `xray_screen.gdshader`) the bones are drawn live from where
  this patient's are, and the view goes from front to side while the break has
  to be judged, so the picture and the words say the same.
- **Washing** (`ScrubSink`): a real basin, hands with joints and nails, foam that
  stays on them, a towel round them.
- **Plants** (`PotPlant`) in three kinds, and the **sky behind a day's card**
  (`CardSky`), at the hour the card names. Cards that only quote somebody stay
  black.
- **Messages in a talk** go along the top edge, next to the card of whoever is
  talking, as wide as the corner's button lets them.
- **Signs keep apart** in the skills lab and the lobby too (`LobbyHud.start_crowd()` and `set_tag(..., crowded)`): the first one set stays, one that would cover it goes a row up or waits. Set the next thing to do first.
- **Aarav's letters** show his drawings: a letter in `story/letters.json` with `"drawing"` gets a `CrayonDrawing` (`game/ui/crayon_drawing.gd`) beside its words. The words the drawing says are left out of the text (`Letters.beside_drawing()`), and a test keeps both the same.

## The street, the rooms and the evenings (1.42.0)

- **Riverside from the street** (`HospitalFront`, `StreetProps`): the title
  screen and the first morning show one building, 13 metres wide with its
  front at z 0 and its doors at x 4.5: three floors, a stair tower, the old
  wing, tanks on the roof, a porch. `StreetProps` holds what stands around
  it (trees, wall, lamps, `ambulance()`, `auto_rickshaw()`, `tea_stall()`,
  the town). `StreetProps.panes()` puts any number of lit or dark flat
  pieces in one unshaded mesh: use it for windows, never a glowing box each.
  `CardSky` draws the same building on the day cards. `odd_light_at()` says
  when the light is on in the room that has no key.
- **Rooms are closed** (`RoomLid`): a ceiling with lamps and a front wall fade
  in once the camera is down among the people, and are gone from above. They
  are one-sided, tinted by the room's own light, and on the layer that AR
  leaves out.
- **Furniture for every room** (`HospitalProps`): `dado()` (the painted lower
  half of a wall, with gaps for doors), `window()` with `outside()` for the
  hour, `station()`, `counter()`, `bench()`, `monitor()` with `watch()`,
  `crash_trolley()`, `skeleton()` and more. Whatever is flat on a wall hangs
  on a joint in the group `TableView.ON_A_WALL`, or it would float in AR.
- **Blankets** (`WardBed.cover()`) lie on hips, legs and feet instead of being
  a box with shoes sticking out of it.
- **Evening sets** (`EveningSet`, `CanteenRoom`, `SeminarRoom`): every room
  after work was made again and has its own budget in `test_performance`.
- **A clear view:** `AvatarRig.keep_clear()` leaves out a bystander whose head
  would fill the lens, `Ward._at_the_foot()` looks from the corner when
  somebody stands at the foot of the bed.
- **iPads:** `MiniGame.tallest()` lets a small game ask for a lower card, and
  the coach's words end where the right-hand panel begins.
- **Sliders** (`FingerSlider`, from `UiKit.slider()`) share a press with their
  list: sideways is the slider's, up or down is the list's, a tap puts the
  handle there, and a mouse wheel changes nothing.
- **The way in** (`EveningSet.marks["door"]`): a room whose door would send a
  late guest through its furniture gives its own.

## People, looked at closely (1.43.0)

- **Heads** (`AvatarRig._build_head`, `HeadShell`): hair, beards, turbans and
  caps are shells grown from the shape of the skull, so nothing floats and no
  skin shows through. Eyes are round domes with lids that droop when somebody
  is tired; the mouth is a strip on the skin, and an open mouth a filled dome.
- **Bodies** (`LowPoly.trunk`): rings from the bottom up, each with a width, a
  depth and how far forward it stands; both ends are closed. `LowPoly.rope`
  makes plaits, `LowPoly.dome` eyes, ears and lids.
- **Sitting** (`AvatarRig._seat_clothes`): a kurta's or gown's skirt is swapped
  for cloth over the thighs with a hem in front of the shins, made the first
  time somebody sits down. A white coat's tails are sat on.
- **Names and merging**: `StaticBatch` merges the unnamed pieces of a joint.
  Name only what has to be found or hidden again: every name is one more thing
  to draw.
- **Voices**: a new speaker whose sample sounds like somebody else's can be
  given `shape` in `VOICES` (throat, pitch) in `tools/make_voices.py`.

Look at people with a row of outfits standing and sitting, from the front, the
side and behind: most faults only show from one of the three.

## Real things in front (1.44.0)

A mug on the desk hides the part of Ward 4 that stands behind it, and a chair
does the same in the theatre and at a bed. No LiDAR scanner is needed.

- **How near everything is**: `addons/dw_table/depth` holds a small free network
  (19 MB, Depth Anything V2 Small, Apache 2.0; see `NOTICE.md` there). It looks
  at the camera's picture up to ten times a second while the phone moves, three
  times while it is still, less on a hot phone, on the part of the chip made for
  this and on a thread of its own (`think()` in `table_ios.cpp`). It needs
  iOS 17. On an older system everything is as it was.
- **What that is in metres**: the network's numbers have no unit. `things.cpp`
  finds the line that turns them into metres from the points and flat things
  ARKit has measured, throws out the ones that don't fit, and gives no answer
  when too few agree. Whatever is then a tenth nearer than the desk or the floor
  under the scene is a thing. Walls, people (they have `InFront`) and
  whatever fills half the picture never count.
- **On the screen**: `TableLink.fronts` brings the marks and where the phone was
  when it looked. `RealThings` stands a sheet at that distance in the room, with
  the newest picture on it, so nothing lags behind when the phone moves. Things
  behind the middle of the scene are left out, things that come and go do so
  softly, and over what the player has to touch (`InsideView.to_touch`) they
  turn to glass.
- **Checks**: `tests/ios/things_test.cpp` has the sums and runs on any computer.
  `table_bridge_test.mm` shows GitHub's Mac a photo of a cup and lets the real
  network find it. `FakeTableLink.finds_things` pretends all of it in the game's
  own tests.

## Less talking (1.45.0)

With every line spoken an ordinary day had 7.7 minutes of voices in it, and two
thirds of that wasn't the story: it was trainers explaining and counting. The
setting **Spoken lines** is now Off, Highlights (from the start) or Everything.
`Aloud` (game/audio/aloud.gd) decides, line by line:

- **In a talk:** each person's first line, the answer to the reply just picked,
  anything of ten words or less, and every line marked `"aloud": true` in the
  story file.
- **Whole scenes:** the chapters in `Aloud.WHOLE` (the opening, the first day,
  the long stories, the evenings, the calls at night, the endings) are heard
  from start to end. `StoryBook` marks their lines on loading.
- **In a task:** short orders and praise, warnings, and the last word on how it
  went. Never counting ("3 stitches.") or explaining ("Scalpel. Yes: ...").
- **Patients:** the first answer whatever its length, then the short ones.
- **Emergencies** (`CrisisView`, `CprView`): the first line and whatever can be
  shouted.

A patient's opening words ("Sorry, I'm shaking. I hate hospitals.") are heard
once in a career: `PatientMaker` keeps them in `PlayerProfile.said`, and when a
temper has no new ones left the patient comes straight to what hurts.

Everything else is only written, at 130 letters a second, and one tap goes on to
the next line ("Quick talk" is on from the start, also for settings saved before
1.45). Every line keeps its recording, for Everything.

`Speech.heard` holds true for a line that was said and false for one that was
only written, and `tools/playthrough.gd` puts the said ones into each day's
`aloud` list: that is how the minutes a day are measured.

## Ready for the App Store (1.46.0)

- **Apple's privacy form.** Godot writes `PrivacyInfo.xcprivacy` into the
  Xcode project (why the engine reads file dates, the clock and the free
  space). Nothing is collected and nobody is tracked, so the rest of it is
  empty. CI fails when the form, or one of its three reasons, is missing.
- **Encryption.** Saves are signed, not encrypted, and nothing is sent, so the
  Info.plist answers the question with `ITSAppUsesNonExemptEncryption` = no
  (`application/additional_plist_content` in the iOS preset).
- **Voices.** Every recording may be sold with the game (see Voices);
  `test_voices_may_be_sold` keeps it so.
- **Store pictures.** `tools/store_pictures.py` puts one line over eight scenes
  from the game, for iPhone (2868x1320) and iPad (2752x2064). Its first lines
  say how. They must suit everybody: no blood, nobody hurt.
- **The goat.** It used to cross casualty behind the benches, where a name tag
  hid it. Now it comes along the front of them, stops at the knees of whoever
  sits nearest the gap (`CasualtyRoom.seated_nearest`), eats their token
  (`Goat.bitten`) and goes out by the door again, while everybody waiting
  follows it with their eyes.
- **The Skills lab shows whoever talks.** The close-ups of the monitor, the
  history chair and the instruments leave the face, the plastic patient and
  every instrument's name clear of the panels (`LabStation.close_from`,
  `trainer_close_spot`), and the camera for a talk never leaves the room: at
  the stitching bench it used to stand inside the wall.
- **From above, a doorway leads nowhere.** The short corridor behind the doors
  of Ward 4 and casualty stood outside the building like a grey box, on an iPad
  most of all. `RoomLid` folds its walls down while the camera looks on from
  above and stands them up as it comes down to the people.

## A career of your own (1.48.0)

- **The big meetings read the career.** Days 8, 13, 18, 23, 27 and the last
  evening keep their main lines. `Spine.wrap` puts a part in between
  (`Spine`, `story/spine.json`): one thing the chair has noticed about how it
  has gone (`noticed`), what whoever trusts the doctor least sent instead of
  coming, and who walks in without being asked. The warmest colleague who
  isn't in the room comes, never more than twice in a career, or nobody does.
- **Stories set off by what you did.** Nine chains (`Web`, `story/web.json`)
  start with something the doctor did (sat down on the night bench, wrote a
  mistake down, shouted at a door), and each piece opens the next, days later.
  The mint line on the card says what it goes back to (`Web.because`). A piece
  has `needs`, `days`, `if` and `from_day`; `4a` and `4b` are two ways on.
- **A storyteller.** `Storyteller` (`story/storyteller.json`) adds up the last
  three days (`lean`). After bad ones somebody is kind, fewer hard patients
  come and the director leaves longer gaps (`Director.side`). After good ones
  there are more of them, and somebody makes a dare, settled the next day by
  what the record says (`kept`). A shift brings 8 to 12 people, so a dare
  never asks for more than six.
- **What do you want?** From Day 29 a Chief is asked by their mother (`Chase`,
  `story/chase.json`): the best surgeon in the state, a clean hospital, love,
  or a clinic back home. Each is a chain of five that `Web` plays, with two
  ways through it, and the last card turns into a page of the whole way
  (`MomentCard.page_for`). The three ways not taken go on without the doctor,
  one message each (`Chase.let_go`).
- **The late evenings** (`nights.json`, "endless") come in an order of each
  career's own: what's under way first (`AfterHours._pull`).
- **When a card comes.** In the pause after something is finished
  (`WardFeelings.PAUSE`), once enough of the day has gone by: free seconds
  count, and so do a part of the story (`BEAT`) and a patient seen (`SEEN`).
  Never on the way to a patient or while somebody red waits. Who a card is
  about has to be at work that day (`Ward.about`), not on the ward: Tom hardly
  ever is, and his stories used to wait for him. The long play fails if a
  piece of a chain waits more than 45 days (`tools/soak.gd`). The order:
  `Triggered` (its own place in the day), then one of `Storyteller`, `Web`,
  `Moods` and `Firsts`.

- **Cards make room.** When the words don't fit, `MomentCard` puts two short
  choices side by side, then takes the free width; what's left scrolls.
- **The glass of chai** on the nurses' counter. A doctor who slept badly
  (`Life.GLASS_FROM`) sees its tag near the counter, once a shift. It takes
  most of the shaking away for two hours (`Life.drink`, `GLASS_EASES`), in
  theatre too.

Checks: `tests/unit/test_spine.gd`, `test_web.gd`, `test_storyteller.gd`,
`test_chase.gd`, and the line "cards on the ward" at the end of
`tools/soak.gd`.

## Inside the doctor (1.47.0)

- **Pick what you feel.** After a hard moment (a first name on the wall, a
  code, a mistake) the doctor stands at the washroom mirror and picks a face:
  guilty, numb, angry or relieved (`Heart`, `story/heart.json`,
  `MirrorMoment`). What is picked again and again is noticed (`Triggered`,
  `Heart.leaning`).
- **Three walks through the doctor's own eyes.** The gate on the first
  morning, the corridor at three on the first night, and the walk to a family's
  door (`EyesWalk`, `GateWalk`, `NightWalk`, `FamilyWalk`, `story/walks.json`).
  The first two have rooms of their own (`WalkScreen`). Hold the button or the
  up arrow to walk, drag to look; answers are 1 to 3. A walk stops and waits by
  itself, and nothing in it can be missed for good.
- **Moods.** Eight colleagues have one each day (`Moods`, `story/moods.json`):
  glad, tired, cross, low or restless (or just fine), from the hospital's seed,
  what the doctor did to them lately and who they are. `WardMoods` shows it in faces and stances on the
  ward, the Team page has a line for it, and now and then somebody acts on it
  without being asked (24 acts, on a `MomentCard`).
- **For the test players and the picture tool.** `OwnEyes.hold` keeps mirrors
  and walks away; `Autoplay.look` and `Autoplay.walk_on` play them.

Checks: `tests/unit/test_heart.gd`, `test_walks.gd` and `test_moods.gd`, and
the `eyes` part of `tools/device_audit.gd` (every walk walked and every
feeling tried on by finger, on every device shape). Its `codes` part follows
the doctor from a lost code blue to the mirror and on to the family.

## Performance

Everything is built from small meshes, and each costs a draw call.
`StaticBatch.optimise()` runs at the end of each scene's setup and merges the
meshes that can never change into one mesh per group and material look,
coloured per vertex, so the scene looks the same (renders with and without
it differ in a fraction of a percent of pixels, along a few edges). It leaves alone anything a
script keeps in a variable, anything named or carrying metadata, hidden,
see-through or glowing meshes, and characters' joints, so doors, lamps,
blankets, faces and moving parts keep working. Scenes now draw 90 to 340
meshes instead of 170 to 640. `tests/unit/test_performance.gd` keeps each
scene inside a budget of meshes and triangles.

The game's own code (stage 28) costs under 1.5 ms a frame in its busiest
scenes: Ward 4 with sixty people about, casualty, the phone over the ward.
What made the difference:

- **Characters out of sight wait.** `AvatarRig._process` keeps its clocks
  running but only poses a character the camera can see (its chest within
  `REACH` of the view, `_on_screen`; one frustum is shared by everyone for a
  frame). The time it missed is owed and paid on the first frame it is seen,
  so it comes back into view mid-stride where it should be. With no camera
  (tests, tools) everyone is posed. The joints posed every frame are looked
  up once per build (`_find_joints`), and eyes are touched only when a blink
  starts or ends. Each character's clock starts somewhere new, so a ward
  doesn't breathe or blink as one.
- **The voice list loads at boot, on another thread.** `VoiceBank.warm()`
  (called first thing in `Main._ready`) reads the 1.8 MB manifest in the
  background; the first line anyone speaks used to stall the game while it
  was parsed. `reset()` and the first lookup wait for it.
- **The phone keeps its messages.** `PhoneBook.items` is rebuilt only when
  something it is made from changes (`_state_key`: flags, counts, the phone's
  own state, trust, experience, the name, the wall). The clock is not one of
  them, since `has_arrived` reads it; the HUD's once-a-second check no longer
  rebuilds a hundred messages.

Measure with `tools/profile.gd` (the busiest moments, one line each: the
game code per frame as mean, 95th percentile and worst, physics, draw calls,
objects, nodes and memory; draw calls only with a window):

    godot --headless --path . -s res://tools/profile.gd
    xvfb-run -a godot --path . --resolution 1334x750 -s res://tools/profile.gd -- ward,casualty

`tools/soak.gd` plays a new career from the title for 30 minutes (or the
minutes given), choices picked and tasks done by the bot, a few seconds of
every day through the real frame loop with the phone opened on some, and the
evenings in turn (parties, chai, the hostel, a call home). After each day it
notes objects, nodes, nodes left out of the tree and memory, and fails if
they climb past the baseline (`DRIFT`, `MEMORY_DRIFT_MB`):

    godot --headless --path . -s res://tools/soak.gd -- 30

`tools/playthrough.gd` plays a whole career the way one kind of player
would and writes a record of every day to a JSON file: the time spent
talking, walking and on tasks, every choice offered and the one picked,
every pop-up, everything that reached the phone, the evening, casualty's
patients and what changed in the save. PERSONA is "good" (the tests' careful
doctor), "first" (always the first reply, quiet evenings), "last" (always the
last reply, every party), "random" or "owl" (every evening row, no dinner, bed
as late as allowed). It is how the whole-game playthrough report was made,
and how a change is checked against whole careers (a choice with nothing said
before it, how often the doctor is tired, pop-ups a day):

    godot --headless --path . -s res://tools/playthrough.gd -- last 61 /tmp/last.json

`tools/name_audit.gd` is the soak with eyes on the player's name: it plays a
career as a doctor called just "Neha" (one name, as players type it) and
reads every label, button and line said, and fails on the sample doctor's
name ("Asha", "Verma"), a placeholder left unfilled ("{called}") or a
doubled title ("Dr. Doctor"). Lines are noted as heard with voices on (a
voice that can't say the name says "Doctor"); `AUDIT_VOICES=off` checks the
words as written. `AUDIT_NAME="Neha Sharma" AUDIT_FORM=first` tries a full
name used by its first half, where "Dr. Sharma" is wrong too. Running it as
`AUDIT_NAME="Asha Verma"` must FAIL, which proves it is looking.

    godot --headless --path . -s res://tools/name_audit.gd -- 30

A career begun before 1.18.1 had "Asha Verma" filled into the name box, so
some saves still say "Neha Verma". `PlayerProfile.needs_name_check` spots a
word of the sample name in a save without the `name_checked` mark (saves
from before 1.22.0), and Continue shows the name screen once (`Main.show_name`
with editing) to fix it or keep it. The pause menu's "Change my name" opens
the same screen.

## Training tasks

Each task in the skills lab is three pieces that stay apart, so the rules can
be tested without drawing anything:

- the rules (`game/training/*_task.gd`): what you can do, scoring out of 100,
  stars, the coach's lines and the notes on the score card;
- the 3D station (`game/training/stations/`): furniture, where people stand,
  the close-up camera, and how the task's state looks;
- the screen (`game/ui/training/`): buttons and panels that call the rules.

Time only moves through `tick()`, so the tests can play every station start to
finish in a fraction of a second. What plays by itself lives in `tools/` and
never goes into the app: `AutoPlayer` plays any task, well or badly,
`Autoplay` whole days, evenings and party games, `ShiftBot` casualty, and
`test_a_whole_career_from_new_game_to_junior_resident` plays from the title
screen to the promotion in a few seconds.

## Tests

```sh
godot --headless --path . --import
godot --headless --path . -s res://tests/run_tests.gd
```

Each `test_*` method in `tests/unit/` runs on a fresh instance. A test fails if
an expectation fails, if any engine or script error is logged while it runs, or
if its file does not load. Pass `-- --only=lobby` to run only matching files.

Longer checks, run before a release:

```sh
godot --headless --path . -s res://tools/soak.gd -- 30 --lines=lines.json   # 30 minutes of career; every line said, by day
godot --headless --path . -s res://tools/device_audit.gd -- all             # every tap and button on every device shape
godot --headless --path . -s res://tools/name_audit.gd                      # the player's name, never the sample one
```

`lines.json` shows what comes round again: story lines should appear once.
`device_audit.gd` plays with real mouse events at each tap's place on the
screen and checks every button showing is on screen, clear of the notch and
home bar, and not under a panel. Every scrolling list follows a finger from
anywhere on it, buttons and cards included (`TouchScroll`, which watches
every control as it joins the scene).

## Screenshots

```sh
xvfb-run -a godot --path . --resolution 1688x780 -s res://tools/screenshots.gd -- shots iphone
xvfb-run -a godot --path . --resolution 2048x1536 -s res://tools/screenshots.gd -- shots ipad
```

On a Mac or a desktop with a screen, drop `xvfb-run -a`.

## Every screen shape

Scenes are framed on an iPhone on its side (19.5 by 9). Every 3D scene's
camera is a `FitCamera`: scenes set `designed_fov`, and on a screen
narrower for its height (an iPhone SE, a Mac window, an iPad) the camera's
real field of view opens up so it shows as much across as the iPhone does
(at most 75 degrees), refitting when a Mac window is resized. Tags for what
the player must reach next (the next skills lab station, the door home, the
person to meet in the lobby, the ward's places) are pinned: off screen or
under a panel, they wait at the nearest clear edge with an arrow and take a
tap. A message from the walk is put away when a task opens, so it never
sits over the task's panels. test_screen_fit and test_skills_lab check six
screen sizes.

## Rendering choice

The game uses Godot's **Compatibility** renderer on every platform. It runs on
every supported iPhone and iPad, it is light on battery, and it is the renderer
CI can draw with, so the screenshots match what the device shows. Real-time
shadows are off; characters and furniture have soft contact shadows instead
(`LowPoly.shadow_blob`). Faces are flat-shaded on purpose.

## CI

`.github/workflows/ci.yml` runs on every push and pull request:

- **Linux:** downloads Godot, runs the tests, renders iPhone and iPad
  screenshots, and on `main` publishes them to the `screenshots` branch.
- **macOS:** exports the iOS Xcode project with Godot's templates and builds
  the iPhone and iPad app with code signing turned off. (Godot's simulator
  library is Intel only, so CI builds the real device app instead.)
  It also exports the Mac app (universal, ad-hoc signed), checks both
  architectures and the signature, starts it headless for a few seconds to
  make sure it boots cleanly, and uploads it as the `DoctorsWorld-mac`
  artifact.
