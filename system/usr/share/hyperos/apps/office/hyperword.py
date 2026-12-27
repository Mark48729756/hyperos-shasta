#!/usr/bin/env python3
"""HyperWord - текстовый редактор HyperOS. Форматы: .docx, .html, .md, .txt (открыть/сохранить), .odt и .pdf (сохранить).
Лента: Главная / Вставка / Макет / Вид. Поиск и замена, таблицы (строки, столбцы, объединение), картинки, ссылки, списки, стили, печать."""
import sys, os.path as _op; sys.path.append(_op.abspath(_op.join(_op.dirname(_op.abspath(__file__)), "../.."))); from i18n import _T, install
import base64, os, re, sys
from pathlib import Path
from PyQt6.QtCore import QBuffer, QByteArray, QDateTime, QEvent, QIODevice, QMarginsF, QPointF, QRectF, QSize, QSizeF, QTimer, QUrl, Qt, pyqtSignal
from PyQt6.QtGui import (QPainter, QPen, QTransform, QAction, QActionGroup, QColor, QFont, QFontDatabase, QIcon, QImage, QKeySequence, QPageLayout, QPageSize, QPalette,
                         QTextBlockFormat, QTextCharFormat, QTextCursor, QTextDocument, QTextDocumentWriter, QTextFormat, QTextImageFormat,
                         QTextListFormat, QTextLength, QTextTableFormat)
from PyQt6.QtPrintSupport import QPrintDialog, QPrinter, QPrintPreviewDialog
from PyQt6.QtWidgets import (QGraphicsScene, QGraphicsView, QApplication, QCheckBox, QColorDialog, QComboBox, QDialog, QDialogButtonBox, QFileDialog, QFontComboBox, QFormLayout,
                             QHBoxLayout, QInputDialog, QLabel, QLineEdit, QMainWindow, QMenu, QMessageBox, QPushButton, QScrollArea, QSlider,
                             QSpinBox, QDoubleSpinBox, QTabWidget, QTextEdit, QToolBar, QToolButton, QVBoxLayout, QWidget)
sys.path.insert(0, str(Path(__file__).resolve().parent))
import docx_io
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from office_icons import icon as _icon
from common import Blur, is_dark

APP = "HyperWord"
DARK = is_dark()
ICON_COLOR = "#e4e4e7" if DARK else "#3c3c3c"
ICON_ACCENT = "#ff6b6b" if DARK else "#d13438"
PAPER = {"A4": QPageSize.PageSizeId.A4, "A5": QPageSize.PageSizeId.A5, "A3": QPageSize.PageSizeId.A3, "Letter": QPageSize.PageSizeId.Letter, "Legal": QPageSize.PageSizeId.Legal}
STYLES = [_T("Обычный"), _T("Заголовок"), _T("Заголовок 1"), _T("Заголовок 2"), _T("Заголовок 3"), _T("Подзаголовок"), _T("Цитата"), _T("Код")]
SIZES = [8, 9, 10, 10.5, 11, 12, 14, 16, 18, 20, 22, 24, 26, 28, 36, 48, 72]
OPEN_FILTER = _T("Все документы (*.docx *.odt *.doc *.rtf *.html *.htm *.md *.txt);;Документ (*.docx);;OpenDocument (*.odt);;Word 97 (*.doc);;RTF (*.rtf);;HTML (*.html *.htm);;Markdown (*.md);;Текст (*.txt);;Все файлы (*)")
SAVE_FILTER = _T("Документ (*.docx);;HTML (*.html);;Markdown (*.md);;Текст (*.txt);;OpenDocument (*.odt);;PDF (*.pdf)")
GLASS = Blur("hyperword"); ACC = "#4a9eff" if DARK else "#0a84ff"
C = {"fg": "#f2f2f5", "sub": "#a1a1a8", "pill": "rgba(255,255,255,24)", "hov": "rgba(255,255,255,30)", "on": "rgba(74,158,255,110)", "tab": "rgba(255,255,255,46)", "menu": "#2b2b31", "line": "rgba(255,255,255,34)"} if DARK else \
    {"fg": "#1d1d1f", "sub": "#6e6e73", "pill": "rgba(255,255,255,130)", "hov": "rgba(0,0,0,18)", "on": "rgba(10,132,255,60)", "tab": "rgba(255,255,255,200)", "menu": "#fbfbfd", "line": "rgba(0,0,0,26)"}
PANE = "#1c1c20" if DARK else "#e6e8ee"
QSS = """
QWidget#root, QTabWidget, QTabWidget > QStackedWidget, QStackedWidget > QWidget, QTabBar, QStatusBar { background: transparent; }
QTabWidget::pane { border: 0; background: transparent; top: 6px; }
QTabBar { qproperty-drawBase: 0; }
QTabBar::tab { padding: 0 15px; height: 30px; margin: 3px 2px; color: %(fg)s; background: transparent; border: 0; border-radius: 15px; font-size: 13px; }
QTabBar::tab:hover:!selected { background: %(hov)s; }
QTabBar::tab:selected { background: %(tab)s; font-weight: 600; }
QToolBar { background: %(pill)s; border: 0; border-radius: 19px; spacing: 2px; padding: 3px 10px; margin: 0; }
QToolBar::separator { background: %(line)s; width: 1px; margin: 7px 5px; }
QToolButton { border: 0; border-radius: 10px; padding: 4px 6px; color: %(fg)s; }
QToolButton:hover { background: %(hov)s; } QToolButton:checked { background: %(on)s; } QToolButton:pressed { background: %(line)s; }
QToolButton::menu-indicator { image: none; }
QToolButton#file { font-size: 13px; font-weight: 600; border-radius: 15px; padding: 6px 13px; }
QLabel#ttl { color: %(fg)s; font-size: 13px; font-weight: 600; padding-right: 14px; }
QComboBox, QFontComboBox, QLineEdit, QSpinBox, QDoubleSpinBox { border: 1px solid %(line)s; border-radius: 10px; padding: 3px 8px; background: %(pill)s; color: %(fg)s; selection-background-color: #0a84ff; }
QComboBox::drop-down { border: 0; width: 18px; }
QComboBox QAbstractItemView { background: %(menu)s; color: %(fg)s; border: 1px solid %(line)s; selection-background-color: #0a84ff; selection-color: white; outline: 0; }
QMainWindow QPushButton { border: 0; border-radius: 10px; padding: 5px 12px; background: %(pill)s; color: %(fg)s; } QMainWindow QPushButton:hover { background: %(hov)s; }
QDialog QPushButton { background: palette(button); border: 1px solid %(line)s; }
QStatusBar { color: %(sub)s; } QStatusBar::item { border: 0; } QStatusBar QLabel { color: %(sub)s; font-size: 12px; padding: 0 8px; }
QSlider::groove:horizontal { height: 4px; border-radius: 2px; background: %(line)s; } QSlider::sub-page:horizontal { background: #0a84ff; border-radius: 2px; }
QSlider::handle:horizontal { width: 16px; height: 16px; margin: -6px 0; border-radius: 8px; background: white; border: 1px solid rgba(0,0,0,40); }
QMenu[glass="1"] { background: %(menu)s; color: %(fg)s; border: 1px solid %(line)s; border-radius: 14px; padding: 6px; }
QMenu[glass="1"]::item { padding: 6px 22px 6px 12px; border-radius: 9px; } QMenu[glass="1"]::item:selected { background: #0a84ff; color: white; } QMenu[glass="1"]::separator { height: 1px; background: %(line)s; margin: 5px 10px; }
QGraphicsView { background: transparent; border: 0; }
QScrollBar:vertical { width: 10px; background: transparent; margin: 8px 2px; } QScrollBar:horizontal { height: 10px; background: transparent; margin: 2px 8px; }
QScrollBar::handle { background: rgba(128,128,136,120); border-radius: 3px; min-height: 36px; min-width: 36px; } QScrollBar::add-line, QScrollBar::sub-line { width: 0; height: 0; } QScrollBar::add-page, QScrollBar::sub-page { background: transparent; }
""" % C

def glass_menu(m):
    """Меню со скруглёнными углами."""
    m.setProperty("glass", "1"); m.setWindowFlags(m.windowFlags() | Qt.WindowType.FramelessWindowHint | Qt.WindowType.NoDropShadowWindowHint); m.setAttribute(Qt.WidgetAttribute.WA_TranslucentBackground); return m

