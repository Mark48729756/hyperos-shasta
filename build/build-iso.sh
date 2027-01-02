#!/bin/bash
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd); WORK=${WORK:-/var/tmp/hyperos-build}
case "$WORK" in /mnt/*) echo "ОШИБКА: WORK на диске Windows (/mnt/...). squashfs там собирается битым. Используй WORK=/var/tmp/hyperos-build"; exit 1;; esac
apt-get update
apt-get install -y curl live-build debootstrap squashfs-tools xorriso cryptsetup-bin grub-common grub-pc-bin grub-efi-amd64-bin mtools ubuntu-keyring initramfs-tools zstd
[ -e /usr/share/debootstrap/scripts/resolute ] || ln -s gutsy /usr/share/debootstrap/scripts/resolute
for m in $(findmnt -rno TARGET | grep "^$WORK" | sort -r); do umount -l "$m" 2>/dev/null || true; done
mkdir -p "$WORK"; find "$WORK" -mindepth 1 -maxdepth 1 ! -name cache -exec rm -rf {} +
if findmnt -T "$WORK" -no OPTIONS | tr ',' '\n' | grep -qxE 'nodev|noexec'; then
  echo "WORK на nodev/noexec-ФС: перемонтирую с dev,exec"
  mount --bind "$WORK" "$WORK" && mount -o remount,bind,dev,exec "$WORK"
  trap 'umount -l "$WORK" 2>/dev/null || true' EXIT
fi
printf 'timeout = 30\ntries = 10\nwaitretry = 5\nretry_connrefused = on\n' > /tmp/hyperos-wgetrc; export WGETRC=/tmp/hyperos-wgetrc
cd "$WORK"
lb config --mode ubuntu --distribution resolute --architectures amd64 --archive-areas "main restricted universe multiverse" \
  --binary-images none --bootloader none --zsync false --iso-volume "HyperOS Shasta" --iso-application "HyperOS" --initramfs casper --memtest none --bootappend-live "quiet splash"
mkdir -p config/includes.chroot config/package-lists config/hooks config/packages.chroot
cp -a "$ROOT/overlay/." config/includes.chroot/
[ -f config/includes.chroot/usr/share/hyperos/version ] || { echo "ОШИБКА: overlay не скопирован из $ROOT/overlay (пусто или неполная папка?)"; exit 1; }
echo "overlay: $(find config/includes.chroot -type f | wc -l) файлов"
ls "$ROOT"/kernel/*.deb >/dev/null 2>&1 && cp "$ROOT"/kernel/*.deb config/packages.chroot/ || echo "(кастомное ядро не найдено: будет ядро Ubuntu)"
[ -f "$ROOT/assets/Google_Sans.zip" ] && { mkdir -p config/includes.chroot/usr/share/fonts/google-sans; unzip -qo "$ROOT/assets/Google_Sans.zip" -d config/includes.chroot/usr/share/fonts/google-sans; }
ls "$ROOT"/assets/Sacramento*.ttf >/dev/null 2>&1 || { mkdir -p "$ROOT/assets"; curl -fsSL -m 60 https://raw.githubusercontent.com/google/fonts/main/ofl/sacramento/Sacramento-Regular.ttf -o "$ROOT/assets/Sacramento-Regular.ttf" 2>/dev/null || rm -f "$ROOT/assets/Sacramento-Regular.ttf"; }
[ -d "$ROOT/assets" ] && ls "$ROOT"/assets/Sacramento*.ttf >/dev/null 2>&1 && { mkdir -p config/includes.chroot/usr/share/fonts/sacramento; cp "$ROOT"/assets/Sacramento*.ttf config/includes.chroot/usr/share/fonts/sacramento/; } || echo "(assets/Sacramento*.ttf не найден: hello в установщике будет запасным шрифтом)"
cat > config/package-lists/hyperos.list.chroot << 'PK'
kde-plasma-desktop
sddm
plasma-workspace
kwin-wayland
xwayland
xdg-desktop-portal-kde
pipewire
pipewire-pulse
wireplumber
ffmpeg
clamav
clamav-daemon
apparmor
apparmor-utils
bubblewrap
cryptsetup
tpm2-tools
overlayroot
flatpak
network-manager
systemd-resolved
netplan.io
dhcpcd-base
isc-dhcp-client
rfkill
iw
bluez
plymouth
plymouth-label
fonts-inter
python3-mutagen
python3-yaml
python3-pil
python3-gi
appstream
kate
python3-pyqt6
ark
qml6-module-org-kde-layershell
okular
haruna
python3-venv
python3-opencv
python3-numpy
python3-pip
libportaudio2
libglib2.0-bin
libnotify-bin
python3-pyqt6.qtqml
python3-pyqt6.qtquick
python3-pyqt6.qtsvg
python3-pyqt6.qtwebengine
qml6-module-qtquick
qml6-module-qtquick-controls
qml6-module-qtquick-layouts
qml6-module-qtquick-shapes
qml6-module-qtquick-window
qml6-module-qtquick-templates
qml6-module-qtqml-workerscript
linux-firmware
firmware-sof-signed
intel-microcode
amd64-microcode
ubuntu-drivers-common
mesa-vulkan-drivers
libgl1-mesa-dri
fwupd
libinput-tools
unattended-upgrades
cups
x11-utils
xdg-utils
gvfs
plocate
brightnessctl
playerctl
ufw
pkexec
xdg-dbus-proxy
systemd-zram-generator
mokutil
qml6-module-qtwebengine
qml6-module-qtmultimedia
qml6-module-qtquick-effects
qml6-module-qt-labs-platform
qml6-module-qt-labs-folderlistmodel
systemd-oomd
thermald
casper
initramfs-tools
zstd
linux-generic
linux-headers-generic
linux-firmware
dkms
wireless-regdb
iw
rfkill
usb-modeswitch
modemmanager
xserver-xorg-video-all
xserver-xorg-input-all
intel-media-va-driver
vulkan-tools
libwacom9
iio-sensor-proxy
fprintd
libpam-fprintd
bolt
printer-driver-all
printer-driver-gutenprint
hplip
sane-airscan
ipp-usb
avahi-daemon
bluez-obexd
v4l-utils
alsa-ucm-conf
alsa-utils
hdparm
nvme-cli
smartmontools
lm-sensors
power-profiles-daemon
cpufrequtils
exfatprogs
ntfs-3g
dosfstools
btrfs-progs
xfsprogs
f2fs-tools
cifs-utils
nfs-common
keyd
timeshift
kdeconnect
plasma-systemmonitor
plasma-nm
plasma-pa
bluedevil
powerdevil
ddcutil
i2c-tools
kscreen
kinfocenter
parted
gdisk
fonts-noto-core
kwin-style-aurorae
rsync
squashfs-tools
qt6-wayland
libxcb-cursor0
libxcb-shape0
libxcb-xinerama0
libxcb-icccm4
libxcb-keysyms1
libxcb-shape0
libxcb-image0
libxcb-render-util0
libxcb-xkb1
libxkbcommon-x11-0
grub-common
grub2-common
grub-pc-bin
grub-efi-amd64-bin
grub-efi-amd64-signed
shim-signed
efibootmgr
os-prober
locales
sudo
PK
cat > config/hooks/9000-hyperos.chroot << 'HK'
#!/bin/bash
if [ ! -f /usr/share/hyperos/version ] && [ -d /usr/share/hyperos-overlay ]; then cp -a /usr/share/hyperos-overlay/. /; echo "hook: overlay развёрнут из пакета"; fi
[ -f /usr/share/hyperos/version ] || { echo "ОШИБКА: overlay HyperOS не попал в образ, сборка остановлена"; exit 1; }
rm -rf /usr/share/hyperos-overlay
chmod 755 /usr/local/bin/* /usr/local/sbin/* /usr/local/lib/hyperos/*.sh /usr/local/lib/hyperos/*.py 2>/dev/null || true
sed -i 's/^X-KDE-Shortcuts=Alt+Space.*/X-KDE-Shortcuts=Alt+F2/' /usr/share/kglobalaccel/org.kde.krunner.desktop 2>/dev/null || true
/usr/local/bin/hyper-store-index /var/cache/hyperos/store.json || true
chmod 755 /etc/skel/Desktop/*.desktop 2>/dev/null || true
chmod -R go-w /usr/share/hyperos /usr/share/plasma /usr/share/aurorae /usr/share/kwin /usr/share/sddm /usr/share/plymouth /usr/share/fonts/inter /usr/local /etc/xdg /etc/skel /etc/sddm.conf.d 2>/dev/null || true
update-mime-database /usr/share/mime || true
update-desktop-database /usr/share/applications 2>/dev/null || true
cat > /etc/os-release << 'OSR'
VENDOR_NAME="Embededly Inc."
NAME="HyperOS"
PRETTY_NAME="HyperOS 1.0 beta"
VERSION="1.0 beta (Shasta)"
VERSION_ID="1.0"
ID=hyperos
ID_LIKE=debian
HOME_URL="https://hyperos.invalid/"
LOGO=hyperos
OSR
sed -i 's/^DISTRIB_DESCRIPTION=.*/DISTRIB_DESCRIPTION="HyperOS 1.0 beta"/' /etc/lsb-release || true
echo "HyperOS 1.0 beta \\n \\l" > /etc/issue; echo "HyperOS 1.0 beta" > /etc/issue.net
rm -f /etc/update-motd.d/* /etc/legal /usr/share/base-files/motd 2>/dev/null || true
for d in /usr/share/plasma/look-and-feel/*; do [ "$(basename "$d")" = org.hyperos.shasta ] || rm -rf "$d/contents/splash"; done
for d in /usr/share/plymouth/themes/*; do case "$(basename "$d")" in hyperos|details|text) ;; *) rm -rf "$d";; esac; done
apt-get purge -y calamares-settings-kubuntu calamares-settings-ubuntu ubiquity ubiquity-frontend-kde ubiquity-slideshow-kubuntu 2>/dev/null || true
rm -f /usr/share/applications/calamares*.desktop /usr/share/applications/*ubiquity*.desktop /usr/share/applications/*kubuntu*.desktop 2>/dev/null || true
rm -rf /usr/share/calamares/branding/kubuntu /usr/share/calamares/branding/ubuntu 2>/dev/null || true
find /etc/skel /usr/share/applications -iname '*install*kubuntu*' -delete 2>/dev/null || true
find /usr/share/calamares/branding -mindepth 1 -maxdepth 1 ! -name hyperos -exec rm -rf {} + 2>/dev/null || true
rm -rf /etc/calamares/branding 2>/dev/null || true
fc-cache -f || true
sed -i '/^# *\(ru_RU\.UTF-8\|en_US\.UTF-8\)/s/^# *//' /etc/locale.gen 2>/dev/null || true
grep -q '^ru_RU.UTF-8 UTF-8' /etc/locale.gen 2>/dev/null || echo 'ru_RU.UTF-8 UTF-8' >> /etc/locale.gen
grep -q '^en_US.UTF-8 UTF-8' /etc/locale.gen 2>/dev/null || echo 'en_US.UTF-8 UTF-8' >> /etc/locale.gen
locale-gen || true
update-locale LANG=ru_RU.UTF-8 LANGUAGE="ru_RU:ru:en_US:en" || true
command -v setupcon >/dev/null 2>&1 && setupcon --save-only /etc/default/keyboard 2>/dev/null || true
dpkg-reconfigure -f noninteractive keyboard-configuration 2>/dev/null || true
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq || true
apt-get install -y --no-install-recommends ca-certificates curl gpg || true
install -d -m 0755 /etc/apt/keyrings
curl -fsSL --retry 5 https://packages.mozilla.org/apt/repo-signing-key.gpg -o /etc/apt/keyrings/packages.mozilla.org.asc || true
echo "deb [signed-by=/etc/apt/keyrings/packages.mozilla.org.asc] https://packages.mozilla.org/apt mozilla main" > /etc/apt/sources.list.d/mozilla.list
printf 'Package: *\nPin: origin packages.mozilla.org\nPin-Priority: 1000\n\nPackage: firefox* \nPin: release o=Ubuntu\nPin-Priority: -1\n' > /etc/apt/preferences.d/mozilla
apt-get update -qq || true
apt-get install -y firefox firefox-l10n-ru || apt-get install -y firefox || true
[ -x /usr/bin/firefox ] || { echo "!!! ОШИБКА: Firefox не установился (нет доступа к packages.mozilla.org?). Образ без браузера не выпускаем."; exit 1; }
update-alternatives --install /usr/bin/x-www-browser x-www-browser /usr/bin/firefox 200 2>/dev/null || true
update-alternatives --install /usr/bin/gnome-www-browser gnome-www-browser /usr/bin/firefox 200 2>/dev/null || true
rm -f /usr/share/applications/hyperbrowser.desktop
QPD=/usr/lib/x86_64-linux-gnu/qt6/plugins/kwin/effects/plugins
if [ -f "$QPD/hyperlamp.so" ] && [ -f "$QPD/kwin4_effect_shapecorners.so" ]; then
  echo "hook: эффекты KWin уже собраны, пропускаю пересборку"
  rm -rf /usr/src/hyperos-rounded-corners /usr/src/hyperos-genie /usr/src/hyperos-dockglass
