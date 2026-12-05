# WAISAD: Testing

How WAISAD is tested: what's checked automatically, what needs the live model, and what still needs a person. Setting up the tools is in [toolchain.md](toolchain.md).

## The approach

The model decides **what** is there; code checks it, and later decides **where**. Those checks are what keep a world built from AI replies coherent, so they're what the tests protect. Two habits from KTBT make that possible:

- **The fake AI and seeds everywhere.** `FakeBackend` answers from fixtures and every random choice comes from a seeded RNG, so the whole pipeline runs with no GPU and gives the same output for the same input. That's what lets GitHub run the tests.
- **Logs as evidence.** Each run logs the narration, the raw reply, the spec, its problems, repairs and substitutions and every place's plan (every placement, and why anything couldn't be placed), so a log alone shows what happened.

## Running them

- **`python tools/run_tests.py`** (or VS Code's Run Test Task): lint (`gdlint`), Godot's asset import, then every gdUnit4 test headless with the fake AI. One PASSED or FAILED at the end with the failures, a line in `reports/test_runs.log`, then the Git LFS line (`tools/lfs_size.py`).
  - `--llm` adds the live tests against local Ollama; test file names run just those files.
  - `--golden` saves the golden plans and the footprints file afresh instead of checking them (see the Golden layer).
  - It takes about a minute, most of it measuring the kit's models for the layout tests.
  - Godot comes from `tools/godot_path.txt`; gdlint from `.venv`.
- **Assets are imported automatically** before tests and play: nobody imports by hand.
- **GitHub** runs the same on every push to `main` and on Dependabot's pull requests (`.github/workflows/tests.yml`): a lint job, and a test job (the gdUnit4 action, Godot 4.7.2, the project's own gdUnit4). The kit's models come from Git LFS through a cache. The test report is kept with the run, not posted back as a check run (GitHub currently breaks that, found in KTBT). A failing run shows on the commit; fix it before moving on.

## The layers

| Layer | Where | What it checks | Needs Ollama? | GitHub? |
|---|---|---|---|---|
| **Unit** | `tests/unit/` | Seeded RNG, run log, schema check, rules, repair, coverage, prompts, fake backend, narration service, keyword fallback, substitution log, the console, houses from recipes, building every catalogue entry (models, variants, recipes), the 9 looks (complete, blending, the weather doing what it says, smooth changes, lamps), painting materials, the console's view following the narration and building each arrival (the JSON only when asked for, a new seed laying the place out again); the ground (road, river, bridged or not, level by the road); the layout with fixed footprints (every feature placed, nothing overlapping or on the road, the inn facing the road with lanterns on its front, river things at the river even when listed as props, a ring of trees round a clearing, same seed same plan); building a place from its plan; the road ahead (pieces join, never turn back, a passed bridge means a stream, a river alongside carries on, the same seed gives the same road); the scenery (nothing on the road or in the water, things passed face the road, woods thicker than meadow, a hiding bend thick with trees); the journey ridden in steps (road built ahead and freed behind, narrated road in order, an arrival hidden, revealed and reached, leaving carries on; each of road, river, rail and sea linking two places and revealing the second; a fog bank's fog); the ways of travelling (each mode's features, a train's gentle bends, a jetty and the eye eased across between land and water, platforms at the railway's ends, a tunnel through its hill and a viaduct over its valley, nothing in the water, on the track or on the tunnel, islands at sea, what hides a place by mode, the vehicles, an arrival's mode from its words); the way's level (uphill and downhill change it and it stays, filler brings it back, a valley dips and comes up again, the ground up high slopes back down to the land, water and a change of way start at the land's level, what hides a place ends there, a stream up high just below the way, a road through a tunnel); forks and turns (a bend, fork or turn going the way it's told, a fork's other way off to the other side, a turn leaving the road running straight on, a crossroads turned at, turning the same way again never turning back, by water and rail a bend; nothing standing on the way not taken; left and right read from the words, and put right in the spec; where the last narration left the traveller told to the model, and a thing named there not missing); the time and weather kept unless the narration changes them, only what's named passed on a journey, the way of travelling the narration names, no fog bank without fog, and a journey that stops somewhere reported; voice narration (push to talk by Alt or the controller's top button, dropped for Alt with another key, AltGr or a tap; a recording as 16 kHz mono WAV; whisper's text cleaned; the options kept; in the game, on a fake ear: what was heard shown then narrated, held back if it's changed, nothing heard nothing sent, Esc's options turning it off); the game on the fake AI (the list above the box saying what each narration became and where it's got to, and a narrated journey's progress from queued to passed; the checks reading what the model says was meant, unless it's a rewrite; the right stick turning the head all the way round, where it stays, up to the most it can tilt, and a click bringing it back; and quit, start again, go back: the same place, by the road narrated before); canon (saved and loaded the same, a place from canon laid out the same, a seed for each new place, the way back in reverse); going back (only a return, only to a place it names, the nearest in meaning, never where you are); things named that the kit hasn't got (a ruined tower, a hovercraft) and no false alarms | No | Yes |
| **Data** | `tests/data/` | The catalogue and every fixture fit the schema and keep the rules; each fixture is the one its own narration finds; the prompt's examples fit; every kit model loads with a mesh, and every pack has its licence and is credited | No | Yes |
| **Lint** | `gdlintrc` | GDScript style and static checks | No | Yes |
| **Live LLM** | `tests/llm/` | The real model: the inn as a schema-valid spec within the time budget; embeddings find the right asset for "tent", "tavern", "lamp"; one narration for each of the four place types comes back as that type and is built with every feature placed or explained; going back finds the right place with the real embedding model, two inns told apart by what was said about them; whisper.cpp hearing a recording (`tests/data/voice/`, Windows' synthesised voice) with at most one word missed, in under 3 s (whisper-server started if it isn't running) | Yes | No (skips itself unless `WAISAD_LLM=1`, which `--llm` sets) |
| **Bench** | `tools/bench.py` | How good the prompt is: see below | Yes | No |
| **Golden** | `tests/golden/` | Every arrival fixture's place, laid out with seed 1, compared byte for byte with the plan saved in `tests/golden/places/`; and `assets/footprints.json` against the kit's models measured afresh. When a change is meant: `python tools/run_tests.py --golden`, then look at the diff before committing. Skipped where the models are LFS pointers | No | Yes |
| **Visual** | `tools/shot.py --looks` | Screenshots of the 9 weather × time combinations, of places (`res://scenes/sketch/place.tscn --fixture=<name>`, or `--narrate="..."` live), and of the game: `python tools/shot.py res://scenes/game.tscn --shots --every=3 --until=90 "--say=...||..."` (add `--fake` for the canned AI) rides, narrates and saves a picture every few seconds to `reports/shots/game/`, printing where the journey's got to and the worst frame time since the last picture. Judged by eye for now; against saved references later, if stable | No | Later, if stable |