class Lights(QWidget):
    """Кнопки окна: закрыть, свернуть, развернуть."""
    def __init__(self, win): super().__init__(); self.w = win; self.setFixedSize(76, 36); self.setMouseTracking(True); self.hov = False
    def enterEvent(self, e): self.hov = True; self.update()
    def leaveEvent(self, e): self.hov = False; self.update()
    def at(self, i): return QRectF(10 + i * 22, 11, 14, 14)
    def paintEvent(self, e):
        p = QPainter(self); p.setRenderHint(QPainter.RenderHint.Antialiasing)
        for i, c in enumerate(("#ff5f57", "#febc2e", "#28c840")):
            r = self.at(i); p.setBrush(QColor(c)); p.setPen(QPen(QColor(0, 0, 0, 38), 1)); p.drawEllipse(r.adjusted(.5, .5, -.5, -.5))
            if self.hov:
                p.setPen(QPen(QColor(0, 0, 0, 140), 1.5, Qt.PenStyle.SolidLine, Qt.PenCapStyle.RoundCap)); x, y = r.center().x(), r.center().y(); k = 2.4
                if i == 0: p.drawLine(QPointF(x - k, y - k), QPointF(x + k, y + k)); p.drawLine(QPointF(x - k, y + k), QPointF(x + k, y - k))
                else:
                    p.drawLine(QPointF(x - 3, y), QPointF(x + 3, y))
                    if i == 2: p.drawLine(QPointF(x, y - 3), QPointF(x, y + 3))
        p.end()
    def mouseReleaseEvent(self, e):
        for i in range(3):
            if self.at(i).adjusted(-3, -3, 3, 3).contains(e.position()): (self.w.close, self.w.showMinimized, self.w.toggle_max)[i](); return

class Pane(QWidget):
    """Скруглённая подложка под листом."""
    def paintEvent(self, e):
        p = QPainter(self); p.setRenderHint(QPainter.RenderHint.Antialiasing); p.setBrush(QColor(PANE)); p.setPen(QPen(QColor(255, 255, 255, 40) if DARK else QColor(0, 0, 0, 24), 1)); p.drawRoundedRect(QRectF(self.rect()).adjusted(.5, .5, -.5, -.5), 18, 18); p.end()

class Editor(QTextEdit):
    linkClicked = pyqtSignal(str)
    def __init__(self):
        super().__init__(); self.setAcceptRichText(True); self.setFrameShape(QTextEdit.Shape.NoFrame)
        self.setTabStopDistance(48); self.document().setDocumentMargin(0); self.setMouseTracking(True)
    guides = (0, 0)
    def paintEvent(self, e):
        super().paintEvent(e)
        top, ph = self.guides
        if ph > 0:
            p = QPainter(self.viewport()); p.setPen(QPen(QColor("#b9bdc8"), 1, Qt.PenStyle.DashLine)); y = top + ph
            while y < self.viewport().height() + 200: p.drawLine(0, int(y), self.viewport().width(), int(y)); y += ph
            p.end()
    def mouseMoveEvent(self, e):
        a = self.anchorAt(e.position().toPoint()); self.viewport().setCursor(Qt.CursorShape.PointingHandCursor if a and e.modifiers() & Qt.KeyboardModifier.ControlModifier else Qt.CursorShape.IBeamCursor)
        super().mouseMoveEvent(e)
    def mouseReleaseEvent(self, e):
        a = self.anchorAt(e.position().toPoint())
        if a and e.modifiers() & Qt.KeyboardModifier.ControlModifier and e.button() == Qt.MouseButton.LeftButton: self.linkClicked.emit(a)
        super().mouseReleaseEvent(e)
    def insertFromMimeData(self, src):
        if src.hasImage() and not src.hasHtml():
            img = src.imageData()
            if isinstance(img, QImage): self.main.add_image(img); return
        super().insertFromMimeData(src)

FGC = "#f2f2f5" if DARK else "#1d1d1f"
def drop(b):
    b.setIcon(_icon("chevron-down", FGC)); b.setIconSize(QSize(11, 11)); b.setToolButtonStyle(Qt.ToolButtonStyle.ToolButtonTextBesideIcon); b.setLayoutDirection(Qt.LayoutDirection.RightToLeft)

class FindBar(QWidget):
    def __init__(self, win):
        super().__init__(); self.w = win; l = QHBoxLayout(self); l.setContentsMargins(10, 4, 10, 4)
        self.find = QLineEdit(placeholderText=_T("Найти…")); self.rep = QLineEdit(placeholderText=_T("Заменить на…"))
        self.case = QCheckBox("Aa"); self.case.setToolTip(_T("Учитывать регистр")); self.word = QCheckBox(_T("Слово")); self.word.setToolTip(_T("Только слово целиком"))
        self.rx = QCheckBox(".*"); self.rx.setToolTip(_T("Регулярное выражение")); self.info = QLabel("")
        b = lambda t, f: (lambda x: (x.clicked.connect(f), x)[1])(QPushButton(t) if t not in ("up", "down", "close") else QPushButton(_icon(t, FGC), ""))
        for x in (self.find, self.case, self.word, self.rx, b("up", lambda: self.go(True)), b("down", lambda: self.go(False)), self.rep,
                  b(_T("Заменить"), self.replace_one), b(_T("Заменить все"), self.replace_all), self.info): l.addWidget(x)
        l.addStretch(1); l.addWidget(b("close", self.close_bar))
        self.find.returnPressed.connect(lambda: self.go(False)); self.find.textChanged.connect(self.count); self.setVisible(False)
    def flags(self):
        f = QTextDocument.FindFlag(0)
        if self.case.isChecked(): f |= QTextDocument.FindFlag.FindCaseSensitively
        if self.word.isChecked(): f |= QTextDocument.FindFlag.FindWholeWords
        return f
    def pattern(self):
        t = self.find.text()
        if not t: return None
        if self.rx.isChecked():
            from PyQt6.QtCore import QRegularExpression
            r = QRegularExpression(t, QRegularExpression.PatternOption.NoPatternOption if self.case.isChecked() else QRegularExpression.PatternOption.CaseInsensitiveOption)
            return r if r.isValid() else None
        return t
    def go(self, back):
        p = self.pattern(); ed = self.w.ed
        if p is None: return
        f = self.flags() | (QTextDocument.FindFlag.FindBackward if back else QTextDocument.FindFlag(0))
        if not ed.find(p, f):
            c = ed.textCursor(); c.movePosition(QTextCursor.MoveOperation.End if back else QTextCursor.MoveOperation.Start); ed.setTextCursor(c)
            if not ed.find(p, f): self.info.setText(_T("Не найдено")); return
        self.info.setText("")
    def count(self):
        p = self.pattern(); n = 0
        if p is not None:
            d = self.w.ed.document(); c = d.find(p, 0, self.flags())
            while not c.isNull() and n < 100000:
                n += 1; c = d.find(p, c.position() if c.hasSelection() and c.selectionEnd() > c.selectionStart() else c.position() + 1, self.flags())
        self.info.setText(_T("Совпадений: {0}").format(n) if self.find.text() else "")
    def replace_one(self):
        c = self.w.ed.textCursor()
        if c.hasSelection(): c.insertText(self.rep.text())
        self.go(False)
    def replace_all(self):
        p = self.pattern(); ed = self.w.ed
        if p is None: return
        c = QTextCursor(ed.document()); c.beginEditBlock(); n = 0; pos = 0; d = ed.document()
        while True:
            f = d.find(p, pos, self.flags())
            if f.isNull(): break
            f.insertText(self.rep.text()); n += 1; pos = f.position()
            if n > 100000: break
        c.endEditBlock(); self.info.setText(_T("Заменено: {0}").format(n))
    def open_bar(self, replace=False):
        self.setVisible(True); t = self.w.ed.textCursor().selectedText()
        if t and "\u2029" not in t: self.find.setText(t)
        (self.rep if replace else self.find).setFocus(); self.find.selectAll()
    def close_bar(self): self.setVisible(False); self.w.ed.setFocus()

