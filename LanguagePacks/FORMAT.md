# Language pack format

A language pack is everything Grabwell Typing Tutor needs to teach typing in one language, as data. English is built into
the app; every other language is a pack that people download from Settings › Language (or install from a
file), so the app stays small however many languages exist.

```
LanguagePacks/<code>/pack.json   the pack source (this file's subject)
LanguagePacks/<code>/book.json   optional: a public-domain book for the Reading course
scripts/check-pack.py <code>     quick checks, no build needed
scripts/build-packs.sh           compiles every source into build/LanguagePacks/<code>.kcpack + index.json
```

`es`, `fr` and `pt` are complete examples. A `.kcpack` file is `KCPK`, a format byte, a SHA-256 of the
rest, then LZFSE-compressed JSON; `index.json` lists each file with its size and SHA-256, and the app refuses a
download that doesn't match.

## Rules for content

- **Original writing.** Words lists are ordinary vocabulary; sentences, passages and tests are written for
  Grabwell Typing Tutor. Never copy text from another typing program or from a copyrighted source. The only borrowed text is
  the book, which must be in the public domain (Project Gutenberg, Wikisource), published before 1930.
- **Typeable on the language's own keyboard.** Every character must be typeable on the first installed layout
  in `suggestedLayouts`. No typographic quotes or dashes: use straight `"` and `'`, and `-` (a hyphen with spaces
  for a dash). Languages that write their own quotation marks list them in `punctuationMarks` (French « »).
- **Today's standard spelling** of the language, everyday register, neutral and friendly in tone. Nothing
  political, religious, violent or unsuitable for a 9-year-old in any list except the book.
- **Ordinary spacing.** No double spaces, no leading or trailing spaces, no space before `. , ; : ! ?` unless
  the language's typography demands it (French).
- **Characters.** Only: letters of the language (a–z/A–Z for Latin scripts, plus `extraLetters`, plus
  `alphabet` and its upper case), digits (0–9 or `digits`), space, `. , ; : ! ? ' " ( ) - % / $ €`, line breaks
  in number tests, `punctuationMarks` and `otherCharacters`. `scripts/check-pack.py` lists anything else.
- **Other scripts.** For a script that isn't Latin, `alphabet` lists every letter of the language (it is also
  the set the lessons and checks use), `extraLetters` is empty unless some letters need an accent key or Option,
  and the Shift layer takes the place of capitals: lesson 10 teaches the letters Shift types (Arabic آ, Urdu ڑ ٹ).
  Use the punctuation and digits the language's own layout types (Arabic ، ؛ ؟ and ٠–٩).
- **Scripts with vowel signs and conjuncts** (Devanagari, Bengali, Tamil, Telugu, Gujarati, Thai). Typing works
  key by key: कि is क then ि, क्ष is क ् ष, Thai ที่ is ท ี ่. Write text in the order keys are pressed (Unicode
  logical order, which is how these layouts type), in NFC, and put every vowel sign and mark the language
  uses in `alphabet` after the letters (`"कखग…अआइ…ािीुू…ंः्"`). Check typeability code point by code point.
  Prefer the layout's own digits only if people really type them (Thai and Hindi text mostly uses 0–9).

- **Languages typed through a scheme** (Korean, Vietnamese, Japanese, Chinese, Tamil). The text is written in the
  language's own script and typed with the keys of its usual scheme; Grabwell Typing Tutor reads the keys itself (not the
  input method), shows the text, and shows the keys of the word being typed above it. Set `typing` and add `ime`
  to `requires`:
  - `"hangul"` (Korean 2-Set): Hangul syllables are typed jamo by jamo (한 = ㅎ ㅏ ㄴ; 과 = ㄱ ㅗ ㅏ). `alphabet` is
    the basic jamo `"ㄱㄴㄷㄹㅁㅂㅅㅇㅈㅊㅋㅌㅍㅎㅏㅑㅓㅕㅗㅛㅜㅠㅡㅣ"`. Words and sentences are ordinary Hangul with
    spaces. suggestedLayouts `["com.apple.keylayout.US"]` (the 2-Set keys are built in).
  - `"telex"` (Vietnamese on a Latin keyboard): â ê ô = aa ee oo, ă = aw, ơ ư = ow uw, đ = dd, tones s f r x j
    typed right after their vowel. Write normal Vietnamese in NFC; `extraLetters` lists every letter with a
    diacritic the text uses, lower then upper case; `requires` `["latin", "ime"]`.
  - `"romaji"` (Japanese): kana are typed in romaji (か ka, し shi, ちゃ cha, っ doubles the next consonant,
    ん nn, ー -), 。、「」 as . , [ ]. Every kanji needs a `readings` entry: the word as written → its reading in
    hiragana (`"学校": "がっこう"`, `"食": "た"` for 食べる). Readings are matched longest first, so list compounds.
  - `"tamil99"` (Tamil): a vowel key after a consonant gives its sign (கா = க ஆ, கொ = க ஒ), as on the Tamil99
    standard; the pulli ் is its own key (F). Write ordinary Tamil in NFC (ொ ோ ௌ as one code point);
    `extraLetters` and `accentLessons` stay empty, since no sign needs Option. No reading line is shown.
    suggestedLayouts `["com.apple.keylayout.Tamil99"]`; `requires` `["nonlatin", "clusters", "ime"]`.
  - `"pinyin"` (Chinese): every character needs a `readings` entry: word → pinyin, with or without tone marks
    (`"今天": "jīntiān"`, `"绿": "lǜ"`; ü is typed v). List words, not only single characters, so a character
    with two readings (行 xíng / háng) gets the right one. ，。？！：；“” are typed as , . ? ! : ; ".
  Chinese and Japanese text has no spaces between words; counts of words in tests and passages are one word per
  two characters. `scripts/check-pack.py` lists any character without a reading.

