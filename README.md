# KeyCoach

**Learn to touch type on your Mac, and find out how fast you really are.**

KeyCoach is a free touch-typing tutor for macOS. Take a one-minute speed test and share the result, or learn every
key from the home row up with short lessons that watch your weak spots and drill them for you. It works in 25
languages, with no account, no ads and nothing sent anywhere: your progress stays on your Mac.

Free and open source (MIT). Part of Grabwell Utilities. Requires macOS 14 or later.

## Features

### Speed Test: your speed in 30 seconds

- Open KeyCoach and start typing: common words are ready, and the clock starts with your first key.
- Time tests (15, 30, 60 or 120 seconds) or word tests (10, 25, 50 or 100 words), with punctuation and numbers if
  you want a harder run.
- A clear result: speed, accuracy, consistency, and a chart of your speed second by second with your slips marked.
- Personal bests for every test, and **Copy result image** to paste your score straight into a chat or an email.
  Or save it, or make a printable certificate.

### Courses that teach every key

- **Touch Typing**: every key, lesson by lesson, each new key introduced before you use it.
- **Junior**: the same keys for ages about 10–13, with shorter lessons and a game in each one.
- **Speed Building**, **Quick Boost** (the most common words, aimed at your difficult keys), **Numbers & Symbols**,
  **Accents** and **Number Pad**.
- **Reading**: graded passages, and a whole public-domain book to type chapter by chapter.
- **Your own courses**: write lessons, add drills, tests, games and pages, set goals, and share them as files.
- Lesson checks with goals you choose, from Gentle to Expert, and an on-screen keyboard that shows which finger to
  use (it can wait a moment, so you try from memory first).

### Typing tests and certificates

Timed tests of 1 to 10 minutes on real passages for beginner, intermediate and advanced typists, number tests, or
any text you paste in. Add a pass
mark, turn off Backspace, and print a certificate with your name, speed and accuracy.

### Practice that finds your weak spots

KeyCoach remembers every key and letter pair you miss or reach slowly. **Custom Review** turns them into drills,
word lists and even silly sentences, so practice goes where it helps most.

### Six games

Bubble Pop, Word Rain, Stepping Stones, Alphabet Race, Balloon Race and Kite Festival: typing practice that
doesn't feel like practice, with top scores for everyone at the Mac.

### Statistics

Speed and accuracy over time, a keyboard heatmap of missed and slow keys, the letter pairs you miss most, your skill
level and what the next one needs, time and progress per course, and export to CSV or a one-page PDF report.

### For everyone at the Mac

- Several users, each with their own progress, theme and optional password.
- **25 typing languages**: English, Arabic, Bengali, Chinese (Simplified), Filipino, French, German, Gujarati, Hausa,
  Hindi, Indonesian, Italian, Japanese, Korean, Marathi, Persian, Portuguese, Russian, Spanish, Swahili, Tamil,
  Telugu, Thai, Turkish, Urdu and Vietnamese, each with its own words, texts and lessons.
- **13 interface languages**, including right-to-left Arabic and Urdu.
- Five themes, including Midnight and High Contrast, with an accent colour of your choice.

## Install

1. Download the latest `KeyCoach-<version>.dmg` from Releases and drag KeyCoach to Applications.
2. KeyCoach is free and isn't signed with a paid Apple Developer ID, so the first time macOS won't open it. Open it
   once, then go to **System Settings › Privacy & Security** and click **Open Anyway**. (Or in Terminal:
   `xattr -dr com.apple.quarantine /Applications/KeyCoach.app`.)
3. Open KeyCoach. That's it: every typing language is already inside.

## How to use it

- **Just want your speed?** Click **Speed Test** at the top of the sidebar and start typing. Press **Tab** for new
  words at any time. To have KeyCoach always open there: Settings › Practice › *Open KeyCoach on* › Speed Test.
- **Want to learn touch typing?** The welcome screen asks what brings you here and sets up a course to match. Then open
  **Lessons** and follow the steps; each lesson ends with a short check.
- **Typing in another language?** Settings › Language › *Practise typing in*. Lessons, tests and games all follow it.
- **Keyboard shortcuts:** ⌘1 to ⌘7 open the pages in the sidebar; Esc closes an exercise; Space resumes a paused one.

## Privacy

KeyCoach has no account and no analytics. Your progress is saved on your Mac, in
`~/Library/Application Support/KeyCoach`. Nothing leaves the Mac unless you export it yourself.

## Build from source

```sh
./scripts/build-app.sh      # builds build/KeyCoach.app (the Command Line Tools are enough; Xcode isn't needed)
./scripts/test.sh           # unit tests
./scripts/make-release.sh   # the dmg, INSTALL.txt and SHA256SUMS.txt
```

## Licence

MIT. See [LICENSE](LICENSE). What's new in each version: [CHANGELOG.md](CHANGELOG.md).
