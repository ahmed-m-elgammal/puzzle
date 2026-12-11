# App Store Connect fields (ar)

Ready to paste. Character counts are the App Store limits in brackets. Counts were computed by script on the exact text. Pair of `en-US.md`; paste into the Arabic localization. Apple source pages are listed at the end.

## What Apple's documentation says (checked today)
- Arabic is an available App Store localization (language "Arabic", locale ar). Source: App Store localizations reference.
- Name: 2 to 30 characters. Subtitle: up to 30. Promotional text: up to 170. Description: up to 4000 (plain text, no HTML). What's New: up to 4000. Source: App information and Platform version information references.
- **Keywords: Apple's page says "up to 100 bytes", not characters.** Arabic letters are 2 bytes each in UTF-8, so a strict reading gives about 50 Arabic characters including commas. App Store Connect's own counter has historically counted characters, but I could not verify that from Apple's text. So two versions are given below. Try the long one first; if App Store Connect rejects it, use the safe one.
- Each keyword must be longer than two characters. Do not repeat words from the app name. Competitor app names are not allowed.
- Adding a localization: it copies the primary language's screenshots and other properties, but not description or keywords. Name and privacy policy URL are added on the App Information page.
- Arabic users see the Arabic text if their device language is Arabic. It is also shown in countries where Arabic is a supported store language and English is not the default. Egypt, Saudi Arabia and the others list Arabic as an additional language, with English (U.K.) as the default, so Arabic-set devices get the Arabic listing there.

## Fields

### App name [30]
```
خطوط صغيرة: ألغاز هادئة
```
23 characters / 42 bytes (limit 30). This is the game's own Arabic title (game.name_ar = خطوط صغيرة) plus a descriptor. Name is per-localization in App Information. If the English name changes (it is still open), change the descriptor, not the title.

### Subtitle [30]
```
حديقة ترجع للحياة، بلا إعلانات
```
30 characters / 56 bytes (limit 30).

### Promotional text [170]
```
دفتر رسم بالحبر وأقلام التلوين. فيه ألغاز صغيرة، ومكان ينتظر من يعيده إلى الحياة: حديقة، ثم مكتبة، ثم سوق. بلا إعلانات، بلا مشتريات، بلا مؤقتات. ويعمل دون إنترنت.
```
162 characters / 292 bytes (limit 170).

### Keywords [100]
Safe version, fits 100 bytes:
```
نونوجرام,كلمات,منطق,ترتيب,ذكاء,تفكير,استرخاء,رسم,هدوء
```
53 characters / 98 bytes (limit 100).

Long version, fits 100 characters but not 100 bytes:
```
نونوجرام,كلمات,منطق,ترتيب,ذكاء,تفكير,استرخاء,رسم,هدوء,عقل,تركيز,أطفال,بدون,انترنت,حروف,صور
```
90 characters / 165 bytes (limit 100).

No spaces after commas. Words already in the name and subtitle (خطوط، صغيرة، ألغاز، هادئة، حديقة، تعود، للحياة، إعلانات) are left out on purpose, since Apple indexes those already.

