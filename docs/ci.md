# CI

`.github/workflows/ci.yml` runs on every push to any branch (and by hand from
the Actions tab). Three jobs run in parallel on Ubuntu 24.04, and on `main` a
fourth deploys the game once they all pass.

| Job | What it runs | Time |
|---|---|---|
| Lint and format | `gdlint` and `gdformat --check` (gdtoolkit 4.8.0) | under 1 min |
| Tests | `tools/import_check.sh`, `tools/quality.sh --check`, `tools/test.sh`, `tools/test.sh --slow`, `tools/smoke.sh` | about 4 min |
| Web build | `tools/export_web.sh`, then uploads `build/web` (and, on `main`, the site for Pages) | about 1 min |
| Deploy to GitHub Pages | `main` only, after the other three pass: publishes the build | under 1 min |

The web build is kept as an artifact named `shiftstack-web-<commit>` for 14
days. Download it from the run's page, unzip it, and serve it with
`python3 tools/serve_web.py` (the folder must be `build/web`). The run's
summary shows the size table.

## The quality ratchet

`tools/quality.sh --check` runs lint, complexity (gdradon), Godot's own
analyzer warnings (through the editor's language server, on a temporary copy
with every warning turned on), dead code, purity, duplication and file sizes,
and fails only if a gated count grows past `tools/quality/baseline.json`.
Counts may go down; after a cleanup, `tools/quality.sh --write-baseline`
stores the lower numbers. The full report is `build/quality/report.md`. The
`/quality` skill and `docs/workcycle.md` describe the refactor workflow that
uses it, with `tools/golden.sh` as the proof that behavior didn't change
(local only: it replays the slow sims twice).

## Godot in CI

`tools/install_godot.sh <dir>` downloads the official Godot 4.7.2 editor and
export templates from the godot-builds releases and checks both against the
release's `SHA512-SUMS.txt`. The templates archive is 1.3 GB, so only the two
web templates the preset uses (`web_nothreads_debug.zip`,
`web_nothreads_release.zip`) are kept, and only the web job asks for them
(the test job passes `--editor-only`). Each job caches `~/godot-ci`, keyed on
the version, editor-only or web, and the script, so later runs download
nothing. (The cache path must not contain `..`: actions/cache rejects it and
only warns.)

Every step runs in `bash` with `-eo pipefail`, so a command piped into `tee`
still fails its own step.

To move to a new Godot version, change `GODOT_VERSION` in the workflow (and
the default in `tools/install_godot.sh`), then update the project the usual way.

## Known quirks it handles

- **The first import of a fresh checkout** loads `ui/theme.tres` before its
  button textures are imported, and logs that those textures and the theme
  failed to load. `tools/import_check.sh` imports twice. It allows exactly
  those lines on the first pass and nothing on the second, and fails on
  anything else, including "Error importing" for a broken asset, which only
  the first pass reports.
- **Quitting mid-song** leaves the music's Ogg playback with the audio thread
  for a moment, so Godot reports those objects as leaked at exit.
  `tools/smoke.sh` allows exactly those. It fails on any other leak or error,
  and when Godot exits non-zero (a crash or a kill).
- **Wall-clock timing** is noise on shared runners, so the frame-time guard in
  `tests/slow/test_perf_slow.gd` is skipped (pending) when `CI` is set. Run
  `tools/test.sh --slow` locally after performance-sensitive changes.
- **The balance sim** is deterministic (fixed seeds), so it gives the same
  table on every run. With `SHIFTSTACK_SEEDS` set it prints the ratios but
  doesn't check them, because the baselines are for the default seeds.

## Running it locally

Every job only calls scripts in `tools/`, so the same commands work on your
machine (`tools/test.sh --all`, `tools/export_web.sh`, and gdlint/gdformat).
Locally, prefer `gd smoke .` to `tools/smoke.sh`, because it runs in a mirror
with its own `user://`.

## Deploy

Every push to `main` that passes lint, tests and the build is published to
GitHub Pages at https://brianferry.github.io/Shiftstack/. Other branches only
build the artifact. The deploy job uses `actions/upload-pages-artifact` and
`actions/deploy-pages`, with `pages: write` and `id-token: write` on that job
alone; the rest of the workflow can only read the repository.

- **Setup, once:** the repository's Settings, Pages, Source must be "GitHub
  Actions".
- **The site** is `build/web` without its `.gz` copies, because Pages
  compresses on its own. The build has no threads, so it needs no COOP/COEP
  headers, which Pages can't send.
- **Two deploys never overlap** (the `pages` concurrency group). A newer push
  to `main` still cancels an older run that hasn't reached the deploy.
- **Rolling back:** revert the commit on `main` and push, or re-run an older
  run's deploy job from the Actions tab.
- **Limits:** Pages caps a site at 1 GB and a file at 100 MB, and has a soft
  limit of 100 GB of traffic a month. A first visit downloads about 12 MB, so
  that's roughly 8,000 new players a month; browsers cache it after that.