elif [ -d /usr/src/hyperos-rounded-corners ] || [ -d /usr/src/hyperos-genie ] || [ -d /usr/src/hyperos-dockglass ]; then
  export DEBIAN_FRONTEND=noninteractive
  BDEPS="cmake g++ make pkg-config extra-cmake-modules kwin-dev qt6-base-private-dev qt6-base-dev-tools libkf6kcmutils-dev libkf6configwidgets-dev libkf6i18n-dev libkf6coreaddons-dev libkf6config-dev libepoxy-dev libdrm-dev libxcb1-dev"
  if apt-get update -qq && apt-get install -y --no-install-recommends $BDEPS; then
    for pair in "hyperos-rounded-corners:скругление окон" "hyperos-genie:джин (HyperLamp)" "hyperos-dockglass:стекло дока (HyperDockGlass)"; do
      d="${pair%%:*}"; n="${pair#*:}"
      [ -d "/usr/src/$d" ] || continue
      if ( set -e; rm -rf /tmp/hbuild; cp -a "/usr/src/$d" /tmp/hbuild; cd /tmp/hbuild
           cmake -B build -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_BUILD_TYPE=Release
           cmake --build build -j"$(nproc)"
           cmake --install build ); then
        echo "hook: эффект установлен: $n"
      else
        echo "ПРЕДУПРЕЖДЕНИЕ: эффект не собрался: $n (см. вывод выше)"
      fi
      rm -rf /tmp/hbuild
    done
    QP=$(qmake6 -query QT_INSTALL_PLUGINS 2>/dev/null); [ -d "$QP" ] || QP=/usr/lib/x86_64-linux-gnu/qt6/plugins
    mkdir -p "$QP/kwin/effects/plugins"
    for f in $(find /usr/lib -name 'hyperlamp.so' -not -path "$QP/*" 2>/dev/null); do cp -f "$f" "$QP/kwin/effects/plugins/hyperlamp.so"; echo "hook: hyperlamp.so скопирован в $QP/kwin/effects/plugins"; done
    for f in $(find /usr/lib -name 'hyperdockglass.so' -not -path "$QP/*" 2>/dev/null); do cp -f "$f" "$QP/kwin/effects/plugins/hyperdockglass.so"; echo "hook: hyperdockglass.so скопирован в $QP/kwin/effects/plugins"; done
    [ -f "$QP/kwin/effects/plugins/hyperdockglass.so" ] || echo "ПРЕДУПРЕЖДЕНИЕ: hyperdockglass.so не собран: док останется на обычном размытии KWin (без преломления окон)"
    find /usr/lib -name '*shapecorners*' -o -name '*hyperlamp*' -o -name '*hyperdockglass*' | head -6
    [ -f "$QP/kwin/effects/plugins/hyperlamp.so" ] || { echo "!!! ОШИБКА: плагин джина (hyperlamp.so) НЕ собран: сворачивание полетит к курсору/без джина. Смотри вывод cmake выше."; exit 1; }
  else
    echo "ПРЕДУПРЕЖДЕНИЕ: не удалось поставить пакеты для сборки эффектов KWin (нет сети или другое имя kwin-dev)"
  fi
  rm -rf /usr/src/hyperos-rounded-corners /usr/src/hyperos-genie /usr/src/hyperos-dockglass
  apt-get purge -y cmake g++ extra-cmake-modules kwin-dev qt6-base-private-dev libkf6kcmutils-dev libkf6configwidgets-dev libkf6i18n-dev libkf6coreaddons-dev libkf6config-dev libepoxy-dev libdrm-dev >/dev/null 2>&1 || true
