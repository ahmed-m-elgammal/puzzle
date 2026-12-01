# Content estimate and runway

This is an ESTIMATE from counting the shipped data files and from my own assumptions about minutes per puzzle. It was NOT measured on real players and nothing was timed on a phone. Treat the hours as a rough range, not a promise.

## What is in the game now (counted from data/)
| Thing | Count | Source |
|---|---|---|
| Places (pages) | 3 listed, 2 playable (Quiet Garden, Lantern Books); Buttonbrook Market is `available: false`, no content | data/pages.json |
| Restoration projects | 10 (6 garden, 4 bookshop) | data/projects.json |
| Total material units needed to finish all projects | 25 | sum of project requirements |
| Puzzles (hand-built levels) | 75: 10 sorting, 8 water path, 9 tool repair, 6 plant pattern, 6 route, 6 spot, 6 memory, 6 nonogram, 12 word garden, 6 merge basket | data/levels/*.json |
| Items (merge/craft discoveries) | 36 | data/items.json |
| Keepsakes / outfits / decorations | 6 / 5 / 16 | data/keepsakes.json, outfits.json, decorations.json |
| Residents | 5 | data/residents.json |
| Story: letters / visitor scenes / resident talk lines | 13 / 3 / 16 | data/story.json |

Puzzles are dealt by a random dealer and can repeat, so the puzzle pool never "ends". What ends is the progression: projects, discoveries, collection and story.

## Minutes per puzzle (assumptions, not measurements)
| Type | Casual | Fast |
|---|---|---|
| Sorting | 3 | 1.5 |
| Water path / Tool repair / Plant pattern | 2.5 | 1 |
| Route | 3 | 1.5 |
| Spot / Memory | 2 | 1 |
| Nonogram (5x5) | 5 | 2.5 |
| Word garden | 4 | 2 |
| Merge basket | 4 | 2 |
Playing every puzzle once: about 3.9 hours at casual pace, about 1.9 hours at fast pace (sum of count x minutes).

## Estimates
1. Fast player, story end only: all 10 projects need 25 material units. Each puzzle gives about 2 items, so roughly 15 to 25 puzzles with some merging at the workbench. About 40 to 60 minutes, plus a few minutes of skipped dialogue. About 1 hour.
2. Casual player, finishes both places: the same 15 to 30 puzzles at casual pace, plus reading letters and talking to residents (about 20 minutes) and some workbench time. About 2 to 3 hours.
3. Completionist: every puzzle once (3.9 h), then the Collection: 36 items, 6 keepsakes, 5 outfits, 16 decorations, 13 letters, and 3-star runs. Some of these come only from random drops or replays, so this part is the least predictable. About 6 to 9 hours, and the tail is luck-driven.

## Content runway: what runs out first
1. Places run out first. After the second place the third (Buttonbrook Market) is empty, so the story ends after roughly 2 to 3 hours for a normal player.
2. Collection items run out next (about 6 to 9 hours for the completionist).
3. Puzzles run out last, and only as novelty: after the first pass, puzzles repeat.
Guidance for updates: one new place (4 to 6 projects, 2 residents, letters, a keepsake, new items) adds roughly 1 to 1.5 hours for a normal player. Adding new puzzle levels widens the pool but does not extend the story.


## Buttonbrook Market (added)
Third place, open after the bookshop counter. 5 stalls (awning, crates, scales, buttons, lamp post), 2 residents (Tansy, Fig), 2 visitors (Olive, Basil), 4 letters plus 2 visitor letters, 4 talk lines, 2 outfits, 2 keepsakes, 2 decorations, 9 new materials and 18 baked puzzles (9 types, difficulty 2-3) that pay the materials. Estimated 60-80 minutes of play for the market (18 puzzles at 3-5 min plus restoring and visits). Not played on a real phone, so that figure is an estimate.
Market uses the garden music loop for now (no new audio assets).
