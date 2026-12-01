# Puzzle generators

Hand-made levels (75 in data/levels) stay the early curriculum. When a puzzle type has no fresh hand-made level left, the random dealer (`PuzzleDealer._pick_level`) now deals a GENERATED board instead of replaying an old one, so it never runs out. Sorting already had its own generator (`LevelGenerator`); the other nine types are in `src/core/gen/job_generator.gd`.

## Contract
`JobGenerator.generate(type, seed, difficulty 1..4, twist 0..3, extra_ar_words) -> level Dictionary` (or `{}` if no attempt passed).
- Deterministic: same arguments give the same board (tested, "Replay" reuses the seed).
- Each attempt is derived from the seed (up to 40 attempts); a board is returned only when `JobGenerator.verify` passes: the type's own validator plus a solver or proof where one exists.
- Generated levels have `generated: true`, id `gen_<type>_<seed>_<difficulty>_<twist>`, and pay 3 ink only. They are never recorded as first-time levels, so they cannot flood the player with items, and nothing earned is ever taken away.
- The job screen titles them "Endless puzzle".

## Per type
| Type | How it is built | Solvability check |
|---|---|---|
| Watering paths | random self-avoiding walk from the spring, plants on the walk, rocks elsewhere | `WaterLogic.solve` finds the shortest route; `min_steps` comes from it |
| Tool repair | scramble the solved board with legal moves | `ToolLogic.solve` (A*) must solve it; minimum slide count floors per difficulty |
| Pattern planting | random sketch, rule chosen from what difficulty/twist allows | `PlantLogic.validate` (copy, mirror, rotate are always solvable by construction) |
| Route and connect | non-overlapping random walks, one per flower pair | `RouteLogic.validate` checks the stored solution joins every pair without reuse |
| Spot and find | spaced targets from the known shape pool, clutter kept off targets | `SpotLogic.validate` (no look-alikes, no overlaps, far enough apart to tap) |
| Wind chimes | random tune, every chime used, never three same in a row | `ChimeLogic.validate` |
| Nonogram | left-right symmetric random picture | `NonoLogic.validate`, which solves by line logic only (no guessing needed) |
| Word garden | a base word from `data/word_bank.json`, plus every bank word spellable from its letters | `WordLogic.validate` (all words spellable, EN and AR sets) |
| Merge basket | goals up to depth 3 on the three chains, exact queue plus spare pieces | `MergeLogic.validate` runs the greedy simulation as the proof; `min_moves` counts its steps |

## Difficulty and twists
- The dealer sets difficulty from how many puzzles of that type the player has finished (one level per 4) and lowers it by one when the frustration score is high.
- Twists are mild extra rules that unlock with progress: one step per 10 job puzzles finished, up to 3. They only use rules the boards already draw, so no new UI: pattern planting adds mirror and rotate rules and the memory variant; routes get one more pair; spot-and-find gets more targets; chimes get a pad; water gets more plants and rocks; merge gets a second goal; nonogram gets wider; words get fewer bonus words.

## Words (EN and AR)
`data/word_bank.json` holds the words the generator may use. EN words were written by me and are not proofread by a native editor beyond common-word checks; trim any you dislike. The AR list is empty in the file on purpose: at run time the generator only uses the Arabic words already in the hand-made levels (docs/ARABIC_WORDS.md), so no unreviewed Arabic is shown. That means Arabic word boards repeat the same letter sets more often. Add Ali-reviewed Arabic words to the bank to widen it.

## Tests (tests/test_generators.gd)
For each of 9 types x 4 difficulties x 25 seeds (900 boards): every seed yields a board, regeneration is identical, `verify` passes, near-duplicate boards across seeds stay within a small allowance. Plus explicit solution checks: water path completes the plants, tool-repair moves actually solve the slide puzzle, nonogram is line-solvable, merge board passes the greedy simulation. `tests/test_dealer.gd` checks a finished type deals a generated board.

## Limits
- Not tested on a real phone. Rendered headless in xvfb: all nine generated types open in the job screen and draw (screenshots in the report).
- Generated puzzles are random, not hand-tuned: some will feel plainer than hand-made ones.
- "Near-duplicate" is measured as exact structural equality, not visual similarity.

## Garden puzzle types (added): Vine Trail and Seed Rows
- Vine Trail (`vine_trail`, src/core/jobs/vine_logic.gd, src/ui/jobs/vine_board.gd): grow one vine from the sprout over every open tile exactly once, around stones. Generator: a random self-avoiding walk, the unused tiles become stones, so a full vine always exists. Verified by a depth-first solver with a reachability prune. Hint points to a next tile on a finishing route, or to the tile to drag back to when stuck.
- Seed Rows (`seed_rows`, src/core/jobs/seed_logic.gd, src/ui/jobs/seed_board.gd): fill an n by n bed with n flowers so each row and column has each once. Generator: shuffled Latin square, clues removed only while the solution stays unique (solver counts up to 2). Sizes 3 to 5 by difficulty. Hint shows a wrong flower first, then the most constrained empty cell.
- Both: seeded, deterministic, difficulty 1..4, twist adds tiles or removes a clue. 3 hand-picked starter boards each (data/levels/garden_types.json, baked by tests/bake_garden_types.gd). The dealer introduces Vine Trail after the greenhouse roof and Seed Rows after the garden bench ("after" on the TYPES row), so the first puzzles stay the familiar ones.
- Not tested on a real phone. Rendered headless only.

## Books and Market types (Shelf Order, Torn Page, Fair Scales, Exact Change)
Unlocked with their place via PuzzleDealer "after": shop_shelves_project, shop_window_project, mk_awning_project, mk_crates_project.
- shelf_order: 3-6 books, swap by tapping two. Random clues (left of, touching, first, last) added until exactly one order fits, then redundant clues pruned. min_moves = swaps from start to answer.
- torn_page: 2x2 up to 4x3 pieces. Tap turns a piece, dragging onto another swaps. Difficulty 1 only needs turns. min_moves is exact (cycle count of the permutation plus turns).
- fair_scales: 4-7 weights, a fixed stone on the left pan. Tap cycles tray, right, left. Difficulty 1 only uses the right pan. The answer is stored; any balance wins is NOT accepted by hint, only by the diff check.
- exact_change: coin sets per difficulty (4 sets each). From difficulty 2 the target is one where the biggest-coin-first habit uses more coins than the best way. Limit = best + 2/1/1/0.
Tests: tests/test_place_types.gd (rules, hints solve, validators, 96 boards per type, starters, gating, strings). Starters baked by tests/bake_place_types.gd into data/levels/place_types.json.
