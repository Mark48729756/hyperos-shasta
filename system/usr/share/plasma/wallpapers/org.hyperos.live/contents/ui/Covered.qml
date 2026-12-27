import QtQuick
import org.kde.taskmanager as TaskManager

Item { id: c
    property rect area; property bool full: false
    function look() { var n = false; for (var i = 0; i < all.count; i++) { var o = all.objectAt(i); if (o && o.big) n = true } full = n }
    TaskManager.VirtualDesktopInfo { id: vd }
    TaskManager.TasksModel { id: tasks; sortMode: TaskManager.TasksModel.SortDisabled; groupMode: TaskManager.TasksModel.GroupDisabled; virtualDesktop: vd.currentDesktop; screenGeometry: c.area; filterByVirtualDesktop: true; filterByScreen: true; filterMinimized: true }
    Instantiator { id: all; model: tasks; onObjectAdded: c.look(); onObjectRemoved: Qt.callLater(c.look)
        delegate: QtObject { required property var model; readonly property bool big: model.IsWindow === true && (model.IsMaximized === true || model.IsFullScreen === true) && model.IsMinimized !== true; onBigChanged: Qt.callLater(c.look) } }
}
