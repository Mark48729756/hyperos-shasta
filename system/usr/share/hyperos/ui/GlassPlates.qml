import QtQuick
Row {
    id: g
    property Item win
    property var plates: []
    z: 10000; x: Math.floor(win.width / 2) - 10; y: win.height - 5
    function enc(v, b) { var n = Math.max(0, Math.min(65535, Math.round((v + 4096) * 4))); return Qt.rgba(Math.floor(n / 256) / 255, (n % 256) / 255, b / 255, 1) }
    Repeater { model: g.plates
        Row { readonly property var p: modelData
            Rectangle { width: 4; height: 4; antialiasing: false; color: g.enc(p.gx, 179) }
            Rectangle { width: 4; height: 4; antialiasing: false; color: g.enc(p.gy, 173) }
            Rectangle { width: 4; height: 4; antialiasing: false; color: g.enc(p.gw, 173) }
            Rectangle { width: 4; height: 4; antialiasing: false; color: g.enc(p.gh, 173) }
            Rectangle { width: 4; height: 4; antialiasing: false; color: Qt.rgba(Math.min(255, Math.round(p.gr)) / 255, Math.max(0, Math.min(1, p.go)), 173 / 255, 1) } } }
}
