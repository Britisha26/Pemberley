// Writes test/expected.json: what the website's engine answers, for the app's engine to match.
// Run after changing site/data.js, notes.js, meanings.js or engine.js:   node tool/expected.mjs
import { writeFileSync } from 'node:fs';
for (const f of ['data', 'notes', 'meanings', 'engine']) await import(`../site/${f}.js`);
const E = AustenEngine(AUSTEN_BOOKS);
const some = E.words.filter((w, i) => i % 40 === 0).map(w => w.word);
const words = [...some, 'walk', 'walked', 'evening', 'loved', 'pity', 'marry', 'chose', 'wife', "it's", 'elinor', 'i', 'blase'].filter(E.has);
writeFileSync(new URL('../test/expected.json', import.meta.url), JSON.stringify({
  sentences: E.sents.length, words: E.words.length, total: E.total,
  names: E.words.filter(w => w.name).length, notes: AUSTEN_NOTES, meanings: Object.keys(AUSTEN_MEANINGS).length,
  numbers: E.sents.map(s => s.number).join(' '),
  each: words.map(w => ({ word: w, count: E.get(w).count, lines: E.linesWith([w]).length, name: E.get(w).name, forms: E.forms(w).sort() })),
  phrases: [['universally', 'acknowledged'], ['in', 'want', 'of'], ['of', 'the'], ['mr', 'darcy'], ['want', 'sensible', 'zzz']].map(p => ({ words: p, ...E.phrase(p) })).map(p => ({ words: p.words, count: p.count, lines: p.lines.length })),
  matching: Object.fromEntries(['agree*', '*ness', 'un*able', 'zzz*'].map(p => [p, E.matching(p)])),
  near: Object.fromEntries(['sensable', 'darcey', 'pemberly', 'xq'].map(w => [w, E.near(w)])),
}));
