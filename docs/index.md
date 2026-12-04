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

## 2026-12-04: Concept to plan

- Wrote the concept: the player narrates a journey and the world builds itself round the next corner. Their words decide **what** is there, and the world decides **what's going on**.
- Turned it into a plan for a proof of concept with only the world, no people. It asks one question: does going round the corner into a place you just described give you a little thrill?
- Moved the LLM to the very start. M0 is a narration console talking to local Ollama (`llama3.1:8b`), so prompt quality and speed get measured before any art exists.
- Picked `embeddinggemma` for embeddings, after KTBT found `nomic-embed-text` didn't work well. Embeddings will find the nearest asset when something's missing, match places you've been to before, and later hold NPC memories.
- Set up the repo: ignores, LF line endings, Git LFS for assets, secret scanning and push protection, and this devlog on GitHub Pages.

**Next:** M0. Godot project skeleton, Ollama and fake backends, the narration console, and tests running locally and on GitHub.
