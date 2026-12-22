# WAISAD: Claude Code

Claude Code loads this file at the start of every session. What the game is: [concept.md](concept.md). What everything is checked against: [golden-rules.md](golden-rules.md). What's being built and in what order: [plan.md](plan.md). Progress: the devlog, [docs/index.md](docs/index.md).

## Golden rules

- **Check every plan, design and change against [golden-rules.md](golden-rules.md)** before proposing or making it. Say which rule it serves; if it breaks one, say so and don't do it that way.
- **The tell-tale breaks:** a word list, a menu or an enum of content in game code; a rule in code that corrects the model; a fix for one case (one word, one area) instead of a way to build; the player made to wait or to steer; another round of improving a part while the whole can't yet be tried, or a round with no stopping point; the game calling Claude's API (or any paid online model) while it's played.
- **When the AI gets something wrong,** the fix is the asking, the model or its training, measured before and after, never a rule in code.

## On the PC

- **Tests:** `python tools/run_tests.py` (lint and the list check, asset import, then every gdUnit4 test headless with the fake AI). `--llm` adds the live tests against local Ollama; test file names run just those. Run the full tests before saying anything's done. Results in `reports/`, the run log in `logs/`.
- **Prompt changes:** run `python tools/bench.py --label <name>` (live model, a few minutes: in the background) and compare its `reports/bench/` summary with the last one; record results in `llm-tuning.md`. Prompt examples must never paraphrase a test narration in `data/test_narrations.json`.
- **Assets are imported automatically** before tests and play (`run_tests.py`, `tools/import.bat`, the VS Code tasks and F5). Never ask the user to open Godot to import.
- **Godot** is at the path in `tools/godot_path.txt` (this PC's own, not in git). Nothing with a window unless the user asks.
- **Strict warnings:** unused variables and parameters, shadowing and mixed-type ternaries are errors (`project.godot`). gdUnit4's `do_skip`/`skip_reason` arguments need `@warning_ignore("unused_parameter")`.
- **Lint:** gdlint from `.venv` (`gdlintrc`: lines up to 160). Files holding prose for the model turn `max-line-length` off themselves.
- **Long runs** (anything over about 2 minutes) run in the background.

## Git and GitHub

- **Solo project: commits go straight on `main`.** Commit and push (sync) only when the user says to, or after asking and getting a yes. After pushing, check `main` is level with `origin/main` and that the GitHub tests pass.
- **Only ever add to the history.** Allowed: `status`, `log`, `diff`, `show`, `fetch`; `add` and `commit` (only this change's files); plain `git push origin main`; `git pull --ff-only`. Never: `--force` (or `--force-with-lease`), `commit --amend`, `rebase`, any `reset`, deleting branches or tags (except Dependabot's, below), `checkout`/`restore`/`clean`/`stash` that throw away uncommitted work, rewriting history, changing git's settings or the remote.
- **Git LFS before every push:** tell the user the `LFS:` line (`python tools/lfs_size.py`, also printed by `run_tests.py`). If it says WARNING (a push over 250 MB, or over 2 GB stored), ask before pushing; if it says STOP (a push over 1 GB, or over 5 GB stored), don't push: talk about it first. The 10 GB free allowance is per account, and everything pushed stays stored.
- **When git says no** (a refused push, a pull that isn't a fast-forward): stop, say what it said, and ask.
- **Dependabot's pull requests are the only pull requests: update and move on, trusting the tests.** Security fixes (CVEs) can make them frequent. When one's open and its lint and tests pass: squash-merge it and delete its branch (`gh pr merge <n> --squash --delete-branch`), `git pull --ff-only`, and check the tests pass on `main` after the merge. No need to tell the user about updates that pass: they only want to hear when one fails. If its tests fail (on the pull request, or on `main` after the merge), don't merge (or stop there): tell the user what failed.
- Nothing else on GitHub that changes anything (branches, issues, comments) without the user asking, except `asset-wanted` issues from `tools/file_asset_requests` once it exists. Reading GitHub is fine.
- **Before committing:** the change keeps the [golden rules](golden-rules.md); the docs are up to date (plan, devlog, README, architecture, llm-tuning, tests, toolchain); nothing machine-specific or personal in what's committed.

## Habits (from KTBT)

- The fake AI and seeded randomness keep every test repeatable; the live LLM is tested separately, opt-in.
- Log everything (`scripts/util/run_log.gd`): a log alone should show what the AI said and what was built.
- Planning lives in Markdown in this repo, not GitHub Issues.
- **The whole plan keeps up, not just its top.** Whenever the plan changes (a step done, a decision, a new direction), re-read every section, down to the stages after the PoC and the open questions, and plan-details.md, and change or remove anything the change makes stale. What's being done next is the first of "Do next". Checked three ways:
  - **The commit gate** (`.claude/settings.json` runs `tools/plan_check.py --hook`): a commit without plan.md is refused unless its message says "Plan unchanged: <why>".
  - **The plan check** (`tools/plan_check.py`, in the tests and on GitHub): steps are named, never numbered, outside the plan (a step's number goes stale on every reorder); every link into the plan still finds its heading.
  - **The golden-rule reviewer** also re-reads the whole plan and lists anything stale, missing (a new risk, a next step not at the top) or done, and asks of the change: is it improving a part of something that can't yet be tried end to end, and does its round of improving say when it stops?
- **The plan is the live picture of the work.** When the user agrees a set of jobs, they go into plan.md's Now step, in order and each with what it's for, before the first is started; the moment one is done it comes out of the plan (into the devlog, as "plan.md holds only what's left" says), and anything not yet tried in play goes under the next playtest as what to check. The user follows the work in plan.md, not in the chat.
- **plan.md holds only what's left, and stays short:** the order and the testing focus; each part's own to-dos (readers, made things, the language, specialised AIs, risks) go in `plan-details.md`, kept up the same way; everything noted for "Then: improving" stays in plan.md itself, in one place.
- **plan.md holds only what's left.** When something's built: what happened and what was learned go in the devlog (`docs/index.md`), how it works in `architecture.md`, the model's quirks in `llm-tuning.md`, testing in `tests.md`, setup in `toolchain.md`; a part-built item keeps only what's still to do.
- When a job stops for the user's choices: write each question into the plan with a recommendation and a one-line reason, and say the same in the message.
