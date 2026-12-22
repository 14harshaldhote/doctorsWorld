# Keeping the player safe

What can go wrong for a real person playing Doctors World, what the game does
about it, and what it can't do. Written with 1.35.0, when the operating
theatre started standing on people's own floors.

The guidance followed: Google's advice for AR apps
([Keep the user safe](https://developers.google.com/ar/design/user/safety-comfort))
and Apple's Human Interface Guidelines on augmented reality.

## Walking about with a phone held up

| What can happen | What the game does |
| --- | --- |
| Tripping on something on the floor | A card before the camera starts: clear two steps each way, wires, toys, pets, small cousins. It comes up once each time the game is opened, and the camera stays off until it's answered. |
| Stairs, balconies, water, roads | The same card. The theatre can only be put down within 2.4 metres, not across the room or through a door. More than 3 metres from its middle, the game stops. |
| Walking into furniture or a person the theatre is drawn over | The real room shows through as soon as the player walks, more the faster they go, and it's all they see when the game stops. |
| Running | Over 1.5 metres a second for a third of a second, the game stops. |
| Walking backwards | A word after half a metre, a stop after a bit over one. Nothing in the operation needs a step back. |
| Climbing on something for a better view | Phone higher than 2.05 metres: stop, and no carrying on until it's down. |
| Walking down a step | Phone 45 cm lower than at the start while walking: stop. |
| A dark room | Under 60 lux for three seconds: "Put a light on before you take a step." |
| Hurrying because a clock is running | In a real room every clock in the operation waits while the player is away from the table, and nobody hands the tool over for being slow. |
| The phone losing its place, so the theatre drifts | The theatre goes away and the operation waits until the phone finds the floor again. |
| Tired arms, tired eyes, feeling sick | A rest after a quarter of an hour on their feet. Reduce motion takes the head-bob away. |
| A child on their own | The card asks for a grown-up in the room under 13. |
| Somebody who can't walk about, or has no space | "I'll stay seated": tapping a sign moves the theatre instead of the player. "No camera" gives the drawn theatre. Both are the same operation for the same marks. |

The stops are in `game/world/room_guard.gd`, the words in `story/inside.json`
under "safety", and the tests in `tests/unit/test_inside.gd`.

## Everything else

- **Flashing.** The quickest lights are the ambulance (2.5 flashes a second,
  still with Reduce motion on), a car alarm (2) and the monitor's alarm
  (1.7). Three a second is the usual limit.
- **Privacy.** The camera's picture stays on the phone in one temporary file
  that is written over and then deleted. The room's light and the phone's
  movement are used on the spot and never kept.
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

- The game can't see furniture, glass doors, pets or people. It knows where
  the phone is, how it moves and how bright the room is, and nothing else.
- The limits above (speed, height, light, distance) were chosen by reasoning
  and tried on a pretend phone. They haven't been tuned on a real one yet.
  Whoever tries it first should walk slowly and say what felt wrong.
