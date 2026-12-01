# Strings added after the first dictionaries. Merged in gen_i18n.py before the parity check.
EXTRA_EN = {"settings.music_vol": "Music volume", "settings.sfx_vol": "Effects volume", "game.name_en": "Little Lines", "game.name_ar": "خطوط صغيرة"}
EXTRA_AR = {"settings.music_vol": "مستوى الموسيقى", "settings.sfx_vol": "مستوى المؤثرات", "game.name_en": "Little Lines", "game.name_ar": "خطوط صغيرة"}
EXTRA_EN.update({
 "job.nonogram.title": "Picture by numbers {n}", "job.nonogram.btn": "Picture by numbers {done}/{total}",
 "job.nono.status": "{n} of {total} filled right", "job.nono.fill": "Fill", "job.nono.cross": "Cross",
 "job.nono.reveal": "It's {name}!", "job.nono.hint_wrong": "The glowing square is filled by mistake. Tap it to clear it.",
 "job.nono.hint_row": "The glowing row still has a square to fill. Check its numbers.", "job.nono.hint_cell": "Fill the glowing square.",
 "hint.nono_first": "The numbers tell how many squares in a row to fill. Tap or drag to fill, and use Cross for squares you are sure are empty.",
 "hint.nono_plain": "Match each row and column to its numbers. A picture hides inside.",
})
EXTRA_AR.update({
 "job.nonogram.title": "صورة بالأرقام {n}", "job.nonogram.btn": "صورة بالأرقام {done}/{total}",
 "job.nono.status": "ملأت {n} من {total} بشكل صحيح", "job.nono.fill": "املأ", "job.nono.cross": "علامة ×",
 "job.nono.reveal": "إنه {name}!", "job.nono.hint_wrong": "المربع المتوهج مملوء بالخطأ. المسه لتمسحه.",
 "job.nono.hint_row": "في الصف المتوهج مربع لم يُملأ بعد. انظر إلى أرقامه.", "job.nono.hint_cell": "املأ المربع المتوهج.",
 "hint.nono_first": "الأرقام تخبرك كم مربعاً متتالياً تملأ. المس أو اسحب لتملأ، واستعمل العلامة للمربعات التي تتأكد أنها فارغة.",
 "hint.nono_plain": "طابق كل صف وعمود مع أرقامه، فثمة صورة مخبأة هنا.",
})
EXTRA_EN.update({
 "job.merge_board.title": "Merge basket {n}", "job.merge_board.btn": "Merge basket {done}/{total}",
 "job.merge.status": "Made {n} of {total}", "job.merge.new": "New discovery: {name}!",
 "job.merge.hint_pair": "The two glowing pieces can merge.", "job.merge.hint_deal": "The basket still has pieces to place.",
 "reject.merge_mismatch": "Only two matching pieces merge.", "reject.merge_max": "That piece is already its best.",
 "reject.merge_full": "No room. Merge a pair to free a cell.",
 "hint.merge_first": "Tap the basket to place a piece. Drag two matching pieces together to grow them into something new.",
 "hint.merge_plain": "Grow the pieces the goal asks for. Two matching pieces merge into the next one.",
})
EXTRA_AR.update({
 "job.merge_board.title": "سلة الدمج {n}", "job.merge_board.btn": "سلة الدمج {done}/{total}",
 "job.merge.status": "صنعت {n} من {total}", "job.merge.new": "اكتشاف جديد: {name}!",
 "job.merge.hint_pair": "القطعتان المتوهجتان يمكن دمجهما.", "job.merge.hint_deal": "السلة ما زالت تحمل قطعاً لتضعها.",
 "reject.merge_mismatch": "قطعتان متطابقتان فقط تندمجان.", "reject.merge_max": "هذه القطعة بلغت أفضل صورها.",
 "reject.merge_full": "لا مكان فارغ. ادمج زوجاً ليفسح مكاناً.",
 "hint.merge_first": "المس السلة لتضع قطعة. اسحب قطعتين متطابقتين معاً لتنموا بهما شيئاً جديداً.",
 "hint.merge_plain": "نمّ القطع التي يطلبها الهدف. كل قطعتين متطابقتين تندمجان في القطعة التالية.",
})
EXTRA_EN.update({
 "job.word_garden.title": "Word garden {n}", "job.word_garden.btn": "Word garden {done}/{total}",
 "job.word.status": "Found {n} of {total}", "job.word.check": "Check", "job.word.clear": "Clear", "job.word.shuffle": "Shuffle",
 "job.word.found": "Lovely!", "job.word.bonus": "A bonus word!", "job.word.again": "Already found", "job.word.short": "Words need three letters",
 "job.word.bonus_count": "Bonus words: {n}",
 "job.word.hint_slot": "The glowing word is still hiding. Its boxes show how many letters.", "job.word.hint_letter": "The first letter is shown, and its tile glows.",
 "reject.word_miss": "Not one of this garden's words. Try another.",
 "hint.word_first": "Tap the letters in order to spell the garden words, then press Check. You can also drag across the letters.",
 "hint.word_plain": "Spell each garden word from the letters. Bonus words are welcome too.",
})
EXTRA_AR.update({
 "job.word_garden.title": "حديقة الكلمات {n}", "job.word_garden.btn": "حديقة الكلمات {done}/{total}",
 "job.word.status": "وجدت {n} من {total}", "job.word.check": "تحقق", "job.word.clear": "امسح", "job.word.shuffle": "بدّل",
 "job.word.found": "رائع!", "job.word.bonus": "كلمة إضافية!", "job.word.again": "وجدتها من قبل", "job.word.short": "الكلمة تحتاج ثلاثة أحرف",
 "job.word.bonus_count": "كلمات إضافية: {n}",
 "job.word.hint_slot": "الكلمة المتوهجة ما زالت مخبأة. عدد خاناتها هو عدد حروفها.", "job.word.hint_letter": "ظهر الحرف الأول، ويتوهج حرفه بين الحروف.",
 "reject.word_miss": "ليست من كلمات هذه الحديقة. جرّب كلمة أخرى.",
 "hint.word_first": "المس الحروف بالترتيب لتكوّن كلمات الحديقة ثم اضغط تحقق. ويمكنك أيضاً أن تسحب فوق الحروف.",
 "hint.word_plain": "كوّن كل كلمة من الحروف. والكلمات الإضافية مرحّب بها أيضاً.",
})