## Fields

| Field | Content |
|---|---|
| `format` | `1` |
| `code` | BCP 47 code: `de`, `tr`, `zh-Hans`. Folder name and file name use the same code. |
| `name` | The language's own name: `Deutsch`, `Türkçe`. |
| `englishName` | `German`, `Turkish`. |
| `version` | `1`; raise it whenever the content changes, so installed copies are offered the update. |
| `requires` | Engine features: `latin` (Latin letters), `nonlatin` (another script whose letters come from its layout: Cyrillic, Arabic), `rtl` (right-to-left), `clusters` (letters made of several keys), `ime` (typed through a scheme, with `typing`). Russian is `["nonlatin"]`, Arabic `["nonlatin", "rtl"]`, Hindi and Thai `["nonlatin", "clusters"]` (`clusters`: one visible letter takes several keys, कि = क + ि). Packs that need features this app lacks are shown as "Needs a newer Grabwell Typing Tutor". |
| `direction` | `"ltr"` or `"rtl"`. |
| `extraLetters` | Letters beyond a–z, lower case then upper case, as one string: `"äöüßÄÖÜ"`. Empty if none. |
| `punctuationMarks` | Punctuation the language adds beyond the common set: `"¿¡"`, `"«»"`, `"،؛؟"`. |
| `digits` | Optional: the digits the layout types when they aren't 0–9, in order 0–9: Arabic `"٠١٢٣٤٥٦٧٨٩"`, Persian and Urdu `"۰۱۲۳۴۵۶۷۸۹"`. Number tests then use them. |
| `otherCharacters` | Optional: anything else the text needs that the layout types, such as the zero-width non-joiner (U+200C) of Persian. |
| `alphabet` | The alphabet in order, lower case, for the Alphabet Race game, when it isn't plain a–z (`"abcçdefgğhıijklmnoöprsştuüvyz"`). Empty for a–z. |
| `suggestedLayouts` | macOS layout ids made for the language, best first: `["com.apple.keylayout.German"]`. Use `com.apple.keylayout.US` when the language needs no extra letters. |
| `typing` | Optional: `hangul`, `telex`, `romaji`, `pinyin` or `tamil99` (see "Languages typed through a scheme"). |
| `readings` | Optional, with `romaji` and `pinyin`: written word → reading (hiragana, or pinyin). |
| `words` | 1,500–2,500 everyday words, lower case (German nouns keep their capital; then set `"capitalizedNouns": true`), letters only (no hyphens or apostrophes), no duplicates, short and common ones first. Include plenty of short words (2–5 letters) and words that use every letter, including the extra letters. Lessons pick words containing only the letters learnt so far, so early lessons need words from few letters (home row first). |
| `commonWords` | The 200 most frequent words, most frequent first (lower case). |
| `sentences` | 150–250 original sentences, 6–14 words, everyday topics, capital first letter and a full stop, question or exclamation mark at the end. Two-thirds use any extra letters naturally; at least 40 use none. |
| `juniorWords` | 300–500 words a child knows (school, animals, games, family, food), lower case. |
| `juniorSentences` | 50–80 short sentences for children, 5–9 words, starting lower case, ending with `.` (`"my dog runs after the ball."`). |
| `themes` | Exactly `nature`, `food`, `sport`, `science`, `work`: 60–90 words each, lower case. |
| `stoneWords` | 8 nature words for the Stepping Stones game (stone, river, frog…). |
| `tests` | 6 original typing tests: 2 `Beginner` (150–190 words), 2 `Intermediate` (180–200), 2 `Advanced` (200–230). `id` is `<code>-<slug>`: the code exactly as written (`zh-Hans-…`), then a lower-case slug with hyphens; `category` is one English word (`Everyday`, `Science`, `History`, `Nature`, `Work`, `Travel`). |
| `numberTests` | 3 tests, `id` `<code>-num-…`, levels `Beginner`, `Intermediate`, `Advanced` in that order: prices and quantities in a story; dates, times and phone or room numbers; a column of 25 numbers one per line (`\n`) with the language's decimal separator. Use the country's currency and number style. |
| `reading` | 6 levels × 3 passages, each `{"title", "body"}`: about 50, 75, 110, 135, 165 and 210 words. Level 1 short sentences; 2 adds questions; 3 longer sentences with commas; 4 speech in quotation marks and a few figures; 5 semicolons, colons and brackets; 6 descriptive, essay-like prose. Original. |
| `symbols` | `shortWords`: 20 short nouns. `templates`: about 35 original sentences for the Numbers & Symbols course: `¤` is a digit (`¤¤` a two-digit number), `†` a clock time, `‡` a date; together they use `# * [ ] { } < > _ ~ \| = + @ & : / % $` and quotes. `tokens`: the language's own way of writing a mark next to a word `{w}` or number `{n}`, only where it differs from English (`"€": "{n} €"`, `"$": "R$ {n}"`). Usually `{}`. |
| `accentLessons` | 5 strings for the Accents course: most common accented lower-case letters; the remaining lower-case extra letters; the upper-case forms; the language's own punctuation (`punctuationMarks`) or any letters left; `""`. Every character must be in `extraLetters` or `punctuationMarks`. All five empty for languages without extra letters (the course is then hidden). |
| `crazy` | The grammar for silly review sentences, see below. |

