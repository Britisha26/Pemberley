"""Turn JaneAusten.epub into site/data.js: books > chapters > paragraphs > sentences.

Usage:  python build.py [path/to/JaneAusten.epub]
"""
import html, json, re, sys, zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
EPUB = Path(sys.argv[1]) if len(sys.argv) > 1 else HERE.parent / "JaneAusten.epub"

# Files (by position in the epub's reading order) that open each book.
BOOKS = {2: "Sense and Sensibility", 54: "Pride and Prejudice", 117: "Mansfield Park",
         167: "Emma", 227: "Northanger Abbey", 261: "Persuasion", 287: "Lady Susan",
         331: "The Watsons", 334: "Sanditon", 348: "Juvenilia"}
# The juvenilia is a run of tiny works, some split over several files.
WORKS = {351: "Frederic & Elfrida", 357: "Jack & Alice", 368: "The Beautifull Cassandra",
         371: "Amelia Webster", 372: "The Visit", 373: "The Adventures of Mr. Harley",
         374: "To Miss Jane Anna Elizabeth Austen", 375: "A Beautiful Description",
         376: "The Three Sisters", 377: "Love and Friendship", 378: "Leslie Castle",
         379: "The History of England", 381: "The Female Philosopher",
         382: "A Letter from a Young Lady", 384: "A Tour through Wales",
         385: "Catharine, or the Bower", 386: "Evelyn", 387: "Henry and Eliza",
         389: "Plan of a Novel", 390: "Light Verse", 391: "An Evening Prayer",
         392: "Poetry", 393: "Ode to Pity"}

UNITS = dict(zip("one two three four five six seven eight nine ten eleven twelve thirteen "
                 "fourteen fifteen sixteen seventeen eighteen nineteen".split(), range(1, 20)))
TENS = {"twenty": 20, "thirty": 30, "forty": 40, "fourty": 40, "fifty": 50, "sixty": 60}
ORD = dict(zip("first second third fourth fifth sixth seventh eighth ninth".split(), range(1, 10)))


def clean(fragment):
    text = html.unescape(re.sub(r"<[^>]+>", "", re.sub(r"<br\s*/?>", " ", fragment)))
    return re.sub(r"\s+", " ", text).strip()


def chapter_name(heading):
    words = heading.lower().split()
    if words[:1] == ["chapter"]:
        n = sum(UNITS.get(w, 0) + TENS.get(w, 0) + ORD.get(w, 0) for w in words[1:])
        assert n, heading
        return f"Chapter {n}"
    return heading.capitalize()


ABBR = re.compile(r"(?:\b(?:Mr|Mrs|Messrs|Dr|St|Esq|Esqre|Revd|Rev|Capt|Col|Gen|Lieut|Hon|Sr|Jr|"
                  r"Servt|Obedt|Bart|viz|[A-HJ-Z])|&c)\.$")
END = re.compile(r"[.!?]+[”’\"')\]]*(?=\s+(?:[–-]\s*)*[“‘\"'(\[]*[A-Z0-9])")
WORD = re.compile(r"[^\W_]+(?:['’][^\W\d_]+)*")


def sentences(par):
    out, start = [], 0
    for m in END.finditer(par):
        if ABBR.search(par[start:m.end()]):
            continue
        piece = par[start:m.end()].strip()
        # Keep little exclamations ("Oh! Mr. Bennet, ...") with the sentence they open.
        if len(WORD.findall(piece)) <= 2 and piece[-1] in "!":
            continue
        out.append(piece)
        start = m.end()
    rest = par[start:].strip()
    if rest:
        if out and not WORD.search(rest):
            out[-1] += " " + rest
        else:
            out.append(rest)
    return [s for s in out if WORD.search(s)]


def main():
    z = zipfile.ZipFile(EPUB)
    opf = z.read("OEBPS/content.opf").decode("utf8")
    href = {}
    for tag in re.findall(r"<item\b[^>]*>", opf):
        href[re.search(r'\bid="([^"]*)"', tag)[1]] = re.search(r'href="([^"]*)"', tag)[1]
    spine = re.findall(r'<itemref[^>]*idref="([^"]*)"', opf)

    books, volume, work = [], None, None
    for i, ref in enumerate(spine):
        page = z.read("OEBPS/" + href[ref]).decode("utf8")
        body = page[page.find("<body"):]
        heads = [h for h in (clean(x) for x in re.findall(r"<h1.*?</h1>", body, re.S)) if h]
        head = heads[0] if heads else ""
        if i in BOOKS:
            books.append({"title": BOOKS[i], "chapters": []})
            volume = work = None
            continue
        if not books or head == "CONTENTS":
            continue
        if head.startswith("VOLUME"):
            volume = head.capitalize()
            continue
        if i in WORKS:
            work = WORKS[i]
        pars = [p for p in (clean(x) for x in re.findall(r"<p\b.*?</p>", body, re.S)) if p]
        pars = [p for p in pars if not re.fullmatch(r"H\d anchor", p)]  # stray label in the epub
        # In the juvenilia a heading may carry real text (subtitles, dedications).
        titled = bool(work and head and not head.startswith("CHAPTER"))
        if titled:
            pars.insert(0, head)
        pars = [s for s in map(sentences, pars) if s]
        if not pars:
            continue
        chapters = books[-1]["chapters"]
        if work:
            name = f"{work}, {chapter_name(head)}" if head.startswith("CHAPTER") else work
        else:
            name = chapter_name(head)
            if volume:
                name = f"{volume}, {name[0].lower()}{name[1:]}"
        if chapters and chapters[-1]["name"] == name:
            if titled: chapters[-1]["titles"].append(len(chapters[-1]["pars"]))
            chapters[-1]["pars"] += pars
        else:
            chapters.append({"name": name, "titles": [0] if titled else [], "pars": pars})

    dump = lambda x: json.dumps(x, ensure_ascii=False)
    lines = ["// Generated by build.py. books > chapters > paragraphs > sentences", "globalThis.AUSTEN_BOOKS = ["]
    for b in books:
        lines.append(f'{{"title":{dump(b["title"])},"chapters":[')
        for c in b["chapters"]:
            # "titles" lists the entries that are headings, so they aren't counted as paragraphs.
            titles = f'"titles":{dump(c["titles"])},' if c["titles"] else ""
            lines.append(f'{{"name":{dump(c["name"])},{titles}"pars":[')
            lines += [dump(p) + "," for p in c["pars"]]
            lines.append("]},")
        lines.append("]},")
    lines.append("];")
    (HERE / "site" / "data.js").write_text("\n".join(lines), "utf8")
    for b in books:
        sents = [s for c in b["chapters"] for p in c["pars"] for s in p]
        print(f'{b["title"]:24}{len(b["chapters"]):4} chapters {len(sents):6} sentences '
              f'{sum(len(WORD.findall(s)) for s in sents):7} words')


if __name__ == "__main__":
    main()
