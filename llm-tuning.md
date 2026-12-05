# WAISAD: LLM tuning notes

What we've noticed about the model's replies (`llama3.1:8b` through Ollama), why, and what we did about it. Open issues are waiting for a fix; fixed ones stay as a record of what works with a small local model.

Every prompt or schema change is measured on the **bench** (`python tools/bench.py --label <name>`: 16 test narrations, 3 seeds each, scored; see [tests.md](tests.md#the-bench)), not judged from a couple of tries.

**Lessons so far:**
- **Change what the model is asked to produce, not just the instructions.** A field the model fills in first (`ends`) did more than any rule.
- **Mend in code what's mechanical**, rather than spending a retry on it.
- **Examples leak.** The model copies them, answers and all.

## Where it stands

Bench `m8-only-whats-passed` (5 Dec, 48 runs): **96%** of expectations met, the best yet (91% at `m8-baseline` for the same 16 narrations). Median **2.2 s**, worst **7.4 s**; 14 of 48 retried, none fell back. Build 24/24, asked 15/15, weather 12/12, mode 9/9, twist 28/28, implied 27/28, time 14/15, kind 37/39 (the mill by the bridge, a journey 2 of 3: see Open). The farm arrives as a hamlet and "It starts to rain" keeps dusk, 3 of 3 each; no journey passes anything the narration doesn't name, and there are no fog banks unasked.

On the way (`m8-said-and-stops`, 93%): the farm and the rain fixed in code. Then `m8-plain-journey` (96%): the journey example made plain.

Before that, bench `m5-named-things` (5 Dec, 42 runs): every reply schema-valid with no keyword fallbacks; **92%** of expectations met (89% at `m2-catalogue`, 84% before M1's tuning; runs vary by about 3 points). Median **2.0 s**, worst **6.2 s** with retries; 13 of 42 retried. Implied detail 23/23, twist 23/23, weather 9/9, travel mode 9/9, substitutions caught ("asked") 11/12. Before that, M0: the inn in about 3 s once the model's loaded (about 13 s for the first load).

**Going back** (M6) uses only the embedding model, `embeddinggemma`: no prompt change. With a narration naming the place and saying it's a return, the right place scores about 0.62 to 0.69 cosine; two inns, one "by the water" and one "on the windy hills", were each picked correctly (`tests/llm/test_live_recall.gd`).

## Open

- **Journeys are mostly plain straights now.** With the example plain, the model gives fewer bends and hill crests unasked; "over a hill" still gets its hill crest. The road adds its own bends and hiding pieces, so this may not matter: watch for it in play.
- **"The road ran down to the river, where a stone bridge crossed beside a mill"** comes back as a journey past a bridge and a mill (0 of 3). It's a fair reading. **Recommendation:** leave it: in the game it's ridden as a journey (the bridge and mill go by), and the player's next line can stop there.
- **Staying at dusk:** "as night approached" sometimes stays at dusk (1 to 2 of 3), and "inn_for_the_night" missed its time all 3 times with the bigger catalogue.
- **The station is logged as "platform"**, since the model names the feature for the platform. It's caught every time; the word is just different.
- **The hovercraft is sometimes a journey** ("We crossed the river on a hovercraft and came ashore at a jetty"): 1 of 3 on the bench, and at the end of M5 the live places test got a journey three times running (with the code from M4, which passed that test that morning, as well). Seeded replies from Ollama evidently aren't repeatable from one session to the next. **Recommendation:** give the live places test its own river-crossing narration that plainly arrives ("...and stepped off the ferry at the inn by the landing"), keeping the hovercraft for the bench, where a miss is a score rather than a failure.
- **The inn still retries for something** about half the time (about 5 s instead of 3).
- **Places vary a lot from run to run** (M4's live test). The hovercraft narration once came back with the wooden bridge as a prop and a "shore" built from a yard, as well as the jetty and boat. Handled in the layout (bridges, jetties and boats go to the river however they're listed, and only one bridge). **Recommendation:** leave the prompt alone until the Gate shows whether sparse or odd places matter.

## Fixed

- **The worked journey example was copied whole** (M8). It ended over a hill crest and into a fog bank on the moor, and those turned up where nobody said them: a fog bank on a boat across the river, in play; and "Further on, the road passes a wayside shrine and a broken cart" answered on one seed with the example's own route (crossroads, hill crest, fog bank) and neither the shrine nor the cart (missed 2 or 3 of 3). Replaced with a plain one: a lane along a meadow past barrels by a fence, round a bend by a stream; only what's said, nothing a test asks for. Bench `m8-plain-journey`: 96% (from 93%), shrine and cart 3 of 3, no fog banks in 28 segments. But the copying just moved: the river journey passed the new example's barrels and fence. So, in code too: things a journey passes that the narration doesn't name (or a declared substitution doesn't use) are taken out (`m8-only-whats-passed`: 96%, build 24/24, nothing unnamed passed). **Lesson:** an example's specific things will be copied; mend in code what can't be worded away.
- **A place that isn't a place type was a journey** (M8, said out loud in play): "To get out of the rain we stop at a small farm we see ahead" came back as travel, with "ends" saying "still on the road, in the farm's yard", so nothing was built. A rule in the prompt (a place that isn't one of the types is still an arrival, at the nearest type, declared as a substitution) didn't change it (2 of 3 before and after). What worked was code: a journey whose narration stops somewhere ("stop at", "pulled into", "came to", "reached") is a rule problem, so the retry is told "kind is arrive". 3 of 3, as a hamlet. The prompt rule stays: it says what to do once it's an arrival.
- **The time moved on by itself** (M8): "It starts to rain" took dusk to night (1 of 3 before; 3 of 3 with a prompt rule saying "if the narration says nothing about the time, keep it", which made it worse). Now mended in code: if the narration has no word about the time of day (or the weather), it stays as it was. 3 of 3.
- **Substitutions on journeys went undeclared** (M5): "a ruined tower" passed on the river was echoed but never declared, and a hovercraft wasn't logged, because coverage only looked at feature names and a journey has none. Now coverage also reads the narration itself: a thing named with "a" or "an", none of whose words the catalogue knows (or are scenery, a place, the time, the weather, a person or part of a building), is logged as built from nothing. Code, not the prompt. Bench `m5-named-things`: "asked" 11 of 12 (was 8), with no false alarms; the only new finds were the ruined tower (3 of 3) and the mill's "creaking wheel" (3 of 3: the kit has no waterwheel, a known gap).

- **No setting in the prompt** (M2): one line saying the setting (rustic, pastoral, a light early-railway edge). Bench `m2-setting`: 89% met (within the 88 to 91% runs vary by), substitutions declared 8 of 12 times (was 4), and quicker: median 2.1 s, worst 6.4 s.

- **Keys came back alphabetical, so the model chose buildings before the kind of place** (M0, cause found in M1). It wasn't Ollama: Godot's `JSON.stringify` sorts keys unless its third argument is `false`, so the schema and examples we sent were alphabetical, and the model writes keys in the order it's given them. With one shape for both kinds, the inn came back as a journey with no place. Fixed with two shapes, one per kind (`anyOf`), and `JSON.stringify(x, "", false)` everywhere. Implied details went from 0 of 2 to nearly every time.
- **Arrivals read as journeys** (M1): "We crossed the river on a hovercraft and came ashore at a jetty" was a journey. Fixed by an **`ends` field before `kind`** ("where does the narration leave the traveller?"): the model answers "at a jetty", then picks `arrive`. It did more than any rule.
- **Journeys said nothing about what they passed** (M1): shrine and cart missing. A rule alone didn't help; a **worked journey example** did, along with making `passing` required (it can be empty).
- **Examples leaked answers** (M0 and M1). "A carriage at an inn means a stable and a yard" was the inn test's answer; rules paraphrased the mill test; the example's "tent" was the market test's answer. Then the example's own substitution got copied: an "awning" turned up at inns. The examples now use only things no test asks for (a chapel, a pond, a cider press), and CLAUDE.md says so.
- **Substitutions filled with things that were in the catalogue, and with people** (M0), until the rule said they're usually empty. Declared ones that aren't (asking for an inn and getting the inn) are now dropped in code.
- **Silent substitutions** (M0): with no station in the kit, the model built a feature called `station` from the stable and said nothing. Coverage now catches a feature named for something the kit hasn't got, and logs it. Catalogue words were enough; embeddings weren't needed.
- **Named things not built** (M0): "the carriage pulled into an inn" with no carriage. Coverage now sends each one back on the retry.
- **People and parts of buildings built as features** (M1): "innkeeper" built from the inn, "porch" and "kitchen" as features. Repaired in code (taken out) rather than retried.
- **No feature marked implied** (M1), though the model had added stables nobody mentioned. Repaired in code: the first feature the narration doesn't name is marked.
- **Landmarks logged as substitutions** (M1): a feature called "river" built from the yard. Landmark words (river, road, path, square, water) are never substitutions now.
- **The vehicle you travel in counted as missing** on a journey (M1): the boat you're in isn't something you pass. Fixed in coverage.
- **One word, two assets** (M1): "tree" only meant the oak, so pines were "mismatched". `tree` is now one of the pine's words too.
