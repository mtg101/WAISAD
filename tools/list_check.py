#!/usr/bin/env python3
"""The lists only shrink (golden rule 3: build ways to build, not lists).

Finds every word list in the game's code (scripts/): a constant or variable holding two or more
words or phrases ("inn", "as we left"), a regular expression made of words (`\\bpass(es)?\\b`,
`after|once|having`), and a list of words written in place (`in ["stop", "halt", "rest"]`).
Each is checked against the register (tools/list_register.json), today's old lists, each with
how many words it holds:

- a list not in the register fails: a new word list in game code (the fix is the model's answer,
  a bench expectation or a primitive, not a list);
- a list holding more words than the register says fails: an old list growing;
- a list in the register that's gone fails too, until it's taken out of the register (with
  `--shrink`, which also lowers the counts of lists that got shorter), so it only ever shrinks;
- before committing (run here, not on GitHub): the register must not be longer than the
  committed one.

    python tools/list_check.py            # check (run_tests.py runs it with the lint)
    python tools/list_check.py --shrink   # take out what's gone, lower what shrank
    python tools/list_check.py --list     # every list found, biggest first

Exempt: the fake AI (test machinery), the prompts (text for the model, not code reading words),
and a declaration whose line says `# list-check: not content (<why>)` (names the code itself
uses, such as settings keys or log events; checked against the golden rules in review).
"""
import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REGISTER = ROOT / "tools" / "list_register.json"
EXEMPT_FILES = {"scripts/llm/fake_backend.gd", "scripts/llm/fake_visit.gd", "scripts/narration/prompts.gd"}
MARKER = "list-check: not content"
# A word or phrase: lower-case letters, spaces, apostrophes and hyphens ("as we left", "o'clock").
WORD = re.compile(r"^[a-z][a-z' -]*[a-z]$")
# A regular expression made of words: words either side of an alternation, or a word after \b or ^.
WORD_REGEX = re.compile(r"[a-z]{2,}\)?\|\(?(?:\?:)?[a-z]{2,}|\\\\b[a-z]{2,}|\^\\\\s\*\(\?:[a-z]{2,}|\^\([?:]*[a-z]{2,}")
DECLARATION = re.compile(r"^(?:static )?(?:const|var) ([A-Za-z_][A-Za-z_0-9]*)\s*(?::[^=]*)?:?=\s*")
STRING = re.compile(r'"((?:[^"\\]|\\.)*)"')


def _strip_comment(line: str) -> str:
    """The line without a # comment (one outside a string)."""
    quoted = False
    for i, c in enumerate(line):
        if c == '"' and (i == 0 or line[i - 1] != "\\"):
            quoted = not quoted
        elif c == "#" and not quoted:
            return line[:i]
    return line


def _value(lines: list, start: int, first: str) -> tuple:
    """(the value's text, the line after it): from `first` (the rest of the declaration's line),
    across lines while brackets are open."""
    text, depth, i = first, 0, start
    while True:
        depth += sum(text_line.count(o) - text_line.count(c) for text_line in [_strip_comment(STRING.sub('""', lines[i] if i > start else first))]
                     for o, c in [("[", "]"), ("{", "}"), ("(", ")")])
        if depth <= 0 or i + 1 >= len(lines):
            return text, i + 1
        i += 1
        text += "\n" + _strip_comment(lines[i])


def _words(literals: list) -> int:
    return sum(1 for s in literals if WORD.match(s))


def _alternatives(pattern: str) -> int:
    """How many words a regular expression holds: its words of two letters or more."""
    return len(re.findall(r"(?<![\\a-z])[a-z]{2,}", re.sub(r"\[[^\]]*\]", "", pattern)))


