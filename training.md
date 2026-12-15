# Training our own reader, explained

What training a model is, what tonight's run does, and how to read what it finds. Written before the results, so it says what to look for, not what happened (that goes in the [devlog](docs/index.md)).

## What we're fixing

The storyteller (Qwen 3.5 9B) gets the hardest question wrong about one time in four: **what does the narration make happen?** Does the traveller arrive somewhere, leave, stay where they are, or ride on? Claude, reading the same narrations blind, gets it wrong about one time in twenty-five. Bigger local models were no better, and asking it more cleverly helped a little but not much. The 9B was never taught our game: it's reading a long description of our language every time and doing its best.

Training is the other way round: instead of describing the job better, we **show the model many examples of the job done right**, and it changes itself to do it.

## What training is

A model is billions of numbers (weights). When it reads text, those numbers decide what it writes next. Training shows it an example (a narration, and the right answer) and asks: how much would each number have to move for the model to have written the right answer? Every number is nudged a tiny way in that direction. Thousands of examples later, the nudges add up: the model has learnt the pattern.

The number that tells us it's learning is the **loss**: how surprised the model is by the right answer. It starts high (on tonight's smoke test, about 2.1) and should fall as training goes on. If it falls to nearly zero, the model may have **memorised** the examples rather than learnt the pattern; that's what the exam is for.

## LoRA: training without a supercomputer

Changing all 4 billion numbers needs far more memory than this PC has. **LoRA** (low-rank adaptation) leaves the model's own numbers exactly as they are and trains a small set of extra numbers beside them, about 32 million for the 4B (under 1%), that adjust what it does. The result is an **adapter**: a small file (about 130 MB) that's added to the unchanged model when it's used. Take it away and the model is as it was.

**QLoRA** goes one step further: the model itself is loaded squeezed into 4 bits a number (as Ollama runs it), so the 4B takes about 3 GB of the card instead of 8, and training fits in about 6 GB.

## Why the 4B, not the 9B

- It trains in about an hour and a half a pass on this card; the 9B would be tight and slow.
- If it works, it's fast to ask (about a second) and fits on the card beside the 9B, which a second 9B wouldn't.
- Untrained, it's worse than the 9B (66% against 77%), so if training lifts it above the 9B, that's clearly the training's doing.

## What it learns from

Tonight, two sources, trained separately so we can compare them:

1. **Claude's labels:** 1,283 narrations from the old game's overnight autoplays, each read blind by Claude and labelled (arriving, leaving, staying, travelling on). Claude's 96% means these are mostly right. Most are "travelling on" (60%), so the rarer ones are repeated in training, or the model would learn that "travelling on" is a safe guess.
2. **Narrations written to a known answer:** the answer is chosen first ("arrives at a mill"), and the 9B writes a narration that makes it happen, told to say it the way players do. Nobody labels these: the answer is known because it was chosen. If these teach as well as Claude's labels, we can make as many as we like. The risk: if the writing doesn't really say what was chosen, the model learns wrong answers. Tonight also measures that, by having the 9B read them back.

None of the test narrations, nor anything close to them, is ever trained on: they're the exam, and a model that's seen the exam would pass it without having learnt anything.

## The exam

The same 47 test narrations every reader has been scored on (the 9B, the 35B, the 4B, Claude), asked the same way. The trained 4B is examined before and after training, so the difference is the training's. It also answers a tenth of the labelled narrations that were held back from training, to see whether it learnt Claude's way of reading them.

**Kept if** the trained reader beats the untrained 9B and the best of the other tricks by at least 8 points on what happens, and is no worse at the rest. One answer each on 47 narrations is about 2 points a narration, so a gain of 2 or 4 points could be chance; 8 is about four narrations' worth.

## What can go wrong, and how we'd see it

| What | How it shows |
|---|---|
| It learns the examples, not the pattern | Loss near zero, held-back labels right, the exam no better |
| It learns the written narrations' habits | Trained on them, good on them, poor on the exam |
| It learns "travelling on" is safest | Says "travelling on" far more than the exam has it |
| It forgets other things it knew | Not tested tonight: it's only asked the one question. Kept as its own model, beside the 9B, so nothing else is lost |
| The tools don't handle Qwen 3.5 | It didn't train at all: the night's log says why (the smoke test passed, so unlikely) |

## The other readers tonight

- **The meaning reader:** not a language model at all. The game already turns sentences into lists of numbers for their meaning (embeddinggemma); a tiny classifier learns which meanings go with which movement. It trains in seconds and answers in milliseconds, and on its first try it beat the 9B (83% against 77%). Better still, it goes wrong in different places: where it and the 9B agreed, the 9B was right every time.
- **Read, then decide:** the meaning reader trained on the 9B's own words for what happened (its reading), instead of on the narration. The 9B is bad at answering without its reading first (a coin toss), so the reading may hold its understanding better than its answer does.

## What happened (the night of 14 Dec)

- **Claude's labels won:** the 4B trained on them gets 98% on the exam (through Ollama, three seeds), against 67% untrained, the 9B's 75% and Claude's own 96%. Its loss fell from 0.56 to about 0.02 in an hour, and it still read narrations it had never seen, so it learnt to read rather than to remember.
- **The narrations written to order lost:** trained on them, the 4B falls to 53%. They read unlike real play, so it learnt their habits.
- **Into Ollama and the game:** it's `waisad-reader` in Ollama, and the game asks it where the 9B and the meaning reader disagree. Alone it's better than the pair, so the next choice is to ask it every time.