class TableDialog(QDialog):
    def __init__(self, parent):
        super().__init__(parent); self.setWindowTitle(_T("Вставка таблицы")); f = QFormLayout(self)
        self.r = QSpinBox(); self.r.setRange(1, 200); self.r.setValue(3); self.c = QSpinBox(); self.c.setRange(1, 40); self.c.setValue(3)
        self.b = QSpinBox(); self.b.setRange(0, 10); self.b.setValue(1); self.h = QCheckBox(_T("Первая строка - заголовок")); self.h.setChecked(True)
        f.addRow(_T("Строк:"), self.r); f.addRow(_T("Столбцов:"), self.c); f.addRow(_T("Граница, px:"), self.b); f.addRow(self.h)
        bb = QDialogButtonBox(QDialogButtonBox.StandardButton.Ok | QDialogButtonBox.StandardButton.Cancel); bb.accepted.connect(self.accept); bb.rejected.connect(self.reject); f.addRow(bb)

class PageDialog(QDialog):
    def __init__(self, parent, page):
        super().__init__(parent); self.setWindowTitle(_T("Параметры страницы")); f = QFormLayout(self)
        self.size = QComboBox(); self.size.addItems(list(PAPER)); self.size.setCurrentText(page["size"])
        self.orient = QComboBox(); self.orient.addItems([_T("Книжная"), _T("Альбомная")]); self.orient.setCurrentIndex(1 if page["landscape"] else 0)
        self.m = []
        for k, n in zip(("l", "t", "r", "b"), (_T("Слева"), _T("Сверху"), _T("Справа"), _T("Снизу"))):
            s = QDoubleSpinBox(); s.setRange(0, 10); s.setSingleStep(0.1); s.setSuffix(_T(" см")); s.setValue(page[k]); self.m.append(s)
        f.addRow(_T("Размер бумаги:"), self.size); f.addRow(_T("Ориентация:"), self.orient)
        for s, n in zip(self.m, (_T("Поле слева:"), _T("Поле сверху:"), _T("Поле справа:"), _T("Поле снизу:"))): f.addRow(n, s)
        bb = QDialogButtonBox(QDialogButtonBox.StandardButton.Ok | QDialogButtonBox.StandardButton.Cancel); bb.accepted.connect(self.accept); bb.rejected.connect(self.reject); f.addRow(bb)
    def result_page(self):
        return {"size": self.size.currentText(), "landscape": self.orient.currentIndex() == 1, **{k: s.value() for k, s in zip(("l", "t", "r", "b"), self.m)}}

