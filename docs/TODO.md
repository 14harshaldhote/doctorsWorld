# Doctors World: TODO after 1.23.0

Asked for on 9 Dec 2026. Two goals: the player should **live the doctor**,
not just watch them, and the story should **change with every career**
while a few fixed moments keep the hook. Physics (12) starts right away;
the rest starts once 1.23.0 ships. Every rule still holds: no line ever repeats, every line makes sense,
every device gets the same game, the player's doctor stays silent, and every
voice is recorded and checked before it ships.

## Living the doctor

1. **Your own diary.** Every night the doctor writes one short page from
   what you actually did that day ("Day 5. Mrs. Raman died on my shift.
   Nobody blamed me. That was worse."). Over a career you read back your own
   story. Text only, so it needs no new voices.
   - [x] Pages built from the day's notable acts (deaths, saves, lies,
     choices, fights, after-hours nights) (1.28.0)
   - [x] Diary on the phone, readable any time; never the same page twice (1.28.0)

2. **Your feelings, picked by you.** At hard moments (bad news, the
   after-hours offer, a death) you pick how you feel: guilty, numb, angry or
   relieved. People notice later ("You've gone quiet since the Raman case").
   - [x] Feeling choices at the big moments, kept in your save (1.47.0)
   - [x] Later lines that react to them (1.47.0)

3. **A body you feel.** After a 30-hour shift the screen edges blur, your
   hands shake in theatre, taps feel heavy, a heartbeat rises during a
   crash. Chai, food and sleep fix it. The game already makes tiredness hurt
   your surgery; this makes you feel it instead of reading it.
   - [x] Blur, shake and heartbeat tied to sleep, hunger and stress (1.27.0; short nights add up since 1.27.1)
   - [x] Chai, food and sleep clear them; always fair and readable (food and
     sleep 1.27.1, the glass of chai on the ward 1.48.0)

4. **More scenes through your own eyes.** Surgery already is first person.
   Add the 3 a.m. corridor, the walk to the family waiting room, and your
   first day at the gate.
   - [x] Three first-person walks, working on every screen size (1.47.0)

## A story that changes with each career

5. **The spine keeps the hook.** A few big written moments always happen:
   first day, first death, each promotion, Grover, becoming Chief. Fewer
   than now, but stronger. What changes is how you get there: who stands
   next to you, who turned on you, which patient comes back. The committee
   scene plays differently if you covered for Priya than if you reported
   her.
   - [x] The five meetings and the last evening read your career: who comes to
     the door for you, or that nobody does (1.48.0)

6. **The web makes each career different.** Instead of a script for each
   day, a big deck of small story pieces, each with a trigger. "Priya has
   done five nights in a row" can lead to "Priya makes a drug error. Do you
   cover for her?" "You saved the rickshaw driver's leg" can lead to "his
   wife brings sweets, and later he drives you home the night your scooter
   dies." Every day the game picks the pieces that fit your career right
   now. Each piece plays only once.
   - [x] Story pieces with triggers, picked each day (1.48.0)
   - [x] The 32 late evenings follow what you did, in an order of each
     career's own (1.48.0)
   - [x] About 130 new pieces, written and voiced (1.37.0 to 1.48.0); more can
     be added to `story/web.json` at any time

7. **People remember, and they have moods.** Every character tracks how
   you've treated them, how tired they are, what they want and what they're
   hiding, and acts on it without you. Tom applies for your job. Your
   after-hours flirt moves on if you keep ignoring them. The nurse you
   shouted at asks for a transfer.
   - [x] Trust and mood for each main character, shown on the ward (1.47.0)
   - [x] Things they do on their own because of them (1.47.0)

8. **Consequences come back.** Every big thing you do is noted, and weeks
   later it returns. A family you lied to files a complaint. Riverside
   Confessions posts about your night out.
   - [x] A record of what you did that story pieces can call back (1.28.0)

9. **A storyteller that reads you.** The pacing director gets smarter. If
    you're winning too easily, a crisis comes. If you're losing badly, a
    warm, quiet evening. Then the pressure climbs again before the next big
    moment.
    - [x] Tension that rises and falls with how you're doing (1.48.0)

10. **Your own goal.** After Day 28 you choose what you're chasing: best
    surgeon in the state, cleaning up the hospital, love, or going home to
    open a clinic. The web feeds you pieces toward it, and the threads you
    ignore keep moving without you.
    - [x] Goal choice after Day 28, pieces for each goal (1.48.0)

## And one more: the game senses you

11. **The game senses you.** What you go through changes what you see and
    hear. After a tough moment (a death, a shouting match, no sleep) the world
    goes a bit blurry, a headache pulses at the edges of the screen, and
    sound goes dull and far away, so you hear people less clearly until you
    recover. The calmer you are, the sharper everything gets.
    - [x] A stress level fed by what just happened to you
    - [x] Blur, headache pulse and muffled sound that follow it
    - [x] Never hides what you must read or tap; works the same on every
      device

## Physics (asked for "as soon as possible", 9 Dec)

12. **A world that pushes back.** Godot's built-in physics, kept light so the
    iPhone SE stays smooth (few moving objects, they settle when untouched)
    and every device plays the same.
    - [x] **CPR and the defibrillator.** The chest springs back as you push;
      the body jolts when you shock (code blue in casualty, through your own
      eyes)
    - [x] **Collapses.** A patient or relative falls limp in the corridor
      (ragdoll) and you have to reach them (casualty first; corridors
      later)
    - [x] **Your body.** Exhausted, you knock over a tray, spill chai, drop
      files
    - [x] **Casualty trolley runs.** Push a stretcher through a crowded
      corridor to theatre, with weight and momentum; bump people, drip
      stands and doors
    - [x] **Cricket in the car park**, next to carrom (which already has its
      own simple physics)
    - [x] **Surgery that feels physical.** Tissue that gives when you press,
      suction pulling up pooled blood, stitches as real thread you pull
      tight, instruments with weight
    - [x] **Crowd and monsoon.** The angry crowd pushes at the door; floors
      flood and turn slippery

## Order

1. First: the record of what you did (8), the diary (1), feelings (2), and
   the endless scenes as triggered pieces (6).
2. Then: the body and the senses (3, 11), moods (7), the smarter storyteller
   (9) and the first new story pieces (6).
3. Last: first-person walks (4), the spine versions (5), goals (10) and the
   rest of the pieces.

Physics (12) runs alongside, starting now: CPR, collapses and spills first;
then trolley runs and cricket; then surgery, crowd and monsoon.
