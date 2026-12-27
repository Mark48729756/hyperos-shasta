"""Чтение и запись .docx без внешних библиотек (zipfile + xml): абзацы, заголовки, стили символов, списки,
таблицы (с объединением ячеек), картинки, гиперссылки, разрыв страницы, поля страницы. Единицы: 1 px Qt = 15 twips."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), "../.."))); from i18n import _T
import re, zipfile
from xml.etree import ElementTree as ET
from xml.sax.saxutils import escape
from PyQt6.QtCore import QBuffer, QByteArray, QIODevice, QUrl, Qt
from PyQt6.QtGui import (QColor, QImage, QTextBlockFormat, QTextCharFormat, QTextCursor, QTextDocument, QTextFormat,
                         QTextImageFormat, QTextListFormat, QTextLength, QTextTableFormat, QBrush, QFont)

NS = {"w": "http://schemas.openxmlformats.org/wordprocessingml/2006/main",
      "r": "http://schemas.openxmlformats.org/officeDocument/2006/relationships",
      "wp": "http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing",
      "a": "http://schemas.openxmlformats.org/drawingml/2006/main",
      "pic": "http://schemas.openxmlformats.org/drawingml/2006/picture"}
W = "{%s}" % NS["w"]; R = "{%s}" % NS["r"]
TW = 15
DEFAULT_PAGE = {"w": 11906, "h": 16838, "l": 1440, "t": 1440, "r": 1440, "b": 1440, "landscape": False}
PF = QTextFormat.Property
CTRL = re.compile("[\x00-\x08\x0b\x0c\x0e-\x1f]")
HIGHLIGHT = {"yellow": "FFFF00", "green": "00FF00", "cyan": "00FFFF", "magenta": "FF00FF", "blue": "0000FF", "red": "FF0000",
             "darkBlue": "000080", "darkCyan": "008080", "darkGreen": "008000", "darkMagenta": "800080", "darkRed": "800000",
             "darkYellow": "808000", "darkGray": "808080", "lightGray": "C0C0C0", "black": "000000", "white": "FFFFFF"}
LIST_KINDS = [
    (0, "bullet", QTextListFormat.Style.ListDisc), (1, "decimal", QTextListFormat.Style.ListDecimal),
    (2, "lowerLetter", QTextListFormat.Style.ListLowerAlpha), (3, "upperLetter", QTextListFormat.Style.ListUpperAlpha),
    (4, "lowerRoman", QTextListFormat.Style.ListLowerRoman), (5, "upperRoman", QTextListFormat.Style.ListUpperRoman)]
Q_BULLETS = (QTextListFormat.Style.ListDisc, QTextListFormat.Style.ListCircle, QTextListFormat.Style.ListSquare)

def _x(s): return escape(CTRL.sub("", s))
def _on(el): return el is not None and el.get(W + "val", "true").lower() not in ("0", "false", "off", "none")

class _Writer:
    def __init__(self, doc, page):
        self.doc, self.page = doc, {**DEFAULT_PAGE, **(page or {})}
        self.rels, self.media, self.nums, self.rid = [], [], {}, 100
        df = doc.defaultFont(); self.fam = df.family(); self.pt = df.pointSizeF() if df.pointSizeF() > 0 else 11.0

    def rel(self, typ, target, ext=False):
        self.rid += 1; self.rels.append((f"rId{self.rid}", typ, target, ext)); return f"rId{self.rid}"

    def rpr(self, f):
        o = []
        fam = f.font().family() if (f.hasProperty(PF.FontFamilies)) else ""
        if fam: o.append(f'<w:rFonts w:ascii="{_x(fam)}" w:hAnsi="{_x(fam)}" w:cs="{_x(fam)}"/>')
        if f.hasProperty(PF.FontWeight) and f.fontWeight() >= 600: o.append("<w:b/>")
        if f.fontItalic(): o.append("<w:i/>")
        if f.fontStrikeOut(): o.append("<w:strike/>")
        if f.hasProperty(PF.ForegroundBrush) and f.foreground().style() != Qt.BrushStyle.NoBrush:
            o.append(f'<w:color w:val="{f.foreground().color().name()[1:].upper()}"/>')
        if f.hasProperty(PF.FontPointSize) and f.fontPointSize() > 0: o.append(f'<w:sz w:val="{round(f.fontPointSize() * 2)}"/>')
        if f.hasProperty(PF.BackgroundBrush) and f.background().style() != Qt.BrushStyle.NoBrush:
            o.append(f'<w:shd w:val="clear" w:color="auto" w:fill="{f.background().color().name()[1:].upper()}"/>')
        if f.fontUnderline(): o.append('<w:u w:val="single"/>')
        va = f.verticalAlignment()
        if va == QTextCharFormat.VerticalAlignment.AlignSuperScript: o.append('<w:vertAlign w:val="superscript"/>')
        elif va == QTextCharFormat.VerticalAlignment.AlignSubScript: o.append('<w:vertAlign w:val="subscript"/>')
        return f"<w:rPr>{''.join(o)}</w:rPr>" if o else ""

    def image_run(self, f):
        name = f.toImageFormat().name(); img = self.doc.resource(QTextDocument.ResourceType.ImageResource, QUrl(name))
        if not isinstance(img, QImage):
            img = QImage()
            if name.startswith("data:"):
                import base64
                try: img.loadFromData(base64.b64decode(name.split(",", 1)[1]))
                except Exception: pass
            else: img.load(name.replace("file://", ""))
        if img.isNull(): return ""
        buf = QBuffer(); buf.open(QIODevice.OpenModeFlag.WriteOnly); img.save(buf, "PNG")
        n = len(self.media) + 1; self.media.append((f"image{n}.png", bytes(buf.data())))
        rid = self.rel("http://schemas.openxmlformats.org/officeDocument/2006/relationships/image", f"media/image{n}.png")
        fi = f.toImageFormat(); w = fi.width() or img.width(); h = fi.height() or img.height()
        cx, cy = int(w * 9525), int(h * 9525)
        return (f'<w:r><w:drawing><wp:inline distT="0" distB="0" distL="0" distR="0"><wp:extent cx="{cx}" cy="{cy}"/>'
                f'<wp:docPr id="{n}" name="Рисунок {n}"/><a:graphic><a:graphicData uri="{NS["pic"]}"><pic:pic>'
                f'<pic:nvPicPr><pic:cNvPr id="{n}" name="image{n}.png"/><pic:cNvPicPr/></pic:nvPicPr>'
                f'<pic:blipFill><a:blip r:embed="{rid}"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>'
                f'<pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="{cx}" cy="{cy}"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr>'
                f'</pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r>')

    def runs(self, block):
        out = []; it = block.begin()
        while not it.atEnd():
            fr = it.fragment(); it += 1
            if not fr.isValid(): continue
            f = fr.charFormat(); s = ""
            if f.isImageFormat(): s = self.image_run(f)
            else:
                rp = self.rpr(f); parts = []
                for piece in re.split("(\t|\u2028|\n)", fr.text()):
                    if piece == "\t": parts.append(f"<w:r>{rp}<w:tab/></w:r>")
                    elif piece in ("\u2028", "\n"): parts.append(f"<w:r>{rp}<w:br/></w:r>")
                    elif piece: parts.append(f'<w:r>{rp}<w:t xml:space="preserve">{_x(piece.replace(chr(0xfffc), ""))}</w:t></w:r>')
                s = "".join(parts)
            if f.isAnchor() and f.anchorHref() and s:
                h = f.anchorHref()
                if h.startswith("#"): s = f'<w:hyperlink w:anchor="{_x(h[1:])}">{s}</w:hyperlink>'
                else: s = f'<w:hyperlink r:id="{self.rel("http://schemas.openxmlformats.org/officeDocument/2006/relationships/hyperlink", h, True)}">{s}</w:hyperlink>'
            out.append(s)
        return "".join(out)

    def numid(self, lst):
        key = lst.format().objectIndex()
        if key not in self.nums: self.nums[key] = (len(self.nums) + 1, lst.format().style())
        return self.nums[key][0]

    def para(self, block):
        bf = block.blockFormat(); p = []
        hl = bf.headingLevel()
        if 1 <= hl <= 6: p.append(f'<w:pStyle w:val="Heading{hl}"/>')
        if bf.pageBreakPolicy() & QTextFormat.PageBreakFlag.PageBreak_AlwaysBefore: p.append("<w:pageBreakBefore/>")
        lst = block.textList()
        if lst is not None:
            lvl = max(0, min(8, lst.format().indent() - 1)); p.append(f'<w:numPr><w:ilvl w:val="{lvl}"/><w:numId w:val="{self.numid(lst)}"/></w:numPr>')
        sp = []
        if bf.topMargin(): sp.append(f'w:before="{int(bf.topMargin() * TW)}"')
        if bf.bottomMargin(): sp.append(f'w:after="{int(bf.bottomMargin() * TW)}"')
        if bf.lineHeightType() == QTextBlockFormat.LineHeightTypes.ProportionalHeight.value and bf.lineHeight() > 0:
            sp.append(f'w:line="{int(bf.lineHeight() * 2.4)}" w:lineRule="auto"')
        if sp: p.append(f"<w:spacing {' '.join(sp)}/>")
        if lst is None:
            left = int(bf.leftMargin() * TW + bf.indent() * 600); fl = int(bf.textIndent() * TW)
            if left or fl or bf.rightMargin():
                p.append(f'<w:ind w:left="{left}" w:right="{int(bf.rightMargin() * TW)}"' + (f' w:firstLine="{fl}"' if fl > 0 else f' w:hanging="{-fl}"' if fl < 0 else "") + "/>")
        al = bf.alignment()
        jc = {Qt.AlignmentFlag.AlignHCenter: "center", Qt.AlignmentFlag.AlignRight: "right", Qt.AlignmentFlag.AlignJustify: "both"}
        for k, v in jc.items():
            if al & k: p.append(f'<w:jc w:val="{v}"/>'); break
        return f"<w:p><w:pPr>{''.join(p)}</w:pPr>{self.runs(block)}</w:p>"

    def table(self, t):
        fm = t.format(); rows, cols = t.rows(), t.columns(); bd = fm.border() > 0
        bs = "".join(f'<w:{s} w:val="single" w:sz="4" w:space="0" w:color="808080"/>' for s in ("top", "left", "bottom", "right", "insideH", "insideV")) if bd else ""
        gw = max(600, 9000 // max(1, cols))
        grid = "".join(f'<w:gridCol w:w="{gw}"/>' for _ in range(cols))
        x = [f'<w:tbl><w:tblPr><w:tblW w:w="0" w:type="auto"/><w:tblBorders>{bs}</w:tblBorders><w:tblLayout w:type="autofit"/></w:tblPr><w:tblGrid>{grid}</w:tblGrid>']
        for r in range(rows):
            x.append("<w:tr>")
            for c in range(cols):
                cell = t.cellAt(r, c)
                if cell.column() != c: continue
                pr = []
                if cell.columnSpan() > 1: pr.append(f'<w:gridSpan w:val="{cell.columnSpan()}"/>')
                if cell.row() != r: pr.append("<w:vMerge/>")
                elif cell.rowSpan() > 1: pr.append('<w:vMerge w:val="restart"/>')
                bg = cell.format().background()
                if cell.format().hasProperty(PF.BackgroundBrush) and bg.style() != Qt.BrushStyle.NoBrush:
                    pr.append(f'<w:shd w:val="clear" w:color="auto" w:fill="{bg.color().name()[1:].upper()}"/>')
                body = ""
                if cell.row() == r:
                    b = self.doc.findBlock(cell.firstCursorPosition().position()); end = cell.lastCursorPosition().position()
                    while b.isValid() and b.position() <= end: body += self.para(b); b = b.next()
                x.append(f'<w:tc><w:tcPr><w:tcW w:w="{gw * cell.columnSpan()}" w:type="dxa"/>{"".join(pr)}</w:tcPr>{body or "<w:p/>"}</w:tc>')
            x.append("</w:tr>")
        x.append("</w:tbl>")
        return "".join(x)

    def body(self):
        out = []; b = self.doc.begin()
        while b.isValid():
            t = QTextCursor(b).currentTable()
            if t is not None: out.append(self.table(t)); b = self.doc.findBlock(t.lastPosition()).next(); continue
            out.append(self.para(b)); b = b.next()
        p = self.page; sw, sh = (p["h"], p["w"]) if p["landscape"] else (p["w"], p["h"])
        out.append(f'<w:sectPr><w:pgSz w:w="{sw}" w:h="{sh}"' + (' w:orient="landscape"' if p["landscape"] else "") +
                   f'/><w:pgMar w:top="{p["t"]}" w:right="{p["r"]}" w:bottom="{p["b"]}" w:left="{p["l"]}" w:header="708" w:footer="708" w:gutter="0"/></w:sectPr>')
        return "".join(out)

    def numbering(self):
        ab = []
        for idx, fmt, _ in LIST_KINDS:
            lv = []
            for i in range(9):
                txt = ["\u2022", "\u25e6", "\u25aa"][i % 3] if fmt == "bullet" else f"%{i + 1}."
                lv.append(f'<w:lvl w:ilvl="{i}"><w:start w:val="1"/><w:numFmt w:val="{fmt}"/><w:lvlText w:val="{txt}"/><w:lvlJc w:val="left"/>'
                          f'<w:pPr><w:ind w:left="{720 * (i + 1)}" w:hanging="360"/></w:pPr></w:lvl>')
            ab.append(f'<w:abstractNum w:abstractNumId="{idx}"><w:multiLevelType w:val="hybridMultilevel"/>{"".join(lv)}</w:abstractNum>')
        nm = []
        for numid, style in self.nums.values():
            ai = next((i for i, _, s in LIST_KINDS if s == style), 0 if style in Q_BULLETS else 1)
            nm.append(f'<w:num w:numId="{numid}"><w:abstractNumId w:val="{ai}"/><w:lvlOverride w:ilvl="0"><w:startOverride w:val="1"/></w:lvlOverride></w:num>')
        return f'<?xml version="1.0" encoding="UTF-8" standalone="yes"?><w:numbering xmlns:w="{NS["w"]}">{"".join(ab)}{"".join(nm)}</w:numbering>'

    def styles(self):
        hs = "".join(f'<w:style w:type="paragraph" w:styleId="Heading{i}"><w:name w:val="heading {i}"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/>'
                     f'<w:pPr><w:keepNext/><w:spacing w:before="240" w:after="80"/><w:outlineLvl w:val="{i - 1}"/></w:pPr><w:rPr><w:b/><w:sz w:val="{s}"/></w:rPr></w:style>'
                     for i, s in ((1, 40), (2, 32), (3, 28), (4, 26), (5, 24), (6, 22)))
        return (f'<?xml version="1.0" encoding="UTF-8" standalone="yes"?><w:styles xmlns:w="{NS["w"]}"><w:docDefaults><w:rPrDefault><w:rPr>'
                f'<w:rFonts w:ascii="{_x(self.fam)}" w:hAnsi="{_x(self.fam)}" w:cs="{_x(self.fam)}"/><w:sz w:val="{round(self.pt * 2)}"/><w:lang w:val="ru-RU"/></w:rPr></w:rPrDefault>'
                f'<w:pPrDefault><w:pPr><w:spacing w:after="0" w:line="240" w:lineRule="auto"/></w:pPr></w:pPrDefault></w:docDefaults>'
                f'<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/><w:qFormat/></w:style>{hs}'
                f'<w:style w:type="character" w:styleId="Hyperlink"><w:name w:val="Hyperlink"/><w:rPr><w:color w:val="0563C1"/><w:u w:val="single"/></w:rPr></w:style></w:styles>')

    def save(self, path):
        body = self.body()
        doc = (f'<?xml version="1.0" encoding="UTF-8" standalone="yes"?><w:document xmlns:w="{NS["w"]}" xmlns:r="{NS["r"]}" xmlns:wp="{NS["wp"]}" '
               f'xmlns:a="{NS["a"]}" xmlns:pic="{NS["pic"]}"><w:body>{body}</w:body></w:document>')
        rel = "http://schemas.openxmlformats.org/officeDocument/2006/relationships/"
        rels = [("rId1", rel + "styles", "styles.xml", False), ("rId2", rel + "numbering", "numbering.xml", False)] + self.rels
        rx = "".join(f'<Relationship Id="{i}" Type="{t}" Target="{_x(g)}"' + (' TargetMode="External"' if e else "") + "/>" for i, t, g, e in rels)
        ct = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
              '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/>'
              '<Default Extension="png" ContentType="image/png"/>'
              '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
              '<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>'
              '<Override PartName="/word/numbering.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.numbering+xml"/></Types>')
        with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
            z.writestr("[Content_Types].xml", ct)
            z.writestr("_rels/.rels", '<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
                       f'<Relationship Id="rId1" Type="{rel}officeDocument" Target="word/document.xml"/></Relationships>')
            z.writestr("word/document.xml", doc); z.writestr("word/styles.xml", self.styles()); z.writestr("word/numbering.xml", self.numbering())
            z.writestr("word/_rels/document.xml.rels", f'<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">{rx}</Relationships>')
            for n, data in self.media: z.writestr("word/media/" + n, data)

def save_docx(doc, path, page=None):
    _Writer(doc, page).save(path)

def _props(rpr):
    """<w:rPr> -> dict свойств символов (только заданные)."""
    d = {}
    if rpr is None: return d
    for el in rpr:
        t = el.tag.replace(W, "")
        if t == "b": d["b"] = _on(el)
        elif t == "i": d["i"] = _on(el)
        elif t == "strike" or t == "dstrike": d["s"] = _on(el)
        elif t == "u": d["u"] = el.get(W + "val", "single") != "none"
        elif t == "color" and el.get(W + "val") not in (None, "auto"): d["color"] = el.get(W + "val")
        elif t == "sz": d["sz"] = int(el.get(W + "val", "22")) / 2
        elif t == "rFonts": d["font"] = el.get(W + "ascii") or el.get(W + "hAnsi") or d.get("font")
        elif t == "highlight": d["bg"] = HIGHLIGHT.get(el.get(W + "val"), None)
        elif t == "shd" and el.get(W + "fill") not in (None, "auto"): d["bg"] = el.get(W + "fill")
        elif t == "vertAlign": d["va"] = el.get(W + "val")
    return d

class _Reader:
    def __init__(self, z, doc):
        self.z, self.doc = z, doc; self.styles = {}; self.defaults = {}; self.numfmt = {}; self.rels = {}; self.lists = {}; self.page = dict(DEFAULT_PAGE)
        self.load_styles(); self.load_numbering(); self.load_rels()

    def xml(self, name):
        try: return ET.fromstring(self.z.read(name))
        except (KeyError, ET.ParseError): return None

    def load_styles(self):
        root = self.xml("word/styles.xml")
        if root is None: return
        dd = root.find("w:docDefaults/w:rPrDefault/w:rPr", NS); self.defaults = _props(dd)
        for s in root.findall("w:style", NS):
            sid = s.get(W + "styleId"); nm = s.find("w:name", NS); b = s.find("w:basedOn", NS)
            self.styles[sid] = {"name": (nm.get(W + "val") if nm is not None else sid).lower(), "based": b.get(W + "val") if b is not None else None,
                                "rpr": _props(s.find("w:rPr", NS)), "ppr": s.find("w:pPr", NS)}

    def style_chain(self, sid):
        chain = []
        while sid and sid in self.styles and len(chain) < 12: chain.append(self.styles[sid]); sid = self.styles[sid]["based"]
        return chain[::-1]

    def load_numbering(self):
        root = self.xml("word/numbering.xml")
        if root is None: return
        ab = {}
        for a in root.findall("w:abstractNum", NS):
            ab[a.get(W + "abstractNumId")] = {l.get(W + "ilvl"): (l.find("w:numFmt", NS).get(W + "val") if l.find("w:numFmt", NS) is not None else "decimal")
                                              for l in a.findall("w:lvl", NS)}
        for n in root.findall("w:num", NS):
            a = n.find("w:abstractNumId", NS)
            if a is not None: self.numfmt[n.get(W + "numId")] = ab.get(a.get(W + "val"), {})

    def load_rels(self):
        root = self.xml("word/_rels/document.xml.rels")
        if root is None: return
        for r in root: self.rels[r.get("Id")] = (r.get("Target"), r.get("TargetMode") == "External")

    def char_format(self, run_props):
        d = {**self.defaults, **run_props}; f = QTextCharFormat()
        if d.get("font"): f.setFontFamilies([d["font"]])
        if d.get("sz"): f.setFontPointSize(d["sz"])
        if d.get("b"): f.setFontWeight(QFont.Weight.Bold)
        if d.get("i"): f.setFontItalic(True)
        if d.get("u"): f.setFontUnderline(True)
        if d.get("s"): f.setFontStrikeOut(True)
        if d.get("color"): f.setForeground(QColor("#" + d["color"]))
        if d.get("bg"): f.setBackground(QColor("#" + d["bg"]))
        if d.get("va") == "superscript": f.setVerticalAlignment(QTextCharFormat.VerticalAlignment.AlignSuperScript)
        elif d.get("va") == "subscript": f.setVerticalAlignment(QTextCharFormat.VerticalAlignment.AlignSubScript)
        return f

    def para_info(self, p):
        """Свойства абзаца с учётом стиля -> (QTextBlockFormat, список стилей символов, heading, numPr, pagebreak)."""
        ppr = p.find("w:pPr", NS); sid = None
        if ppr is not None and ppr.find("w:pStyle", NS) is not None: sid = ppr.find("w:pStyle", NS).get(W + "val")
        chain = self.style_chain(sid or next((k for k, v in self.styles.items() if v["name"] == "normal"), None))
        rp = {}
        for s in chain: rp.update(s["rpr"])
        pprs = [s["ppr"] for s in chain if s["ppr"] is not None] + ([ppr] if ppr is not None else [])
        g = {}
        for pp in pprs:
            for el in pp:
                t = el.tag.replace(W, "")
                if t in ("jc", "spacing", "ind", "numPr", "pageBreakBefore", "outlineLvl"): g[t] = el
        bf = QTextBlockFormat(); name = self.styles.get(sid, {}).get("name", "")
        m = re.match(r"heading (\d)", name)
        if m: bf.setHeadingLevel(int(m.group(1)))
        elif name == "title": bf.setHeadingLevel(1)
        jc = g["jc"].get(W + "val") if "jc" in g else None
        bf.setAlignment({"center": Qt.AlignmentFlag.AlignHCenter, "right": Qt.AlignmentFlag.AlignRight, "end": Qt.AlignmentFlag.AlignRight,
                         "both": Qt.AlignmentFlag.AlignJustify, "distribute": Qt.AlignmentFlag.AlignJustify}.get(jc, Qt.AlignmentFlag.AlignLeft))
        if "spacing" in g:
            s = g["spacing"]; bf.setTopMargin(int(s.get(W + "before", 0)) / TW); bf.setBottomMargin(int(s.get(W + "after", 0)) / TW)
            if s.get(W + "line") and s.get(W + "lineRule", "auto") == "auto" and int(s.get(W + "line")) > 0:
                bf.setLineHeight(int(s.get(W + "line")) / 2.4, QTextBlockFormat.LineHeightTypes.ProportionalHeight.value)
        if "ind" in g:
            i = g["ind"]; left = int(i.get(W + "left") or i.get(W + "start") or 0); bf.setLeftMargin(left / TW); bf.setRightMargin(int(i.get(W + "right", 0)) / TW)
            bf.setTextIndent((int(i.get(W + "firstLine", 0)) - int(i.get(W + "hanging", 0))) / TW)
        if "pageBreakBefore" in g and _on(g["pageBreakBefore"]): bf.setPageBreakPolicy(QTextFormat.PageBreakFlag.PageBreak_AlwaysBefore)
        num = None
        if "numPr" in g:
            ni = g["numPr"].find("w:numId", NS); il = g["numPr"].find("w:ilvl", NS)
            if ni is not None and ni.get(W + "val") != "0": num = (ni.get(W + "val"), int(il.get(W + "val")) if il is not None else 0)
        return bf, rp, num

    def list_format(self, numid, lvl):
        fmt = self.numfmt.get(numid, {}).get(str(lvl), "bullet"); lf = QTextListFormat()
        st = {"decimal": QTextListFormat.Style.ListDecimal, "lowerLetter": QTextListFormat.Style.ListLowerAlpha, "upperLetter": QTextListFormat.Style.ListUpperAlpha,
              "lowerRoman": QTextListFormat.Style.ListLowerRoman, "upperRoman": QTextListFormat.Style.ListUpperRoman}.get(fmt, Q_BULLETS[min(lvl, 2)])
        lf.setStyle(st); lf.setIndent(lvl + 1); return lf

    def add_runs(self, cur, el, base, link=None):
        for ch in el:
            t = ch.tag.replace(W, "")
            if t == "r": self.add_run(cur, ch, base, link)
            elif t == "hyperlink":
                rid = ch.get(R + "id"); href = None
                if rid and rid in self.rels: href = self.rels[rid][0]
                elif ch.get(W + "anchor"): href = "#" + ch.get(W + "anchor")
                self.add_runs(cur, ch, base, href)
            elif t in ("ins", "smartTag", "sdt", "sdtContent", "fldSimple", "customXml"): self.add_runs(cur, ch.find("w:sdtContent", NS) if t == "sdt" and ch.find("w:sdtContent", NS) is not None else ch, base, link)

    def add_run(self, cur, r, base, link):
        rpr = r.find("w:rPr", NS); props = dict(base)
        if rpr is not None and rpr.find("w:rStyle", NS) is not None:
            for s in self.style_chain(rpr.find("w:rStyle", NS).get(W + "val")): props.update(s["rpr"])
        props.update(_props(rpr)); f = self.char_format(props)
        if link: f.setAnchor(True); f.setAnchorHref(link); f.setForeground(QColor("#0563C1")); f.setFontUnderline(True)
        for ch in r:
            t = ch.tag.replace(W, "")
            if t == "t": cur.insertText(ch.text or "", f)
            elif t == "tab": cur.insertText("\t", f)
            elif t == "br" and ch.get(W + "type") == "page": cur.insertBlock(QTextBlockFormat(), QTextCharFormat()); b = cur.blockFormat(); b.setPageBreakPolicy(QTextFormat.PageBreakFlag.PageBreak_AlwaysBefore); cur.setBlockFormat(b)
            elif t in ("br", "cr"): cur.insertText("\u2028", f)
            elif t == "drawing": self.add_image(cur, ch, f)

    def add_image(self, cur, drawing, f):
        blip = drawing.find(".//a:blip", NS); ext = drawing.find(".//wp:extent", NS)
        if blip is None or blip.get(R + "embed") not in self.rels: return
        target = self.rels[blip.get(R + "embed")][0].lstrip("/"); path = target if target.startswith("word/") else "word/" + target
        try: data = self.z.read(path)
        except KeyError: return
        img = QImage(); img.loadFromData(data)
        if img.isNull(): return
        name = "docx-img-%d" % len(self.doc.allFormats()); self.doc.addResource(QTextDocument.ResourceType.ImageResource, QUrl(name), img)
        fi = QTextImageFormat(); fi.setName(name)
        if ext is not None: fi.setWidth(int(ext.get("cx", 0)) / 9525 or img.width()); fi.setHeight(int(ext.get("cy", 0)) / 9525 or img.height())
        cur.insertImage(fi)

    def add_para(self, cur, p, fresh):
        bf, rp, num = self.para_info(p)
        if not fresh: cur.insertBlock(bf, QTextCharFormat())
        else: cur.setBlockFormat(bf)
        if num:
            key = (num[0], num[1])
            if key in self.lists and self.lists[key].count() > 0: self.lists[key].add(cur.block())
            else: self.lists[key] = cur.createList(self.list_format(*num))
        self.add_runs(cur, p, rp)
        if not p.findall(".//w:t", NS) and not p.findall(".//w:drawing", NS) and rp.get("sz"):
            pass

    def add_table(self, cur, tbl):
        rows = tbl.findall("w:tr", NS); grid = [[tc for tc in tr.findall("w:tc", NS)] for tr in rows]
        ncols = max((sum(int((tc.find("w:tcPr/w:gridSpan", NS).get(W + "val")) if tc.find("w:tcPr/w:gridSpan", NS) is not None else 1) for tc in r) for r in grid), default=1)
        fm = QTextTableFormat(); fm.setBorder(1); fm.setBorderStyle(QTextTableFormat.BorderStyle.BorderStyle_Solid); fm.setCellPadding(4); fm.setCellSpacing(0)
        fm.setWidth(QTextLength(QTextLength.Type.PercentageLength, 100)); fm.setBorderCollapse(True)
        t = cur.insertTable(len(rows), ncols, fm); vstart = {}
        for ri, r in enumerate(grid):
            ci = 0
            for tc in r:
                span = int(tc.find("w:tcPr/w:gridSpan", NS).get(W + "val")) if tc.find("w:tcPr/w:gridSpan", NS) is not None else 1
                vm = tc.find("w:tcPr/w:vMerge", NS)
                if vm is not None and vm.get(W + "val") != "restart":
                    if ci in vstart: vstart[ci][1] += 1
                    ci += span; continue
                if vm is not None: vstart[ci] = [ri, 1, span]
                cell = t.cellAt(ri, ci); c = cell.firstCursorPosition(); first = True
                shd = tc.find("w:tcPr/w:shd", NS)
                if shd is not None and shd.get(W + "fill") not in (None, "auto"):
                    cf = cell.format(); cf.setBackground(QColor("#" + shd.get(W + "fill"))); cell.setFormat(cf)
                for p in tc.findall("w:p", NS): self.add_para(c, p, first); first = False
                if span > 1: t.mergeCells(ri, ci, 1, span)
                ci += span
        for ci, (r0, n, span) in vstart.items():
            if n > 1: t.mergeCells(r0, ci, n, span)
        cur.movePosition(QTextCursor.MoveOperation.End)

    def run(self):
        root = self.xml("word/document.xml")
        if root is None: raise ValueError(_T("Это не документ Word (.docx): нет word/document.xml"))
        body = root.find("w:body", NS); cur = QTextCursor(self.doc); fresh = True
        def walk(parent):
            nonlocal fresh
            for el in parent:
                t = el.tag.replace(W, "")
                if t == "p": self.add_para(cur, el, fresh); fresh = False
                elif t == "tbl":
                    cur.movePosition(QTextCursor.MoveOperation.End); self.add_table(cur, el); fresh = True
                elif t == "sdt" and el.find("w:sdtContent", NS) is not None: walk(el.find("w:sdtContent", NS))
                elif t == "sectPr":
                    sz = el.find("w:pgSz", NS); mg = el.find("w:pgMar", NS)
                    if sz is not None:
                        self.page["w"], self.page["h"] = int(sz.get(W + "w", 11906)), int(sz.get(W + "h", 16838))
                        self.page["landscape"] = sz.get(W + "orient") == "landscape" or self.page["w"] > self.page["h"]
                        if self.page["landscape"]: self.page["w"], self.page["h"] = min(self.page["w"], self.page["h"]), max(self.page["w"], self.page["h"])
                    if mg is not None:
                        for k, a in (("l", "left"), ("t", "top"), ("r", "right"), ("b", "bottom")): self.page[k] = int(mg.get(W + a, 1440))
        walk(body)
        return self.page

def load_docx(path, doc):
    """Загрузить .docx в QTextDocument. Возвращает параметры страницы {w,h,l,t,r,b,landscape} (twips)."""
    with zipfile.ZipFile(path) as z:
        doc.clear(); doc.setUndoRedoEnabled(False)
        try: return _Reader(z, doc).run()
        finally: doc.setUndoRedoEnabled(True)
