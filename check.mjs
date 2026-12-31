// Checks the word index against a plain text scan.   node check.mjs
import assert from 'node:assert';
await import('./site/data.js'); await import('./site/engine.js'); await import('./site/notes.js');
console.time('index'); const E = AustenEngine(AUSTEN_BOOKS); console.timeEnd('index');
const plain = E.sents.map(s => s.text.toLowerCase().replace(/’/g, "'"));
for (const w of ['sensible', 'countenance', 'pemberley', 'agreeable', 'nice', 'walk']) {
  const re = new RegExp(`(?<![\\p{L}\\p{N}])(?<!\\p{L}')${w}(?![\\p{L}\\p{N}])(?!'(?!s(?!\\p{L}))\\p{L})`, 'gu');
  let n = 0, lines = 0; for (const t of plain) { const m = t.match(re); if (m) { n += m.length; lines++; } }
  assert.equal(E.get(w).count, n, w); assert.equal(E.linesWith([w]).length, lines, w);
  console.log(w, n, 'times in', lines, 'sentences; forms:', E.forms(w).join(' '));
}
const p = E.phrase(['universally', 'acknowledged']); console.log('phrase', p.count, E.sents[p.lines[0]]);
console.log('words', E.words.length, 'total', E.total, 'names', E.words.filter(w => w.name).length);
for (const w of ['evening', 'loved', 'pity', 'hoping', 'marry', 'please', 'use', 'chose']) console.log(w, '->', E.forms(w).join(' '));
console.log('agree* ->', E.matching('agree*').join(' ')); console.log('near sensable ->', E.near('sensable').join(' '));
console.log('pages', E.books.map(b => b.title + ' ' + b.pages).join(', '));
console.log('notes for words not in the books:', Object.keys(AUSTEN_NOTES).filter(w => !E.has(w)).join(' ') || 'none');
