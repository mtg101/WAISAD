# WAISAD: The audit: what goes

Every piece of old list-style code, against the [golden rules](golden-rules.md) and the language: what it decides, what replaces it, and when it goes. A working file: each row comes out when its code is deleted, and the file goes when it's empty. The old game went on 15 Dec, and its rows with it; what's left is the old spec pipeline, still used by the console, the rig, the sketches and the bench, and in part by the game (`NarrationService`, `Suggestions`). Taken 11 Dec 2026 over all 107 `.gd` files in `scripts/` (17,692 lines) and the night tools.

**Kinds:** READER (code reads the narration's words to decide what it means), CORRECTION (code repairs or second-guesses the model's answer), MENU (content the model must pick from, or that code decides by kind), Everything not listed is kept: geometry, shaders, the journey and the reveal, layout scoring, the camera, voice, saving, model loading, the dashboard, the run log.

**When:** the journey and the place have moved to the new game, so **J** and **P** now go with the old pipeline; **Last** once nothing calls it.

## J: with the journey stretch

| What | Kind | Lines | Replaced by |
|---|---|---|---|
| `spec_schema.gd` travel enums: `TRAVEL_MODE`, `SEGMENT_FEATURE`, `SIDE`, `SCENERY`, `TIME_OF_DAY`, `WEATHER`, `_travel`, `_change` | MENU | ~70 | the language's stretches, ground, light, particles |
| `make/sightings.gd` (`AIR_WORDS`, `PLANTS`, `LAND`, `kit_piece`) | READER, CORRECTION | 152 | the language's `things` with `stretch` and `path` |
| `atmosphere.gd` `TIMES_OF_DAY`, `WEATHERS`, `TIME_LOOKS`, `WEATHER_LOOKS`, `MOOD_LOOKS` | MENU | ~60 | `light` numbers and `particles`; the rendering stays |
| `narration_service.gd` `LEAVING`, `INTO_THE_LAND`, `COMPASS`, `staying`, `elsewhere`, `ROAD_WORDS`, `BOAT_WORDS`, `kept_way` | READER | ~110 | the model's `ends`, `place`, the stretch's way |
| `spec_repair.gd` `_unsaid_changes`, `_unsaid_passing`, `_said_sides`, `_named_way`, `_own_ride`, `_already_there`, `TIME_SAID`, `WEATHER_SAID`, `FOG_SAID` | CORRECTION | ~170 | the model's answer |
| `mends.gd` `passed_on_the_way` | CORRECTION | ~70 | the model's answer |
| `coverage.gd` journey parts: `said_passed`, `own`, `RIDE_WORDS`, `VEHICLES`, `SCENERY_ASSETS` | READER | ~120 | bench expectations |
| `bench.gd` `score`, `ways_met` | (rewrite) | ~62 | language expectations |

## P: with the place