class Main(QMainWindow):
    def __init__(self, path=None):
        super().__init__(); self.path = None; self.page = {"size": "A4", "landscape": False, "l": 2.54, "t": 2.54, "r": 2.54, "b": 2.54}; self.zoom = 100
        self.ed = Editor(); self.ed.main = self; self.setStyleSheet(QSS); self.resize(1180, 820); self.setMinimumSize(760, 480)
        self.setWindowFlags(Qt.WindowType.Window | Qt.WindowType.FramelessWindowHint); self.setAttribute(Qt.WidgetAttribute.WA_TranslucentBackground); self.setMouseTracking(True); self.setContentsMargins(6, 6, 6, 6); GLASS.fxChanged.connect(self.update)
        self.ed.setFont(QFont("Inter", 11)); self.ed.document().setDefaultFont(QFont("Inter", 11))
        self.ed.setStyleSheet("QTextEdit { background: white; color: #111; selection-background-color: #b3d4ff; }")
        self.ed.currentCharFormatChanged.connect(self.sync_format); self.ed.cursorPositionChanged.connect(self.sync_block)
        self.ed.document().modificationChanged.connect(self.update_title); self.ed.document().contentsChanged.connect(self.update_stats)
        self.ed.linkClicked.connect(self.open_link)
        root = QWidget(); root.setObjectName("root"); v = QVBoxLayout(root); v.setContentsMargins(0, 0, 0, 0); v.setSpacing(0)
        self.tabs = QTabWidget(); self.tabs.setDocumentMode(True); self.tabs.setFixedHeight(136); v.addWidget(self.tabs); self.tabs.currentChanged.connect(self.fit_tabs)
        self.findbar = FindBar(self); v.addWidget(self.findbar)
        self.scene = QGraphicsScene(); self.proxy = self.scene.addWidget(self.ed)
        self.view = QGraphicsView(self.scene); self.view.setFrameShape(QGraphicsView.Shape.NoFrame); self.view.setAlignment(Qt.AlignmentFlag.AlignHCenter | Qt.AlignmentFlag.AlignTop)
        self.view.setRenderHints(QPainter.RenderHint.Antialiasing | QPainter.RenderHint.TextAntialiasing | QPainter.RenderHint.SmoothPixmapTransform)
        self.view.setViewportUpdateMode(QGraphicsView.ViewportUpdateMode.FullViewportUpdate); self.ed.setVerticalScrollBarPolicy(Qt.ScrollBarPolicy.ScrollBarAlwaysOff)
        self.ed.setHorizontalScrollBarPolicy(Qt.ScrollBarPolicy.ScrollBarAlwaysOff); self.ed.cursorPositionChanged.connect(self.reveal)
        pane = Pane(); pl = QVBoxLayout(pane); pl.setContentsMargins(2, 2, 2, 2); pl.addWidget(self.view); v.addWidget(pane, 1); self.setCentralWidget(root)
        self.build_actions(); self.build_ribbon(); self.build_status(); self.apply_page(); self.update_title(); self.update_stats(); self.sync_block()
        for q in (self.tabs, self.tabs.tabBar(), self.ttl, self.statusBar(), root, *self.findChildren(QToolBar)): q.installEventFilter(self)
        self.fit_tabs(); self.ed.document().setModified(False); QTimer.singleShot(0, self.grab_focus)
        if path: self.open_path(path)
    def grab_focus(self): self.view.setFocus(); self.scene.setFocusItem(self.proxy); self.ed.setFocus()

    def full(self): return self.isMaximized() or self.isFullScreen()
    def toggle_max(self): self.showNormal() if self.isMaximized() else self.showMaximized()
    def fit_tabs(self, *_): self.tabs.setFixedHeight(136 if self.tabs.currentIndex() == 0 else 90)
    def area(self):
        if GLASS.win is None: GLASS.win = self.windowHandle()
        r = 1 if self.full() else 24; GLASS.setArea(0, 0, self.width(), self.height(), r, 14); QTimer.singleShot(250, lambda: GLASS.setBlur(0, 0, self.width(), self.height(), r))
    def showEvent(self, e): super().showEvent(e); self.area()
    def resizeEvent(self, e): super().resizeEvent(e); self.area(); self.update()
    def changeEvent(self, e):
        super().changeEvent(e)
        if e.type() == QEvent.Type.ActivationChange and self.isActiveWindow() and self.focusWidget() in (None, self.view): self.grab_focus()
        if e.type() == QEvent.Type.WindowStateChange: self.area(); self.update()
    def paintEvent(self, e):
        p = QPainter(self); w, h = self.width(), self.height(); fx = GLASS.fx; full = self.full(); p.setRenderHint(QPainter.RenderHint.Antialiasing)
        p.setBrush(QColor(28, 28, 34, 199 if fx else 255) if DARK else QColor(242, 242, 247, 153 if fx else 255))
        if full: p.setPen(Qt.PenStyle.NoPen); p.drawRect(0, 0, w, h)
        else: p.setPen(QPen(QColor(255, 255, 255, 61 if DARK else 128), 1)); p.drawRoundedRect(QRectF(.5, .5, w - 1, h - 1), 23.5, 23.5)
        if fx:
            enc = lambda v: (lambda n: QColor(n // 256, n % 256, 173))(max(0, min(65535, round((v + 4096) * 4)))); p.setRenderHint(QPainter.RenderHint.Antialiasing, False); p.setCompositionMode(QPainter.CompositionMode.CompositionMode_Source)
            for i, c in enumerate((enc(0), enc(0), enc(w), enc(h), QColor(1 if full else 24, 255, 173))): p.fillRect(w // 2 - 10 + i * 4, h - 5, 4, 4, c)
        p.end()
    def edges(self, q):
        if self.full(): return Qt.Edge(0)
        x, y, k = q.x(), q.y(), 6; r = Qt.Edge(0)
        if x < k: r |= Qt.Edge.LeftEdge
        if x >= self.width() - k: r |= Qt.Edge.RightEdge
        if y < k: r |= Qt.Edge.TopEdge
        if y >= self.height() - k: r |= Qt.Edge.BottomEdge
        return r
    def mouseMoveEvent(self, e):
        v = self.edges(e.position()); lr = bool(v & (Qt.Edge.LeftEdge | Qt.Edge.RightEdge)); tb = bool(v & (Qt.Edge.TopEdge | Qt.Edge.BottomEdge)); S = Qt.CursorShape
        self.setCursor((S.SizeFDiagCursor if bool(v & Qt.Edge.LeftEdge) == bool(v & Qt.Edge.TopEdge) else S.SizeBDiagCursor) if lr and tb else S.SizeHorCursor if lr else S.SizeVerCursor if tb else S.ArrowCursor)
    def mousePressEvent(self, e):
        if e.button() == Qt.MouseButton.LeftButton:
            v = self.edges(e.position()); self.windowHandle().startSystemResize(v) if v != Qt.Edge(0) else self.windowHandle().startSystemMove() if e.position().y() < 56 else None
    def eventFilter(self, o, e):
        t = e.type()
        if t == QEvent.Type.Enter: self.unsetCursor()
        if t in (QEvent.Type.MouseButtonPress, QEvent.Type.MouseButtonDblClick) and e.button() == Qt.MouseButton.LeftButton and o.mapTo(self, e.position().toPoint()).y() < 56 and not (o is self.tabs.tabBar() and o.tabAt(e.position().toPoint()) >= 0):
            self.toggle_max() if t == QEvent.Type.MouseButtonDblClick else self.windowHandle().startSystemMove(); return True
        return super().eventFilter(o, e)

    def act(self, text, slot=None, key=None, checkable=False, tip=None, icon=None):
        a = QAction(text, self); a.setCheckable(checkable)
        if icon: a.setIcon(_icon(icon, color=ICON_COLOR, accent=ICON_ACCENT))
        if slot: a.triggered.connect(lambda *_: slot())
        if key: a.setShortcut(QKeySequence(key))
        if tip or key: a.setToolTip((tip or text) + (f"  ({QKeySequence(key).toString(QKeySequence.SequenceFormat.NativeText)})" if key else ""))
        self.addAction(a); return a

    def build_actions(self):
        A = self.act
        self.a_new = A(_T("Создать"), self.new_doc, QKeySequence.StandardKey.New, icon="new"); self.a_open = A(_T("Открыть…"), self.open_dialog, QKeySequence.StandardKey.Open, icon="open")
        self.a_save = A(_T("Сохранить"), self.save, QKeySequence.StandardKey.Save, icon="save"); self.a_saveas = A(_T("Сохранить как…"), self.save_as, "Ctrl+Shift+S", icon="saveas")
        self.a_pdf = A(_T("Экспорт в PDF…"), self.export_pdf, icon="pdf"); self.a_print = A(_T("Печать…"), self.print_doc, QKeySequence.StandardKey.Print, icon="print"); self.a_prev = A(_T("Предпросмотр…"), self.print_preview, icon="preview")
        self.a_quit = A(_T("Закрыть"), self.close, "Ctrl+Q", icon="close")
        self.a_undo = A(_T("Отменить"), self.ed.undo, QKeySequence.StandardKey.Undo, icon="undo"); self.a_redo = A(_T("Повторить"), self.ed.redo, QKeySequence.StandardKey.Redo, icon="redo")
        self.a_cut = A(_T("Вырезать"), self.ed.cut, QKeySequence.StandardKey.Cut, icon="cut"); self.a_copy = A(_T("Копировать"), self.ed.copy, QKeySequence.StandardKey.Copy, icon="copy")
        self.a_paste = A(_T("Вставить"), self.ed.paste, QKeySequence.StandardKey.Paste, icon="paste"); self.a_pastep = A(_T("Вставить как текст"), self.paste_plain, "Ctrl+Shift+V", icon="paste-text")
        self.a_all = A(_T("Выделить всё"), self.ed.selectAll, QKeySequence.StandardKey.SelectAll, icon="select-all")
        self.a_find = A(_T("Найти"), lambda: self.findbar.open_bar(False), QKeySequence.StandardKey.Find, icon="find"); self.a_repl = A(_T("Заменить"), lambda: self.findbar.open_bar(True), "Ctrl+H", icon="replace")
        self.a_b = A(_T("Полужирный"), lambda: self.toggle("b"), "Ctrl+B", True, icon="bold"); self.a_i = A(_T("Курсив"), lambda: self.toggle("i"), "Ctrl+I", True, icon="italic")
        self.a_u = A(_T("Подчёркнутый"), lambda: self.toggle("u"), "Ctrl+U", True, icon="underline"); self.a_s = A(_T("Зачёркнутый"), lambda: self.toggle("s"), "Ctrl+Shift+X", True, icon="strike")
        self.a_sup = A(_T("Надстрочный"), lambda: self.script(True), "Ctrl+Shift+=", True, icon="sup"); self.a_sub = A(_T("Подстрочный"), lambda: self.script(False), "Ctrl+=", True, icon="sub")
        self.a_color = A(_T("Цвет текста"), self.pick_color, icon="font-color"); self.a_hl = A(_T("Выделение цветом"), self.pick_highlight, icon="highlight"); self.a_clear = A(_T("Сбросить формат"), self.clear_format, "Ctrl+Space", icon="clear-format")
        self.a_bigger = A(_T("Увеличить шрифт"), lambda: self.step_size(1), "Ctrl+]", icon="font-bigger"); self.a_smaller = A(_T("Уменьшить шрифт"), lambda: self.step_size(-1), "Ctrl+[", icon="font-smaller")
        self.a_case = A(_T("Регистр"), self.change_case, tip=_T("Регистр: ВЕРХНИЙ / нижний / Каждое Слово"), icon="case")
        al = QActionGroup(self); al.setExclusive(True)
        self.a_l = A(_T("По левому краю"), lambda: self.align(Qt.AlignmentFlag.AlignLeft), "Ctrl+L", True, icon="align-left"); self.a_c = A(_T("По центру"), lambda: self.align(Qt.AlignmentFlag.AlignHCenter), "Ctrl+E", True, icon="align-center")
        self.a_r = A(_T("По правому краю"), lambda: self.align(Qt.AlignmentFlag.AlignRight), "Ctrl+R", True, icon="align-right"); self.a_j = A(_T("По ширине"), lambda: self.align(Qt.AlignmentFlag.AlignJustify), "Ctrl+J", True, icon="align-justify")
        for a in (self.a_l, self.a_c, self.a_r, self.a_j): al.addAction(a)
        self.a_bul = A(_T("Маркированный список"), lambda: self.make_list(QTextListFormat.Style.ListDisc), "Ctrl+Shift+8", True, icon="bullets")
        self.a_num = A(_T("Нумерованный список"), lambda: self.make_list(QTextListFormat.Style.ListDecimal), "Ctrl+Shift+7", True, icon="numbering")
        self.a_ind = A(_T("Увеличить отступ"), lambda: self.indent(1), icon="indent"); self.a_out = A(_T("Уменьшить отступ"), lambda: self.indent(-1), icon="outdent")
        self.a_table = A(_T("Таблица…"), self.insert_table, icon="table"); self.a_img = A(_T("Картинка…"), self.insert_image_file, icon="image"); self.a_link = A(_T("Ссылка…"), self.insert_link, "Ctrl+K", icon="link")
        self.a_hr = A(_T("Линия"), self.insert_rule, icon="hr"); self.a_pb = A(_T("Разрыв страницы"), self.page_break, "Ctrl+Return", icon="pagebreak"); self.a_date = A(_T("Дата и время"), self.insert_date, icon="date")
        self.a_sym = A(_T("Символ…"), self.insert_symbol, icon="symbol")
        self.a_zin = A(_T("Увеличить масштаб"), lambda: self.set_zoom(self.zoom + 10), "Ctrl++", icon="zoom-in"); self.a_zout = A(_T("Уменьшить масштаб"), lambda: self.set_zoom(self.zoom - 10), "Ctrl+-", icon="zoom-out")
        self.a_z100 = A("100%", lambda: self.set_zoom(100), "Ctrl+0", icon="zoom100"); self.a_pagecfg = A(_T("Параметры страницы…"), self.page_dialog, icon="page-setup")

    def tool(self, bar, a, show_text=False):
        b = QToolButton(); b.setDefaultAction(a); b.setAutoRaise(True)
        b.setToolButtonStyle(Qt.ToolButtonStyle.ToolButtonTextBesideIcon if show_text else Qt.ToolButtonStyle.ToolButtonIconOnly)
        if show_text: b.setMinimumWidth(66)
        bar.addWidget(b); return b
    def bar(self, name, rows=1):
        w = QWidget(); v = QVBoxLayout(w); v.setContentsMargins(0, 0, 0, 0); v.setSpacing(5); bars = []
        for _ in range(rows):
            tb = QToolBar(); tb.setMovable(False); tb.setIconSize(QSize(20, 20)); v.addWidget(tb); bars.append(tb)
        v.addStretch(1); self.tabs.addTab(w, name); return bars if rows > 1 else bars[0]

    def build_ribbon(self):
        file_btn = QToolButton(); file_btn.setObjectName("file"); file_btn.setText(_T("Файл")); drop(file_btn); file_btn.setPopupMode(QToolButton.ToolButtonPopupMode.InstantPopup)
        m = glass_menu(QMenu(file_btn)); m.setLayoutDirection(Qt.LayoutDirection.LeftToRight)
        for a in (self.a_new, self.a_open, None, self.a_save, self.a_saveas, self.a_pdf, None, self.a_prev, self.a_print, None, self.a_quit):
            m.addSeparator() if a is None else m.addAction(a)
        file_btn.setMenu(m); left = QWidget(); hl = QHBoxLayout(left); hl.setContentsMargins(0, 0, 4, 0); hl.setSpacing(4); hl.addWidget(Lights(self)); hl.addWidget(file_btn); left.setMinimumHeight(38); self.tabs.setCornerWidget(left, Qt.Corner.TopLeftCorner)
        self.ttl = QLabel(); self.ttl.setObjectName("ttl"); self.ttl.setMinimumHeight(38); self.tabs.setCornerWidget(self.ttl, Qt.Corner.TopRightCorner)
        t, t2 = self.bar(_T("Главная"), 2); T = lambda a, w=False: self.tool(t, a, w)
        for a in (self.a_undo, self.a_redo): T(a)
        t.addSeparator()
        for a in (self.a_cut, self.a_copy, self.a_paste, self.a_pastep): T(a)
        t.addSeparator()
        self.style_box = QComboBox(); self.style_box.addItems(STYLES); self.style_box.setFixedWidth(130); self.style_box.activated.connect(lambda i: self.apply_style(STYLES[i])); t.addWidget(self.style_box)
        self.font_box = QFontComboBox(); _m = self.font_box.model(); _m.setStringList([f for f in _m.stringList() if not f.startswith("HyperClock")]); self.font_box.setFixedWidth(170); self.font_box.setCurrentFont(QFont("Inter")); self.font_box.activated.connect(lambda _: self.set_font(self.font_box.currentFont().family())); t.addWidget(self.font_box)
        self.size_box = QComboBox(); self.size_box.setEditable(True); self.size_box.setFixedWidth(64); self.size_box.addItems([str(s) for s in SIZES]); self.size_box.setCurrentText("11")
        self.size_box.activated.connect(lambda _: self.set_size(self.size_box.currentText())); self.size_box.lineEdit().editingFinished.connect(lambda: self.set_size(self.size_box.currentText())); t.addWidget(self.size_box)
        for a in (self.a_bigger, self.a_smaller, self.a_case): T(a)
        t = t2; T = lambda a, w=False: self.tool(t, a, w)
        for a in (self.a_b, self.a_i, self.a_u, self.a_s, self.a_sup, self.a_sub, self.a_color, self.a_hl, self.a_clear): T(a)
        t.addSeparator()
        for a in (self.a_l, self.a_c, self.a_r, self.a_j, self.a_bul, self.a_num, self.a_out, self.a_ind): T(a)
        t.addSeparator()
        ls = QComboBox(); ls.setToolTip(_T("Междустрочный интервал")); ls.addItems(["1.0", "1.15", "1.5", "2.0", "2.5", "3.0"]); ls.setCurrentIndex(0); ls.setFixedWidth(64)
        ls.activated.connect(lambda _: self.line_spacing(float(ls.currentText()))); self.ls_box = ls; t.addWidget(ls)
        for a in (self.a_find, self.a_repl): T(a)
        t = self.bar(_T("Вставка")); T = lambda a: self.tool(t, a)
        for a in (self.a_table, self.a_img, self.a_link, self.a_hr, self.a_pb, self.a_date, self.a_sym): T(a)
        t.addSeparator()
        tm = QToolButton(); tm.setText(_T("Таблица")); drop(tm); tm.setPopupMode(QToolButton.ToolButtonPopupMode.InstantPopup); mm = glass_menu(QMenu(tm)); mm.setLayoutDirection(Qt.LayoutDirection.LeftToRight)
        for txt, fn in ((_T("Строка выше"), lambda: self.tbl("row_above")), (_T("Строка ниже"), lambda: self.tbl("row_below")), (_T("Столбец слева"), lambda: self.tbl("col_left")),
                        (_T("Столбец справа"), lambda: self.tbl("col_right")), (None, None), (_T("Удалить строку"), lambda: self.tbl("del_row")), (_T("Удалить столбец"), lambda: self.tbl("del_col")),
                        (None, None), (_T("Объединить ячейки"), lambda: self.tbl("merge")), (_T("Разделить ячейку"), lambda: self.tbl("split")), (None, None),
                        (_T("Цвет ячейки…"), lambda: self.tbl("shade")), (_T("Граница таблицы…"), lambda: self.tbl("border")), (_T("Удалить таблицу"), lambda: self.tbl("del_table"))):
            mm.addSeparator() if txt is None else mm.addAction(txt, fn)
        tm.setMenu(mm); t.addWidget(tm)
        t = self.bar(_T("Макет")); T = lambda a: self.tool(t, a)
        T(self.a_pagecfg); t.addSeparator()
        for txt, fn in ((_T("Отступ слева…"), lambda: self.para_num("left")), (_T("Первая строка…"), lambda: self.para_num("first")), (_T("Интервал перед…"), lambda: self.para_num("before")), (_T("Интервал после…"), lambda: self.para_num("after"))):
            b = QToolButton(); b.setText(txt); b.setAutoRaise(True); b.clicked.connect(fn); t.addWidget(b)
        t = self.bar(_T("Вид")); T = lambda a: self.tool(t, a)
        T(self.a_zout); self.tool(t, self.a_z100, True); T(self.a_zin)
        t.addSeparator(); T(self.a_prev)

    def build_status(self):
        sb = self.statusBar(); sb.setSizeGripEnabled(False); self.lbl = QLabel(); sb.addWidget(self.lbl)
        self.zlbl = QLabel("100%"); self.zs = QSlider(Qt.Orientation.Horizontal); self.zs.setRange(40, 300); self.zs.setValue(100); self.zs.setFixedWidth(160)
        self.zs.valueChanged.connect(self.set_zoom); sb.addPermanentWidget(self.zs); sb.addPermanentWidget(self.zlbl)

    def merge(self, fmt):
        c = self.ed.textCursor()
        if not c.hasSelection(): c.select(QTextCursor.SelectionType.WordUnderCursor)
        c.mergeCharFormat(fmt); self.ed.mergeCurrentCharFormat(fmt)
    def toggle(self, k):
        f = QTextCharFormat(); cur = self.ed.currentCharFormat()
        if k == "b": f.setFontWeight(QFont.Weight.Normal if cur.fontWeight() >= 600 else QFont.Weight.Bold)
        elif k == "i": f.setFontItalic(not cur.fontItalic())
        elif k == "u": f.setFontUnderline(not cur.fontUnderline())
        elif k == "s": f.setFontStrikeOut(not cur.fontStrikeOut())
        self.merge(f)
    def script(self, sup):
        cur = self.ed.currentCharFormat().verticalAlignment(); want = QTextCharFormat.VerticalAlignment.AlignSuperScript if sup else QTextCharFormat.VerticalAlignment.AlignSubScript
        f = QTextCharFormat(); f.setVerticalAlignment(QTextCharFormat.VerticalAlignment.AlignNormal if cur == want else want); self.merge(f)
    def set_font(self, fam):
        f = QTextCharFormat(); f.setFontFamilies([fam]); self.merge(f); self.ed.setFocus()
    def set_size(self, s):
        try: v = float(s.replace(",", "."))
        except ValueError: return
        if 1 <= v <= 400:
            f = QTextCharFormat(); f.setFontPointSize(v); self.merge(f)
        self.ed.setFocus()
    def step_size(self, d):
        cur = self.ed.currentCharFormat().fontPointSize() or self.ed.document().defaultFont().pointSizeF() or 11
        bigger = [s for s in SIZES if s > cur] if d > 0 else [s for s in SIZES if s < cur]
        self.set_size(str(bigger[0] if d > 0 and bigger else bigger[-1] if bigger else cur))
    def pick_color(self):
        c = QColorDialog.getColor(self.ed.currentCharFormat().foreground().color(), self, _T("Цвет текста"))
        if c.isValid(): f = QTextCharFormat(); f.setForeground(c); self.merge(f)
    def pick_highlight(self):
        c = QColorDialog.getColor(QColor("#ffff00"), self, _T("Выделение цветом"))
        if c.isValid(): f = QTextCharFormat(); f.setBackground(c); self.merge(f)
    def clear_format(self):
        c = self.ed.textCursor(); base = QTextCharFormat(); base.setFontPointSize(11); base.setFontFamilies(["Inter"])
        if c.hasSelection(): c.setCharFormat(base)
        else: self.ed.setCurrentCharFormat(base)
    def change_case(self):
        c = self.ed.textCursor()
        if not c.hasSelection(): return
        t = c.selectedText(); n = t.lower() if t.isupper() else (t.title() if t.islower() else t.upper()); c.insertText(n)
    def align(self, a):
        self.ed.setAlignment(a)
    def make_list(self, style):
        c = self.ed.textCursor()
        if c.currentList() is not None and c.currentList().format().style() == style:
            b = c.blockFormat(); b.setIndent(0); c.setBlockFormat(b); c.currentList().remove(c.block()); self.sync_block(); return
        c.beginEditBlock(); lf = QTextListFormat(); lf.setStyle(style)
        lf.setIndent(max(1, c.blockFormat().indent() + 1) if c.currentList() is None else c.currentList().format().indent()); c.createList(lf); c.endEditBlock(); self.sync_block()
    def indent(self, d):
        c = self.ed.textCursor(); lst = c.currentList()
        if lst is not None:
            lf = lst.format(); n = max(1, min(8, lf.indent() + d)); lf.setIndent(n); lst.setFormat(lf); return
        b = c.blockFormat(); b.setIndent(max(0, b.indent() + d)); c.setBlockFormat(b)
    def line_spacing(self, k):
        c = self.ed.textCursor(); b = c.blockFormat(); b.setLineHeight(k * 100, QTextBlockFormat.LineHeightTypes.ProportionalHeight.value); c.setBlockFormat(b); self.ed.setFocus()
    def para_num(self, which):
        c = self.ed.textCursor(); b = c.blockFormat()
        cur = {"left": b.leftMargin(), "first": b.textIndent(), "before": b.topMargin(), "after": b.bottomMargin()}[which]
        v, ok = QInputDialog.getDouble(self, _T("Абзац"), {"left": _T("Отступ слева, пт:"), "first": _T("Отступ первой строки, пт:"), "before": _T("Интервал перед абзацем, пт:"), "after": _T("Интервал после абзаца, пт:")}[which], cur * 0.75, -500, 1000, 1)
        if not ok: return
        px = v / 0.75
        if which == "left": b.setLeftMargin(px)
        elif which == "first": b.setTextIndent(px)
        elif which == "before": b.setTopMargin(px)
        else: b.setBottomMargin(px)
        c.setBlockFormat(b)
    def apply_style(self, name):
        c = self.ed.textCursor(); c.beginEditBlock()
        size, bold, ital, fam, col, lvl = 11, False, False, "Inter", "#111111", 0
        if name == _T("Заголовок"): size, bold, lvl = 28, True, 1
        elif name == _T("Заголовок 1"): size, bold, lvl = 20, True, 1
        elif name == _T("Заголовок 2"): size, bold, lvl = 16, True, 2
        elif name == _T("Заголовок 3"): size, bold, lvl = 14, True, 3
        elif name == _T("Подзаголовок"): size, ital, col = 14, True, "#5a5f6b"
        elif name == _T("Цитата"): ital, col = True, "#4a4f5c"
        elif name == _T("Код"): fam = "monospace"
        f = QTextCharFormat(); f.setFontPointSize(size); f.setFontWeight(QFont.Weight.Bold if bold else QFont.Weight.Normal); f.setFontItalic(ital)
        f.setForeground(QColor(col)); f.setFontFamilies([fam])
        first, last = sorted((c.selectionStart(), c.selectionEnd())); b = self.ed.document().findBlock(first)
        while b.isValid() and b.position() <= max(first, last - (1 if last > first else 0)):
            bc = QTextCursor(b); bf = bc.blockFormat(); bf.setHeadingLevel(lvl); bf.setTopMargin(12 if lvl else 0); bf.setBottomMargin(4 if lvl else 0)
            bf.setLeftMargin(28 if name == _T("Цитата") else 0)
            if name == _T("Код"): bf.setBackground(QColor("#f1f2f5"))
            else: bf.clearBackground()
            bc.setBlockFormat(bf); bc.movePosition(QTextCursor.MoveOperation.EndOfBlock, QTextCursor.MoveMode.KeepAnchor); bc.mergeCharFormat(f); b = b.next()
        c.endEditBlock(); self.ed.setCurrentCharFormat(f); self.ed.setFocus(); self.sync_block()

    def sync_format(self, f):
        for a, v in ((self.a_b, f.fontWeight() >= 600), (self.a_i, f.fontItalic()), (self.a_u, f.fontUnderline()), (self.a_s, f.fontStrikeOut()),
                     (self.a_sup, f.verticalAlignment() == QTextCharFormat.VerticalAlignment.AlignSuperScript), (self.a_sub, f.verticalAlignment() == QTextCharFormat.VerticalAlignment.AlignSubScript)):
            a.setChecked(bool(v))
        fam = f.font().family()
        if fam: self.font_box.blockSignals(True); self.font_box.setCurrentFont(QFont(fam)); self.font_box.blockSignals(False)
        ps = f.fontPointSize() or self.ed.document().defaultFont().pointSizeF() or 11
        self.size_box.blockSignals(True); self.size_box.setCurrentText(("%g" % ps)); self.size_box.blockSignals(False)
    def sync_block(self):
        c = self.ed.textCursor(); b = c.blockFormat(); al = b.alignment()
        for a, k in ((self.a_l, Qt.AlignmentFlag.AlignLeft), (self.a_c, Qt.AlignmentFlag.AlignHCenter), (self.a_r, Qt.AlignmentFlag.AlignRight), (self.a_j, Qt.AlignmentFlag.AlignJustify)):
            a.setChecked(bool(al & k))
        lst = c.currentList(); st = lst.format().style() if lst else None
        self.a_bul.setChecked(st in (QTextListFormat.Style.ListDisc, QTextListFormat.Style.ListCircle, QTextListFormat.Style.ListSquare))
        self.a_num.setChecked(st == QTextListFormat.Style.ListDecimal)
        hl = b.headingLevel(); sz = c.charFormat().fontPointSize()
        name = _T("Обычный") if hl == 0 else (_T("Заголовок") if hl == 1 and sz >= 26 else _T("Заголовок {0}").format(hl))
        self.style_box.blockSignals(True); self.style_box.setCurrentText(name); self.style_box.blockSignals(False)

    def paste_plain(self):
        t = QApplication.clipboard().text()
        if t: self.ed.textCursor().insertText(t, self.ed.currentCharFormat())
    def insert_table(self):
        d = TableDialog(self)
        if d.exec() != QDialog.DialogCode.Accepted: return
        fm = QTextTableFormat(); fm.setBorder(d.b.value()); fm.setBorderStyle(QTextTableFormat.BorderStyle.BorderStyle_Solid); fm.setCellPadding(5); fm.setCellSpacing(0)
        fm.setBorderCollapse(True); fm.setWidth(QTextLength(QTextLength.Type.PercentageLength, 100)); fm.setBorderBrush(QColor("#808080"))
        c = self.ed.textCursor(); c.beginEditBlock(); t = c.insertTable(d.r.value(), d.c.value(), fm)
        if d.h.isChecked():
            for i in range(t.columns()):
                cell = t.cellAt(0, i); cf = cell.format(); cf.setBackground(QColor("#e9ecf3")); cell.setFormat(cf)
                cc = cell.firstCursorPosition(); f = QTextCharFormat(); f.setFontWeight(QFont.Weight.Bold); cc.setBlockCharFormat(f)
        for r in range(t.rows()):
            for k in range(t.columns()):
                cc = t.cellAt(r, k).firstCursorPosition(); lst = cc.currentList()
                if lst is not None: lst.remove(cc.block()); bf = cc.blockFormat(); bf.setIndent(0); cc.setBlockFormat(bf)
        c.endEditBlock()
    def tbl(self, what):
        c = self.ed.textCursor(); t = c.currentTable()
        if t is None: QMessageBox.information(self, APP, _T("Поставьте курсор в ячейку таблицы.")); return
        cell = t.cellAt(c)
        if what == "row_above": t.insertRows(cell.row(), 1)
        elif what == "row_below": t.insertRows(cell.row() + cell.rowSpan(), 1)
        elif what == "col_left": t.insertColumns(cell.column(), 1)
        elif what == "col_right": t.insertColumns(cell.column() + cell.columnSpan(), 1)
        elif what == "del_row" and t.rows() > 1: t.removeRows(cell.row(), 1)
        elif what == "del_col" and t.columns() > 1: t.removeColumns(cell.column(), 1)
        elif what == "del_row" or what == "del_col" or what == "del_table":
            a = QTextCursor(t.firstCursorPosition()); a.setPosition(t.firstPosition() - 1); a.setPosition(t.lastPosition() + 1, QTextCursor.MoveMode.KeepAnchor); a.removeSelectedText()
        elif what == "merge":
            if c.hasSelection(): t.mergeCells(c)
        elif what == "split": t.splitCell(cell.row(), cell.column(), 1, 1)
        elif what == "shade":
            col = QColorDialog.getColor(QColor("#e9ecf3"), self, _T("Цвет заливки"))
            if col.isValid():
                cells = []
                if c.hasSelection():
                    r0, rn, c0, cn = c.selectedTableCells()[0:4] if hasattr(c, "selectedTableCells") else (cell.row(), 1, cell.column(), 1)
                    cells = [t.cellAt(r, k) for r in range(r0, r0 + rn) for k in range(c0, c0 + cn)]
                else: cells = [cell]
                for ce in cells: cf = ce.format(); cf.setBackground(col); ce.setFormat(cf)
        elif what == "border":
            v, ok = QInputDialog.getInt(self, _T("Граница таблицы"), _T("Толщина, px (0 - без границы):"), int(t.format().border()), 0, 10)
            if ok: f = t.format(); f.setBorder(v); t.setFormat(f)
    def add_image(self, img, name=None):
        name = name or "img-%d" % QDateTime.currentMSecsSinceEpoch(); self.ed.document().addResource(QTextDocument.ResourceType.ImageResource, QUrl(name), img)
        maxw = int(self.page_width_px() - self.margins_px()[0] - self.margins_px()[2]); fi = QTextImageFormat(); fi.setName(name)
        fi.setWidth(min(img.width(), maxw)); fi.setHeight(img.height() * min(img.width(), maxw) / max(1, img.width())); self.ed.textCursor().insertImage(fi)
    def insert_image_file(self):
        p, _ = QFileDialog.getOpenFileName(self, _T("Вставка картинки"), str(Path.home() / "Pictures"), _T("Картинки (*.png *.jpg *.jpeg *.gif *.bmp *.webp *.svg)"))
        if p:
            img = QImage(p)
            if img.isNull(): QMessageBox.warning(self, APP, _T("Не удалось открыть картинку.")); return
            self.add_image(img)
    def insert_link(self):
        c = self.ed.textCursor(); cur = self.ed.currentCharFormat().anchorHref()
        url, ok = QInputDialog.getText(self, _T("Ссылка"), _T("Адрес (пусто - убрать ссылку):"), text=cur or "https://")
        if not ok: return
        f = QTextCharFormat()
        if url.strip(): f.setAnchor(True); f.setAnchorHref(url.strip()); f.setForeground(QColor("#0563C1")); f.setFontUnderline(True)
        else: f.setAnchor(False); f.setAnchorHref(""); f.setForeground(QColor("#111111")); f.setFontUnderline(False)
        if c.hasSelection(): c.mergeCharFormat(f)
        elif url.strip(): c.insertText(url.strip(), f)
    def open_link(self, href):
        import subprocess
        try: subprocess.Popen(["xdg-open", href], start_new_session=True)
        except OSError: pass
    def insert_rule(self): self.ed.textCursor().insertHtml("<hr/>")
    def page_break(self):
        c = self.ed.textCursor(); c.insertBlock(); b = c.blockFormat(); b.setPageBreakPolicy(QTextFormat.PageBreakFlag.PageBreak_AlwaysBefore); c.setBlockFormat(b)
    def insert_date(self): self.ed.textCursor().insertText(QDateTime.currentDateTime().toString("dd.MM.yyyy HH:mm"))
    def insert_symbol(self):
        s, ok = QInputDialog.getItem(self, _T("Символ"), _T("Выберите:"), ["—", "–", "«»", "„“", "©", "®", "™", "°", "±", "×", "÷", "≈", "≠", "≤", "≥", "∞", "√", "π", "€", "₽", "£", "¥", "§", "¶", "•", "→", "←", "↑", "↓", "✓", "✗", "★", "…"], 0, False)
        if ok: self.ed.textCursor().insertText(s)

    def page_width_px(self):
        ps = QPageSize(PAPER[self.page["size"]]).size(QPageSize.Unit.Millimeter); w = ps.height() if self.page["landscape"] else ps.width(); return w / 25.4 * 96
    def margins_px(self): return tuple(self.page[k] / 2.54 * 96 for k in ("l", "t", "r", "b"))
    def page_px(self):
        ps = QPageSize(PAPER[self.page["size"]]).size(QPageSize.Unit.Millimeter); w, h = (ps.height(), ps.width()) if self.page["landscape"] else (ps.width(), ps.height())
        return w / 25.4 * 96, h / 25.4 * 96
    def apply_page(self):
        w, h = self.page_px(); l, tp, r, b = self.margins_px(); self.ed.setFixedWidth(int(w)); self.ed.guides = (tp, h - tp - b)
        self.ed.setStyleSheet(f"QTextEdit {{ background: white; color: #111; selection-background-color: #b3d4ff; padding: {int(tp)}px {int(r)}px {int(b)}px {int(l)}px; }}")
        self.fit_height()
    def fit_height(self):
        w, h = self.page_px(); l, tp, r, b = self.margins_px(); doc = self.ed.document(); doc.setTextWidth(self.ed.viewport().width())
        need = int(doc.size().height() + tp + b + 4); pages = max(1, -(-need // int(h)))
        self.ed.setFixedHeight(pages * int(h)); self.scene.setSceneRect(self.proxy.sceneBoundingRect().adjusted(-40, -24, 40, 24))
    def reveal(self):
        r = self.ed.cursorRect(); self.view.ensureVisible(self.proxy.mapToScene(r.x(), r.y(), r.width(), r.height()).boundingRect(), 20, 60)
    def page_dialog(self):
        d = PageDialog(self, self.page)
        if d.exec() == QDialog.DialogCode.Accepted: self.page = d.result_page(); self.apply_page(); self.ed.document().setModified(True)
    def set_zoom(self, z):
        z = max(40, min(300, int(z))); self.zoom = z
        if self.zs.value() != z: self.zs.blockSignals(True); self.zs.setValue(z); self.zs.blockSignals(False)
        self.zlbl.setText(f"{z}%"); self.view.setTransform(QTransform().scale(z / 100, z / 100))
    def wheelEvent(self, e):
        if e.modifiers() & Qt.KeyboardModifier.ControlModifier: self.set_zoom(self.zoom + (10 if e.angleDelta().y() > 0 else -10)); e.accept()
        else: super().wheelEvent(e)

    def update_stats(self):
        t = self.ed.toPlainText().replace("\ufffc", ""); words = len(re.findall(r"\S+", t)); ch = len(t.replace("\n", ""))
        h = self.ed.document().size().height(); ph = max(1.0, self.ed.guides[1]); pages = max(1, int(h // ph) + (1 if h % ph > 1 else 0))
        c = self.ed.textCursor(); self.lbl.setText(_T("Страниц: {0}    Слов: {1}    Знаков: {2}    Стр. {3}, поз. {4}").format(pages, words, ch, c.blockNumber() + 1, c.positionInBlock() + 1))
        QTimer.singleShot(0, self.fit_height)
    def update_title(self, *_):
        self.setWindowTitle(f"{self.path.name if self.path else 'Без имени'}{' •' if self.ed.document().isModified() else ''} - {APP}"); n = (self.path.name if self.path else _T("Без имени")); self.ttl.setText((n if len(n) < 44 else n[:20] + "…" + n[-20:]) + (" •" if self.ed.document().isModified() else ""))

    def maybe_save(self):
        if not self.ed.document().isModified(): return True
        r = QMessageBox.question(self, APP, _T("Сохранить изменения в документе?"), QMessageBox.StandardButton.Save | QMessageBox.StandardButton.Discard | QMessageBox.StandardButton.Cancel)
        if r == QMessageBox.StandardButton.Save: return self.save()
        return r == QMessageBox.StandardButton.Discard
    def closeEvent(self, e): e.accept() if self.maybe_save() else e.ignore()
    def new_doc(self):
        if not self.maybe_save(): return
        self.ed.clear(); self.path = None; self.ed.setCurrentCharFormat(QTextCharFormat()); self.ed.document().setModified(False); self.update_title()
    def open_dialog(self):
        if not self.maybe_save(): return
        p, _ = QFileDialog.getOpenFileName(self, _T("Открыть"), str(Path.home() / "Documents"), OPEN_FILTER)
        if p: self.open_path(p)
    def open_path(self, p):
        p = Path(p); ext = p.suffix.lower(); d = self.ed.document()
        try:
            if ext == ".docx":
                pg = docx_io.load_docx(str(p), d); self.page.update(size=self.guess_paper(pg), landscape=pg["landscape"], **{k: pg[k] / 1440 * 2.54 for k in ("l", "t", "r", "b")}); self.apply_page()
            elif ext in (".html", ".htm"): d.setHtml(p.read_text(encoding="utf-8", errors="replace"))
            elif ext in (".odt", ".ott"): import other_io; d.setHtml(other_io.odt_html(p))
            elif ext == ".rtf": import other_io; d.setHtml(other_io.rtf_html(p))
            elif ext == ".doc": import other_io; d.setPlainText(other_io.doc_text(p))
            elif ext == ".md": d.setMarkdown(p.read_text(encoding="utf-8", errors="replace"))
            else: d.setPlainText(p.read_text(encoding="utf-8", errors="replace"))
        except Exception as ex:
            QMessageBox.warning(self, APP, _T("Не удалось открыть файл:\n{0}").format(ex)); return
        self.path = p; d.setModified(False); self.update_title(); self.update_stats()
    def guess_paper(self, pg):
        for n, i in PAPER.items():
            s = QPageSize(i).size(QPageSize.Unit.Millimeter)
            if abs(min(pg["w"], pg["h"]) / 1440 * 25.4 - min(s.width(), s.height())) < 3 and abs(max(pg["w"], pg["h"]) / 1440 * 25.4 - max(s.width(), s.height())) < 3: return n
        return self.page["size"]
    def save(self):
        return self.write(self.path) if self.path and self.path.suffix.lower() in (".docx", ".html", ".htm", ".md", ".txt") else self.save_as()
    def save_as(self):
        p, flt = QFileDialog.getSaveFileName(self, _T("Сохранить как"), str((self.path.parent if self.path else Path.home() / "Documents") / (self.path.stem if self.path else _T("Документ"))), SAVE_FILTER)
        if not p: return False
        pp = Path(p)
        if not pp.suffix:
            m = re.search(r"\*(\.\w+)", flt); pp = pp.with_suffix(m.group(1) if m else ".docx")
        return self.write(pp)
    def html_with_images(self):
        d = self.ed.document(); html = d.toHtml()
        def emb(m):
            name = m.group(1); img = d.resource(QTextDocument.ResourceType.ImageResource, QUrl(name))
            if not isinstance(img, QImage) or name.startswith("data:"): return m.group(0)
            b = QBuffer(); b.open(QIODevice.OpenModeFlag.WriteOnly); img.save(b, "PNG"); return 'src="data:image/png;base64,%s"' % base64.b64encode(bytes(b.data())).decode()
        return re.sub(r'src="([^"]+)"', emb, html)
    def write(self, p):
        p = Path(p); ext = p.suffix.lower(); d = self.ed.document()
        try:
            if ext == ".docx":
                pg = {"landscape": self.page["landscape"], "l": int(self.page["l"] / 2.54 * 1440), "t": int(self.page["t"] / 2.54 * 1440), "r": int(self.page["r"] / 2.54 * 1440), "b": int(self.page["b"] / 2.54 * 1440)}
                s = QPageSize(PAPER[self.page["size"]]).size(QPageSize.Unit.Millimeter); pg["w"], pg["h"] = int(s.width() / 25.4 * 1440), int(s.height() / 25.4 * 1440); docx_io.save_docx(d, str(p), pg)
            elif ext in (".html", ".htm"): p.write_text(self.html_with_images(), encoding="utf-8")
            elif ext == ".md": p.write_text(d.toMarkdown(), encoding="utf-8")
            elif ext == ".txt": p.write_text(d.toPlainText().replace("\ufffc", ""), encoding="utf-8")
            elif ext == ".odt":
                w = QTextDocumentWriter(str(p)); w.setFormat(QByteArray(b"ODF"))
                if not w.write(d): raise OSError(_T("не удалось записать ODT"))
            elif ext == ".pdf": self.export_pdf(str(p)); return True
            else: raise ValueError(_T("неизвестный формат {0}").format(ext))
        except Exception as ex:
            QMessageBox.warning(self, APP, _T("Не удалось сохранить файл:\n{0}").format(ex)); return False
        if ext in (".docx", ".html", ".htm", ".md", ".txt"): self.path = p; d.setModified(False); self.update_title()
        self.statusBar().showMessage(_T("Сохранено: {0}").format(p.name), 4000); return True
    def printer(self):
        pr = QPrinter(QPrinter.PrinterMode.HighResolution); l, t, r, b = (self.page[k] * 10 for k in ("l", "t", "r", "b"))
        pr.setPageSize(QPageSize(PAPER[self.page["size"]])); pr.setPageOrientation(QPageLayout.Orientation.Landscape if self.page["landscape"] else QPageLayout.Orientation.Portrait)
        pr.setPageMargins(QMarginsF(l, t, r, b), QPageLayout.Unit.Millimeter); return pr
    def export_pdf(self, path=None):
        if not path or path is False:
            path, _ = QFileDialog.getSaveFileName(self, _T("Экспорт в PDF"), str(Path.home() / "Documents" / ((self.path.stem if self.path else _T("Документ")) + ".pdf")), "PDF (*.pdf)")
            if not path: return
        pr = self.printer(); pr.setOutputFormat(QPrinter.OutputFormat.PdfFormat); pr.setOutputFileName(path); self.ed.document().print(pr); self.statusBar().showMessage(_T("PDF сохранён: {0}").format(Path(path).name), 4000)
    def print_doc(self):
        pr = self.printer()
        if QPrintDialog(pr, self).exec() == QDialog.DialogCode.Accepted: self.ed.document().print(pr)
    def print_preview(self):
        pr = self.printer(); d = QPrintPreviewDialog(pr, self); d.paintRequested.connect(lambda p: self.ed.document().print(p)); d.resize(900, 700); d.exec()

if __name__ == "__main__":
    os.environ.setdefault("QT_QPA_PLATFORM", "xcb")
    app = install(QApplication(sys.argv)); app.setApplicationName("hyperword"); app.setApplicationDisplayName(APP); app.setDesktopFileName("hyperword")
    app.setStyle("Fusion"); app.setFont(QFont("Inter", 10))
    try:
        sys.path.insert(0, str(Path(__file__).resolve().parents[2])); from common import setup_icons; setup_icons()
    except Exception: pass
    w = Main(sys.argv[1] if len(sys.argv) > 1 and Path(sys.argv[1]).exists() else None); w.show(); sys.exit(app.exec())
