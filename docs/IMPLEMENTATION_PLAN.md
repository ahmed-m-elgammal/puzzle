# Little Lines: Implementation Plan

Status: draft, nothing pushed. Source of truth: GDD_Little_Lines.md (sections cited as §).

## 1. Repo audit (M0)
- github.com/ahmed-m-elgammal/puzzle is public and EMPTY: no commits, engine, assets, conventions, or build setup.
- Per GDD §15.1, a new repo defaults to Godot 4.x + GDScript. Decision D-001 (record in docs/DECISIONS.md): Godot 4.3+ (pin the exact stable version once confirmed installable in the build sandbox), GDScript, portrait 1080x1920 base, stretch mode canvas_items / keep_width.
- No art or audio exists. All art is clearly named placeholders (`placeholder_*`), drawn procedurally or as simple SVG in the doodle style. No claim of final assets (§0.2).

## 2. Architecture
Pure-logic core (RefCounted classes, no Node dependencies, unit-testable headless) separated from views.

```
project.godot
src/
  core/            # pure logic, no scene tree
    puzzle/        # PuzzleRuntime, Move, BoardState, RuleMatcher, Solver (validation)
    merge/         # MergeRuntime, MergeBoard, Storage
    economy/       # InventoryService, RewardService
    world/         # WorldStateService, QuestService, ProjectState, DecorationPlacement
    progression/   # ProgressionService
    save/          # SaveService, migrations/, SaveSchema
    content/       # ContentCatalog, validators/
  services/        # autoload thin wrappers: Navigation, Audio, Theme, Localization, Platform, Analytics, Settings
  ui/              # screens and widgets, one scene+script per screen
    splash/ atlas/ page_view/ level_select/ puzzle/ results/ workbench/ commission/ decoration/ collection/ dialog/ settings/ pause/
  app/             # AppBootstrap
data/
  items/ chains/ levels/ pages/ projects/ residents/ decorations/ rewards/ tutorial/ theme/ audio_events/ asset_registry.json
  i18n/ en.csv ar.csv
assets/placeholder/...
tools/             # validate_content.gd, solve_levels.gd, export scripts
tests/             # GUT or plain headless GDScript tests; fixtures
docs/              # IMPLEMENTATION_PLAN, ARCHITECTURE, DATA_DICTIONARY, CONTENT_AUTHORING, ART_BIBLE, AUDIO_BIBLE, QA_PLAN, DECISIONS, OPEN_QUESTIONS, IMPLEMENTATION_STATUS
```

Dependency direction: ui -> services/core -> content/save. Core never imports ui. Cross-system notification through a small typed signal bus (GameEvents) limited to: puzzle_completed, reward_granted, item_merged, item_discovered, project_completed, page_completed, save_requested. No god manager.

Data format: JSON for all content (portable, testable, schema-validated by tools/validate_content.gd). Theme tokens as JSON loaded by ThemeService. Strings as CSV/PO keys, no literal UI text in code. Stable snake_case IDs throughout.

Save: single versioned JSON (`schema_version`), write to temp + rename with .bak, migration chain `migrate_vN_to_vN+1`, corrupt-file recovery falls back to .bak and shows a message. Saves on: puzzle complete, each merge, delivery, decoration move, settings change, app pause/focus-out. In-progress puzzle and merge board persisted.

## 3. Vertical slice scope (§14.1, M4)
- Full FTUE: Pip intro, puzzle 1, reward reveal, workbench merge, commission, world change, free play.
- Page: Quiet Garden, one illustrated scene with before/restored states.
- 10 levels: ~5 Basic Sort, ~3 Stack Sort, ~2 with a simple Limited Tray. Every level has a solver-validated solution.
- 3 merge families x 3+ tiers: Seeds, Wood, Paper (per §6.5), two-identical-to-next-tier.
- 3 restoration projects (path -> greenhouse roof -> bench), prerequisites chained.
- 2-3 residents with reactions; 1 decoration zone with 3 options.
- Save/load, settings (music/SFX/haptics/reduced motion/language), EN strings + AR-ready RTL layout.
- Android debug build; iOS path documented only.
- Acceptance: new player starts, sorts, merges, restores, quits, relaunches, progress intact.
- Deferred: ads, IAP, live ops, cloud, pages 2-4, stickers beyond a basic counter.

## 4. Milestones (per §18)
| M | Deliverable | Exit test |
|---|---|---|
| M0 | Repo scaffold, Godot project runs headless, CI-style test script, docs skeleton, DECISIONS, OPEN_QUESTIONS | `godot --headless` boots, empty test suite green |
| M1 | Sorting runtime + puzzle UI, drag and tap-select, undo/restart/hint, capacity, 5 data levels, solver | 5 levels load from JSON, solver confirms solvable, unit tests green |
| M2 | Merge runtime, workbench UI, inventory, storage/overflow, 3 tiers x 2 families | sort reward enters inventory, merge produces tier 3, no silent deletion |
| M3 | Page view, projects, commission panel, 2 visual stages, decoration zone | delivery changes world, survives restart |
| M4 | FTUE, 10 levels, 3 families, 3 projects, residents, settings, i18n, Android build | full-loop manual QA script passes, APK builds |
| M5 | Polish, a11y, RTL pass, audio hooks, perf | QA matrix |
| M6 | Release readiness (out of scope for first delivery) | |

