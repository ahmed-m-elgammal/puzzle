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
حديقة تعود للحياة، بلا إعلانات
```
30 characters / 56 bytes (limit 30).

### Promotional text [170]
```
دفتر رسم مليء بألغاز لطيفة، مرسوم باليد. رتّب وحلّ وأعد الحياة إلى حديقة ومكتبة وسوق، صفحة بعد صفحة. بلا إعلانات ولا مشتريات ولا مؤقتات. تعمل دون إنترنت.
```
153 characters / 276 bytes (limit 170).

### Keywords [100]
Safe version, fits 100 bytes:
```
نونوجرام,كلمات,منطق,ترتيب,دمج,ذكاء,تفكير,استرخاء,رسم
```
52 characters / 96 bytes (limit 100).

Long version, fits 100 characters but not 100 bytes:
```
نونوجرام,كلمات,منطق,ترتيب,دمج,ذكاء,تفكير,استرخاء,رسم,عقل,تركيز,أطفال,بدون,انترنت,أوفلاين,حروف,صور
```
97 characters / 178 bytes (limit 100).

No spaces after commas. Words already in the name and subtitle (خطوط، صغيرة، ألغاز، هادئة، حديقة، تعود، للحياة، إعلانات) are left out on purpose, since Apple indexes those already.

### Description [4000]
2353 characters / 4231 bytes (limit 4000).
```
تُرك هذا الدفتر دون أن يكتمل. رتّب الأشياء الضائعة، واصنع منها ما تحتاجه الأماكن، وأعد إلى كل صفحة حياتها.

«خطوط صغيرة» دفتر ألغاز هادئ مرسوم بالحبر وأقلام التلوين. كل لغز تنهيه يمنحك مواد. احملها إلى طاولة العمل، وادمجها لتصنع ما ينقص المكان، وشاهد حديقة ومكتبة وسوقاً تمتلئ بالحياة من جديد، خطاً بعد خط.

ستة عشر نوعاً من الألغاز
لا تطلب منك صفحتان الشيء نفسه:
- الترتيب: ضع الأغراض الضائعة في الأدراج التي تنتمي إليها
- مسارات الري: أوصل الماء إلى كل نبتة عطشى
- إصلاح الأدوات: حرّك القطع حتى تكتمل الأداة من جديد
- زراعة الأنماط: انسخ الرسم كما هو، أو معكوساً، أو مُداراً
- وصل الطرق: صِل بين الزهور بممرات حجرية صغيرة
- اعثر على المخبّأ: التقط الأشياء المختبئة من صفحة مزدحمة
- أجراس الريح: استمع ثم أعد النغمة بنفسك
- صورة بالأرقام (نونوجرام): املأ المربعات حتى يظهر أحد سكان الدفتر
- حديقة الكلمات: كوّن كلمات عربية من حلقة من الحروف
- سلة الدمج: اجمع القطع المتشابهة حتى تبني ما طُلب منك
- درب الكرمة، وصفوف البذور، وترتيب الرف، والصفحة الممزقة، والميزان العادل، والباقي بالتمام

لا شيء هنا بمؤقّت. لا أرواح ولا طاقة تنفد. وحين تعاند صفحة، يبدأ تلميح بالتوهج من تلقاء نفسه، وتحتفظ النجوم الصغيرة بنتيجتك دون أن توقفك أبداً.

مكان يعود إلى الحياة
كل مكان ترمّمه يغيّر الرسم. ينفتح ممر، ويُغلق سقف البيت الزجاجي، وينتصب عمود إنارة فيبدأ الزقاق بالتوهج. ويلاحظ السكان ذلك: يكتبون لك رسائل، ويتذكرون ما أصلحته، ويطلبون خدمات صغيرة في الوقت الذي يناسبهم.

ثلاث صفحات لترميمها:
- الحديقة الهادئة: ستة أماكن، وثلاثة سكان، وبوابة عند آخر السياج
- مكتبة زقاق الفوانيس: رفوف ونافذة ومنضدة وركن للقراءة
- سوق الأزرار: خمسة أكشاك ومظلة وصناديق وأضواء

كيف تُلعب
1. حلّ لغزاً واجمع ما يمنحك: أكياس بذور، وحزم أغصان، وقصاصات ورق، وحبراً
2. ادمجها على طاولة العمل لتصير أصص زهور وألواحاً وأدوات ومقاعد
3. سلّمها إلى المكان المناسب وشاهد تلك الزاوية من الرسم تعود إلى الحياة

هدوء مقصود
- لا إعلانات، ولا مشتريات داخل التطبيق، ولا اشتراكات
- لا مؤقتات، ولا سلاسل أيام متتالية، ولا طاقة، ولا يُسحب منك شيء كسبته
- تعمل دون اتصال بالإنترنت. يبقى تقدّمك على جهازك ولا تحتاج إلى حساب
- لا تُجمع أي بيانات شخصية
- يمكنك خفض الموسيقى والصوت والاهتزاز والحركة أو إيقافها، وتتبع الحديقة ساعتك من الفجر إلى الليل

بالعربية والإنجليزية
العب بالعربية أو بالإنجليزية، بواجهة تُقرأ من اليمين إلى اليسار وخط عربي.

صنع «خطوط صغيرة» مطوّر واحد يحب الأشياء الصغيرة المرتبة. إن كنت تحب الألغاز البطيئة، والأدراج المرتبة، والصفحات التي تمتلئ شيئاً فشيئاً، فهذا الدفتر ترك لأجلك.
```

### What's New, first release (optional, version page)
301 characters / 540 bytes (limit 4000).
```
الإصدار الأول.

ستة عشر نوعاً من الألغاز، وثلاثة أماكن لترميمها، وحكاية تُروى بالرسائل.
- 111 لغزاً صُنع يدوياً، من ترتيب الأدراج إلى الصورة بالأرقام
- طاولة عمل تحوّل ما تجده إلى ما ينقص كل مكان
- العربية والإنجليزية، بواجهة من اليمين إلى اليسار
- بلا إعلانات ولا مشتريات ولا مؤقتات، وتعمل دون إنترنت
```
Note: Apple says What's New is not available on a first version. Keep this for the first update.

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
- "ترك لأجلك" in the last line reads as a literary register. If it feels stiff, use "هذا الدفتر ينتظرك".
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
