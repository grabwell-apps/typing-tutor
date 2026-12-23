# Languages plan

Grabwell Typing Tutor reaches more people in two separate steps per language:

1. **Interface**: menus, buttons, feedback and help in the person's language.
   This is translation only; the engine doesn't change.
2. **Typing content**: lessons, word drills, review words and typing tests *in* that language,
   on that language's keyboard. This is the bigger job and depends on the script.

Languages were taken biggest audience first; all of the list now has typing content.

## Ranking

Total speakers (first plus second language), from Ethnologue's 2026 "top 200" list as tabulated on
[Wikipedia](https://en.wikipedia.org/wiki/List_of_languages_by_total_number_of_speakers), retrieved
December 2026. Figures are rounded and vary between sources; they set the order, nothing more.

| # | Language | Code | Speakers (M) | Script | Typing on a Mac | Interface | Typing |
|---|---|---|---|---|---|---|---|
| 1 | English | en | 1,493 | Latin | U.S., British, ABC… | ✅ source | ✅ built in |
| 2 | Mandarin Chinese | zh-Hans | 1,183 | Hanzi | Pinyin input method | ✅ machine-made | ✅ pack |
| 3 | Hindi | hi | 611 | Devanagari | Hindi – InScript | ✅ machine-made | ✅ pack |
| 4 | Spanish | es | 561 | Latin | Spanish (ISO), Latin American | ✅ machine-made | ✅ pack |
| 5 | Arabic (Standard) | ar | 335 | Arabic, RTL | Arabic, Arabic – PC | ✅ machine-made | ✅ pack |
| 6 | French | fr | 334 | Latin | French (AZERTY), Canadian French | ✅ machine-made | ✅ pack |
| 7 | Bengali | bn | 274 | Bengali | Bangla, Bangla – QWERTY | ✅ machine-made | ✅ pack |
| 8 | Portuguese | pt-BR | 269 | Latin | Brazilian (ABNT2), Portuguese | ✅ machine-made | ✅ pack |
| 9 | Indonesian | id | 255 | Latin | U.S. (no accents needed) | ✅ machine-made | ✅ pack |
| 10 | Urdu | ur | 246 | Arabic (Nastaliq), RTL | Urdu | ✅ machine-made | ✅ pack |
| 11 | Russian | ru | 210 | Cyrillic | Russian, Russian – PC | ✅ machine-made | ✅ pack |
| 12 | German | de | 133 | Latin | German (QWERTZ), Swiss German | ✅ machine-made | ✅ pack |
| 13 | Japanese | ja | 126 | Kana, Kanji | Japanese input (romaji/kana) | ✅ machine-made | ✅ pack |
| 15 | Egyptian Arabic | — | 118 | Arabic | as Arabic | (Arabic) | (Arabic pack) |
| 16 | Marathi | mr | 99 | Devanagari | Devanagari | — | ✅ pack |
| 17 | Vietnamese | vi | 97 | Latin + many diacritics | Vietnamese (Telex/VNI) | — | ✅ pack |
| 18 | Telugu | te | 96 | Telugu | Telugu – InScript | — | ✅ pack |
| 19 | Swahili | sw | 95 | Latin | U.S. | — | ✅ pack |
| 20 | Hausa | ha | 94 | Latin (ɓ ɗ ƙ) | Hausa | — | ✅ pack |
| 21 | Turkish | tr | 94 | Latin | Turkish Q, Turkish F | — | ✅ pack |
| 23 | Tagalog / Filipino | fil | 87 | Latin | U.S. | — | ✅ pack |
| 24 | Tamil | ta | 86 | Tamil | Tamil – Anjal / Tamil99 | — | ✅ pack |
| 27 | Persian | fa | 82 | Arabic, RTL | Persian | — | ✅ pack |
| 28 | Korean | ko | 82 | Hangul | 2-Set Korean | — | ✅ pack |
| 30 | Thai | th | 71 | Thai | Thai, Thai – Pattachote | — | ✅ pack |
| 32 | Italian | it | 66 | Latin | Italian | — | ✅ pack |
| 33 | Gujarati | gu | 62 | Gujarati | Gujarati – QWERTY | — | ✅ pack |

Left out on purpose: Nigerian Pidgin (14), Western Punjabi (22), Yue and Wu Chinese (25, 26), Amharic (29),
Javanese (31), and other entries that are mostly spoken, are written in a script without a standard Mac
layout, or are already served by a larger written language in the list. They can be added later in the
same way.

"Machine-made" interface translations were produced with an AI model from `Localization/en.json` under
the rules in `Localization/TRANSLATING.md`. They should be reviewed by a native speaker before a public
release; each language is one JSON file, so a reviewer only edits that file.

## Typing content: language packs

English is part of the code; the 25 other languages below are language packs (sources in
`LanguagePacks/`), all built into the app by `scripts/build-app.sh`. The app is about 13 MB with all of them (1.9 MB of packs).
A newer pack or another language can still be downloaded or installed from a file (`LanguagePacks/README.md`). A pack holds the words, sentences, review themes, typing tests, number tests, reading
passages, games' word lists, crazy-sentence grammar and, where one was found, a public-domain book.

| Code | Language | Typed on | Book | Pack |
|---|---|---|---|---|
| es | Spanish | Spanish (ISO) | Bécquer, *Leyendas* (1864) | 59 KB |
| fr | French | French (AZERTY) | Daudet, *Lettres de mon moulin* (1869, 8 letters) | 66 KB |
| pt | Portuguese (Brazil) | Brazilian ABNT2 | Machado de Assis, *Dom Casmurro* (1899) | 77 KB |
| de | German | German | Kafka, *Die Verwandlung* (1915) | 72 KB |
| it | Italian | Italian – Pro | Collodi, *Le avventure di Pinocchio* (1883) | 71 KB |
| id | Indonesian | U.S. | Siregar, *Azab dan Sengsara* (1920) | 68 KB |
| sw | Swahili | U.S. | none | 23 KB |
| tr | Turkish | Turkish Q – PC | Ömer Seyfettin, stories (1911–20) | 76 KB |
| fil | Filipino | U.S. | Sevilla, *Mga Dakilang Pilipino* (1922) | 64 KB |
| ha | Hausa | Hausa | none | 21 KB |
| ru | Russian | Russian | Pushkin, *Капитанская дочка* (1836) | 113 KB |
| ar | Arabic | Arabic | Gibran, *الأجنحة المتكسرة* (1912) | 81 KB |
| ur | Urdu | Urdu | Farhatullah Beg, *دہلی کی آخری شمع* (by 1928) | 80 KB |
| fa | Persian | Persian – ISIRI 2901 | Saadi, *گلستان* (selected anecdotes) | 70 KB |
| hi | Hindi | Devanagari (InScript) | Premchand, *प्रेम-द्वादशी* (1926, 6 stories) | 96 KB |
| bn | Bengali | Bangla | Tagore, *গল্পগুচ্ছ* (selected) | 99 KB |
| mr | Marathi | Marathi | Apte, *स्फुट गोष्टी, भाग ४* (1915, letters and stories) | 90 KB |
| te | Telugu | Telugu | Veeresalingam, *రాజశేఖర చరిత్రము* (1878) | 142 KB |
| ta | Tamil | Tamil99 keys | Vedanayagam Pillai, *பிரதாப முதலியார் சரித்திரம்* (1879) | 120 KB |
| gu | Gujarati | Gujarati | Pathak, *દ્વિરેફની વાતો* (1928) | 87 KB |
| th | Thai | Thai (Kedmanee) | *ไซอิ๋ว* (Journey to the West), Thai translation of 1906, chapters 1–6 | 124 KB |
| ko | Korean | 2-Set Korean keys | Hyeon Jin-geon, *운수 좋은 날* and other stories (1921–29) | 85 KB |
| vi | Vietnamese | Telex on U.S. | Nguyễn Du, *Truyện Kiều* (selected parts) | 67 KB |
| ja | Japanese | romaji on U.S. | none | 30 KB |
| zh-Hans | Chinese (Simplified) | pinyin on U.S. | none | 41 KB |

All 25 packs together are 1.9 MB.

## How each script is typed

Typing compares Unicode code points ("typing units"), not visible letters, so the same engine serves every
script; the screen still draws whole letters.

- **Latin with accents** (es, fr, pt, de, it, tr, ha…): accented letters come from their own keys, dead keys
  (´ then e) or Option sequences, all read from the macOS layout. An Accents course follows the letter
  lessons. French spacing (a space before ? ! : ; and inside « ») never breaks a line.
- **One key per letter** (ru, ar, ur, fa): lessons are planned from the layout as for Latin. Arabic script
  runs right to left with joined letters; Core Text keeps the shaping across per-letter colours. Persian
  types the zero-width non-joiner with Shift-Space.
- **Vowel signs and conjuncts** (hi, bn, mr, te, ta, gu, th): a letter such as कि or క్క is several
  keystrokes; the virama is a dead key on some layouts and is taught as a normal key. On scripts without
  capitals, the Shift lesson teaches the other letters Shift types. Thai, which has no spaces between words,
  wraps between words using the system's dictionary.
- **Typing schemes** (ko, vi, ja, zh-Hans, ta): the learner types the keys an input method would receive, and
  Grabwell Typing Tutor reads keys directly, bypassing the input method, so no input source has to be added to the Mac. Korean is typed as 2-Set jamo; Vietnamese as
  Telex per letter (â = aa, ơ = ow, đ = dd, tone key after the vowel); Japanese as romaji of the kana, with
  kanji readings from the pack; Chinese as toneless pinyin of each word, from the pack's readings (the reading shows above the text); Tamil
  as on Tamil99, where a vowel key after a consonant adds its sign (கா = க then ஆ), as Tamil99 keyboards do.

## Review notes

The packs, like the interface translations, were written with an AI model and checked by script, not by
native speakers. Read these first:

- **Books were reviewed for content** (15 Dec 2026) against one rule set: no demeaning views of women, castes,
  religions or peoples, no slurs, no sexual content, no graphic violence or suicide. Nothing was reworded:
  problem passages, stories or chapters were left out, or the book was replaced. Replaced: Hindi (Premchand's
  *Sevasadan* → *Prem-Dvadashi*), Urdu (*Fasana-e-Mubtala* → *Dehli ki Akhri Shama*). Reduced or reselected:
  Persian, Turkish, Tamil, Telugu, Thai, Vietnamese, Russian, French, Portuguese, Bengali, Marathi, Gujarati,
  Korean, Indonesian, Filipino. Unchanged: German, Italian, Spanish, Arabic. Borderline passages kept and worth
  a reader's look: domestic violence in Korean *운수 좋은 날* (a school classic told as tragedy), executions in
  Pushkin, the stabbing in Tagore's *Kabuliwala*, a child bride mocked in Gujarati *જક્ષણી*, the stage-Irish
  gardener in the built-in *Alice*.
- **Books with gaps.** Tamil skips chapter 16 (removed); Vietnamese parts are titled by their true line numbers;
  some cut passages leave a small loose end (a promise in Pushkin, a vow in Tamil chapter 12). Gujarati, Marathi
  and Hindi keep a few scanning errors; Telugu keeps a few words split at old page breaks; Turkish's last four
  stories are early, ornate Ottoman-era prose.
- **No book**: Swahili, Hausa, Japanese, Chinese (Japanese and Chinese books would need a reading for
  every character).
- **Keyboards without some marks**: Thai (Kedmanee and Pattachote) has no `: ; ! '`, so Thai texts don't use
  them. Arabic, Urdu and Persian use their own ؟ ، ؛ instead of ? , ;.
- **Accents course hidden** for Urdu and Persian (their accentLessons are empty); Turkish avoids â.
- **Lesson 9 is called "Capital letters"** even on scripts without capitals, where it teaches the Shift
  letters.

## Adding a language

1. Interface: add `Localization/<code>.json` (see `Localization/TRANSLATING.md`), run
   `python3 -I scripts/strings.py check`, rebuild with `scripts/build-app.sh`. Settings › Language lists it.
2. Typing content: write `LanguagePacks/<code>/pack.json` (and `book.json`) to `LanguagePacks/FORMAT.md`,
   check it with `scripts/check-pack.py` and the Swift tests, build and publish it (`LanguagePacks/README.md`).
   A script the engine can't type yet needs a new `requires` feature first.
