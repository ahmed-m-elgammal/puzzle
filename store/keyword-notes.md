# Store listing notes: what each language ranks for

Second pass, 12 December 2026. App Store copy for five locales in
`store/fastlane/metadata/<apple-locale>/`, Play copy in `store/play/<play-locale>/`
(Play codes differ, so Arabic is `ar`). Play reuses the App Store description text
so the two stores say the same thing.

This pass answers three questions per language: how much room each field has, which
words are wasted, and which phrase the evidence says we can actually win.

## How the evidence was gathered

- **Apple search, per storefront**, through `itunes.apple.com/search` with
  `entity=software`, top 10 results, run on 11 and 12 December 2026. For every
  phrase below, the ten apps Apple returns are listed with their App Store rating
  counts. Rating counts are ratings, not installs, and Apple publishes no search
  volumes to anyone, so nothing here is a volume claim. It is what comes back.
- **Google Play**, the chosen phrase per language, read in a browser on 11 December.
- **How to read a table.** A top ten with several 0-rating apps, or half of them
  under 1,000, is a phrase we can reach with a title match. A top ten where every
  app is past 10,000 ratings is demand we cannot win: those apps earn their rank
  with installs, not with words.
- Words per field are what Apple indexes. Apple indexes name, subtitle and keywords
  as one set, so a word in two of them occupies one slot and wastes the other.

## Room left in each field

| locale | name | subtitle | keywords |
|---|---|---|---|
| en-US | 25 of 30 (5 free) | 25 of 30 (5 free) | 98 of 100 (2 free) |
| ar-SA | 23 of 30 (7 free) | 19 of 30 (11 free) | 51 of 100 characters, 95 of 100 bytes |
| es-ES | 29 of 30 (1 free) | 24 of 30 (6 free) | 96 of 100 (4 free) |
| fr-FR | 29 of 30 (1 free) | 30 of 30 (full) | 99 of 100 (1 free) |
| de-DE | 24 of 30 (6 free) | 23 of 30 (7 free) | 95 of 100 (5 free) |

Where the slack stayed empty, it stayed empty on purpose. Each case is explained
under its language: the words that would fit were duplicates of a word we already
index, or words nobody searches. An empty character does not hurt; a filler word
uses a slot that a real word could have had.

## English (en-US) — ranks for "cozy puzzle"

Name: `Cozy Puzzle: Little Lines`. Subtitle: `Relaxing, no ads, offline`.

**cozy puzzle** (our phrase) — 9 results, 3 with no ratings, 5 under 1,000:
1. A Little to the Left 6,130
2. Satiszone: Perfect ASMR Tidy 49,955
3. Art of Fauna: Cozy Puzzles 5,943
4. Pip's Way Home: Cozy Puzzle 0
5. Yarn Connect: Cozy Puzzle 261
6. SukunTiles - Cozy Puzzle 0
7. RiddleWick: Cozy Puzzle Games 0
8. Satisgame 21,647
9. Cozy Match: Find & Triple 98

**relaxing puzzle** — 10 results, none with 0, 3 under 1,000:
1. Relax Jigsaw Puzzle for Adults 12,450
2. Help Me: Tricky Puzzle Story 357
3. Slices: Relax Puzzle Game 320,489
4. Infinity Loop: Relaxing Puzzle 658
5. Hex: Anxiety Relief 11,235
6. Tile Garden: Relaxing Puzzle 90,780
7. Zen Match 255,444
8. Car Carrier 3,860
9. Zen Garden 8
10. Water Sort Puzzle 324,133

**calm puzzle** — 10 results, 2 with 0, 4 under 1,000:
1. Word Oasis: Calm Puzzle Game 176,797
2. Unhurried: Calm Puzzle Games 0
3. Hex 11,235
4. Ottermouth: Calm Puzzle Games 0
5. Water Sort Puzzle 324,133
6. Satisgame 21,647
7. SortPuz 47,740
8. Untangle: Calm Puzzles 1
9. Mindless Jigsaw: Calm Puzzles 12
10. Satiszone 49,955

**offline puzzle** — 9 results, none with 0, 3 under 1,000:
1. Jigsaw Puzzles for Adults HD 838,200
2. Offline Games - No Wifi 392,375
3. Puzzledom 134,401
4. Sudoku 318,456
5. Brain Puzzle: Offline Games 153
6. Offline Puzzle Games - PGQ 202
7. Offline Puzzle Games Jigsaw 1
8. Block! Hexa Puzzle 42,643
9. Offline Games: No WiFi - FunOn 101,024

