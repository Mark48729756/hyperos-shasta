import QtQuick
import org.kde.plasma.plasmoid

WallpaperItem { id: root
    function url(p) { return p === "" ? "" : "file://" + p.split("/").map(encodeURIComponent).join("/") }
    readonly property string poster: String(root.configuration.Poster || "")
    readonly property string video: String(root.configuration.Video || "")
    Rectangle { anchors.fill: parent; color: "#0b1420" }
    Image { anchors.fill: parent; source: root.url(root.poster); fillMode: Image.PreserveAspectCrop; asynchronous: true; smooth: true; sourceSize: Qt.size(Math.max(640, root.width), 0) }
    Loader { id: covered; source: "Covered.qml"; onLoaded: item.area = Qt.binding(() => Qt.rect(root.Window.window ? root.Window.window.x : 0, root.Window.window ? root.Window.window.y : 0, root.width, root.height)) }
    Loader { id: locked; source: "Locked.qml" }
    Loader { anchors.fill: parent; active: root.video !== ""; source: "file:///usr/share/hyperos/lockscreen/LockVideo.qml"
        onLoaded: { item.src = Qt.binding(() => root.url(root.video)); item.hold = Qt.binding(() => (covered.item !== null && covered.item.full) || (locked.item !== null && locked.item.on)) } }
}
