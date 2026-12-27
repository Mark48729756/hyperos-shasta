import QtQuick
import "Icons.js" as Icons
Image { property string n: ""; property color c: "white"; property real sz: 18
    width: sz; height: sz; sourceSize: Qt.size(sz * 2, sz * 2); smooth: true; fillMode: Image.PreserveAspectFit
    source: { var h = c.toString(); return Icons.uri(n, h.length === 9 ? "#" + h.slice(3) : h) } opacity: c.a }
