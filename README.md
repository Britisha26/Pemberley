# Pemberley

*Where Miss Austen’s parlance may be sought and found*

Search any word or phrase in Jane Austen’s novels, shorter works and juvenilia, and see every full sentence that uses it, with book, chapter and paragraph. It includes a glossary with meanings and a flashcard study list.

## Opening it

- **Online:** https://britisha26.github.io/Pemberley/
- **Laptop:** double-click `austen-offline.html`. No internet needed.
- **Android phone, offline:** copy `austen-offline.html` to the phone and open it with Chrome.
- **Phone app:** open the online address on your phone and choose "Add to Home Screen" or "Install app". It then works offline.

Search a word, a phrase (`in want of`) or a pattern (`agree*`).
`glossary.csv` lists every word and opens in Excel.

The Study list saves words. It is kept in the browser you use.

## The Android and iPhone app

The app in `lib/` is written in Dart with Flutter. It reads the website's own `site/data.js`, `site/notes.js` and `site/meanings.js`, so there is one copy of the text. It needs no internet, except to look a word up in Wiktionary. Its study list is kept on the phone and is separate from the website's.

Beyond the website, it has the books themselves to read (tap where a sentence comes from to open the chapter there), a word of the day, sharing, and a study list that brings back words you know after 1, 3, 7, 21 and then 60 days. Hold a word and choose Look up to search for it.

- Android: `flutter build apk --release`, then install `build/app/outputs/flutter-apk/app-release.apk`.
- iPhone: `flutter build ipa`, on a Mac with Xcode set up and an Apple developer account.
- `flutter test` checks the search against the website's. After changing anything in `site/`, run `node tool/expected.mjs` first.
- `tool/icon.sh` makes the icons from `site/icon-512.png`.

## Changing things

- Meanings come from WordNet 3.0: `python build_meanings.py path/to/wordnet`.

- `python draw_flowers.py` redraws the blossoms; colours are at the top of `site/index.html`.
- Word notes live in `site/notes.js`. Run `python make_offline.py` afterwards.
- `python build.py` rebuilds the text from an epub, `python build.py path/to/JaneAusten.epub`. The epub is not included, and the script is written for the layout of one edition.
- `node check.mjs` compares the index with a plain text scan.
- `node export_glossary.mjs` rewrites `glossary.csv`.

Places are given as chapter and paragraph, because page numbers differ between editions. Titles are not counted as paragraphs.

## Credits

Jane Austen's text is in the public domain. Meanings are from WordNet 3.0, © 2006 Princeton University; see `WORDNET-LICENSE.txt`. The Austen-era notes were written by Claude.
