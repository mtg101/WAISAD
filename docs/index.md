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

## 2026-12-04: M0, the narration console

The LLM is in from the first milestone. Type narration into a bare Godot console and it comes back as a world spec: what's there, how things relate, the weather and time, one implied detail and one twist.

- **Speed:** the concept's inn narration gives a schema-valid spec in about 3 seconds on `llama3.1:8b`, once the model's loaded (about 13 seconds the first time).
- **Ollama writes keys alphabetically.** With one schema for both arrivals and journeys, the inn came back as a journey with no inn in it. Two shapes, one per kind, fixed it: the model picks `arrive` first, and the place has to follow.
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
