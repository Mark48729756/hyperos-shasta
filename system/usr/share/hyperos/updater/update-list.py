#!/usr/bin/python3
"""Список файлов самой HyperOS для обновления с флешки: update-list.py <корень системы>. Пишет <корень>/usr/share/hyperos/update.list.
Берём то, чего нет ни в одном пакете Ubuntu, и файлы пакетов, которые мы изменили. Пакеты обновляет сама система.
Всё, что принадлежит владельцу компьютера (учётные записи, сеть, язык, раскладка, загрузчик), исключено здесь, в одном месте."""
import hashlib, os, re, sys
from pathlib import Path
R = Path(sys.argv[1]); INFO = R / "var/lib/dpkg/info"
KEEP = re.compile(r"""^(
 etc/(alternatives|ufw|xml|ssh|ssl|cups|casper|lvm|sudoers\.d|rc\d?\.d|init\.d|pam\.d/common-|NetworkManager/system-connections|cryptsetup-|dbus-1/machine|console-setup|apt/(sources|trusted|keyrings)|ld\.so\.cache|\.|java-|rcS|security/opasswd|nvme|samba|mysql|modules$|networks$|nsswitch|lighttpd|apparmor\.d/(local|tunables)/|default/linux-modules-nvidia|prime-discrete|dpkg|inputrc|profile$|pnm2ppa|odbcinst|sgml|newt|python3|overlayroot|rsyslog|cifs-utils|chatscripts|opt/|profile\.d/debuginfod|ca-certificates|initramfs-tools/modules|logrotate\.d/clamav|texmf|dictionaries-common|libblockdev|sane\.d|ppp|chrony/chrony\.keys)
 |etc/(passwd|group|shadow|gshadow|sub[ug]id|hostname|hosts|fstab|crypttab|mtab|localtime|timezone|locale|machine-id|resolv|adjtime|environment$|vconsole|vtrgb|mailname|papersize|shells|casper)
 |etc/default/(locale|keyboard|grub$|useradd|console-setup)|etc/xdg/(kxkbrc|kscreenlockerrc)$|etc/sddm\.conf(\.d/(20|zz|.*(live|autologin)))?|etc/systemd/system/sddm\.service\.d|etc/systemd/zram|etc/initramfs-tools/initramfs\.conf|etc/skel/Desktop|etc/X11/default-display-manager
 |usr/lib/(modules|locale|cups|python3|firmware|udev/hwdb)|usr/share/(mime/(?!packages/)|man|gdb|info|doc|python|perl|ca-certificates)|usr/share/hyperos/version\.d|boot/
 |usr/share/wayland-sessions/hyperos-installer|usr/share/applications/(hyperos-install|shasta-installer|mimeinfo\.cache)|usr/local/bin/(shasta-kiosk-session\.sh|hyper-installer-autostart)|usr/src/|opt/shasta-installer/
)|/__pycache__/|\.pyc$|/icon-theme\.cache$|casper|shasta-boot-router|hyperos-installer\.desktop$|\.dpkg-|/\.uuid$|giomodule\.cache$|gschemas\.compiled$|loaders\.cache$""", re.X)
DIRS = ("etc/", "usr/share/applications/", "usr/share/sounds/", "usr/share/wayland-sessions/", "usr/share/plasma/", "usr/share/kwin/", "usr/share/icons/breeze", "usr/lib/os-release", "usr/share/color-schemes/", "usr/share/grub/", "usr/share/plymouth/")

def usr(s): return re.sub(r"^(bin|sbin|lib|lib32|lib64)/", r"usr/\1/", s)
owned = {usr(l.strip().lstrip("/")) for f in INFO.glob("*.list") for l in f.read_text().splitlines()}
sums = {}
for f in INFO.glob("*.md5sums"):
    for l in f.read_text().splitlines():
        h, _, n = l.partition("  "); n = usr(n)
        if n.startswith(DIRS): sums[n] = h
for l in (R / "var/lib/dpkg/status").read_text(errors="ignore").splitlines():
    m = re.match(r" /(etc/\S+) ([0-9a-f]{32})( remove-on-upgrade)?$", l)
    if m: sums[m[1]] = m[2]
out = []
for top in ("etc", "usr", "opt"):
    for d, ds, fs in os.walk(R / top):
        for n in fs + [x for x in ds if os.path.islink(os.path.join(d, x))]:
            p = os.path.join(d, n); rel = os.path.relpath(p, R)
            if KEEP.search(rel) or not (os.path.islink(p) or os.path.isfile(p)): continue
            if os.path.islink(p):
                to = os.readlink(p)
                if "/alternatives/" in to or rel.startswith("etc/systemd/") and "hyper" not in rel + to and to != "/dev/null": continue
            if rel in owned:
                if rel not in sums or os.path.islink(p) or hashlib.md5(open(p, "rb").read()).hexdigest() == sums[rel]: continue
            out.append(rel)
t = R / "usr/share/hyperos/update.list"; out = sorted(set(out) | {"usr/share/hyperos/update.list"}); t.write_text("\n".join(out) + "\n"); print("файлов для обновления:", len(out))