**Verdict.** "cozy puzzle" is demand with weak competition: three apps with no
ratings and two more under 300 sit in its top ten, and the apps there are the same
kind of game we are. "relaxing puzzle" and "offline puzzle" are demand we cannot
win: 320,000-rating apps at the top, and offline is held by bundle apps with
hundreds of thousands of ratings. "calm puzzle" is the middle case: a 176,000-rating
word game leads it, but four entries under 1,000 say the tail is open.

**What changed.** The subtitle was `Relaxing puzzle, no ads`, which spent a slot on
"puzzle" a second time (the name already has it) and left the offline promise
unindexed. It is now `Relaxing, no ads, offline`: same promise, one duplicate
removed, offline added where it ranks. Keywords lost "offline" for the same reason
and gained "zen" and "quiet", two words people use for this kind of game.

**What I left.** The name. It is the live listing's name and the phrase it carries
is the one the evidence supports.

## Arabic (ar-SA) — ranks for "ألغاز هادئة"

Name: `ألغاز هادئة: خطوط صغيرة`. Subtitle: `بدون إعلانات ولا نت`.

**ألغاز هادئة** (our phrase) — 10 results, 2 with no ratings, all 10 under 1,000:
1. Tangram Puzzle: Shape Logic 1
2. Puzzle Retreat: Zen Logic Game 4
3. Jigsaw Puzzles: No Ads 0
4. Photo Puzzle: Jigsaw & Slide 280
5. Sudoku – A Voyage of Puzzles 6
6. Bind: Connect the Dots Puzzle 0
7. Lantern Garden: Games world 3
8. Jigsaw Puzzle World Tour 23
9. Plumber: Pipe & Water Puzzle 2
10. Jigsaw Puzzles・Puzzle Breeze 4

**ألغاز بدون نت** — 10 results, 1 with 0, 4 under 1,000:
1. Offline Games: No WiFi - FunOn 18,793
2. الغاز عربية 6,155
3. Taut: Offline Line Puzzle 5
4. BlockPuz 7,832
5. 1000 Offline Games 5
6. Arabic Sudoku: Offline Puzzles 0
7. Mini Games: 1000 Offline 58
8. Define・Finding the Difference 9,008
9. Cat Escape 16,498
10. العاب ذكاء : الغاز الذكاء 6,009

**ألغاز منطق** — 10 results, 3 with 0, 7 under 1,000:
1. That's My Seat - Logic Puzzle 2,218
2. Brain Games: Logic Puzzles 509
3. Easy Game - Brain Puzzle 7,390
4. Bunnydoku 3
5. Number Match 14,429
6. Maze Madness 797
7. Don't Solve This 0
8. Arrows Puzzle 263
9. Floe: Logic Puzzle Games 0
10. Petsdoku 0

**لعبة استرخاء** — 10 results, 6 with 0, 8 under 1,000:
1. Mini Relaxing Game - pop it 28,196
2. Clean Planets: Cozy Idle 2
3. ASMR Cleaning 0
4. Color Magic 1
5. Antistress ASMR 0
6. Arrow Out 0
7. Relaxing Antistress popit 0
8. Happy Color 144,133
9. Untangle Rope Puzzle 0
10. Gentle Antistress ASMR 0

**Verdict.** Arabic is the one place where the weakest shelf is also the least
proven. "ألغاز هادئة" has no competitor worth the name: every app in its top ten is
under 300 ratings and none is Arabic-named. That is an opening, but it is also the
signature of a phrase nobody targets, so I am not claiming it has traffic. What the
numbers do show is that "ألغاز بدون نت" is where the demand is (18,793 and 6,155 at
the top, Arabic-named apps throughout), and that it is reachable at the tail: four
of its ten are under 1,000. "ألغاز منطق" is mid-weight and owned by English-branded
logic games; "لعبة استرخاء" is pop-it toys and ASMR, the wrong shelf entirely.

**What changed.** The subtitle was `بدون إعلانات وبدون انترنت`, which used "بدون"
twice in nineteen characters and, worse, said "internet" where Arabic speakers type
"نت". It is now `بدون إعلانات ولا نت`: one "بدون", and the word people actually type.
"انترنت" moved to keywords so both spellings are covered. Keywords also swapped
"رسم" (drawing, which pulls in drawing-app searchers who want a brush) for "ذكاء",
the word behind "العاب ذكاء", the 6,009-rating app that ranks for our offline phrase.
"ترميم" went, to stay inside the byte limit.

