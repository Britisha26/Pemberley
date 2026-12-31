"""Draws site/flowers.svg: clusters of four-petalled blossoms among dark leaves."""
import math, random
from pathlib import Path
random.seed(1811)
RUST = ["#3b1c13", "#6a321e", "#8d3b20", "#b04c28", "#c9633a"]
GOLD = ["#5a4230", "#906b4e", "#b08560", "#cda274", "#e3c196"]
out = []
def leaf(x, y, size, turn, tone):
    out.append(f'<use href="#l" transform="translate({x:.0f} {y:.0f}) rotate({turn:.0f}) scale({size:.2f})" fill="{tone}"/>')
def cluster(cx, cy, r, tones, dim=0):
    for k in range(7):
        a = k * 51 + random.uniform(-14, 14)
        leaf(cx + math.cos(math.radians(a)) * r * .55, cy + math.sin(math.radians(a)) * r * .5, r / 95 * random.uniform(.8, 1.15), a, random.choice(["#1b211e", "#232a25", "#2a2f28", "#332d24"]))
    spots = []
    for k in range(int(r * .95)):
        d = math.sqrt((k + .5) / (r * .95)); a = k * 2.39996
        spots.append((d, cx + math.cos(a) * d * r * .92, cy + math.sin(a) * d * r * .74))
    for d, x, y in sorted(spots, reverse=True):
        light = (1 - d) * 2.2 + (cy - y) / r * 1.5 + (cx - x) / r * .7 + 1.5 + random.uniform(-.7, .7) - dim
        tone = tones[max(0, min(4, round(light)))]
        out.append(f'<use href="#f" transform="translate({x:.0f} {y:.0f}) rotate({random.randint(0, 89)}) scale({r / 100 * random.uniform(.85, 1.15):.2f})" fill="{tone}"/>')
for _ in range(60):
    leaf(random.uniform(380, 1600), random.uniform(0, 560), random.uniform(.6, 1.3), random.uniform(0, 360), random.choice(["#141816", "#181d1a", "#1b211e"]))
for c in [(760, 70, 58, RUST, 1.6), (1010, 40, 66, GOLD, 1.5), (850, 400, 62, GOLD, 1.5), (1330, 60, 78, RUST, .8), (1120, 455, 84, RUST, .6),
          (1560, 170, 92, GOLD, .5), (1010, 235, 92, RUST, .1), (1235, 260, 112, GOLD, 0), (1450, 390, 128, RUST, 0)]:
    cluster(*c)
Path(__file__).with_name("site").joinpath("flowers.svg").write_text(
 '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 520" preserveAspectRatio="xMaxYMid slice"><defs>'
 '<g id="f"><path d="M0 0C-9-5-9-18 0-20C9-18 9-5 0 0C5-9 18-9 20 0C18 9 5 9 0 0C9 5 9 18 0 20C-9 18-9 5 0 0C-5 9-18 9-20 0C-18-9-5-9 0 0"/><circle r="2.6" fill="#0f1110" opacity=".55"/></g>'
 '<g id="l"><path d="M0 0C22-30 70-32 108 0C70 32 22 30 0 0"/><path d="M6 0H98" stroke="#0f1110" stroke-width="2" opacity=".6"/></g></defs>'
 '<path fill="#0f1110" d="M0 0h1600v520H0z"/>' + "".join(out) + "</svg>", "utf8")
