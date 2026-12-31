{
  const $ = id => document.getElementById(id);
  const esc = s => String(s).replace(/[&<>"']/g, c => `&#${c.charCodeAt(0)};`);
  const n = (x, one, many = one + 's') => `${x.toLocaleString()} ${x === 1 ? one : many}`;
  const E = AustenEngine(AUSTEN_BOOKS), NOTES = AUSTEN_NOTES, MEANS = AUSTEN_MEANINGS;
  const STEP = 40, WORDS = 150;
  const KIND = { n: 'noun', v: 'verb', adj: 'adjective', adv: 'adverb' };
  const means = w => (Object.hasOwn(MEANS, w) ? MEANS[w] : []).map(([root, kind, text]) => `<li><i>${KIND[kind]}</i>${root ? ` (from <a href="#word-${encodeURIComponent(root)}">${esc(root)}</a>)` : ''} ${esc(text)}</li>`).join('');
  const brief = w => (Object.hasOwn(NOTES, w) ? NOTES[w] : Object.hasOwn(MEANS, w) ? MEANS[w][0][2] : '');
  // What is on screen: the searched words, which extra forms are switched on, and the book filter.
  let view = null, shown = STEP;

  const marked = (text, v) => {
    const found = [...text.matchAll(E.TOKEN)], hit = new Set();
    if (v.phrase) for (let i = 0; i + v.phrase.length <= found.length; i++) {
      if (v.phrase.every((w, k) => E.normal(found[i + k][0]) === w)) v.phrase.forEach((_, k) => hit.add(i + k));
    } else found.forEach((m, i) => v.on.has(E.normal(m[0])) && hit.add(i));
    let out = '', at = 0;
    found.forEach((m, i) => { if (hit.has(i)) { out += esc(text.slice(at, m.index)) + `<mark>${esc(m[0])}</mark>`; at = m.index + m[0].length; } });
    return out + esc(text.slice(at));
  };

  const place = s => `${E.books[s.book].chapters[s.chapter].name}, ${s.number ? 'paragraph ' + s.number : 'title'}`;

  function open(query) {
    const list = E.tokens(query).map(E.normal);
    $('q').value = query;
    view = { query, book: -1, on: new Set(), options: [], phrase: null };
    if (query.includes('*') && !/\s/.test(query)) { view.options = E.matching(query); view.on = new Set(view.options); }
    else if (list.length > 1) view.phrase = list;
    else if (list.length) { view.on = new Set(list); view.options = E.has(list[0]) ? [list[0], ...E.forms(list[0])] : []; }
    draw();
  }

  function draw() {
    shown = STEP;
    const v = view, on = [...v.on].filter(E.has);
    const res = v.phrase ? E.phrase(v.phrase) : { lines: E.linesWith(on), count: on.reduce((t, w) => t + E.get(w).count, 0) };
    v.lines = res.lines;
    const none = !res.lines.length, single = !v.phrase && !v.query.includes('*');
    $('head').textContent = v.query;
    const note = single && NOTES[E.normal(E.tokens(v.query)[0] || '')];
    const wiki = single && !none ? `<a href="https://en.wiktionary.org/wiki/${encodeURIComponent(E.normal(E.tokens(v.query)[0]))}#English" target="_blank" rel="noopener">Look it up in Wiktionary</a>` : '';
    $('note').innerHTML = (note ? `In Austen: ${esc(note)}. ` : '') + wiki;
    $('cols').hidden = none;
    const word = single ? E.normal(E.tokens(v.query)[0] || '') : '';
    $('means').innerHTML = none || !word ? '' : means(word);
    v.word = none ? '' : word; saveButton();
    if (none) {
      const near = single && v.query ? E.near(E.normal(E.tokens(v.query)[0] || '')) : [];
      $('sum').textContent = !on.length && v.options.length ? 'Choose at least one form.' : `Austen never uses this in these books.${near.length ? ' Did you mean:' : ''}`;
      if (!v.options.length) { $('forms').innerHTML = near.map(w => `<button data-go="${esc(w)}">${esc(w)}</button>`).join(''); return; }
    } else $('sum').textContent = `Used ${n(res.count, 'time')} in ${n(res.lines.length, 'sentence')}.`;
    $('forms').innerHTML = v.options.length > 1 ? v.options.slice(0, 40).map(w => `<button data-form="${esc(w)}" aria-pressed="${v.on.has(w)}">${esc(w)} ${E.get(w).count}</button>`).join('') : '';
    const per = E.books.map(() => 0); res.lines.forEach(s => per[E.sents[s].book]++);
    const top = Math.max(...per, 1);
    if (v.book >= 0 && !per[v.book]) v.book = -1;
    $('books').innerHTML = `<button class="bar" data-book="-1" aria-pressed="${v.book < 0}"><span>All books</span><span>${res.lines.length.toLocaleString()}</span></button>` +
      E.books.map((b, i) => `<button class="bar" data-book="${i}" aria-pressed="${v.book === i}" ${per[i] ? '' : 'disabled'}><span>${esc(b.title)}</span><span>${per[i]}</span><i><b style="width:${per[i] / top * 100}%"></b></i></button>`).join('');
    drawLines();
  }

  function drawLines() {
    const all = view.lines.filter(s => view.book < 0 || E.sents[s].book === view.book);
    $('lines').innerHTML = all.slice(0, shown).map(id => {
      const s = E.sents[id], b = E.books[s.book];
      const long = b.chapters[s.chapter].pars[s.par].length > 1;
      return `<li data-s="${id}"><p>${marked(s.text, view)}</p><div class="where"><span><cite>${esc(b.title)}</cite>, ${esc(place(s))}</span>${long ? '<button data-par aria-expanded="false">Show paragraph</button>' : ''}</div></li>`;
    }).join('');
    $('moreLines').hidden = all.length <= shown;
    $('moreLines').textContent = `Show more (${(all.length - shown).toLocaleString()} left)`;
  }

  // Glossary
  const AZ = new Intl.Collator('en'), glossWords = E.words.filter(w => /^[a-z]/.test(w.word)).sort((a, b) => AZ.compare(a.word, b.word));
  let letter = '', gshown = WORDS;
  $('letters').innerHTML = [...'abcdefghijklmnopqrstuvwxyz'].map(l => `<button data-l="${l}" aria-pressed="false" aria-label="Words starting with ${l.toUpperCase()}">${l.toUpperCase()}</button>`).join('');
  function gloss() {
    const f = E.normal($('gq').value.trim()), sort = $('gsort').value;
    const list = glossWords.filter(w => (!letter || w.word[0] === letter) && (!f || w.word.includes(f)) && (!$('gnote').checked || NOTES[w.word]) && ($('gname').checked || !w.name));
    if (sort !== 'az') list.sort((a, b) => (sort === 'most' ? b.count - a.count : a.count - b.count));
    $('gsum').textContent = `${n(list.length, 'word')}. Choose one to see every sentence that uses it.`;
    $('words').innerHTML = list.slice(0, gshown).map(w => `<li><a href="#word-${encodeURIComponent(w.word)}"><b>${esc(w.word)}</b><span class="soft def">${esc(brief(w.word))}</span><span class="soft">${n(w.count, 'time')}</span></a></li>`).join('');
    $('moreWords').hidden = list.length <= gshown;
    document.querySelectorAll('#letters button').forEach(b => b.setAttribute('aria-pressed', b.dataset.l === letter));
  }

  // Study list
  const LIST = AustenStudy(() => { saveButton(); if (!$('studyPane').hidden) study(); });
  let card = '', turn = 0;
  function saveButton() {
    const w = view?.word || '', on = LIST.has(w);
    $('save').hidden = !w; $('save').setAttribute('aria-pressed', on); $('save').textContent = on ? 'Saved' : 'Save word';
  }
  function study() {
    const all = LIST.all(), todo = all.filter(x => !x.known);
    $('ssum').textContent = all.length ? `${n(all.length, 'word')} saved, ${todo.length} still to learn.` : 'Nothing saved yet. Open any word and choose Save word; it will appear here with its meaning and a card to test yourself.';
    if (!todo.some(x => x.word === card)) { card = todo.length ? todo[turn % todo.length].word : ''; flip(false); }
    $('card').hidden = !card;
    $('saved').innerHTML = all.map(x => `<li><a href="#word-${encodeURIComponent(x.word)}">${esc(x.word)}</a><span class="soft def">${esc(brief(x.word))}</span><button data-known="${esc(x.word)}">${x.known ? 'Learn again' : 'Mark known'}</button><button data-drop="${esc(x.word)}" aria-label="Remove ${esc(x.word)}">Remove</button></li>`).join('');
    $('where').textContent = all.length ? LIST.where() : '';
  }
  function flip(show) {
    if (!card || !E.has(card)) return;
    const at = E.get(card).at, s = E.sents[at[turn % at.length]], b = E.books[s.book];
    $('cword').textContent = card;
    $('cline').innerHTML = marked(s.text, { on: new Set([card]) });
    $('cwhere').textContent = `${b.title}, ${place(s)}`;
    const note = Object.hasOwn(NOTES, card) ? `<p>In Austen: ${esc(NOTES[card])}.</p>` : '';
    $('cback').innerHTML = show ? note + `<ul class="means">${means(card)}</ul>` || '' : '';
    if (show && !$('cback').textContent) $('cback').textContent = 'No meaning on file. Open the word to look it up in Wiktionary.';
    $('cshow').hidden = show;
  }
  $('save').addEventListener('click', () => LIST.has(view.word) ? LIST.drop(view.word) : LIST.put(view.word, false));
  $('cshow').addEventListener('click', () => flip(true));
  $('cagain').addEventListener('click', () => { const todo = LIST.all().filter(x => !x.known); turn++; card = todo[(todo.findIndex(x => x.word === card) + 1) % todo.length].word; flip(false); });
  $('cknow').addEventListener('click', () => { turn++; LIST.put(card, true); });

  function route() {
    let h = location.hash.slice(1); try { h = decodeURIComponent(h); } catch {}
    const g = h === 'glossary', st = h === 'study';
    $('wait').hidden = true; $('gloss').hidden = !g; $('studyPane').hidden = !st; $('result').hidden = g || st;
    for (const [id, now] of [['tabGloss', g], ['tabStudy', st], ['tabFind', !g && !st]]) now ? $(id).setAttribute('aria-current', 'page') : $(id).removeAttribute('aria-current');
    if (g) gloss();
    else if (st) study();
    else { const q = h.startsWith('word-') ? h.slice(5).replace(/-/g, ' ') : 'sensible'; if (!view || view.query !== q) open(q); $('tabFind').href = '#word-' + encodeURIComponent(q.replace(/ /g, '-')); }
  }
  const go = q => {
    q = q.trim().toLowerCase().replace(/[^\p{L}\p{N}'’*]+/gu, ' ').trim(); if (!q) return;
    const hash = '#word-' + encodeURIComponent(q.replace(/ /g, '-'));
    if (location.hash === hash) route(); else location.hash = hash;
  };

  $('find').addEventListener('submit', e => { e.preventDefault(); go($('q').value); $('q').blur(); });
  addEventListener('hashchange', () => { route(); scrollTo(0, 0); });
  document.addEventListener('click', e => {
    const b = e.target.closest('button'); if (!b) return; const d = b.dataset;
    if (d.go) go(d.go);
    else if (d.known) LIST.put(d.known, !LIST.get(d.known).known);
    else if (d.drop) LIST.drop(d.drop);
    else if (d.form) { view.on.has(d.form) ? view.on.delete(d.form) : view.on.add(d.form); draw(); }
    else if (d.book) { view.book = +d.book; draw(); }
    else if (d.l) { letter = letter === d.l ? '' : d.l; gshown = WORDS; gloss(); }
    else if ('par' in d) {
      const li = b.closest('li'), id = +li.dataset.s, s = E.sents[id], opened = li.classList.toggle('open');
      const par = E.books[s.book].chapters[s.chapter].pars[s.par];
      li.querySelector('p').innerHTML = opened ? par.map(t => t === s.text ? `<span>${marked(t, view)}</span>` : esc(t)).join(' ') : marked(s.text, view);
      b.textContent = opened ? 'Show sentence only' : 'Show paragraph'; b.setAttribute('aria-expanded', opened);
    }
  });
  $('moreLines').addEventListener('click', () => { shown += STEP * 2; drawLines(); });
  $('moreWords').addEventListener('click', () => { gshown += WORDS * 2; gloss(); });
  for (const id of ['gq', 'gsort', 'gnote', 'gname']) $(id).addEventListener('input', () => { gshown = WORDS; gloss(); });
  route();

  // On a web address of your own, this makes the site installable and usable offline.
  if (/^https?:$/.test(location.protocol) && self === top && !/claude/.test(location.hostname)) {
    document.head.append(Object.assign(document.createElement('link'), { rel: 'manifest', href: 'manifest.webmanifest' }));
    document.head.append(Object.assign(document.createElement('link'), { rel: 'apple-touch-icon', href: 'icon-180.png' }));
    navigator.serviceWorker?.register('sw.js').catch(() => {});
  }
}
