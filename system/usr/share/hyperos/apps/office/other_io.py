"""Документы других программ для HyperWord: .odt, .rtf и старый .doc. Только чтение, сохраняем уже в .docx."""
import base64, html, re, subprocess, zipfile
import xml.etree.ElementTree as ET

NS = {"office": "urn:oasis:names:tc:opendocument:xmlns:office:1.0", "text": "urn:oasis:names:tc:opendocument:xmlns:text:1.0", "style": "urn:oasis:names:tc:opendocument:xmlns:style:1.0",
      "table": "urn:oasis:names:tc:opendocument:xmlns:table:1.0", "fo": "urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0", "draw": "urn:oasis:names:tc:opendocument:xmlns:drawing:1.0", "xlink": "http://www.w3.org/1999/xlink", "svg": "urn:oasis:names:tc:opendocument:xmlns:svg-compatible:1.0"}
def q(n): p, _, t = n.partition(":"); return "{%s}%s" % (NS[p], t)

def odt_html(path):
    with zipfile.ZipFile(path) as z:
        root = ET.fromstring(z.read("content.xml")); css = {}; lists = {}; par = {}
        try: styles = ET.fromstring(z.read("styles.xml"))
        except KeyError: styles = None
        for r in (styles, root):
            if r is None: continue
            for s in r.iter(q("style:style")):
                n = s.get(q("style:name")); par[n] = s.get(q("style:parent-style-name")); c = []
                for t in s.iter(q("style:text-properties")):
                    for a, f in (("fo:font-weight", "font-weight:%s"), ("fo:font-style", "font-style:%s"), ("fo:color", "color:%s"), ("fo:background-color", "background-color:%s"), ("fo:font-size", "font-size:%s"), ("style:font-name", "font-family:'%s'")):
                        v = t.get(q(a))
                        if v and v != "transparent" and "%" not in v: c.append(f % v.replace("'", ""))
                    if t.get(q("style:text-underline-style"), "none") != "none": c.append("text-decoration:underline")
                    if t.get(q("style:text-line-through-style"), "none") != "none": c.append("text-decoration:line-through")
                for t in s.iter(q("style:paragraph-properties")):
                    v = t.get(q("fo:text-align"))
                    if v: c.append("text-align:" + {"start": "left", "end": "right"}.get(v, v))
                css[n] = ";".join(c)
            for s in r.iter(q("text:list-style")): lists[s.get(q("style:name"))] = "ol" if s.find(q("text:list-level-style-number")) is not None else "ul"
        def look(n, k=0): return (look(par[n], k + 1) + ";" if par.get(n) and k < 8 else "") + css.get(n, "") if n else ""
        def st(e): c = look(e.get(q("text:style-name"))).strip(";"); return f' style="{html.escape(c)}"' if c else ""
        def kids(e, ol): return html.escape(e.text or "") + "".join(node(c, ol) + html.escape(c.tail or "") for c in e)
        def node(e, ol="ul"):
            t = e.tag
            if t == q("text:p"): return f"<p{st(e)}>{kids(e, ol) or '<br>'}</p>"
            if t == q("text:h"): n = min(6, int(e.get(q("text:outline-level"), "1") or 1)); return f"<h{n}{st(e)}>{kids(e, ol)}</h{n}>"
            if t == q("text:span"): return f"<span{st(e)}>{kids(e, ol)}</span>"
            if t == q("text:a"): return f'<a href="{html.escape(e.get(q("xlink:href"), ""))}">{kids(e, ol)}</a>'
            if t == q("text:s"): return "&nbsp;" * int(e.get(q("text:c"), "1"))
            if t == q("text:tab"): return "\t"
            if t == q("text:line-break"): return "<br>"
            if t == q("text:list"): k = lists.get(e.get(q("text:style-name")), ol); return f"<{k}>" + "".join(f"<li>{''.join(node(c, k) for c in i)}</li>" for i in e if i.tag == q("text:list-item")) + f"</{k}>"
            if t == q("table:table"):
                rows = "".join("<tr>" + "".join(f'<td colspan="{c.get(q("table:number-columns-spanned"), "1")}" rowspan="{c.get(q("table:number-rows-spanned"), "1")}">{"".join(node(x, ol) for x in c)}</td>' for c in r if c.tag == q("table:table-cell")) + "</tr>" for r in e.iter(q("table:table-row")))
                return f'<table border="1" cellspacing="0" cellpadding="5" width="100%">{rows}</table>'
            if t == q("draw:frame"):
                i = e.find(q("draw:image")); w = re.match(r"([\d.]+)(cm|in|mm|pt)?", e.get(q("svg:width"), "")); px = f' width="{round(float(w[1]) * {"cm": 37.8, "in": 96, "mm": 3.78, "pt": 1.333}.get(w[2], 37.8))}"' if w else ""
                if i is None: return "".join(node(c, ol) for b in e for c in b)
                h = i.get(q("xlink:href"), "")
                try: d = z.read(h[2:] if h.startswith("./") else h)
                except KeyError: return ""
                return f'<img{px} src="data:image/{h.rpartition(".")[2].lower().replace("jpg", "jpeg")};base64,{base64.b64encode(d).decode()}">'
            if t in (q("text:note"), q("office:annotation"), q("text:tracked-changes"), q("text:sequence-decls")): return ""
            return kids(e, ol)
        body = root.find(f"{q('office:body')}/{q('office:text')}")
        if body is None: raise ValueError("content.xml")
        return "<html><body>" + "".join(node(c) for c in body) + "</body></html>"

