# Best practices for Shiftstack

The standard this project follows, and the one the reviewer agent checks
against. Each rule says where it comes from, so it can be re-checked when
Godot or the tools change. Researched December 2026 against Godot 4.7.2.

## Project structure

- **Organize by feature, not by file type.** Scripts and scenes live together
  in `board/`, `battle/`, `game/`, `ui/`, with global singletons in
  `autoload/`. Third-party files live under `assets/` and `addons/`.
  *Source: Godot docs, "Project organization".*
- **snake_case for every file and folder.** Godot's packed filesystem is
  case-sensitive, so mixed case can break exported builds. Upstream license
  files keep their original names.
  *Source: Godot docs, "Project organization"; GDScript style guide.*
- **Commit `.import` and `.uid` files; ignore `.godot/`.** The `.godot/`
  folder is a regenerable cache.
  *Source: Godot docs, "Version control systems".*
- **`.gitattributes` normalizes line endings and marks binary assets.**
  *Source: Godot docs, "Version control systems".*

## GDScript

- **Follow the official style guide.** Code order: `class_name`, `extends`,
  doc comment, signals, enums, constants, `@export` vars, public vars, private
  vars, `@onready` vars, built-in callbacks, public methods, private methods.
  Naming: PascalCase classes, snake_case functions and variables,
  CONSTANT_CASE constants, a leading underscore for private members. Lines up
  to 100 characters.
  *Source: Godot docs, "GDScript style guide".*
- **Use static typing everywhere** (`var x: int`, `:=`, typed arrays and
  return types). It catches errors at parse time and runs faster.
  *Source: Godot docs, "Static typing in GDScript".*
- **Lint and format with gdtoolkit 4.x.** Run `gdlint` and `gdformat` on
  `board battle game ui autoload tests`. `addons/` is vendored and excluded.
  *Source: gdtoolkit (github.com/Scony/godot-gdscript-toolkit).*
- **Doc comments (`##`) on every class and on any public function whose
  purpose isn't obvious from its name.**

## Architecture

- **Call down, signal up.** A parent calls methods on its children. Children
  report upward with signals and never reach up the tree. Here `game.gd` owns
  `Board` and `Battle`, calls into them, and listens to their signals. Board
  and battle never reference each other or the game.
  *Source: Godot docs, "Scene organization".*
- **Autoloads only for truly global state.** `Settings` (read by game,
  options menu and audio) and `Sound` (music that survives screen changes)
  qualify. Board and battle don't read `Settings`: the game pushes values down
  to them, which keeps them testable in isolation.
  *Source: Godot docs, "Autoloads versus regular nodes".*
- **Keep rules out of rendering.** Rules live in plain functions and
  RefCounted classes (`Hero`, `Scoring`) or in `step(delta)` methods that
  tests can call frame by frame. `_draw()` only reads state.
- **No speculative architecture.** No state machine framework, event bus or
  component system until the game has the problem it solves.

## Testing

- **GUT 9.7.1**, the release for Godot 4.7, is vendored in `addons/gut/`.
  *Source: GUT README version table, gut.readthedocs.io.*
- **Test pyramid:**
  - unit tests for rules (`tests/unit`)
  - integration tests for the game shell wired to real nodes (`tests/integration`)
  - e2e tests through the real input pipeline (`tests/e2e`)
  - visual drive scenarios with screenshots (`tests/drive`)
  - a slow balance simulation (`tests/slow`)
  - accessibility checks (`tests/accessibility`)
- **Tests never touch the player's data.** Save paths are variables
  (`Settings.save_path`, `game.save_path`) that tests point at
  `user://test_*` files and delete afterwards.
- **A test that can't fail is worse than none.** Source-scanning checks
  assert they found something, and new checks are proven by breaking the
  code once and watching them fail.
- **Leaks fail the run.** `tools/test.sh` fails on ObjectDB or resource
  leaks at exit. Break `RefCounted` cycles, such as Garbage and Tile, when
  done with them.
- **Feel needs a human.** Tests prove rules, wiring and accessibility
  properties. They can't judge pacing, juice or audio mix.

## Accessibility

See `docs/accessibility.md`. Every change keeps:
- text contrast of at least 4.5:1 and symbol contrast of at least 3:1
- no information by color alone
- nothing flashing more than 3 times a second
- text at least 14 px
- every gameplay action remappable
- full keyboard operation

*Source: Game Accessibility Guidelines (basic tier), WCAG 2.2 (1.4.3,
1.4.11, 2.3.1).*

## Assets

- **CC0 only**, unless the user approves another license.
- **Keep each pack's license file next to its files**, and add a row to
  `CREDITS.md` with the author, source URL and license.
- **Commit only the files the game uses.** A consistent pack beats mixing
  many styles.
- **Pixel art keeps nearest-neighbor filtering** (the project default) and a
  whole-number scale (×5 here).
- **No copying of existing games' names, characters, art or music.** Genre
  mechanics are fine.

## Workflow

- **Work on a branch; the user approves commits.** The pre-commit hook runs
  `tools/test.sh --fast`.
- **Every non-trivial change goes through `/cycle`:** develop, then an
  adversarial review, then fix only what's confirmed. See
  `docs/workcycle.md`.

## Sources

- Godot docs, Best practices: https://docs.godotengine.org/en/stable/tutorials/best_practices/index.html
- Project organization: https://docs.godotengine.org/en/stable/tutorials/best_practices/project_organization.html
- Scene organization: https://docs.godotengine.org/en/stable/tutorials/best_practices/scene_organization.html
- Autoloads versus regular nodes: https://docs.godotengine.org/en/stable/tutorials/best_practices/autoloads_versus_internal_nodes.html
- GDScript style guide: https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html
- Static typing: https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/static_typing.html
- Version control systems: https://docs.godotengine.org/en/stable/tutorials/best_practices/version_control_systems.html
- GUT: https://github.com/bitwes/Gut and https://gut.readthedocs.io/
- gdtoolkit: https://github.com/Scony/godot-gdscript-toolkit
- Game Accessibility Guidelines: https://gameaccessibilityguidelines.com/basic/
- Xbox Accessibility Guidelines: https://learn.microsoft.com/gaming/accessibility/guidelines
- WCAG 2.2: https://www.w3.org/TR/WCAG22/