**What I left.** The name. It carries the phrase and it matches the name the app
shows. Eleven characters of subtitle are unused: the words that would fit were
either already in the name or would have cost the "بدون" that the offline query
needs, and a clunky sentence converts worse than a short one.

**The byte ceiling.** Arabic keywords are 51 characters but 95 bytes, and Apple's
help says 100 bytes. That is why this field looks empty next to the others: it is
not empty, it is full. The character count is not the constraint here.

## Spanish (es-ES) — ranks for "puzle relajante"

Name: `Puzle relajante: Little Lines`. Subtitle: `Sin anuncios ni internet`.

**puzle relajante** (our phrase) — 10 results, none with 0, 5 under 1,000:
1. Puzzle de Palabras Relajante 2,898
2. Zen Word - Puzzle relajante 9,649
3. Block Jam 3D 1,277
4. Word Tiles 2,211
5. Bloques de Madera: Mind Wood 1,132
6. Sand Loop: Ordenar Arena 440
7. Connect Tracks: Puzle Lógico 95
8. Simetría: Relajante ASMR 695
9. Jelly Busters 200
10. Tidy Puzzle: Perfect Satisfy 41

**puzles relajantes** — 10 results, 1 with 0, 5 under 1,000:
1. Tile Park: Puzles relajantes 572
2. Puzles - Juego de puzle 51,915
3. Art Puzzle 9,076
4. Rompecabezas: Juego de Puzzle 4,159
5. Puzzle de Palabras Relajante 2,898
6. Word Lanes 2,266
7. Puzles relajantes y acogedores 0
8. Laberinto 47
9. Connect Tracks 95
10. Rompecabezas relajantes 1

**puzle sin anuncios** — 10 results, 3 with 0, 8 under 1,000:
1. Juegos sin Internet : sin wifi 17,368
2. Sudoku Clásico - Sin Anuncios 316
3. Puzles: Sin Anuncios 3
4. Aguará - Puzles sin anuncios 2
5. Sudoku - Sin Anuncios 129
6. Tessera 0
7. Sudoku Offline: Sin Anuncios 0
8. Juegos Sin Internet - FunOn 2,029
9. Ordenar Agua 0
10. Sudoku Zen 2

**juego de lógica** — 10 results, none with 0, 3 under 1,000:
1. Easy Game 10,691
2. Paper Fold 2,958
3. Number Match 18,748
4. Cross Logic 736
5. Rompecabezas 4,159
6. Impulse 31,680
7. Playdoku 3,479
8. Escape Time 5,672
9. Sudoku - Juego de logica 355
10. REBALL 25

**Verdict.** "puzle relajante" is the best balance of the four: the leader has
9,649 ratings, five of ten are under 1,000, and the shelf is word and sort puzzles
rather than 300,000-rating giants. "puzles relajantes" is the same shelf with a
51,915-rating jigsaw at number two, so the singular is the better slot. "puzle sin
anuncios" looks weak but is weak for the wrong reason: three apps with no ratings
mean nobody targets it, and the only app with real weight is an offline bundle.
"juego de lógica" is demand, but it belongs to brain-training apps (Impulse 31,680)
and we would be a stranger on that shelf.

**What changed.** The subtitle was `Sin anuncios, sin internet`, which said "sin"
twice. It is now `Sin anuncios ni internet`: same promise, one wasted word gone.
Keywords dropped "relajacion", which is the same word as the "relajante" already in
the name, and gained "puzles" (the plural is what people type as often as the
singular) and "zen".

**What I left.** The name and the six free characters in the subtitle. Adding "wifi"
would need 32 characters, and the only other candidate was a second "sin".

## French (fr-FR) — ranks for "casse-tête zen"

Name: `Casse-tête zen : Little Lines`. Subtitle: `Jeu relaxant, sans pub ni wifi`.

**casse-tête zen** (our phrase) — 10 results, none with 0, 5 under 1,000:
1. 3 Tiles 6,261
2. Maze Madness 2,665
3. Puzzle Retreat: Casse-tête zen 24
4. Puzzle Jigsaw 2,215
5. Match Junk 911
6. Tile Garden 2,590
7. Puzzle Blocs Bois 1,787
8. Unknit 1
9. Jigsaw Journey 98
10. Nodelight: Casse-tête Zen 1