def find(root: Path = ROOT) -> dict:
    """{"<file>: <name or pattern>": words} for every word list in scripts/."""
    found = {}
    for path in sorted((root / "scripts").rglob("*.gd")):
        rel = path.relative_to(root).as_posix()
        if rel in EXEMPT_FILES:
            continue
        lines = path.read_text(encoding="utf-8").split("\n")
        claimed = set()  # lines inside a declaration already counted
        i = 0
        while i < len(lines):
            line = lines[i]
            match = DECLARATION.match(line.strip()) if not line.startswith((" ", "\t")) else None
            if match is None or MARKER in line:
                i += 1
                continue
            name = match.group(1)
            value, after = _value(lines, i, _strip_comment(line.strip())[match.end():])
            literals = STRING.findall(value)
            if value.lstrip().startswith(("[", "{")) and _words(literals) >= 2:
                found["%s: %s" % (rel, name)] = _words(literals)
                claimed.update(range(i, after))
            elif value.lstrip().startswith('"') and literals and WORD_REGEX.search(literals[0]):
                found["%s: %s" % (rel, name)] = _alternatives(literals[0])
                claimed.update(range(i, after))
            i = after
        for n, line in enumerate(lines):
            code = _strip_comment(line)
            if n in claimed or MARKER in line or not code.strip():
                continue
            for literal in STRING.findall(code):
                if WORD_REGEX.search(literal) and _alternatives(literal) >= 2:
                    found["%s: regex %s" % (rel, literal)] = _alternatives(literal)
            for inline in re.findall(r"\[([^\[\]]*)\]", STRING.sub(lambda m: '"%s"' % m.group(1).replace("[", "(").replace("]", ")"), code)):
                literals = STRING.findall(inline)
                if _words(literals) >= 3 and _words(literals) == len(literals):
                    found["%s: [%s]" % (rel, ", ".join(literals))] = len(literals)
    return found


def committed_size() -> int:
    """How many lists the committed register has (-1 if none, or no git)."""
    try:
        done = subprocess.run(["git", "show", "HEAD:tools/list_register.json"], cwd=ROOT, capture_output=True, text=True, encoding="utf-8")
        return len(json.loads(done.stdout)["lists"]) if done.returncode == 0 else -1
    except (OSError, ValueError, KeyError):
        return -1


def check(found: dict, register: dict, before: int = -1) -> list:
    """The problems: new lists, grown lists, gone lists still registered, a longer register."""
    problems = []
    for key, words in sorted(found.items()):
        if key not in register:
            problems.append("NEW word list (golden rule 3: the model's answer, a bench expectation or a primitive instead): %s (%d words)" % (key, words))
        elif words > register[key]:
            problems.append("GREW from %d words to %d (golden rule 3): %s" % (register[key], words, key))
    for key in sorted(set(register) - set(found)):
        problems.append("GONE, still in the register (python tools/list_check.py --shrink): %s" % key)
    if before >= 0 and len(register) > before:
        problems.append("The register grew from %d lists to %d: it may only shrink." % (before, len(register)))
    return problems


def main() -> int:
    ap = argparse.ArgumentParser(description="The lists only shrink.")
    ap.add_argument("--shrink", action="store_true", help="take out what's gone, lower what shrank")
    ap.add_argument("--list", action="store_true", help="every list found, biggest first")
    ap.add_argument("--make", action="store_true", help=argparse.SUPPRESS)  # the register's first making (11 Dec 2026)
    args = ap.parse_args()
    found = find()
    if args.list:
        for key, words in sorted(found.items(), key=lambda kv: -kv[1]):
            print("%5d  %s" % (words, key))
        print("%d lists, %d words" % (len(found), sum(found.values())))
        return 0
    register = json.loads(REGISTER.read_text(encoding="utf-8"))["lists"] if REGISTER.exists() else {}
    if args.make or args.shrink:
        kept = dict(sorted(found.items())) if args.make else {k: min(v, found[k]) for k, v in sorted(register.items()) if k in found}
        REGISTER.write_text(json.dumps({"about": "Today's old word lists, each with how many words it holds: tools/list_check.py. May only shrink.",
                                        "lists": kept}, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
        print("Register: %d lists (was %d), %d words" % (len(kept), len(register), sum(kept.values())))
        return 0
    problems = check(found, register, committed_size())
    for p in problems:
        print(p)
    if problems:
        print("LIST CHECK FAILED")
        return 1
    print("List check passed: %d old lists, %d words (the register: tools/list_register.json)" % (len(found), sum(found.values())))
    return 0


if __name__ == "__main__":
    sys.exit(main())
