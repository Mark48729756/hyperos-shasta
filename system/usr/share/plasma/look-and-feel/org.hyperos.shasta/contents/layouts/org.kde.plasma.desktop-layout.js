panels().forEach(function (p) { p.remove(); });

var bar = new Panel();
bar.location = "top";
bar.height = 28;
bar.hiding = "none";
bar.floating = false;
bar.alignment = "left";
bar.lengthMode = "fill";

var m = bar.addWidget("org.kde.plasma.icon");
m.currentConfigGroup = ["General"];
m.writeConfig("url", "file:///usr/share/applications/hypermenu.desktop");
bar.addWidget("org.kde.plasma.appmenu");
bar.addWidget("org.kde.plasma.panelspacer");

var tray = bar.addWidget("org.kde.plasma.systemtray");
tray.currentConfigGroup = ["General"];
tray.writeConfig("extraItems", "org.kde.plasma.battery,org.kde.plasma.notifications");
tray.writeConfig("hiddenItems", "org.kde.plasma.clipboard,org.kde.plasma.devicenotifier,org.kde.plasma.mediacontroller,org.kde.plasma.networkmanagement,org.kde.plasma.bluetooth,org.kde.plasma.volume,org.kde.plasma.brightness,org.kde.plasma.keyboardlayout,org.kde.plasma.manage-inputmethod,org.kde.kdeconnect,org.kde.plasma.vault,org.kde.plasma.printmanager,org.kde.plasma.cameraindicator,org.kde.kupapplet,org.kde.plasma.keyboardindicator");
tray.writeConfig("showAllItems", "false");
var sp = bar.addWidget("org.kde.plasma.icon");            // Spotlight
sp.currentConfigGroup = ["General"];
sp.writeConfig("url", "file:///usr/share/applications/hyperspotlight-onlight.desktop");
var cc = bar.addWidget("org.kde.plasma.icon");
cc.currentConfigGroup = ["General"];
cc.writeConfig("url", "file:///usr/share/applications/hypercontrol-onlight.desktop");
var kb = bar.addWidget("org.kde.plasma.keyboardlayout");
kb.currentConfigGroup = ["General"];
kb.writeConfig("displayStyle", "1");
var clock = bar.addWidget("org.kde.plasma.digitalclock");
clock.currentConfigGroup = ["Appearance"];
clock.writeConfig("showDate", "true");
clock.writeConfig("dateFormat", "custom");
clock.writeConfig("customDateFormat", "d MMM");
clock.writeConfig("use24hFormat", "2");
clock.writeConfig("dateDisplayFormat", "BesideTime");
clock.writeConfig("autoFontAndSize", "false");
clock.writeConfig("fontFamily", "Inter");
clock.writeConfig("fontSize", "13");
clock.writeConfig("fontWeight", "600");

desktops().forEach(function (d) {
    d.wallpaperPlugin = "org.kde.image";
    d.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    d.writeConfig("Image", "file:///usr/share/wallpapers/HyperWave-Ember");
});
