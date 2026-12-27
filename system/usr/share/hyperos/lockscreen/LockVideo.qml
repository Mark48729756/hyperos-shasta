import QtQuick
import QtMultimedia

Item { id: v
    property string src: ""; property bool hold: false; readonly property bool ready: mp.position > 0 && mp.error === MediaPlayer.NoError
    onHoldChanged: go(); onSrcChanged: Qt.callLater(go)
    function go() { if (src === "") mp.stop(); else if (hold) mp.pause(); else mp.play() }
    MediaPlayer { id: mp; source: v.src; videoOutput: vo; loops: MediaPlayer.Infinite }
    VideoOutput { id: vo; anchors.fill: parent; fillMode: VideoOutput.PreserveAspectCrop; property bool seen: false; opacity: seen ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 350 } }
        Connections { target: v; function onReadyChanged() { if (v.ready) vo.seen = true } function onSrcChanged() { vo.seen = false } } }
    Component.onCompleted: go()
}
