# Store listing notes: which phrase each language ranks for

Five App Store locales (en-US, ar-SA, es-ES, fr-FR, de-DE) and the matching Play
listing set. Each language is written for its own store, not translated from the
English.

Where the files live:

- `store/fastlane/metadata/<apple-locale>/` — App Store fields, same six files as
  the en-US and ar-SA set that was already on main (name, subtitle, keywords,
  promotional_text, description, release_notes).
- `store/play/<play-locale>/` — Play fields (title, short_description,
  full_description). Play uses different language codes, so the Arabic folder is
  `ar`, not `ar-SA`. The full description is the same text as the App Store
  description, so the two stores say the same thing. It sits outside
  `store/fastlane/metadata/` on purpose: the iOS workflow treats every folder in
  that directory as an App Store language and would reject an `android` one.

## How the phrases were picked

Two sources, both read on 11 December 2026:

1. **Apple search results per storefront** — `itunes.apple.com/search` for each
   candidate term in the storefront that serves that language (us, sa, eg, es, fr,
   de), top 10 results each. This shows what actually ranks for a phrase, and how
   crowded it is. Apple publishes no search volumes, so nothing here is a volume
   claim: it is result evidence.
2. **Google Play search** for the chosen phrase in each language, read in a
   browser the same day.

Rule applied to every language: the phrase with real demand and a reachable top
ten goes in the name, the second phrase goes in the subtitle, and the keyword
field holds only the words the name and subtitle do not already carry (Apple
indexes that field as a set, so repeated words are wasted space). The description
opens with the same phrase. English is the one exception to the ordering: its name
was already settled in the repo, and both orders contain "cozy puzzle" as one
unbroken phrase, so it keeps the order it has.

## English (en-US)

- Name: `Cozy Puzzle: Little Lines` — ranks for **cozy puzzle**
- Subtitle: `Relaxing puzzle, no ads` — carries **relaxing puzzle** and the no-ads
  promise

Evidence. "cozy puzzle" returns a small, beatable top ten: Art of Fauna: Cozy
Puzzles (5,942 ratings), A Little to the Left (6,130), Satiszone (49,951), then
Yarn Connect (261), Pip's Way Home (0) and SukunTiles (0) — indie cozy puzzles,
several with almost no ratings. "relaxing puzzle" is heavier (Slices, 320,486;
Tile Garden, 90,782), which is why it goes in the subtitle rather than the name.
"calm puzzle" is thin and already occupied by two zero-rating apps (Unhurried,
Ottermouth). "offline puzzle" and "puzzle no wifi" are owned by big offline-game
bundles (Jigsaw Puzzles for Adults HD 838,200; Offline Games 392,375), so offline
is a keyword, not a name phrase.

On Play, "cozy puzzle" returns Cozy Sort, Cozy Pack, Cozy Home Jigsaw, Cozy
Blocks, Yarn Connect, Tile Park, Catzle, Cozy Days — a crowded but coherent genre
shelf, so the phrase still means what we want it to mean there.

**The name order is left as the repo had it.** `stores/metadata/en-US.md` and the
fastlane `name.txt` that landed on main both say "Little Lines: Cozy Puzzle", so
that is what this set keeps. Worth knowing before anyone dispatches: the live
listing, published on 10 December 2026, reads "Cozy Puzzle: Little Lines"
(iTunes lookup for bundle id com.littleline.game: version 1.0.0, no ratings yet).
So the first metadata write is also a rename. There is no keyword cost either way,
because both orders contain "cozy puzzle" as one unbroken phrase, which makes this
Ali's brand call rather than an ASO one. If he prefers the live order, it is a
one-line change in `name.txt`.

## Arabic (ar-SA)

- Name: `ألغاز هادئة: خطوط صغيرة` — ranks for **ألغاز هادئة** (calm puzzles)
- Subtitle: `بدون إعلانات وبدون انترنت` — carries **بدون** / **انترنت**, how people
  actually type "no internet"

Evidence. "ألغاز هادئة" is the cleanest opening in the five languages: the Saudi
storefront returns no Arabic-named cozy game at all, just English-named logic and
jigsaw apps with tiny rating counts (Tangram Puzzle: Shape Logic 1, Puzzle
Retreat: Zen Logic Game 4, Sparestep 0, Jigsaw Puzzles: No Ads 0, Photo Puzzle
280). On Play the same query returns Flashback: الألغاز الصعبة, Nature Jigsaw,
Brain Puzzle and Brain Puzzle 2 — again no Arabic cozy puzzle. So the phrase is
uncontested in both stores and it is exactly what the game is.