### Crazy sentences (`crazy`)

The review page writes sentences like "The purple teapot juggled the sleepy parrot" from these parts:

| Field | Content |
|---|---|
| `nouns` | 40–50 concrete, funny nouns. With grammatical gender, prefix the gender key: `"m:Hund"`, `"f:Katze"`, `"n:Pferd"`. Without gender, plain words. |
| `adjectives` | 30–40 adjectives. Forms for each gender in `genders` order, separated by `/` (`"lila/lila/lila"`, `"morado/morada"`); one form if it never changes. |
| `verbs` | 25–35 past-tense (or the language's narrative tense) verbs: painted, tickled, juggled. Where a verb agrees with its subject's gender, give the forms in `genders` order like adjectives (`"нарисовал/нарисовала/нарисовало"`, `"رسم/رسمت"`). |
| `prepositions` | 6–9 place words: on, under, next to, behind, near, with. |
| `genders` | Gender keys in adjective order: `["m", "f"]`, `["m", "f", "n"]`, `["x"]` for none. |
| `articles` | Article name → gender → article: `{"def": {"m": "el", "f": "la"}, "ind": {"m": "un", "f": "una"}}`. `{}` for languages without articles. |
| `templates` | 3–5 sentence patterns with `{n1}` `{n2}` (nouns), `{a1}` `{a2}` (adjectives agreeing with that noun), `{def1}` `{ind2}` (any article name plus 1 or 2; a prefix article is written without a space, `{def1}{n1}` for Arabic ال), `{verb}` (agrees with noun 1), `{verb2}` (a second verb, agrees with noun 2), `{prep}`, `{p2}` (personal prefix, below). Put words in the language's own order. The first letter is capitalised for you. |
| `personal` | Optional `{"prefix": "a ", "nouns": [...]}`: `{p2}` becomes the prefix when noun 2 is in the list (Spanish personal "a" before animals). |
| `rewrites` | `[regex, replacement]` pairs applied in order after filling: contractions and elision (`[" de el ", " del "]`, French `["\\b([Ll])[ea] (?=[aeiou...])", "$1'"]`, English `["\\b([Aa]) (?=[aeiou])", "$1n "]`). ICU regex syntax. |

Pick templates that stay grammatical with any noun: languages with case endings (German, Turkish) do best with
patterns where nouns keep their base form, for example a nominative subject and a prepositional phrase, or by
choosing verbs and prepositions that need no change. Intransitive verbs with both nouns as subjects also work:
`"{a1} {n1} {verb}, а {a2} {n2} {verb2}."`

### Book (`book.json`)

```json
{"id": "kafka-verwandlung", "title": "Die Verwandlung", "author": "Franz Kafka", "year": 1915,
 "chapters": [{"title": "I", "text": "Paragraph one.\nParagraph two."}]}
```

15,000–25,000 words of a public-domain book (published before 1930, author's own language), chapters in order,
paragraphs separated by `\n`. Content: the book must not carry demeaning views of women, castes, religions or
peoples, slurs, sexual content, graphic violence or detailed suicide. Never reword the author: leave such passages,
stories or chapters out at paragraph boundaries, or choose another book. Clean it: no Gutenberg header, footer, notes or illustrations; straight quotes;
dialogue dashes as `- `; spelling brought to today's standard where it differs (German `daß` → `dass`). Characters
follow the same rules as the rest of the pack. `id` is lower case with hyphens. A pack may have no book when no
suitable public-domain text exists; the Reading course then offers only its passages.
