import QtQuick
Row {
    id: g
    property Item win
    property real px; property real py; property real pw; property real ph; property real pr; property real po: 1
    z: 10000; x: Math.floor(win.width / 2) - 10; y: win.height - 5
    function enc(v) { var n = Math.max(0, Math.min(65535, Math.round((v + 4096) * 4))); return Qt.rgba(Math.floor(n / 256) / 255, (n % 256) / 255, 173 / 255, 1) }
    Repeater { model: [g.enc(g.px), g.enc(g.py), g.enc(g.pw), g.enc(g.ph),
                       Qt.rgba(Math.min(255, Math.round(g.pr)) / 255, Math.max(0, Math.min(1, g.po)), 173 / 255, 1)]
        Rectangle { width: 4; height: 4; color: modelData; antialiasing: false } }
}