**casse-tête relaxant** — 9 results, none with 0, none under 1,000:
1. CASSE-TÊTE RELAXANT: Jeu de Mot 29,722
2. Flow Legends 5,112
3. Tile Garden 2,590
4. Cardscapes 1,561
5. Blockin' Color 1,560
6. Puzzles - Jeux de puzzle 136,795
7. Block Blitz 2,280
8. Redirect It 2,193
9. Mahjong Triple 1,391

**jeu relaxant** — 10 results, none with 0, 1 under 1,000:
1. Satisgame 3,350
2. Mini jeu relaxant - pop it 5,880
3. Pixel Art 157,974
4. Décoration de chambre 1,639
5. Mots Mêlés 35,014
6. Forest Island 959
7. Énergie 1,001
8. Couleur de tri de l'eau 2,351
9. Salon de manucure 15,459
10. Easy Game 40,675

**puzzle hors ligne** — 10 results, none with 0, 2 under 1,000:
1. Mots Mêlés 12,618
2. Jeux Sans WiFi - Offline FunOn 12,472
3. Puzzle Jigsaw 2,215
4. Jigsaw Puzzle Pour Adulte 488
5. Puzzle relaxant pour adultes 20
6. Arrows – Puzzle Escape 28,911
7. Water Sort Puzzle 25,754
8. 2048 8,864
9. Solitaire 14,180
10. Sudoku 58,835

**Verdict.** "casse-tête zen" is the one to keep: 6,261 at the top, five of ten
under 1,000, and two apps (24 and 1 ratings) sitting at numbers three and ten, which
means the exact phrase is available. "casse-tête relaxant" is demand we cannot win:
nothing in its top ten is under 1,000 and a 136,795-rating app sits in it. "jeu
relaxant" is a colouring and word-game shelf. "puzzle hors ligne" is offline games
in general, not our genre.

**What changed.** The subtitle was `Jeu relaxant, sans wifi`, which left seven
characters unused. It is now `Jeu relaxant, sans pub ni wifi`: the same length the
field allows, and "pub" is a word French shoppers type. Keywords dropped "zen" and
"relaxation" — both already in the name and subtitle — and gained "enfants",
"jardin" and "cozy".

**What I left.** The name, and the French space before the colon in it, which is
correct French typography.

## German (de-DE) — now ranks for "Logikspiel", not "Rätsel offline"

Name: `Logikspiel: Little Lines`. Subtitle: `Entspannen ohne Werbung`.

This is the one language where the phrase changed. The old name carried "Rätsel
offline", and the evidence says we cannot win that:

**Rätsel offline** (the old phrase) — 10 results, none with 0, **none under 1,000**:
1. Offline Spiele - Ohne internet 13,083
2. Brain Test: Knifflige Rätsel 98,725
3. Arrows – Puzzle Escape 30,676
4. 4 Bilder 1 Wort 131,107
5. Kreuzworträtsel Pur 6,915
6. Words of Wonders 7,945
7. Zen Word - Relaxende Rätsel 9,768
8. Brainilis - Offline-Denkspiele 1,797
9. Word Spells 1,403
10. Schach 115,395

**Rätsel ohne Internet** — 10 results, none with 0, none under 1,000:
1. Brain Test 98,725
2. Offline Spiele 13,083
3. Sudoku.com 241,954
4. Wordscapes 6,258
5. Block Blast! 209,946
6. Jigsaw Puzzles 108,043
7. Numpuz 6,508
8. 3 Tiles 6,109
9. Amaze GO! 17,940
10. Word Spells 1,403

**Logikspiel** (the new phrase) — 10 results, none with 0, 8 under 1,000:
1. Brainova: IQ-Test 146
2. Sudoku-Klassisches Logikspiel 4,114
3. Paper Fold: Logikspiel 7,266
4. Save Balls 880
5. Alchemie 5
6. Tricky Castle 368
7. Crowns Logikspiel 206
8. Cube Way Out 343
9. Sudoku Werkstatt 410
10. Color Oil 3

**Logikrätsel** — 10 results, none with 0, 1 under 1,000:
1. Brain Test 98,737
2. Mathe-Rätsel 2,458
3. Logicals 2,004
4. Gehirnjogging 40,667
5. That's My Seat 2,601
6. Connect Tracks 291
7. Logik-Spiele Detektiv 6,184
8. Number Sums 5,990
9. Art Puzzle 22,985
10. 4 Bilder 1 Wort 131,110

