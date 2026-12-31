// Writes glossary.csv: every word in the books, with counts, forms and where it first appears.
import { writeFileSync } from 'node:fs';
await import('./site/data.js'); await import('./site/engine.js'); await import('./site/notes.js'); await import('./site/meanings.js');
const E = AustenEngine(AUSTEN_BOOKS), q = v => `"${String(v).replace(/"/g, '""')}"`;
const head = ['word', 'count', 'name', 'Austen-era note', 'meaning', 'other forms', ...E.books.map(b => b.title), 'first book', 'first chapter', 'paragraph', 'first sentence'];
const rows = E.words.filter(w => /^\p{L}/u.test(w.word)).sort((a, b) => a.word.localeCompare(b.word)).map(w => {
  const s = E.sents[w.at[0]], b = E.books[s.book];
  return [w.word, w.count, w.name ? 'yes' : '', AUSTEN_NOTES[w.word] || '', (AUSTEN_MEANINGS[w.word] || []).map(m => `(${m[1]}) ${m[2]}`).join('; '), E.forms(w.word).join(' '), ...w.perBook, b.title, b.chapters[s.chapter].name, s.number || 'title', s.text].map(q).join(',');
});
writeFileSync(new URL('glossary.csv', import.meta.url), '\ufeff' + [head.map(q).join(','), ...rows].join('\r\n'));
console.log(rows.length, 'words written to glossary.csv');
