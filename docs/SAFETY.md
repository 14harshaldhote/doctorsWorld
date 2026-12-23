# Keeping the player safe

What can go wrong for a real person playing Doctors World, what the game does
about it, and what it can't do. Written with 1.35.0, when the operating
theatre started standing on people's own floors, again with 1.36.0, when it
started noticing what else is there and went outdoors, with 1.37.0, when
casualty's patients followed, and with 1.38.0, when Ward 4's did.

The guidance followed: Google's advice for AR apps
([Keep the user safe](https://developers.google.com/ar/design/user/safety-comfort))
and Apple's Human Interface Guidelines on augmented reality.

## Walking about with a phone held up

| What can happen | What the game does |
| --- | --- |
| Tripping on something on the floor | A card before the camera starts: clear two steps each way, wires, toys, pets, small cousins. It comes up once each time the game is opened, and the camera stays off until it's answered. |
| Stairs, balconies, water, roads | The same card. The theatre can only be put down within 2.4 metres, not across the room or through a door. More than 3 metres from its middle, the game stops. |
| A step or a kerb down | Ground more than 13 cm lower ahead counts as an edge: the game stops before it. |
| A bed standing in a wall or a sofa | The bed goes only where the phone has seen clear floor, a doctor's width beside it included, and turns or moves over to find it. Amber squares are floor nobody has looked at, coral ones are taken. With no room, the seated version is offered. |
| Walking into furniture the theatre is drawn over | The real room shows through as soon as the player walks, more the faster they go. Within 1.3 metres of something real it shows through anyway, and a fast enough step towards it (0.55 metres a second) stops the game before they get there. |
| Walking into a real person | A person is always drawn in front of the theatre, never behind it. If one walks into it, the operation waits. |
| Pointing something sharp at a real person | Scalpel, scissors and needle go down while there's a person in the picture (within about six metres outdoors). Nothing in the game can be used on a real person: a tap on one does nothing but earn a remark. |
| Stepping where nobody has looked | Nothing is as large as life before the phone has seen a floor, so there is nothing to walk about in. After that, a word at the edge of the floor it has seen. |
| Running | Over 1.5 metres a second for a third of a second, the game stops. |
| Walking backwards | A word after half a metre, a stop after a bit over one. Nothing in the operation needs a step back. |
| Climbing on something for a better view | Phone higher than 2.05 metres: stop, and no carrying on until it's down. |
| Walking down a step | Phone 45 cm lower than at the start while walking: stop. |
| Kneeling for CPR | Somebody whose heart stops lies where the bed stood, on floor already known to be clear. Kneeling is asked for, slowly, and never needed: everything works standing. Compressions are a finger on the screen, so nobody leans on a phone or on the floor. The stops for walls, people and speed stay on, and wait in front of everything else. |
| Sitting down on a chair or a bed that isn't there | Sitting with a patient is the player's own idea of a seat: "on something of yours, close to the bed. This bed only holds people who aren't there." The hospital's empty chair and the doctor's stool are never drawn in a real room. |
| Leaning on a bed that isn't there | Examining needs a look from arm's length for under a second, never a touch or a reach across. A tap on the screen does the same. |
| Sitting down on somebody who isn't there | A relative takes a real seat only when the player isn't by it, and gets up when they come near. |
| A dark room | Under 60 lux for three seconds: "Put a light on before you take a step." |
| Hurrying because a clock is running | In a real room every clock in the operation waits while the player is away from the table, and nobody hands the tool over for being slow. |
| The phone losing its place, so the theatre drifts | The theatre goes away and the operation waits until the phone finds the floor again. |
| Tired arms, tired eyes, feeling sick | A rest after a quarter of an hour on their feet. Reduce motion takes the head-bob away. |
| A hot phone, or a flat one | A word when it's warm outdoors or under a tenth full. When it's hot the picture gets lighter to draw, and when it's far too hot the game stops until it has cooled. |
| A child on their own | The card asks for a grown-up in the room under 13. |
| Somebody who can't walk about, or has no space | "I'm sitting down": the operation or the bed comes small onto their desk, and nobody has to get up. It does that by itself for somebody who looks at their desk, or in a room with no space. "No camera" gives the drawn theatre. All are the same operation for the same marks. |

## Outdoors

A phone can't tell that it is outside, so the game asks first: inside,
outside, sitting down or no camera.

| What can happen | What the game does |
| --- | --- |
| Roads, water, open drains, terrace edges | Its own checklist: if a ball could roll into it, so could you. |
| A slope, a lawn, a heap of leaves | The ground is looked at for longer, and has to be one flat piece. If it turns out bumpy later, the game says so and offers to move. |
| Passers-by | Sharp things go down only for people within six metres. Three visits in four minutes, and it suggests somewhere quieter. |
| Sun on the screen | Bigger, solid signs with an outline, and darker shadows. |
| Heat | A rest after ten minutes, not fifteen, and a word when the phone is warm. |
| Being alone in the dark | The checklist, and the same stop for darkness. |
| Being sent somewhere | Never. Everything is within three metres of the bed, and the game doesn't know where the player is. |
| Playing in a car, bus or train | The first card says to stay seated. |

The stops are in `game/world/room_guard.gd`, what is known about the room in
`room_map.gd`, people and animals in `room_people.gd`, the words in
`story/inside.json` under "safety", and the tests in
`tests/unit/test_inside.gd`, `test_real_room.gd`, `test_cubicle.gd` and
`test_round.gd`.

## Tried on real walks

The numbers above were set on 60 recordings of people walking round a chair
or a bicycle with an iPhone, seven of them in streets and yards (Google's
[Objectron](https://github.com/google-research-datasets/Objectron), filmed
with the same floor finder the game uses). `docs/DEVELOPMENT.md` says how to
play them again.

- **Does the bed stay where it was put?** Of the 12 filmed walks where the
  real floor's height can be worked out, the middle one slid 2.5 cm and 11
  less than 7 cm. The twelfth was a yard full of leaves (28 cm), which the
  outdoor rule now turns down until the ground reads as flat.
- **Do the stops come at the right moment?** 6 of the 56 people who got a bed
  were stopped: three with something close ahead, four too far away (one of
  them both). The real room showed through an eighth of the time.
- **Does it notice things?** 48 of 51 chairs and bicycles, half of them in about
  a second.

## Everything else

- **Flashing.** The quickest lights are the ambulance (2.5 flashes a second,
  still with Reduce motion on), a car alarm (2) and the monitor's alarm
  (1.7). Three a second is the usual limit.
- **Privacy.** The camera's picture stays on the phone in one temporary file
  that is written over and then deleted. People and pets are found on the
  phone itself, as a place in the picture and nothing more: not who they are,
  how old they are or how they look. The room's shape, its light and the
  phone's movement are used on the spot and never kept. That goes for the
  sofa and the walls as well.
- **Learning the wrong thing.** The Safety page says it's a game and not
  medical training, and gives the emergency number. The acknowledgements
  say to see a real doctor.
- **The story.** People in it get hurt, by others and once or twice by
  themselves. No scene says how much of anything was taken. Any
  conversation can be skipped. After the hardest one, a note says who can be
  rung, and the Safety page keeps the numbers.
- **Reminders** are off until asked for, at most one a day, and never at
  night.

## Help numbers

Checked in December 2026. Check them again before each big release.

| Who | Number | Where it was checked |
| --- | --- | --- |
| Emergency, India | 112 | Government of India |
| Tele-MANAS, free, day and night | 14416 or 1-800-91-4416 | pib.gov.in, findahelpline.com |
| Childline, under 18 | 1098 | findahelpline.com |
| National Commission for Women | 14490 | findahelpline.com |
| Anywhere else | findahelpline.com | |

## What this can't do

- The game works out furniture from what an ordinary phone camera can follow.
  It misses glass, mirrors, wires, plain white walls, water and open drains,
  and anything it hasn't been pointed at. It misses some people too, above
  all from behind, close up or in the dark. The cards say so.
- It finds cats and dogs. Not cows.
- The recordings are of people walking round one thing. Nobody has yet
  played a whole operation on a real phone with these numbers, and none of
  the recordings is on grass or in rain. Whoever tries it first should walk
  slowly and say what felt wrong.