### Description [4000]
1670 characters / 3006 bytes (limit 4000).
```
دفتر رسم تُرك ناقصاً.

صفحاته مرسومة بالحبر وأقلام التلوين، لكنها لم تكتمل. رتّب الأشياء الضائعة في أدراجها، واحمل ما تجمعه إلى طاولة العمل، واصنع منه ما ينقص المكان، فيعود الرسم إلى الحياة خطاً بعد خط: حديقة، ثم مكتبة في زقاق، ثم سوق.

ستة عشر نوعاً من الألغاز، لا يتشابه منها اثنان:
- ترتيب الأدراج: ضع كل غرض في درجه
- مسارات الماء: أوصل الماء إلى كل نبتة عطشى
- إصلاح الأدوات: حرّك القطع حتى تكتمل
- زراعة الأنماط: انسخ الرسم، أو اعكسه، أو أدره
- وصل الطرق، واعثر على المخبّأ، وأجراس الريح، وصورة بالأرقام، وحديقة الكلمات، وسلة الدمج، ودرب الكرمة، وصفوف البذور، وترتيب الرف، والصفحة الممزقة، والميزان العادل، والباقي بالتمام

لا شيء هنا بمؤقت، ولا أرواح تُفقد، ولا طاقة تنفد. وحين تعاند صفحة، يبدأ تلميح بالتوهج من تلقاء نفسه، وتحفظ النجوم الصغيرة نتيجتك من دون أن توقفك.

ومع كل مكان يعود، يتغيّر الرسم: يُفتح ممر، ويُغلق سقف بيت زجاجي، ويُرفع عمود نور. ويلاحظ السكان. يكتبون رسائل، ويتذكّرون ما أصلحته، ويطلبون طلبات صغيرة في وقتهم.

ثلاثة أماكن تنتظر:
- الحديقة الهادئة: ستة أركان، وثلاثة سكان، وبوابة في آخر السياج
- مكتبة زقاق الفوانيس: رفوف ونافذة ومنضدة وزاوية للقراءة
- سوق الأزرار: خمس بسطات، ومظلّة، وأقفاص، وأضواء

هادئ من أوله:
- بلا إعلانات، بلا مشتريات داخل التطبيق، بلا اشتراكات
- بلا مؤقتات، ولا سلاسل أيام، ولا شيء تكسبه يُسحب منك
- يعمل دون إنترنت. التقدّم يبقى على جهازك، ولا حاجة إلى حساب
- لا نجمع أي بيانات شخصية
- الموسيقى والصوت والاهتزاز والحركة كلها قابلة للتخفيض أو الإيقاف، والحديقة تتبع ساعة جهازك من الفجر إلى الليل

بلغتين: العب بالعربية أو بالإنجليزية، بتخطيط من اليمين إلى اليسار وخط عربي.

صنعه مطوّر واحد يحب الأشياء الصغيرة المرتبة. فإن كنت تحب الألغاز البطيئة والأدراج المرتبة والصفحات التي تمتلئ أمام عينيك، فهذا الدفتر تُرك لك.
```

### What's New, 1.1 (version page)
168 characters / 302 bytes (limit 4000).
```
صار للحديقة زر مشاركة: يرسل صورة لها إلى صديق.

وأُعيد بناء المجموعة والإنجازات: رفّ يمتلئ أمامك، وطابع أخضر لكل إنجاز تكسبه.

وألغاز كانت تتعطّل في منتصفها صارت تُكمل.
```
Note: Apple says What's New is not available on a first version, so this is written for the 1.1 update.

## Keyword evidence
I queried the App Store search API (itunes.apple.com/search) for Arabic terms in the Egypt and Saudi storefronts, 24 terms, top 10 results each. These are results, not search volumes. Apple publishes no volume data and I did not have a keyword-tool subscription, so volume is not verified.

What the results show:
- **ألغاز / لعبة ألغاز / ألغاز منطق**: crowded. Top results are Brain Test, كلمات كراش (96k to 376k ratings), ضربة معلم, الغاز عربية. A new app will not reach these through keywords. "ألغاز" is in the app name, so it is covered anyway.
- **نونوجرام**: the top results are all English-named apps (Nonogram.com, Nonogram Color, Nanogram), with small rating counts (20 to 7,756). No Arabic-named competitor. Best value in the list, and it matches a real puzzle in the game.
- **ترتيب**: results are sort and tidy games (Goods Puzzle, Fill the Fridge, Perfectly Organize) plus unrelated apps. The game's sorting puzzle fits. Worth a slot.
- **كلمات / ألغاز كلمات / كلمات متقاطعة / لعبة كلمات**: dominated by كلمات كراش, كلمة السر, متقاطعة كراش. Heavy. "كلمات" alone is worth one slot because the game has a real Arabic word puzzle (حديقة الكلمات), but do not expect top ranks.
- **لعبة هادئة / لعبة استرخاء / لعبة مريحة**: results are weak matches (pop-it toys, ASMR, English cozy apps). No strong Arabic cozy-puzzle app appears. That is the gap this game fits. "استرخاء" is in the keywords, "هادئة" is in the name.
- **ألعاب بدون إنترنت / ألغاز بدون انترنت**: results are mostly English-named apps (Offline Games: No WiFi, Jigsolitaire). Offline is a real promise of this game, so "بدون, انترنت" are in the long list. Searchers often type "بدون نت" too, which returned nothing usable.
- **دمج**: returns photo collage apps only. Poor for a game. Kept as a low-cost word since the merge puzzle is central, but it is the first one to drop if you need space.
- **ألعاب للأطفال**: results are toddler education apps, not a match for a puzzle sketchbook. Rated 4+ but not designed for toddlers. Included "أطفال" only in the long list, drop it if you prefer.
- Other terms I tried (رسم، حروف، لغز، تركيب، ترتيب الأشياء) were rate limited by Apple's API and returned nothing. I do not claim anything about them.

