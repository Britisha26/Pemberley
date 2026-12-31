"""Make site/meanings.js: WordNet definitions for the words in the books.

Usage: python build_meanings.py path/to/wordnet   (the unzipped WordNet 3.0 folder)
Words are read from glossary.csv. Notes in site/notes.js still come first in the app.
"""
import csv, json, re, sys
from collections import defaultdict
from pathlib import Path
HERE = Path(__file__).resolve().parent
WN = Path(sys.argv[1])
POS = {"noun": "n", "verb": "v", "adj": "adj", "adv": "adv"}
index, data, exc = {}, {}, {}
for pos in POS:
    data[pos] = (WN / f"data.{pos}").read_bytes()
    index[pos] = {}
    for line in (WN / f"index.{pos}").read_text("latin1").splitlines():
        if not line.startswith(" "):
            f = line.split(); index[pos][f[0]] = [int(x) for x in f[-int(f[2]):]]
    exc[pos] = dict(l.split()[:2] for l in (WN / f"{pos}.exc").read_text("latin1").splitlines() if l.strip())
uses = defaultdict(int)   # how often WordNet's tagged texts use each sense
for line in (WN / "index.sense").read_text("latin1").splitlines():
    key, off, _, n = line.split()
    lemma, rest = key.split("%")
    uses[lemma, {"1": "noun", "2": "verb", "3": "adj", "4": "adv", "5": "adj"}[rest[0]], int(off)] += int(n)
RULES = {"noun": [("ses", "s"), ("xes", "x"), ("zes", "z"), ("ches", "ch"), ("shes", "sh"), ("men", "man"), ("ies", "y"), ("s", "")],
         "verb": [("ies", "y"), ("es", "e"), ("es", ""), ("s", ""), ("ed", "e"), ("ed", ""), ("ing", "e"), ("ing", "")],
         "adj": [("er", ""), ("est", ""), ("er", "e"), ("est", "e")], "adv": []}
# Older spellings Austen (or her printers) used.
OLD = {"chuse": "choose", "chuses": "choose", "chusing": "choose", "shew": "show", "shews": "show", "shewed": "show", "shewn": "show",
       "shewing": "show", "surprize": "surprise", "surprized": "surprise", "stile": "style", "connexion": "connection", "connexions": "connection",
       "beautifull": "beautiful", "freindship": "friendship", "freind": "friend", "freinds": "friend", "greived": "grieve", "intreat": "entreat",
       "intreated": "entreat", "intreaty": "entreaty", "intreaties": "entreaty", "teaze": "tease", "teazing": "tease", "teazed": "tease",
       "sopha": "sofa", "ancle": "ankle", "develope": "develop", "expence": "expense", "expences": "expense", "extasy": "ecstasy",
       "neice": "niece", "recal": "recall", "gulph": "gulf", "cloaths": "clothes", "dropt": "drop", "stopt": "stop", "burthen": "burden"}
# Little grammar words WordNet leaves out or answers with chemistry.
SKIP = set("""a an the i me my he him his she her hers it its we us our you your they them their this that these those who whom whose which what
and or but nor if as at by for from in into of off on out over to up with was is are am be been were has had have having do did does so than then
there here how when where why no not will would shall should can could may might must thou thee thy ye own such any some all mr mrs st""".split())

# Senses Austen could not have meant.
MODERN = re.compile(r"\b(baseball|base on balls|batter|pitcher|(?:American )?football|basketball|golf|tennis|computer|computing|software|electronic|television|radio|film|movie|airplane|aircraft|telephone|automobile|United States|nuclear)\b", re.I)

def bases(word, pos):
    yield word
    if word in exc[pos]: yield exc[pos][word]
    for end, new in RULES[pos]:
        if word.endswith(end) and len(word) - len(end) > 1:
            stem = word[:-len(end)] + new
            yield stem
            if end in ("ed", "ing") and not new and len(stem) > 3 and stem[-1] == stem[-2]: yield stem[:-1]

def gloss(pos, off):
    line = data[pos][off:data[pos].index(b"\n", off)].decode("latin1")
    text = re.split(r';\s*"', line.split(" | ", 1)[1])[0].strip()
    return text

def look(word):
    word = OLD.get(word, word)
    for alt in (word, re.sub(r"our(?=$|ed$|s$|ing$|able$|ably$|ite$|ites$)", "or", word)):
        senses = []
        for pos in POS:
            for base in bases(alt, pos):
                if base in index[pos]:
                    senses += [(uses[base, pos, off], -rank, base, pos, off) for rank, off in enumerate(index[pos][base])]
                    break
        if senses:
            exact = [s for s in senses if s[2] == alt]
            # Irregular past tenses: "saw" is see before it is a tool.
            root = exc["verb"].get(alt)
            if root and root != alt and root in index["verb"]:
                past = [(uses[root, "verb", o], -k, root, "verb", o) for k, o in enumerate(index["verb"][root])]
                past.sort(key=lambda s: (-s[0], -s[1]))
                rest = sorted((s for s in senses if s[2] == alt and s[3] != "verb"), key=lambda s: (-s[0], -s[1]))
                senses = past[:2] + [s for s in rest[:1] if s[0]]
                return [[s[2] if s[2] != word else "", POS[s[3]], gloss(s[3], s[4])] for s in senses]
            # A word listed under its own spelling beats a guess at its root.
            if exact and max(exact)[0] > 0: senses = [s for s in senses if s[2] == alt or s[0] > 2 * max(exact)[0]]
            senses.sort(key=lambda s: (-s[0], -s[1]))
            old = [s for s in senses if not MODERN.search(gloss(s[3], s[4]))]
            senses = old or senses
            return [([s[2]] if s[2] != word else [""]) + [POS[s[3]], gloss(s[3], s[4])] for s in senses[:3]]

rows = list(csv.DictReader(open(HERE / "glossary.csv", encoding="utf-8-sig")))
out, missing = {}, []
for r in rows:
    w = r["word"]
    if r["name"] or w in SKIP or len(w) < 2: continue
    found = look(w)
    if found: out[w] = found
    else: missing.append(w)
notice = (WN / "LICENSE").read_text("latin1").replace("*/", "").rstrip()
(HERE / "site" / "meanings.js").write_text("/*\nMeanings from WordNet 3.0, shortened to the main senses.\n\n" + "\n".join(l.rstrip() for l in notice.splitlines()) +
  "\n*/\n// word: [[root if different, part of speech, meaning], ...]\nglobalThis.AUSTEN_MEANINGS = {\n" +
  "\n".join(f"{json.dumps(k)}:{json.dumps(v, ensure_ascii=False, separators=(',', ':'))}," for k, v in out.items()) + "\n};\n", "utf8")
words = sum(1 for r in rows if not r["name"])
print(f"{len(out)} of {words} words have meanings; not found: {len(missing)}")
if "-v" in sys.argv:
    print(" ".join(missing[::6]))
    for w in "sensible found rose lay thought felicity walked shew countenance endeavour odious pique better left saw felt morning evening pretty ankle solicitude living elegant bosom gay".split(): print(w, out.get(w))
