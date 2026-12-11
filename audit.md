# WAISAD: The audit: what goes

Every piece of old list-style code, against the [golden rules](golden-rules.md) and the language (plan step 1): what it decides, what replaces it, and when it goes. A working file: each row comes out when its code is deleted (plan step 3), and the file goes when it's empty. Taken 11 Dec 2026 over all 107 `.gd` files in `scripts/` (17,692 lines) and the night tools.

**Kinds:** READER (code reads the narration's words to decide what it means), CORRECTION (code repairs or second-guesses the model's answer), MENU (content the model must pick from, or that code decides by kind), Everything not listed is kept: geometry, shaders, the journey and the reveal, layout scoring, the camera, voice, saving, model loading, the dashboard, the run log.

**When:** **J** (with the journey stretch's move), **P** (with the place's move), **Last** (once nothing calls it).

## J: with the journey stretch

| What | Kind | Lines | Replaced by |
|---|---|---|---|
| `spec_schema.gd` travel enums: `TRAVEL_MODE`, `SEGMENT_FEATURE`, `SIDE`, `SCENERY`, `TIME_OF_DAY`, `WEATHER`, `_travel`, `_change` | MENU | ~70 | the language's stretches, ground, light, particles |
| `route.gd` `MODES`, `WET`, `LENGTH`, `AS`, `FEATURES`, `BENDS`, `EYE`, `CLIMBS`, `MOST_LEVEL`, `HALF`, `TURNS`, `FORKS`; the `next_piece` feature switch | MENU | ~170 | pieces from `turn_deg`, `climb_m`, `length_m`; the geometry and the safety caps stay |
| `scenery.gd` `OAKS`…`REEDS`, `KINDS`, `DEAD_IN`, `ISLAND`, `GROUND`, `GROUND_KINDS`, `CLEAR`; `plan` keyed by scenery; `ground_kinds`, `_made`; `moving()` (code decides what flies) | MENU | ~190 | `ground[].surface` and `scatter`; things placed by `at`; `path.kind` |
| `ground_cover.gd` `KINDS`, `CARPET` | MENU | 21 | `ground.scatter` |
| `vehicles.gd` (carriage, boat, train by mode) | MENU | 92 | a designed thing on a path; `_box` stays |
| `make/sightings.gd` (`AIR_WORDS`, `PLANTS`, `LAND`, `kit_piece`) | READER, CORRECTION | 152 | the language's `things` with `stretch` and `path` |
| `atmosphere.gd` `TIMES_OF_DAY`, `WEATHERS`, `TIME_LOOKS`, `WEATHER_LOOKS`, `MOOD_LOOKS` | MENU | ~60 | `light` numbers and `particles`; the rendering stays |
| `sky_sights.gd` (`SIGHTS`, `MOODS`, `named`, `mood_in`, `after`) | READER | 77 | the model's light, particles and things |
| `narration_service.gd` `LEAVING`, `INTO_THE_LAND`, `COMPASS`, `staying`, `elsewhere`, `ROAD_WORDS`, `BOAT_WORDS`, `kept_way` | READER | ~110 | the model's `ends`, `place`, the stretch's way |
| `spec_rules.gd` `STOPS_AT`, `NOT_A_STOP_BEFORE`, `WAY_PARTS`, `stop_in` | READER | ~90 | the model's `ends` |
| `spec_repair.gd` `_unsaid_changes`, `_unsaid_passing`, `_said_sides`, `_named_way`, `_own_ride`, `_already_there`, `TIME_SAID`, `WEATHER_SAID`, `FOG_SAID` | CORRECTION | ~170 | the model's answer |
| `mends.gd` `passed_on_the_way` | CORRECTION | ~70 | the model's answer |
| `coverage.gd` journey parts: `said_passed`, `own`, `RIDE_WORDS`, `VEHICLES`, `SCENERY_ASSETS` | READER | ~120 | bench expectations |
| `journey.gd` feature-name reveal timing (`hill_crest`, `tunnel`, `fog_bank`) | MENU | ~10 | the stretch's `hides_what_follows` |
| `game.gd` `GOING_ON`, `ON_THE`, `START_STATE`; its `FallbackSpec.mode_named`, `SkySights.after` calls; `story_words.gd` `WAYS` | MENU, READER | ~40 | text from the model's words |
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
| `recall.gd` `RETURN_WORDS`, `RETURN_PHRASES`, `NOT_NAMING`, `wants_return`, `naming_words` | READER | ~60 | the model names a known place, given the list |
| `mends.gd` visits; `narration_service.gd` `already_there`, `mend_visit`, `check`, `judge`, `built_now`, `_in_brief` | CORRECTION | ~230 | the model's answer, checked by schema only |
| `spec_rules.gd` the rest (`PLACE_WORDS`, `WHOLE_PLACES`, `TYPE_WORDS`, `DESCRIBING`, `names_place`, arrival rules) | READER, CORRECTION | ~100 | the model's `ends`; schema `required` |
| `spec_repair.gd` the rest (`RIVER_NAMES`, `ROAD_NAMES`, `SETTLEMENT`, people and parts taken out, implied features) | CORRECTION | ~170 | the model's answer |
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

`tools/list_check.py` holds every word list in `scripts/` to `tools/list_register.json` (209 lists, 2,937 words on 11 Dec), which may only shrink: it fails on a new list or a grown one. When a row here goes, `python tools/list_check.py --shrink` takes its lists out of the register. Its regular expressions are caught too (`INTO_THE_LAND`, `COMPASS`, `SHAPED_LIKE`, `MADE_OF`, `ON_STILTS`); the fake AI, the prompts and whisper's tag cleaning are exempt. The night report's quest words (`GOAL_PLACES`, `NAMED_LAND`) are in Python, outside it.

**In all:** about 3,800 lines (4,400 before the dead ones went, 11 Dec) of list-style game code, a quarter of `scripts/`, most of it in ten files: coverage, spec_rules, spec_repair, fallback_spec, narration_service, stand_ins, designer, scenery, route, atmosphere.
