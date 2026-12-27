import QtQuick
import org.kde.plasma.workspace.dbus as DBus

Item { id: l; property bool on: false
    DBus.SignalWatcher { busType: DBus.BusType.Session; service: "org.freedesktop.ScreenSaver"; path: "/ScreenSaver"; iface: "org.freedesktop.ScreenSaver"
        function dbusActiveChanged(v) { l.on = v === true || (v !== null && v.value === true) } }
}
