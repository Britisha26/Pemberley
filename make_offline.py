"""Pack the whole site into one file, austen-offline.html, that opens without internet."""
import base64, re
from pathlib import Path
site = Path(__file__).resolve().parent / "site"
page = (site / "index.html").read_text("utf8")
def inline(m):
    code = (site / m[1]).read_text("utf8")
    assert "</script" not in code.lower()
    return f"<script>\n{code}\n</script>"
page, n = re.subn(r'<script src="([\w.]+)" defer></script>', inline, page)
assert n == 6
art = base64.b64encode((site / "flowers.svg").read_bytes()).decode()
page = page.replace("url(flowers.svg)", "var(--art)").replace("<style>\n:root{", f"<style>\n:root{{--art:url(data:image/svg+xml;base64,{art});", 1)
assert "flowers.svg" not in page
(site.parent / "austen-offline.html").write_text(page, "utf8")
print("austen-offline.html written")