fi
apt-get purge -y elisa gwenview plasma-discover plasma-discover-notifier 2>/dev/null || true
if [ -d /usr/src/hyperos-installer-ui ] && [ ! -x /opt/shasta-installer/shasta-installer ]; then
  export DEBIAN_FRONTEND=noninteractive
  if apt-get update -qq && apt-get install -y --no-install-recommends cmake g++ make qt6-base-dev; then
    ( cd /usr/src/hyperos-installer-ui && cmake -S . -B build -DCMAKE_BUILD_TYPE=Release && cmake --build build -j"$(nproc)" \
      && install -D -m 755 build/shasta-installer /opt/shasta-installer/shasta-installer && install -m 755 build/hyper-hello /opt/shasta-installer/hyper-hello ) || echo "!!! ОШИБКА: установщик не собран, смотри вывод cmake выше"
    if [ -x /opt/shasta-installer/shasta-installer ]; then
      for lib in $(ldd /opt/shasta-installer/shasta-installer | awk '/=> \//{print $3}'); do
        pkg=$(dpkg -S "$(readlink -f "$lib")" 2>/dev/null | head -n1 | cut -d: -f1); [ -n "$pkg" ] && apt-mark manual "$pkg" >/dev/null 2>&1
      done
    fi
    apt-get purge -y cmake g++ make qt6-base-dev >/dev/null 2>&1 || true
  else
    echo "!!! не удалось поставить пакеты сборки установщика (нет сети или другое имя qt6-base-dev)"
  fi
  rm -rf /usr/src/hyperos-installer-ui
fi
[ -x /opt/shasta-installer/shasta-installer ] || { echo "!!! ОШИБКА: установщик /opt/shasta-installer/shasta-installer отсутствует: ISO без установщика бесполезен"; exit 1; }
chmod 755 /usr/local/bin/shasta-install-backend.sh /usr/local/bin/hyper-install
touch -d '+1 day' /etc/.updated /var/.updated
ln -sf /usr/share/zoneinfo/Asia/Almaty /etc/localtime; echo Asia/Almaty > /etc/timezone
dpkg --add-architecture i386 2>/dev/null || true
apt-get update -qq 2>/dev/null || true
for p in wine winetricks wine64 libwine libwine:i386 fonts-wine gamemode mangohud vulkan-tools libvulkan1:i386 mesa-vulkan-drivers:i386 libgl1-mesa-dri:i386 libglx-mesa0:i386 steam-installer; do
  apt-get install -y --no-install-recommends "$p" >/dev/null 2>&1 && echo "hook: proton-слой: $p" || echo "hook: proton-слой: пропущен $p"
