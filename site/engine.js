// Tokenises the books and answers word lookups. Used by the page and by export_glossary.mjs.
globalThis.AustenEngine = function (books) {
  const TOKEN = /[A-Za-z0-9À-ÖØ-öø-ÿ]+(?:['’][A-Za-zÀ-ÖØ-öø-ÿ]+)*/g; // faster than \p{L}; covers all the epub's letters
  // Contractions of "is" keep their 's; every other 's is a possessive and is dropped.
  const KEEP_S = new Set(["it's", "that's", "he's", "she's", "there's", "here's", "what's", "who's", "let's", "where's", "how's"]);
  const normal = t => {
    t = t.toLowerCase().replace(/’/g, "'").normalize('NFD').replace(/\p{M}/gu, '');
    return t.endsWith("'s") && !KEEP_S.has(t) ? t.slice(0, -2) : t;
  };
  const tokens = s => s.match(TOKEN) || [];

  const sents = [];            // {text, book, chapter, par, number}; number counts paragraphs from 1, 0 for a title
  const ids = new Map();       // word -> id
  const words = [];            // id -> {word, count, perBook, lower, midCap, at:[sentence ids]}
  const seen = new Map();      // spelling as printed -> id, so each spelling is normalised once
  const stream = [];           // every token in order, as word ids
  const offset = [];           // sentence id -> where it starts in stream
  books.forEach((book, b) => {
    book.chapters.forEach((ch, c) => ch.pars.forEach((par, p) => par.forEach(text => {
      const s = sents.length;
      sents.push({ text, book: b, chapter: c, par: p, number: ch.titles?.includes(p) ? 0 : p + 1 - (ch.titles || []).filter(t => t < p).length });
      offset.push(stream.length);
      tokens(text).forEach((raw, i) => {
        let hit = seen.get(raw);
        if (!hit) {
          const key = normal(raw);
          let id = ids.get(key);
          if (id === undefined) {
            ids.set(key, id = words.length);
            words.push({ word: key, count: 0, perBook: books.map(() => 0), lower: 0, midCap: 0, at: [] });
          }
          seen.set(raw, hit = { id, w: words[id], cap: raw[0] !== raw[0].toLowerCase() });
        }
        const { id, w } = hit;
        w.count++; w.perBook[b]++;
        if (!hit.cap) w.lower++; else if (i) w.midCap++;
        if (w.at[w.at.length - 1] !== s) w.at.push(s);
        stream.push(id);
      });
    })));
  });
  offset.push(stream.length);
  for (const w of words) w.name = !w.lower && w.midCap > 0 && w.word !== 'i';

  const has = w => ids.has(w);
  const get = w => words[ids.get(w)];

  // Other forms of a word that really occur in the books (walk: walks, walked, walking).
  const IRREGULAR = `be am is are was were been being|have has had having|do does did done doing|go goes went gone going|say says said saying|see sees saw seen seeing|come comes came coming|take takes took taken taking|give gives gave given giving|know knows knew known knowing|think thinks thought thinking|find finds found finding|feel feels felt feeling|leave leaves left leaving|make makes made making|tell tells told telling|speak speaks spoke spoken speaking|write writes wrote written writing|read reads reading|hear hears heard hearing|sit sits sat sitting|stand stands stood standing|begin begins began begun beginning|bring brings brought bringing|keep keeps kept keeping|hold holds held holding|meet meets met meeting|run runs ran running|draw draws drew drawn drawing|drive drives drove driven driving|break breaks broke broken breaking|bear bears bore borne bearing|fall falls fell fallen falling|grow grows grew grown growing|lose loses lost losing|send sends sent sending|spend spends spent spending|teach teaches taught teaching|seek seeks sought seeking|choose chuse chooses chuses chose chosen choosing chusing|show shew shows shews showed shewed shown shewn showing shewing|eat eats ate eaten eating|drink drinks drank drunk drinking|forget forgets forgot forgotten forgetting|forgive forgives forgave forgiven forgiving|rise rises rose risen rising|sing sings sang sung singing|wear wears wore worn wearing|man men|woman women|child children|foot feet|wife wives|life lives|good better best|bad worse worst|mouse mice|tooth teeth`
    .split('|').map(x => x.split(' '));
  // Pairs the spelling rules would join by mistake.
  const FALSE_BASE = new Set('evening morning during nothing something anything everything wedding being thing bring spring string king ring sing wing hundred indeed speed proceed exceed succeed news always besides perhaps princess business need seed feed deed'.split(' '));
  const inflect = b => {
    const out = [b + 's', b + 'ed', b + 'ing'];
    if (/(s|x|z|ch|sh|o)$/.test(b)) out.push(b + 'es');
    if (/[^aeiou]y$/.test(b)) out.push(b.slice(0, -1) + 'ies', b.slice(0, -1) + 'ied');
    if (/e$/.test(b)) out.push(b + 'd', b.slice(0, -1) + 'ing');
    if (/[^aeiou][aeiou][bdglmnprt]$/.test(b)) out.push(b + b.slice(-1) + 'ed', b + b.slice(-1) + 'ing');
    return out;
  };
  function forms(word) {
    const found = new Set();
    for (const set of IRREGULAR) if (set.includes(word)) set.forEach(f => found.add(f));
    if (!found.size) {
      const bases = [word];
      if (!FALSE_BASE.has(word)) for (const suffix of ['s', 'es', 'd', 'ed', 'ing', 'ies', 'ied']) {
        if (!word.endsWith(suffix)) continue;
        const stem = word.slice(0, -suffix.length);
        for (const b of [stem, stem + 'e', stem + 'y', stem.slice(0, -1)])
          if (b.length > 2 && has(b) && inflect(b).includes(word)) bases.push(b);
      }
      for (const b of bases) { found.add(b); inflect(b).forEach(f => FALSE_BASE.has(f) || found.add(f)); }
    }
    found.delete(word);
    return [...found].filter(has).sort((a, b) => get(b).count - get(a).count);
  }

  // Sentences containing any of these words.
  function linesWith(list) {
    const all = new Set();
    for (const w of list) if (has(w)) for (const s of get(w).at) all.add(s);
    return [...all].sort((a, b) => a - b);
  }
  // Sentences containing these words side by side, and how often that happens.
  function phrase(list) {
    if (!list.every(has)) return { lines: [], count: 0 };
    const want = list.map(w => ids.get(w));
    const rarest = list.reduce((a, b) => get(b).count < get(a).count ? b : a);
    const lines = []; let count = 0;
    for (const s of get(rarest).at) {
      let hits = 0;
      for (let i = offset[s]; i + want.length <= offset[s + 1]; i++)
        if (want.every((id, k) => stream[i + k] === id)) hits++;
      if (hits) { lines.push(s); count += hits; }
    }
    return { lines, count };
  }
  // "agree*" -> every word that starts that way.
  function matching(pattern) {
    const re = new RegExp('^' + pattern.split('*').map(p => normal(p).replace(/[^\p{L}\p{N}']/gu, '')).join('.*') + '$', 'u');
    return words.filter(w => re.test(w.word)).sort((a, b) => b.count - a.count).map(w => w.word);
  }
  // Closest spellings, for a word that isn't in the books.
  function near(word) {
    const dist = (a, b) => {
      let row = [...Array(b.length + 1).keys()];
      for (let i = 1; i <= a.length; i++) {
        const next = [i];
        for (let j = 1; j <= b.length; j++) next[j] = Math.min(next[j - 1] + 1, row[j] + 1, row[j - 1] + (a[i - 1] !== b[j - 1]));
        row = next;
      }
      return row[b.length];
    };
    return words.filter(w => Math.abs(w.word.length - word.length) < 3).map(w => [dist(word, w.word), w])
      .filter(([d]) => d <= Math.max(1, Math.min(3, word.length / 3)))
      .sort((a, b) => a[0] - b[0] || b[1].count - a[1].count).slice(0, 8).map(x => x[1].word);
  }
  return { books, sents, words, has, get, forms, linesWith, phrase, matching, near, normal, tokens, TOKEN, total: stream.length };
};
