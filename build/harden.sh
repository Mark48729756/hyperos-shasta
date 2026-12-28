#!/bin/bash
export DEBIAN_FRONTEND=noninteractive; set -u
apt-get purge -y libpam-kwallet5 kwalletmanager budgie-sddm-theme qt6-virtualkeyboard-plugin rpcbind nfs-common cups-browsed >/dev/null 2>&1
rm -f /etc/sddm.conf.d/50-ubuntu-budgie.conf; rm -rf /usr/share/sddm/themes/ubuntu-budgie-login
for u in apport.service apport-autoreport.path apport-autoreport.timer apport-forward.socket ubuntu-advantage.service ua-reboot-cmds.service ua-timer.timer motd-news.timer networkd-dispatcher.service \
  nvmefc-boot-connections.service nvmf-autoconnect.service snapd.service snapd.seeded.service snapd.autoimport.service snapd.core-fixup.service snapd.recovery-chooser-trigger.service snapd.system-shutdown.service snapd.snap-repair.timer \
  rsyslog.service dmesg.service sddm-backgrounds-cache.path sddm-backgrounds-cache.service sddm-backgrounds-cache.timer hyper-clamonacc.service clamav-daemon.service; do systemctl disable "$u" >/dev/null 2>&1; done
for a in vim winetricks; do [ -f /usr/share/applications/$a.desktop ] && ! grep -q ^NoDisplay= /usr/share/applications/$a.desktop && sed -i "s/^\[Desktop Entry\]/[Desktop Entry]\nNoDisplay=true/" /usr/share/applications/$a.desktop; done
chmod 755 /usr/local/sbin/hyper-clam-ready; dpkg -s snapd >/dev/null 2>&1 && DEBIAN_FRONTEND=noninteractive apt-get purge -y snapd >/dev/null 2>&1
rm -f /var/crash/*.crash
fc-cache -f /usr/share/fonts/hyperos >/dev/null 2>&1 || true
systemctl disable accounts-daemon.service udisks2.service >/dev/null 2>&1
systemctl mask casper-md5check.service >/dev/null 2>&1
systemctl enable hyper-boot-list.service clamav-daemon.socket hyper-clam-ready.path clamav-freshclam.service apparmor.service ufw.service >/dev/null 2>&1
systemctl --global enable hyper-scan.path >/dev/null 2>&1
sed -i '/^NotifyClamd/d' /etc/clamav/freshclam.conf 2>/dev/null
mkdir -p /etc/apparmor.d/disable; ln -sf /etc/apparmor.d/firefox /etc/apparmor.d/disable/firefox
L=/usr/share/plasma/shells/org.kde.plasma.desktop/contents/lockscreen/LockScreen.qml
dpkg-divert --list "$L" | grep -q . || dpkg-divert --local --no-rename --divert /usr/share/hyperos/lockscreen/LockScreen.plasma "$L" >/dev/null
for l in ru_RU en_US uk_UA kk_KZ; do grep -q "^$l.UTF-8 UTF-8" /etc/locale.gen || echo "$l.UTF-8 UTF-8" >> /etc/locale.gen; done; locale-gen >/dev/null 2>&1
apt-get install -y --no-install-recommends firefox-l10n-uk firefox-l10n-kk >/dev/null 2>&1 || echo "языки Firefox: не скачались, останется русский и английский"
E=0; no() { echo "ОШИБКА защиты: $1"; E=1; }
dpkg -l rpcbind cups-browsed qt6-virtualkeyboard-plugin budgie-sddm-theme 2>/dev/null | grep -q '^ii' && no "остались лишние пакеты"
for p in hyperos.firefox hyperos.downloads hyperos.exe usr.share.hyperos.browser; do apparmor_parser -QKT /etc/apparmor.d/$p || no "профиль $p"; done
[ -L /etc/systemd/user/default.target.wants/hyper-scan.path ] || no "проверка загрузок не включена"
[ -e /etc/systemd/system/multi-user.target.wants/clamav-daemon.service ] && no "антивирус всё ещё в памяти постоянно"
for l in uk_UA kk_KZ; do locale -a | grep -qi "^$l.utf" || no "нет языка $l"; done
[ $E = 0 ] && echo "защита: готово"; exit $E
