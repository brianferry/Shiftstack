---
name: quality
description: Shiftstack's code-quality pass. Gather data with CLI tools (tools/quality.sh), have the quality-auditor and perf-auditor agents rank findings, fix them in small behavior-preserving batches checked by the golden oracle (tools/golden.sh), then have the adversarial refactor-reviewer try to prove behavior changed. Use it for refactors, cleanups, dead-code removal and optimizations, or when the user types /quality.
---

# /quality: measure, audit, refactor without changing behavior, prove it

The scope is in the arguments, for example `/quality battle/` or
`/quality dead code`. With no arguments, the whole codebase is in scope.

You are the **developer**. The auditors and the reviewer only report.

```
gather ─► audit (quality-auditor ∥ perf-auditor) ─► triage ─► fix in batches
  ─► golden.sh + tests per batch ─► refactor-reviewer ─► fix confirmed (≤2 re-reviews)
  ─► baseline + report ─► the user approves the commit
```

## 0. Start clean

1. Work on a branch from a commit: `git switch -c quality-<topic>`. The base
   ref is that commit. `tools/golden.sh` compares the working tree to it, so
   don't fold unrelated work into this branch.
2. Check that the oracle passes on the untouched tree:
   `tools/golden.sh <base>`. If it fails with no changes, something isn't
   deterministic. Fix that first. A drive scenario is pixel-diffed only if
   it is listed in `tools/quality/golden_stable.txt`; add one only after two
   runs of the same commit gave identical screenshots.

## 1. Gather

Run `tools/quality.sh --bench`, then read `build/quality/report.md`.

## 2. Audit

Spawn both agents in parallel (`subagent_type: quality-auditor` and
`perf-auditor`). Give each the scope, the base ref and the report path.

If the agent types aren't loaded (a new session is needed after
`.claude/agents/` changes), spawn `general-purpose` instead, with the
agent's file as its instructions.

## 3. Triage

Reproduce each finding before you believe it:
- **Dead code:** grep the name, including `.tscn`, `.json`, strings and
  tests.
- **Purity or smell:** read the code path.
- **Perf:** rerun the bench yourself.

Then classify each finding:
- **DO:** real, and the fix keeps behavior identical.
- **REJECTED:** show why, with a grep, a code path or a measurement.
- **NEEDS-USER:** the only fix changes behavior (a number, an order, a
  rule), deletes code only tests use, or is a taste call. Don't do it; ask.

## 4. Fix in batches

Work one area at a time (board, battle, ui, game), smallest change first.
After each batch, run:

```
tools/golden.sh <base>          # must say "plays exactly like"
tools/test.sh
gdlint board battle game ui autoload tests && gdformat --check board battle game ui autoload tests
~/.claude/skills/godot/scripts/gd check .
```

- A golden diff means the batch changed behavior. Revert it or narrow it.
  Never "fix" the oracle.
- Don't change tests to make a refactor pass, except to follow a rename. A
  test that has to change is a sign behavior changed.

## 5. Adversarial review

Spawn `refactor-reviewer`. Give it:
- the base ref
- the findings each batch addresses
- your golden, test and lint results

Triage its findings like `/cycle` does, with a failing characterization
test as proof. Fix the confirmed ones, then re-review the fix diff only, at
most 2 rounds.

## 6. Close

1. Run `tools/quality.sh --write-baseline` so the ratchet holds the new,
   lower counts. CI runs `tools/quality.sh --check`, which fails if any
   count grows.
2. Run the bench again and compare it with step 1.
3. Report this table:

   | # | Finding | Kind | Verdict | Evidence | Outcome |
   |---|---|---|---|---|---|

   Include the counts before and after, the bench before and after, and the
   final golden and test results.
4. Log each NEEDS-USER answer and each design call in `docs/decisions.md`.
5. **Commit only if the user approves.**