Strict warnings are errors (`project.godot`): unused variables and parameters, shadowing, mixed-type ternaries. gdUnit4's `do_skip`/`skip_reason` arguments need `@warning_ignore("unused_parameter")` and `# gdlint: disable=unused-argument`.

## The bench

The tests say pass or fail; the bench gives the prompt a score. `python tools/bench.py` runs every narration in `data/test_narrations.json` through the live model with seeds 1, 2 and 3, and checks each reply against what it should contain:

- **Always:** it fits the schema with no fallback (`valid`), and no rule or coverage problems are left (`clean`). For an arrival, an implied feature and a twist.
- **Per narration, as listed:** `kind`, `place`, `mode`, `time`, `weather`, `build` (assets that must be built: any one of each group), `asked` (words that must be logged as substitutions), `not_built` (assets that mustn't be: a bridge already crossed), `ways` (forks, turns and bends with their sides, in order: `["turn|crossroads", "left"]`). A narration's `state` can say `where` the last narration left the traveller.

The summary (percentage met, latency, retries, a table of misses) goes to `reports/bench/<label>_<time>.md`, every reply in full to the `.json` beside it, and its own logs to `reports/bench/logs/`. `--only id,id`, `--seeds 1` and `--label name` narrow it down. Run it after every prompt or schema change and compare with the last one; results and what was learned go in [llm-tuning.md](llm-tuning.md). It takes a few minutes, so it runs in the background.

The narrations cover the four place types, journeys by road and river, forks and turns, a narration starting with what's just happened (told where it has, and where it hasn't), weather and time changes, and awkward ones (a hovercraft, a station, a contradiction, almost nothing). **Prompt examples must never paraphrase one of them**, or the bench measures the prompt, not the model.

## Fixtures

`data/canned/*.json` hold a narration, the world's state and the spec, and `FakeBackend` replays the closest one. Real replies are saved from the console (**Save as fixture**) or picked from a bench report. Each one's `source` says where it came from. The data tests check every fixture still fits the schema and the rules, so a schema change shows which fixtures need refreshing.

## Not automated yet

- **A real microphone and controller:** push to talk, tried by hand (the tests use a fake ear, and the live test a recording).
- **Does it feel good?** The PoC's question, answered by people at the Gate (see [plan.md](plan.md#gate-is-the-reveal-any-good)).
- **Does it look right?** Until the visual tests exist, judged by eye from screenshots: `python tools/shot.py [scene]` saves one to `reports/shots/`, and `--looks` saves all 9 looks and a sheet of them to `reports/shots/looks/`. Shaders only compile in a window, so this is also where a broken shader shows (shot.py prints Godot's errors).