done
PGE_URL="$(curl -fsSL --max-time 30 https://api.github.com/repos/GloriousEggroll/proton-ge-custom/releases/latest 2>/dev/null | grep -o 'https://[^"]*GE-Proton[^"]*\.tar\.gz' | grep -viE 'aarch64|arm64' | head -n1)"
if [ -n "$PGE_URL" ]; then
  mkdir -p /usr/share/hyperos/proton && curl -fsSL --max-time 600 "$PGE_URL" | tar -xz -C /usr/share/hyperos/proton && echo "hook: Proton-GE установлен: $PGE_URL" || echo "hook: Proton-GE не скачался"
else
  echo "hook: Proton-GE пропущен (нет сети или GitHub недоступен)"
fi
chmod 755 /usr/local/bin/hyper-proton
chmod -R go-w /usr/share/hyperos/proton 2>/dev/null || true
update-desktop-database /usr/share/applications 2>/dev/null || true
if ! grep -q 'hyper-proton.desktop' /etc/xdg/mimeapps.list 2>/dev/null; then
  { grep -q '^\[Default Applications\]' /etc/xdg/mimeapps.list 2>/dev/null || echo '[Default Applications]'; } >> /etc/xdg/mimeapps.list
  printf '%s\n' application/x-ms-dos-executable=hyper-proton.desktop application/x-msdownload=hyper-proton.desktop application/vnd.microsoft.portable-executable=hyper-proton.desktop application/x-msi=hyper-proton.desktop >> /etc/xdg/mimeapps.list
fi
echo "hook: удаляются как ненужные: $(apt-get -s autoremove --purge 2>/dev/null | awk '/^Purg/ {print $2}' | tr '\n' ' ')"
apt-get autoremove --purge -y >/dev/null 2>&1 || true
apt-get clean
python3 /usr/local/bin/hyper-lockfont || true
for f in /usr/share/color-schemes/*.colors; do case "$(basename "$f")" in HyperOS.colors|HyperOSDark.colors) ;; *) rm -f "$f";; esac; done
for d in /usr/share/plasma/look-and-feel/*; do case "$(basename "$d")" in org.hyperos.shasta|org.kde.breeze.desktop) ;; *) rm -rf "$d";; esac; done
for d in /usr/share/plasma/desktoptheme/*; do case "$(basename "$d")" in HyperOS|HyperOSDark|HyperOSClear|default) ;; *) rm -rf "$d";; esac; done
for d in /usr/share/wallpapers/*; do case "$(basename "$d")" in HyperWave-*) ;; *) rm -rf "$d";; esac; done
for d in /usr/share/sddm/themes/*; do case "$(basename "$d")" in hyperos|breeze) ;; *) rm -rf "$d";; esac; done
for t in breeze breeze-dark; do [ -f /usr/share/icons/$t/index.theme ] && sed -i '/^Hidden=/d;/^\[Icon Theme\]/a Hidden=true' /usr/share/icons/$t/index.theme; done
L=/usr/share/plasma/look-and-feel/org.hyperos.shasta/contents/layouts/org.kde.plasma.desktop-layout.js
[ -d /usr/share/plasma/shells/org.kde.plasma.desktop/contents ] && cp "$L" /usr/share/plasma/shells/org.kde.plasma.desktop/contents/layout.js || true
for f in /usr/share/applications/*.desktop; do
  b=$(basename "$f"); case "$b" in hyper*) continue;; esac
  grep -q '^X-HyperOS=true' "$f" && continue
  if grep -qiE '^(X-KDE-|Categories=.*(KDE|Qt)|Exec=.*(kde|plasma|systemsettings|kinfocenter|kcmshell|dolphin|krunner|ksysguard|khelpcenter|kwrite))' "$f"; then
    sed -i '/^NoDisplay=/d' "$f"; sed -i '0,/^\[Desktop Entry\]/s//[Desktop Entry]\nNoDisplay=true/' "$f"
  fi
done
for f in /usr/share/wayland-sessions/plasma*.desktop; do [ -f "$f" ] && sed -i '/^Name\(\[.*\]\)\?=/d;/^Comment\(\[.*\]\)\?=/d;/^\[Desktop Entry\]/a Name=HyperOS\nComment=HyperOS Shasta' "$f"; done
rm -f /usr/share/xsessions/plasma*.desktop 2>/dev/null || true
[ -f /etc/xdg/kcm-about-distrorc ] || true
chmod +x /usr/local/bin/hyper-iconify || true
timeout 900 /usr/local/bin/hyper-iconify || true
chmod +x /usr/local/bin/hyper-sounds || true
/usr/local/bin/hyper-sounds || true
cp /etc/xdg/kdeglobals /etc/skel/.config/kdeglobals || true
gtk-update-icon-cache -f /usr/share/icons/HyperOS || true
ufw default deny incoming >/dev/null 2>&1; ufw default allow outgoing >/dev/null 2>&1
sed -i 's/^ENABLED=.*/ENABLED=yes/' /etc/ufw/ufw.conf
sed -i 's/^DEFAULT_INPUT_POLICY=.*/DEFAULT_INPUT_POLICY="DROP"/' /etc/default/ufw
grep -q '^ENABLED=yes' /etc/ufw/ufw.conf || { echo "ОШИБКА: брандмауэр не включён в образе (/etc/ufw/ufw.conf)"; exit 1; }
grep -q '^DEFAULT_INPUT_POLICY="DROP"' /etc/default/ufw || { echo "ОШИБКА: входящие не запрещены (/etc/default/ufw)"; exit 1; }
echo "hook: брандмауэр включён, входящие запрещены"
usermod -p '!' root 2>/dev/null || passwd -l root
rm -f /var/lib/hyperos/root-enabled
mkdir -p /var/lib/hyperos
passwd -S root 2>/dev/null | awk '{ if ($2 != "L" && $2 != "NP") { print "ОШИБКА: root не заблокирован"; exit 1 } }' || exit 1
systemctl enable hyper-net-heal.service || true
sed -i 's/^    Ubuntu|\*GNU\/Linux)/    Ubuntu|HyperOS|*GNU\/Linux)/' /etc/grub.d/10_linux
systemctl enable hyper-lockflags.service hyper-lockflags.path hyper-login-look.service hyper-login-look.path hyper-applock.socket hyper-applock.service hyper-crash.path hyper-crash-panic.service || true
FID_OK=0; for i in 1 2 3; do /usr/local/bin/hyper-faceid-setup && { FID_OK=1; break; }; echo "Face ID: попытка $i не удалась, повтор"; sleep 5; done
[ "$FID_OK" = 1 ] || { echo "ОШИБКА: Face ID не вшит в образ (проверьте overlay/usr/share/hyperos/faceid/wheels и models)"; exit 1; }
[ -x /opt/hyperos/faceid-venv/bin/python ] && ls /usr/share/hyperos/faceid/models/*.onnx /usr/share/hyperos/faceid/models/face_landmarker.task >/dev/null || { echo "ОШИБКА: Face ID: нет venv или моделей"; exit 1; }
rm -rf /usr/share/hyperos/faceid/wheels
echo "hook: Face ID вшит (venv + модели)"
systemctl enable hyper-faceid-setup.service || true
systemctl enable NetworkManager.service systemd-resolved.service keyd.service hyper-drivers.service thermald.service bluetooth.service cups.service avahi-daemon.service fwupd-refresh.timer ufw.service systemd-oomd.service fstrim.timer apparmor.service hyper-apparmor-promote.timer || true
systemctl mask NetworkManager-wait-online.service systemd-networkd-wait-online.service || true
cat > /tmp/harden.sh <<'HARDEN'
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
HARDEN
bash /tmp/harden.sh || { echo 'ОШИБКА: защита образа не настроена'; exit 1; }; rm -f /tmp/harden.sh
python3 /usr/share/hyperos/updater/update-list.py / || { echo 'ОШИБКА: нет списка файлов для обновления с флешки'; exit 1; }
rm -f /etc/netplan/*.yaml.orig; for f in /etc/netplan/*.yaml; do [ "$f" = /etc/netplan/01-hyperos-nm.yaml ] || rm -f "$f"; done
chmod 600 /etc/netplan/01-hyperos-nm.yaml /etc/NetworkManager/system-connections/*.nmconnection 2>/dev/null || true
: > /etc/NetworkManager/conf.d/10-globally-managed-devices.conf
chmod +x /usr/local/bin/* /usr/local/sbin/* /usr/lib/systemd/user-environment-generators/* || true
/usr/local/bin/hyper-lockscreen-sync || true
rm -f /etc/resolv.conf; ln -s ../run/systemd/resolve/stub-resolv.conf /etc/resolv.conf || true
mkdir -p /etc/plymouth
printf '[Daemon]\nTheme=hyperos\nShowDelay=0\n' > /etc/plymouth/plymouthd.conf
[ -f /usr/share/plymouth/plymouthd.defaults ] && sed -i 's/^Theme=.*/Theme=hyperos/; s/^ShowDelay=.*/ShowDelay=0/' /usr/share/plymouth/plymouthd.defaults || true
update-alternatives --install /usr/share/plymouth/themes/default.plymouth default.plymouth /usr/share/plymouth/themes/hyperos/hyperos.plymouth 200 || true
update-alternatives --set default.plymouth /usr/share/plymouth/themes/hyperos/hyperos.plymouth || true
plymouth-set-default-theme hyperos || true
PT=/usr/share/plymouth/themes/hyperos/hyperos.plymouth
grep -q '^ModuleName=script$' "$PT" || { sed -i '/^ModuleName=/d' "$PT"; sed -i '/^\[Plymouth Theme\]/a ModuleName=script' "$PT"; }
tail -c1 "$PT" | od -An -c | grep -q '\\n' || echo >> "$PT"
PLY_MOD=$(find /usr/lib /lib -name script.so -path '*plymouth*' 2>/dev/null | head -1)
[ -n "$PLY_MOD" ] || echo "ВНИМАНИЕ: модуль plymouth script.so не найден: экран загрузки не заработает (пакет plymouth)"
grep -q '^ModuleName=script$' "$PT" && echo "plymouth: ModuleName=script ок" || echo "ВНИМАНИЕ: в $PT нет ModuleName"
pam-auth-update --enable fprintd --force || true
echo 'MODULES=most' > /etc/initramfs-tools/conf.d/hyperos.conf
echo 'COMPRESS=zstd' >> /etc/initramfs-tools/conf.d/hyperos.conf
for m in isofs udf crc-itu-t overlay loop squashfs sr_mod cdrom sd_mod sg ata_piix ata_generic libata ahci libahci nvme usb-storage uas \
         virtio_pci virtio_blk virtio_scsi vmw_pvscsi mptspi BusLogic; do
  grep -qx "$m" /etc/initramfs-tools/modules 2>/dev/null || echo "$m" >> /etc/initramfs-tools/modules
done
rm -f /lib/modprobe.d/nvidia-graphics-drivers.conf /usr/lib/modprobe.d/nvidia-graphics-drivers.conf
dpkg-divert --local --rename --divert /lib/modprobe.d/nvidia-graphics-drivers.off --add /lib/modprobe.d/nvidia-graphics-drivers.conf >/dev/null 2>&1 || true
KVER=$(ls /boot/vmlinuz-* 2>/dev/null | sed 's|.*/vmlinuz-||' | grep -E '^[0-9]' | sort -V | tail -n1)
if [ -z "$KVER" ] || [ ! -d "/lib/modules/$KVER/kernel" ]; then
  echo "ОШИБКА: в образе нет установленного ядра (boot: $(ls /boot/ 2>&1 | tr '\n' ' '); modules: $(ls /lib/modules 2>&1 | tr '\n' ' '))"; exit 1
fi
for f in /boot/initrd.img-*; do v=${f#/boot/initrd.img-}; [ -f "/boot/vmlinuz-$v" ] || { echo "hook: убираю чужой initrd $f"; rm -f "$f"; }; done
for d in /lib/modules/*; do v=${d##*/}; [ -f "/boot/vmlinuz-$v" ] || { echo "hook: убираю чужой каталог $d"; rm -rf "$d"; }; done
update-initramfs -c -k "$KVER" || update-initramfs -u -k "$KVER" || exit 1
INITRD=/boot/initrd.img-$KVER
[ -s "$INITRD" ] || { echo "ОШИБКА: нет $INITRD"; exit 1; }
lsinitramfs "$INITRD" > /tmp/initrd.list || { echo "ОШИБКА: initrd не читается"; exit 1; }
for m in isofs udf overlay; do
  grep -Eq "/$m\.ko" /tmp/initrd.list || grep -qE "/$m\.ko" /lib/modules/$KVER/modules.builtin 2>/dev/null \
    || { echo "ОШИБКА: в initrd нет модуля $m (ядро $KVER): ISO не сможет смонтировать CD-ROM"; exit 1; }
done
grep -q "lib/modules/$KVER/" /tmp/initrd.list || { echo "ОШИБКА: в initrd нет /lib/modules/$KVER (ядро и initrd не совпадают)"; exit 1; }
grep -q "scripts/casper" /tmp/initrd.list || { echo "ОШИБКА: в initrd нет casper"; exit 1; }
echo "hook: initrd OK ($KVER, $(du -h "$INITRD" | cut -f1), модулей: $(grep -c '\.ko' /tmp/initrd.list))"
rm -f /tmp/initrd.list
exit 0
HK
chmod +x config/hooks/9000-hyperos.chroot
for try in 1 2 3 4 5 6 7 8; do
  lb bootstrap && [ -x chroot/usr/bin/env ] && break   # успех только если база реально распакована (в логе было: chroot: failed to run '/usr/bin/env')
  [ "$try" = 8 ] && { echo "ОШИБКА: bootstrap не удался 8 раз подряд (проверь интернет и зеркало archive.ubuntu.com)"; exit 1; }
  echo "bootstrap: попытка $try не удалась (сеть), повтор через 10 с: уже скачанное не качается заново"; pkill -9 wget 2>/dev/null || true; sleep 10
done
cp -L /etc/resolv.conf chroot/etc/resolv.conf
mount -t proc proc chroot/proc
cat > chroot/etc/apt/sources.list << 'SL'
deb http://archive.ubuntu.com/ubuntu resolute main restricted universe multiverse
deb http://archive.ubuntu.com/ubuntu resolute-updates main restricted universe multiverse
deb http://security.ubuntu.com/ubuntu resolute-security main restricted universe multiverse
SL
rm -f chroot/etc/apt/sources.list.d/*.sources 2>/dev/null || true
chroot chroot env DEBIAN_FRONTEND=noninteractive apt-get update
chroot chroot env DEBIAN_FRONTEND=noninteractive apt-get install -y gnupg dirmngr ca-certificates || { umount -l chroot/proc; echo "ОШИБКА: не удалось поставить gnupg в chroot"; exit 1; }
chroot chroot which gpg || { umount -l chroot/proc; echo "ОШИБКА: gpg так и не появился в chroot"; exit 1; }
NV_PKG=$(chroot chroot apt-cache show nvidia-driver-580 >/dev/null 2>&1 && echo nvidia-driver-580)
EXTRA_DRIVERS=""
for p in bcmwl-kernel-source b43-fwcutter; do
  chroot chroot apt-cache show "$p" >/dev/null 2>&1 && EXTRA_DRIVERS="$EXTRA_DRIVERS $p"
done
EXTRA_DRIVERS="$EXTRA_DRIVERS ${DRIVER_PACKAGES:-}"
EXTRA_DRIVERS=$(echo $EXTRA_DRIVERS)
if [ -n "$EXTRA_DRIVERS" ]; then
  printf '%s\n' $EXTRA_DRIVERS >> config/package-lists/hyperos.list.chroot
  echo "в образ впаиваются драйверы: $EXTRA_DRIVERS"
else
  echo "ПРЕДУПРЕЖДЕНИЕ: не нашёл в репозитории ни одного пакета nvidia-driver-* - на мощных ПК с NVIDIA будет только nouveau (открытый, без 3D-ускорения в полную силу)"
fi
NV_PRE=""; NV_USR=""
for v in 580; do
  MODS="linux-modules-nvidia-$v-open-generic linux-modules-nvidia-$v-generic"; USRS="nvidia-driver-$v-open nvidia-driver-$v"
  [ "$v" = 580 ] && { MODS="linux-modules-nvidia-580-generic"; USRS="nvidia-driver-580"; }
  for m in $MODS; do
    if chroot chroot apt-cache show "$m" >/dev/null 2>&1; then
      NV_PRE="$m"
      for u in $USRS; do chroot chroot apt-cache show "$u" >/dev/null 2>&1 && { NV_USR="$u"; break; }; done
      break 2
    fi
  done
done
if [ -n "$NV_PRE" ] && [ -n "$NV_USR" ]; then
  echo "NVIDIA: предсобранные модули $NV_PRE + $NV_USR (без интернета, без dkms)"
  NV_LINE="apt-get install -y $NV_PRE $NV_USR"
elif [ -n "$NV_PKG" ]; then
  echo "ПРЕДУПРЕЖДЕНИЕ: предсобранных модулей nvidia нет, пробую dkms ($NV_PKG), может не собраться"
  NV_LINE="apt-get install -y $NV_PKG"
else
  echo "ПРЕДУПРЕЖДЕНИЕ: nvidia-driver-580 нет в репозитории: драйвер NVIDIA НЕ ставлю (новые ветки/open-модули не поддерживают Pascal GTX 10xx и оставили бы без видеодрайвера). Будет только nouveau."
fi
if [ -n "${NV_LINE:-}" ]; then
  cat > config/hooks/8000-nvidia.chroot << NVH
#!/bin/bash
export DEBIAN_FRONTEND=noninteractive
KVER=\$(ls /boot/vmlinuz-* 2>/dev/null | sed 's|.*/vmlinuz-||' | grep -E '^[0-9]' | sort -V | tail -n1)
$NV_LINE || true
[ -n "\$KVER" ] && dkms autoinstall -k "\$KVER" 2>/dev/null || true
dpkg --configure -a || true
echo "NVIDIA-hook: модули в образе:"; find /lib/modules -name 'nvidia*.ko*' | head -5
exit 0
NVH
  chmod +x config/hooks/8000-nvidia.chroot
fi
sed -i '/firmware-b43-installer/d' config/package-lists/*.chroot 2>/dev/null || true
umount -l chroot/proc || true
find cache -maxdepth 1 -name 'bootstrap*' -exec rm -rf {} + 2>/dev/null || true
for try in 1 2 3; do
  lb build && break
  [ "$try" = 3 ] && { echo "ОШИБКА: lb build не удался 3 раза подряд, смотри вывод выше"; exit 1; }
  echo "lb build: попытка $try не удалась, повтор через 15 с (завершённые этапы пропускаются)"
  rm -f chroot/etc/resolv.conf; cp -L /etc/resolv.conf chroot/etc/resolv.conf
  sleep 15
done
[ -x chroot/usr/bin/gpg ] || { echo "ОШИБКА: gpg пропал из chroot после lb build"; exit 1; }
cd "$WORK"
K=$(ls binary/casper/vmlinuz-* | sort -V | tail -n1); KV=${K##*/vmlinuz-}; I=binary/casper/initrd.img-$KV
[ -f "$I" ] || { echo "ОШИБКА: для ядра $KV нет initrd ($I). Есть: $(ls binary/casper)"; exit 1; }
echo "ядро: $KV; initrd: $(du -h "$I" | cut -f1)"
[ "$(stat -c %s "$I")" -gt 524288000 ] && echo "ПРЕДУПРЕЖДЕНИЕ: initrd больше 500 МБ: в ВМ дай не меньше 4 ГБ ОЗУ"
[ -f binary/casper/filesystem.squashfs ] || { echo "ОШИБКА: нет binary/casper/filesystem.squashfs"; exit 1; }
echo "== проверка squashfs =="
unsquashfs -s binary/casper/filesystem.squashfs >/dev/null || { echo "ОШИБКА: squashfs повреждён"; exit 1; }
unsquashfs -ll binary/casper/filesystem.squashfs >/dev/null || { echo "ОШИБКА: squashfs не читается целиком"; exit 1; }
SQ_SHA=$(sha256sum binary/casper/filesystem.squashfs | cut -d' ' -f1)
if [ "${VERITY:-0}" = 1 ]; then
  "$ROOT/build/verity.sh" binary/casper/filesystem.squashfs | tee "$WORK/verity.log"
  awk '/Root hash/{print $3}' binary/casper/filesystem.squashfs.verity.info > "$WORK/roothash.txt"
  [ -s "$WORK/roothash.txt" ] || { echo "ОШИБКА: dm-verity не создал корневой хеш"; exit 1; }
  echo "verity: корневой хеш $(cat "$WORK/roothash.txt")"
