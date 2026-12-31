// The saved words. Kept in this browser, and on the claude.ai page also in the page's own
// private store, so laptop and phone show the same list.
globalThis.AustenStudy = function (changed) {
  const KEY = 'austen-study';
  // word -> {word, known, added, wait}; "wait" means not yet in the shared store. "gone" holds unsent removals.
  let list = new Map(), gone = new Set(), db = null, ready = false, trouble = false, queue = Promise.resolve();
  try { const s = JSON.parse(localStorage.getItem(KEY)); s.list.forEach(x => list.set(x.word, x)); gone = new Set(s.gone); } catch {}
  const keep = () => { try { localStorage.setItem(KEY, JSON.stringify({ list: [...list.values()], gone: [...gone] })); } catch {} };
  const path = w => 'words/' + w.replace(/[^a-z0-9]/g, '_');

  function send() {
    if (!db || !ready) return;
    queue = queue.then(async () => {
      for (const x of [...list.values()]) if (x.wait) {
        await db.doc(path(x.word)).set({ word: x.word, known: x.known, added: x.added });
        const now = list.get(x.word); if (now === x) { list.set(x.word, { ...x, wait: false }); }
      }
      for (const w of [...gone]) { await db.doc(path(w)).delete(); gone.delete(w); }
      trouble = false; keep();
    }).catch(() => { trouble = true; changed(); });
  }
  (async () => {
    db = await globalThis.claude?.use?.('db') || null;
    if (!db) return;
    db.collection('words').onSnapshot(snap => {
      if (snap.metadata?.fromCache) return;
      const next = new Map();
      for (const d of snap.docs) { const x = d.data(); if (typeof x.word === 'string' && !gone.has(x.word)) next.set(x.word, { word: x.word, known: !!x.known, added: +x.added || 0, wait: false }); }
      for (const x of list.values()) if (x.wait) next.set(x.word, x);
      list = next; const first = !ready; ready = true; keep(); if (first) send(); changed();
    }, () => { trouble = true; changed(); });
  })().catch(() => {});

  return {
    has: w => list.has(w), get: w => list.get(w),
    all: () => [...list.values()].sort((a, b) => b.added - a.added),
    put(word, known) { list.set(word, { word, known, added: list.get(word)?.added || Date.now(), wait: true }); gone.delete(word); keep(); send(); changed(); },
    drop(word) { list.delete(word); gone.add(word); keep(); send(); changed(); },
    where: () => trouble ? 'Saved in this browser. It could not reach your shared list just now.' : ready ? 'Saved to this page, so you see the same list on your laptop and phone.' : 'Saved in this browser only.',
  };
};
