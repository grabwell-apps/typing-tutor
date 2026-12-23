# Language packs

English is part of Grabwell Typing Tutor's code. Every other typing language is a language pack: one `.kcpack` file of
20–150 KB. `scripts/build-app.sh` builds all of them into the app (`Contents/Resources/LanguagePacks`, 1.9 MB);
they are decoded the first time a language is used. A pack can also be downloaded in Settings › Language ›
Language packs or installed from a file, to add another language or a newer version of a built-in one.

Each folder here is the source of one pack: `pack.json` (words, sentences, tests, reading passages, games,
grammar) and an optional `book.json` (a public-domain book for the Books course). The format is in
[FORMAT.md](FORMAT.md).

## Check a pack

```sh
/opt/homebrew/bin/python3 -I scripts/check-pack.py <code>      # structure, sizes, characters, readings
KC_TEST_PACKS=es,fr,pt,<code> ./scripts/test.sh                  # the Swift pack tests (es, fr, pt are needed by other tests)
./scripts/test.sh                                                # every pack
```

`check-pack.py` prints `ok` or a list of problems. The Swift tests also check that every text can be typed
on the language's own keyboard layout (installed with macOS), or through its typing scheme for Korean,
Vietnamese, Japanese and Chinese.

## Build

```sh
./scripts/build-packs.sh                 # → build/LanguagePacks/*.kcpack + index.json
./scripts/build-packs.sh /some/folder    # somewhere else
```

A `.kcpack` is `KCPK`, a format byte, the SHA-256 of the content, then LZFSE-compressed JSON. `index.json`
lists every pack with its version, size, checksum and the engine features it needs; the app reads it to
offer downloads and updates, and refuses a file whose checksum doesn't match.

To try a pack without a server, use Settings › Language › Install from file… and pick the `.kcpack`.

## Publish (optional)

The app already contains every pack. A server is only needed to ship a corrected pack or a new language
without a new app version. Upload the whole `build/LanguagePacks` folder (the `.kcpack` files and `index.json`, side by side) to any
https location that serves files publicly, then point the app at it:

- **Your own server or CDN**: set `TYPING_TUTOR_PACKS_URL=https://…/language-packs` in `.env` and run
  `./scripts/build-app.sh`. The URL is stored in the app's Info.plist as `KCPacksURL`.
- **The online library's Supabase project**: create a public storage bucket named `language-packs` and
  upload the files to its root. With `TYPING_TUTOR_PACKS_URL` empty, the app uses
  `<library URL>/storage/v1/object/public/language-packs`. Upload with the Supabase dashboard or CLI on your
  own machine; never put a service key in the app or in `.env`.

Plain http is accepted only for `127.0.0.1` and `localhost`, for testing:

```sh
cd build/LanguagePacks && python3 -m http.server 8765    # then TYPING_TUTOR_PACKS_URL=http://127.0.0.1:8765
```

## Update a pack

Edit the sources, raise `version` in `pack.json`, run the checks, then rebuild the app, or upload both the
`.kcpack` and `index.json` to the pack server. Settings shows an Update button when the server has a newer
version than the built-in or installed one; an installed copy is used only while it is newer than the built-in
pack, and removing it returns to the built-in one. A pack that needs
an engine feature the app doesn't have (`requires`) is listed as "Needs a newer Grabwell Typing Tutor" instead of being
installed.

## Before a public release

The packs were written with an AI model, as were the interface translations. A native speaker should read
each pack before release; see "Review notes" in [../LANGUAGES.md](../LANGUAGES.md) for what to look at first.