fi
echo "squashfs: $(du -h binary/casper/filesystem.squashfs | cut -f1), sha256 $SQ_SHA"
du -sxb chroot 2>/dev/null | cut -f1 | tr -d '\n' > binary/casper/filesystem.size || true
mv "$K" binary/casper/vmlinuz; mv "$I" binary/casper/initrd
rm -f binary/casper/vmlinuz-* binary/casper/initrd.img-* binary/casper/*.efi.signed 2>/dev/null || true
echo "== проверка initrd в ISO-каталоге =="
lsinitramfs binary/casper/initrd > /tmp/initrd-final.list || { echo "ОШИБКА: итоговый initrd не читается"; exit 1; }
for m in isofs udf overlay; do
  grep -Eq "/$m\.ko" /tmp/initrd-final.list || { echo "ОШИБКА: в итоговом initrd нет $m.ko"; exit 1; }
done
grep -q "lib/modules/$KV/" /tmp/initrd-final.list || { echo "ОШИБКА: итоговый initrd не от ядра $KV"; exit 1; }
rm -f /tmp/initrd-final.list; echo "OK: initrd содержит isofs, udf, overlay"
mkdir -p binary/boot/grub
mkdir -p binary/.disk
echo "HyperOS 1.0 beta Shasta" > binary/.disk/info
touch binary/.disk/casper-uuid-generic
GT=binary/boot/grub/themes/hyperos
mkdir -p "$GT" binary/boot/grub/fonts
cp -a "$ROOT/overlay/usr/share/grub/themes/hyperos/." "$GT/"
for f in theme.txt background.jpg small.pf2 item.pf2 title.pf2; do [ -s "$GT/$f" ] || { echo "ОШИБКА: в теме GRUB нет $f"; exit 1; }; done
[ -s binary/boot/grub/fonts/unicode.pf2 ] || cp /usr/share/grub/unicode.pf2 binary/boot/grub/fonts/
cat > binary/boot/grub/grub.cfg << 'GR'
set default=0
set timeout=-1
insmod all_video
insmod gfxterm
insmod gfxmenu
insmod png
insmod jpeg
if [ "$grub_platform" = "efi" ]; then
  set gfxmode="1920x1080,1920x1200,1680x1050,1600x900,1440x900,1366x768,1280x800,auto"
else
  set gfxmode=auto
fi
insmod smbios
if smbios --type 1 --get-string 5 --set product; then
  if [ "$product" = "VirtualBox" ]; then set gfxmode="1280x800,1280x720,1024x768,auto"; fi
fi
set gfxpayload=keep
if [ -f /boot/grub/fonts/unicode.pf2 ]; then loadfont /boot/grub/fonts/unicode.pf2; fi
set gfxterm_font="Unifont Regular 16"
terminal_output gfxterm
loadfont /boot/grub/themes/hyperos/small.pf2
loadfont /boot/grub/themes/hyperos/item.pf2
loadfont /boot/grub/themes/hyperos/title.pf2
set theme=/boot/grub/themes/hyperos/theme.txt
export theme
export gfxpayload
set color_normal=light-gray/black
set color_highlight=black/light-cyan

# ======================= 1. Live System =======================
submenu "Live System" --class live --hotkey=l {
  set timeout=8
  menuentry "Start HyperOS  (recommended)" --class live {
    linux /casper/vmlinuz boot=casper ignore_uuid live-media-path=/casper quiet splash systemd.show_status=false rd.systemd.show_status=false rd.udev.log_level=3 panic=20 loglevel=3 vt.global_cursor_default=0 slab_nomerge init_on_alloc=1 randomize_kstack_offset=on vsyscall=none page_alloc.shuffle=1 modprobe.blacklist=nouveau nouveau.modeset=0 nvidia-drm.modeset=1 nvidia-drm.fbdev=1 ---
    initrd /casper/initrd
  }
  menuentry "Safe graphics  (black screen, glitches)" --class safe {
    linux /casper/vmlinuz boot=casper ignore_uuid live-media-path=/casper quiet splash systemd.show_status=false rd.systemd.show_status=false rd.udev.log_level=3 panic=20 nouveau.noaccel=1 modprobe.blacklist=nvidia,nvidia_drm,nvidia_modeset,nvidia_uvm radeon.dpm=0 amdgpu.dc=0 i915.enable_psr=0 i915.enable_fbc=0 systemd.setenv=LIBGL_ALWAYS_SOFTWARE=1 slab_nomerge init_on_alloc=1 vsyscall=none ---
    initrd /casper/initrd
  }
  menuentry "Diagnostics  (verbose boot)" --class diag {
    linux /casper/vmlinuz boot=casper ignore_uuid live-media-path=/casper loglevel=7 systemd.log_level=info plymouth.enable=0 ---
    initrd /casper/initrd
  }
  submenu "Graphics drivers" --class chip {
    set timeout=-1
    menuentry "NVIDIA: proprietary driver" --class chip {
      linux /casper/vmlinuz boot=casper ignore_uuid live-media-path=/casper quiet splash systemd.show_status=false rd.systemd.show_status=false rd.udev.log_level=3 panic=20 modprobe.blacklist=nouveau nouveau.modeset=0 nvidia-drm.modeset=1 nvidia-drm.fbdev=1 ---
      initrd /casper/initrd
    }
    menuentry "NVIDIA GTX 600/700 and older: nouveau" --class chip {
      linux /casper/vmlinuz boot=casper ignore_uuid live-media-path=/casper quiet splash systemd.show_status=false rd.systemd.show_status=false rd.udev.log_level=3 panic=20 modprobe.blacklist=nvidia,nvidia_drm,nvidia_modeset,nvidia_uvm ---
      initrd /casper/initrd
    }
    menuentry "NVIDIA: nouveau, no acceleration" --class chip {
      linux /casper/vmlinuz boot=casper ignore_uuid live-media-path=/casper quiet splash systemd.show_status=false rd.systemd.show_status=false rd.udev.log_level=3 panic=20 modprobe.blacklist=nvidia,nvidia_drm,nvidia_modeset,nvidia_uvm nouveau.noaccel=1 nouveau.runpm=0 ---
      initrd /casper/initrd
    }
    menuentry "AMD / Intel: simplified graphics mode" --class chip {
      linux /casper/vmlinuz boot=casper ignore_uuid live-media-path=/casper quiet splash systemd.show_status=false rd.systemd.show_status=false rd.udev.log_level=3 panic=20 amdgpu.dc=0 amdgpu.runpm=0 i915.enable_psr=0 i915.enable_fbc=0 ---
      initrd /casper/initrd
    }
    menuentry "Old laptop: Radeon HD 3470, low RAM" --class chip {
      linux /casper/vmlinuz boot=casper ignore_uuid live-media-path=/casper rootdelay=15 quiet splash systemd.show_status=false rd.systemd.show_status=false rd.udev.log_level=3 panic=20 modprobe.blacklist=nvidia,nvidia_drm,nvidia_modeset,nvidia_uvm radeon.dpm=0 radeon.modeset=1 ---
      initrd /casper/initrd
    }
  }
  submenu "Troubleshooting" --class tools {
    set timeout=-1
    menuentry "Slow CD/USB: wait for the boot media" --class disc {
      linux /casper/vmlinuz boot=casper ignore_uuid live-media-path=/casper rootdelay=15 quiet splash systemd.show_status=false rd.systemd.show_status=false rd.udev.log_level=3 panic=20 ---
      initrd /casper/initrd
    }
    menuentry "CD-ROM boot (debug)" --class disc {
      linux /casper/vmlinuz boot=casper ignore_uuid live-media=/dev/sr0 live-media-path=/casper debug ---
      initrd /casper/initrd
    }
    menuentry "Text console only (no graphics)" --class term {
      linux /casper/vmlinuz boot=casper ignore_uuid live-media-path=/casper loglevel=7 plymouth.enable=0 systemd.unit=multi-user.target ---
      initrd /casper/initrd
    }
    menuentry "Emergency: nomodeset (fixed resolution)" --class safe {
      linux /casper/vmlinuz boot=casper ignore_uuid live-media-path=/casper nomodeset slab_nomerge init_on_alloc=1 vsyscall=none ---
      initrd /casper/initrd
    }
  }
  menuentry "Installer with safe graphics" --class install {
    linux /casper/vmlinuz boot=casper ignore_uuid live-media-path=/casper quiet splash systemd.show_status=false rd.systemd.show_status=false rd.udev.log_level=3 panic=20 nouveau.noaccel=1 modprobe.blacklist=nvidia,nvidia_drm,nvidia_modeset,nvidia_uvm radeon.dpm=0 amdgpu.dc=0 i915.enable_psr=0 i915.enable_fbc=0 systemd.setenv=LIBGL_ALWAYS_SOFTWARE=1 slab_nomerge init_on_alloc=1 vsyscall=none hyperos.installer=1 ---
    initrd /casper/initrd
  }
  menuentry "Reboot" --class reboot {
    reboot
  }
  menuentry "Power off" --class power {
    halt
  }
}

# ======================= 2. Installer =======================
menuentry "Installer" --class install --hotkey=i {
  linux /casper/vmlinuz boot=casper ignore_uuid live-media-path=/casper quiet splash systemd.show_status=false rd.systemd.show_status=false rd.udev.log_level=3 panic=20 loglevel=3 vt.global_cursor_default=0 slab_nomerge init_on_alloc=1 randomize_kstack_offset=on vsyscall=none page_alloc.shuffle=1 modprobe.blacklist=nouveau nouveau.modeset=0 nvidia-drm.modeset=1 nvidia-drm.fbdev=1 hyperos.installer=1 ---
  initrd /casper/initrd
}

# ======================= 2b. Update =======================
menuentry "Update HyperOS  (keeps your files)" --class update --hotkey=u {
  linux /casper/vmlinuz boot=casper ignore_uuid live-media-path=/casper quiet splash systemd.show_status=false rd.systemd.show_status=false rd.udev.log_level=3 panic=20 loglevel=3 vt.global_cursor_default=0 slab_nomerge init_on_alloc=1 randomize_kstack_offset=on vsyscall=none page_alloc.shuffle=1 modprobe.blacklist=nouveau nouveau.modeset=0 nvidia-drm.modeset=1 nvidia-drm.fbdev=1 hyperos.installer=1 hyperos.update=1 ---
  initrd /casper/initrd
}

# ======================= 3. Firmware / power =======================
if [ "$grub_platform" = "efi" ]; then
  menuentry "UEFI settings" --class uefi { fwsetup }
fi
menuentry "Power off" --class power { halt }
GR
cat > "$WORK/xorriso-l3" << 'XW'
#!/bin/bash
a=(); prev=""
for x in "$@"; do a+=("$x"); [ "$prev" = "-as" ] && [ "$x" = mkisofs ] && a+=(-iso-level 3); prev="$x"; done
exec xorriso "${a[@]}"
XW
chmod 755 "$WORK/xorriso-l3"
grub-mkrescue --xorriso="$WORK/xorriso-l3" -o "$WORK/HyperOS-Shasta.iso" binary -- -volid HYPEROS_SHASTA
echo "== проверка ISO =="
rm -f "$WORK/iso-check.sq"
xorriso -osirrox on -indev "$WORK/HyperOS-Shasta.iso" -extract /casper/filesystem.squashfs "$WORK/iso-check.sq" 2>&1 | tail -3 || true
if [ -s "$WORK/iso-check.sq" ]; then
  ISO_SHA=$(sha256sum "$WORK/iso-check.sq" | cut -d' ' -f1); rm -f "$WORK/iso-check.sq"
  [ "$ISO_SHA" = "$SQ_SHA" ] && echo "OK: squashfs в ISO совпадает" || { echo "ОШИБКА: squashfs в ISO не совпадает с исходным (был бы rsync code 11)"; exit 1; }
else
  echo "ПРЕДУПРЕЖДЕНИЕ: не удалось извлечь squashfs из ISO для сверки (см. вывод xorriso выше). Сам ISO собран; проверь его контрольной суммой после копирования."
fi
echo "ISO: $WORK/HyperOS-Shasta.iso"
echo "Скопируй в Windows:  cp $WORK/HyperOS-Shasta.iso /mnt/c/Users/\$USER/Downloads/  (и сверь sha256sum)"
