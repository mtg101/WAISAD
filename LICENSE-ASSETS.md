# Licence for documentation and original creative assets

Unless a file says otherwise, the following parts of WAISAD are licensed under the
**Creative Commons Attribution-ShareAlike 4.0 International** licence (CC BY-SA 4.0):

- documentation (`*.md` files, except the licence files themselves), including the concept,
  the plan and the devlog (`docs/`)
- original art, audio and writing made for this project, including the AI prompt text
  (`scripts/narration/prompts.gd`), the stub catalogue's descriptions (`assets/catalogue.json`),
  the test narrations (`data/test_narrations.json`) and the fixtures (`data/canned/`)

Full licence text: https://creativecommons.org/licenses/by-sa/4.0/legalcode

You are free to share and adapt this material for any purpose, including commercially,
as long as you **give appropriate credit** and **distribute your contributions under the
same licence**.

The code (GDScript, scenes, project files, tools) is under the GNU General Public License v3.0:
see [LICENSE](LICENSE).

## Third-party code

| What | Where | Source | Licence |
|---|---|---|---|
| gdUnit4 6.2.0, the test framework, by Mike Schulze | `addons/gdUnit4/` | https://github.com/MikeSchulze/gdUnit4 | MIT (`addons/gdUnit4/LICENSE`, which travels with it) |

## Models (not in the repository)

WAISAD talks to models run locally by [Ollama](https://ollama.com). They're downloaded by each
player and never included here.

| Model | Used for | Licence |
|---|---|---|
| `llama3.1:8b` (Meta Llama 3.1) | turning narration into a world spec | Llama 3.1 Community License |
| `embeddinggemma` (Google) | embeddings: finding the nearest asset and, later, memories | Gemma Terms of Use |

## 3D assets

None yet: the catalogue is a stub with no models behind it. When a kit is chosen (M2), every
pack is listed here with its source and licence. CC0 packs need no credit, but they get it anyway.