## 5. Risks and mitigations
| Risk | Mitigation |
|---|---|
| Godot + Android export (SDK, JDK, export templates, keystore) may not be installable in agent sandboxes | Check in M0. Keep core headless-testable. Produce debug APK via documented script; if impossible, ship a Web export plus written APK steps and say so honestly |
| No art assets | Placeholder style guide in ART_BIBLE; asset registry indirection so real art drops in without code change |
| Agents colliding in shared files (project.godot, autoloads, i18n CSV, data registries) | Ownership map in section 6; integration owner alone edits project.godot and autoload list; per-workstream data folders; i18n split per namespace file |
| Cannot verify visuals/touch without device | Headless logic tests plus Godot screenshot captures (xvfb or --headless frame dump) where available; mark unverified UI as such |
| Arabic shaping/RTL in puzzle board | Board logic stays LTR-spatial; only chrome mirrors; test with Arabic font that has glyph coverage (open-licensed, e.g. Noto family; record license) |
| Unsolvable levels | Solver in tools/ runs in tests on every level file |
| Save corruption/duplication | Atomic writes, migration tests, transaction tests on delivery/merge |
| GDD directive "never claim complete unless verified" | IMPLEMENTATION_STATUS only lists what was run |
| Scope creep | Section 3 deferred list is binding |

## 6. Parallel workstreams (disjoint ownership)
Contract first: Integration owner (W0) publishes in M0 the DATA_DICTIONARY schemas, GameEvents signal list, service interfaces (stub classes with signatures), and the folder skeleton. Others code against these.

| WS | Owner scope (only they edit) | Depends on | Delivers |
|---|---|---|---|
| W0 Integration/Scaffold | project.godot, autoloads, src/app, src/services/Navigation, tools/ export + test runner, docs/ARCHITECTURE, DECISIONS, STATUS, git merges | none | M0, builds, merge integration, final QA run |
| W1 Puzzle core | src/core/puzzle, data/levels, tests/puzzle, tools/solve_levels | W0 schemas | runtime, rules, undo, hint, solver, 10 levels |
| W2 Puzzle UI | src/ui/puzzle, level_select, results, pause | W1 interface | board view, drag + tap-select, feedback, reduced motion |
| W3 Merge + economy | src/core/merge, src/core/economy, data/items, data/chains, data/rewards, tests/merge | W0 schemas | MergeRuntime, inventory, storage, rewards |
| W4 Workbench/Commission UI | src/ui/workbench, commission, collection | W3 interface | merge board UI, commission panel, collection |
| W5 World/Quest | src/core/world, src/core/progression, data/pages, projects, residents, decorations | W0 schemas | WorldState, QuestService, Progression, decoration placement rules |
| W6 World UI + FTUE | src/ui/atlas, page_view, decoration, dialog, data/tutorial | W5 interface | Quiet Garden scene, project stages, residents, tutorial flags |
| W7 Save/Content/i18n/Settings | src/core/save, src/core/content, validators, src/services/Localization + Settings, data/i18n, tests/save, docs/DATA_DICTIONARY | W0 schemas | SaveService + migrations, ContentCatalog + validator, EN + AR scaffold |
| W8 Theme/Art/Audio placeholders | src/services/Theme, Audio, data/theme, data/audio_events, asset_registry.json, assets/placeholder, docs/ART_BIBLE, AUDIO_BIBLE | W0 | token palette, procedural doodle placeholders, audio event map with silent stubs |
| W9 QA | tests/e2e, docs/QA_PLAN, manual QA scripts | all | full-loop script, lifecycle/interrupt tests, bug list |

Suggested waves: Wave 1 = W0 alone (short). Wave 2 = W1, W3, W5, W7, W8 in parallel (pure logic and data). Wave 3 = W2, W4, W6 in parallel (UI against merged cores). Wave 4 = W9 plus W0 integration and Android build. Each agent works on its own branch (`ws/<n>-name`), opens a PR or hands a branch to W0; only W0 merges to main.

## 7. Process rules for agents
- Branch per workstream; small commits; no pushes to main except W0.
- Run tests before each handoff; record exact commands in IMPLEMENTATION_STATUS.
- Conflicts in GDD go to docs/DECISIONS.md, not silent choices.
- Genuine unknowns go to docs/OPEN_QUESTIONS.md (see below).

## 8. Open questions (for Ali, low urgency, defaults given)
1. Engine: OK with Godot 4 / GDScript? (default yes)
2. Target for first deliverable: debug APK, or is a Web/desktop build acceptable if Android export is not possible in our environment? (default: try APK, else Web)
3. Placeholder art acceptable for the slice, or does he have art/audio to supply? (default placeholders)
4. License for the repo? (default none added)
5. Package id / app name (default `com.littlelines.game`, "Little Lines")