The head term ألغاز is not worth chasing: it is already in the name, and the
results are كلمات كراش, ضربة معلم and الغاز عربية. "ألغاز بدون نت" is a real
searched phrase (Offline Games: No WiFi 18,793; الغاز عربية 6,155; on the Egyptian
storefront ضربة معلم 36,275), which is why بدون and انترنت sit in the subtitle
where they rank, and offline gets said in plain words rather than as a keyword.
"لعبة استرخاء" returns pop-it toys, ASMR and English idle games — the cozy gap is
real but that phrase describes a toy, not a puzzle.

Register: the Arabic is written for an Arabic store reader, in the simple warm
register Ali set for the game — short sentences, everyday words, singular
address ("رتّب", "خذها"), the same voice as `data/i18n/ar.json`. It is not a
translation of the English: the hook line is rebuilt, not carried across, and the
section headings are shorter than the English ones.

Name choice: what main staged was a transliteration, `ليتل لاينز: ألغاز هادئة`.
This set uses `ألغاز هادئة: خطوط صغيرة` instead, for two reasons. It leads with
the phrase Arabic shoppers actually type, and خطوط صغيرة is the game's own Arabic
title (`game.name_ar`), so the store name and the name the app shows are the same
name. `stores/metadata/ar.md` on main already chose خطوط صغيرة, so the two records
in the repo now agree. If the transliterated brand is wanted for cross-language
recognition, that is a name-only swap.

## Spanish (es-ES)

- Name: `Puzle relajante: Little Lines` — ranks for **puzle relajante**
- Subtitle: `Sin anuncios, sin internet`

Evidence. "puzle relajante" returns word games and small apps (Zen Word - Puzzle
relajante 9,649; Puzzle de Palabras Relajante 2,898; Sand Loop 440) rather than
giant studios, so a new cozy puzzle can sit in that top ten. "puzles relajantes"
(plural) is stronger for a big tile app (Tile Park: Puzles relajantes 572) and
then generic jigsaws (Puzles - Juego de puzle 51,915). "puzle acogedor" is nearly
empty — Otterwick 0, Koselig 0, "Puzles relajantes y acogedores" 0 — which means
low competition but also no traffic; it is in the description, not the name.
"puzle sin internet" and "puzle sin anuncios" are held by offline bundles (Juegos
sin Internet 17,368), so those words live in the subtitle and keywords. On Play,
"puzle relajante" returns Zen Word, Nature Jigsaw and Rompecabezas — same shape.

Spanish keyword field carries `puzzle` as well as `puzle` (the name has `puzle`):
Spanish speakers type both spellings and Apple treats them as different words.

The Spanish uses the game's own words — puzles, taller, Jardín Tranquilo, Libros
Callejón del Farol, Mercado Buttonbrook — from `data/i18n/es.json`.

## French (fr-FR)

- Name: `Casse-tête zen : Little Lines` — ranks for **casse-tête zen**
- Subtitle: `Jeu relaxant, sans wifi` — carries **jeu relaxant** and **sans wifi**

Evidence. "casse-tête zen" gives a moderate top ten with weak exact-phrase
matches (3 Tiles 6,261; Maze Madness 2,665; Puzzle Retreat: Casse-tête zen 24;
Puzzle Jigsaw 2,215), which is the shape a new app can climb. "casse-tête
relaxant" is owned by a single big word game (CASSE-TÊTE RELAXANT 29,722), and
"puzzle relaxant" by Tile Explorer (18,751) and Zen Word (18,999). "jeu relaxant"
returns Satisgame (3,350) and Pixel Art (157,974), so it is a live phrase, and
"sans wifi" is proven by Jeux sans Wifi (46,036) and Jeux Sans WiFi - Offline
FunOn (12,472) — French users search that exact wording for offline games. On
Play, "casse-tête zen" returns Zen Word, Words of Wonders: Zen, Jigsawscapes and
Easybrain's Puzzles, so the phrase sits on the shelf it should.

French keyword field also carries `puzzle` next to `casse-tête`: both are typed,
and Apple's own category name is Casse-tête.

French typography keeps the space before the colon in the name. That is correct
French and App Store Connect accepts it.

## German (de-DE)

- Name: `Rätsel offline: Little Lines` — ranks for **Rätsel offline**
- Subtitle: `Entspannen ohne Werbung` — carries **entspannen** and **ohne Werbung**

