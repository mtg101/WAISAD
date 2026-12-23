# Training our own models, explained

What training a model is, what the game's two trained models learn, and how a retrain is done and judged. What each run found goes in the [devlog](docs/index.md); the scores in [llm-tuning.md](llm-tuning.md).

## What's trained

Both are Qwen 3.5 4B, trained on this PC; neither is shared ([the README](README.md#getting-started) says how to train your own).
- **Our reader** (`waisad-reader`): answers one question, what the narration makes happen (arriving, leaving, staying, travelling on). Trained on Claude's blind labels (14 Dec): 98% on the exam, against 67% untrained, the 9B's 75% and Claude's own 96%. In play it checks the storyteller every narration (`--pair`, on F5).
- **The storyteller** (`waisad-storyteller`): answers everything the game asks, in the game's own language: the reading of each narration, designs, picture prompts, what's expected, stand-ins, sounds, place names, the suggestions. Trained on Claude agents' answers to the game's own questions: first on readings (19 Dec: beat the 9B, 142 of 164 against 130, in 2.5 s an answer against 6.3, on half the card), then on every question (21 Dec, the one the game asks now).

The game never calls Claude: Claude only writes the answers the models learn from, on our own account.

## What training is

A model is billions of numbers (weights). When it reads text, those numbers decide what it writes next. Training shows it an example (a question, and the right answer) and asks: how much would each number have to move for the model to have written the right answer? Every number is nudged a tiny way in that direction. Thousands of examples later, the nudges add up: the model has learnt the pattern.

The number that tells us it's learning is the **loss**: how surprised the model is by the right answer. It starts high and should fall as training goes on (the retrain of 21 Dec: 0.89 to about 0.3). If it falls to nearly zero, the model may have **memorised** the examples rather than learnt the pattern; that's what the exam is for.

## LoRA: training without a supercomputer

Changing all 4 billion numbers needs far more memory than this PC has. **LoRA** (low-rank adaptation) leaves the model's own numbers exactly as they are and trains a small set of extra numbers beside them, about 32 million for the 4B (under 1%), that adjust what it does. The result is an **adapter**: a small file (about 130 MB) that's added to the unchanged model when it's used. Take it away and the model is as it was.

**QLoRA** goes one step further: the model itself is loaded squeezed into 4 bits a number (as Ollama runs it), so the 4B takes about 3 GB of the card instead of 8, and training fits in about 8 to 9 GB.

## Why the 4B

- It fits on the card beside the painter and the shape-makers, which the 9B doesn't, and answers in about 2.5 s.
- It trains overnight on this card (the retrain of every question: about 5 hours).
- Untrained it's worse than the 9B, so where the trained one beats the 9B, that's the training's doing.

## What it learns from

- **Real narrations:** the play logs (every reading is logged with what it was asked, so each playtest and long run can be answered again), the old game's self-play, and narrations a Claude agent wrote for what it gets wrong (going back, town streets, changing rides). Narrations written to a known answer and read back made our reader worse (53%): they read unlike play.
- **Answered blind by Claude agents,** from the game's own question, in chunks of 40 to 80: the readings first (`tools/language_data.py`), then every other question built from them as the game builds it (`tools/questions_make.py` and `.gd`).
- **Checked before it's kept:** each answer must fit the language, and where the traveller ends must agree with Claude's movement label for the same narration; at most 5 answers about the same words in each question, so one ride or one thing doesn't swamp the rest.
- **Never the exams,** nor anything close to them: each narration's closeness to the test narrations is measured by its shared words, weighed by how rare they are, and near-copies are left out. A model that's seen the exam would pass it without having learnt anything.

## A retrain, step by step

1. The question as the game asks it now (the language's draft, the other questions), and the narrations to answer, written out by `tools/language_data.py` and `tools/questions_make.py`.
2. Claude agents answer them; the answers are checked and joined.
3. `tools/language_train.py` (on `.venv-train`, [toolchain.md](toolchain.md)): `lengths` and `smoke` first (does it fit the card without spilling?), then `train`, a tenth held back. An answer and its question longer than 4,096 tokens, the most that trains on the card (5,120 ran out of it on 23 Dec), are left out, not cut; the game's context is 8,192. A run that spills past the card into the PC's memory stops itself.
4. `tools/reader_to_ollama.py` puts it into Ollama under the next number (`waisad-storyteller-4` next), beside the one the game asks.
5. Measured against the one the game asks, on each question's own scores (below); then copied over `waisad-storyteller`, so F5 plays it, the one before kept under its number to compare with or go back to (Russell, 22 Dec).

## The exams

Each question has its own set, never trained on, measured before and after:
- **The reading:** `tools/language_try.py` (the bench, dev, and sets for facing, lived in and the world beyond).
- **Expected:** `tools/expected_try.py`. **Place names:** `tools/name_try.py`. **Sounds:** `tools/sound_try.py`; placed sounds on the half of play's things not trained on (`--export` splits them).
- **Stand-ins, designs and picture prompts:** `tools/questions_score.py`.

**Kept if** each measures at least as well as before; a loss on any one is put right in the next retrain's answers, not with a rule in code.

## What can go wrong, and how we'd see it

| What | How it shows |
|---|---|
| It learns the examples, not the pattern | Loss near zero, held-back answers right, the exam no better |
| It copies what the answers always did | A score falls where every training answer did the same thing (21 Dec: every place was already a name, so it learnt to copy the place, and made-up names fell from 8 of 12 to 2 of 12) |
| It learns written narrations' habits | Trained on them, good on them, poor on the exam |
| It forgets a question | That question's own score falls: every question is measured, not only the reading |
| The run spills off the card | Steps slow three-fold; every progress line shows what's spilled, and past 1 GB it stops |
| An unclear question, answered differently each time | The agents say they were unsure; answers checked against a label get bent to agree |

## The first night (14 Dec), for the record

- **Claude's labels won:** our reader trained on them got 98% on the exam (through Ollama, three seeds). Its loss fell from 0.56 to about 0.02 in an hour, and it still read narrations it had never seen, so it learnt to read rather than to remember.
- **The narrations written to order lost:** trained on them, the 4B fell to 53%.
- **The meaning reader** (a tiny classifier on embeddinggemma's meanings, trained in seconds) beat the 9B too (83% against 77%), and goes wrong in different places: it's what the game asks when there's no reader of our own.
