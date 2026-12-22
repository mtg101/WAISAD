# WAISAD: Golden rules

What every plan, design and change is checked against. If something breaks one, it's wrong, however well it scores.

1. **Whatever the player narrates happens.** Anything they describe, the world shows. Nothing quietly becomes the nearest thing on a list: concrete isn't a moor, a hairpin isn't a gentle bend.
2. **Rough and right beats polished and wrong.** An AI-made, low-res version of what was asked for is always better than a generic thing.
3. **Build ways to build, not lists of things.** Code owns primitives: shapes and parts, surfaces, scattering, paths through space, particles, light and sky, the traveller's path. The model owns content: what concrete looks like, how tall a wall is, which things fly. No word lists, menus or content rules in code; code keeps only safety limits (it fits, it can be built, the road doesn't run over itself), never taste. `tools/list_check.py` holds today's old lists to a register that may only shrink.
4. **The model understands; code doesn't second-guess it.** When the model gets something wrong, fix the asking, the model, or its training, never with a rule in code.
5. **Never make the player wait.** Hide the work: journeys, corners, tunnels and fog cover what's being made. Things appear at once, rough, and get better in front of the player, so they can watch the world they describe being made.
6. **Everything is narrated.** The player moves only by saying so; the right stick only looks round. Stopped at a place, the view may circle a thing picked to inspect it (Russell, 22 Dec): the traveller stays where they are, and nothing in the story changes.
7. **Measure, don't guess.** Every change to what the AI does is measured before and after, on tests that ask what was meant. Measure to decide what's next, not to polish: a measurement that wouldn't change the next step isn't worth a night.
8. **Claude pushes it further.** Suggest ideas towards these rules, not just what's asked, and say when we're going round in circles.
9. **Try the whole thing first; improve after.** A new idea gets the quickest version that can be played or seen end to end before any part of it is tuned. A round of improving gets its stopping point set before it starts (a night, a number of tries, a score); when it's reached, or when the next gain wouldn't change what we try next, stop and move on. Polishing a part of something nobody can try yet is going round in circles.
10. **The game never calls Claude.** Every model the game uses runs on the player's PC: playing never calls Claude's API or any paid online model, and never costs tokens. Claude helps build it: writing the code, reading blind, judging, marking exams, and labelling narrations to train our own models.