Evidence. German is the hard one: the head term Rätsel is owned by Brain Test
(98,725), 4 Bilder 1 Wort (131,107) and Kreuzworträtsel-Meister, so a new game
cannot rank there on its own. "Rätsel offline" and "Rätsel ohne Internet" both
return the offline bundles plus Brain Test and Sudoku — real demand, no cozy
puzzle holding the exact phrase, and offline is true of this game. "entspannendes
Spiel" returns pop-it and antistress toys, and "rätsel entspannen" returns Zen
Word - Relaxende Rätsel (9,768), so entspannen is the live word for this genre.
The cozy words are nearly empty on the App Store — "Wohlfühlspiel" returns two
apps with zero ratings, "gemütliches Spiel" returns Emberwood (1) and Comfy Girl
(56) — so gemütlich is a keyword, not the name. On Play, "Rätsel entspannen"
returns exactly one app (Zen Word - Relaxende Rätsel), which says the phrase has
demand with almost no inventory behind it.

German uses du throughout, matching `data/i18n/de.json` ("Tippe", "Versuch es").

## What each keyword field is doing

- en-US: nonogram, numbers, sort, word, letters, tidy, calm, sketch, doodle,
  offline, garden, story, kids, brain, logic — the mechanics that exist in the
  game, plus offline. `picross` was in the branch file and is dropped: it is
  Nintendo's trademark for the same mechanic, and "nonogram" is the generic term.
- ar-SA: نونوجرام, ترتيب, كلمات, منطق, رسم, استرخاء, أطفال, حكاية, دفتر, ترميم,
  ألوان, لغز, تركيز.
- es-ES: puzzle, logica, ordenar, calma, tranquilo, relajacion, nonograma, dibujo,
  offline, adultos, cuentos, letras.
- fr-FR: puzzle, detente, reflexion, logique, relaxation, zen, calme, nonogramme,
  offline, histoires, lettres, tri.
- de-DE: rätselspiel, logik, denksport, nonogramm, sortieren, gemütlich, zeichnen,
  kinder, geschichte, ruhe.

Accents are left off where people type without them (logica, detente, reflexion,
relajacion) and kept where the word needs them (gemütlich, rätselspiel). No
English keyword field has a space after a comma, which the workflow rejects.

## Promotional text

Promotional text is not indexed for search, so it does not carry the phrase. It is
the line that shows above the description, and the strongest thing available was
already there: the developer's own line, "My children drew these pages. I turned
them into puzzles, one line at a time.", which is live in English and staged in
Arabic. The three new languages carry the same line rather than a new one, so all
five stores say the same thing in the same voice. Nothing was invented here.

## Arabic keywords: a size risk worth knowing about

The Arabic field above is 76 characters but 140 bytes in UTF-8. Apple's help page
says keywords are "up to 100 bytes"; App Store Connect's counter has counted
characters. The workflow in `store/ios-metadata.yml` checks characters, so this
passes it. If App Store Connect rejects it at dispatch, the fallback that fits 100
bytes is:

```
نونوجرام,ترتيب,كلمات,منطق,رسم,استرخاء,أطفال,ترميم
```

(52 characters, 96 bytes.)

## Things this set does not decide, and one claim to check

- **Privacy policy URL** is still needed for the App Store listing (it is set per
  app, not per language) and for the Play listing. Only Ali can supply it.
- **Support and marketing URLs** for the new localizations default to the primary
  language's. Fine to leave, worth a look before submitting.
- **Play listing** does not exist yet: `play.google.com/store/apps/details?id=com.littleline.game`
  returns "Not Found". The Play set here is ready to paste, but the Play console
  entry, content rating and data-safety form come before it can be used.
- **"No in-app purchases"** is repeated in all five descriptions because it is
  already in the live English listing. `data/purchases_config.template.json` exists
  in the repo, so this is worth confirming before the text is dispatched.
- **Five languages** is claimed in every description and in the 1.1 release notes.
  That matches `data/i18n/locales.json` and the `CFBundleLocalizations` list added
  in f302f46 (en, ar, es, fr, de). If the 1.1 build ships fewer, the descriptions
  need the list trimmed first.
- **Screenshots stay English only**, per Ali's decision. Nothing here asks for new
  ones, and the descriptions do not promise localized screenshots.
- **The workflow is now installed** (`.github/workflows/ios-metadata.yml`, from
  45873b8 and a136452). It reads its languages from `data/i18n/locales.json` and
  maps en/ar/es/fr/de to en-US/ar-SA/es-ES/fr-FR/de-DE, refuses a metadata folder
  for a language the game does not speak, and in write mode refuses to run while
  any spoken language has no copy. These five folders are exactly the set it
  expects, and all five pass its name, subtitle, keywords and no-space-after-comma
  checks. It is still manual-only, dry run by default, and pinned to version
  1.1.0.
