import QtQuick
import org.kde.kwin as KWin
KWin.DesktopBackground {
    output: KWin.Workspace.activeScreen
    desktop: KWin.Workspace.currentDesktop
    activity: KWin.Workspace.currentActivity
}