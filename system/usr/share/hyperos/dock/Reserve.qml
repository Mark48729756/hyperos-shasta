import QtQuick
import QtQuick.Window
import org.kde.layershell as LayerShell
Window {
    visible: res.zone > 0; color: "transparent"; title: "HyperDockReserve"
    width: 1; height: 1
    flags: Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus | Qt.WindowTransparentForInput
    LayerShell.Window.scope: "hyperdock-reserve"
    LayerShell.Window.anchors: LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.layer: LayerShell.Window.LayerBottom
    LayerShell.Window.exclusionZone: res.zone
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
}