# Web build and embedding

Shiftstack exports to the web with the stock Godot 4.7 template. The build has
no threads, so it runs in any iframe without special server headers: no
COOP/COEP and no SharedArrayBuffer.

## Play it online

The latest `main` is at https://brianferry.github.io/Shiftstack/, deployed by
CI after every push that passes (`docs/ci.md`).

## Build and try it

```bash
tools/export_web.sh          # build/web/ + .gz copies + a size table
python3 tools/serve_web.py   # http://127.0.0.1:8060/ (game)
                             # http://127.0.0.1:8060/embed_test.html (iframe test)
```

The export needs the 4.7.2 export templates. They're installed when
`~/.local/share/godot/export_templates/4.7.2.stable/web_nothreads_release.zip`
exists. The preset is in `export_presets.cfg`, with no credentials.

## Embedding

Upload everything in `build/web/` as one folder. Then embed `index.html`:

```html
<iframe src="https://brianferry.github.io/Shiftstack/index.html"
        width="960" height="720" style="border:0; max-width:100%; aspect-ratio:4/3"
        allow="autoplay; fullscreen; gamepad" title="Shiftstack"></iframe>
```

- **Size:** any frame size works. The game keeps its 960×720 layout, scales to
  fit, and adds letterbox bars (`canvas_items` stretch, `keep` aspect).
- **Phones:** a window taller than wide gets the portrait layout
  (`game/layout.gd`, 720×1280): the strip on top, a big board, the panel
  beside it and thumb-sized Menu and Raise buttons. Turning the phone
  switches layouts mid-stage. Tiles can be dragged, or tapped one then the
  other.
- **Browser gestures:** the page turns off pull-to-refresh, pinch zoom and
  swipe scrolling (`html/head_include` in `export_presets.cfg`). On a phone,
  opened on its own (not in a frame), the first tap goes fullscreen. While a
  stage runs, leaving the page (a swipe back, closing the tab) asks first.
- **Add to Home Screen:** the build is a web app (PWA) with its own icons
  (`tools/build_icons.py`), so it can be installed and opens fullscreen.
  Its service worker serves the game from cache first, so after a deploy a
  returning player may get the old build once more, until the new worker
  takes over (a reload, or reopening an installed app).
- **Focus:** the canvas takes keyboard focus when the game starts. If the
  player clicks outside the frame, the game opens its pause menu; Resume
  (a tap, or Swap) plays on.
- **Sound** starts after the first press, tap or click, because browsers
  block audio until the player does something.
- **Saves** (`user://`) go to the browser's IndexedDB for the page's origin.
  An embed on another site gets its own separate save.
- **itch.io:** upload a zip of `build/web/` as an HTML game, with a viewport
  of 960×720. Leave "SharedArrayBuffer support" off.
- **Static hosts:** serve `.wasm` as `application/wasm`. If the host can, serve
  the `.gz` copies with `Content-Encoding: gzip`, as `tools/serve_web.py` does.

## Size budget

Measured with `tools/export_web.sh`:

| File | Raw | Gzip |
|---|---|---|
| index.wasm (engine) | 37.7 MB | 9.6 MB |
| index.pck (game) | 9.1 MB | 8.8 MB |
| index.js and the rest | 0.3 MB | 0.1 MB |
| **Total** | **47.1 MB** | **18.6 MB** |

**The engine.** Most of the download is the stock engine. Building a custom
2D-only template could roughly halve it, but that needs the Emscripten
toolchain, and we chose not to.

**The game's part** is kept small:
- music is mono 32 kHz Ogg (quality 1)
- tests, GUT, tools and docs are excluded by the preset's filter
- the clay pictures (D-028, D-030), most of the pack, are lossy WebP at 85%
  (`compress/lossy_quality` in their `.import` files)

## Performance

**Game logic.** `tests/slow/test_perf_slow.gd` times the game's own work per
frame (board, battle and HUD) while the autoplay bot plays:

| Measure | Time |
|---|---|
| Median | about 0.1 ms |
| Worst | under 1 ms |

The budgets are 1 ms median and 6 ms worst.

**Rendering.** Measured under Xvfb with software GL (llvmpipe), which is
slower than any GPU:

| Measure | Value |
|---|---|
| Frame time, median | about 5 ms |
| Frame time, worst | 7 ms |
| Draw calls per frame | about 140 |

**What wasn't tested.** None of these numbers come from a real phone or a real
controller. The tests send synthetic touch and joypad events.
