# Arabic word list for Ali to confirm (Word garden)
Each row is a level. Please check that every word is common, correctly spelled and natural, and that a short list of extras is fine. Words are in `tools/gen_jobs.py` (WORDS) and are plain letters without diacritics.

| Level | Letters | Words to find | Accepted extras |
|---|---|---|---|
| 1 | ب ح ر | بحر (sea), حبر (ink) | |
| 2 | ز ه ر ة | زهرة (flower), زهر (blossom), هرة (cat) | |
| 3 | و ر ق ة | ورقة (leaf or paper), ورق (paper) | |
| 4 | ش ج ر ة | شجرة (tree), شجر (trees), جرة (jar) | |
| 5 | ك ت ا ب | كتاب (book), كتب (books) | تاب (repented) |
| 6 | ح د ي ق ة | حديقة (garden), قدح (cup) | حدة (sharpness) |
| 7 | م د ي ن ة | مدينة (city), مدين (indebted), دين (religion) | |
| 8 | م ك ت ب ة | مكتبة (library), مكتب (desk or office), كتب (books) | |
| 9 | ش م س ي ة | شمسية (umbrella), شمس (sun) | |
| 10 | ت ف ا ح ة | تفاحة (an apple), تفاح (apples) | |
| 11 | ف ر ا ش ة | فراشة (butterfly), فراش (bed or bedding) | |
| 12 | و ر د ة | وردة (a rose), ورد (roses) | |

New levels 7 to 12 added on Ali's request for more Arabic words. Unsure: مدين (indebted) is correct but less common; فراش as bedding is everyday in some dialects, فراشة the butterfly is standard. Easy to swap. Tiles show each letter on its own, so joining shapes appear only in the spelled word at the top.

Unsure: هرة is correct but less common than قطة for cat; قدح is a cup but literary; حدة is rarely used.

## What is in the code now
Every word in this table is also in `data/word_bank.json` under `"ar"`, which is the dictionary the game accepts from. `Content` adds any word a level ships to that dictionary at run time as well, so a word one level teaches is accepted in every level whose letters can spell it, exactly as the English bank already works. Adding new words still needs a native check first; this table is the place to list them before they go in.
