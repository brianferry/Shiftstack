# Workcycle: develop, adversarial review, fix what's confirmed

Every non-trivial change to Shiftstack goes through three roles. In Claude
Code, run it with `/cycle <task>` (`.claude/skills/cycle/SKILL.md`). The
reviewer is `.claude/agents/game-reviewer.md`.

```
 develop ──► review ──► triage ──► fix ──► re-review (≤2) ──► report
 (dev)       (reviewer)  (dev)      (dev)     (reviewer)        (dev)
```

1. **Develop.** The developer makes the smallest change that does the task,
   with tests at the right level. Done means all of these are green:
   - `tools/test.sh`
   - `gd check`
   - `gd smoke`
   - `gdlint`
   - `tools/drive.sh` screenshots, checked for visual changes
2. **Review.** A separate reviewer agent, with read-only tools, tries to
   break the change. It checks against `docs/best-practices.md`,
   `docs/accessibility.md` and `CLAUDE.md`. Each finding gives a location,
   severity, claim, reproduction and confidence.
3. **Triage.** The original developer reproduces each finding, preferably as
   a failing test:

   | Verdict | Meaning |
   |---|---|
   | CONFIRMED | Reproduced. The failing test is kept. |
   | REJECTED | Disproved with evidence. |
   | NEEDS-USER | A design call, sent back to you. |

   Unreproduced claims are never "fixed on spec".
4. **Fix.** Only CONFIRMED findings. Each reproducing test goes red to green,
   and the full suite stays green.
5. **Re-review.** The reviewer looks at the fix diff only, at most twice.
6. **Report.** A findings table with verdicts and outcomes, plus final test
   results. Every NEEDS-USER answer and every design call is logged in
   `docs/decisions.md`. Commits only with the user's approval.

## Why this shape

- **A fresh reviewer catches what the author is blind to.** It has no
  investment in the design, and it only reads and runs.
- **Requiring a reproduction filters false positives.** Reviewers, human or
  AI, raise some findings that are wrong. The developer has the context to
  tell real from imagined, but must show evidence either way.
- **Fixing only confirmed findings keeps changes small and reviewable.**
- **The reproducing tests become permanent regression tests.**

## Quality passes: refactors that must not change behavior

`/quality [scope]` (`.claude/skills/quality/SKILL.md`) is the same loop for
cleanups and optimizations, with a different proof:

```
 gather ──► audit ──► triage ──► fix in batches ──► golden + tests ──► adversary ──► report
 (tools)   (2 agents)  (dev)       (dev)             (each batch)      (reviewer)    (dev)
```

1. **Gather.** `tools/quality.sh --bench` writes `build/quality/report.md`:
   - lint, and a stricter lint for smells
   - gdradon complexity
   - Godot's analyzer warnings
   - dead code (`tools/quality/dead_code.py`)
   - purity of the pure files (`purity.py`)
   - duplication (`dupes.py`)
   - file sizes
   - a frame-part benchmark (`test_bench.gd`)
2. **Audit.** `quality-auditor` and `perf-auditor` (`.claude/agents/`) read
   it, check each item in the code, and rank behavior-neutral fixes. The perf
   auditor reports measured wins only.
3. **Fix in batches,** each one checked by `tools/golden.sh <base>`. It copies
   the base commit and the working tree to `/tmp` and replays:
   - a per-stage hash of both boards and the battle, for pairs that cover
     every class
     (`tests/golden/`)
   - the seeded balance sims

   It also runs every drive scenario, and pixel-diffs the ones that repeat
   exactly (`tools/quality/golden_stable.txt`; the rest run in real time).
   Anything different fails the batch.
4. **Adversary.** `refactor-reviewer` tries to prove behavior changed. It
   runs the oracle itself, writes old-against-new characterization tests for
   every touched function, and hunts for changes in RNG order, effect order,
   rounding and save format.
5. **Close.** `tools/quality.sh --write-baseline` lowers the counts that CI
   holds the code to. Committing still needs the user's approval.

## Local gate

The pre-commit hook (`.githooks/pre-commit`) runs `tools/test.sh --fast`
(unit and accessibility). Enable it once per clone with
`git config core.hooksPath .githooks`. Skip it for a single commit with
`git commit --no-verify`.