SKIP = {"fonttbl", "colortbl", "stylesheet", "info", "pict", "object", "header", "footer", "headerl", "headerr", "footerl", "footerr", "themedata", "colorschememapping", "latentstyles", "datastore", "generator", "listtable", "listoverridetable", "rsidtbl", "xmlnstbl"}
def rtf_html(path):
    b = open(path, "rb").read().decode("latin-1")
    if not b.startswith("{\\rtf"): raise ValueError("RTF")
    cp = "cp" + (re.search(r"\\ansicpg(\d+)", b) or [0, "1251"])[1]; out = []; stack = []; st = {"b": 0, "i": 0, "ul": 0, "skip": 0, "uc": 1}; opened = [False]; cell = {"b": 0, "i": 0, "ul": 0}; drop = 0; raw = bytearray(); al = ["left"]
    def flush():
        if raw:
            try: put(raw.decode(cp, "replace"))
            except LookupError: put(raw.decode("cp1251", "replace"))
            raw.clear()
    def put(t):
        if st["skip"]: return
        if not opened[0]: out.append(f'<p style="text-align:{al[0]}">'); opened[0] = True
        t = html.escape(t).replace("\n", "<br>")
        for k, g in (("b", "b"), ("i", "i"), ("ul", "u")):
            if st[k]: t = f"<{g}>{t}</{g}>"
        out.append(t)
    for m in re.finditer(r"\\([a-z]+)(-?\d+)? ?|\\'([0-9a-fA-F]{2})|\\([^a-z])|([{}])|([^\\{}\r\n]+)", b):
        w, n, hx, sym, br, tx = m.groups()
        if hx:
            if drop: drop -= 1
            elif not st["skip"]: raw.append(int(hx, 16))
            continue
        flush()
        if br == "{": stack.append(dict(st))
        elif br == "}": st = stack.pop() if stack else st
        elif sym:
            if sym == "*": st["skip"] = 1
            elif sym == "~": put("\u00a0")
            elif sym in "\\{}": put(sym)
        elif tx:
            if drop: k = min(drop, len(tx)); tx = tx[k:]; drop -= k
            if tx: put(tx)
        elif w in SKIP: st["skip"] = 1
        elif w in ("par", "sect", "row"): out.append(("" if opened[0] else "<p><br>") + "</p>"); opened[0] = False
        elif w == "pard": al[0] = "left"
        elif w in ("qc", "qr", "qj", "ql"): al[0] = {"qc": "center", "qr": "right", "qj": "justify", "ql": "left"}[w]
        elif w in ("line",): put("\n")
        elif w in ("tab", "cell"): put("\t")
        elif w in ("b", "i", "ul"): st[w] = 0 if n == "0" else 1
        elif w == "ulnone": st["ul"] = 0
        elif w == "plain": st.update(b=0, i=0, ul=0)
        elif w == "uc": st["uc"] = int(n or 1)
        elif w == "u" and n: put(chr(int(n) % 65536)); drop = st["uc"]
        elif w in ("emdash", "endash", "bullet", "lquote", "rquote", "ldblquote", "rdblquote"): put({"emdash": "—", "endash": "–", "bullet": "•", "lquote": "‘", "rquote": "’", "ldblquote": "“", "rdblquote": "”"}[w])
    flush(); return "<html><body>" + "".join(out) + ("</p>" if opened[0] else "") + "</body></html>"

def doc_text(path):
    r = subprocess.run(["catdoc", "-w", "-d", "utf-8", str(path)], capture_output=True, timeout=60)
    if r.returncode or not r.stdout.strip(): raise ValueError(r.stderr.decode(errors="replace").strip() or "DOC")
    return r.stdout.decode(errors="replace")
