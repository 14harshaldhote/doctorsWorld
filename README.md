# Doctors World

*Congratulations, you're a doctor now. Nobody checked whether you were ready.*

You spent years learning the names of bones. You graduated. Your family cried,
mostly about the fees. Now a letter says you start Monday at Riverside City
Hospital, a place where the lifts are slow, the coffee is worse, and everyone
already has an opinion about you.

Doctors World is a small, chunky, fully 3D story game for iPhone, iPad and
Mac. You make your doctor, walk the corridors, talk to people who talk back,
and try to climb from terrified intern to Chief of Medicine without killing
anyone. Or at least without killing anyone important. Then the shift ends,
technically, and your mother wants to know if you've eaten.

> Every patient, illness and hospital in the game is made up. This is a game,
> not medical advice. If you're actually unwell, put the phone down.

## Where it stands

The whole career is built. Convocation to the corner office, and then the
corner office keeps going. For ever. Like a mortgage. Every line is written
and spoken, every rank is playable, and the hospital keeps making fresh
patients for as long as you keep turning up.

What it isn't yet is in the App Store. That needs Apple's paid developer
account, which costs money, which junior doctors famously don't have. Until
then you can play it on a Mac, or put it on your own iPhone or iPad from a
Mac (see [Play it](#play-it)). The voices act now, too. Nobody delivers bad
news like a railway announcement any more, and the sarcasm arrives sounding
like sarcasm, which is more than can be said for most consultants.

## What you'll be doing

**Making yourself.** Skin, face, eyes, brows, nose, twelve hair styles, beards,
glasses, scrubs, a white coat you haven't earned yet. Spin yourself round and
admire the doctor your mother always wanted.

**Graduating, then immediately regretting it.** The story opens at your MBBS
graduation, follows you to the job letter, and drops you at the hospital door
on day one, still holding the letter like it might protect you.

**Walking around.** Tap the floor and you walk there. Tap a person and you go
and talk to them. The hospital is a real place you move through, not a menu
pretending to be one. Some rooms you see through your own eyes.

**Talking to people.** Nurses, senior doctors, rivals, patients, and patients'
families, who have done their own research. What you say changes what they
think of you, and they remember.

**Learning on the job.** Training tasks teach you the moves you'll later need
for real, like reading a monitor, picking the right instrument, or noticing
the thing the patient didn't mention.

**Operating.** Eventually someone lets you into theatre. An AI surgical team
works around you, a nurse hands you instruments (please ask for the right one),
and the patient's heart rate tells you how it's going.

**Meeting the patients.** Every patient has a story: a teenager who lied about
how it happened, a mother who won't leave the corridor, an old man who has
outlived three of his doctors and intends to outlive you.

**Running casualty.** A red door at the end of the ward, a waiting room that
never empties, and a clock that keeps going while you decide who's dying and
who's just loud.

**Carrying a phone.** Chats, calls, lab results, the pager and a family group
that never sleeps. The hospital doesn't stop while you scroll. Neither does
your mother.

**Having a life, technically.** Chai in the canteen, a hostel room, video
calls home and the occasional party, until the pager remembers you exist.

**Hospital politics.** Who gets the good cases, who gets blamed for the bad
ones, and why the head of department suddenly wants to be your friend.

## Climbing the ladder

Experience comes from good decisions and successful operations. Experience
gets you promoted. Promotion gets you harder patients and more blame, which is
how you know you're winning.

| Rank | What it means |
| --- | --- |
| Intern | You can walk, talk and panic. |
| Junior Resident | People start asking for your opinion and then ignoring it. |
| Senior Resident | Night shifts. Fewer staff. Same number of emergencies. |
| Surgeon | Your own operations. Your own complications. |
| Head of Department | Meetings. So many meetings. |
| Chief of Medicine | Everything is your fault now. Congratulations. |

## Play it

**On a Mac.** Every change to the game builds a fresh Mac app. Open the
[latest successful build](../../actions/workflows/ci.yml?query=branch%3Amain+is%3Asuccess),
scroll to the bottom and download **DoctorsWorld-mac** (you need to be signed
in to GitHub, and it's about 400 MB, most of it people talking). Then:

1. Unzip it, then unzip what comes out (GitHub zips the zip, as a treat), and
   drag **Doctors World.app** into Applications.
2. Double-click it. macOS says it can't check the developer, which is fair,
   because nobody paid Apple to vouch for us. Click **Done**.
3. Open **System Settings > Privacy & Security**, scroll down to the line
   about Doctors World, click **Open Anyway** and confirm.

After that it opens like any other app, and it remembers where you were.

**On an iPhone or iPad.** Until it's in the App Store, it goes on through a
Mac with Xcode and a free Apple ID. A free ID's install stops opening after
7 days, so you plug the phone in and run it again once a week, like a
prescription. Your save stays put. The steps are in
[docs/DEVELOPMENT.md](docs/DEVELOPMENT.md#run-it-on-your-iphone-or-ipad). It's
built to run smoothly on phones as old as the iPhone SE (2nd generation), and
every phone gets exactly the same game.

**Controls.**

| To | On a Mac | On an iPhone or iPad |
| --- | --- | --- |
| Walk | Click the floor (WASD or the arrow keys in the lobby and skills lab) | Tap the floor |
| Talk to someone | Click them | Tap them |
| Move a conversation on | Click, Space or Return | Tap |
| Pick a reply | Click it, or press 1 to 9 | Tap it |
| Get your phone out | P, or the Phone button | Swipe up from the bottom, or the Phone button |
| Put Ward 4 on your table | T, or the button in the Menu | The button in the Menu |
| Stand in the theatre yourself | Step in, during an operation. Drag to look, WASD to walk | Step in, during an operation. Then walk |
| Pause | Esc, or the Menu button | The Menu button |

## Everything in it

Here's the lot, roughly in the order it happens to you, so you can decide how
much of your life to give it.

### The first three days

- The title screen: the hospital at dusk, an ambulance, a doctor wandering about.
- A cold open: two black cards from your third day, so you know exactly how
  badly this is going to go before anyone hands you a degree.
- Name your doctor and choose whether people call you by your first or last name.
- The avatar creator, with every option above and a doctor you can spin round.
- The opening, about a minute and a half, starring you. Convocation day: the
  dean reads out your name, the hall claps, your sister screams, your mother
  insists the hall is dusty. A few weeks later a letter arrives. Your mum asks
  whether you'll even eat properly there, and you get to answer (she remembers).
  Then Monday morning, an ambulance, and a very large building. Hold anywhere
  to skip it, if you're the kind of person who skips weddings too.
- Day 1 in the hospital lobby. Dr. Meera Iyer meets you at the door with a
  coffee (hers) and a pager (yours), and notices you're late. Then you walk
  around, meet Sister Grace (who notices everything), and say hello to the
  waiting patients, who have been waiting since before you were born.
- Conversations with replies. Pick how you answer and people trust you more,
  or less, and a little meter shows you exactly how badly that went.
- People move when they talk: hands, shrugs, nods, turning to look at whoever
  is speaking, and lips that keep time. Nurses gossip by the vending machine
  whether you're listening or not, though you only catch it if you wander
  close.
- Day 2, the skills lab. Six stations, three trainers, and a sign promising
  that everything you break is plastic. Scrub in without touching your face
  (you will want to). Read a patient monitor before Dr. Iyer reads you.
  Interview Mr. Kumar, who is Dr. Iyer in a terrible mood, and find what
  could kill him in five questions. Learn the instruments, then call for them
  while Tom waits with his eyebrows. Put in an IV line with hands that won't
  stay still. Stitch a cut neatly, because patients judge you by the scar.
- Every task is scored out of 100 with up to three stars, and the score card
  tells you exactly what you did wrong and why it would have mattered.
  Try again as often as you like; only your best counts, and only
  improvements earn more XP. Finish the four that theatre needs and Dr. Iyer
  has news about tomorrow; the IV line and the stitching are there for the
  keen, and come back later as drills for everyone else.
- Day 3, your first operation. Rohit, nineteen, has appendicitis and finals on
  Thursday. His mother has diagnosed gas. You get his consent anyway, and how
  you handle her decides whether she trusts you or the internet. Ask the right
  questions (he's been hiding the pain for a day, he's allergic to something)
  and they come back to save you later. Wait too long and his appendix makes
  its own decisions.
- Theatre 2: scrub in, then the time-out, where the board says the wrong side
  and someone has to say so. Call for instruments from Tom, who hands you
  exactly what you asked for, even when it's wrong. Trace the incision, hold
  the wound open, find the appendix, clamp it, cut it. Something will go
  wrong (bleeding, a crashing blood pressure, an allergic reaction) and Dr.
  Khan will tell you so in a voice you will hear in your sleep. Count the
  swabs before you close, because "probably all of them" is not a number.
- Do well and Rohit is fine. Do badly and Dr. Iyer says "My hands" and takes
  over, and then you get to explain that to his mother. Afterwards Dr. Iyer
  tells you what she really thought, and the next morning the pager tells you
  how he's doing.

### The ward, Days 4 to 8

- The surgical ward. Six beds, a trolley in admissions, a side room everyone
  wants, and an X-ray viewer that hums. Sister Grace runs the handover; Dr.
  Iyer runs you. A pager card tells you who's next.
- Five patients, each with a story. Mrs. Lakshmi Pillai has pain under her
  ribs and a secret her son doesn't know, and he's on a video call asking.
  Kunal, an influencer with a sore wrist, is filming you and would like the
  side room. Little Aarav swallowed something round and shiny: read the
  X-ray and decide whether it's a coin that can wait or a battery that
  can't. Mr. Joseph Fernandes, 81, has a blocked bowel and a family who
  disagree about what he wants, and nobody has asked him.
- Examining patients, a new skill: tap where to look, listen or press, be
  gentle where it hurts, and decide what's wrong. Reading X-rays: the front
  view, the side view, a closer look, and then a decision a child depends on.
- The night on call. The lights go down, Mrs. Banerjee can't sleep, and at
  two in the morning an unknown motorbike rider comes in bleeding while the
  monitor counts. Press on the right place first. Then his phone rings.
- Bed politics. Mr. Vikram Malhotra, the administrator, needs two beds by
  tonight and would like a doctor to agree with him. Whether you check each
  patient, refuse, or hand the beds over comes back to you when Dr. Anand
  Rao, the head of surgery, asks what you saw this week.
- The review. Dr. Rao reads the week back to you, the letters arrive, and if
  you've earned it you finish Day 8 as a Junior Resident. Experience shows
  your level; rank comes from being promoted. The next morning is an
  ordinary day, which is somehow worse.

### Junior Resident

- Eight months later. The pager no longer makes you jump, mostly, and the
  cases come with real operating theatres attached. The team walks you in,
  gowns up, and Dr. Khan briefs you with whatever you did or didn't ask on
  the ward.
- Deepa cut her hand on a broken glass while cooking, and the glass is still
  in there somewhere. Find it before you find a tendon. Did you ask about her
  last tetanus jab? The time-out board will.
- Mr. Bansal was admitted overnight by Dr. Sethi as a kidney stone. Examine
  him properly and you find a pulsing lump that is very much not a stone.
  Skip it and he collapses at noon, and everyone wants to know who saw him
  last.
- Your first keyhole operation: Mrs. Ansari's gallbladder. Put the ports in,
  fill her belly with gas (between 12 and 15, not "a bit more"), find the
  green pear under the liver and keep well away from the duct that looks
  exactly like the one you want.
- The department meeting, in a seminar room with a projector and a photo
  nobody remembers posing for. Dr. Sethi presents "his" case. It was yours.
  Speak up, ask him an awkward question, or let it go and watch it come back.
- Raju, a builder with a stuck hernia, arrives at the same moment as a board
  member's mother with heartburn and opinions. One of them is an emergency.
  See the wrong one first and you'll see exactly what fifty minutes does to a
  loop of bowel.
- Every operation is random, and every case can be easy, hard (ask for a
  hint, pay for it in points) or extreme (the board is wrong, two things go
  wrong at once, and nobody is giving you hints).
- The review, with Dr. Rao, Dr. Iyer and an empty chair. Yours. They
  remember the hand, the lump, the credit and the VIP, and if you've earned
  it you walk out a Senior Resident.

### Senior Resident

- A year later. An intern of your own, Dr. Zoya Qureshi, who is keen,
  terrified, and writes drug charts at three in the morning. Teach her,
  watch her, or throw her in. She remembers which.
- Mrs. Gomes, eighty-one, broke her hip and would like someone who doesn't
  whisper. Her son drove five hours from Pune to sign things on her behalf.
  She is perfectly capable of signing them herself, if anyone asks her.
- Check Zoya's drug chart before it reaches a patient: a dose a thousand times
  too big, an antibiotic she's allergic to, a blood thinner nobody stopped.
  Tap the line, say what's wrong, and sign. Accuse a correct line and she'll
  explain, politely, why you're wrong. Miss the blood thinner and you'll meet
  it again in theatre, where it's much redder.
- Fix her hip with Dr. Bhatt from orthopaedics. Read the X-ray, line
  the break up, and put a guide wire through the middle of the bone, not the
  joint, then a screw and a plate. Measure twice. The bone doesn't care how
  confident you sounded.
- Your first night in charge of the whole floor. Mr. Nanda's pulse is
  climbing after his bowel operation. Whether Zoya calls you at eleven or
  sits on it until one depends on what you taught her on Monday.
- Two in the morning, a scaffolder falls two floors. Find the bleeding you
  can't see, then open his belly with Dr. Sethi and decide: save the spleen,
  or take it out. Mind the pancreas. It's right there and it holds grudges.
- The M&M meeting, where doctors talk about what went wrong. Zoya presents.
  Someone gets the credit. Then a budget vote: a surgical robot, or a second
  doctor at night. You were alone on Tuesday night. Dr. Rao lets you decide.
- The review, again. Same table, different chair. Earn it and you walk out
  a Surgeon.

### Surgeon

- Three months later. Your name on the theatre door, in capitals, laminated
  by someone who should have been doing something else. Pick your own team:
  the scrub nurse who's been awake since yesterday and swears he's fine, or
  the new one who counts like a bank cashier. The anaesthetist who reads
  everything, two hours from now, or the quick one who reads the notes in
  the lift. Both choices come back to bite you, in different places.
- Mrs. Kurup, sixty-four, can't stop being sick and hasn't passed wind since
  Friday (she'll tell you, at length). Open her belly, follow the swollen
  bowel down to where it goes flat, and find what's been strangling it.
  It's a swab. From her last operation. In 2004. In this hospital.
- The 2004 notes have a name on them, and it's your boss's. He asks you,
  nicely, to write "adhesions". You can stand beside him while he tells her
  the truth, let him tell it, or do as he asks. The board reads lab reports
  more often than he thinks.
- A city bus comes off the flyover and you're the senior surgeon on the
  floor. A new puzzle at the ambulance bay: check each casualty in order
  (can they walk, are they breathing, how fast, how pink, can they squeeze
  your hand) and tag them red, yellow, green or black. The loud ones grab
  your sleeve. The quiet ones are the ones who die. Hard puts the numbers
  right on the line; extreme takes the nurse's hints away.
- Dr. Rao retires, and the Head of Department job is you or Dr. Sethi, who
  has done the management course twice and mentions it. The interview panel
  includes a retired judge. She can tell when an answer's been rehearsed.

### Head of Department

- Six months later. Dr. Rao's old office, a door that sticks, and
  everybody's problems before your own. The nurses are voting on a strike,
  the Dean is retiring, and a private chain called CarePlus has sent Dr.
  Sameer Kapoor to look round. He finds the paper charts charming, the way
  people find old cars charming.
- Mrs. Rekha Sinha taught Hindi for thirty-one years and had her gallbladder
  out on Dr. Sethi's new "home by evening" scheme. Three days later she's back,
  yellow, feverish and correcting your grammar. Ask the right questions (yes,
  she's allergic to penicillin), then go back in through the same keyholes:
  wash out the bile, wait for the fresh green trickle, and decide what's
  leaking. A clip that slipped, a tiny duct in the liver bed, or a burn on the
  main duct, which needs a drain and a very long talk.
- Dr. Sethi would like you to keep it quiet until after Friday's board vote.
  You can tell her today, tell her together, wait, or write it up as "a known
  complication". She marked homework for thirty-one years. She knows copying
  when she sees it.
- Strike day, and a new puzzle at seven in the morning with Sister Grace: who
  nurses whom, with half the staff on the picket line. Each patient needs so
  much nursing, and each nurse has a limit. Drips only go to nurses allowed to
  run them (not the agency one). Infected wounds and chemotherapy patients
  never share a nurse. A confused patient needs a nurse with time to watch
  him. The student doesn't get the heaviest patient, however keen she is.
  Easy marks the mistakes, hard charges for Grace's hints, and extreme gives
  you ten patients and a Grace who keeps her hints to herself.
- At midday you find out what you got wrong: a drip that ran dry, a fall, a
  swab from everyone. Then Mr. Malhotra offers twelve CarePlus agency nurses
  by four o'clock. At five the picket line comes in out of the rain, and you
  find out what the nurses think of you, to your face.
- The board votes on a new Chief of Medicine: you, or Dr. Kapoor and his
  three videos. They remember the leak, the rota and the picket line, and the
  chair has questions she already knows the answers to.
- The last day. Choose your Head of Surgery, meet your own intern on her first
  morning (you know exactly what to say; someone said it to you on Day 4), and
  stand at the X-ray viewer at the end of the day while Dr. Iyer and Sister
  Grace tell you where everyone ended up. Rohit builds bridges. Dr. Rao grows
  roses. Then the pager goes off, because it always does, and the ward carries
  on without an ending, the way wards do.

### Chief of Medicine, for ever

- Then you're the Chief, and it never stops. The first week is a casebook of
  people you already know, now on the other side of the bed: Mrs. Banerjee
  with a cut arm and a tin of biscuits, Mr. Malhotra's teenage son (and Mr.
  Malhotra, with demands), Tom on his own operating table, Salim from that
  night years ago, Mrs. Mehra and her phoning son, a CarePlus day case with a
  belly full of bile, and finally Sister Grace, who has been hiding a pain for
  a month and is furious you noticed.
- Every day brings a hard call: the night nurses' budget, a drug company with
  a cheque, cameras at the door, a family with a lawyer's card. Your answers
  move three numbers (staff, money, and whether the town trusts you), and
  every fifth day the board reads them back to you, slowly.
- Fourteen kinds of hard call, and you'll see every one before any comes
  back: somebody
  important wants to skip the queue, the antivenom runs out in snake season,
  a resident falls asleep at a red light, the scanner dies, the television
  wants a hero, and Dr. Kapoor drops by with a proposal and a smile.
- Things go wrong, as they do in an Indian hospital, usually at once. The
  lights die in the middle of an operation. Two Ramesh Kumars, one
  gallbladder. A corridor full of grieving, furious relatives and one cousin
  filming. The blood bank has nothing, so the whole family queues up to
  donate, including the uncle who came straight from a wedding. An insurance
  form with a misspelt surname and a waiting period nobody read. A snakebite
  at three in the morning, a fever ward with five families and two units of
  platelets, and inspectors in the car park with thirty minutes' notice.
  Every one is rolled fresh from the facts (which blood group, which band,
  what he drank at 7:30, which snake), so you can't learn the answers, only
  the rules. On hard there's a clock. On extreme there's a clock and nobody
  will help you. Every third day as Chief, one of them happens again,
  differently.
- After that the days are made fresh every morning, for as long as you can
  stand it: a night rota from a ward full of different patients, crashes on
  the highway, a simulator case in front of interns who are placing bets on
  you. Every ten days the town grows and the hospital gets busier: patients
  turn faster, puzzles stop going easy on you, and the board raises its bar.
  There are milestone days, cake included. There is no last day. That's the
  job.
- No two weeks are the same, which is not a compliment. Some weeks the rains
  come and the highway turns to glass. Some weeks it's the festival: rockets
  in fists, a crush at the gate, and half the staff on leave. Some weeks a
  water main bursts and the stomach bug fills the beds and empties the nurses'
  room, and you have to keep it away from everyone who can't fight it. Each
  one costs you something, every morning, until it's over.
- Strangers walk in, too: an engineering student with an exam at nine, the
  man who delivers your gas cylinders, the tea lady from the bus stand, your
  head nurse's old headmistress, a piano teacher who fell over her cat, a
  lorry driver who walked in with a split spleen, an old tailor who inspects
  your stitches, and a bus conductor who came in on her own bus. Once you've
  operated on them, the interns get them in the simulator. Forever.
- Every day ends on a card with your winning run, how close the next review
  or board report is, and a line about tomorrow, which is usually worse.
- Nobody says the same thing twice. Not Dr. Iyer at rounds, not Mrs. Rajan
  at the board, not Mani at the counter. Once a line has been said to you,
  it has been said; the people around you find something new to complain
  about or they keep quiet, which in a hospital counts as a miracle. Even
  the patients vary: every illness can be told three different ways, so the
  fifth kidney stone of the week doesn't recite the first one's speech.
  The second time two Ramesh Kumars turn up, Grace has a new opinion about
  it; the fifth time, she has run out of opinions and just says "Correct."
  Instrument calls and swab counts do repeat. Tom will not stop counting
  swabs for your entertainment, and you wouldn't want him to.

### After hours (17+)

- From Day 9, the hospital has a night side, and it is not a rom-com. Tell
  the game whether your doctor is a man or a woman, once, and a colleague of
  the other sex starts building up to asking you for something casual. A
  night nurse of your own sex falls for you more quietly. What you answer
  decides who you become: the fling, the engagement, the side room with the
  door that doesn't lock, the wedding eve.
- There's a consultant who uses people, a pharma rep who trades in more than
  samples, a radiologist with a secret, a junior who asks the Chief the same
  question you once had to answer, and a gossip page called Riverside
  Confessions that knows everything and is run by the least likely person in
  the building. It keeps coming back long after Day 28, because so does real
  life. Nothing explicit is shown; a card says what happened, and the
  consequences say the rest.

### Casualty, the clock, and the wall

- Casualty. There's a red door at the end of Ward 4, and behind it four
  cubicles, six plastic benches and a triage nurse who has seen it all,
  twice. People walk in off the street all day: a sprained wrist, a tummy
  bug, a man who is definitely not having a heart attack (he is). Tap
  someone, they lie on a trolley, and you ask, examine, order tests and
  decide, while the waiting room gets longer and the sickest get worse.
  Every career has its own hospital, so your Tuesday is not your friend's.
- The clock runs. Half a hospital minute every second you stand about,
  and the story doesn't wait: leave a page unanswered for an hour and you
  arrive late, it costs you, and people notice. When the story's done you
  hand over and go home, or you don't, because casualty is right there.
- Patients that never run out. Fifty-seven real illnesses, the kind India
  actually gets: heat stroke, scrub typhus, a swallowed coin, a dog bite, a
  scooter versus a stray. Some show up late because they tried Eno first
  (four times). Some are on blood thinners. Some are pregnant and haven't
  mentioned it. Some are "only drinking at weddings" and smell like the whole
  baraat. A toddler's mother answers for the toddler, a Googler has read
  three websites, a bargainer wants only the tests that are really needed,
  and a teenager is sarcastic at you while actively unwell. Ten patient
  voices, names from every corner of the country, and people you treated
  weeks ago walk back in: with something new, worse because you got it
  wrong, or with a box of kaju katli because you didn't. Every so often a
  mystery fever goes round town. It is made up for the game and the game
  says so, loudly. What you do about it is not.
- And sometimes they die. Not often, and usually not for no reason: you sat
  on someone until they crashed, you treated a number instead of a person,
  you nodded while Sister Priya read a drug back for the wrong cubicle. The
  lab rings with critical results, and now and then the result is wrong: a
  burst sample, somebody else's sticker, a sodium of 13 typed by a finger
  that was busy elsewhere. Repeat it or treat it. Some mornings the night
  team's handover forgets a bed. And some patients come in already past
  saving, which is nobody's fault and helps less than you'd think.
- After a death you go to the relatives' room and choose how to say it:
  plainly, in medical words, or by sending the nurse. They'll remember
  which. Then the name goes up on the wall by the desk, and nobody takes it
  down. If it was your fault, Dr. Iyer texts you about Friday's M&M. Bring
  the notes, not excuses. The first name goes up on Day 5, and there is
  nothing you can do about it, which is the point.

### Everything is remembered

- The diary. Every night, before the lights go out, your doctor writes a
  page. Not you: them, in their own dry voice, about your day. The code
  that didn't come back, by name. The relatives you sent the nurse to
  tell. The chai with Priya, the call home you skipped for the fourth day
  running, the 1 AM bedtime they'll pay for in theatre. Every answer you
  gave in the story gets its sentence, and no sentence is ever written
  twice in a career. The first lines show on the lights-out card. The rest
  is in the Diary app on the phone, for when you want to feel something.
- Grief. Deaths stay with your doctor. A code you ran weighs more than a
  name you heard on the pager, and your own mistake weighs most. It costs
  sleep (you lie awake doing the code again, and in your head it works),
  it comes up in the morning, and it shows in the diary. Chai with a
  colleague helps. A call home helps more. Scrolling in bed does not,
  which you knew.
- The wall remembers. Tap a name on the wall and you get what you wrote
  about them that night. It doesn't get easier. That's not a bug.
- The ward has a name for you. Order six tests on everyone and the lab
  boys will have one. Keep the hostel light on till two and the night
  staff will have another. Priya or Tom will let it slip one morning,
  with a straight face, and it sticks until you earn a worse one.
- Your locker door sticks. It always has, Grace says, in a voice that
  knows whose locker it used to be. Some mornings there is a folded page
  behind the back panel, in someone else's handwriting, signed M.K. Read
  them in order. Ask nobody. Nobody will answer anyway.
- The casebook, on the same app: how many of the fifty-seven illnesses
  you have actually met, codes run and won back, operations, the names on
  the wall, the patients who came back with sweets, and every name the
  ward has called you behind your back.

### People who remember

- The corridor talks. Walk past people and they bring up what you actually
  did: the code you ran on Tuesday, the relatives you made Priya tell, the
  night you left at nine and somebody else stayed. Help someone and they say
  so. Refuse them and they also say so, in front of others.
- Trust opens doors. A colleague who likes you texts a warning before the
  crisis lands, covers when you're late, steps in at a code. One who doesn't
  gives you a handover so short it counts as a threat.
- Thirty moments that come when your record calls for them (the first name
  on the wall, three deaths in one shift, the day you fall over and Tom
  draws a chalk outline round the spot), and forty-eight firsts, one a day
  at most: a monkey stealing a stethoscope, a baby given your name (the
  middle one), a patient turning a hundred and still complaining about the
  food, Grace humming when she thinks nobody is on the ward yet.
- Once a month Dr. Iyer sits you down for morbidity and mortality: your
  worst case, out loud, in front of colleagues who are relieved it isn't
  theirs.
- Families write back. Weeks after a death or a save, a text arrives from
  someone you'd half forgotten. They hadn't.
- Some patients aren't telling the truth about how they got hurt. The ones
  who were beaten, poisoned, or wrote a letter first. You can miss it. Most
  doctors do.
- Early on, Dr. Iyer hands you a sealed envelope and says to open it when
  you're Chief. What's in it was written about you on Day 3.
- Old answers close doors. Say the wrong thing as a junior and, years later,
  a scene you'd have had simply happens somewhere else, without you.

### Something to lose

- The race. Varun keeps score, so now the game does too: points for right
  calls in casualty, codes brought back, crises handled, operations won and
  families told in plain words, and points off for every death. A named
  prize each month (a parking spot, the Goa conference, a fellowship), and
  from Day 35 a rival whose Monday reels give away more than he means to.
- The hospital has three meters: the staff, the money and the public. They
  drift. Leave one low for two mornings and it sends a bill: the nurses at
  the gate, the town on the morning news and then at your gate, or Mr.
  Malhotra asking you to bring a chair because the account is empty.
- From Day 58 the board votes on you every thirty days. Lose and you are out
  for ten days while Dr. Bhatt sits in your chair. His first decision is
  always the lobby fountain. Win the next vote and you come back to whatever
  he did.
- Wrong calls in a crisis leave marks that people remember on the days that
  matter.
- The City Times prints your hospital's week on its front page, and never
  the same story twice.
- Things go wrong once each and stay gone: a transfer that shouldn't happen,
  a call from Varun's past, an intercom that leaks, a generator on the third
  Thursday.
- The map has secrets. The roof chair is always warm. One shelf in records
  is dusted and nothing else is. The old wing smells of diesel on certain
  days. A door in the basement has no number. Nobody will explain any of it.
  You can work it out.

### The phone talks back

- Ward 4 has a group chat. It argues about whatever happened today, and
  every few days it runs a poll: the night shift's official biscuit, what to
  call the balcony pigeon, the best place in the hospital to cry. Your vote
  counts, and the result happens.
- Riverside Confessions, the gossip page, posts anonymous confessions about
  the hospital. Every third one is a clue. Work out who is writing them and
  you may get to say so to their face.
- People reply to what you said. Days later, sometimes. With receipts.
- An unknown number texts now and then. It goes quiet for one week in
  particular. That's a clue too.
- Mum calls. If you don't pick up, she texts, and the texts get longer.
- At 2 AM, sometimes, it's Zoya. She can't sleep. Neither, now, can you.
- Scrolling in bed is a trap with a real feed: one more post is fifteen more
  minutes, and theatre at eight remembers every one of them.
- Invitations arrive in the afternoon. Not turning up is an answer, and
  people take it as one.

### Hands that learn

- Codes stop being the same code. A family watching from the doorway. A
  three-year-old, with smaller hands and a different count. A signed form
  that says stop, which is the hardest instruction in the building. And one
  morning, someone you know.
- Drills come from your own week. Get a plan wrong on Tuesday and Dr. Iyer
  brings the case back on Sunday, step by step, in a tone you'll remember.
  Zoya asks you to teach her six things. The plastic patient in the skills
  lab is never quite where you left it.
- The trolley run changes by the day: in the dark, through a strike, through
  a crowd, at night. Varun's weekly time is pinned in the group chat.
- Casualty shows instead of telling: a patient going downhill slumps, the
  alarm goes, a nurse waves. Get three right calls in a row and Priya
  notices.
- Small replies. When someone talks too long, you can nod along, glance at
  the clock or raise an eyebrow. They notice. They answer. They remember.
- A quick-talk setting for people who read faster than doctors speak.

### The Chief years

- Day 28 reads your record. A careless, dangerous career is shown the door
  by Mrs. Rajan. Any other gets Dr. Kapoor's offer from a shiny private
  chain, and a doctor the ward trusts gets a third answer: going back to
  Ward 4. Stay, and the Chief years go on. Go, and the career ends with a
  page written from what you did, and the next doctor finds your old diary
  in the locker.
- Monthly goals. On the first morning of each month Dr. Iyer asks what the
  hospital should be better at by the next one. She checks.
- A Chief's year: the rains, an outbreak, the festival, exam season, the
  inspectors, an election. Each season opens with a scene at your desk, new
  every year for three years.
- Stories from your record: a family's complaint that grows into a hearing,
  Dev Malhotra back with a plan, Dr. Saxena's first operation read against
  yours.
- Operations that go wrong in new ways. A lump nobody expected. A tube that
  slips. Before theatre you ask for consent, and how honestly you ask is
  remembered the next morning at bed four, along with the lab result.
- The door with no number in the basement opens, if you have read the right
  pages and can count. What Grace keeps down there is worth the trip.
- Somebody keeps giving the hospital money. Green ink, no name. The clues
  add up. Nobody will ever say who it is.
- Quiet days have small scenes now: a kettle that keeps disappearing, a cat
  in records that has been there since 1998, a coffee machine that only
  makes hot water and still charges for coffee.
- The Team button opens the team: everybody you've met, how far they trust
  you, and what they say about you once you've left the room. It changes as
  you do. You weren't supposed to see it.
- Every answer you give comes back somewhere, including the ones you hoped
  nobody heard. And no two strangers at Riverside share a name any more,
  which is statistically suspicious and much easier on the nurses.

### Ward 4 on your table

- The board has bought a scale model of Ward 4. On an iPhone or iPad, point
  the camera at a real table and the hospital stands on it, the size of a
  chessboard, with everybody still working. Walk round it. Lean over it.
  You are now management.
- It isn't a photo of the game. It is the game. Tap the tiny floor and the
  tiny you walks there. Patients still get worse, at one fortieth of the
  size and none of the discount.
- Lean in close to somebody and you hear what they're thinking. All of them.
  Dr. Iyer, the man in bed two, yourself. You will wish you hadn't.
- Look at the back of the model. Somebody left a note there, for people who
  look at the back of things.
- There's a cat in it. It is never in the same place two days running. It
  has opinions about being found.
- No camera, or no intention of giving a hospital your camera? The model
  stands on a drawn desk instead, with chai that isn't yours. Same model,
  same cat, same thoughts. That's what a Mac gets too.
- What the camera sees never leaves your phone and is never kept. Neither
  are most doctors.

### The theatre, from the inside

- Press Step in during an operation and you're standing in it. Life size,
  first person, your own gloved hands in front of you. The patient on the
  table, Dr. Iyer across from you, Tom at his trolley, Dr. Khan behind the
  drape with his crossword. The doors shut before anybody is cut
  open, because this is a hospital and not a bus.
- On an iPhone or iPad the theatre stands on your own floor. Point the
  camera, tap, and walk round it. Lean in and you lean in. Turn round and
  there's the heart monitor. Your sofa is also there. It has not scrubbed.
- The bed looks for its own space. Not in the wall, not in the sofa, not
  where nobody has looked. The team and the trolley do the same, which is
  more than can be said for visiting hours.
- Drop a tool and it lands on your real floor, bounces, and stays there. Tom
  hands you a clean one. Tom also counts.
- It works outdoors. Paving is good, a lawn is not, and everyone on the team
  has something to say about operating under a tree.
- Nobody hands an intern anything. Dr. Iyer says what she needs, and you go
  to the trolley and get it. What you're allowed to touch depends on what it
  says on your badge: an intern gets the retractor, the suction and the
  swabs. Anything sharper, you ask first. Reach for the scalpel in your first
  week and the room goes very quiet, briefly, before it gets funny.
- Get to Surgeon and it goes the other way. You look at a thing, tap it, hold
  out your hand, and somebody else does the walking. This is what
  all those years were for.
- Practice theatre, on the first screen. Theatre 2 after hours, a rubber
  patient, the full team, a different operation every time. Nothing counts.
  Dr. Iyer still minds.
- No camera, no space, or a Mac? The same theatre comes with its own walls.
  Same team, same trolley, same rules about the scalpel.

### The patients, up close

- Open somebody's card in casualty and press At the bedside. Now you're
  standing there. They're life size, they're lying down, and they'd like to
  know what took two hours.
- On an iPhone or iPad the bed stands on your own floor, with its head to
  your own wall, the way beds have stood in every ward ever built. Talk to
  them at the head. Lean over their chest to listen. The tests are on a
  trolley at the foot, and the notes are on the clipboard, in your
  handwriting, sorry.
- Whoever came along finds your sofa and sits on it. Come over and they give
  it back, which is how you know it's a game.
- The light is your room's. Switch the lamp off and you're on nights. Put
  headphones on and the monitor beeps from where the monitor is, and the
  complaining comes from where the patient is.
- Sometimes a heart stops in the waiting area. Then they're on your floor,
  and you're kneeling next to them, counting. You can stay standing if your
  knees have done their own night shifts.
- Outdoors it's a free health camp: one bed, one canopy, one queue. The word
  "free" is doing a lot of work in that queue.
- Finished with one? "Who's next?" There is always a next.
- No camera, or a Mac? The bed brings its own cubicle. Same patients, same
  complaints.

### The ward round, in your living room

- Everyone the story puts in a Ward 4 bed now lies in yours. Rohit, Mrs.
  Pillai, Mr. Fernandes and his two children who agree on nothing. Press At
  the bedside once and every bed after that comes to you.
- They look at you when they talk. You look at them when you answer. It's
  called bedside manner, and until now you've been doing it from the ceiling.
- To examine somebody, lean in over the place and hold still. That's it.
  That's what the six years were for.
- Sit down. On something of yours, close to the bed. They notice. Everyone
  notices differently, and not one of them says thank you.
- The family stands on the other side of the bed, where families have always
  stood, exactly where you needed to be.
- Anyone with an opinion walks over from the desk to give it to you in person.
- Night on the ward and broad daylight at your place? One of you is on the
  wrong shift. The game will mention it.
- Outdoors, the beds have been wheeled out for some air. There's paperwork.
- No camera, or a Mac? The ward brings its own walls, and a stool.

### Your own safety, for once

- The patient is made up. Your furniture isn't. Before the camera comes on,
  the game asks you to clear two steps of floor, stay away from stairs and
  balconies, and put a light on. You can also stay seated, and the theatre
  comes to you.
- Walk and your real room shows through. Walk fast, or backwards, or too far,
  or up or down a step, and the theatre gets out of the way and waits. So
  does the patient. No clock in the game ever needs you to hurry across a
  real floor.
- Walk up to a real cupboard and it shows you the cupboard. Keep walking and
  it stops you. It has seen what comes into casualty after that.
- A real person in the picture, and everything sharp goes down. You can't
  operate on your brother. You can't even point. If somebody wanders into the
  theatre, the whole operation waits for them to leave, like in a real one.
  The cat gets a warning.
- Outside it asks for flat ground, stops you before a kerb, and suggests
  somewhere quieter if half the street keeps walking through your patient.
- After a quarter of an hour on your feet it tells you to sit down. Ten
  minutes in the sun. Listen to it. It is the only thing in this hospital
  that will ever say that.
- Settings has a Safety page: your room, your eyes, breaks, what this game
  won't teach you, and who to ring if any of the story is close to home.
  That last part has no jokes in it. The long version of how it all works is
  in [docs/SAFETY.md](docs/SAFETY.md).

### Things that fall over

- Code blue. From Day 6, somebody in casualty stops breathing while you're
  the only doctor free, and the camera drops into your own eyes: your
  hands, their chest, Sister Priya with the trolley. Push too gently and
  she says you're tickling them. Push properly and you may hear a rib,
  which happens, and you keep going. Read the rhythm, shock the ones that
  want shocking, and never a flat line, however much the films lie. You run
  it until they come back or until you call it, and if you call it, the
  family is waiting outside, and you are the one who goes.
- No porter. From Day 5, a patient who needs theatre or ICU may have no
  porter, because Bablu is on his chai break, again. So you push the
  trolley yourself: forty-four metres of corridor, doors that open on you,
  a wheelchair, an aunty who is already filming, and a wet floor that turns
  a hospital trolley into a curling stone. Theatre notices how long it took.
  Everyone notices.
- Tired doctors drop things. Grace's chai. A pile of files she has kept
  straight for thirty-one years. Never more than once a day, and the nurses
  never forgive you in the same words twice.
- Car-park cricket. On some evenings, after the canteen and before it
  shuts, the night staff play one over in the car park, gully rules: the
  dustbin is the wicket, over a wall is out, and a ward window is out plus
  an apology. Touch as the ball arrives, flick where you want it, flick long
  to loft it. The Medical Superintendent's car is worth four runs and, the
  next morning, a circular. You will find this out.
- Theatre gets hands-on: tissue that tears if you pull too hard, blood that
  pools until you suction it away, stitches that hold or don't.
- The monsoon gets into Ward 4. Buckets under the leaks, puddles on the
  floor, a yellow sign that will be knocked over, and a slip if you're too
  tired to look where you're walking.
- And when a family crowds the ward door, the crowd pushes. Say the right
  things and they go home quietly. Say the wrong one and the drip stand
  goes over, followed by the dustbin, followed by your afternoon.
- You finally have a body of your own, which is more than the hospital
  gives most people. Squeeze past Priya in the aisle and your shoulders
  touch, and she will have views on your lane discipline. Clip the drip
  stand and it wobbles; run into it and it doesn't. Your coat flaps when you
  hurry, your stethoscope swings when you stop, and after three hours'
  sleep you sway on the spot like a ceiling fan on its last screw, and the
  hand you put out to steady yourself sends the files flying.
- And sometimes you go down. Wet floor, no sleep, feet gone: flat on your
  back, staring at a ceiling fan that also doesn't work, then up onto one
  knee and back on your feet before anyone can find their phone. Skip
  dinner after a night like that and, once in a long while, you faint.
  Sister Grace will feed you biscuits and watch you eat them.
- Your hands have jobs now too. You push the ward doors open with a palm on
  the plate and wait the half second for them, because the hinges are older
  than the Dean. At the nurses' desk you lean a hand on the counter like
  you own the place, which you don't. And when the wet floor takes your
  feet, you grab the nearest bed or the counter. Half the time that saves
  you. The other half, gravity wins anyway.
- Your body talks back. After three hours' sleep the edges of the world go
  soft every so often, like a phone camera that gave up. Lose a patient,
  tell a family, lose a code, and for a minute or two the room loses its
  colour, a headache throbs at the edges in time with your heart, and
  everyone sounds like they're talking from the next ward. Running to a
  crash, you can hear your own heart. In theatre after a bad night, your
  hands shake, and you can see them doing it. Every button and line of text
  stays perfectly sharp, because you still have work to do. Obviously.
- And the faint is now the real thing. The colour drains from the edges in,
  the ward closes down to a tunnel with stars round the rim, sounds go far
  away, your ears ring and your heart slows right down. Tap in time and you
  sit on the floor with your head between your knees like a sensible
  person, which you are not, or it goes black. Then you come round flat on
  your back: dark red behind your eyelids, a slit of blurred light, a
  ceiling fan that still doesn't work, and Grace's face leaning in, her
  voice underwater at first, then much too clear.

### The phone

- Swipe up from the bottom of the screen (or press P on a Mac) and there it
  is: Chats, Calls, Lab results, the Pager, a Feed and Photos. Mum wants to
  know if you ate the poha. Dad forwards a good-morning flower with a quote
  about the present. Your sister wants your room. Varun posts reels about
  his parking spot. Rohit's mother asks if he can have ice cream, a retired
  postmaster sends you a photo of a blue tin that is not biscuits (it is
  never biscuits), and someone types a message at 23:10 and deletes it. Lab
  reports land on it. People casualty sent home text to say thank you. Your
  mother calls at exactly the wrong moment, because that is her gift.
- A map of the hospital, so "I got lost" is no longer a medical excuse.
- A Radio app, with a new request most days.

### Drama, feelings and songs

- The shift has a sense of drama, like a TV show that knows when to cut to
  an advert. After a hard stretch the hospital lets you breathe: Sister
  Grace puts chai in your hand, Dr. Sethi tells a joke so bad the patient in
  cubicle four laughs, the hospital radio takes a request. After a long
  quiet stretch an ambulance remembers you exist. And in the middle of the
  worst moments something stupid happens, because it always does: a goat
  walks through casualty, an uncle films the crash call for the family
  group, a man in a very white kurta announces that he knows the local MLA.
  The defibrillator does not care.
- A few times a week something gets to you instead. An old man with a photo
  of his wife propped against the water jug. A child who watches you wash
  your hands for a long time and then asks, very quietly. Sister Priya in
  the sluice, rinsing a bedpan that is already clean. You choose what to do,
  and sometimes, days later, someone texts to say what it meant.
- Your colleagues have lives, apparently. Needs, goals, rotas, mothers,
  weddings. Every so often one of them walks up on the ward and asks you for
  something: cover for an interview, a reference, a quiz before an exam. What
  you say gets remembered, and they text you how it went. Badly, sometimes.
- There are songs. The night nurses have one about the night shift, the
  canteen has a jingle about its dal, and Riverside FM, the hospital radio
  broadcasting from a broom cupboard on the second floor, has RJ Bunty and a
  roast called "Doctor, Doctor". The words run along the bottom of the screen
  like a music video, so you can sing along, which nobody asked you to do.

### After the shift

- After a day on the ward you get an evening, which is like a weekend but
  shorter and you still smell of Betadine. It starts in Mani's canteen,
  where whoever is on late is having chai. Sit with one of them for gossip,
  a little trust and a tip for tomorrow, which turns up again in the morning
  because nobody expected you to remember it. The canteen radio takes
  requests, mostly from RJ Bunty.
- Then the hostel room: one bed, one phone, and a packet of biscuits that has
  seen things. Video call home and Mum, Dad and Anu all talk at once, about
  your food, your posture and a rishta nobody asked for. Eat something real,
  read up on tomorrow, or scroll until it is somehow one in the morning.
  Everything costs time on the clock, and when you go to bed decides how you
  slept.
- Sleep badly and the morning tells you so, and so do your hands. In theatre
  they shake, and everything you hold shakes with them. Going to bed hungry
  counts too. Your body keeps receipts.
- Don't call home for a few days and Mum starts texting. She doesn't repeat
  herself. She escalates. After that she gets on a bus and walks onto Ward 4
  in the middle of your shift with a steel dabba of rajma, in front of Sister
  Grace, who has questions.
- Some evenings are parties. Hostel night with your batch, Diwali on the
  terrace, Sister Grace's birthday (she doesn't do birthdays, there is a cake
  with her face on it), Dr. Khan's wedding reception and Dr. Rao's farewell.
  Each one has a game: carrom on a board with a crack in it, antakshari
  against the clock, a dance-off you tap in time with the dhol, or a speech
  in front of everyone, one line at a time. Win or flop, people remember.
  Skip one and they remember that too.
- Dr. Varun Khanna, your batchmate, took the CarePlus job, the CarePlus car
  and a twelve-foot hoarding of his own face at the highway signal. Every
  month you race him on XP earned, not on promotions, so you can't win by
  turning up to a review. He has good days, bad days and a podcast. Lose a
  patient and he gets a push. He will tell the WhatsApp group either way.
  After weeks of texting you about his car he finally turns up in person,
  exactly as advertised. The shirt is linen, so no hugging.
- And the pager goes off in the middle of a party, because the hospital has
  never once respected your social life. Go back in and you miss the cake.
  Stay and someone notices.

### Something every day

- A 60-second case every day, the same one for every doctor in the
  country, because suffering is better shared. One emergency, three
  questions, one minute, twelve kinds: a sugar that's too low or too high or
  not the problem at all, a child swelling up after an injection, a stroke on
  the clock, an ECG, a baby whose grandmother has stopped all milk "to rest
  the stomach", a kerosene stove with toothpaste on the burns (of course),
  the Diwali wheeze, a fit that won't stop (sometimes at 34 weeks), a bump on
  the head you'll have to score out of 15, a bottle from the shed with a
  beetle on the label, a shivering grandmother and a constable cooked at a
  signal in May. It opens on your very first day, the moment Dr. Iyer has
  met you.
  Easy on Monday, hard by Thursday, extreme at the weekend, because that's
  when casualty is. Play every day for a streak. Miss one and it starts
  again from one, and Dr. Iyer will know. Then share it on WhatsApp: the
  case number, which steps you got right in plain words (no emoji, we're
  doctors, not influencers), your time and one line of self-roast, and
  never what the case was, so your batchmates can't cheat. They will try.
- A weekly mystery: one patient nobody can diagnose, a new clue every
  weekday, and one guess all week. Guess on Monday for a lot of XP and the
  risk of looking silly, or wait for Friday and be sure, like a consultant.
  A monsoon fever with very specific calves, a farmer who keeps coming
  back, a man whose stomach cramps two scans and a "gas" couldn't explain,
  feet that tingle for a reason that isn't "just age", a buffalo farmer's
  fever that waves, a Kota student whose hands shake for a reason that isn't
  exams, and a whole lane in Bengal with the same spots. Sixteen of them, so
  you'll be wrong in new ways for months. Get it wrong and
  the explanation is waiting for you anyway, smugly.
- Twenty-four badges, each with a line that stops it going to your head: five
  crises without a slip, a perfect minute, a mystery solved on two clues,
  ten operations in a row, a month ahead of Varun. Earned once, kept for
  good, worth nothing, wanted badly.
- Letters. The people you looked after write to you, and what you did
  decides who writes and what they say. Rohit writes from home, or from the
  ICU. Aarav sends a crayon robot. Mrs. Mehra sends tea, or a copy of her
  complaint to the board. Some people don't write at all, and their space on
  the wall stays empty, which is its own kind of letter. Twenty-four places
  on the wall, and the last one is a hundred days away.
- Homework. Between every day from the end of your first operation to the
  start of Day 28, you stop in the skills lab for one station: the monitor,
  a drip, a row of stitches, the instrument tray or the sink. It takes a
  minute or two and pays XP just for turning up, more for stars and more
  for beating your own best, and more again the higher you climb. You can
  skip it. Tom will know.
- The history drill brings a stranger each time, not just Mr. Kumar: a man
  with a stent and an opinion, a woman whose period is late and who is
  allergic to gloves, a seventy-four-year-old who did not trip, and a car
  salesman with one kidney and a fever. Five questions. Choose well.
- Things you didn't know you wanted to know: every training score card ends
  with a true story from medicine, and Dr. Iyer, Sister Grace or Tom reads it
  to you out loud. Catgut was never cat. The first proper heart tracing
  machine weighed 270 kilos and needed five people and buckets of salt
  water. Rubber gloves exist because a surgeon fell for his scrub nurse.
- Turning up pays. Open the game on a new day and there's XP waiting, more
  for every day in a row for a week, and more the higher you've climbed. Miss
  a day and the streak starts again, like every good habit.
- A career map, because apparently you need a map to know you're lost. Every
  rank from Intern to Chief is a stop on the road: the ones you've done, the
  one you're on with exactly what stands between you and the next (a review,
  a level, a board that reads reports slowly), and the locked ones teasing
  what's coming. Further down, the road splits into Emergency, the
  Children's ward and Heart, which are "coming", in the way a lift in a
  government hospital is "coming".
- Reminders, if you want them, and only if you say so. After your first day
  Dr. Iyer offers to page you when patients are waiting: a stranger in
  Emergency, the rains arriving, a winning run about to go cold. One a day at
  the hour you usually play, never at night, and after a week of silence
  from you, silence from them. Which is more than the real ones manage.

### Voices, music and how it feels

- Everyone talks out loud. Every line you can read, someone actually says,
  in their own voice, recorded for this game, and the words appear as
  they're said instead of racing ahead. Every sentence gets its own pace and
  pitch and a breath before the next, the way tired people actually talk at
  six in the morning. Dr. Iyer sounds like Dr. Iyer all game, and children
  sound like children. Your own doctor stays quiet: your lines and replies
  are yours to read, in whatever voice is in your head. The music ducks out
  of the way while anyone speaks. Too slow? Too fast? There's a setting. Too
  honest? No setting for that.
- They act. Every one of the five thousand-odd lines was directed before it
  was recorded: flat and slow when Sister Grace is being dry, big and mocking
  when Zoya is being sarcastic at you, gentle when someone's mother is scared,
  with a sigh, a chuckle or a gasp where a person would make one. Then every
  recording was checked by machine for the right words, the right voice, no
  glitches and a tune that fits the line, and made again if it wasn't. Some
  were made five times. They're actors now. They have notes.
- The people you meet first (Mr. Nair in the queue, Leela and little Aarav,
  and your own family on the phone) were recorded with ElevenLabs, so the
  first voices you hear sound like people and not like a lift. Your mother
  now sounds exactly as disappointed about your eating as she is.
- So were the ones who still sounded like a bus announcement: Nurse Neha
  (every count, every "Are you sure, Doctor?", every eye-roll you can hear),
  Dr. Bose, the Fernandes siblings fighting over their father, Rubina Ali,
  the three relatives who have spoken to a lawyer, and a small boy who wants
  to know if you're scared of blood too. Neha now sounds like she has
  counted your swabs and found you wanting.
- Sister Priya, who reads back every drug you order (and every wrong one),
  is acted by the bigger free voice model with an emotion dial, every line
  of hers longer than a gasp. She went from sounding like a ticket machine to sounding like
  a nurse on her eleventh hour who has seen your handwriting.
- They say Patil, Pune, paratha, pani puri and laddoos the way an Indian
  would, not the way a satnav would. Each fix was checked by a machine that
  listened to the word said both ways, which is more patience than most
  people have.
- They say your name. Type one of about seven hundred common names (Sharma,
  Iyer, Fernandes, Kaur, Khan, Das, Wang, most of a college register) and
  Sister Grace says "Dr. Sharma" out loud, mid-sentence, in her own voice,
  with exactly the warmth she has for you, which is some. A name the game
  hasn't learned yet gets "Doctor", on screen as well as out loud, so what you
  read always matches what you hear.
- Your name is yours. Careers begun before 1.18.1 started with a sample
  doctor's name already in the box, and typing over half of it left you as
  "Dr. Neha Verma" on your own coat. The game now spots a name like that
  once, shows it to you and lets you fix it or keep it, and "Change my name"
  sits in the pause menu for anyone who has had second thoughts, or a
  wedding.
- Words said right. "Hm" is a sound, not two letters. An IV is a drip, not
  the number four. 1998 is "nineteen ninety-eight", 270 kilos is kilos, and
  beta, paratha and dhol are said the way your mother says them. Every
  name the game can say was checked sound by sound, so a Dr. Deshpande isn't
  called something that gets the hospital reported.
- People talk the way people talk, not the way they write. More "na", fewer
  speeches. The seniors are sarcastic. The young ones are Gen Z: Zoya is
  lowkey a fan and highkey terrified, Dev Malhotra finds his father's budget
  voice so cringe, and Dr. Saxena's brain is a loading screen. Dr. Iyer had
  to ask what "it's giving" means. She regrets it.
- Music. A minute or more of each, so it doesn't loop in your head like a
  pager: a warm tune for the title, an easy one for the ward, a tense one for
  theatre (no drums: the heart monitor keeps the beat, and you'd rather it
  kept going), a lonely piano for the night shift, an urgent one for when the
  doors bang open, a sad one for when things go wrong, and a fanfare when
  you're promoted, which is the only time anyone in a hospital gets one.
  Buttons click, the monitor beeps with the patient's heart (lower when their
  oxygen drops, so you'll hear it before you see it), and good scores chime.
- Settings, from the title screen or the pause menu: separate volumes for
  music, sound effects and voices; reading lines aloud (off, slower, normal or
  faster); bigger text, which grows everywhere at once; Reduce motion, for
  people who'd rather the camera didn't swoop; a colour-blind-safe monitor in
  blue and orange with arrows, because "the red number" is not a diagnosis;
  and Battery saver, which older iPhones pick by themselves.
- Things move like they mean it: screens fade in, buttons push in when you
  tap them, score cards pop up and the stars land one at a time, and your
  promotion comes with confetti.
- People walk round each other, and round beds, walls and the side room's
  furniture, and wait their turn, which is more than most real corridors
  manage.
- Hard to get stuck. If the place you need is off the edge of the screen,
  its tag waits at the edge with an arrow, and tapping the bed, the patient
  or the floor beside them works too. Closing the game halfway through a day
  doesn't pay you twice, or promote you twice, which would be generous but
  wrong.
- Quick, even on an older iPhone. Nobody on the ward stops doing anything,
  but the people you can't see don't act for nobody, so the phone keeps up
  with sixty of them, and they don't breathe and blink in unison, which would
  frankly be a cult. Everyone's voice is looked up at the door, like a good
  receptionist, so the first line of the day doesn't freeze anything.
- Kind to your battery. Menus run at half speed, and when another app is in
  front the game drops to a crawl and the hospital waits for you. Nobody
  dies while you answer your mother.
- Room for the notch and the home bar on newer iPhones, and older iPhones
  have about half as much to draw, so the hospital runs smoothly on phones as
  tired as the staff. The sound plays even with the silent switch on, because
  the game has its own volume settings and you'd only turn them all off anyway.
- Fits any screen. An iPad or a Mac window is taller than a phone, so the
  camera steps back on those and you see the same width of the room the
  phone does: nobody stands just out of shot, and the Day 2 exit door no
  longer hides behind your task list like it owes someone money.
- On a Mac it's the same game in a window you can resize, with a mouse
  instead of a thumb. Space or Return moves a conversation on and the number
  keys pick your reply, so you can be rude to a board member's mother without
  touching the trackpad.

### Honest, and private

- Honesty, enforced. Edit your save and the game notices, puts the edited
  one aside and takes you back to your last honest save. Move the phone's
  date back to farm the daily case and nothing pays until the real date
  catches up. Shared results carry a check code, and "Check a friend's
  result" tells you whether your cousin really got 3 of 3 in 22 seconds.
  He didn't.
- A privacy policy, which is short because there's nothing to say: the game
  collects nothing, sends nothing and knows nothing about you except your
  doctor's haircut. It's in Settings, and in [docs/PRIVACY.md](docs/PRIVACY.md)
  for anyone who likes reading these.
- Acknowledgements, also in Settings: the free software it's built with
  (Godot, the Chatterbox and Kokoro voices, the fonts), every licence they
  came with, the ElevenLabs credit, and a thank-you to the night shift.

Screenshots of every screen are rebuilt automatically after each change, on
the [`screenshots` branch](../../tree/screenshots).

## For developers

Building, testing and running the game on a device are covered in
[docs/DEVELOPMENT.md](docs/DEVELOPMENT.md).
