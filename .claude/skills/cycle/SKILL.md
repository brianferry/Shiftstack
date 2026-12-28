---
name: cycle
description: Shiftstack's development workcycle. Develop a change, have the adversarial game-reviewer agent try to break it, then confirm each finding with a reproduction and fix only the confirmed ones. Use it for any non-trivial change to this game, or when the user types /cycle <task>.
---

# /cycle: develop, adversarial review, fix what's confirmed

The task is in the arguments: `/cycle <task>`. With no task, review the
current uncommitted diff, or the branch's diff against its base.

You are the **developer agent** throughout. The reviewer only reports. You
decide what is real, and you do the fixing.

## 1. Develop

1. Read `CLAUDE.md`, `docs/best-practices.md`, and the files you'll touch.
2. Note the base: `git rev-parse HEAD` (or the branch base). The review diff
   is measured from here.
3. Make the smallest change that does the task. Add or update tests at the
   right level:
   - unit tests for rules
   - integration tests for wiring
   - e2e tests for input flows
   - accessibility checks for anything visible or audible
4. Run and fix until green:
   ```
   tools/test.sh
   ~/.claude/skills/godot/scripts/gd check .
   ~/.claude/skills/godot/scripts/gd smoke .
   gdlint board battle game ui autoload tests
   ```
   For visible changes, also run `tools/drive.sh` and look at the screenshots.
5. If you add an asset, add its license file and a `CREDITS.md` row.

## 2. Review

Spawn the reviewer with the Agent tool, `subagent_type: game-reviewer`. Give
it:
- the task in one paragraph
- the base commit and the command for the diff (`git diff <base>`)
- the test, check, smoke and lint results from step 1, summarized
- anything you're unsure about, so it looks there first

Don't argue with it or steer it away from areas. Let it look.

## 3. Triage

For **each** finding, try to reproduce it yourself before believing it:
- Prefer a failing GUT test in the right suite. It becomes the regression
  test.
- Otherwise use an exact input sequence, a `gd drive` scenario, or a code
  path traced line by line.

Classify each one:
- **CONFIRMED:** you reproduced it. Keep the failing test.
- **REJECTED:** you show why it's wrong: a passing test of the exact claim,
  or a code path that rules it out. "I disagree" isn't evidence.
- **NEEDS-USER:** a design or taste call, such as balance, scope, or a rule
  change. Don't fix it. Ask.

## 4. Fix

Fix CONFIRMED findings only, smallest change first. Each fix must turn its
reproducing test from red to green, and the whole step 1 command set must be
green again. Don't fold in unrelated improvements. Note them for the user
instead.

## 5. Re-review

If anything was fixed, spawn `game-reviewer` again on **the fix diff only**,
with the original findings for context. Allow at most 2 re-review rounds.
After that, list what's left for the user.

## 6. Report

End with a table and a short summary:

| # | Finding | Severity | Verdict | Evidence | Outcome |
|---|---|---|---|---|---|

- **Outcome:** fixed (name the test), rejected (one-line reason), or needs
  user.
- Include the final test and check results.
- Log each NEEDS-USER answer and each design call in `docs/decisions.md`
  (newest first, dated, with the why and what was rejected).
- **Commit only if the user has approved commits for this work.** Otherwise
  offer.
