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
