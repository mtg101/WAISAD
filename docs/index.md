---
layout: default
title: Devlog
---

# Devlog

Notes on building [When All Is Said and Done](https://github.com/mtg101/WAISAD), newest first. Screenshots and clips go in `docs/media/`.

<!-- New entries go at the top, under this line. Template:

## YYYY-MM-DD: Short title

What changed, what was learned, what's next.

![caption](media/YYYY-MM-DD-name.webp)
-->

## 2026-12-23: The play checks

The "Then: improving" list kept growing with each playtest, so each issue now gets a short scripted play that shows it and a check that says whether it happened. A fix gets measured on the same play before and after, instead of waiting for the next playtest to stumble on it again.

- **Scripted plays:** autoplay can now say given player lines in turn (`--lines`) instead of the storyteller playing the traveller, wait for things to be made (`--settle`), and save a picture as each line settles (`--line-shots`). Ten plays in `data/play_checks.json`, one per issue: moving about in a village and adding a tower, towns on the road, footsteps, the same grass, the light after dusk, far things, a busy market, hawthorns and a crow, a train, a track on a hillside.
- **Checks from the log:** 13 small checks over the run log, mostly reading the storyteller's answers. Tried on the 23 Dec playtest's log, they caught the town's cottages and lamp posts on the road, footsteps on two layers at once, old things made whole while new ones waited, and the two lost readings. The expected things' sizes are logged now, so a "rolling fields" 300 by 400 m shows up as bigger than its scene.
- **Checks from pictures:** plays with questions run in a window kept behind. Their pictures go to the eye (Claude agents) under neutral numbers, one question each, and the answers come back into the report.
- **Three runs a play,** seen in 2 of 3 counts; one report, `reports/play_checks/<time>/report.md`. The checks' self-test runs with the tests and on GitHub.
- **Next:** built and tried on the fake AI while the retrain trains (the card's busy). The first live run is on the retrained storyteller after it's measured, before the next play; the picture plays haven't been tried in a window yet.

## 2026-12-23: The next retrain, stage 3: the answers

- **Readings:** the 1,206 kept from 23 Dec carried over to draft 49, each given its swells by Claude agents (912 level); 220 new narrations written by an agent for this retrain's findings (changing rides, a thing's parts, a big new place after a village, the land's shape, busy places, lived-in places, mixed sounds, the question's unclear places) and 25 from the plays since, answered blind by six agents: 226 kept, 15 turned down by the checks (a ride given as a thing, a place been to called new). 1,432 in all.
- **Expected:** of the 146 training answers with no sign of someone at work, two agents found 20 somewhere people live or work and added one; the rest are wild country. 333 of 480 now show someone at work.
- **Sound pick:** an agent checked the 184 mixed sounds' picks for the main sound: 7 changed.
- **The rest built again** from the readings and answered: 480 each of designs, expected, picture prompts, sounds and stand-ins asked, 142 place names, 2,271 kept with the 312 suggestion sets.
- **Too long to learn:** 356 readings run over 4,096 tokens (the longest 6,239), the busy ones most; 5,120 and 6,400 both ran out of the card in the smoke test, so 4,096 stays the limit and they're left out, though in play the storyteller now answers up to 8,192.

## 2026-12-23: The next retrain, stages 1 and 2: the measures, and room to answer

Russell asked for the next retrain straight after the storybook. It runs as a goal in stages, as on 23 Dec's first night: the measures, the question, the answers, training overnight, then measured and switched.

- **The measures:** today's storyteller measured twice on draft 49 (dev 68 and 70 of 102, beyond 30 and 28, facing 12 and 13, lived 10 and 12, land 11 and 11 of 16). The sound pick's judge was the old storyteller, which may favour its own kind of pick; a Claude agent judged 100 picks blind as a listener, and of three candidate judges the first trained storyteller (`waisad-storyteller-1`, neither the old one nor the new) agreed with it most, 85 of 100, catching all 25 rough or wrong ones. By it, today's storyteller's pick fits 926 of 1,483 heard things. And the 88 things the storyteller leaves silent, looked at by eye, are about 78 really silent: not a lean to train against.
- **Shorter answers, tried and kept out:** draft 50 let a thing leave out its defaults (one of it, still, no light), which halves a thing. Untrained, it lost twice (dev 59 and 57 against 68 and 70): told a field may be left out, the model left out what it shouldn't, stone circles as one stone and windmills that don't turn.
- **Room to answer instead:** the storyteller's context is 8,192 tokens now, set in the model itself, for 0.2 GB more of the card. The four busy places that all ran out at 4,096 (the village with two inns, the market, the harbour, the fair) all come back whole, 4 to 6 things each, in 8 to 16 s. The one before is kept as it was as `waisad-storyteller-3`.

## 2026-12-23: The storybook

A play now leaves a book behind: a page that grows as you play, so a play went somewhere (the concept's "storybook of the journey, written from what happened"). Russell chose the shape: a photo from the game, your words lightly told, a page that grows, one book a journey, a new page each visit.

- **A page a place:** each place stopped at gets a page with its name as the heading and what you said there, word for word. The way between two places is a page of its own. Going back to a place later starts a new page, so the book reads in the order things happened.
- **Lightly told:** once a way is done, the storyteller adds a sentence or two joining its lines up, in its own words, asked in a quiet moment (a narration stops it, and it's asked again after). Nobody waits.
- **A photo of each place as you leave it,** by then with its things made, and one after 45 s there in case the play ends there. The text box, labels and dot are hidden for that frame.
- **Where it lives:** beside the journey's save (`journey_…_book/`, a web page with its photos). Carrying on adds to the same book; deleting the journey deletes its book. "The storybook" on the pause menu opens it in the browser, and it's still there after you quit.
- **Tested:** 5 new tests on the fake AI. Headless runs draw nothing, so the photos and how it reads are for the next play.

## 2026-12-23: Music always playing

There's always music now. Before, a tune played only when the story said music was heard (a fiddler's jig); otherwise there was silence.

- **A backing tune for the moment:** with no music heard in the story, the music layer plays a tune picked for the scene, the way sounds are picked. The scene's own reading, time and weather go to the embedder, which shortlists the nearest of the 40 CC0 tunes already in the sound folder, and the storyteller picks one to suit the moment.
- **It never stops, and it changes as the scene does.** The tune playing is always offered first and kept unless another suits clearly better; "none" keeps it too. A tune heard in the story still plays instead while it's heard.
- **Tried live** (`tools/music_try.py`, 68 moments from the try-out narrations, carried from one to the next as in play): the tune changed 21 times among 9 tunes. Night got the night tune, snow the snow tune, rain a lonely rainy one, rolling fields and fens the pastoral one, dunes and the island the harp; most moments got "a calm tune for travelling the road". More tunes later (Russell), for the moods missing.
- **Tested:** 1 new test, and the old one now expects the music to go on when the fiddler stops.

## 2026-12-23: Land with shape

The ground beside the way is no longer always flat. Each ground's rise, which the storyteller has been asked for since draft 46 but nothing drew, is drawn now (`scripts/scene/scene_land.gd`).

- **How:** level for 6 m either side of the way's middle, then climbing smoothly to the rise said at the ground's far side, 160 m out (70 m round where the traveller ends), or falling where it's negative. Water stays flat.
- **What stands on it:** the ground, scattered things, every copy of a thing and its own patch stand on the slope. The way runs as it did.
- **No cliffs between scenes:** over a scene's first 60 m each side eases from the height the scene before left it at.
- **Only the number is drawn,** never the ground's words for its shape (golden rule 2).
- **Measured live** (`tools/land_try.gd`, six hilly narrations on the retrained storyteller): 5 of 9 grounds rose or fell where the narration said it plainly (a climbing lane +20 m, a ridge falling away −60 m, a brow ±15 m, a flat marsh level). Two gaps, for the asking and the retrain: a deep valley came back −40 m (falling away from the road, where its sides rise from it), and "gently rolling farmland" came back "low swell", 0 m. One number per ground can't say rolling.
- **Rolling land, a world fact** (Russell: like the weather): draft 49 asks how high the land's swells are round here (`swells_m`), the same as before unless the narration changes it, and tells the storyteller next time. The game draws them already: gentle swells past the verge, laid over the world so they run on from one scene into the next.
- **Draft 49 is the game's question now:** untrained, it scored 11 of 16 on a new "land" set of narrations against draft 47's 6 (downs rolling, the fen level, rolling kept; the fells and a moor still 0 m). Against this morning's draft 47 scores it looked worse elsewhere, but draft 47 run again in the afternoon scored the same as draft 49 (dev 68 of 102 both): the morning's 75 was run-to-run variation. Learned: two runs of each before calling a draft worse. The next retrain trains on draft 49.
- **Not yet:** side ways on slopes.
- **Tested:** 5 new tests on the fake AI. Not yet seen in play.

## 2026-12-23: A reply that runs out, kept

A busy place no longer comes back as "didn't catch that". In the playtest, the village with two inns, two pubs, houses round a square and a statue of the Mayor ran out twice, and nothing was drawn.

- **Kept up to its last complete thing:** the cut-off reply is cut back to the last point where everything open can close and the answer still fits (`scripts/narration/cut_reply.gd`). A thing half said at the end is left out, never guessed at.
- **What it never reached:** the light, the weather and what's heard stay as the scene before had them; lists it never reached are empty. Kept only if at least half the reply is.
- **The player is told:** "The storyteller caught most of that: it can only do its best." Logged as `language_cut`, with what was dropped.
- **Asked again only if nothing can be kept,** so nobody waits through a second try.
- **Measured live** (`tools/cut_try.gd`, four busy places twice each on the retrained storyteller): all 8 ran out and all 8 were kept, 3 or 4 things each. Left out: the harbour's lighthouse and fish market, the fair's horse ring and crowds. Before, all 8 would have been "didn't catch that".
- **Learned:** it's the context that runs out, not the reply's 3,072 tokens. The question takes about 3,000 of Ollama's 4,096, so a reply has room for about 1,000 tokens (about 3,000 characters, 7 s), and these replies reached the light before stopping. The shorter answers and the context are in the next retrain.
- **Tested:** 4 new tests on the fake AI.

## 2026-12-23: Doing a thing over

A badly made thing can now be made again. Russell asked for this during the playtest: the hawthorns came out as boxes and the train stretched, and making things has improved since many were first made.

- **How:** click "do over" beside a thing (or the ride) on the dashboard's world tab. Only there: X while inspecting was tried and taken out, too easy to press in play (Russell).
- **What happens:** it's designed again if it was designed, then given a new picture and new shapes, ahead of everything else waiting. The old shape stays drawn till the new one is ready, and the new one is kept for the next play.
- **New file names each time** ("_again1", "_again2"): the game keeps loaded shapes by file name, so writing over the old file would have kept showing the old shape.
- **Nothing in the story changes,** and nothing corrects the model: it's only asked again (golden rules 1 and 6).
- **Logged** as `do_over` with what was there, so the do-overs become a list of what making gets wrong for the next retrain.
- **Tested:** 1 new test on the fake AI. Not yet tried in play: that's under plan.md's Now step.

## 2026-12-23: The world, shown

The facts the game holds about the world can now be seen. Russell asked for this during the playtest, as what's drawn and what the storyteller is told had parted ways more than once: a train told it was on a road, the sky given as a far-off thing.

- **Where to find it:** on the dashboard (F1), now in three tabs (Russell): "World & status" (what each part is doing, and the world), "Build queue" and "Other stats". It was beside the full map in the game too, but too big there to play with, so it's gone from the game.
- **What the storyteller will be told next,** word for word. It's the same paragraph the prompt uses (`Language.situation`, split out of `Language.prompt` with the prompt unchanged).
- **What the game holds:** the clock and the sun, the weather and what's falling, where and the heading, the ride, the way and the ground with what's scattered, and the things here with how far each has got. Also what each sound layer is playing and for which words, and what's far off.
- **Read-only:** nothing in it changes the story. Each line keeps the words of the thing it's about, ready for do-overs, the next job.
- **Tested:** 4 new tests, one checking the "told" paragraph against the prompt itself.
- **Done:** Russell crossed it off after trying it.

## 2026-12-23: The first play of the retrained storyteller

Russell played the retrained storyteller from about 12:45 and crossed off six of its checks.

- **Lived in** looks better.
- **Only what flies flies away**, as far as could be seen.
- **The time changing doesn't make the traveller leave:** it tried to move the traveller on from a place, and the second look caught it.
- **Lights** come on and go out as they should.
- **Signs of work** aren't doing anything wrong, though the expected score fell. Crossed off for now.
- **Sounds** seem fine, though the sound pick's score fell. Crossed off for now.
- **The river stays put.**
- **Nothing is drawn twice.**
- **A change happens to the thing in view.**
- **A turn that names no direction still turns.**
- **A busy place fails:** a village with two inns, two pubs, houses and a statue ran past the 3,072-token reply twice, so it wasn't caught: the weak spot the morning page named.

The two losses stay noted, for the next retrain's answers.

Fixed at once: the text box stays ready after Enter, and the "Things made from pictures" option is gone (Russell: things are always made now; `--no-make` stays for long test runs). Decided: a reply that runs out is kept up to its last complete thing, after the world panel and do-overs, and the next retrain comes after those, with shorter answers.

The play also found eleven things, all under "Then: improving" in plan.md:
- **Making old things whole holds up what's just said:** the card spends 40 to 100 s on an earlier play's things, and a narration doesn't stop it.
- **Moving within a place walks the traveller out of it:** "we walk along the stone wall" came with a 200 m stretch, taking the traveller past the town. Russell would like a place to be an area you can move about in and add to.
- **"There is a wizard's tower in this town" drew nothing:** the reading put the tower in `only_mentioned`.
- **A steam train on a packed earth road.**
- **Expected "rolling fields" made as one solid shape** hundreds of metres across, with the train inside it.
- **A town's cottages and lamp posts dead ahead, "in a line"**, which put the street on the road.
- **Far things can't be seen:** they're drawn only as soft silhouettes, low and nearly the sky's colour, and the sea draws nothing at all. They aren't in the build queue and have no name with X.
- **The text box lets go after Enter.**
- **A long narration pushes the text box half off the screen.**
- **Footsteps heard twice,** from the ride layer and what's heard round the traveller, and **no overall volume.**
- **Hawthorn bushes looked like grey square panels:** the shape made whole from every side measured exactly 1 m on every side, where the first shape was round.

## 2026-12-23: The night's last stage: measured and switched

Every score was run on the storyteller as it was and on the retrained one, one after the other, with the card free. That took 07:13 to 08:10, with the sound pick run again for both. The retrained one is better on eight and worse on two, with designs one fewer. As the plan says, it was switched anyway: F5 plays it as `waisad-storyteller`, and the one before is kept as `waisad-storyteller-2`.

- **Better:**
  - The reading on all four sets: dev 70 to 75 of 102, beyond 23 to 30 of 36 (the lights and far things), facing 11 to 15 of 22, lived in 10 to 12 of 24.
  - Place names, 20 to 32 of 36. Made-up names came back once the questions were asked from the narration alone.
  - Placed sounds, 111 to 117 of the 138 things it never trained on.
  - Stand-ins, 27 to 33 of 40.
  - Picture prompts, 29 to 30 of 30.
- **Worse: expected, 15 to 10 of 28.** Mostly lived-in scenes with no sign of someone at work (12 against 7), and 6 near-empty answers. 146 of the 400 expected answers it learnt from had no such sign.
- **Worse: the sound pick, 780 to 720 of 1,483.** The two models pick differently on 540 heard things. The new one, given a mix ("ducks quacking, the carriage wheels"), picks the other half rather than the ride. The judge is the old model, which may favour its own kind of pick.
- **What's next:** both losses are under "Then: improving", for the next answers. Going back is one `ollama cp` if play says so. What's next is a playtest of the new storyteller.
- **One run failed:** the new model's first sound pick stopped when Ollama's embedder refused a batch with a 400, before the storyteller was asked anything. Run again, it went through.

## 2026-12-23: The night's fourth stage: training

The 4B trained on all 2,902 answers (181 too long for the game's context, left out; 340 held back), two passes, 5,804 steps in 5 hours 53 minutes from 01:15, about 3.6 seconds a step once warm, 9.4 GB on the card with nothing to speak of spilled. The loss over each 50 steps went from 0.69 at the start to 0.42 halfway and about 0.3 at the end. Put into Ollama as `waisad-storyteller-3`; measured against the storyteller before it next.

## 2026-12-23: The night's third stage: the answers

- **The readings:** 1,300 narrations (written, play, self-play, 94 of them with things round the traveller) asked in draft 47 and answered by 17 Claude agents, 40 at a time; 1,206 kept (93%). Of the 94 answers turned down, 58 disagreed with the movement labels (mostly ended still travelling where the label says staying or arriving), 10 put ground beside a stretch that isn't there, 9 had trees both as things and scattered. Two agents read heading back to a place as reaching somewhere new where all the others didn't; those two were set to not new, as the question says.
- **Every other question** built from them as the game builds it and answered by 12 more: 1,905 of 2,240 kept, the 135 placed sounds among them (2 failed; 333 more of the same, the same ride or sound asked over and over).
- **The place-name question had been built broken:** since the 22 Dec change that asks from the narration alone, the builder still handed it two values for one `%s`, so all 105 questions read `The narration: "%s"`. Two of the answering agents noticed and answered from the real narrations; the builder's fixed, the questions built again, and the join now turns down any question still holding a `%s`. The 21 Dec training's place names were built before that change, so this isn't what cost made-up names then.
- **Placed sounds learnt for the first time:** half the 276 things from play (135 with a shortlist) asked as the game asks which sound is the thing's own; 100 of 135 answered none (most things are silent, as the question says, so the new model may lean to none: the judge's check on silent things is what catches a wrong one). The other half is kept to measure on, so the before and after aren't on what it learnt, though near-twins (tufts of grass, tufts of grass and clover) fall on both sides.
- **Most readings were too long to learn:** the trainer left out anything over 3,584 tokens, set for draft 41; draft 47's question runs to 3,486 alone, so 824 of 1,206 would have gone. The limit's now 4,096, the game's own context (nothing longer can be answered in play): 195 still go, 40 of them among the 94 with things round the traveller, the very readings that teach this retrain's many-things fixes (so 54 of those are learnt). The smoke run fitted the longest in 9.3 GB of the card. Of 3,423 answers (1,206 readings, 1,905 other questions, the 312 suggestion sets), 340 are held back and 181 too long, so 2,902 trained on.

## 2026-12-23: The night's second stage: the question made clearer, and kept out

Draft 48 settled the 14 places the answering agents had found unclear (moving about inside a place is staying; heading back is travelling till you're there; the driver is part of the ride; what the player suggests happens). It measured worse twice. Written fully, the question grew by 1,100 characters, and the game's storyteller, loaded at Ollama's 4,096-token context, ran out of room for its reply: 8 of 24 lived answers cut off, against 1. Written in as few words, it ran out less but still lost on dev (72 of 102 against 75), beyond (23 against 25) and lived (10 against 12), winning only on facing (12 against 10). So draft 47 stays, and the retrain learns it; the unclear places, and the context that's nearly full, are under "Then: improving".

## 2026-12-23: The night's first stage: a sound judge that agrees with the eye, and the labels looked at

- **The placed-sound judge** called none of the 40 sounds the eye says fit a fit (a church's bells, a watermill's wheel): asked "fits, rough or wrong", the 4B said rough. Now it says first what a passer-by would hear from the thing, then fits or wrong: 54 of 66 with the eye (from 26) on the picks it was worded on, and 32 of 42 on picks judged after (the golden-rule reviewer: a score on the wording's own set isn't a measure), lenient on wrong ones (birdsong for cottages). Before the retrain: 222 of 276 things fit (80%). Pinned to today's storyteller, so tomorrow's is judged by the same judge.
- **The 24 movement labels** the join turned answers down by: two Claude agents relabelled them blind; 18 of the old labels stand, 6 change. So most of the 24 were the answers' mistakes, and the clearer question (the next stage) is where they're settled.

## 2026-12-22: The plan and docs brought up to date before the retrain

The docs still had the 9B as the storyteller, TRELLIS.2 as untried and the old kit's pipeline as the game's. Now the plan's improving step holds everything in one place (the scene's faults and the question's unclear places were off in plan-details); the retrain step has what must come before it (the placed-sound judge agreeing with the eye) and the right baseline for expected (20 of 28 with draft 46); training.md explains both trained models and a retrain step by step; architecture.md opens on the game as it runs, its old pipeline marked as the console's and the rig's; concept.md's pipeline is the language's; audit.md lost the rows whose code went with the old game. Russell decided two things: the asking's settled before the retrain (the 24 disagreeing movement labels and the question's unclear places), and nothing from the proof of concept is deleted till it's explained file by file (the suggestions' bench, for one, is still needed). Lights as things are checked off unseen (Russell: anything wrong turns up in a later playtest), so the retrain is what's next, planned as an overnight goal in stages, each committed and pushed; once measured, the new storyteller is what F5 plays, the one before kept to compare with or go back to.

## 2026-12-22: Lights as things (language draft 47)

The lamps, square at last, were still just rectangles of light: a made building's windows are only painted on its picture, so the game guessed where they were. Russell: lamps and lanterns, things on a building that give light; candles in windows and forges sound inside, and light through windows waits for interiors, which will know where a building's windows are. So draft 47 gives every thing `gives_light` (no, now, from dusk) and `light_colour`, and a building gives none itself: a lantern by its door, a lamp on a bracket over a shop, is a thing of its own hanging on it; a lamp on a post or a bonfire stands on its own. Measured on 18 beyond narrations (four new on lights) and dev: level with draft 46 or better (25 of 36 to its 24; dev 75 of 102, draft 46 71 to 79), with examples worded from nothing in the test narrations (a torch in a wall sconce, a lamp under an archway: the golden-rule review found an earlier wording echoing the toll house's and an inn's lanterns); a first wording with a glowing window and a brazier among its examples was 23. Drawn: a light hanging on a building goes on its wall facing the road, at its said height, where a ray meets the model; it glows in its own picture's colours with a light of its said colour round it, now or one by one from dusk. In the test the cottages were still growing in (no time passes there), which showed a light hung mid-growth would stay wrong: it's hung again whenever either's size changes. Playing the first wording, readings at Hartley's (11 things round the traveller) "didn't catch" twice running: well-formed answers cut off near their end at 2,048 tokens, giving every thing round them again (5 of 15 such readings that day, under draft 46 too), slowed by a making whole on the card and a measurement of mine sharing the storyteller. The limit's 3,072 now, and briefer answers about what's already there are for the retrain.

## 2026-12-22: Back where it stopped; lamps not shards

Russell agreed: our own reader's late "staying" should put the traveller back at the place, not leave them stopped down the road. Now a correction that makes a scene stop, when the scene before it stopped and this one set off, takes the way out away, puts the traveller back where they stopped, and draws the place again with the new reading's sky (`SceneRide._never_left`): "night falls" at Hartley's is night at Hartley's. And the lamps, seen at last at dusk, were long shards of light: each was a child of its building, and a made building is stretched to its said size more one way than another, which sheared the windows. They're the scene's children now, the building keeping its lamp.

## 2026-12-22: A clock; the mountains seen; the reading spoken after a quiet spell; suggestions after a reading's put right

Russell asked for a clock: the sun moves, so time passes, and a narration still sets it ("night falls" is a night clock). Each said answer's light now sets the clock, read from its sun's height and which way it's going on a day whose sun reaches 60° at noon, and from there time goes on by itself, travelling as well as stopped, an hour every 4 minutes, the sun where the clock says; "about 6 in the evening" along the mini-map's foot. The next answer's light sets it again, as the storyteller's told the time it's got to.

In the same play the storyteller said mountains on the horizon twice (in `far_off`, 4 and 30 km ahead) and nothing showed: the skyline was drawn only on the newest scene, which travelling is always the road going on, saying nothing far off. Now it's the newest said scene's, and it goes on with the traveller, as far things barely move. And the reading stopped being spoken: the voice server stops itself after 2 minutes unasked (so it goes when the game does), and a stay at Hartley's was longer than that; the game now asks how it is every 30 s, and starts it again if a sentence can't be said. "Night falls" at Hartley's was read as rolling on (one for the retrain); our own reader said staying and the stop it added came where the carriage had got to, on the road out, so the suggestions, made for travelling, were all hidden as no longer where the traveller was, and none were asked again: a reading put right now asks for a new set. Seen in play the same evening: the clock, a mountain on the skyline, north at the map's top, and far figures as cards; the reading spoken after a quiet spell taken as fixed till seen otherwise.

## 2026-12-22: Lamps on the walls, north at the top, a named place keeping its things

A first look at draft 46 in play (a coach to a village with a church, a well and a bakery, on a bright morning) found three things. The orange squares floating by the church and the bakery were lamps: the storyteller lit 2 and 3 windows on a bright morning (one of draft 46's misses, for the retrain), and they were drawn on the box round each building, which stands out past the walls by the eaves. Now each window goes where a ray toward the building meets its own mesh (`SceneLamps.on_wall`), and a lamp isn't seen by day (above about 15° of sun), fading in through dusk, as a real one would. North pointed right on the mini-map: the map now turns so north is at its top. The skyline was empty because neither narration said anything far off (`far_off` was empty both times), so it needs a narration that does. And on starting again, the village's sheep, cats, pigeons and bread were gone, new things designed in their place, drawn as blocks till made: the village was read as Hartshorn, named Hartley's 3 s later, and what the expected question added came back 16 s after that, filed under Hartshorn, which no longer was. The world now finds a place by the words it had before it was named too (`called_or_was`).

## 2026-12-22: Draft 46: the light going on, lamps, the skyline, north and far figures

- **What for** (Russell): the last of "more lived in" before the one retrain, said by the storyteller now so the retrain learns it: the light moving on while you stay, signs of people (lit windows, lamps at dusk, far-off figures), a horizon with things on it, and north with a compass; the land's shape said now, drawn after the retrain.
- **One draft for all of it:** language draft 46 (on draft 44) adds the sun `climbing` or `going down`; each thing's `lit_windows` and `lit_at_dusk`; `far_off` (what's seen past the scene: what, colour, which hand, how far, how tall and wide); `heading_deg` (a compass bearing; the prompt now says which way they're heading); and each ground's `lie` and `rise_m`. The sun's way had to be the storyteller's: 15 degrees is morning or evening, and the game can't tell which.
- **Measured** on 14 new "beyond" narrations (a hamlet at dusk, an inn at night with a dark stable, a village at noon, a spire and hills far off, smoke ahead, "we turn north", riding into the sunset, first light, a ridge, rolling farmland, the fens, and two turns that name no direction): draft 44 6 of 28, **draft 46 20 of 28**; nothing lost elsewhere: lived 14 of 24 (draft 44 14), facing 11 of 22 (10), dev 71 of 102 (72). The first wording scored 18 of 24, but its examples copied the new narrations' words ("blue hills, a cathedral spire, smoke over a village"), which the golden-rule review caught; reworded with none of them, it's the one above. Its misses are for the retrain: a spire far off left out or built, smoke ahead missed, windows lit at noon, and a turn that names no direction leaving the heading as it was (3 of 4: the N would turn with the traveller).
- **The expected question lost with the lamps:** its things are the language's, so they gained the two lamp fields, and it fell from 20 to 12 of 28 (longer answers, two running out); so things expected leave them out, and its question is the one measured at 20.
- **Drawn from it:** stopped, the sun goes on the way it was said, about 4 degrees a minute, and the next narration's told the time it's got to (`SceneDaylight`); lamps in windows, as many as said and the rest of a lived-in thing's one by one at dusk (`SceneLamps`); what's seen far off as soft silhouettes on the skyline (`SceneHorizon`); north from the storyteller's heading, an N on the map and the heading told in words (`SceneCompass`); a small thing more than 90 m off as its own picture on a card (`SceneCards`). Not yet seen in play.

## 2026-12-22: Going round the train; a playtest of what's lived in

- **Going round what's ridden** (Russell, on a train: "I want to circle around it to see it from all sides"): the left stick across now goes round the carriage, train or boat, travelling or stopped, as it goes round a thing inspected, looking at it once turned a little; up and down still nearer and further; its click puts the view back behind.
- **Seen in play, all checked off** (Russell): place names as good as they'll get till the retrain (Hartley, made up); the window inside the screen; smoke big but working well enough for now; a cart setting off a while after arriving; the inn sign swinging from its top (with no inn: the retrain's); going round the train while travelling.
- **Found, noted in the plan's "Then: improving", not chased:** the reading takes parts apart from their wholes (smoke from chimneys as 6 free-standing chimneys, 6 solid flying smoke shapes and smoke everywhere; an inn sign hung on nothing with no inn); a 60 m train made from a picture of one coach and stretched into a wedge (the picture's question carrying "a painted inn sign" from the scene before); and a large city read as "Hartley", the village just left, so the game took it for going back there and drew the village round it.

## 2026-12-22: Life that moves: later, swinging and reacting (language draft 44)

- **What for** (Russell): something leaving a while after (a cart off down the lane), washing, signs and flags moving, and things noticing the traveller, though the traveller is mostly stopped (so: as they ride in or set off, and when they look at a thing).
- **The model says, code draws:** language draft 44 adds to a thing's path how many seconds before it starts (`starts_after_s`), a sixth way of moving (swinging or flapping in place), and what it does when the traveller comes near or looks at it (`when_near`: scatters, flies away, looks up, comes over, and how near). `SceneMotion` plays each: later starts, swinging from the top, and a reaction once (as the ride comes within its distance, or as it's inspected), then staying where it got to (flown away: gone).
- **Measured** on 12 new "lived" narrations (a carter loading, boats waiting for the tide, washing, an inn sign, flags, geese, pigeons, a sheepdog, a heron, stalls and a church that shouldn't react): draft 43 6 of 24, draft 44 14 of 24, dev 72 of 102 (draft 43 74: noise). But a carter and a shepherd "flew away"; draft 45 said only what flies flies away, and did worse (12 of 24, dev 70, and geese and a heron flying away too), so draft 44 is the game's and that's for the retrain ([llm-tuning.md](../llm-tuning.md)). Seen in play (Russell): geese scattering as the ride came into the village; reacting checked off (people wrongly flying away is the retrain's).
- **Left waiting at the inn** (Russell): the inn's reading ran past its 2,048 tokens (most likely looping: draft 44's measured answers were no longer than 43's, at most about 900 tokens), and the game only said "not caught" in the story list. Now a runaway reading is asked once more, seeded otherwise, before it's said not caught (`language_again` in the log).
- **Places named "Village" again** (Russell): the naming question gave back the place as the storyteller put it ("A village by the river", "Market Town", "Village"), capitalised or not; on `tools/name_try.py`'s 8 cases and 4 new ones from play it made up a name in none of 24 (12 of 36 in all, given names all kept). Saying a description is no name changed nothing (12); asking from the narration alone, without the storyteller's words for the place: 23 of 36 (11 of 24 made up). That's the game's now. But its names repeat (Hartley's 4 times, Tolley's 3), and a name another place has is refused (`SceneWorld.rename`), so the second place kept its description. Told the names already used, it copied them (Almondberry for nearly everything: 13 of 36); so instead a name another place has is asked once more, seeded otherwise: 22 of 36 counting a repeat wrong (20 without), one repeat left in 36 (`tools/name_try.py` now scores each seed's cases as one journey). The tool's check also missed names made of the narration's own words ("High in the mountains"); it counts them now.
- **The window taller than the screen** (Russell: the typing box half cut off, a window not maximized): as the game starts, a window bigger than the screen less its taskbar is shrunk to fit and centred.
- **A place's name cut off at the mini-map's edge** ("A village by the r"): a name that would run off the right goes left of its dot.

## 2026-12-22: Things move as they're said

- **Smoke rises** (life that moves: the world going on): particles from a thing were drawn as still specks hanging in the air; now they move as the answer says (fall_m_s, less than 0 rising), from the thing's top: rising ones bend downwind with the game's wind, spread to four times as wide and fade; falling ones drop to the ground. What falls everywhere stays the weather's, round the traveller. Not yet seen in play.

- **What for** (Russell): still cats in a village are boring but work; still seagulls look like they're falling out of the sky.
- **The language already said how each thing moves** (its path: still, flying or circling, passing across, following the traveller, spinning in place, with speed, heading and distance), and the drawer ignored it. Now `SceneMotion` moves every piece of every thing that moves, code only (golden rules 3 and 4: the answer says, code draws): fliers wheel round their spot, each its own way round and nearer or further, banking into the turn, and up in the air squash and bob as if flapping (real wings need shapes with joints); passing things cross the scene along their heading and come round again; following things keep beside the traveller once they come near, for the distance said; spinning things turn whole, but a named part (a windmill's sails) can't turn alone in one mesh yet, so stays still.
- **A flock in step, caught by the test:** each one's place in the circle came from a hash of its name and number, and "gulls 0" and "gulls 1" hash almost alike; now drawn from a generator seeded by it, as the drawer turns each one its own way. Seen in play (Russell): the seagulls move around, and the basic movements tested.

## 2026-12-22: Quick wins: the ride, arriving, cloud shadows and placed sounds

- **Arriving feels like arriving:** as the traveller stops at a place the storyteller named, its name fades up over the view for a second, stays three and fades away ("Market Town"). Once a stop: staying and saying more doesn't show it again; a name given just after ("the large village" becoming "Ravensby") takes its place while it shows; pulling up by a gate with no place shows nothing. Not yet seen in play.
- **Cloud shadows:** under a part-cloudy sky, patches of shade about 160 m across drift over the ground and the way with the wind at 4 m/s, more of them the more cloud the storyteller says; none when it's clear or at night, and fading out as it clouds right over (overcast is dim all over already). Only the ground is shaded, not the things on it. The shader was compiled on the card (headless tests can't) and was clean. Not yet seen in play.
- **Placed sounds** (Russell chose how): each thing near the traveller is asked once which sound it makes itself, or none, the way the three layers' sounds are picked (the embedder's five nearest, the storyteller picks); the four nearest with a sound are heard from where they stand, louder as you pass, silent past 60 m, and fade as they're left. Measured first on the 160 things made in play: by eye about 35 right, 95 rightly silent and 16 wrong (a large church as a steam whistle, houses as a brook); a sharper second wording was 4 better and 1 worse, and is the game's ([llm-tuning.md](../llm-tuning.md)). The tool's judge turned out not to match the eye on picked sounds, so the eye's count stands and the judge is on the list. Not yet heard in play.
- **The four quick wins are built;** the next playtest checks them.
- **Played** (Russell): the ride's rocking is big but liked, so it stays as it is; the place's name on arriving works; placed sounds are heard from where their things are. No cloud shadows were seen, even after asking for a cloudy sky: the storyteller's cover was 0.1 to 0.2 (and 0.9 when asked), and the shader shaded none of the ground below 0.3 and all of it (half as dark) at 0.9, so never a patch. Its noise is now spread so the share shaded is about the cover (14% at 0.1, half at 0.5, 85% at 0.9, worked out on the shader's own sums), and full once the sun's about 20 degrees up. Seen in play (Russell): there, if angular at the edges (the noise's square cells), fine for now. All four quick wins checked.

- **The ride feels like riding** (Russell: quick wins in code, felt all the time): at full speed the view rises and falls 5 cm once every 3 m ridden and rolls 0.6 degrees either way over two of those, less as it slows, still when stopped; setting off now eases up to speed (1.5 m/s each second, not 4); and what's ridden is heard keeping time, played slower (down to 0.8) and quieter (down 14 dB) as it slows. Not yet seen in play.

## 2026-12-22: Each its own way

- **A crash after reopening at a place** (Russell, feeding the pigeons): the scene a reopen draws can have a stretch with no way, and telling the next reading what's round the traveller read the way without looking first. Now a stretch with no way just isn't mentioned (tested).
- **The playtest checks all passed** (Russell): reopening at the place stopped at, what's expected kept with it, shapes kept across plays, options kept, the list's queue and tables, each its own way, lived in (expected draft 10), inspecting with the green dot and the controls help, the hedgerow given up, the Esc button, and closing with X.
- **Lived in next, then one retrain** (Russell): life that moves (the world going on, things reacting to the traveller, swinging and flapping), then signs of people (lit windows, far-off walkers), each measured on the storyteller as it is; then one retrain of everything, not one per batch (each is about 7 to 8 hours of the card and a set of Claude agents' answers, nearly all redone each time). A countryside that holds together (a regional note carried from village to village) is dropped: villages should differ, above all when they're said to.
- **Making whole stuck on "no room":** 150 MB short (the painter still loaded from the last picture, other programs on the card), it tried again every 10 s, 30 times. Now, short of room, ComfyUI's models are let go and the card read again; still short, it waits a minute.
- **What for:** a town's horses, pigeons and cats all faced the same way (Russell: spooky), while market stalls in a row should line up. The language gave a group one facing and the drawer turned every one of it that way; the model couldn't say otherwise.
- **The model says, code draws** (golden rules 3 and 4): language drafts 42 and 43 ask how much each one's facing differs from the group's (`facing_spread_deg`), and the drawer turns each within it, the same each time it's drawn.
- **Measured** on 11 new narrations of groups and rows, and the 51 dev ones: draft 42 gave spreads but timid ones (20 to 40 degrees); draft 43, saying 180 first for living things on their own, gave 180 in 10 of 13 groups, rows still 0 to 10, dev the same (74 of 102, draft 41 76: noise). Draft 43 is in the game ([llm-tuning.md](../llm-tuning.md)). Not yet seen in play.

## 2026-12-22: Inspecting a thing at a place; the list's queue whole

- **What's expected kept with the place** (Russell: object permanence, for restarting and going back): on a reopen the church and stalls (said there) came at once and the horses, cats and well (added by the expected question) 10 s later, asked again every time. Now what the question added is kept with the place as the model made it (`SceneWorld.keep_expected`: its things round the place, or on the last stretch within 70 m of its end, kept round the end; its ground with what's scattered): a reopen draws it all at once and doesn't ask again, and a return brings it with the place's other kept things. Side ways aren't kept yet. Not yet seen in play.
- **A thing that fills the card isn't tried forever:** making the hedgerow bushes whole filled the card to 11.7 GB every time (others fit: the church just before at 6.6 GB), so it was stopped at 11.5 GB after 40 s, put back, and, as the nearest ahead, picked straight away again: 13 times running, nothing else made whole meanwhile. Now one that filled the card is tried after all the rest, and after twice it stays as made from its picture, in later plays too (`too_big.json`; Russell: the next play tried the hedgerow again; `whole_given_up` in the log).
- **A menu button on screen** (Russell): "Esc  Menu" in the top right, left of the map, opens the menu with a click, as Esc and Start do.
- **Shapes kept across plays** (Russell: next, after the reload at Market Town shaped 8 made things again, about 35 s, before anything new): only made shapes were kept between plays, not designs, which the drawer still needs; now each design is kept beside them (`designs.json`) and a thing shaped before is drawn shaped at once. Tested by a second play over the first's folder. Played, the things the expected question added stayed blocks with nothing queued (Russell): the scene was redrawn with them before the game looked up what's kept, and until now the shaping again had redrawn them; now what's kept is looked up first (`_want` before `SceneRide.correct`, for the expected question and the bigger storyteller's putting right), tested with an added cottage shaped before.
- **Inspecting** (Russell: to see the church from the other side): golden rule 6 widened, stopped, the view may circle a thing picked to inspect it, the traveller staying where they are. A (at a dot in the middle) or a click picks a thing, its name over it; the left stick circles it and comes nearer or further, the wheel too and the arrow keys circle; the right stick still looks round; LB and RB hop to the next thing; B, clicking the right stick, the middle button or setting off glides back to what's ridden. Picked by where things are on screen, no colliders. The dot in the middle turns green when there's something under it to pick (Russell). The controls show in the top left, only those that work now (travelling, stopped, inspecting), the pad's when one's connected, else the keys' (`scene_controls.gd`). Not yet played.
- **The list emptied to one thing:** things passed on the road wait to be made later, but showed with no countdown, so counted as finished and dropped after a minute; and the hundred-odd things from earlier plays waiting to be made whole were never listed, the one being made shown as "a block". Now a row is finished only when it's in no queue; the make-later pile shows as waiting; everything waiting to be made whole is listed, each with its place in line and when, in the order they'll be made (`SceneWhole.in_order`, the same order it makes them in): first the next 8 and a count, then all of it (Russell: see everything waiting, its status and the order). Each queue's wait now counts the queues it waits for (making from pictures after the shaping, the pile passed on the road after that, making whole after all of it, the ride at once), so the list's order is when things will really start; each queue has one heading saying how long each in it takes (a guess till one's done this play), only what's being made counts down (Russell: a hundred times changing every second was waste, and the same 45 s on every row said nothing), and what's being shaped or made is always at the top, even a thing made in an earlier play.
- **The list as tables** (Russell: easier to read, coloured by stage and kind): a summary line of how many are where, then a table for each part (making now, each queue with its heading, done in the last minute); each row its place, its words, four coloured squares for block, shaped, made from a picture and whole (◆ on the one being worked on), the stage in its colour, its countdown, and a faint tag for things the expected question added or kept from an earlier play. Finished things were under a "Waiting" heading, each numbered 1 (never marked done); and after a reload things made before were being shaped again while the list showed them done (Russell: "it's making things not from a list"): now they wait in the shaping queue as "made; shaped again", even those also waiting to be made whole (the horses and cats still came from nowhere: the list put anything in the whole queue there). Not yet seen in play.

## 2026-12-22: Lived in, from the asking

- **What for:** scenes that look lived in: things people have left mid-job, and small life moving about. Asked in the expected question (what anyone would expect that wasn't said), measured with `tools/expected_try.py` on its 14 narrations, two seeds each, with new checks: something left at work and something moving in the 8 lived-in places, nothing left at work in the 3 wild ones.
- **Four drafts:** draft 6 (the game's) 6 of 28 on these checks. Draft 7 asked for "signs" (read as signboards) 10; draft 8 asked plainly (the list mostly left empty) 8; draft 9 asked them first 12, but each list repeated the thing's whole description and 11 lived-in answers were cut off. Draft 10, one list with each thing saying which ask it answers, 14 of 28, none cut off: life moving in 13 of 16 lived-in runs, things left at work in 12, mostly right (fish drying on racks, a plough half turned in a furrow, a saw on a stump).
- **In the game:** draft 10. Left for the retrain: a signboard or animal now and then given as work left, and one example copied. Not yet played.

## 2026-12-21: Carried on where you stopped, options kept, a 60 fps cap

- **Reloading at a place:** a journey saved and quit at a place opened leaving it ("We set off again from the village": the place drawn on a short stretch and the ride carrying on out). Now the opening is "We are at the village, stopped there." and the first scene is the place itself, stopped, with its kept things and ground (`SceneWorld.stay_at`, logged `stay_at`), the traveller already there and still (`SceneRide.be_there`). The storyteller's answer still gives the light and the reading. Not yet played.
- **Whole things slow in play:** 50-130 s a thing against 23-40 s alone, as the game drew uncapped at 120-140 fps and shared the card's time; now capped at 60 fps (Russell's choice), and that's enough for now (Russell).
- **The retrained storyteller stays:** played with, it's good; `waisad-storyteller-2` stays as `waisad-storyteller` till the next retrain (the old one kept as `waisad-storyteller-1`).
- **Options forgotten between launches:** every test run loaded the default options and saved them over the player's file (a voice, a volume and a sound level chosen on 20 Dec were lost). Options now save only to where they were loaded from, so tests, which load from nowhere, never save.
- **The debug window's list hid the queue:** it showed the newest 8 things said, so once those were made, what was still waiting dropped out of sight. Now it lists what's being made, then everything waiting, soonest first (the ride first of all), then what finished in the last minute; older finished things go. Grounds the same.
- **Closing with X sat there:** the journey was saved and the servers stopped, then the game sat idle and not answering, without the debugger stopping it; quitting headless with the live models mid-making ended cleanly, so the cause wasn't found. Quitting now logs `quitting`, and a watcher ends the game if it's still there 10 s on.

## 2026-12-21: The ride faces the way it goes

- **Why it was sideways:** TripoSR's shape faces the way its picture showed the thing, and pictures were asked "from a little to one side", so each came in a different view (the carriage in profile, the walker the other way); the ride guessed its front from its long side.
- **One known view:** `tools/facing_try.py` had the storyteller write prompts for ten rides and things, Klein paint two of each, and asked for the front three-quarters facing the viewer's left, about 14 of 16 came out so (the walker turned the other way). Its vision judge never named a three-quarter view, so that's by eye; a better judge is noted.
- **Every made shape faces +x as it's made:** the shape server turns TripoSR's shape 45° from that view (checked from four sides: the carriages' horses, the ox, the mules, the boat's bow, the walker's face all at the front), and TRELLIS.2's own front, +z, a quarter. The long-side guess is gone.
- **Left:** things kept from before today face as their picture did till TRELLIS.2 makes them whole; the leveller tipped a horse and rider onto its side.

## 2026-12-21: Made whole in play, beside the storyteller

- **Too big for play as it came:** ComfyUI's TRELLIS.2 put 7 GB on the card (the oak 9). Beside the storyteller, the shape-maker, the game and Windows that's past 12 GB, and the Windows driver moved the overflow into system memory, slowing everything (Russell saw it bleed twice).
- **One part at a time:** its 5 GB file is four 1.2 GB parts (the structure, the shape at 512 and at 1024, the colours), all put on the card for every step though each step runs one. Our own small ComfyUI node hands each step only its part: 1.25 GB loaded, not 5. (Aero-Ex's GGUF node wouldn't install: built for older Python and Torch.)
- **No finer stage:** ComfyUI's starts at 1024, which still overflowed beside the storyteller; at 512 the eight things look nearly the same (a little softer, the oak chunkier), 23 to 40 s each.
- **Measured as in play** (the storyteller loaded, 1 GB for the game, the shape-maker resting off the card): the cottages peaked at 9.7 GB, the oak 9.9, so about 2 GB spare. ComfyUI judges it has 9 GB free there, so the game reads the card itself, waits for room, and stops it past 11.5 GB.
- **In the game:** once nothing else is waiting, each made thing is made again whole, nearest first, drawn in place of TripoSR's and kept. A real run, headless: the oak in 59 s with ComfyUI's start.
- **Next:** play it: the frame rate while it runs, whether anything spills, how the whole things look in the world.

## 2026-12-21: TRELLIS.2 makes things whole from every side

- **Why:** TripoSR builds from one picture and guesses the back, so a thing seen from behind or circled round is a smear (the playtest: the carriage, the boat).
- **Tried on 8 of the game's own pictures** with `tools/maker_try.py` (ComfyUI's own TRELLIS.2 and Hunyuan3D nodes) and drawn from four sides by `tools/maker_sheet.py` (`reports/maker_try/sheet.png`).
- **TRELLIS.2** gave all 8 whole, coloured and true to the picture from every side, once its mesh was rebuilt as an open surface ("udf": the church had been full of holes and the well 517 shards) and its fine stage run at 1024, not 1536.
- **Hunyuan3D mini** is out: holes and no colour, though fast (27 to 70 s, 4 GB).
- **Time and card:** 43 s to 3.6 min a thing, most about a minute, the card at most 8.6 GB (the oak 10.3). At 1536 ComfyUI judged the fine stage wouldn't fit beside the game's held-back room and ran it from ordinary memory, about 20 s a step (the oak 24 min); kept wholly on the card it overfilled it. Russell's rule: it's the last stage and nobody waits on it, so it never spills; it waits for room.
- **Learnt:** TRELLIS.2 gives each thing its own front whatever the picture's view (the carriage's horse, the walker's face), which may settle which way the ride faces. Its colours are linear, unlike TripoSR's; trimesh drops a mesh's colours when it has a material.
- **Next:** made in stages in the game: TripoSR's shape at once, TRELLIS.2's when the card's free.

## 2026-12-20: The big playtest: the ride, the rain and the sounds work

- **What you ride in** works: the carriage seen from behind, changing to a boat when one's boarded (the boat facing sideways is being fixed).
- **Sizes** work: nothing looked the wrong size.
- **The expected** works: scenes filled in with things nobody named; more of it is planned for after the PoC.
- **The weather** works: rain was seen falling round the carriage.
- **The sounds** work, but 23 aren't nearly enough: much of what's heard has nothing fitting. Next is a CC0 library of about 250, covering the basic kinds of sound and music.

## 2026-12-20: What can't be remade, backed up privately; others shown how to make their own

- **What was at risk:** Claude's labels and checked answers, the trained adapters and the play logs were only on this PC, in folders git ignores. A disk failure would have lost the trained storyteller and everything it was trained on.
- **A private backup:** `tools/backup.py` copies them (and the bench's history) into a clone of a private GitHub repo, commits and pushes, and never deletes from it. The adapters go through LFS. The first run took 2,240 files, 496 MB of them adapters; a fresh clone from GitHub matched this PC byte for byte. The tests, the training tools and the night tools run it at their end. The 38 GB of merged models aren't backed up: they're remade from an adapter in minutes.
- **Nothing of ours is shared:** the trained models, the logs and Claude's answers stay private. The README now says how anyone else gets a storyteller: start with the untrained 4B under the storyteller's name, play, and train their own from their own logs, answered by a model they trust.
- **The repo's page** has a description, the devlog as its homepage, and topics; its unused wiki and projects are off (planning lives in Markdown here).

## 2026-12-20: The first big playtest's fixes

- **Too loud:** the sounds turned well down under the storyteller, and a level each for what's round you, the ride and music in the options, kept between plays.
- **A sideways boat:** a shape made from a picture has no front, and the rowing boat's lay across the way, squashed fat to fit; now it's turned to lie along it.
- **Stutter, measured first:** the frame rate and the slowest frame show on the progress line and go in the log every 10 s, so the next stutter can be matched with what was being made.
- **Side ways unseen:** the expected asked for four and none showed; they now sit at the road's height, and where each lands is logged.
- **Back at a place:** the map now puts you on its dot as soon as the scene stops there; a click on the mini-map opens it (M did too, dropped: Tab is enough); places from older plays with no record of the way to them are lone dots, not strung on the end.
- **Crossroads and rivers meeting:** the storyteller now says the other ways that meet the traveller's (draft 41: 18 of 20 junction narrations, from draft 39's 4; written straight after the way, where draft 40, writing them last, forgot them half the time and never gave water). A crossroads or a railway crosses the way in one line; a brook comes in from the side.
- **Gardens for groups:** eight huts with grass round them got none (a patch was only drawn round one thing); now each gets its own.
- **Journeys:** each journey its own save; the game opens on a list, to carry one on (by its last place and when) or begin a new one, the storyteller loading meanwhile; old ones deleted there (a second press to be sure); autoplay can carry one on too (`--journey`).
- **A sky with a sun:** the old game's painted sky: a sun where the light is, clouds, and a moon and stars at night.

## 2026-12-21: Ten long functions tidied for gdtoolkit 4.8

- **Dependabot's gdtoolkit 4.8** checks that no function has more than 6 returns; 10 had (up to about 50, the trail's line for each log event). Tidied, not the limit raised (Russell): each case sets one result returned once, the longer cases are helpers of their own (the trail's heard, reply, road and others; the layout's road and river relations), and the journeys menu and the options shared one D-pad and arrow-key step (`scripts/util/menu_step.gd`).

## 2026-12-21: The frame rate: made shapes drawn light when scattered

- **The playtest of the retrained storyteller** ran at 23 fps. The frame-rate log now says what the drawing costs (draw calls, triangles, things drawn, the processor's and the card's milliseconds a frame), and `tools/long_run.py --trial --no-make --every 10` runs the game with nothing made.
- **Measured, not the card being shared:** with making off it was worse (23 fps at 349 million triangles a frame; making on, 79 fps at 85 million), the processor idle at 0.5 ms a frame. Made shapes are 26,000 triangles at the median (up to 74,000), and a scattered stand-in (grass tufts, flowers, brambles) was drawn hundreds of times at that.
- **The fix, for every made shape:** Godot makes its lower-detail copies as it loads (about 30 ms), drawn as a thing gets further away, and scattered copies are drawn from a light one of at most 1,500 triangles. The same trials: making off at least 108 fps (52 million triangles at most), making on at least 104.
- **The retrained storyteller** (`waisad-storyteller-2`) is copied over `waisad-storyteller` in Ollama for the playtest; the old one is kept as `waisad-storyteller-1`.

## 2026-12-21: The night's fourth goal: the storyteller retrained on every question

- **Trained overnight:** 2,994 answers (1,217 readings, 1,803 other answers, the suggestions; 8 too long left out, 330 held back), 2 epochs, 02:52 to 07:51 on the card (8.7 GB, 0.1 GB spilled); the loss from 0.89 to about 0.3. Into Ollama as `waisad-storyteller-2` in 203 s, beside `waisad-storyteller`, which the game still asks.
- **Five of seven questions better:** reading 195 of 244 (from 187), expected 21 of 28 (16), stand-ins 27 of 40 (19), designs 27 of 30 (21), picture prompts 29 of 30 (21: the runaways nearly gone).
- **Two worse, both from the training answers:** made-up place names 2 of 12 (from 8): no training question had a description as the place, so it learned to copy the place; the sound pick 140 of 222 (from 149), mostly saying "none" where the library has nothing.
- **`tools/sound_try.py --model=`:** another storyteller picks the sounds; the judge stays the old one, so the measure doesn't move.
- The page: `reports/retrain/2026-12-21/page.md` (private, in reports). Whether the game switches is Russell's call after playing it.

## 2026-12-21: The other questions answered

- **Claude agents answered all 2,056 other questions** in 36 chunks between 02:09 and 02:22 (picture prompts and sounds about 1.5 minutes a chunk, designs up to 13): none failed its checks.
- **More of the same left out:** every reading has its ride, so "in a horse-drawn carriage" came 97 times in 400 sound picks. The join now keeps at most 5 answers about the same words in each question: 320 designs, 410 expected, 319 picture prompts, 106 place names, 240 sound picks and 408 stand-ins kept, 1,803 in all.
- **Stand-ins answered "none" often:** about two in five, mostly people, animals, walls and lanterns that no made thing is like.

## 2026-12-21: The night's third goal: every reading answered, the other questions built, the last before scores

- **Every reading answered:** the long run's 41 readings added (`make --more`), then 1,241 narrations answered by Claude agents in 33 chunks: 1,217 kept, 24 failed. All 24 fail the movement label (21 "still travelling" labelled staying or arriving, 3 "stopped" labelled leaving), where agents kept a reading the label disagrees with; many said they were unsure, so the labels want a look before the next retrain.
- **The other questions built from all of them:** 4,508 designs, 4,508 picture prompts, 1,217 expected, 2,435 sound picks, 2,133 stand-ins and 106 place names could be asked; 400 of each (104 place names) picked into 36 chunks of 60 for the night, 2,104 in all.
- **Scorers for the last three questions** (`tools/questions_score.py`): a held-back set, never trained on, of 40 stand-ins (against Claude's picks), 30 designs (fits, has parts, within twice the reading's size) and 30 picture prompts (runaways).
- **Their before scores:** stand-ins 19 of 40 (mostly a near neighbour: the stable lad given the barn), designs 21 of 30 (sizes off: a standing driver 0.6 m high), picture prompts 21 of 30, every miss running on to the token limit, even for "on foot".

## 2026-12-21: The night's second goal: the card, the other questions, more answers

- **The card check:** the six longest answers (up to 3,363 tokens) trained in 8.4 GB of the card, 0.1 GB spilled and steady: the 3,584 cap stays. The longest take 7.8 s a step.
- **The other questions, built as the game asks them:** `tools/questions_make.py` makes the shortlists with the game's embedder and cut-offs, and `tools/questions_make.gd` builds each question with the game's own code. From 68 reading answers: 210 designs, 210 picture prompts, 68 expected, 136 sound picks, 110 stand-ins, 2 place names. A sample of 52 answered by a Claude agent: all kept.
- **The design question and the drawer disagree:** the question says a part's position is its bottom centre; the drawer places it from its centre. Answers follow the drawer; the question's to be fixed.
- **Before scores:** the reading 187 of 244 (76.6%), expected 16 of 28, place names 20 of 24, the sound pick 149 of 222 (67%); stand-ins, designs and picture prompts wait for scorers. The sound try-out now skips a blank ride and is pointed at one answers file, so before and after judge the same heard words.
- **Six more reading chunks:** 237 of 240 kept; the 3 that failed kept "still travelling" against a movement label that looks wrong. Agents bent unsure answers to the labels 7 times: the labels want checking.

## 2026-12-21: The night's first goal: the trainer ready, the answering tried

- **Run as a `/goal`** (Russell): an hour's worth, watched, before a night of it.
- **The trainer:** each answer in its own schema's order (the plain one dropped `already_there`), every question's answers mixed in from `reports/train/questions/`, a tenth of each held back, and `lengths` for each question's longest in tokens without the card.
- **Draft 41's answers are long:** the question up to 2,329 tokens, an answer up to 1,212 (median 612, about half as long again as draft 24's); 8 of the first 68 were over the 3,072 cap, so it's 3,584 now, to be checked on the card.
- **Two chunks answered by Claude agents:** 68 of 68 kept, none failed, about 5 minutes for 40. Chunk 30 (things round them) first came to 700,000 characters, each item with its whole question; one template saying "one of this item's choices" made it 50,000.
- **The question's unclear places:** the agents found 18 (starting inside a place, swinging things, a part's whole, the driver, riding that clashes with where), noted in plan-details for a clearer draft.
- **The long run, shorter** (50 narrations, 34 minutes, behind and silent, the focus handed back once): no leak (the game's memory 98 to 118 MB, no orphans, objects and nodes up and down); the save the only thing that only climbs (1.7 to 59 KB); while things were made the card reached 11.4 GB of 12, 9 fps at worst, readings 10 to 18 s. Both noted under "Then: improving".
- **`make --more`** adds the play logs' new readings and keeps what's made, so answers already written still match.

## 2026-12-20: Getting ready for the retrain

- **Why:** the storyteller was trained on 1,044 answers to draft 24, but the game now asks draft 41, the expected question and three it was never trained on.
- **The answers' maker on today's question:** `tools/language_data.py` asks draft 41 (its answers in `reports/train/language_d41/`, draft 24's kept) and checks the new parts: ways meeting the way at 10 to 170 degrees, grounds beside real stretches, the ride's size, scattered heights, a new place named, a place been to not somewhere new, something heard.
- **Exams kept out, fairly:** the old closeness check (words shared, of the shorter narration's) left out 3,548 of 4,283 once the exams had short narrations, and counting the longer one's still dropped every "back to <somewhere>". Now each shared word is weighed by how rare it is among all the narrations: judged by eye on the written lines, at 0.45 the near-copies go ("A light comes on in the inn's window") and 11 of 1,211 are left out.
- **Narrations for what it gets wrong:** a Claude agent wrote 210, kept apart from the exams (201 kept): going back the way it came (30), arriving back (25), plain openings (25), town streets (20), changes to what's already there (30), pointing at a place been (15), new places (20), ways meeting (15), changing rides (15), weather and sounds (15), each with the places been and what's round them as the game words them. With 999 self-play narrations, 1,200 wait in 31 chunks.
- **Play feeds training:** each reading is now logged with what it was asked (`asked`), so every playtest and long run can be answered again by Claude for training.

## 2026-12-20: The long run, built

- **Split from running it** (Russell): first what a long overnight run needs, then the night itself.
- **The game logs its health** once a minute (`health`): its memory, the video memory, the frame rate, objects and orphans, narrations told, scenes kept, the save's size and the made things.
- **`tools/long_run.py`:** the game plays itself on a new journey, muted, in a window kept behind; every minute the card's memory and use and the game's own memory are noted from outside; then a morning page with each figure over the run, and anything that only climbs called out.
- **Kept out of the way, and silent:** the first trial came up in front, playing sound. The quiet launcher had only watched Godot's console exe, not the real Godot it starts, so it never saw the window and never handed the focus back; it now watches the whole family and waits up to 2 minutes for the window. `--mute` only stopped the spoken reading; it now silences the whole game.
- **Quiet when the window's behind** (Russell): a new option in the Esc menu's Sound group, on unless turned off, silencing the game while another window is in front.
- **The trial** (4 narrations, 3 minutes): behind and silent, never taking the focus, and every figure on its morning page (the game 93 MB, its video memory 180 MB, 96 to 143 fps, no orphans; the card 5.5 to 8.2 GB with the models loaded; readings 3 to 8 s). Next, a night of it.
- **Freesound** (Russell's free API key, on this PC only): 38 CC0 recordings for the library's gaps, carriage wheels first, found by `tools/freesound_find.py`; the library is 121 sounds. Enough for now (Russell): the big playtest's step is done, every fix seen in play.

## 2026-12-20: The sound library, from 23 to 83

- **60 more CC0 sounds** from OpenGameArt, Kenney and Wikimedia, found by two research agents with each page's licence read: footsteps, a horse trotting, steam trains and their whistle, church bells, a helicopter, a clock, markets, a dog, sheep, gulls, rain on a roof, and 31 tunes (shanties, a choir, bagpipes, a flute jig, winter, desert, night, a castle town).
- **CC0 only** (Russell): 54 archive.org field recordings marked "Public Domain Mark" were left out, as were Wikimedia's "public domain" tags.
- **The measure:** a second question judges each pick, fits, rough or wrong, scored against the eye on 40 (36 agree; it never passes one the eye wouldn't). By it the 23 sounds fit 43% of 277 heard things, the 83 fit 53%.
- **Wikimedia refused a run of downloads:** we stopped, and 22 of its sounds wait. The gatherer now stops asking a site that refuses after a few backed-off tries, and a global rule says the same for every project.
- **Learned:** carriage and cart wheels are a third of what doesn't fit, and no CC0 carriage sound was found on any site open without an account: Freesound next.

## 2026-12-20: The second playtest's checks

- **Seen right:** journeys (a new one, carrying on one), the map (Tab; M dropped as clumsy), the boat facing along the way, the sound levels, the frame rate on screen, ways meeting the way, the sky's sun, clouds and stars, the way going on as meadows, a town's ground and paths, and the new Esc menu.
- **Never got to the meadows:** past what's said, the way went on with all the last scene's ground, the first stretch's forest as well as the second's meadows, and the forest won. It now goes on as the last stretch.
- **No stars:** the sky asked for them, but any haze turned on Godot's fog, which by default covers the sky, hiding its stars, sun and clouds (likely why it first looked a flat colour). The haze now lies on the land only.
- **The Esc menu, like a game's** (asked): Paused, with Resume, Options, Back to the journeys and Save and quit; the options on their own page in groups (Sound, Voice, Making); the keys and pad help at the foot; closing with X keeps the journey too.
- **GitHub's sound test, found:** a real bug. On a long way with nothing more said, the said scene is let go once it's well behind, and the sound lost its heard words and faded out ("wind in the reeds" gone after a few hundred metres). GitHub runs slowly, so the test lasted long enough to hit it; reproduced here at 10 frames a second. The way going on now carries what's heard, as it carries the ground and light.
- **The frame rate** is shown at the top left of the game's screen. The 25 fps seen was while the full tests ran on the same PC.

## 2026-12-20: Forks, joins and crossroads along the journey, unsaid

- **Asked by Russell:** ways meeting the road when narrated (draft 41), and as expecteds along the way too.
- **The expected now adds a mix:** a crossroads, a fork at a slant, a lane joining, a brook under a bridge, wherever people live or farm; none in wild country (expected draft 6).
- **8 of 10 lived-in scenes get one on paper, none of the wild ones;** draft 2 gave 4 of 10, all lanes off to one side.
- **Learned:** asked for a mix, the model put crossings at 0 degrees (along the road) until told how the angle goes, and still gives a right turn a negative angle now and then: for the retrain.
- **Also:** F5 stopped at the start once journeys came in (the game ran its frames before it was built while the picker waited); the game now waits while a journey is chosen. The journey list comes to the front as the game used to (F5), takes the pad and the keys (up and down, right for Delete, A or Enter) and says so on screen.
- **The sound library's measure:** the storyteller's pick nearly always picks something (92% of heard things got a sound), so a second question judges each: fits, rough or wrong. By that, the 23 sounds fit 81 of 277 heard things (29%), the rest mostly rough (carriage wheels as hooves, hail as a windstorm). That's what the new sounds are measured by.

## 2026-12-20: What anyone would expect, filled in

- **After each scene settles,** the storyteller is asked what anyone would expect there that wasn't said, told the narration and what was drawn: other things (a village's houses, a watermill's footbridge), what's scattered, and side ways, lanes and tracks leaving the road at an angle. They're added to the scene where it stands, and made like anything said.
- **Never in the way:** it's asked only when nothing's being read and no second look is to come, and stopped the moment something new is said.
- **12 of 20 on paper with the second of three drafts;** the third, asking for more, piled on more of what was there. Stopped at three, as planned.
- **Learned:** the model keeps adding more of what's already drawn (more oaks round a glade of oaks), and copies examples; that's for the retrain, not a fourth draft.

## 2026-12-20: Sound and music, from a folder of free sounds

- **23 CC0 sounds and tunes** from OpenGameArt (birds, wind, a river, rain, a thunderstorm, a crowd, crickets, a fire; hooves, a steam engine, water lapping at a boat; lute dances, tavern tunes, a harp, Celtic and Scottish folk), each page's licence read and kept beside it, cut to 45 s loops and 90 s tunes: 9.6 MB (`tools/gather_sounds.py`, `data/sound_sources.json`).
- **Three layers:** what's heard round the traveller and the music, from the answer's `heard`; what they ride, from its words; each fades into its new sound.
- **The storyteller picks each sound** from the embedder's five nearest, or none: about 6 of 112 heard words wrong, against about 20 by meaning alone, where the right and wrong scored too alike for any cut-off.
- **Learned:** what's missing matters more than how it's picked: no CC0 church bells, cart wheels, carriage, train, oars or footsteps were found as single files; they're the next sounds to find.

## 2026-12-20: The ground round things and the weather, from one draft that also hears

- **One draft for the ground, the weather and sound** (draft 39), measured on 12 new narrations: the ground round a thing 6 of 8, the weather and what's heard 16 of 16; the dev set within its spread (79 of 102), answers about a fifth longer.
- **A thing's own ground:** a garden round a cottage, an inn's cobbled yard, a lawn round a chapel, drawn as a patch round it, and a path to the road when one leads there. First tried as grounds saying which thing they lie round: 0 of 8, as the grounds come before the things in the answer and their ids weren't written yet.
- **The weather falls round the traveller:** what falls everywhere is drawn round the camera as it goes, not a still box over one scene, and keeps falling till the weather's words change; the storyteller's told the weather in those words ("a fine drizzle"), not cloud and haze numbers.
- **What's heard is in the answer** ("wind in the reeds", music "a fiddler's jig"), waiting for the sounds to play it.
- **The fake AI fills the schema:** every field asked for is there, empty where a test's answer doesn't say, as Ollama's shaping does, so a new field no longer breaks the tests' answers.

## 2026-12-20: What you ride in, seen from behind

- **Third person:** what the traveller rides goes along the way under the camera, which follows behind and above it; it was never drawn before, so a carriage ride showed nothing of the carriage.
- **Made like anything else:** the answer's own `riding` words are designed, made from a picture and stood in for as any thing is, first in the queue; a block till then. Static: on foot it's a figure standing still.
- **Its size from the storyteller** (draft 37, `riding_size_m`): the designer drew a carriage 7.6 m wide and a mule 40 m wide; the storyteller said a carriage 2.4 by 5 by 2.4 m, on foot 1.7 m tall, the score unchanged (81 of 102).
- **Boarding changes it:** new `riding` words build it again ("we board a barge", the barge).
- **Not yet:** a train drawn at a station still stays behind when you leave in it (the one ridden is drawn afresh under the camera).

## 2026-12-20: Things the right size: scattered things the storyteller's height; stand-ins at their design's size

- **Measured first** (`tools/size_try.py`, the play logs' answers): the storyteller's heights, which things are drawn at, were right to within twice but for one leaning signpost (0.1 m); the designer's were often far off (a 50 m stone church, a 0.8 m tall hedge), and scattered things had only the designer's (gravel 2 m, rocks 6 m).
- **The tiny trees were the drawer's:** a scattered thing with a like thing standing in was drawn at the stand-in's own size, about a metre. Now a stand-in is scaled to its design's size, as a made shape is.
- **Scattered things get the storyteller's height** (draft 36: `height_m` on each): trees 12 to 18 m, heather 0.6 m, reeds 1.5 m on the dev set, the score the same (79%, against 80%). The drawer draws one that tall.
- **Learned:** the storyteller sizes well; the designer, asked with only the words, doesn't, so a size comes from whoever knows the scene. Trees taller than a cottage is checked in the next playtest, with the ride.

## 2026-12-20: Plan: the ride, then sound, ground, sizes, weather and the expected; a village's cottages no longer added by code

- **The plan's new order:** after what you ride in come basic sound and music (CC0 sounds picked by meaning; sound made by AI waits till after the PoC), the ground in places (gardens, yards, a path to each thing), things the right size, weather as the scene's own, and the expected filled in (side roads, a village's other houses, a forest's undergrowth, asked of the model), then one retrain for them all.
- **Taken out: the old reading's cottages** (`SpecRepair.SETTLEMENT`): code added cottages to any village, town or city with fewer than 3, 6 or 9 buildings, a rule correcting the model (golden rule 4). It only ran in the old reading, not today's game; filling in what a place would have is the model's job, in the plan's "the expected filled in".

## 2026-12-20: Making things faster

The first playtest of our own storyteller worked, but things queued: 5 named in 2½ minutes, none made. Each took 75-90 s against a narration every 25-30 s.

- **Where the time went:** Klein's painting itself takes 2 s. Most of a picture's 20-31 s was its text encoder (Qwen3 4B, 7.7 GB) on the processor. Most of a shape's 32-49 s was cutting the thing out of its white background (rembg's model, 19 s on the processor); TripoSR itself is under 1 s on the card.
- **The text encoder at 4 bits, on the card:** a 2.5 GB copy through ComfyUI-GGUF. 7 s a picture when Klein stays loaded, pictures nearly the same side by side. With ComfyUI keeping 1.5 GB spare it squeezed in beside Klein and spilled into the PC's memory; at 3 GB spare they take turns. The game still unloads Klein after each picture, so in the game it's 19-20 s.
- **Cut out by colour:** the storyteller now asks for a flat background in one bright colour that's nowhere on the thing (it picked lemon yellow for a willow, teal for a white lighthouse), and the shape server cuts by that colour in 0.1 s, as cleanly as the model on a willow's fronds, a windmill's lattice and a white lighthouse. Klein paints a ground shadow despite "no shadow"; shadows (the background's colour, darker) are dropped too, all but a faint smear by the willow.
- **Tried and dropped:** the 8-bit encoder on the card (spilled); the cut-out model on the card (2.7 s, but 8.3 GB, spilled); quicker cut-out models (a white halo, a lattice filled solid, parts lost); painting at 512 px (no quicker); asking for the thing "floating in mid-air, lit evenly from all sides" to stop the shadow (still a shadow, and backgrounds turned to gradients).
- **Klein at 4 bits, kept loaded:** unsloth's 2.6 GB copy (3.9 GB before) paints nearly the same pictures, same prompts and seed. With it and the encoder both small, the game no longer unloads Klein after each picture: 7 s a picture instead of 19-20.
- **Now:** about 22 s a thing, from 75-90 s. Next, a playtest watching the card, then TripoSR on the card.
- **Voice on the processor:** whisper's small model on the processor hears the test recording word for word in 3.5 s (the big one, 17 s there), freeing 1.2 GB of the card for making.
- **The right thing first:** waiting things were made first come, first served, even after they'd been passed. Now the nearest ahead goes first, and things behind the traveller are dropped (made if said again).
- **The playtest after:** about 22 s a thing once running, but it felt like 60. The first thing took 77 s (the painter and shape-maker starting); 2 of 5 fell back to the slow cut-out (Klein shades the background, darker at the bottom); and things passed before their turn stayed blocks. Now the two start behind the title card, the quick cut-out fits the shading (all 6 tried, 0.35 s each), and passed things are made later rather than dropped. The card looked good most of the time.
- **TripoSR on the card, by shrinking ComfyUI:** on the processor a shape takes 13-15 s (8 cores 12 s, a coarser grid 10 s); on the card 1 s, but beside Klein kept loaded the card reached 10.85 GB before the game's drawing, even at half precision. ComfyUI while painting held about 6 GB: Klein and its encoder side by side. Made to take turns (`--disable-smart-memory`), at 512 px, with TripoSR at half precision handing its working memory back after each shape: painting peaks at 10.6 GB (about 11.6 with the game), 5.5 s a picture and 0.6 s a shape. **About 6 s a thing, from 75-90 s at the start of the night.**
- **The storyteller's voice as an option:** Esc lists Kokoro's English voices (British and American, women and men), asked of the speaking service rather than listed in the game; picking one says a line in it and it's remembered.
- **The playtest after:** making things now keeps up, and the voice option works. Seen: rain made as 3D things (noted for later); the ground, often one flat colour, is now the biggest thing missing, so ground textures are next.
- **Ground tiles tried** (`tools/ground_try.py`): 9 grounds from playtests painted by Klein as textures seen from above, about 6 s each, the card peaking at 8.9 GB (without the game). Grass, forest floor, corn, sand, mossy stones and water read at once and nearly repeat cleanly as painted; cross-faded with a half-shifted copy, the seams go. Mud cracks and stone slabs show a pattern when repeated. Liked; next, in the game.
- **Ground tiles in the game:** each ground the storyteller names is painted once by Klein as a repeating tile (about 6 s, slipped in between things), kept by its words, and drawn over the ground's colour, tinted towards it, fading in as it arrives; where grounds meet they blend. Up to four grounds' tiles a strip. Not yet played.
- **The first playtest with tiles:** they came (the first after 57 s, waiting for the painter to start; then 8-11 s), but weren't in the list of things being made, and roads stayed plain. Now tiles go before the next thing, each ground is listed ("the ground: snow, being painted"), and Esc has the storyteller's volume. The tree that stayed "shaped" was scattered trees, which were never made.
- **Roads textured, scatter made:** the way gets its own tile from its own words, running along it so ruts follow the road. Scattered things (corn, trees) are now made from pictures like other things, and drawn as their made shape at their design's size, so they no longer stay "shaped". Not yet played.
- **The world's edge:** the world only went 40-90 m ahead, so things popped in; now 300 m of more of the same (the scene carried on) is drawn ahead, and what's said takes the place of what's not yet reached, so it comes no later. What's newly drawn grows up out of the ground over 1.5 s, and drawn again as a design or made shape comes, only that thing grows. Not yet played.
- **Starting among the place left:** a play opened on bare ground ("We set off again from the village" tells the storyteller nothing, so it drew a way and ground; once 200 m of water and nothing else). Now the kept place's things and ground are drawn round the traveller first, on a short stretch of the opening's own way, and the play rides out of it. A place that kept nothing still opens bare; noted for the storyteller's training. Not yet played.
- **The playtest after:** the world going on ahead, things growing in and starting among the place left all worked (the step "the world looking real" done). Passed things still stayed blocks: in the log, said to made is about 20 s for the first thing and about 10 s more for each after, said to passed about 10-15 s. So what's said is now drawn about 120 m ahead, into the more of the same (seen at once, about 12 s more to make its things), and a rough first pass is being tried. Seen too: with a river on the left, "boats on the river" redrew it on the right (noted for the storyteller).
- **A rough pass, the only pass:** painting at 2 steps and 384 px (`tools/rough_try.py`, 6 things from the playtest) took 2.6 s against 6 s and looked nearly the same; 1 step at 256 px was blurred, and a coarser shape saved only 0.4 s. So every thing (and tile) is now painted rough, with no second, proper pass. **But the try-out flattered it:** each rough picture reused the proper one's prompt, so ComfyUI skipped encoding it (and swapping the encoder onto the card). In the next playtest a rough picture took 5.3 s against 5.5-6.4 before: the encoding and swap, about 3 s, is most of a picture's time, not the steps.
- **A quicker start:** the painter and the shape-maker now start side by side (the shape-maker had waited about 18 s for the painter), and things and tiles take turns in the painter instead of every tile first (two tiles had held the first thing back 20 s). Klein warmed up behind the title card was dropped: the first jobs arrive about 6 s in, before the painter's ready at about 20 s, so the first job already pays for loading it and a warm-up would only pay it instead. Not yet played.
- **Nothing made, from a silent fallback:** two midday plays drew nothing and made nothing. Ollama's own log showed why: loading the storyteller onto the card takes about 27 s, the game's warm-up hung up at 30 s while the makers loaded beside it, Ollama dropped the half-loaded model, and the game quietly fell back to the canned AI (empty scenes, and no making with it). Now the warm-up waits up to 2 minutes, it's logged (`warm_up`, with its error), and a fallback leaves a lasting note in the typing box.
- **The opening lost:** the next play's opening reading, usually 2-3 s, ran past 30 s and was dropped. The makers now started 3 s in, both at once, in the middle of it; before the quicker start they came after it was back. Loading them onto the card stalls Ollama (the 26 s load above was the same). Now they start once the opening's read.
- **The main window cleared:** the top-right list of what's being made is gone (the stats window, F1, shows the same), and the d-pad box keeps just its 4 options, no LB ones, at 380 px wide, its lines wrapping, so it no longer hides what you're looking at. Stopped at a place, the first four of the place's eight suggestions show.
- **Names over things, the view in and out:** X on the pad (F3) shows each thing's words above it, so in a busy scene you can tell which is meant to be which; the left stick (the mouse wheel) moves the view back or forward from where you are, for when you're put inside a thing, and clicking it puts the view back (the right stick's click already looked ahead again).
- **Back at a place, as it was:** in a playtest Russell couldn't get back to the farm: the map's "We go back to the farm." was read as still on the way (told the ways back, "go back to" is a journey: 0 of 3 arriving on the bench), and "we arrive at the farm" was called somewhere new, so a fresh farm was drawn. Now the map says "We arrive back at the farm." (6 of 6 arrive), and the game knows a place by its name, not by the storyteller's "somewhere new", which says new in 4 of 6 even arriving back, however it's asked.
- **Places have names:** "we arrive at a large village" kept "a large village" as the place, so another large village was the same one, on the map and going back (Russell spotted it). Asked for a name in the answer, the trained storyteller kept given ones cleanly ("Kettlewick") but never made one up, however asked; asked on its own on arriving, it keeps every given name and makes up a proper one in most (Haven's Reach, Harbourmouth), so that's how it's done till the retrain teaches it.
- **A map of where you've been:** a mini-map in the top right corner and the full map on Tab (or the pad's View button), kept between plays. Drawn to scale, the mini-map only ever showed where you were, the long ways between places running off it (Russell's first look), so it's a diagram: each place a dot, joined to the next by a link of one length, pointing the way it really lay. A place on it is a way to say something, never to move: a click says "We arrive back at the mill." at once; a right click puts its name in what you're typing and tells the reading what was there, so "a church in the same style as the one at the abbey" came out red sandstone like the abbey's (6 of 6 on the bench, against 0 untold). The ways between places are kept too (a lane, then a river towpath), and the storyteller's told each place's way back; but in three wordings it never rode back that way, always one stretch of its own, so that's for the retrain (Russell chose the storyteller writing the way back, not code replaying it, so "back over the hills" still goes over the hills).
- **What's already there:** the storyteller is now told what the last scene drew (the way, what's on each side, the things by their words), as already drawn. On six narrations about what's there (boats on a river already on the left, going over to the church), 10 of 12 checks pass against 3 untold; the first wording ("around them now") made it draw a farmhouse round them again in 23 of 51 ordinary narrations, the second ("already drawn: leave these out unless the narration is about one") in 6. Found on the way: every answer was drawn as a new scene ahead, so a windmill whose sails begin to turn was drawn again further on. So (draft 27, Russell's choice) each thing now says which of those round them it is, word for word from the list, or that it's new, and the game changes the one drawn, where it is, with its parts (a lit window goes on the inn already there), instead of drawing another: the referring-back checks 11 of 12, ordinary narrations 42 of 51 (as untold), and the farmhouse that came back in 5 of them was marked as there each time, so never drawn again.
- **Passed things made in time, done:** after the rough pass, the quicker start and the start's fixes, things said are made before they're passed, Russell says (20 Dec), with like things standing in meanwhile. Next: the storyteller told what's already round the traveller, so a river keeps its side and a church named again isn't made again.
- **On the ground:** made shapes came out tipped (a median 21° on 8 things, up to 67° on the 64 made) and stood on a corner, because the picture was asked "from a little above" and TripoSR builds as if from level. Now the picture's asked at eye level (median 3°), and each shape is turned onto its own base as it's made: the base it would come to rest on, by the least turn, only if it's broad (a tree on its trunk, or a leaning signpost, would be knocked over: measured against the eye on 26 shapes). The 64 made shapes were levelled too (16 by more than 10°; the originals kept in made/tipped/).
- **A like thing stands in:** a thing waiting to be made is now drawn as a made thing like it, till its own is made: the church with tall windows as the stone church, a tavern as the stone inn, a birch as the tree. On 30 new things against the 61 made, the embedder alone couldn't tell (a wooden fence nearest the wooden bench at 0.73, the tavern's right answer only 0.59), so it shortlists and the storyteller picks or says none: 23 of 30 right, 0.3 s each; its wrong ones (a goat as the cowshed) go to the next retrain.

## 2026-12-18: Can a better answer draw a better map?

- **The playtest:** loose rubble came out tree-sized (its design was a heap, scattered at the heap's size); a stone arch was made from its picture after it had been passed; a tunnel was left out; and "we pass a well" became a field of wells (the well was both a thing and scattered on the ground). The stages each work on their own, but the map of what's said is wrong too often. So: train our own storyteller for the language, as our reader was trained (75% to 98%).
- **The ceiling first:** Claude answered the bench's 82 narrations blind, from the same prompt as the 9B: 82 of 82 on the checks, against the 9B's 74%. Two new checks came from the playtest (a thing named is a thing, not only scattered; nothing is both), and two new narrations (a well passed, a bridge and a tunnel).
- **Judging whole scenes:** the checks look at single facts, so a new tool draws each answer as a top-down map with the game's own drawer (`tools/scene_map.py`) and Claude agents judge pairs blind. Claude's maps beat the 9B's in 68 of 82 (marks 6.3 against 4.0). Training is worth trying.
- **But Claude's own maps showed the drawing's faults:** an 80 m hedge drawn as a small square (sizes were fitted by their average), houses "in a line" running across the road (a line ran the way each one faced), a cliff said to be 5 m to the right straddling the road, and a town wall, one thing in a ring, drawn as a single block. Fixed generally: sizes side by side, a line along the way and bending with it, something beside the way kept off it with its near edge as far as said, and one thing in a ring drawn all the way round. Redrawn and judged blind: better in 37 maps, worse in 1 (marks 5.5 to 6.4); then the walls, better in 3, worse in none.
- **The answers to learn from:** 1,200 narrations from the old game's self-play (none close to a test or the bench), answered blind by Claude agents from the game's own question, 80 or 40 at a time; 1,044 pass every check (they fit the language, nothing is both a thing and scattered, and where the traveller ends agrees with the label Claude gave the same narration for our reader). One agent was stopped partway by Anthropic's safeguards (it read as asking for Claude's own reasoning, maybe the "reading" field); told plainly that the reading is the game's description of the scene, the rest ran without trouble.
- **The language said which side is a thing's length:** a 300 m city wall came with its length as its width and facing across, which the drawer lays along the road. Draft 24 says the depth is front to back, the way it faces, so a long thing's length: 130 of 164 on the bench against draft 19's 122, so it's the game's question now. And a single long wall beside a bending road now bends with it (on a straight one it stays whole).
- **What's left is the answers':** rows said on one side when the words say both, palms standing in the bay, a train or a barge left out, a river nobody said. That's what the training answers are for.

## 2026-12-19: Our own storyteller beats the 9B

- **The 4B trained on Claude's answers** (940 of them, a tenth held back, 2 epochs, 117 min): 142 of 164 on the bench against the 9B's 130, and 58 of 62 on the narrations no draft was written against (the 9B 51), in 2.5 s an answer against 6.3, on half the card.
- **Its maps, judged blind against the 9B's:** better in 56 of 82, worse in 13 (marks 5.4 against 3.9). Still missed: hairpins and switchbacks without the sharp turn, a ferry or a barge ridden as on foot, the floating island on the ground.
- **The first run spilled silently:** past the card, Windows' driver puts memory in the PC's own instead of running out, so the training crawled at 12 s a step with 15.7 GB spilled, and its log (PyTorch's own count) looked fine. Restarted with PyTorch capped below the card and the answer's next-word guesses worked out a slice at a time: 3.6 s a step, 8 GB, nothing spilled. Every progress line now shows what's spilled, as Windows counts it, and a run that spills stops itself.
- **It's the game's storyteller now** (F5), for good: half the card and about 2.5 times faster than the 9B, and what playtests find goes into its training.
- **Suggestions at a place:** at an inn the game still suggested driving past bridges. Stopped at a place, it now asks for eight said from there: three of its things to go to, leaving, something it might have, a change while there, something odd turning up, going on somewhere nearby. And the check that a visit names one of the place's things only knew the old game's ids ("market_stall"), so every visit to the new game's things ("a stone balcony railing") was logged as wrong.
- **The 4B writes the suggestions too,** and untrained on them it passes the game's checks in 13 of 62 held-back sets (one in six with "none" in it). Claude wrote 328 sets to the game's own question, 312 passing the checks; a 25-minute top-up of its training on them (with some of its language answers mixed in) took it to 44 of 62, with no "none", and its language stayed within the bench's own spread (135 of 164; the 4B before it scored 135 to 142 on different seeds).

## 2026-12-17: Playtest: a forest of leaves, then one giant tree

- **"As we take a left turn, the scenery turns into a forest":** the reading said "a dense forest that immediately covers the ground on both sides", but the answer's things were empty: the forest was only leaves and pine needles scattered on the ground, the tiny bits seen. The second time the reading names what the answer leaves out (the waterfall was the first), so it's a pattern: the next fix, in the asking.
- **Measured, the asking can't fix it:** on paper the 9B left nothing out (8 new narrations of forests, waterfalls and rows of trees, with a new check that the word is a thing, not only fallen needles). Asked the playtest's two sentences in the game's own context, 10 times each, it misses about 1 in 10: when its reading names a forest and a waterfall, the things keep one. Three drafts asking it differently (21 to 23) were no better, and draft 21 worse overall (117 of 160 against 125), so draft 19 stays.
- **A second look, built and taken out:** after a scene's drawn, the storyteller was given its own reading and what it wrote down, and asked what was missing. On 50 saved answers (3 real misses): asked plainly, it caught 1 and added things already there to about 30 scenes (a second helicopter, a castle only remembered); asked to match each named thing first, it caught none and added none; thinking, it ran out of room every time after 33 s. Thinking with more room would hold the storyteller about a minute after every line, so shapes would wait: against "nobody waits", for 1 line in 10. So it came out; the miss stays a known weak part, for the model or its training.
- **"The trees get taller":** now twelve "massive ancient trees" in a cluster 15 m wide, each about 28 m tall, straight ahead of the traveller. The drawer squeezed a cluster into half the width it was given, so the twelve stood in one spot as one giant tree on the road. Fixed: a cluster spreads as wide as said, thicker in its middle (a test keeps it).

## 2026-12-15: The old game's gone

- **One game now:** the old one (the proof of concept, to 6 Dec) built from a list of kit pieces, with rules in code for journeys, ways of travelling, going back, walking round a place, sights in the sky and moods. It proved the idea felt good, but it was all rules, so it went: its scene, its game script, the journey and its route and scenery, going back by keywords, the sky's word lists, and their tests. 35 old word lists left the list register with it.
- **The new game is the main scene**, and the self-play, overnight and screenshot tools run it. The few parts it shared (suggestions, push to talk, the dashboard) keep their own tests; the old game's in-game tests of them were already covered by the new game's.
- **Not carried over:** letting the models go on quit (the old game unloaded them; now Ollama's keep-alive does).

## 2026-12-15: Knowing what it's making, and a forest that lasts

- **The second playtest (12:19):** "really slow but clearly making things"; 30 s into "the road enters a forest and then there's a waterfall on the right", no trees and no waterfall, and the dashboard's many numbers didn't say when they'd come.
- **Why, from the log:** the storyteller's reading said the waterfall ("cascading down a rock face on their right"), but its things left it out, so it was never coming; the forest was one cluster of 40 pines over a 50 m stretch, ridden past in 5 s, and their shape came 10 s later, behind the traveller.
- **What's being made, on screen** (top right; F2 hides it): what it's doing with a countdown ("Shaping tall pines: 4 s, about 8 s left"), what the storyteller read the narration as, and each thing said with where it's got to (a block, next to be shaped, being shaped, being made from a picture, made) and when, from how long each step's taken this play. The dashboard (F1) opens on the same, big; "Show all the stats" for the rest.
- **The third launch failed to read its own opening:** the storyteller took over 30 s and gave up, then the suggestions did. Our reader was on the card (2.9 GB), not the processor: the game asked for the processor on every look, but the call that loads a model didn't say so, so Ollama loaded it on the card, and with the 9B and whisper the card was full. The load now carries each model's options (where it goes, its context); live, our reader then loads with nothing on the card. Likely why its looks took 7 to 13 s in the playtests, not the 2 s measured.
- **What's said lasts:** when the way goes on by itself, the last scene's still groups (a cluster or a scattering of more than one, the storyteller's own layout) go on with it, as its ground already did; a waterfall, a single thing, doesn't come again.

## 2026-12-15: The whole game in the new one

- **Brought over, so the new game is the one to test everything in:** the story list above the box (each narration and what came of it: "stopped at the mill: 40 m, 3 things"), places (stopped somewhere, 5 to 8 suggest going to the things the storyteller put there), the world kept between plays (the next play sets off again from the last place) and going back, and the game playing itself (`tools/autoplay.py` now plays the new game; `--old` the old).
- **Going back without rules:** the old game spotted a return with a list of words ("back", "again", "the same"...). The new one asks: the storyteller's told the places been to, and where it says the traveller stops at one, coming from elsewhere and not somewhere new, what was kept round that place is drawn there again. Not yet tried live.
- **Walking to things** is the storyteller's: a place's suggestion ("go over to the well") is narrated like anything else, and its answer draws the walk.
- **One-off oddities** in a play (a block that vanished once) aren't chased: in a game like this there'll be plenty; patterns are.

## 2026-12-15: Voice and suggestions in the new game

- **The first playtest found the wrong game:** F5 still opened the old one (slow, its card full, no suggestions because their model couldn't fit). F5 now has one game, the new one; its choices (voice, the storyteller speaking, things made from pictures) are in its options (Esc), not a list of launch entries.
- **The first playtest (09:32):** "this feels much more like what I was hoping for than our previous rules rules rules version". The big blocks turning into real things are the point; what was missing was knowing it had heard. So what's said now shows at once, pulsing, with the seconds counted; looking round (the right stick, or the mouse) and the dashboard (F1) came over too.
- **A title card while it loads:** the title, the opening narration writing itself out, and what's getting ready; it dissolves into the first scene, so the wait reads as the words becoming the world.
- **Brought over:** push to talk (hold Alt or Y) and the four suggestions (1 to 4, the d-pad or a click). The suggestion bar now asks its game a few plain questions, so both games use the same one.
- **The card:** the 9B (5.6 GB), our reader (3.0 GB) and whisper (1.2 GB) don't fit beside what else the PC has on the card (about 2.9 GB). Whisper on the processor takes 10 s a sentence (small.en 2 s); our reader on the processor about 2 s a look, and its look never holds the player up. So our reader moved to the processor, and whisper stays on the card.

## 2026-12-15: Playable with F5, and a long journey ridden off-screen

- **F5 plays with our reader:** "Play: scenes from the language (new)" now starts with `--pair`, so the trained reader checks each narration (it falls back to the meaning reader on a PC without it in Ollama).
- **The long stretch:** asking for a shorter way was tried first, draft 19 with a sentence telling the 9B the game shows only a few hundred metres: on the night's five long-journey narrations, 5 answers in 15 came out under about 1 km (draft 19: none), and "four days pass" still gave 23 to 40 km every time. Not kept. And the 9B wasn't wrong: six days on the road is hundreds of km. So the game builds it differently instead: a way longer than 400 m is ridden off-screen and only its last part drawn, with what's at its end; the answer stays as said (rule 4: the model decides, the code builds).
- **Next:** the giant groups, then the stuck light; the next night's ride judges them all.

## 2026-12-15: The whole game, played and judged blind

- **The night's ride:** the new game played six journeys from the old autoplays by itself (20 narrations each, a picture every few seconds, nothing crashed), and Claude judged 126 of the pictures blind against what was said: **0.81 out of 3**, not one picture a 3. Mostly a straight road across an empty plain.
- **Why, from the logs:** a narration like "we travel for days" becomes hundreds of kilometres of road, and everything after it is drawn out of sight (the two worst journeys); the things named stay plain blocks because designs can't keep up (29 queued); a copse is one giant block; the light sticks at dusk because the 9B's told the sun's height and copies it; and the 9B slows from 4 s to 30 s a narration while things are made, so what's said queues minutes behind.
- **Our reader, live:** asked every narration of an old autoplay's 30 (0.2 to 0.5 s each), it agreed with Claude on whether the traveller stops 16 times in 18 (the 9B 14), and the three times it disagreed with the 9B it put the scene right. The 9B and it both stayed on the card (10.9 of 12 GB, nothing made).
- **Next:** the scene's four faults and the slowdown, before our reader learns more: the whole first.

## 2026-12-14 (night): Our own reader reads as well as Claude

- **Trained on Claude's labels:** the 4B, given an hour's training on 1,283 narrations Claude read blind, says what a narration makes happen 98% right, against the 9B's 75% and Claude's own 96%, in a seventh of a second. Never trained on the exam, nor anything like it.
- **In Ollama, and in the game:** it goes in as a model of its own in 3 minutes, all on the processor (merged, converted by llama.cpp, shrunk to 4 bits), and `--pair` asks it where the two readers disagree. On a live ride it settled both disagreements in half a second, rightly both times, where the thinking second look never answered.
- **What didn't work:** narrations written to order (the trained 4B falls to 53%: they read unlike play), and thinking (52%, and slow).
- **Asked every narration:** alone it's better (98%) than the pair (81%: the meaning reader missed most of the 9B's mistakes), so `--pair` now asks it every time; the meaning reader stays only for a game with no reader of our own.

## 2026-12-14: Two readers checking each other

- **Quick tries of the hard question** (what the narration makes happen; the 9B, one seed): asked on its own it's as right (77%) in half the time (0.75 s), and a little better on whether the traveller ends stopped (94%). Asked three times and voting: no gain, as one model makes the same mistakes each time. Asked only "stopped, yes or no" without first saying what happened in its own words: 49%, a coin toss. The reading is where its understanding happens.
- **The meaning reader:** a tiny classifier on embeddinggemma's meanings (already in the game), trained in seconds on 1,283 narrations from the old autoplays that six Claude readers labelled blind: 83% on what happens, better than the 9B, in about 50 ms. Better still together: where the two agreed (31 of 47), the 9B was right every time; where they didn't, 5 times in 16. So agreement says "go", and disagreement finds the hard ones, for a second look.
- **In the game, behind `--pair`:** the meaning reader's numbers saved for the game (58 KB) and its sum done in GDScript; where it disagrees with the 9B on whether the traveller stops, the traveller eases off and the 9B reads it again thinking, the scene put right in view if it changes its mind. Untried live.
- **The first live ride with two readers** (14 narrations from an old autoplay, headless, nothing made from pictures with `--no-make` so the night kept the card): the 9B read every scene right; the meaning reader agreed 13 times of 15 and was wrong both times it didn't (a bridge crossed, a bend rounded: "staying"), slowing the traveller for nothing. The thinking second look never answered: each next narration stopped it, and once let run it ran away (6,144 tokens of thinking, no answer). A second look has to be quick to keep up with play.
- **3,000 more labels:** twelve Claude readers, blind, about two minutes; far more of the rare movements (318 arriving and 339 leaving, against 128 and 86 in the first 1,283). Kept apart from tonight's training.
- **Training, explained:** [training.md](https://github.com/mtg101/WAISAD/blob/main/training.md), what tonight's first pass does and how to read it.
- **Set up for the night:** the proper runs (three seeds, the 9B and the 4B), the pair scored together, and the first training pass of our own reader (the 4B, LoRA, on the same labels), examined before and after.

## 2026-12-14: The bigger model isn't the answer; training is next

- **The 35B on paper:** 53 of 62 on the language against the 9B's 50, and 33 of 47 on what happens against its 36, at 24 s an answer against 7. No better, much slower. Every local model tried sits near 70-75% on what happens; blind Claude gets 96%. We'd been going round in circles trying model after model, so the 35B and fast then right are parked (the wiring stays).
- **Golden rule 10:** the game never calls Claude: everything it uses runs on the PC, and playing costs no tokens. Claude helps build it, including labelling narrations to train our own models.
- **Next:** the hard question (does the traveller stop here?) asked on its own with thinking, voting or as a plain yes or no, for one evening; then our own reader, trained (QLoRA on this PC, on Claude's readings and narrations written to a known answer), explained to Russell first.

## 2026-12-14: Fast then right, and the reading spoken

- **Fast then right, wired:** a quick model's reading is drawn at once; a bigger one (the 35B on `llama-server`) reads the same narration again behind it, with what it was told then, and the scene changes to its answer in view (`--right`, `--fast=<model>`). A scene ahead is drawn again whole; one being ridden keeps its way's shape under the traveller and takes the rest. The 9B and the 35B together don't fit on the card with Windows, so the quick model must be a smaller one (the 4B, 3.3 GB), and nothing's made from pictures while both are loaded.
- **The reading spoken:** each scene's reading is said by Kokoro on the processor (as KTBT has it), a sentence at a time: about 2½ s to make a sentence beside the busy 35B.
- **The reviewer's first read** found that the two readings' own words always differ (so every scene would have been redrawn), that a whole redraw moved unchanged things (a new seed), that a failed 35B stopped pictures for good, a late stop braking too hard, stale sentences spoken, and the plan putting tuning before the first play (rule 9). All fixed; the game version now comes straight after the paper test, and each round of improving says when it stops.

## 2026-12-14: Try the whole first, and a plan that keeps up

- **Golden rule 9, try the whole thing first; improve after:** a day went on improving pictures for a pipeline that hadn't been built. A new idea now gets the quickest version that can be played or seen end to end before any part is tuned, and a round of improving says when it stops. Rule 7 gained "measure to decide what's next, not to polish", and rule 8 "say when we're going round in circles".
- **The plan kept up by checks, not memory:** a commit without `plan.md` is refused unless it says why the plan is unchanged (a Claude Code hook, `tools/plan_check.py --hook`); the tests check that nothing names a plan step by number (a dozen had gone stale through reorders) and that links into the plan still find their headings; the golden-rule reviewer re-reads the whole plan each time. Its first read found the gate's own bugs, leftover step numbers, and two missing risks.

## 2026-12-14: A bigger storyteller, set up to try

- **Qwen3.5-35B-A3B** (a mixture of experts: 35B in all, about 3B used a word) is set up to try against `qwen3.5:9b`, run when Russell chooses: llama.cpp's `llama-server` keeps its experts in the PC's memory and the rest on the card, which Ollama can't, and the try-out tools ask it when given `--model llama:<label>` (`tools/llama_server.py`).
- **A first check:** it loads in 12 s, answers to a schema with thinking off, and takes 3.9 GB of the card and about 10 GB of the PC's memory, but writes only about 10 tokens a second (15 to 30 hoped), so the night starts by keeping more of it on the card.

## 2026-12-14: Made from pictures, live in the game

- **Overnight, on all 62 sentences' things:** 63 painted, with the text encoder on the processor now: 20 s to 3¾ min a picture with Qwen loaded beside Klein. Qwen's own check passed 56; its 7 "no"s were fair (a hawk in a landscape, a cut-off ferry and volcano, a bowl for "a natural spring"). TripoSR on the card at its finer setting: about 18 s a shape, 2.3 GB. In the old round's scenes a made helicopter, dog and scarecrow read at once; only 9 scenes shared a thing's words with the pictures, too few to judge blind.
- **The game's first live run made nothing:** Godot reads every JSON number as a decimal and sent ComfyUI its links as `["77:86", 0.0]`, which it refuses. Whole numbers go back as whole numbers now (with a test), and the game says why if ComfyUI refuses.
- **Then it played as meant:** four sentences said, and the lighthouse, shepherd's hut, smithy, well, cart and windmill each came made from its picture, 1 to 3½ minutes after being said, the storyteller still reading each sentence in 4 to 9 s. Seen riding past: the lighthouse white and whole (a little off the ground), the hut on the right, a stone smithy, the windmill on its ridge of rock (painted as part of it) but standing in the road.
- **Not yet gentle:** while painting, the card reached 11.8 of 12 GB at 100%. Next: the PC kept smooth, then your test.

## 2026-12-13: The first things made from pictures

- **The whole pipeline ran, on four things:** Qwen wrote each picture's prompt, Klein painted it (a windmill with its sails, a gibbet with chains, a lighthouse, a hut, each whole on white), TripoSR turned it into a mesh, and the scene drawer stood it in its scene. Each reads as itself, far better than a design of boxes and cones.
- **Shapes on the processor:** TripoSR at its rough setting takes about 30 s a thing with the card left free, so it can run beside the game.
- **Pictures beside Qwen clashed:** Klein and its text encoder (7.7 GB) with Qwen (5.9 GB) filled the 12 GB card, 15 to 309 s a picture, and the PC stuttered (video, windows). Heavy runs now go overnight or when asked, and the game's pipeline must keep the PC smooth. Those timings had the text encoder on the card; the tool now puts it on the processor, as KTBT does, to be timed tonight.
- **In the game, untuned:** after its design, each thing is made from a picture while the storyteller's free (`scene_maker.gd`): its prompt, Klein's painting, TripoSR's shape (kept loaded in a small server of its own, on the processor). The made shape takes the design's place, and is kept, so a thing said again comes made at once. ComfyUI and the shape server start with no window and stop with the game. Next: the game run live, measuring whether what's said ever waits on painting.
- **Small fixes:** TripoSR's up is z, a `.glb`'s y; its colours are sRGB; transformers 5 renamed its image encoder's weights, so it's kept below 5; PyMCubes stands in for torchmcubes, which needs a compiler this PC hasn't got.

## 2026-12-13: Things on the side they're said to be

- **A windmill "to our right" was put on the left in 10 of 11 picture rounds.** The drawing reads sides correctly; the AI was writing the wrong side. Ten new sentences with a thing on a named side (a lighthouse, a quarry, cliffs and sea, a gibbet...) and a check of which side each lands on showed it: draft 15 had the side right 42 times of 78, and things said to be on the right went left 30 times of 42. "-90 left, 90 right" seems to read the maths way round.
- **Draft 19** says it plainly: on the traveller's right hand is positive, on their left negative. Sides right 61 of 78, and the whole paper test 202 of 248 (draft 15 194). Now in the game. Draft 20 (the side in words before the number) was no better (62 of 78) and isn't taken.
- **Pictured and judged blind,** the twelve came out 6 each: the judges chose by how things looked, and designs differ every run. Where they named a side, draft 19's was the right one. Things on the right still go left about 1 time in 3.
- **Back to the agreed pipeline.** A day went on the stand-in designs while the pipeline agreed earlier (the storyteller writes a picture's prompt, a local image model paints it, the storyteller checks it, image-to-3D makes the shape) hadn't been started. It's now the next step after your test, and the design tuning waits behind it. The last finding on designs, kept for later: a third have parts floating loose, and tall things often lie flat, because the design is told the size as width, depth, height but writes its parts as length, height, width.

## 2026-12-13: Round parts stand up

- **Draft 18** (draft 16's ground line without "however far off or briefly named"): pictures against round 6, better 26, worse 29, the same as a control with no change at all. So draft 16's 35 to 24 was most likely the judging's luck, and the game stays on draft 15. The hamlet still arrived less often (5 of 12, draft 15 8 of 12).
- **A quarter of all round parts lay on their side:** tree trunks, legs, chimneys, a windmill's tower. The design asking's one example of turning ("a cylinder turned [90, 0, 0] lies along z") was being copied as if it stood a part up. Asked instead that a cylinder, cone or capsule stands upright unturned, turned only to lie down (a wheel, an axle, a log, an oar): laid-down parts 109 of 440 to 63 of 414, nearly all now meant to lie; judged blind, better in 24, worse in 16. It's the game's design asking now, and the picture tool counts laid-down parts beside hidden ones.

## 2026-12-13: Riding through scenes from the language

- **Draft 17, on paper:** the thing's own description, which never reached the model, shown at last, and "as many as there would really be". Pictured and judged blind against round 6: better 25, worse 31. No gain, so draft 16's lead came from its ground line, the same line that read a hamlet as passed through.
- **A new game** (`scenes/scene_game.tscn`, F5 "Play: scenes from the language (new)"): each narration is read into the language (draft 15) and drawn at once on the end of the way, its things as blocks; the AI designs them one at a time while nothing's being read, and each takes its shape as its design comes. The camera rides the joined-up way; with nothing more said the way goes on as it was, and a stop brakes to a halt at the end of the way, looking down at what's there.
- **The ground runs on:** each scene's ground is three strips, along its way, on past its end and back before its start, so scenes join with no edge in sight; a side the new narration says nothing of keeps the ground it had (a lane with only its left described no longer had grey on its right).
- **Trials, live:** an answer took 4 to 10 s, a design 3 to 9 s. Scattered things nobody had designed showed as hundreds of grey blocks, so they wait for their design; the stop at the cairn drew the cairn 2.5 m ahead, out of a horizon-looking view, so the traveller now looks down as they halt.
- **What's said doesn't wait for a design:** designs have their own line to the AI, and a narration stops one in flight (live: stopped at 1 s, the next ask answered in 0.3 s); it's asked again after.
- **No more hitches to speak of:** scattered things show at once as low specks a little darker than their ground, and take their shape when designed; each part drawn once for all of them, so drawing them again went from 30 ms to 7. A new scene's ground is built straight from arrays: 70 ms to about 20.
- **A minimized Godot window stops drawing** after its first several seconds: the trials' later pictures were frozen old frames. Long rides need a window on a screen.
- **Still wrong:** an oak designed lying on its side; a windmill on the wrong side (the answer's bearing). The old game is still there until the new one has what it had.

## 2026-12-13: An eye that can see, and better pictures

- **Qwen couldn't judge pictures.** A fairer checklist eye (what the words should show, from the words alone, then each item marked yes, partly or no) gave the first three rounds 3.6, 3.5 and 3.5, though round 2's colours and view were plainly better. It said "no grey ground" under grey ground and "no boat" over a boat on water.
- **Three eyes tried** on one question: can it tell round 2 is better than round 1? Gemma 4 with the checklist barely (3.0 to 3.4, 44 of 62 unchanged); Gemma comparing the two pictures mostly picks whichever comes first; **Claude, judging the pairs blind, clearly**: round 2 better in 41, round 1 in 12. So Claude is the eye now (`tools/scene_blind.py`).
- **Round 4:** things stand on their lowest part (the AI often gave a part's middle, not its bottom, so hedges and towers floated); colours kept true (grey concrete had come out white); the land goes on to the horizon; low-sun scenes brightened as eyes get used to the dark, so dusk and night can be made out. Claude, blind: **round 4 better than round 2 in 34, worse in 12**; marks 2.5 to 3.0 out of 10. The golden-rules reviewer then found night lit as brightly as midday (rule 1: a narrated night must look like night), so night went back to darker and bluer; judged again: **better in 29, worse in 15**, marks 2.8 to 3.1. The two judgements of nearly the same pictures differ by about 5 either way: the judge's own noise.
- **Round 6: the AI says how a thing looks, part by part, before it gives the shapes.** Hidden parts fell from 19% to 6%, and Claude, blind, preferred it to round 4 in 26 sentences, round 4 in 11: a lighthouse with its lamp room, an engine with its funnel, a ring of standing stones. It's now the design schema.
- **Drawing what the traveller rides made things worse** (round 5: worse than round 4 in 28, better in 19): the cart, a big lump, stood beside everything and filled the view from any angle. Set aside until designs look like themselves.
- **Draft 16, on paper only:** every ground or water in view is its own entry, however far off, and of each thing as many as there would really be, a ring going all the way round. Pictured and judged blind it beat round 6 by 35 to 24, where a control (draft 15's other answers) lost 27 to 31. But in the game's bench a hamlet the road drops into became somewhere passed through, 3 times of 3 (draft 15 calls it an arrival half the time, draft 16 one time in 6): "however far off" seems to read as passing by. So the game stays on draft 15. Along the way: the thing's own description (one entry per kind, with a count) has never reached the model since draft 9, as the guide shows only a list's own line.
- **Still wrong, mostly in what the AI says:** no ship, camels or pony in the answer at all; a doorway placed inside the inn; a windmill "on a ridge" given as 45 m up in the air. And designs vary run to run: a sleigh one time, a cube the next.

## 2026-12-13: The first pictures from the language

- **A new scene drawer** (`scripts/scene/scene_drawer.gd`) knows only shapes, numbers and colours. It draws the language's answer as it stands: the way from its stretches, the ground by side, scattered things by density, things by where, how many, how big and how laid out, particles and light. It never reads a word: the AI designs each thing out of simple shapes, and the words are only the key to its design.
- **Pictures of all 62 test sentences** (`tools/scene_try.py`), from draft 15's answers. An AI eye (Qwen, shown the picture without the words, then the words) scores each 0 to 10: **1.5**. My own look agrees. A balloon, a night graveyard and a sandstorm come through; most are washed out, look at empty sky, or show one block where a town should be. Every cause is in the drawing or the design asking, not the language.
- **Draft 15 is in the game:** what the traveller rides carries to the next narration. Qwen right 40 of 40 on the ride, 197 of 248 overall; it still mostly drops the "in" or "on".
- **How we work now:** every step ends with pictures and the eye's score; a separate Claude reviews each change against the golden rules (tonight's found no rule broken and six bugs, all fixed).

## 2026-12-12: The language in the game, and what the traveller rides

- **On the road, the storyteller writes each narration in the language first,** and its answer says whether the traveller stops. Code no longer reads the words for stops: `STOPS_AT`, `WAY_PARTS` and their kin are gone (the register down from 209 lists to 193).
- **The bench, before and after:** the kind right 128 of 141 times against the old readers' 140. Half the misses are the language being right about a stop by a herd of cows, which the old game can only show as arriving somewhere; the rest are weather read as stopping. Kept, and the asking is next.
- **Draft 12 adds `riding`:** what the traveller travels in or on, in their own words. Right 37 of 40 times on Qwen across a ferry, a little train, a rowing boat, camels and a sleigh, with the score within noise.

## 2026-12-12: The language, settled

- **Draft 11 is the language to build on.** Qwen 81%, Gemma 89%, and 163 of Qwen's 184 answers leave a builder nothing to guess.
- **How it got there:** draft 9 closed the builder's gaps and lifted the score. Draft 10 asked for three more things at once and Qwen fell to 73%. Draft 11 kept only the one that mattered, "along" in metres.
- **The lesson:** a model asked to fill in what the narration doesn't say gets worse at what it does say. A blank length or source is the builder's to fill, not the model's.
- **Next:** the game onto the language, a stretch of journey first.

## 2026-12-12: Could one builder build it?

- **Qwen stays the storyteller.** Gemma writes the language better, but leaves no room on the 12 GB card for the game, speech and the meaning-matcher. The card's mark is now 11 GB, near spilling, not a strict 10.
- **The builder check:** a new tool reads every answer as a builder would. 72 of Qwen's 184 answers could be built without guessing.
- **Nothing needs a new kind of builder:** a way, ground and scattering, a designer that makes anything from its words (278 different things in 184 answers), five layouts, five movements, parts, particles and light.
- **The guesses are gaps in the asking:** where things are when the traveller goes on, how far a row or ring spreads, how long a stretch is, and four things the language can't say yet: water, facing, parts' positions, one way to spin.
- **Draft 9 closed them, and the score went up too:** Qwen 82% (from 77%), with 127 of 184 answers buildable without guessing (from 72). Gemma 90%. What's left is mostly one unclear question: both models give "along" in metres, not 0 to 1.

## 2026-12-12: The language, eight drafts in a night

Can the storyteller write a narration in building blocks: the traveller's way, the ground, things with where they are and how they move, particles, light? The first draft said yes on 7 of 32 tries, 20 s an answer, and some answers ran out of room. Overnight, eight drafts, each run on Qwen, read and rewritten, against 46 narrations written fresh: 31 to write the drafts against, 15 held back and only scored. The best, draft 6, gets 77% right on Qwen and 89% on Gemma 4 12B, in about 5 s. The blind Claude reader gets them all.

The big find was that the model never sees the schema's descriptions. Ollama uses the schema to shape the reply, nothing more, so every definition I'd written into it ("at a place means...") reached the blind reader and not Qwen. Putting a guide to every field into the prompt doubled the score and halved the time. After that, smaller things helped: choices named by what they look like ("spinning in place" rather than "spin"), "take the narration literally" (the floating island stopped sitting in the water), and "the journey goes on unless it says it stops".

Gemma does the language better than Qwen, and faster, but it takes 8.8 GB of the card and the budget is 10 for everything, so that's a choice in the plan. The misses left are shared: a traveller who isn't said to move taken as stopped, a town's wall as lines rather than a ring, things that follow us read as crossing.

## 2026-12-11: The dead lists gone

The audit ([audit.md](../audit.md)) went through every `.gd` file for code that does the model's thinking for it: reading the narration's words, correcting its answers, giving it menus. About 4,400 lines, a quarter of `scripts/`. Most of it goes as the language replaces it, but some was dead already, and that's gone now. The lessons from retries had been kept but not shown since the third night, when they turned out to make first tries worse. The word book asked the model what words were, to fill the checks' lists. The word-book bench went too, with the night report's and the overnight runner's word and lesson parts and the hand-built inn from the third milestone. The console now opens on an empty sky until a narration builds a place, and `tools/shot.py` defaults to the place sketch. One list moved rather than went: the word book's little words ("the", "away") now live in `coverage.gd`, on the audit's last row with the rest of coverage.

Then a check that keeps it so: `tools/list_check.py` finds every word list in `scripts/`: constants of words, regular expressions made of words, and words written in place. It holds them to a register, `tools/list_register.json`, which may only shrink. Today that's 209 lists and 2,937 words, the biggest being `coverage.gd`'s `NOT_THINGS` (185) and the families' `PARAMS` (126). A new list fails, an old one grown by a word fails, and one deleted fails until it's taken off the register. It runs with the lint, here and on GitHub. Tried both ways: a new list of shrubs and an extra settlement word each failed.

## 2026-12-11: A new storyteller: qwen3.5:9b

If code stops reading the narration for the model, the model has to understand it. So, before anything else: can it? `tools/understanding_try.py` asks a model plainly what each of the bench's 47 narrations makes happen (arriving, leaving, staying or travelling on; what's here; what's only mentioned), with no examples and no rules. A fresh Claude subagent, shown only the narrations, set the ceiling: 96%, and its two misses were labels from our own categories ("at last we reached a windswept pass" is arriving, in plain English). llama3.1:8b got 35%: it said "leaving" to almost anything, and the reading it was asked for first only copied the narration out. The bench's 98% was the rules and lists, not understanding.

Two newer models that fit the card did far better. Where the traveller ends up (at a place or on the way), the thing the engine needs: Qwen3.5 9B 89%, Gemma 4 12B 88%, llama3.1:8b 73%. Qwen's better on the finer question (75% against 67%), takes 5.6 GB against Gemma's 8 (it fits beside whisper and the embedder), answers in about 1.4 s, and reads pictures. Thinking wasn't worth it: 3 points for Gemma at six times the wait, and Qwen's thought 3,800 tokens on one narration without answering. So the storyteller is now `qwen3.5:9b`, thinking off. KTBT stays on llama3.1:8b: it asks the model to write, not to judge, which a small older model does well.

Next, the specialised AIs: training our own storyteller on narrations labelled by the blind reader, the storyteller as the eye, shapes from pictures, and surfaces from an image model.

## 2026-12-11: A change of direction: no more lists

Asking what the game would make of a few narrations showed how little of it is open. "The ground either side of the road is paved with concrete, not a sign of green in sight" gets a moor: the storyteller picks one of eight sceneries, all plants on grass. "A helicopter follows us for a while" is designed, then parked by the road: nothing keeps pace, and it only goes up with a flying word. "A hairpin bend" is a gentle one: the road never turns more than 85° from where it set out. Each is a menu the model picks from, and the narration that's off the menu quietly becomes the nearest item.

And four nights of autoplay mostly taught us words for lists: about 80 of them, where code reads the narration itself (what's a stop, a leaving, a place, a part of the way), each added when the 8B model got something wrong, each knowing only the words it was given. That's the opposite of the golden rules: ways to build whatever the player asks for, not a set list of things we know how to do.

So the nights stop, and the fifth isn't run. The rule now: code owns primitives (shapes and parts, surfaces, scattering, paths through space, particles, light), the model owns content, written in one small language that one builder builds, so nothing in the code knows what concrete, a helicopter or a hairpin is. Free movement is ruled out too: everything the traveller does is narrated, and the right stick only looks round. First, on paper and headless: can the storyteller write the narrations the engine can't do today in such a language? The fourth night's fixes are kept for now, as the bench to beat. The [plan](https://github.com/mtg101/WAISAD/blob/main/plan.md) has the steps.

## 2026-12-11: What the fourth night left, mended in code

- **The wrong kit piece, swapped:** a fire built from a lantern is a campfire, a ferry from a hut a rowing boat, a harbour (matched by meaning) from a yard a jetty, when the name has only one piece. The night spent 27 first tries on these. A "market square" built as the square was told it was wrong, too: it isn't now.
- **Long stretches:** "until we reached a high mountain pass" or "a steep incline" is reaching the land, not a place; "green pastures" aren't the village green; and "After two days of travel, a brief stop at a tavern and ..., I emerge from the copse" is a stop already over.
- **Asked to build what isn't here:** "since we left the mill", "we don't approach the village inn", "hoping for a warm fire", "asking about the last working watermill" and "the inn where we stopped earlier" asked for a mill, an inn, a fire and a watermill: 12 first tries. And a visit now brings someone else's boat ("a child playing with a small wooden boat"), as it brought a bench and a fire.
- **The morning report** counts the traveller moving on and first tries by turn of the run itself, says retries rose only when it's more than chance, and judges a quest whose goal is only "in the mountains" by the mountains.

- **Relations to nothing:** "the well by the green", "the stables by building_inn", "a cart on the hillside" pointed at things the place hadn't got, 20 first tries; now by the feature built from that piece, or else the road.
- **The quest judge** was fooled by names: "the foot of the Brindlemark Hills" isn't the village of Brindlemark, and any river isn't the River Elwynn's source. The fourth night: 10 of 60 reached.
- **The word book's wrong answers** (people that were a visit, a commotion, a child playing) were mostly right on the word bench in fresh sentences, so its question stays as it is (changing it would start the book again).

Two new long stretches on the bench, written fresh, found one more: "we crest the downs and see the sea glittering ahead" went by sea every time. The model had said road; the code that follows the way a narration names took the sea it only saw. Not now. The bench: 98% (711 of 723), 14 retried (18), nothing worse.

## 2026-12-11: The fourth night

77 runs of 30 turns, 18:27 to 02:29, with the third night's fixes (`reports/night/2026-12-10.md`):

- **Nothing stuck** (18 the third night): capping replies at 2,048 tokens ended the runaways. 3 fell back to keywords (9).
- **Retries down again:** 7.1% of narrations (163 of 2,308), from 9.5%; first tries right 94%.
- **The traveller moves on.** After three turns at a place it now leaves 55% of the time (139 of 253), from 28%, and lingers half as much. Quests got there a little more: 10 of 57 runs (7 of 62 the third night, 19 of 78 the second), the wool at last reaching the walled city's market on turn 22.
- **Long stretches are still the worst told** (80% right first time), and still mostly a stop read as arriving; passing by is now 100%.
- **The word book** no longer calls "it", "with" or "saw" people (code answers little words). Still wrong: commotion, lunch, visit, school, secret and emerge as people; nestled, central and space as places; smoke, humming and an interior not things, though each was built that night.

**"Retries didn't fall"** (1.7 a run in the night's first quarter, 2.4 in the last) is mostly chance. Counted from the run logs, the first three quarters were 2.1, 2.1 and 2.0 a run, the last 2.4: about seven more retries over 17 runs. Neither night trends through the night (the third: 3.3, 2.6, 2.6, 2.7), and with lessons not shown, nothing learned overnight should change the first tries much. The last quarter's extra were kit mix-ups that happen all night, which a retry mends: a fire built from a lantern, a market from the square, a harbour from a yard. What does rise is retries late in a run: 6.1% of turns 1 to 10, 7.8% of turns 21 to 30 (the third night 7.7% to 10.6%), mostly things named that nothing builds (18 in turns 21 to 30, 6 in turns 1 to 10): boats, ferries, a watermill, a carriage, as a run nears its quest.

## 2026-12-10: Why the third night got stuck, and what it misread

**Stuck turns were runaways.** All 18 were the storyteller never finishing a reply: Ollama's own log shows a sightings question generating 3,500 tokens at 130 a second, running off the end of its context, cut at the 30 s timeout, then the retry doing the same. Replaying the same question gave a normal answer in half a second, so it's chance, not the question. 99% of the 99,000 replies in Ollama's logs need under 500 tokens, so replies are now capped at 2,048: a runaway ends in about 16 s, its text is logged, and the retry gets another seed.

**Quests got there less because the traveller lingered.** Turns at a place rose from 945 to 1,275 while arrivals fell. After three turns at one place it's told to set off somewhere new; the second night it did 62% of the time, the third only 28%, as the turn's way of telling it ("unsure", "wondering", "very short") won over a nudge a few lines above it. Now the nudge comes last, beside the way, and the way is one that suits the road. The game itself read most staying turns right: of 1,009 visits, only a handful were really leaving. And the quest judge was fooled once: the wool for "the great market in the walled city" counted as there at a village market; a goal in a place now needs that place too.

**The ways the game misread most were code being too blunt:**
- "We don't stop to light a fire; we keep riding", "a mill comes into view, but we keep moving", "we're in a hurry to reach the city by dark", "back to the inn we stopped at yesterday": the stop check read each as arriving. A stop that's not made now isn't one.
- "Into the woodlands", "down the hill", "up the stream", very short at a place, were told they stayed. Going into, over or along the land beyond leaves; "down to the river" still doesn't.
- "Through a bustling market town" asked for a market. A market town isn't one, as green eyes aren't the green.
- "'road' is related to itself": dropped by code instead of a retry.

Six bench narrations for these, written fresh: all right on every seed (a windmill coming into view kept travelling, though a windmill isn't a kit word and is only designed once seen), nothing else worse (97%, 709 of 728).

**The word book's wrong answers:** "it", "with", "saw" as people, "that" and "those" as things: little words aren't asked about any more (code answers them). The question's examples widened (a plant by any name; a column of soldiers). The word bench, with three new narrations of the night's wrong answers: 92%, from 91%. What it calls a castle or a lighthouse, a thing or a place, is a question for you: a building's either, by the sentence, and the book keeps one answer a word.

## 2026-12-10: The third night

82 runs of 30 turns, 18:01 to 02:02, with the traveller telling each turn one of the 20 ways and the word book starting again with its new question. The morning report (`reports/night/2026-12-09.md`) answered the plan's questions:

- **Retries more than halved:** 9.5% of narrations (234 of 2,457), from 22.6% the second night. The mends in code (staying replies, things named on the way, the things a visit brings) did what the lessons couldn't. "Named, but nothing builds it" is now 2% of first tries, and no one kind of problem is behind most lessons any more.
- **Lessons still don't help.** First tries right at a place: 87% with a lesson, 95% without; on the way 89% and 90%. And the closer the lesson, the worse: 91% right at 0.65 to 0.70 alike, 86% at 0.70 to 0.80, 57% (of 21) above 0.80. A close lesson seems to pull the model into copying the old narration's answer. 69 kept lessons were judged again under the changed checks and dropped.
- **Quests got there less:** 7 of 62 runs with a goal, from 19 of 78; the monastery and fortress, often reached the second night, almost never; the Duke's castle and the island lighthouse still never. Stuck went from 6 to 18 and fallbacks from 4 to 9. A guess not yet checked: the new ways of telling it (looking back, wondering, not doing, going back) move on less, 3.0 arrivals a run. One "reached" is wrong: the wool quest's walled city counted as reached at a village market.
- **The way the game misreads most is a long stretch** (68% right first time, mostly a thing named and not built); then passing by, going back, very short and not doing (86 to 87%). Every other way is 88% or better, and unsure, wondering and looking back are 97%.
- **The word book isn't ready to take over the lists.** It learned 700 words, but disagrees with the lists on ten (castle, fortress, lighthouse, farm, camp and gate as things, not places; ridge a place; yew a thing; half and slat not things), and some answers are plainly wrong: "it", "with", "saw" and the herb moonpetal as people; collection, storage and procession as the way; "that", "those", conversation and presence as things.

**So the game keeps lessons but no longer shows them** (`Lessons.SHOWN`). They cost nothing to keep (only a retry that already happened makes one), and they're the night's record of what the model gets wrong and what put it right: the morning report reads them, and bench narrations can be written from them. The bench can still show a file of them (`--lessons`), to measure. Benched with the night's 200 lessons: 98% either way (648 of 662; 645 of 660 without), 12 retried against 15, but only 8 of the 43 narrations were close enough to be shown one, and "we stop at an inn for the night" went from 1 of 3 to 0 of 3, given the same lesson about an inn at dusk as the first night's bench. A few fewer retries on the bench, worse first tries over a night of real play: not enough to keep showing them.

## 2026-12-09: Visits that bring things, and did quests get there?

**A visit brings what else it names.** "We sit on a bench by the stables, beside a small fire": a visit goes to one thing, so the fire and the bench were "named but not built" and sent back, 104 times the second night, and the retry built them only 29. Now code adds them (`Mends.with_visit`): each kit thing named besides the one gone to comes with the visit, new, near it, and the game adds them as it adds a visit's new thing and keeps them in the world. A new thing used to wait alone to rise as you walked up; now several can. Two new bench narrations (a bench and a fire by the stables, a cart and barrels by the well) were right first time on every seed, all by the mend.

**Did quests get there?** The morning report now says, for each run, whether it reached the place its quest heads for, and on which turn. The first try looked for the quest's words in what was said, and counted "trying to locate any sign of Brindlemark" and "tracing the route to the castle" as there; it reads where the game said the narration left the traveller instead (the reply's "ends"). Read back over the second night: 19 of 78 runs got there, 12 of 39 set quests (the monastery and the fortress, often within ten turns) and 7 of 39 made-up ones (Brindlemark); the Duke's castle and the island lighthouse never.

## 2026-12-09: Twenty ways to tell it

The overnight traveller only ever said one tidy sentence, past tense, as "we": in 5,047 narrations, not one began "after we...". People don't talk like that ("the castle on the hill reminds me of the one we passed", "we saw the town but didn't stop", "after we slept at the inn..."). So there's a catalogue now, `data/narration_ways.json`: 20 ways people narrate a journey, drawn from how people tell routes and journeys (two people talking each other along a map in the HCRC Map Task, route instructions written for robots, old travel writing and fairy tales, players at tabletop and text games, speech), each with what to do and two examples written fresh. Looking back, passing by, skipping time, "after we...", the present tense, a command, directions, a correction, what's not done, wondering, unsure, "I", a long stretch, several things at once, speech with its "um"s, a feeling, going back, to a companion, and very short. The traveller is told one a turn, in turn from those that fit (on the road or at a place), and given the places from earlier to look back on; the morning report shows each way's first tries.

Two 20-turn runs: the first time it copied an example almost word for word ("okay so we, um, we go down the hill...") and gave a command as a full sentence; told the examples only show the way and never to copy them, it kept to its ways, though once it went "back" to an example's ferryman's hut that was never there. The game read 19 of 20 and then 18 of 20 right first time; the misses were a 60-word turn naming a bench, and a long stretch that fell back to keywords. The night will say which ways the game misreads.

## 2026-12-09: "After we…"

Narrations that start with what's just happened ("after we leave the village the road turns muddy", "after we pass the old mill we come to a stop by a herd of cows") had one bench narration, the bridge crossed before the rain eased, and none at all in two nights of autoplay: the traveller never talks that way. Five more on the bench (leaving a village, the mill and the cows told before and just after the mill, past a ford to an inn, leaving an inn along a river) found three mistakes, all in code, not the model:
- **"Come to a stop by a herd of cows" was sent back to be an arrival.** A stop only counted as on the way at a part of the road (a bend, a bridge, an oak); anything else was "a place", so the model's journey was asked to arrive, and it built a hamlet round the mill with crates for cows. Halting, or stopping by, beside or under something that isn't a place, is now a stop on the way.
- **The old mill passed wasn't built.** On a journey a building named isn't expected (it's usually set off from: "we leave the inn"), but "pass the old mill" says it's on the road. A building said to be passed is now expected, so the mend puts it on the road.
- **"Having left the inn behind us, we followed the river" went by boat,** every time. A journey keeps its way unless the narration names another, but leaving a place there's no way yet; now it's the road, unless the narration says a boat (oars, a jetty, casting off, aboard).

The new five went from 85% of their checks to 92% (every kind and way right); the bench's 108 others are the same, 545 of 558 with 11 retries. Told just past the mill, the model still often arrives at it first (the check sends it back), and once its reply ran on to the 30-second limit twice and fell back to keywords.

## 2026-12-09: The word book, asked better

The word book had learned about 720 words over two nights, and many were wrong the same way: words that describe or do, filed as things (ancient, golden, rusty, thatched, stood, waited), people (burly, young, us) or the way (away, forward). It was asked what each word is, but never whether it names anything. A small bench for it now (`tools/bench.py --words`: 17 narrations, 126 words, what each one is there) scored the old question at 78% right over six seeds, with 137 of 444 describing words filed wrongly.

The new question asks first whether the word names anything; a word that doesn't answers "not a noun", kept as not a thing. People come before things in the list ("never a thing"), as the first try called a monk and a stranger things. And the bench found the model sometimes closing its list after one word or none, about one asking in six, which the schema allowed: it now names every word asked, each one required. Together: **92%** right, describing words filed wrongly 41 of 444, and something to build never more often called not a thing (2 of 312 both ways). The narration bench: **98%** (546 of 558), 11 retries, the best yet.

The game's saved book was learned with the old question, and a known word is never asked again, so a book from another question now starts again when opened (the old one kept as `word_book.before.json`), as lessons are judged again when the checks change. The third night fills it afresh. Still wrong on the bench: a hat as a thing, faces, a crowd called a throng as a thing, a ford as a place, and away and forward as the way.

## 2026-12-09: Do lessons help? Mending instead of asking again

**The morning report now asks whether lessons help:** how often the first try is right for narrations shown a lesson and those not, at a place and on the way, by how alike the lesson was, and by kind of problem. Read back over both nights, the answer was no, not at a place: first tries right 59% with a lesson against 82% without on the first night, 64% against 80% on the second, and the "doesn't leave it" problem twice as common with a lesson. On the way it's about even (83% against 85%, then 84% against 80%). Lessons go to narrations like ones that went wrong before, so some of that is them getting the harder ones, but a gap that size, on both nights, and the second night's lessons making the bench worse, say the place lessons were teaching the staying check's mistakes. The report flags it at the top now.

**Code now mends what it already knows,** instead of spending a retry on it (`mends.gd`):
- At a place, a reply that doesn't leave it is made a visit in code: to the place's thing the narration names last, else a new kit thing it names, else a new feature the reply's arrival had. The second night's retries did that 144 times in 171; the rest name nothing to go to ("we stand still, taking in the scene") and are still asked again.
- On the way, kit things named but not built (a fire beside the road, a stone bridge ahead) are put on the road, as far along as they're said. The retry built them only 44 times in 177.

A mended first try is right first time, so it keeps no lesson, and the place lessons whose first reply is now mended will be dropped when judged again (their check has, in effect, changed its mind). Not mended yet: a visit that names more than its one thing ("we enter the inn, the fire crackling"), which needs a visit that brings several. On the bench, with no lessons: **98%** (545 of 558, the best yet) and 12 retries, against 541 and 19 before; every reply clean (108 of 108).

## 2026-12-09: The second night: still too strict

The second night ran 78 runs of 30 turns (8 hours) with the first night's fixes and the morning report. **Retries still didn't fall:** 22.6% of narrations against 23.6% the first night, flat through the night (6.7, 6.4, 7.2 and 6.3 a run by quarter). Runs got stuck half as often (6 against 12) and fell back to keywords less (4 against 7), the designer taught the book nothing wrong, and the lessons' re-check dropped 38 of the 147 it judged again. The lessons were at their limit of 200 by the 30th run.

Reading what the retries were for showed the checks still sending back right answers:
- **Leaving without the words for it.** Over half the night's lessons (132 of 242) were the staying check again, and most were right (crossing the crossing's bridge, walking into the inn). But "we cast off from the pier and row out", "drift downstream", "continue east towards Wenford", "head back to the main road", "exited through the main gate" and "the horses began to move" were all told they stayed. Those are leaving words now, and setting off by the compass.
- **A place's own trees.** Every place grows trees, bushes and flowers (and rocks, except at an inn), but the coverage check didn't count them, so "into the trees" at a clearing of thirty-six trees was sent back as "nothing builds it" (32 times). Now what a place grows counts as built.
- **A thing's own parts.** "The bridge's worn planks" asked for a wooden bridge's planks (31 times, often on a stone bridge). Now a kit word only ever said as something's ("its planks", "the cart's wheels") is part of that thing.

Also: with the model's seed fixed at 1, the quest the traveller made up was the same every run ("find the village of Brindlemark"), so half the night went on one quest. Autoplay takes `--seed` now, and the night gives each run its own. Whether quests reach towns can't be answered by arriving alone: there are four kinds of place, so Wenford's city gate is built as an inn with a designed gate, which is how any place is meant to be made.

The lessons judged under the old checks will be judged again as they're used, and dropped where their first reply now passes.

## 2026-12-08: Lessons judged again when the checks change

A lesson is only as good as the check that passed it, and the first night showed what a wrong check does: it makes lessons that teach its mistake. Now each lesson keeps its first reply, where the traveller was, and a fingerprint of the code that judged it. When that code has changed, a lesson about to be used is judged again first, the same way a narration is: it goes if its first reply now passes (the check that caught it has changed its mind) or its kept reply now fails. Only lessons in use are judged, so it costs a few checks after a change, never a pass over all 200. The night's 187 lessons came from before first replies were kept, so they're judged on their reply alone; on the bench 8 were judged and 1 dropped, and the bench was 97% (543 of 558, the best yet) with 13 retries, against 19 with no lessons. The morning report lists what's dropped.

## 2026-12-08: The morning report

The first night's two mistakes took an hour of digging through logs to find. Now `tools/overnight.py` (the night's script, moved into the repo) ends by writing a **morning report** (`tools/night_report.py`): what the word book learned, by kind; the lessons kept, by the problem they fixed, with examples; retries over the night; and at the top, what looks wrong. Run on the first night, it flagged everything found by hand: 141 of the 245 lessons fixing one kind of problem (the wrong staying check), retries not falling (7.0 a run in the first quarter of the night, 7.5 in the last), and the swords, candles and mushrooms the designer taught were never things, each with the narration it came in. It also found what the digging hadn't: the book disagrees with the checks' lists on six words (monastery, fortress, farm, station and wharf it calls things, not places), which matters before the lists move into the book. Undoing a word or a kind of lesson is one command, with a copy kept first.

## 2026-12-07: The first night of the game teaching itself

Autoplay ran overnight, headless: 75 runs of 30 turns (8 hours), alternating its own quests with five set ones (a letter to a castle, a monastery's map, wool to a walled city, a fishing village and lighthouse, a ruined fortress). By morning the word book held 417 words and the lessons were at their limit of 200.

**Retries didn't fall** over the night: about 6.5 a run at the start, 7 by the end. What the reports said instead was that the night's teacher had been taught wrong twice:
- **155 of the lessons were one rule, and a third of those were the rule being wrong.** At a place, a narration that doesn't say it's leaving is sent back to be a visit. But "we stopped in front of the monastery gate", at a hamlet, or "we guide the carriage through the Wenford town gates", at a river crossing, *are* leaving: they name somewhere else. The model gave in on the retry, the wrong answer passed, and it was kept as a lesson, teaching the next narration the same mistake. It also kept the traveller from ever getting away from a place, which is likely why the quest to towns and castles never got there. Now a narration naming another whole place (a monastery, a tavern, a town; not a chapel or a cottage) leaves, unless it's the place's own words, including what the arrival called it (the monastery is often built as a hamlet). The 13 such lessons still kept were taken out.
- **The designer taught the word book that swords, candles, mushrooms and seaweed are never things.** It says "not a thing" about one sighting ("the sound of a sword being unsheathed": nothing to build beside the road), which isn't a fact about the word. Now its "not a thing" has the book ask its own question instead. The six wrong words were taken out. (The book's own answers were mostly right; it calls a monastery and a fortress things, not places, so they're in the hand list now.)

Then the bench, with the night's 187 lessons and without. With them the first try was right far more often (11 retries, not 19), but one test got worse: "We stop at an inn for the night" was given two lessons about stopping at an inn, both at dusk, and stayed at dusk. Lessons leak like any example. Only taking lessons at least 0.65 alike (was 0.6) kept the gain (12 retries) with nothing worse (97%, the same as without).

So: lessons help, but a lesson is only as good as the check that passed it, and a wrong check now does twice the harm. Guards next (in the plan): a lesson that only fixed one kind of problem is checked again before it's used, and each night's report says what was learned so it can be read and undone.

## 2026-12-06: Lessons from retries

The second step towards the game improving itself: when the checks catch a mistake and the retry gets the narration right, the game keeps the narration and the spec that passed, and puts the closest kept ones (by meaning, at least 0.6 alike on the embedder; alike narrations measured 0.65 to 0.71, unlike ones 0.37 to 0.48) before a new narration as worked examples. The game keeps them between sessions, so autoplay teaches it; the bench uses none unless given a file (`--lessons`), never one made from its own narrations.

A 30-turn autoplay kept just one: of its 6 retries only 1 came back with no problems. One of the others had been told two things no reply could be at once (at a clearing, "until we come to a small wooden sign" was told it stops at a place, so arrive, and that it doesn't leave the clearing, so visit); at a place that doesn't leave, only the visit is asked for now. The bench with that one lesson held at 97%, but no bench narration was close enough to use it: whether lessons help needs more of them, from more autoplay.

## 2026-12-06: The word book

The loop so far had been "play, see what's missing, code more": nearly every fix this week was a word added to one of the checks' lists (what isn't a thing, what's a person, what's part of the way, what's a place). The idea is that the AI does that. So the game now keeps a **word book**: a word the lists don't know is asked about once, with the narration it came in (a thing to build, not a thing, a person, part of the way, or a place), and the answer is kept and read by the checks as their lists are. The designer's "not a thing" teaches it too. The game keeps it between sessions, so autoplay teaches it overnight; the hand lists still come first. It's the first of four steps in the plan towards the game improving itself; the next is learning from its own retries.

## 2026-12-06: Any kind of place, and a long run on its own

An evening with the card to myself: the bench, three 30-turn autoplays, and five places the kit has no type for (a castle, a harbour town, a monastery, a city market square and a stilt village in a swamp), each tried live, fixed, and tried again.

**The bench** came out at 95% and then, after the fixes, **97%**, the best it's scored. It caught two things the newer code was getting wrong. "A wharf" was matched to the jetty by meaning, then swapped for a designed crate, because the check for quiet swaps only knew the word lists. And the market's tents, which used to be the kit's market stalls, are now designed as tents. That's the golden rule working, so the bench now counts a design of the word said as built.

**The places** showed what "any kind of place" lacked:
- **The castle** was a three-storey house with a gable roof, the size of a hut. A new family, the fortress (walls, corner towers, a keep, a gateway, battlements), builds castles, forts and stockades. A designed thing now takes its own room in a place, measured when it's designed (at most 26 m across), instead of the room its stand-in had.
- **The harbour's fishing boats** weren't built at all, even after a retry. The kit's things an arrival names that are still missing are now added by code.
- **The fountain** was the kit's well, and nothing noticed: the well is also what stands in for any structure, so the check skipped it. It's designed now.
- **The swamp's black water** was a brown yard. Ground named for water is now water.
- **The city's market square** was a hamlet's green, ringed by trees. A village, a town or a city now has houses (3, 6 or 9).
- **Huts on stilts, a cottage made of gingerbread, a chapel of glass** are designed as said, and buildings can stand on stilts.
- **Plain words settle the family:** a gate came back a building and nets a boat. A gate is now an arch, nets are parts alone, and a castle is a fortress, whatever the model picks.

**The long autoplay** (30 turns, a quest for an astronomer's telescope):
- **Arriving where you already are:** walking up a clearing's path "until we come to a small wooden sign" became a new clearing, built afresh, twice. At a place, an arrival that stops at nothing naming a place is now a visit.
- **A river turned into a lump:** the storyteller named a feature "river" and built it as the bridge, so it was designed as a rock. Words for the setting are never designed now.
- **Not things:** an inscription ("a name 'Raven' etched into it"), branches overhead, thorns, underbrush and "a stand of oaks" aren't things to design.
- **Fewer retries:** things put "near the clearing", the place itself, now go by the road, which mends the bench's woodcutter's clearing (3 of 3).

**A second 30 turns** (a quest for a healer), with those fixes in: nothing stuck, no fallbacks, nine retries. It found more of the same kind:
- **The way changed by itself:** riding on horseback, "we leave the clearing, following the river's bend" went by river, in a boat. A journey now keeps its way unless the narration names a boat, a train, a ship, or walking, riding or coming ashore.
- **A green in "green eyes":** that asked for the village green. Kit words that are also describing words count only at the end of a phrase.
- **"Pause at the fork"** was an arrival at a river crossing. Pausing and halting are stops now, and a fork is part of the way.
- **The figure's eyes** were designed as a creature of their own, and "a kind face" was spotted as a thing. Parts of something seen, faces, eyes and the like aren't things.
- **"Riverbank"** as where a hut stands cost a retry: other words for the river and the road now mean them.
- **Visiting people built the wrong things:** going to "the woman" added the kit's shrine, called "woman", and "the figure" a hut, since the kit has no people. A new thing visited is now designed when the kit's piece isn't it: the woman is designed as a person.

**The third autoplay** (30 turns, a sealed letter for a duke's castle; nothing stuck, 8 retries): the traveller never reached a town, but it found four more slips, each fixed in code:
- **Sounds and feelings designed as things:** "a faint rustling comes from within the tree" became a stand-in, "faint rustling come", designed as a tree; "a mixture of curiosity and caution" a "mixture". Sounds, smells and feelings (rustling, scent, mixture, curiosity...) aren't things now.
- **The clearing's lantern counted as missing:** the storyteller had called it "light", built as the kit's lantern, and every visit after that named "the lantern" was told to add one. A place's things now count by their pieces as well as their ids.
- **Halting beside a tree was arriving:** "she's halted beside a massive ancient yew" arrived somewhere, and going back matched the clearing behind. Halting, stopping or pulling up beside, by or under something is a stop too, and trees and stones are on the way, so it's asked again as travel. Coming by somewhere still isn't stopping.
- **"Continue down the main road"** out of the village was taken as staying in it, and asked again: continuing down, up or through is leaving.

**Before a playtest** (no window, no live model): the bell tower's ten ivy leaves had been laid in a row through its middle, an 18 m bar across a 3 m tower, so it took 18 m of room; a row that won't fit along what it's on now goes round it, and a design with a part far off its main body is sent back, as one with a part too big is. A place's narration can have up to 5 things designed, not 3. And an eerie or bleak wood has the kit's dead trees among the oaks (the kit had them all along, on the moor).

**Moods:** "a creepy graveyard", "a cheerful inn", "a bleak moor" now colour the light, as the sky's sights do, from the player's own words. Eerie is grey-green, dim and misty; cheerful warmer and brighter; bleak drained and grey.

## 2026-12-06: Better designs, without the live model

The card was busy with KTBT's own autoplay for most of the afternoon, so this round started with the shape code and the checks:
- **Families:** a creature can have three heads (the three-headed dog had one), a tower can have sails (the windmill with ten sails was a plain tower), and anything can float or fly at a height the designer gives (the airship sat on the ground). Gallows are now listed under arches and headstones as parts alone (they came out as one box and as rock crags), and a dead tree is bare.
- **Named for less than was said:** in play, "a windmill" was built as the kit's watermill and "a stone gryphon statue" as its shrine. The storyteller had shortened them to "mill" and "statue", which the checks accept. Now a feature whose name is only part of what was said is designed as what was said: windmill, gryphon statue, and "a cottage shaped like a giant teapot". The teapot's spout ("its spout") is no longer a thing of its own.
- **Proportions:** one of the designer's parts more than twice the length of the main body is sent back.

KTBT's run let go of the card later, so it was tried live. The dog has three heads, the windmill ten sails, the airship floats 12 m up, the gallows is posts and a beam, and the dead yew is bare. Two new misses were fixed straight away. The headstones were called "not a thing", which is now taken as "made from parts" when the scene listed them. The windmill and the teapot cottage were designed but not built, because the place still called them "mill" and "cottage"; they're now renamed to what was said, and the stray "teapot" the storyteller added beside the cottage is merged into it.

## 2026-12-06: What the game playing itself found, fixed

The four things the first autoplay runs found:
- **The same bridge again:** "the bridge creaks again as we continue over it" built a new bridge each turn, five for one. A thing named with "the" that the traveller is already at ("over the bridge, at its midpoint") isn't built again. "A bridge" is still a new one.
- **Our own carriage:** "we ride our horse-drawn carriage" put the kit's carriage beside the road. What follows "our" or "my", and the carriage, horses or boat said with "the", is the traveller's own: not passed, not seen on the way, and not missing. Arriving, it still stands at the place.
- **Names:** the Black Swan Inn got swans designed. A word used only inside a capitalised name isn't a thing seen. Patrons and villagers are people (not built yet), and a reflection or a shadow isn't a thing.
- **Stopping isn't arriving:** "comes to a stop at the far end of the bridge" became an arrival at a river crossing. A stop at part of the way (the far end, the top of the hill) is travel, and an arrival that only stops there is sent back.

All fixed in code and tested with the real sentences. The live autoplay rerun waits for a quiet card: KTBT's own autoplay has it.

Decided: the storyteller's own model, `llama3.1:8b`, keeps designing. It's good for now, and it's already on the card for the narration.

## 2026-12-06: Graveyards, circling birds and sizes

Three of the things passed on the way:
- **Groups:** the designer can now say a thing is a group: many separate things together, like a graveyard, an orchard or a camp. It then asks what's in it and designs each kind. Live, "a creepy graveyard, its crooked headstones leaning under a dead yew" became 20 headstones and a yew. The headstones look like rocks for now.
- **Moving:** birds circle, each in a flock on its own circle, and creatures by the way turn their heads and wander a step or two.
- **Sizes:** in every journey logged so far, the storyteller's sizes were mostly fair. The bad ones were a deer at 0.2 m and a swan at 60. The designer now says how big one usually is, and a size more than four times off that is replaced, unless the narration says it's giant or tiny.

## 2026-12-06: Stuck waiting for the storyteller

Played by hand, the game stopped at "waiting for the graphics card" for good. Here's how it happened:
1. Pressing push-to-talk stopped a shape so that whisper could start again. That part was right.
2. The game still counted itself as idle, so the shape started over 11 ms later.
3. The shape-maker had just been let go, but Ollama still listed it while it unloaded. So the game took it for another program's.
4. The model was loaded again, and when the next narration stopped the shape it wasn't let go, because "it isn't ours". It held 5 GB, and the storyteller waited for room that never came.

Now a model that's let go is waited for until Ollama no longer lists it, and pressing push-to-talk counts as not idle: no shape starts until it's been quiet for 15 s again.

## 2026-12-06: The game plays itself

"Get the LLM to test itself." With `python tools/autoplay.py`, the storyteller plays a traveller on a quest it makes up, says what happens next turn by turn, and the game builds it, headless, with nobody at it. A report says what each turn became, how long it took, what was designed, and what got stuck or fell back.

The first runs were useful at once:
- **The traveller:** it rambled, full of a driver's chatter, so it's now kept to one short sentence. It lingered for nine turns watching a music box, so it's now told to move on.
- **"Gruff", "a fine supper" and "a warm meal"** were designed and built, taken from that chatter. The designer can now say "that's not a thing", and the stand-in goes.
- **Twenty turns** got from a bridge over the Elmsley to the Black Swan Inn and on, with nothing stuck and no fallbacks. But crossing one bridge in five steps built five bridges, our own carriage was passed by the road, and the Black Swan got a swan. Those are next ([plan](https://github.com/mtg101/WAISAD/blob/main/plan.md)).

## 2026-12-06: M9 and M10 finished

The last of M9 and M10 is done, so M11 (telling any story) has the plan to itself.
- **Going to parts of a place** (M10): the bench with code's two mends (whether a thing is new, and a "travel" that doesn't leave the place asked again as a visit) gets visits right **12 of 12**, up from 6, with nothing worse (94% of all checks).
- **The live tests** gained one for the shape-maker (the workshop makes and keeps a barrel on LLaMA-Mesh), one for the designer (a gallows that builds) and one for what's seen on the way (birds after a hill, in the air).
- **Decided:** painting LLaMA-Mesh's shapes is dropped. The storyteller's designs come with materials and are used before shapes, so the shape-maker is the fallback. Finding designs by meaning ("a pavilion" finding the tent) moves to M11.
- **Moved to Issues**, to tune when play says: the walking pace and where you stand, walking round things, trees shifting when a place is laid out again, interiors, and tense.

## 2026-12-06: Making anything

"Around the next corner is an airship with 78 cannons, and somehow our game makes something like that." The kit has 29 pieces, so most of what a story names isn't in it. Rather than hand-write each new thing, the storyteller now designs it and code builds it: the model says what it is and how many, and code places, counts, scales and builds.

It took six rounds of twenty test narrations to get here (an airship, a swamp with alligators, a teapot house, a three-headed dog, a creepy graveyard, a tortoise with a village on its back...), each designed by the live model and rendered:
- **Rounds 1 and 2: coordinates.** The 8B model counts exactly (78 cannons) but can't place parts by coordinates: they float, overlap and point anywhere.
- **Round 3: attaching.** Each part says what it's on, which side, how many and in how many rows, and code works out where. Structure got better; proportions were still wrong (the airship a box with its balloon inside it).
- **Round 4: checks.** Code finds what's wrong (a part hidden inside another, two in the same place, a number not kept) and asks once more. Crude still, and the model padded scenes with rocks and grass and picked garish colours: now scenes keep what's named plus two extras, and colours are tempered towards the material's own.
- **Rounds 5 and 6: families.** The model sketches the thing in a line first, then picks a family (a creature, a vessel, a building, a tree, a tower, an arch, a vehicle, a landform) and gives its numbers (legs, tail length, roof shape), adding parts only for what the family hasn't got. The family knows how its parts go together, which the model doesn't. About half of round 6 reads as what was asked: the circus's striped big top, the clockwork tower with its gears, the tall ship, the cypress, the whale's jawbone arch, the tortoise with its shell, the scarecrow, the ice-fishing hut. The rest don't yet: the windmill came out as a box, as there are no sails in the tower family; the airship sits on the water with no envelope; the gallows is one big box; the dog has one head.

![Round 6: each test's main thing](media/2026-12-06-make-anything-r6.webp)

**In the game:** something the kit hasn't got in a place already got a stand-in (a hut, a well or a crate by its size). Now the storyteller designs it straight after the narration, while the road carries on ("The storyteller is designing (ruined tower)"), and the place builds the design in the stand-in's spot. Each thing's designed once and kept in the world.

**The test rig** ("Make anything (the test rig)" in Run and Debug) is for judging designs: type or pick a narration, watch each step, turn the result round, and give a verdict that's kept with the design, to turn into checks later. The suggestion bar also shows what you picked now, and it can't be picked twice.

**Tried in play** (headless, with the live model): of six places with things the kit hasn't got, none was designed at first. The storyteller doesn't say when it swaps something: it names the gallows "gallows" and builds it as a rock. Code now catches that from the kit's own words, and the gallows, tortoise, dragon, scarecrow and beehives are designed. On journeys, "we go over a hill and then we see birds" kept the hill and lost the birds, and so did every other living thing named on the way. Now the storyteller is asked what's seen, in which part of the way, and how many. Kit things are passed as before; the rest is designed and stands beside the road, flies overhead, or grazes far off: a dozen crows, deer, wild ponies.

Next: groups on the way (the graveyard's headstones in rows), and things that move ([plan](https://github.com/mtg101/WAISAD/blob/main/plan.md)).

## 2026-12-06: Decisions so far

Decisions made along the way, moved here from the plan (which now holds only what's still to do):
- **Kit gaps** (5 Dec): stand-ins do for the proof of concept; more packs after, if they matter.
- **Made shapes go in, close up too** (5 Dec): a rough shape of the thing beats the nearest piece of something else. A recipe of kit parts is better still, where one can make it.
- **When the graphics card's busy, wait; never squeeze in** (5 Dec): spilling into shared memory grinds the whole PC.
- **A word near a kit entry but not close (under 0.52) isn't that entry** (5 Dec): near ones are nearly always related, not the thing (a lighthouse and the lantern, a horse and the stable). They get a stand-in sized by what kind of thing they are, then a made shape of the right thing. The line can move if play shows near ones that were right.
- **The game lets go of its models when it closes** (5 Dec), rather than leaving the card held for Ollama's half hour after you quit.
- **Shapes:** up to three tries each, keeping the first that passes the checks (usually a minute or two; a thing that fails all three isn't tried again that session). A narration stops a shape being made, and it's tried again when it's quiet: the story comes first. At most three shapes from one narration.
- **Tense** (6 Dec): left for later; "we went to the inn" is read as happening now.

## 2026-12-06: M11 begins: rainbows, northern lights, shooting stars

"We need to be able to tell any story." The first bit is the sky: name a rainbow, the northern lights, a shooting star, a full moon or a red sky, and it's there. These are few and plainly named, so code finds them in your own words. The storyteller isn't asked, and the prompt doesn't change. Each shows only when it could be seen: a rainbow by day or at dusk, but not in fog; the northern lights and shooting stars at night, fainter under cloud. They stay until the time or the weather changes. The rainbow is put ahead of you as it appears, and then it stays where it is in the world. The first northern lights were a flat green wall across the whole sky; now they come in patches, brightest at their lower edge. The screenshot tool can show them (`--sky=rainbow,aurora`), and its window now opens off the screen.

Next is the creepy graveyard, things passed on the way that the kit hasn't got, then the port city: places of any kind ([plan](https://github.com/mtg101/WAISAD/blob/main/plan.md)).

## 2026-12-06: M10, going to parts of a place

Once you've arrived, "go to the stables" or "visit the church" gets you out of the carriage and walking there at eye height, round what's in the way, to stand in front of it. Ask for something the place hasn't got ("the forge") and it's added somewhere you can't see, then rises out of the ground as you come to it. It's kept in the world, in the same spot next time. Riding on walks you back to the carriage first. At a place there are four more suggestions (5 to 8, or LB and the d-pad): three of its things and one it might have.

The bench said the model had two habits to fix. It called the stables new with them standing there, so code now decides that from the place's own things. And it called a walk to something new ("up to the tollhouse on the far bank") "travel", so the prompt now says that's still a visit, and a journey at a place that doesn't leave it is sent back to be tried again. Visits went from 2 of 12 to 6 of 12 with the prompt change. The retry hasn't been benched yet.

## 2026-12-06: Suggestions of what could happen next

Testing late at night means no talking, and typing a whole narration each time is a pain. So, while the game's being tried out, four suggestions of what could happen next are always on screen, bottom right. The storyteller writes them after each narration, from where you are, the time and weather, and what you said last. There's always one of each kind: carrying on the way, arriving somewhere, the time or weather changing, and something odd (a thing the kit hasn't got, to try the stand-ins and the shape-maker). Press 1 to 4 (with the box empty), or the d-pad on a controller: the suggestion goes in the box and is sent a moment later, the same as what whisper hears, unless you change it.

They take about a second a set, on the same model as the narrations, so they need no more of the graphics card. They have a bench of their own: six situations (setting out, a river in the rain, a hamlet, a night train in fog, a stormy sea, an inn ahead), and each suggestion is narrated to check it does what it says. In the first run, all 48 were understood, the arrivals arrived and the journeys went on (with one miss). The "odd" thing missed twice: once it was a strange carriage, which the kit already has.

Also: the shape-maker is now asked for "an elephant", not "a elephant". The first elephant wasn't made: the game was closed while LLaMA-Mesh was still loading. It's still queued.

## 2026-12-05: A testing dashboard

The game's going to be tuned for a long time, so it needs a proper way to see what it's doing. F1 now opens a dashboard in a window of its own, beside the game (on the other screen, if there is one), built from the run log as it's written:

- **Every narration's whole chain:** what you said and what whisper heard, what the storyteller was sent with, each time it was asked (how long, what was wrong, what was mended, and why it was asked again), what it meant, what it made, what was looked up by meaning and how close, what stood in, what went on to LLaMA-Mesh and in what words, and what the game did with it, down to the storyteller's raw reply.
- **Where the time went:** each narration as a waterfall of stages (hearing, waiting for the graphics card, asking, checking, building, riding to it, the reveal), timed to the millisecond; every line of the log now carries one.
- **Graphs and numbers:** how long each narration took to understand and to arrive, stage by stage; the graphics card's memory, everything and the game's own share, against the 10 GB budget; the frame rate; and across the top, the medians and worsts, retries, fall-backs, shapes made and tries passed.
- **Shapes:** each thing sent to the shape-maker, what it was asked, every try's time, faces, verdict and the start of what it sent back.
- **Models:** each one loaded, let go or waited for. The old F1 trail is a tab, and still over the game on Shift+F1.

First go: it opened in the top-left corner with its title bar off the screen, so it couldn't be moved. Now there are two ordinary windows, placed and remembered: the game, 1920×1080, just the world being narrated, and the dashboard, 1080×1920 portrait, with everything else and the buttons for testing: say something (or any of the bench's narrations in a click), make a shape now, let go of the models, ride at 2× or 4×, copy a narration's whole chain to paste, take a screenshot, open the logs. Then tabs turned out to be the wrong shape: the card's memory took three quarters of the screen, and there was no telling what whisper was doing. So it's one page now: the numbers, then **Now** (what whisper, the storyteller, the embedder, the shape-maker, the journey and the card are each doing this moment, read live from the game: whisper LISTENING for 2.3 s, the storyteller asking for 1.1 s with one waiting, the shape-maker 9 s of quiet away from starting), the buttons, the narrations and the picked one's whole chain and waterfall, six small charts, and the trail.

The colours were checked for colour-blind readers, and every bar and line has a tooltip. `game.gd` went over its 1000-line limit with it, so the story list's words moved to a file of their own.

Its first real use showed something straight away: the card at 11.2 of 12 GB, half of it "everything else", and the shape-maker never fitting. The game's share counted only its models in Ollama; whisper (1.1 GB, started by the game) and Godot's own drawing (about 1 GB) were in "everything else". Now they're counted as the game's, and Now says how it splits. And with the storyteller and embedder let go there was still about 300 MB too little for LLaMA-Mesh, so whisper now makes room too: let go of while a shape's made (only if the game started it), started again after. Holding Alt while it's away stops the shape (it stays queued) and brings whisper back: speaking matters more than a shape.

## 2026-12-05: M8, narrating out loud

Brought forward from after the proof of concept, to make testing quicker: you can say what happens now, not just type it. Hold **Alt**, or **Y** (Triangle on PlayStation) on a controller, say "we took the road over the hill, past an old shrine", and let go. What was heard appears in the narration box for a moment and is then sent, as if typed. Typing something first stops it, so a mishearing can be fixed before the world's built from it.

- **whisper.cpp hears it, on this PC.** Its server runs beside Ollama, and the game starts it when it isn't already running (hidden, no window) and stops it on the way out. It started with the `small.en` model, then moved to `large-v3-turbo` (compressed): it should hear real voices better, for about 0.1 GB more graphics memory (1.1 GB) and no loss of speed: a seven-second sentence in about 0.3 s, word for word, starting in about 3 s.
- **Why Alt:** Space types a space and Ctrl is copy and paste, but Alt on its own does nothing while typing. Alt with another key (Alt+Tab, Alt+F4) drops the recording, and so does AltGr (which Windows sends as Ctrl with Alt, for é and €), and so does a tap too short to say anything in.
- **An options screen** (Esc, or Start on a controller), kept between sessions: voice narration off or push to talk. **Always on** is there but greyed out: knowing when someone's finished speaking, with no key held, needs trying out first (narration has pauses mid-thought, and later the game's own sounds would be heard too).
- **The first try heard nothing.** Godot's usual way to record (the microphone played as a sound, caught on its way through the mixer) gave recordings chopped into pieces with silence between them, three times too long, and whisper found no words. Reading the microphone directly (new in Godot 4.5) gives clean, continuous sound. Each recording's loudness is logged now, and the last one is kept to listen to.
- **The storyteller got some of it wrong**, which wasn't the voice's fault: whisper heard every word. "It starts to rain" also made it night, and "we stop at a small farm" was taken as riding on, so no farm appeared. Both are mended in code now (the time and weather only change if you say so; stopping somewhere is an arrival, and a farm becomes a hamlet until the kit has farm buildings), and both narrations are on the bench. The prompt's worked journey ended in a fog bank on the moor, and the model kept copying it (that was the fog bank on the boat trip), so it's a plain one now, and anything passed that the narration doesn't name is taken out. Then "you take a train" while on the river came back by boat: the model wrote "aboard a steam train" and kept the river. Now the way you name wins (the last one, so "after the boat, we got on a train" is a train), and a fog bank needs fog. "We pass an inn" was heard as "we pass them in", so whisper is told the setting's words before it listens. The bench is at 96% of its checks met, from 91%: its best yet.
- **What happened to what I said?** Once sent, a narration just vanished: was it skipped, did it fail, was it coming? Now the last three show above the box, each with what the storyteller made of it ("by train: a straight stretch", "arriving at a hamlet", "not understood") and where it's got to: "starts in 120 m", "riding it now", "being built, out of sight", "comes into view in 60 m", "done". F1 (open from the start, while testing) also lists what the code mended in the model's answer. With all that, it was the first time narrating out loud basically just worked.
- **Push to talk works by keyboard and controller,** and a controller's right stick looks round now. On rails it's the only freedom there is, so it's free: your head turns as far as you like and stays where you leave it (click the stick to look ahead again). The keyboard can't look round yet: its keys are for typing, and how the two share it is still to work out.
- **Misheard and mistyped words.** "We arrive at a small time" was taken literally; now the model first writes down what you meant ("We arrive at a small village"), builds that, and the list above the box shows it when it read you differently. "We pass them in on the left" (an inn) is beyond it, though: llama3.1:8b doesn't hear the sound-alike. So whisper is now told the setting's words before it listens, to hear "inn" right in the first place. And the slow sweep when you arrive somewhere, which felt like the stick drifting, stops once you've used the stick.
- **Forks, turns and "after we crossed the bridge".** The road can fork now, with the way not taken running off to the side, and turn off at a junction or a crossroads, with the road you left running on straight ahead; bends, forks and turns go left or right as you say. A turn is gentler than a real corner, though: the ground beside the road is a strip 70 m wide either side, and bending tighter than that folds it. And narrations often start with what's just happened: the storyteller is now told where the last narration left you, so "After we crossed the bridge, the rain eased off" said just over a bridge doesn't build another one, and said anywhere else crosses one first. The model managed that 1 time in 3 by itself; a check in code makes it 3 of 3.
- **Up, down, valleys and tunnels.** The road climbs and stays up ("high on the ridge, with the whole country spread out below"), drops and stays down, goes down into a valley and up the other side, and coaches go through tunnels now, not just trains. Up high, the ground falls away either side, so you're riding along a ridge; down low, the valley's sides rise round you. Rivers and the places you arrive at stay at the land's level: the road comes back down before you reach water, change to a boat or a train, or arrive. The model got the ridge, the dale and the tunnel right every time on the bench.
- **Blue skies.** "Clear" was a third full of cloud, so it always looked like rain was on its way. Now it's a blue sky with a few small clouds and a bright sun, and there are two new weathers: cloudy (grey and dry, with softer shadows) and a storm (darker than rain, with lightning flashing now and then). The storyteller picked them up straight away: clouds rolling in, a storm breaking and the sun coming out came back right every time. Snow waits for the seasons.
- **Painted ground and a carpet of little things.** The ground was a flat green almost everywhere. Now it's painted, by a shader that works its pattern out from where each spot is in the world, so nothing tiles or repeats: grass in lush and dry patches with clumps, brush strokes, speckles and the odd flower; purple drifts of heather and grey stones on the moor; a patchwork of fields, each its own crop in rows its own way; leaf litter in woods; ripples on sand. On top, a carpet of real models (tufts of grass, clover, flowers, pebbles, ferns, mushrooms), a thousand or so to each stretch of road, growing in clumps with gaps between. They're drawn as copies of a few models, which a graphics card does far faster than as many separate things, and fade out by 80 m: the frame rate didn't move. The kit's fallen petals looked like purple arrows, so they're left out.
- **A road, not a brown strip.** The road was flat brown with a hard line where the grass began. Now it's a cart track: two darker wheel ruts (holding water when it rains), grass down the middle in patches, small stones, and ragged edges, with the grass beside it worn and trodden for a few metres. Lanes at forks and crossings are the same. Looking at it showed up a bug from the hills: the ground went muddy anywhere below where the journey started, as if it were a river bank, so a dale's floor was all brown; it's mud only where the ground's dug down now.
- **Quicker to arrive, and saying what's going on.** From the storyteller's answer to arriving took 31 s, and the model was only 5 s of it: most was the road already built ahead (often 200 m) before the bend that hides the place. Now less is built ahead, the carriage hurries once the place is ready (but not along road you narrated, and not through the reveal), and it brakes to a stop instead of crawling the last 20 m: 22 s. And what happens to what you say is shown as it happens: the narration goes in the list straight away, the line above the box says what the storyteller's doing ("Checking what it made of it... 2 s", "Asking again (it left out the well)"), a place says how far it's built ("12 of 39 things"), and anything said while the storyteller's busy waits its turn instead of being blocked. Road narrated after a place is already in view used to wait at the place until you said something else; now you look round and go on. And a second place said before you've reached the first isn't turned down any more: it waits, with whatever you say after it, and once you've looked round the first you go on to it, its dusk or rain arriving with it. Everything happens in the order you said it.
- **Clear means clear.** "Not a cloud in the sky" did make the weather clear, but clear still drew a quarter of the sky in cloud, mostly low down, where the pattern bunches up. Now a clear sky is blue (or a sunset, or stars), and cloudy is the one with clouds.
- **Tested without a microphone.** The tests hear through a fake ear that hears whatever it's told; the live test plays whisper a recording of Windows' own synthesised voice. Trying it with a real microphone and a controller is next.

- **Shapes the model makes: a first try.** LLaMA-Mesh is NVIDIA's Llama 3.1 8B (the storyteller's size) taught to write 3D models as text: corners, then faces. A 4-bit copy runs in Ollama in about 6 GB, so it would take turns with the storyteller on the card. Asked for ten things the kit hasn't got, twice each, it made a shape 17 times in 20, in a median of 24 s (most under a minute). But only two look like what was asked, close up: a signpost with two arms, and a barrel. A hay cart, a gallows and a scarecrow are roughly right from a distance; the windmills, the rowing boat, the beehive and a lantern aren't anything. The other three times it said "I cannot create images". Ollama also mistook this copy for Llama Guard (a safety checker), so its first answer was "Unsafe. S2, S11, S12"; the try-out writes Llama's chat format itself. Its settings were rough, so there's one more try before deciding whether shapes are worth building in. And it was run while KTBT was running too, which showed the game will need to manage the graphics card: never load a model that won't fit (spilled into ordinary memory, KTBT's models made switching Chrome tabs take 7 s), and never unload another program's model.
- **Judging shapes in code.** What made the bad shapes bad, by eye, turned into sums (`scripts/mesh/mesh_check.gd`), each set against the verdicts (`tests/data/shapes/`): bits hanging in the air, touching nothing that stands (the signpost's arms touch their post, so they count as held up; a scarecrow's scattered bits don't); a flat sheet; the model repeating itself (43% of one hay cart was the same faces again). They never turn down a good shape, and catch 4 of the 11 bad ones. The other 7 are sound shapes of the wrong thing, which no simple sum can see. Being in pieces turned out not to be a fault: the good signpost is a post and two arms. The try-out tool now scores every shape it makes.
- **Matching by meaning: a try-out.** Can the kit be found by meaning, not word lists? `tools/meaning_try.py` asks embeddinggemma (the same embedding model KTBT uses, and the one the game already uses to find places you've been) how near 88 words are to each catalogue entry: words already in the lists, 40 that aren't ("a hovel", "a wharf", "a pew"), and 20 the kit hasn't got at all. With each entry written as its words (better than its description), it gets every listed word, 28 of the 40 new ones, and leaves 16 of the 20 alone; a lighthouse comes out a lantern, a horse a stable, a pew a chapel. Right and wrong matches are about as close as each other, so it can't be the only judge: the word lists stay first, and meaning only fills in where they don't know a word.
- **Shapes: the second try.** With KTBT closed, the 6-bit copy, a calmer temperature and the paper's own wording ("Create a low poly 3D model of ..."), three of each: 29 of 30 made a shape, in a median of 33 s. By eye, 1 is good close up (a signpost with two arms, again), 12 pass from a distance (a cart, a lantern on a post, a boat's hull, barrels), and 16 aren't anything. No better close up than the first try, and slower. Still worth having: a rough shape of the thing beats being told the closest thing to an octopus is a cat. So shapes go in, a few tries each with the best kept, and recipes of the kit's own parts, where they can make the thing, are better still up close; a recipe can even have the model make just the part the kit lacks. The checks learned one thing from it: they had turned down the good signpost as "flat", since a post and arms in one plane is thin; now only a true sheet is flat.
- **Woods are trees.** "We wait out the storm under the trees until the rain clears" failed every run of the bench: the model rode on through woods, and the coverage check said the trees named weren't built. They were: woods are trees. Now each scenery counts as building what it plants (woods, oaks, pines and bushes; moor, rocks; a village's edge, cottages).
- **The kit found by meaning.** Words the lists don't know are now looked up by meaning before a reply is checked: "a hovel" is the hut, "a wharf" the jetty, "a woodshed" the hut; a dragon, a castle or a lighthouse isn't anything in the kit, and is logged with its nearest piece for later (a made shape, one day). Only a close match counts (0.52): a wrong piece looks worse than a shape of the right thing. Asking as "a hovel" mattered: the bare word put the hovel and the lighthouse only 0.01 apart. A new bench narration, a wharf with a ferryman's hovel, builds the jetty and the hut 3 times in 3; the rest of the bench is as good as ever (96%).
- **Minding the graphics card.** The game now waits for room before loading a model, and says so: "Waiting for the graphics card: other programs are using 6.2 GB of 12, and the storyteller needs 5.7 GB. Close something to go on." It looks again every few seconds and goes on when there's room. If a model lands partly in ordinary memory anyway, the game lets it go and waits (only its own: never KTBT's). The bench and the shape try-out check first too, and stop on a busy card. Writing the tests found a real slip: with no `nvidia-smi` to read, the first version gave up instead of loading as before.
- **Shapes made while it's quiet.** Whatever a narration names that the kit hasn't got ("a ruined tower", built as nothing) or only stood in for ("tents", built as market stalls) is queued now, at most three a narration, and not colours, people, parts of buildings or the scene. Once the game's been quiet for 15 s, the storyteller and the embedder are let go, LLaMA-Mesh is loaded through the same card check, and it gets three tries; the first that passes the shape checks is kept in the world, by its words, so it's made once. The status line says "The story's developing: shaping a ruined tower..."; F1 shows each try, its faces and what the checks said. Saying something stops it, and the thing waits to be tried again. If LLaMA-Mesh won't load (not pulled, say), nothing more is shaped that session. Then the shapes went in: a place's feature with a made shape ("the tents", built as market stalls) is built as it, scaled to fit inside the stand-in's footprint so the layout doesn't change, in one weathered-wood colour for now. Only as a place is built, so nothing changes in front of you: a shape made after you've arrived is there when you come back. And things the kit has nothing for ("a ruined tower above it") weren't built at all; now they get a stand-in, sized by what kind of thing the words say they are (a tower a hut's size, a gallows a well's, a scarecrow a crate's), which their shape replaces once it's made, as tall as three huts if it's a tower. A wrong kit piece close in meaning isn't used: the lighthouse came out nearest the lantern, and a lantern-sized lighthouse is worse than a rough one. That needed one fix in reading narrations: "a ruined tower above it" was one four-word thing, so "above", "behind", "beyond" and the like now end a phrase. And the game lets go of its models when it closes, so the storyteller doesn't hold 5 GB of the card for half an hour after you quit. Playing it found a crash I'd brought in with the models' manager: starting whisper went through the manager, which says how long it waited under another name, and the voice code read the old one. The tests' fake ear never needed starting, so it always took the other way round; now one test makes it start, as whisper does. The next play showed the shapes never got made: the storyteller was still loaded from a bench run, so it counted as another program's and stayed, leaving 1 GB free, and the shape-maker sat waiting, telling you to close something for the sake of a shape nobody asked for. Now shaping doesn't wait: with no room it says nothing, and tries again two minutes later. And "a Ferris wheel" had been queued as a "ferri wheel". The fake AI makes its shapes from the try-outs' saved ones, so it's all tested without a graphics card; that caught the tests' own made-up box failing the checks (12 four-sided faces count as 12, not 24), and "gallows" being turned into "gallow".
- **The bench across runs.** `tools/bench_history.py` (and the end of every bench run) shows each narration's score in each of the last runs, and what got worse or better since the one before. It showed at once that two narrations had failed every seed of every run: "misheard_inn" (the model can't hear "them in" as "an inn"; still open) and "rain_clears" (the woods, above).
- **F1 shows everything.** The panel showed only what the model made of the last narration. Now it's a trail of every step and decision, in plain words, with times: heard, sent, asking the storyteller (and again, and why), each answer's problems and what the code mended, the spec, what it was made into, what's queued or held, the road built ahead (greyed when nobody narrated it), and a place laid out, built, put in the road, rising and arrived. It reads the run log as it's written, so the two never disagree. Friendlier ways to show it come later; for now, seeing the steps is what matters.
- **The reveal is good.** The proof of concept asked one question: does going round the corner into a place you just described give you a little thrill? It does. So the proof of concept is done, and what's next is making the world richer to narrate.

**Next:** M9: what you name found in the kit by meaning where the word lists don't know it; then, when the kit has nothing for it, a low-poly shape made in the background, taking turns with the storyteller on the graphics card. Variations (ruined, overgrown, burnt) and recipes of parts after. (The stutter every few seconds while riding only happens while the tests are running alongside; played on its own, it's smooth.)

## 2026-12-05: M7, by river, rail and sea

![Four views from the live model's journeys: a tunnel ahead through the train's window, passing under a stone bridge in the boat, a shore coming out of the sea fog, and the jetty at the landing](media/2026-12-05-river-rail-sea.webp)

The way can be a river, a railway or the sea now, not just a road. Above, from rides with the live model: "We boarded the train and rode east through the hills, over a viaduct and into a tunnel"; "We took a little boat down the river, round the bends and under an old stone bridge"; "We set sail across the open sea in a little boat, past rocky islands", then "Out of the sea fog we came ashore at a fishing hamlet".

- **Every stretch of the way has a mode.** By river you're low in a boat (the plank-box stand-in, its bow in front of you) on a channel between banks, round meanders and under bridges high enough to pass. By rail you sit by the right-hand window of a carriage, looking a little out of it, on a track with sleepers and rails: through cuttings, into tunnels through hills (dark inside, the far mouth bright), over viaducts across valleys, past level crossings. At sea there's open water to the horizon, with wooded islands; anything passed stands on an islet of its own.
- **Changing mode happens at the water's edge or a platform.** The road runs down to a jetty and the river opens out from it; coming ashore, the channel closes behind you. The railway starts and ends at a platform. Your eye eases from the carriage's seat down to the boat and back.
- **Each mode hides a place its own way:** by river a bend with trees thick on its inside, by rail a tunnel or a cutting, at sea a fog bank. Fog banks bring their own fog now, so they hide whatever the weather. At sea the place starts to rise while the fog's still thick, so its shore shows as a silhouette first.
- **Arriving by water or rail,** the boat comes in to a landing with a jetty at the place's edge, or the train to a halt with a platform. The reveal is seen from the boat or through the train's window, then you go on into the place to look round.
- **The model already knew.** Its specs have always had a travel mode and features like tunnels; nothing in the prompt changed. An arrival that names its way ("the train pulled into...") comes that way; otherwise it carries on the way it's going.
- **Smooth again.** A tunnel's or a viaduct's stonework took about 100 ms to make, in one frame. Every stretch's ground is made on a worker thread now, as the places' already were: the worst frame riding the train was 49 ms, most under 20.

**Next:** the Gate: other people play it, to see whether the corner gives them a little thrill.

## 2026-12-05: M6, canon: going back

![The same inn twice, from two separate runs of the game: on the left, made the first time at night; on the right, the game quit and started again, the next day, after "We went back to the inn by the river."](media/2026-12-05-back-to-the-inn.webp)

Where you've been stays put now. Every place you arrive at is saved, with the road you narrated on the way, and the game carries on from it next time. Above, with the live model: "As night fell we came to an inn by a river, its windows glowing", then on over a stone bridge and through the woods past a shrine to a hamlet. Then the game was quit and started again. "We went back to the inn by the river" took the carriage back past the shrine and over the bridge, over a hill crest, and down to the same inn: the same rock by the road, the same signpost, the same bridge over the same river, by daylight now.

- **A place is its spec and its seed.** The layout is seeded, so a place saved as the model's spec plus the seed it was laid out with comes back exactly. Each new place gets a seed of its own, so two inns aren't the same inn.
- **Going back needs two things:** the narration says it's a return ("back", "again", "returned", "once more"...) and names something the place has (its type, or a feature: "the inn", "the chapel"). Of the places that pass, the one nearest in meaning wins, by embeddings of each place's description and of the narration. With the live embedding model, an inn "by the water" and a lonely inn "on the windy hills" were told apart, each picked correctly. "Back on the road" goes nowhere, since every place has a road.
- **The way back is the way you came:** the road narrated since you were last there, in reverse (eight stretches at most). The road between those stretches is made afresh, so it's the same journey, not the same tarmac.
- **The world file** is `world.json` in Godot's user folder: the seed, the time and weather, each place, and each arrival with the road before it. It's plain JSON, so you can read where you've been.
- **"Play WAISAD (a new world)"** in Run and Debug starts again; F5 carries on.

## 2026-12-05: M5, the journey and the reveal

![Riding with the live model: over a stone bridge, a hill crest hiding what's next, the inn by the river rising as the carriage comes down, and arriving](media/2026-12-05-ride-and-reveal.webp)

The game exists now. F5 puts you on a carriage seat, riding along a road at dusk. Type what happens next and press Enter. Above is a ride with the live model: "We left the town at noon and took the road east through the fields, past a crossroads and over a little stone bridge", then "Towards evening we came to a little inn by a river, with a stable and a lantern by the door". The road went through fields with hedges, past a crossroads and over a bridge across a stream. Then a hill crest hid what came next, and the inn rose out of the ground as the carriage came down towards it and stopped. The twist appears at the foot of the screen: "The innkeeper is polishing a silver cup with a cloth, his eyes fixed on the door."

- **The road is built as you go.** Each bend, hill crest, crossroads, bridge or fog bank you narrate becomes a stretch of road with its own scenery (woods, fields with hedges, hills, moor, a river alongside, the edge of a village), built about 130 m ahead and taken away behind. Things you pass, such as a shrine, stand by the road facing it. When you've said nothing, the road carries on by itself.
- **The place is built out of sight.** An arrival is laid out on a separate thread and built a few things a frame, hidden. Only when it's ready does the road get a piece that hides it: a bend in thick woods, a hill crest, or in fog a fog bank. A slow reply from the model just makes the ride longer. It never stops the carriage.
- **The reveal.** As you come round or over, the place rises out of the ground, nearest things first, chimneys starting to smoke as their houses finish. The carriage slows and stops where you look round.
- **Smooth.** Laying out a place used to load every model just to measure it (4 to 8 s). The sizes are saved in a file now, so it takes half a second, and kit models load in the background from the start. Planning a stretch of woods used to check every tree against every other (about 140 ms in one frame); now each checks only its neighbours. Riding, the worst frame is about 50 ms, and most are under 17.
- **Things the kit hasn't got are noticed on journeys too.** "A ruined tower" passed on the river was never logged, because the checks only looked at what the model built. Now they also read your words: a thing named with "a" or "an" that the catalogue doesn't know is logged as wanted. On the bench that caught the tower every time, and the mill's "creaking wheel" (there's no waterwheel in the kit), with no false alarms.
- **The console is still there** for seeing what the AI makes of a narration: "Console" in Run and Debug.

## 2026-12-05: M4, places built from narration

![The four kinds of place from the fixtures: the inn at nightfall, the ferry at the river, the hamlet green, the woodcutters' clearing](media/2026-12-05-four-places.webp)

Narrate an arrival and the place is built: the ground, the road (and the river, if there is one), the buildings where the words put them, the props, and trees and flowers round about. Above are the four kinds of place from the saved fixtures; below, the same four narrations told to the live model, each built as it came back.

![The same four narrations told to the live model: the inn at night in the rain, the river crossing with its bridge, the hamlet, the clearing](media/2026-12-05-four-places-live.webp)

- **The model says what's there; code says where.** The model gives relations ("the inn faces the road", "the stables beside the inn", "the well on the green"), never coordinates. The layout tries 72 spots for each thing, keeps the ones that fit (nothing overlapping, nothing on the road or in the river), and scores them on how many relations they meet. The first layouts hid the stables neatly behind the inn, so now a spot also loses points if it blocks the camera's view of something already placed.
- **The ground is part of the place.** A road runs through, low hills rise round it, and a river crosses if anything in the place needs one. With a bridge, the river is narrow and the bridge sits where the road crosses; without one, the road stops at the bank, by a jetty.
- **More than one of each building.** The inn, the stable, the cottage, the hut and the mill each have two or three recipes now (round or flat-topped windows, shutters, other doors, other sizes), and the seed picks one, so a hamlet isn't three copies of the same house.
- **Lanterns hang on the front wall and chimneys smoke.** Lanterns "near the inn" go on its front, lit at dusk and night.
- **The same seed gives the same place, exactly.** Each fixture's place is laid out with seed 1 and compared with a saved copy (the golden tests, `tests/golden/places/`), so any change to the layout shows up as a difference to look at. The console has a Seed box to see the same place laid out another way.
- **What the live model taught it.** Told "we crossed the river on a hovercraft and came ashore at a jetty", the model listed the wooden bridge as a prop rather than a feature, and the layout stood it in a field. Bridges, jetties and boats now go to the river whatever the model calls them. The model's places vary a good deal from run to run; the layout copes, but some come out sparse.
- **It's slow from a cold start:** 6 to 12 s, mostly loading every model to measure it. That has to come down, or at least move off the main thread, before it's built behind a corner in M5.
- **Try it:** F5, and narrate an arrival in the console; or "Look: a place" in Run and Debug (N for the next fixture, S for another seed, T and W for the time and weather).

**Next:** M5, the game itself: a carriage ride along a road you narrate, and the place you describe revealed round a corner.

## 2026-12-05: M3, the painterly look

![The inn in all nine looks: day, dusk and night down the side; clear, rain and fog across](media/2026-12-05-inn-nine-looks.webp)

The world has a look now, and weather. The inn above is the same scene nine times: day, dusk and night, in clear weather, rain and fog. The kit's models are untouched; only the way they're lit and coloured has changed.

- **Painted, not realistic.** Every material in the kit is swapped for one of three shared shaders. Light wraps round into the shadows and falls off in a few soft bands; nothing shines; and the colour is faintly mottled, like paint laid on unevenly. Leaves are cut out and sway in the wind, the whole tree more at the top than the bottom. Window glass glows warm at dusk and night.
- **One knob for the weather and one for the time.** A "look" is a list of numbers and colours: the sun, the painted sky, the fog, the colour grade, rain, wind, wet surfaces, lamps. The time of day sets the light, and the weather greys it, darkens it and brings the rain. Any two looks blend, so dusk turns to night smoothly.
- **The console has a view.** Beside the narration, the inn (still built by hand) follows the world: narrate "as night approached... the rain started to fall" and it darkens, the windows light up and the rain comes in over four seconds. That's the first thing the model's words change on screen.
- **What went wrong on the way.** The first sky had blocky clouds: the usual one-line random number in shaders loses precision far from the middle, so it was swapped for one that doesn't. Fog at night came out pale lavender, because Godot was taking its colour from the sky's lighting, which lagged behind the change; the fog uses its own colour now. And the bushes were red: the kit's common bush has autumn leaves, so the hedges are now a green one with flowers.
- **Try it:** F5 for the console, or "Look: the inn" in Run and Debug, then T for the time of day and W for the weather. `python tools/shot.py --looks` takes all nine pictures and makes the sheet above.

![The console with its view of the inn](media/2026-12-05-console-view.webp)

**Next:** M4, building places from narration: the ground, the road or river, buildings placed where the words put them, and a camera turning slowly round.

## 2026-12-05: M2 done, everything can be built

![Every building, structure and patch of ground in the catalogue](media/2026-12-05-catalogue-big.webp)
![Every prop and plant in the catalogue](media/2026-12-05-catalogue-small.webp)

Everything the model can choose from can now be built in 3D. That's M2's finish line: a grid of every catalogue item, with nothing missing.

- **Three ways to build a thing.** A single kit model (a barrel), one of several picked by the seed (five oaks, five pines), or a recipe. Recipes are houses (the six buildings: inn, stable, cottage, mill, chapel, hut) or parts.
- **Parts are where "said and done" starts.** The free kit had no well, campfire, shrine, signpost, jetty or bridges, so they're made from other pieces. The well is four stone walls shrunk to knee height, two posts, a little tiled roof and a bucket. The campfire is a ring of pebbles round three leaning posts, with a warm light. The shrine is a post with a small roofed box and candles at its foot.
- **Stand-ins, marked as such:** the carriage is a farm wagon, and the rowing boat is a plank box. A real boat and horses would need more packs. Decided: the free packs are enough for the proof of concept.
- **The model got five more things to choose from:** barrels, crates, benches, rocks and wild flowers. The bench held at 89% and got quicker (median 2.0 s, worst 5.8 s).

**Next:** M3, the painterly look: one shader over everything, and the weather and time of day.

## 2026-12-05: M2, the first picture

![The inn at dusk, built by hand from the Quaternius kit](media/2026-12-05-inn-at-dusk.webp)

The first thing WAISAD has ever drawn: the inn from "As night approached the carriage pulled into an inn, just as the rain started to fall", built by hand from the kit and seen from the road at dusk.

- **The kit is in.** Quaternius's free Medieval Village, Fantasy Props and Stylized Nature MegaKits: 338 models, CC0, about 150 MB through Git LFS. A test loads every one, here and on GitHub. A new check after every test run says how much LFS is stored and how much the next push would add, and warns before a big one.
- **Houses are recipes.** The kit has no whole houses, only walls (2 m wide, 3 m a storey), corner posts, doors, windows, roofs and gable ends. So a house is a recipe: 6 m by 8 m, two storeys, brick below and timber-framed above, the door in the middle of the front, a tiled roof, a chimney. The builder put it together right first time. This is where building things from parts starts.
- **The setting is in the prompt.** One line: rustic and pastoral, with a light early-railway edge. The bench barely moved (89%), but the model owns up to substitutions twice as often and answers faster.
- **What's missing:** the free kit has no well, bridge, jetty, boat, shrine, campfire, carriage or horses. That's next, along with recipes for the other buildings.
- **The docs are tidied the KTBT way:** the plan holds only what's left, and how things work, the model's quirks, testing and setup each have their own file.

**Next:** fill the missing pieces, recipes for every building, and the real catalogue.

## 2026-12-05: M1, making the words land

The narration now gets checked, not just parsed. Every reply is checked against the schema, the rules, and the player's own words. Anything wrong goes back to the model once, and if that fails too, a plain spec is made from keywords.

- **A bench, not a feeling.** Fourteen test narrations, each three times on the live model, scored against what they should contain. Tuning took it from 84% to **90%** of expectations met, with every reply valid and no fallbacks. Median 2.7 s, worst 8.1 s, and half as many retries.
- **It wasn't Ollama.** M0's note said Ollama writes keys alphabetically. It doesn't: Godot's `JSON.stringify` sorts keys unless you tell it not to, so the schema we sent was alphabetical, and the model decided on buildings before deciding what kind of place it was. With the order fixed, the implied detail (the stables nobody mentioned) turns up nearly every time.
- **Ask where it ends first.** A field before `kind`, "where does the narration leave the traveller?", did more than any rule. "We crossed the river on a hovercraft and came ashore at a jetty" now ends "at a jetty", so it's an arrival.
- **Examples leak.** Twice the prompt's example paraphrased a test (a bridge beside a mill; a tent), and the model just copied it. Even an example's own substitution gets copied: awnings started turning up at inns. The examples now use things no test asks for.
- **Mend, don't retry.** When the model builds the innkeeper as a building, or forgets to mark the stables it added unasked as the implied detail, code fixes it instead of asking again.
- **Words, not embeddings, for substitutions.** Each catalogue asset lists what players call it. A feature called "station" built from the stable is caught as a substitution the model didn't own up to, and logged for `asset-wanted` issues.
- **Still weak:** declaring substitutions on journeys ("a ruined tower" passed on the river goes unlogged), and "the road ran down to a bridge beside a mill" reads as a journey.

**Setting decided:** rustic pastoral with a light early-railway edge.

**Kit chosen: Quaternius.** We compared Quaternius and Kenney (both CC0, which matters because the repo is public: Synty-style paid packs can't be shared). Kenney reads as top-down, isometric 3D. Quaternius looks like a village you could walk through and look up at the clocktower, and it's modular, walls and roofs that snap together, which suits building things from parts. The free tier is plenty to learn on.

**Next:** M2. Put the setting in the prompt, import the free Quaternius kit, and build the inn at dusk by hand to see what's missing.

## 2026-12-04: M0, the narration console

The LLM is in from the first milestone. Type narration into a bare Godot console and it comes back as a world spec: what's there, how things relate, the weather and time, one implied detail and one twist.

- **Speed:** the concept's inn narration gives a schema-valid spec in about 3 seconds on `llama3.1:8b`, once the model's loaded (about 13 seconds the first time).
- **Keys came back alphabetical.** (Not Ollama's doing, as it turned out in M1: Godot's `JSON.stringify` sorts keys unless told not to, so the schema we sent was alphabetical.) With one schema for both arrivals and journeys, the inn came back as a journey with no inn in it. Two shapes, one per kind, fixed it: the model picks `arrive` first, and the place has to follow.
- **Rules can give away the answer.** An example in the prompt ("a carriage at an inn means stables and a yard") was the inn test's answer. With it swapped out, the model forgot the implied detail. That's the first thing M1's prompt tuning has to fix.
- **Embeddings work:** "tent" finds the market stall, "tavern" the inn, "lamp" the lantern. "Hovercraft" finds the carriage, which is fair.
- **Habits from KTBT:** gdUnit4 tests with a fake AI (36 tests, under 10 seconds), assets imported automatically before every test run and play, everything logged as JSON lines, and the same tests on GitHub.

**Next:** M1. Prompt tuning against a set of narrations, saving real replies as fixtures, and finding the nearest asset by embeddings.

## 2026-12-04: Concept to plan

- Wrote the concept: the player narrates a journey and the world builds itself round the next corner. Their words decide **what** is there, and the world decides **what's going on**.
- Turned it into a plan for a proof of concept with only the world, no people. It asks one question: does going round the corner into a place you just described give you a little thrill?
- Moved the LLM to the very start. M0 is a narration console talking to local Ollama (`llama3.1:8b`), so prompt quality and speed get measured before any art exists.
- Picked `embeddinggemma` for embeddings, after KTBT found `nomic-embed-text` didn't work well. Embeddings will find the nearest asset when something's missing, match places you've been to before, and later hold NPC memories.
- Set up the repo: ignores, LF line endings, Git LFS for assets, secret scanning and push protection, and this devlog on GitHub Pages.

**Next:** M0. Godot project skeleton, Ollama and fake backends, the narration console, and tests running locally and on GitHub.
