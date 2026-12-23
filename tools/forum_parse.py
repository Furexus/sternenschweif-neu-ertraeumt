"""Wandelt das Roh-HTML aus extracted/forum/html in extracted/forum/threads/<tid>.md (ein Thread je Datei)
plus extracted/forum/index.tsv (tid, Titel, Beitraege, Zeichen)."""
import html as H, re
from pathlib import Path

root = Path(__file__).resolve().parent.parent / "extracted" / "forum"
src, dst = root / "html", root / "threads"
dst.mkdir(exist_ok=True)

def text(frag):
    frag = re.sub(r"<blockquote[^>]*>", "\n> [Zitat] ", frag)
    frag = re.sub(r"</blockquote>", "\n", frag)
    frag = re.sub(r"<br\s*/?>", "\n", frag)
    frag = re.sub(r"<img[^>]*alt=\"([^\"]*)\"[^>]*>", r"\1", frag)
    frag = re.sub(r"<[^>]+>", "", frag)
    return re.sub(r"\n{3,}", "\n\n", H.unescape(frag)).strip()

tids = sorted({int(re.match(r"t(\d+)_", p.name).group(1)) for p in src.glob("t*_p1.html")})
rows = []
for t in tids:
    parts = sorted(src.glob(f"t{t}_p*.html"), key=lambda p: int(re.search(r"_p(\d+)", p.name).group(1)))
    title, posts = "", []
    for p in parts:
        h = p.read_text(encoding="utf-8")
        if not title:
            title = re.sub(r"\s*-\s*Crystals.*$", "", H.unescape(re.search(r"<title>(.*?)</title>", h, re.S).group(1))).strip()
        for blk in re.split(r'<div class="post classic', h)[1:]:
            a = re.search(r'class="largetext">(.*?)</strong>', blk, re.S)
            author = text(a.group(1)) if a else "?"
            d = re.search(r'class="post_date">([^<]*)', blk)
            b = re.search(r'class="post_body[^"]*" id="pid_\d+">(.*?)</div>\s*(?:<!-- |<div class="post_meta)', blk, re.S)
            posts.append((author, d.group(1).strip() if d else "", text(b.group(1)) if b else ""))
    md = [f"# {title}  (tid {t})\n"] + [f"## {a} - {d}\n{b}\n" for a, d, b in posts]
    body = "\n".join(md)
    (dst / f"{t}.md").write_text(body, encoding="utf-8")
    rows.append((t, title, len(posts), len(body)))
(root / "index.tsv").write_text("\n".join("\t".join(map(str, r)) for r in rows), encoding="utf-8")
print(len(rows), "Threads,", sum(r[2] for r in rows), "Beitraege,", sum(r[3] for r in rows), "Zeichen")