**ruhiges Rätsel** — 9 results, 2 with 0, 8 under 1,000:
1. Queenkan 0
2. Snake Escape 10,640
3. Sudoku – Das Zahlenrätsel 1
4. RiddleWick: Ruhige Rätsel 0
5. Knick 8
6. ReSort 1
7. Pro Sudoku 4
8. Geist & Ich 1
9. Stelline 1

**Rätsel zum Entspannen** — 10 results, 5 with 0, 9 under 1,000:
1. Angry Birds Dream Blast 13,132
2. Word Pave 0
3. Unendlicher Minesweeper 276
4. Slowdoku 0
5. Squarelets 7
6. Dogudoku 0
7. Mahjong Solitaire für Senioren 3
8. Arukone 0
9. MURMELBLICK 3
10. FulFill 0

**Verdict.** "Rätsel offline" and "Rätsel ohne Internet" are both demand we cannot
win: every app in both top tens is past 1,000 ratings, with Brain Test at 98,725,
Sudoku.com at 241,954 and Schach at 115,395. "Logikrätsel" is the same story.
"Logikspiel" is demand with weak competition: a 7,266-rating app at three, eight of
ten under 1,000, and a genuine logic shelf rather than a brain-test shelf.
"ruhiges Rätsel" and "Rätsel zum Entspannen" are the trap at the other end: nine of
ten under 1,000, five with no ratings at all. Nobody targets them, so I do not
believe they are searched, and I did not build the name on them.

**What changed.** The name. "Rätsel offline" was a phrase we could not rank for, and
it also put the word we could not win ("Rätsel", against Brain Test and 4 Bilder 1
Wort) in the strongest slot. "Logikspiel" is accurate — this game is logic puzzles —
and it is the only German phrase in the set that has both demand and room. The
description's first line now says Logikspiel too, so the store text and the title
agree.

Keywords changed with it: "rätselspiel" (a compound of "Rätsel", and we no longer
get "Rätsel" from the name) went, and "rätsel", "offline", "internet" and
"zeitdruck" came in. Offline and internet matter because giving up "Rätsel offline"
in the name costs us those words; "zeitdruck" is how German shoppers say no timers.
"geschichte" and "ruhe" were the weakest of the old list and made room.

**What I left.** The subtitle `Entspannen ohne Werbung`, and seven characters
unused in it. German has no word that earns those seven: "offline" and "Zeitdruck"
both need more, and shortening what is there would cost "Werbung", which is the
stronger promise.

## Cross-field duplicate audit

Checked by script: no keyword in any of the five locales repeats a word from that
locale's name or subtitle, and no field repeats a word inside itself. What that
removed this pass:

- en-US: "puzzle" from the subtitle (name has it), "offline" from keywords (moved
  to the subtitle).
- ar-SA: the second "بدون" from the subtitle; "ترميم" from keywords for the byte
  ceiling; "رسم" for "ذكاء".
- es-ES: "relajacion" (same word as "relajante" in the name), replaced by "puzles"
  and "zen"; the second "sin" from the subtitle.
- fr-FR: "zen" and "relaxation" from keywords, both already in the name and
  subtitle; replaced by "enfants", "jardin", "cozy".
- de-DE: "rätselspiel" from keywords, a compound of "Rätsel"; "rätsel" itself now
  lives there because the name no longer carries it.

## Claims

Every description still says five languages, no ads, no in-app purchases and
offline play. Nothing was added about awards, ratings, player numbers or being the
best at anything. The five-language line matches `data/i18n/locales.json` and the
`CFBundleLocalizations` list in f302f46; purchases were confirmed off before the
first pass landed. No description text changed this pass except the German opening
line, which now names Logikspiel so the description matches the title.

## Open items

- **Privacy policy URL** is still needed for both stores, and only Ali has it.
- **Play listing does not exist yet**: `play.google.com/store/apps/details?id=com.littleline.game`
  returns Not Found. The copy is ready; the console entry, content rating and
  data-safety form come first.
- **Screenshots stay English**, per the decision already taken. Nothing here asks
  for new ones.
- **The metadata workflow** is manual-only, dry run by default, pinned to 1.1.0, and
  reads its languages from the manifest. Nothing was dispatched.