Choices: كلمات، نونوجرام، منطق، ترتيب، دمج، ذكاء، تفكير، استرخاء، رسم (safe list); the long list adds عقل، تركيز، أطفال، بدون، انترنت، أوفلاين، حروف، صور. Not used: transliterations of the English keywords (picross, doodle, sketch), since no Arabic searcher types them. Hamza spelling: I used انترنت without hamza because that is how people type it; I could not confirm how Apple normalises hamza, so I did not add both spellings.

## Voice
Same tone as the English: gentle, hand-drawn, quiet, no ads, no purchases, offline. I wrote it from the game's own Arabic strings (puzzle names, place names, "حديقة الكلمات", "طاولة العمل", "سلة الدمج") so the store text uses the words players see in the game. The puzzle names match ar.json exactly. Nothing was added that the English listing does not say. Changes from the English on purpose: the Arabic title has no "Cozy" because "هادئة" carries it; the English "coloured pencil" became "أقلام التلوين".

Features I did not claim: no Arabic Word garden extras, no dialects, no voice acting.

## Unverified notes and self-check of the Arabic
Checked by reading, not by a native review. I am confident of grammar and spelling. Things I could not verify, and a native reader should confirm:
- The last line now closes on "فهذا الدفتر تُرك لك". If it reads too literary, "فهذا الدفتر ينتظرك" is the plain alternative.
- The name uses a colon plus descriptor. Some Arabic listings prefer a dash. Both are accepted by Apple.
- "نونوجرام" is the common transliteration; the game itself says "صورة بالأرقام". Both appear in the description.
- ar.json uses "مارملاد" in one place and "مارماليد" in another (Marmalade). It is not in the store text, but it is a small inconsistency in the build worth fixing.
- Description uses Modern Standard Arabic, not Egyptian. The English version has no dialect and neither does this.
- I did not run machine-translation detectors. I checked by hand for word-for-word calques; "المس" for tap follows the game's own wording.

## App Store Connect steps and what changes outside the metadata
Screenshots stay English only, one set, per the user's decision. Arabic then reuses them: App Store Connect copies the primary language's screenshots to a new localization, so nothing to upload. The Arabic page will show English captions. That is allowed.

App Store Connect steps:
1. Apps, your app, App Information. Click the primary language menu, add Arabic (the + button). Enter the Arabic name and the privacy policy URL, Save.
2. Open the version page, choose Arabic in the language menu. Paste promotional text, description, keywords. Paste subtitle on the App Information page under Arabic. Save.
3. Support URL and marketing URL are required per localization; they default to the primary language's.
4. Categories, age rating (4+), App Privacy (Data Not Collected), accessibility labels and review notes are shared across languages. Do not fill them again.
5. Keep English (U.S.) as primary. Making Arabic the primary later requires approved Arabic screenshots, which the user chose not to make.

Does the build's supported-language list need to match? Apple says language of store metadata is separate from languages in Xcode, so there is no hard match requirement. But the Arabic description says the game is playable in Arabic with right-to-left layout, so the build must really ship Arabic. The game has 535 Arabic strings and a working RTL layout in the web build. For the iOS build, the Godot export must also include Arabic. I could not verify the iOS export preset's locale list beyond reading export_presets.cfg; check that Arabic is listed under the app's supported languages (Info.plist CFBundleLocalizations includes ar), so that the App Store shows Arabic as a supported language and iOS gives the app Arabic system strings. Please have the build agent confirm.

## Is a second Arabic variant worth it?
No. Apple offers one Arabic locale, so there is nothing to split by region. Gulf and Egyptian users get the same Arabic listing. The only reason to want one is more keyword space, and the English (U.S.) listing already covers users who search in English. Revisit after launch if App Analytics shows Arabic searches converting.

## Sources
- https://developer.apple.com/help/app-store-connect/reference/app-store-localizations/
- https://developer.apple.com/help/app-store-connect/reference/app-information/
- https://developer.apple.com/help/app-store-connect/reference/platform-version-information/
- https://developer.apple.com/help/app-store-connect/manage-app-information/localize-app-store-information/
- Search evidence: https://itunes.apple.com/search?term=...&country=eg|sa&entity=software (run today)
- Game strings: https://github.com/ahmed-m-elgammal/puzzle/blob/main/data/i18n/ar.json ; English listing: stores/metadata/en-US.md