| What | Kind | Lines | Replaced by |
|---|---|---|---|
| `spec_schema.gd` place enums: `RELATION`, `LANDMARKS`, `place_types`, the asset enum, `_place`, `_to` | MENU | ~145 | the language's `things`, `place` |
| `layout.gd` `SCATTER` by place type, river-crossing and clearing rules, `RIVER_THINGS`, `BRIDGE_DECK`, `_place_by_river`, `_jetty_anchor`, `_crossing` | MENU | ~115 | `ground.scatter`, things' `at`, `hangs_on`; the scoring stays |
| `terrain.gd` `ROAD_WIDTH` and river by type; `place_builder.gd` `GRASS`, `GROUND_KINDS`, `WATER_WORDS`, `named_water` | MENU, READER | ~25 | the way's width, the surface's colour, pattern and `liquid` |
| `stand_ins.gd` (`BUILDING_WORDS`, `STRUCTURE_WORDS`, `LIKE_WORDS`, `STUFF`, `SHAPED_LIKE`, `MADE_OF`, `ON_STILTS`, `swapped`, `narrowed`, `visit_swapped`) | READER, CORRECTION | 295 | the model's `what`, `size_m`, surface |
| `stand_in_designs.gd` `SIZES`, `SIZE_WORDS`, `SAID_SIZES`, `_said_size`, `sized`, `_not_others` | READER, CORRECTION | ~100 | the model's `size_m`; `design_one` and `make` stay |
| `kit_meaning.gd`; `tools/meaning_try.py` | READER | 251 | the model designs from its own words |
| `workshop.gd` `SHAPED_KINDS`, `NOT_SHAPES`, `want_from`, `worth`, `design_words` | READER | ~45 | the model's things list |
| `designer.gd` `PLAIN_FAMILIES`, `plain_family`, `named_first`, `DEAD_WORDS`, `_bare_if_dead`, `_just_before`; `MATERIALS`, `GROUNDS`, `ARRANGEMENTS`, `family_schema`, `family_thing_schema` | READER, MENU | ~105 | the model's design; the language's surface and arrangement |
| `families.gd` (9 families with code-written body plans) | MENU | 511 | free parts design, once the bench shows it holds up |
| `part_builder.gd` `MATERIAL_COLOURS`, `SHINY`; the narration count check in `problems` | MENU, CORRECTION | ~13 | the model's colour and roughness; a bench expectation |
| `mends.gd` visits; `narration_service.gd` `already_there`, `mend_visit`, `check`, `judge`, `built_now`, `_in_brief` | CORRECTION | ~230 | the model's answer, checked by schema only |
| `spec_rules.gd` the rest (`WHOLE_PLACES`, arrival rules) | READER, CORRECTION | ~40 | the model's `ends`; schema `required` |
| `spec_repair.gd` the rest (`RIVER_NAMES`, `ROAD_NAMES`, people and parts taken out, implied features) | CORRECTION | ~170 | the model's answer |
| `suggestions.gd` `PLACE_WORDS`, `CHANGE_WORDS`, `STOP_WORDS`, `problems`, `same`; `bench/suggest_bench.gd` | READER, CORRECTION | ~200 | bench expectations |
| `made_scene.gd` `GROUNDS` | MENU | 3 | the surface |

## Last

| What | Kind | Lines | Replaced by |
|---|---|---|---|
| `coverage.gd` (the rest: 16 lists, among them `LITTLE_WORDS`, moved here from the word book when it went, `check`, `missing`, `name_only`) | READER, CORRECTION | ~350 | bench expectations; `stem` and `words` move to the bench |
| `fallback_spec.gd` (14 keyword lists; `mode_named`) | READER, CORRECTION | 209 | if the model fails, the road goes on |
| `catalogue.gd` as the gate on what may exist; `catalogue_grid.gd` | MENU | 115 | the model's own words; kit models stay as parts |
| `substitution_log.gd`, `tools/file_asset_requests.py` | MENU | ~50+ | nothing, or a log of what was designed |

## The register

`tools/list_check.py` holds every word list in `scripts/` to `tools/list_register.json` (209 lists, 2,937 words on 11 Dec; 193 and 2,674 on 12 Dec), which may only shrink: it fails on a new list or a grown one. When a row here goes, `python tools/list_check.py --shrink` takes its lists out of the register. Its regular expressions are caught too (`INTO_THE_LAND`, `COMPASS`, `SHAPED_LIKE`, `MADE_OF`, `ON_STILTS`); the fake AI, the prompts and whisper's tag cleaning are exempt. The night report's quest words (`GOAL_PLACES`, `NAMED_LAND`) are in Python, outside it.

**In all:** 4,400 lines of list-style code on 11 Dec, a quarter of `scripts/`; the dead ones went on 11 Dec, the stop readers on 12 Dec, the old game's (route, scenery, the journey, going back by keywords, the sky's sights) on 15 Dec. Most of what's left is in coverage, spec_rules, spec_repair, fallback_spec, narration_service, stand_ins, designer and atmosphere.
