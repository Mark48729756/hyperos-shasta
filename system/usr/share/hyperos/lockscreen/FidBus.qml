import QtQuick
import QtCore
import Qt.labs.folderlistmodel

Item {
    id: bus
    signal message(string st, string pr, string lay)
    readonly property string home: String(StandardPaths.writableLocation(StandardPaths.RuntimeLocation))
    readonly property string own: home === "" ? "" : (home.indexOf("file:") === 0 ? home : "file://" + home) + "/hyperos-faceid"
    property bool found: false
    property int probe: 0
    Timer { interval: 1000; repeat: true; running: !bus.found; onTriggered: bus.probe++ }
    property string dirUrl: found ? own : ""

    FolderListModel {
        folder: !bus.found && bus.own !== "" ? bus.own + (bus.probe % 2 ? "/" : "") : ""
        nameFilters: ["hello.qml"]; showDirs: false
        onCountChanged: if (count > 0) bus.found = true
    }

    FolderListModel {
        id: fl
        folder: bus.dirUrl
        nameFilters: ["m??????.qml"]; showDirs: false
        sortField: FolderListModel.Name
        onCountChanged: bus.pump()
        onStatusChanged: bus.pump()
    }
    Loader { id: ld; visible: false }
    property string lastName: ""
    function pump() {
        if (fl.status !== FolderListModel.Ready) return
        var now = new Date().getTime(), first = (lastName === "")
        for (var i = 0; i < fl.count; i++) {
            var n = String(fl.get(i, "fileName"))
            if (n <= lastName) continue
            lastName = n
            var m = fl.get(i, "fileModified")
            if (first && m && (now - new Date(m).getTime()) > 60000) continue
            ld.source = ""; ld.source = fl.get(i, "fileUrl")
            if (ld.status === Loader.Ready && ld.item) message(String(ld.item.st), String(ld.item.pr), String(ld.item.lay))
        }
    }
    Timer { interval: 400; repeat: true; running: bus.found; onTriggered: bus.pump() }
}
