#!/bin/bash
#   SHASTA_MODE=AUTO|CUSTOM     SHASTA_DISK=/dev/xxx (AUTO)     SHASTA_ROOT=/dev/xxxN SHASTA_EFI=/dev/xxxN (CUSTOM)
#   SHASTA_FMT_ROOT=0|1  SHASTA_FMT_EFI=0|1  SHASTA_HOSTNAME  SHASTA_USER  SHASTA_PASSWORD  SHASTA_NOPASS=0|1  SHASTA_SWAP=0|1
#   SHASTA_TZ=Asia/Almaty  SHASTA_LANG=kk|ru|en  SHASTA_KBD=us,kz,ru
set -euo pipefail

LOGFILE=/tmp/shasta-install.log
: > "$LOGFILE"
TARGET=/mnt
STAGE="PREPARE"
PCT=0
ROOT_PART=""
EFI_PART=""
export LC_ALL=C

log()  { printf '%s\n' "$*" >> "$LOGFILE"; printf 'LOG|%s\n' "$*"; }
prog() { PCT="$1"; STAGE="$2"; printf 'PROGRESS|%s|%s|%s\n' "$1" "$2" "${3:-}"; log "[$1%] $2 ${3:-}"; }
ERR_SENT=0
die()  { log "ОШИБКА: $*"; printf 'PROGRESS|%s|ERROR|%s\n' "$PCT" "$*"; ERR_SENT=1; exit 1; }

cleanup_on_exit() {
    local rc=$?
    set +e
    trap - ERR EXIT
    swapoff "$TARGET/swapfile" 2>/dev/null
    for m in boot/efi dev/pts dev proc sys/firmware/efi/efivars sys run; do
        umount -l "$TARGET/$m" 2>/dev/null
    done
    umount -R "$TARGET" 2>/dev/null
    umount -Rl "$TARGET" 2>/dev/null
    if [ "$rc" -ne 0 ] && [ "$ERR_SENT" -eq 0 ]; then
        log "Установка прервана (код $rc), этап $STAGE"
        printf 'PROGRESS|%s|ERROR|%s\n' "$PCT" "код $rc на этапе $STAGE, см. $LOGFILE"
    fi
    exit "$rc"
}
trap 'log "Сбой в строке $LINENO: $BASH_COMMAND"' ERR
trap cleanup_on_exit EXIT

[ "$(id -u)" -eq 0 ] || die "нужны права root"

MODE="${SHASTA_MODE:-AUTO}"
DISK="${SHASTA_DISK:-}"
ROOT_PART="${SHASTA_ROOT:-}"
EFI_PART="${SHASTA_EFI:-}"
FMT_ROOT="${SHASTA_FMT_ROOT:-1}"
FMT_EFI="${SHASTA_FMT_EFI:-0}"
NEW_HOST="${SHASTA_HOSTNAME:-hyperos-shasta}"
NEW_USER="${SHASTA_USER:-user}"
NEW_FULL="${SHASTA_FULLNAME:-}"
NOPASS="${SHASTA_NOPASS:-0}"
WANT_SWAP="${SHASTA_SWAP:-1}"
TZONE="${SHASTA_TZ:-Asia/Almaty}"
LANGC="${SHASTA_LANG:-ru}"
KBD="${SHASTA_KBD:-us,ru}"

[[ "$NEW_USER" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || die "недопустимое имя пользователя"
[[ "$NEW_HOST" =~ ^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?$ ]] || die "недопустимое имя компьютера"
[[ "$TZONE" =~ ^[A-Za-z0-9_+/-]+$ ]] || die "недопустимый часовой пояс"
[[ "$KBD" =~ ^[a-z0-9,_-]+$ ]] || die "недопустимая раскладка"

prog 1 PREPARE "проверка режима загрузки"
if [ -d /sys/firmware/efi ]; then BOOT_MODE="UEFI"; else BOOT_MODE="LEGACY"; fi
log "Режим загрузки: $BOOT_MODE, режим установки: $MODE"

part_of() {
    lsblk -lpno NAME,PARTN "$1" | awk -v n="$2" '$2==n {print $1; exit}'
}

umount_disk() {
    local d="$1" p
    while read -r p; do
        [ -n "$p" ] || continue
        swapoff "$p" 2>/dev/null || true
        umount -R "$p" 2>/dev/null || umount -l "$p" 2>/dev/null || true
    done < <(lsblk -lnpo NAME "$d" | tac)
    while read -r p t; do
        case "$t" in
            lvm) dmsetup remove --retry "$p" 2>/dev/null || true ;;
            crypt) cryptsetup close "$p" 2>/dev/null || dmsetup remove --retry "$p" 2>/dev/null || true ;;
            raid*) mdadm --stop "$p" 2>/dev/null || true ;;
        esac
    done < <(lsblk -lnpo NAME,TYPE "$d" | tac)
}

prog 3 PREPARE "размонтирование целевых устройств"
umount -R "$TARGET" 2>/dev/null || true
if [ "$MODE" = "AUTO" ]; then
    [ -b "$DISK" ] || die "диск $DISK не найден"
    BOOTDEV="$(findmnt -no SOURCE /cdrom 2>/dev/null || true)"
    if [ -n "$BOOTDEV" ]; then
        BOOTDISK="$(lsblk -no PKNAME "${BOOTDEV%%[*}" 2>/dev/null | head -n1 || true)"
        [ -n "$BOOTDISK" ] || BOOTDISK="$(basename "${BOOTDEV%%[*}")"
        [ -z "$BOOTDISK" ] || [ "/dev/$BOOTDISK" != "$DISK" ] || die "нельзя устанавливать на загрузочную флешку"
    fi
    umount_disk "$DISK"
else
    [ -b "$ROOT_PART" ] || die "корневой раздел $ROOT_PART не найден"
    umount_disk "$ROOT_PART"
    if [ "$BOOT_MODE" = "UEFI" ]; then
        [ -b "$EFI_PART" ] || die "не указан раздел EFI (/boot/efi)"
        umount_disk "$EFI_PART"
    fi
fi

if [ "$MODE" = "AUTO" ]; then
    prog 5 PARTITION "разметка диска $DISK"
    wipefs -af "$DISK"
    parted -s "$DISK" mklabel gpt \
        mkpart biosgrub 1MiB 2MiB set 1 bios_grub on \
        mkpart ESP fat32 2MiB 514MiB set 2 esp on \
        mkpart root ext4 514MiB 100% set 3 legacy_boot on
    partprobe "$DISK" || true
    udevadm settle --timeout=10 || true
    for _ in 1 2 3 4 5 6 7 8 9 10; do
        P1="$(part_of "$DISK" 1)"; P2="$(part_of "$DISK" 2)"; P3="$(part_of "$DISK" 3)"
        [ -b "$P1" ] && [ -b "$P2" ] && [ -b "$P3" ] && break
        sleep 1; partprobe "$DISK" 2>/dev/null || true; udevadm settle --timeout=5 || true
    done
    [ -b "$P1" ] && [ -b "$P2" ] && [ -b "$P3" ] || die "не удалось определить созданные разделы"
    log "Разделы: bios_grub=$P1 EFI=$P2 корень=$P3"
    prog 9 FORMAT "форматирование"
    mkfs.vfat -F32 -n "HYPEREFI" "$P2"
    EFI_PART="$P2"
    mkfs.ext4 -F -L "HyperOS_Shasta" "$P3"
    ROOT_PART="$P3"
else
    prog 9 FORMAT "подготовка выбранных разделов"
    if [ "$FMT_ROOT" = "1" ]; then mkfs.ext4 -F -L "HyperOS_Shasta" "$ROOT_PART"; fi
    if [ "$BOOT_MODE" = "UEFI" ] && [ "$FMT_EFI" = "1" ]; then
        T="$(mktemp -d)"
        if mount -o ro "$EFI_PART" "$T" 2>/dev/null; then
            if [ -d "$T/EFI/Microsoft" ]; then FMT_EFI=0; log "На $EFI_PART загрузчик Windows: раздел EFI не форматирую"; fi
            umount "$T"
        fi
        rmdir "$T" 2>/dev/null || true
        [ "$FMT_EFI" = "0" ] || mkfs.vfat -F32 "$EFI_PART"
    fi
fi

HAS_EFI=0; [ -n "${EFI_PART:-}" ] && [ -b "$EFI_PART" ] && HAS_EFI=1
GRUB_DISK_NAME="$(lsblk -no PKNAME "$ROOT_PART" | head -n1)"
[ -n "$GRUB_DISK_NAME" ] || die "не удалось определить диск раздела $ROOT_PART"
GRUB_DISK="/dev/$GRUB_DISK_NAME"
if [ "$BOOT_MODE" = "LEGACY" ] && [ "$MODE" = "CUSTOM" ]; then
    PT="$(lsblk -dno PTTYPE "$GRUB_DISK" || true)"
    if [ "$PT" = "gpt" ] && ! lsblk -lno PARTTYPE "$GRUB_DISK" | grep -i '^21686148-6449-6e6f-744e-656564454649$' >/dev/null; then
        die "на GPT-диске нет раздела bios_grub (1 МБ): создайте его в менеджере разделов"
    fi
fi

prog 12 MOUNT "монтирование"
mkdir -p "$TARGET"
mount "$ROOT_PART" "$TARGET"
if [ "$HAS_EFI" = "1" ]; then
    mkdir -p "$TARGET/boot/efi"
    mount "$EFI_PART" "$TARGET/boot/efi"
fi

if [ -x /usr/local/bin/hyper-install-preflight ]; then
    prog 13 MOUNT "проверка носителя и места"
    PF="$(/usr/local/bin/hyper-install-preflight "$TARGET" 2>&1)" || die "$(printf '%s' "$PF" | head -n1)"
fi

prog 15 COPYING "копирование системы" "0%"
set +e
rsync -aAX --info=progress2 --no-inc-recursive \
    --exclude={"/dev/*","/proc/*","/sys/*","/tmp/*","/run/*","/mnt/*","/media/*","/lost+found","/cdrom/*","/rofs/*","/var/crash/*","/var/tmp/*","/swapfile"} \
    / "$TARGET" 2>>"$LOGFILE" \
  | stdbuf -oL tr '\r' '\n' \
  | awk 'BEGIN{last=-1}
         { for (i=1;i<=NF;i++) if ($i ~ /^[0-9]+%$/) { p=substr($i,1,length($i)-1)+0; sp=(i+1<=NF)?$(i+1):"";
             if (p!=last) { last=p; printf "PROGRESS|%d|COPYING|%d%% (%s)\n", 15+int(p*63/100), p, sp; fflush() } } }'
RSYNC_RC=("${PIPESTATUS[@]}")
set -e
RC0="${RSYNC_RC[0]}"
case "$RC0" in 0|23|24) ;; *) die "rsync завершился с кодом $RC0" ;; esac
mkdir -p "$TARGET"/{dev,proc,sys,run,tmp,mnt,media}
chmod 1777 "$TARGET/tmp"
PCT=78

prog 80 FSTAB "создание fstab"
ROOT_UUID="$(blkid -s UUID -o value "$ROOT_PART")"
ROOT_FS="$(blkid -s TYPE -o value "$ROOT_PART")"; ROOT_FS="${ROOT_FS:-ext4}"
[ "$ROOT_FS" = ext4 ] && ROOT_OPT="errors=remount-ro" || ROOT_OPT="defaults"
[ -n "$ROOT_UUID" ] || die "нет UUID у $ROOT_PART"
{
    echo "# /etc/fstab: сгенерировано установщиком HyperOS Shasta"
    echo "UUID=$ROOT_UUID / $ROOT_FS $ROOT_OPT 0 1"
} > "$TARGET/etc/fstab"
if [ "$HAS_EFI" = "1" ]; then
    EFI_UUID="$(blkid -s UUID -o value "$EFI_PART")"
    [ -n "$EFI_UUID" ] || die "нет UUID у $EFI_PART"
    echo "UUID=$EFI_UUID /boot/efi vfat umask=0077,nofail 0 2" >> "$TARGET/etc/fstab"
fi
if [ "$WANT_SWAP" = "1" ] && [ "$ROOT_FS" != btrfs ]; then
    MEM_KB="$(awk '/^MemTotal:/ {print $2}' /proc/meminfo)"
    if [ "$MEM_KB" -le 8388608 ]; then SWAP_MB=4096; else SWAP_MB=2048; fi
    log "Файл подкачки: ${SWAP_MB} МБ"
    if ! fallocate -l "${SWAP_MB}M" "$TARGET/swapfile" 2>/dev/null; then
        dd if=/dev/zero of="$TARGET/swapfile" bs=1M count="$SWAP_MB" status=none
    fi
    chmod 600 "$TARGET/swapfile"
    mkswap "$TARGET/swapfile" >/dev/null
    echo "/swapfile none swap sw 0 0" >> "$TARGET/etc/fstab"
fi

# 7. chroot
prog 85 CHROOT "настройка системы"
for m in dev dev/pts proc sys run; do mount --bind "/$m" "$TARGET/$m"; done
if [ -d /sys/firmware/efi/efivars ]; then mount --bind /sys/firmware/efi/efivars "$TARGET/sys/firmware/efi/efivars" 2>/dev/null || true; fi
cp -L /etc/resolv.conf "$TARGET/etc/resolv.conf" 2>/dev/null || true

case "$LANGC" in kk) LOC="kk_KZ.UTF-8" ;; uk) LOC="uk_UA.UTF-8" ;; en) LOC="en_US.UTF-8" ;; *) LOC="ru_RU.UTF-8" ;; esac

cat > "$TARGET/tmp/shasta-chroot.sh" <<'CHROOT_EOF'
#!/bin/bash
set -uo pipefail
export DEBIAN_FRONTEND=noninteractive
say() { echo "LOG|chroot: $*"; }

echo "$NEW_HOST" > /etc/hostname
if grep -q '^127\.0\.1\.1' /etc/hosts 2>/dev/null; then sed -i "s/^127\.0\.1\.1.*/127.0.1.1\t$NEW_HOST/" /etc/hosts; else printf '127.0.1.1\t%s\n' "$NEW_HOST" >> /etc/hosts; fi

if [ -e "/usr/share/zoneinfo/$TZONE" ]; then
    ln -sf "/usr/share/zoneinfo/$TZONE" /etc/localtime
    echo "$TZONE" > /etc/timezone
fi

for l in "$LOC" en_US.UTF-8; do
    grep -q "^# *$l UTF-8" /etc/locale.gen 2>/dev/null && sed -i "s/^# *\($l UTF-8\)/\1/" /etc/locale.gen
    grep -q "^$l UTF-8" /etc/locale.gen 2>/dev/null || echo "$l UTF-8" >> /etc/locale.gen
done
locale-gen >/dev/null 2>&1 || true
update-locale LANG="$LOC" LC_MESSAGES="$LOC" 2>/dev/null || echo "LANG=$LOC" > /etc/default/locale

cat > /etc/default/keyboard <<KB
XKBMODEL="pc105"
XKBLAYOUT="$KBD"
XKBVARIANT=""
XKBOPTIONS="grp:alt_shift_toggle"
BACKSPACE="guess"
KB
mkdir -p /etc/xdg
printf '[Layout]\nLayoutList=%s\nUse=true\nOptions=grp:alt_shift_toggle\n' "$KBD" > /etc/xdg/kxkbrc

rm -f /etc/machine-id /var/lib/dbus/machine-id
if command -v dbus-uuidgen >/dev/null 2>&1; then dbus-uuidgen --ensure=/etc/machine-id; else systemd-machine-id-setup 2>/dev/null || true; fi
mkdir -p /var/lib/dbus && ln -sf /etc/machine-id /var/lib/dbus/machine-id

userdel -rf hyperos 2>/dev/null || true
if id hyperos >/dev/null 2>&1; then sed -i '/^hyperos:/d' /etc/passwd /etc/shadow; fi
rm -rf /home/hyperos
groupdel hyperos 2>/dev/null || true
groupadd -f nopasswdlogin
if id "$NEW_USER" >/dev/null 2>&1; then userdel -r "$NEW_USER" 2>/dev/null || true; fi
NEW_FULL="${NEW_FULL//[:,]/ }"
useradd -m -c "${NEW_FULL:-$NEW_USER}" -G sudo,adm,cdrom,dip,plugdev,video,audio,nopasswdlogin -s /bin/bash "$NEW_USER" 2>/dev/null \
    || useradd -m -c "${NEW_FULL:-$NEW_USER}" -G sudo,adm,video,audio -s /bin/bash "$NEW_USER"
groupadd -f gamemode; usermod -aG gamemode "$NEW_USER" 2>/dev/null || true
for f in /etc/sddm.conf /etc/sddm.conf.d/*.conf; do
    [ -f "$f" ] || continue
    sed -i -e '/^\[Autologin\]/,/^\[/{/^\[Autologin\]/d;/^\(User\|Session\|Relogin\)=/d}' "$f"
done
rm -f /etc/sddm.conf.d/*live* /etc/sddm.conf.d/*autologin* /etc/sddm.conf.d/*casper*
mkdir -p /etc/sddm.conf.d
printf '[General]\nGreeterEnvironment=LANG=%s,LC_ALL=%s\nInputMethod=\n' "$LOC" "$LOC" > /etc/sddm.conf.d/zz-hyperos-greeter.conf
SDDM_THEME_USER=/usr/share/sddm/themes/hyperos/theme.conf.user
if [ "$NOPASS" = "1" ]; then
    passwd -d "$NEW_USER"
    passwd -l root >/dev/null 2>&1 || true
    usermod -aG nopasswdlogin "$NEW_USER" 2>/dev/null || true
    printf '%s ALL=(ALL) NOPASSWD: ALL\n' "$NEW_USER" > /etc/sudoers.d/99-hyperos-nopass
    chmod 440 /etc/sudoers.d/99-hyperos-nopass
    rm -f /etc/sddm.conf.d/autologin.conf
    printf '[General]\nnoPasswordUsers=%s\n' "$NEW_USER" > "$SDDM_THEME_USER"
    if command -v kwriteconfig6 >/dev/null 2>&1; then
        kwriteconfig6 --file /etc/xdg/kscreenlockerrc --group Daemon --key Autolock false
        kwriteconfig6 --file /etc/xdg/kscreenlockerrc --group Daemon --key LockOnResume false
    fi
else
    printf '%s:%s\n' "$NEW_USER" "$SHASTA_PASSWORD" | chpasswd
    if [ "$(passwd -S "$NEW_USER" 2>/dev/null | awk '{print $2}')" != "P" ]; then say "ОШИБКА: пароль пользователя не установился"; exit 1; fi
    rm -f /etc/sddm.conf.d/autologin.conf /etc/sudoers.d/99-hyperos-nopass
    gpasswd -d "$NEW_USER" nopasswdlogin >/dev/null 2>&1 || true
    printf '[General]\nnoPasswordUsers=\n' > "$SDDM_THEME_USER"
fi

SESS=plasma
for sf in plasma plasmawayland; do [ -f "/usr/share/wayland-sessions/$sf.desktop" ] && { SESS=$sf; break; }; done
[ -f "/usr/share/wayland-sessions/$SESS.desktop" ] || { [ -f "/usr/share/xsessions/plasmax11.desktop" ] && SESS=plasmax11; }
printf '[Autologin]\nUser=%s\nSession=%s\n' "$NEW_USER" "$SESS" > /etc/sddm.conf.d/20-hyperos-oobe.conf
rm -f "/home/$NEW_USER/.config/.hyperos-oobe" "/home/$NEW_USER/.config/.hyperos-firstrun" /var/lib/hyperos/oobe-login-used
chmod 755 /usr/local/sbin/hyperos-oobe-cleanup 2>/dev/null || true
systemctl enable hyperos-oobe-cleanup.service >/dev/null 2>&1 || \
    { mkdir -p /etc/systemd/system/multi-user.target.wants && ln -sf /etc/systemd/system/hyperos-oobe-cleanup.service /etc/systemd/system/multi-user.target.wants/hyperos-oobe-cleanup.service; }

for f in /etc/pam.d/*; do case "$f" in */sddm) continue;; esac; grep -q nopasswdlogin "$f" 2>/dev/null && sed -i '/nopasswdlogin/d' "$f"; done
if [ "$NOPASS" != "1" ] && [ -x /usr/local/sbin/hyper-authcheck ]; then
    /usr/local/sbin/hyper-authcheck "$NEW_USER" >>/tmp/shasta-install.log 2>&1 || { say "ОШИБКА: проверка пароля на TTY/sudo не пройдена (см. /tmp/shasta-install.log)"; exit 1; }
fi

rm -f /etc/hyperos/admin-auto /etc/sudoers.d/hyperos-admin


if [ -f /etc/pam.d/sddm ] && ! grep -q nopasswdlogin /etc/pam.d/sddm; then
    sed -i '0,/^auth/s//auth        sufficient  pam_succeed_if.so user ingroup nopasswdlogin\nauth/' /etc/pam.d/sddm
fi

if [ "$WANT_ZRAM" = "1" ] && [ ! -f /etc/systemd/zram-generator.conf ]; then
    cat > /usr/local/sbin/hyperos-zram <<'ZS'
#!/bin/sh
case "$1" in
  start)
    modprobe zram 2>/dev/null || true
    MEM=$(awk '/^MemTotal:/ {print $2*1024/2}' /proc/meminfo)
    DEV=$(zramctl --find --size "$MEM" --algorithm zstd 2>/dev/null || zramctl --find --size "$MEM") || exit 0
    mkswap "$DEV" >/dev/null && swapon -p 100 "$DEV" ;;
  stop)
    for d in $(zramctl | awk 'NR>1 {print $1}'); do swapoff "$d" 2>/dev/null; zramctl --reset "$d" 2>/dev/null; done ;;
esac
ZS
    chmod 755 /usr/local/sbin/hyperos-zram
    cat > /etc/systemd/system/hyperos-zram.service <<'ZR'
[Unit]
Description=HyperOS ZRAM compressed swap
After=local-fs.target
[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/local/sbin/hyperos-zram start
ExecStop=/usr/local/sbin/hyperos-zram stop
[Install]
WantedBy=multi-user.target
ZR
    systemctl enable hyperos-zram.service >/dev/null 2>&1 || ln -sf /etc/systemd/system/hyperos-zram.service /etc/systemd/system/multi-user.target.wants/hyperos-zram.service
fi

rm -f /var/lib/sddm/state.conf
say "возврат update-initramfs"
DIVERTED="$(LC_ALL=C dpkg-divert --list 2>/dev/null || true)"
for bin in /usr/sbin/update-initramfs /usr/sbin/update-grub /usr/sbin/grub-install; do
    if [ -e "$bin.distrib" ] || grep -F " of $bin to " >/dev/null <<< "$DIVERTED"; then
        rm -f "$bin"
        dpkg-divert --remove --rename "$bin" >/dev/null 2>&1 || true
        [ -e "$bin" ] || { [ -e "$bin.distrib" ] && mv "$bin.distrib" "$bin"; }
    fi
done
if [ ! -x /usr/sbin/update-initramfs ]; then
    say "update-initramfs отсутствует, переустановка initramfs-tools"
    apt-get install -y --reinstall initramfs-tools >/dev/null 2>&1 || true
fi
if head -c 400 /usr/sbin/update-initramfs 2>/dev/null | grep "disabled since running on read-only media" >/dev/null; then
    say "ОШИБКА: update-initramfs остался заглушкой"; exit 1
fi
rmdir /cdrom /rofs 2>/dev/null || true
say "удаление casper"
apt-get purge -y casper lupin-casper 'live-boot*' >/dev/null 2>&1 || true
rm -rf /usr/share/initramfs-tools/scripts/casper* /usr/share/initramfs-tools/hooks/casper* /etc/initramfs-tools/conf.d/casper* \
       /usr/share/initramfs-tools/conf-hooks.d/casper* /etc/casper.conf /etc/casper
sed -i 's/BOOT=casper/BOOT=local/g' /etc/initramfs-tools/initramfs.conf 2>/dev/null || true
grep -q '^BOOT=' /etc/initramfs-tools/initramfs.conf 2>/dev/null || echo "BOOT=local" >> /etc/initramfs-tools/initramfs.conf
for f in /etc/default/grub /etc/default/grub.d/*.cfg; do
    [ -f "$f" ] || continue
    sed -i -E 's/[[:space:]]*boot=casper//g; s/[[:space:]]*hyperos\.mode=installer//g; s/[[:space:]]*toram//g; s/[[:space:]]*maybe-ubiquity//g' "$f"
done
rm -f /etc/default/grub.d/*casper* /etc/default/grub.d/*live*

rm -f /etc/skel/Desktop/hyperos-install.desktop /home/*/Desktop/hyperos-install.desktop /root/Desktop/hyperos-install.desktop \
      /usr/share/applications/hyperos-install.desktop /etc/xdg/autostart/hyperos-installer.desktop \
      /usr/local/bin/hyper-installer-autostart
rmdir /etc/skel/Desktop /home/*/Desktop 2>/dev/null || true
for f in /home/*/.config/plasma-org.kde.plasma.desktop-appletsrc /home/*/.config/kactivitymanagerdrc; do [ -f "$f" ] && sed -i '/hyperos-install\.desktop/d' "$f"; done

systemctl disable shasta-boot-router.service >/dev/null 2>&1 || true
rm -f /etc/systemd/system/shasta-boot-router.service /etc/systemd/system/*.wants/shasta-boot-router.service
rm -rf /etc/systemd/system/sddm.service.d/shasta-installer.conf /etc/systemd/system/sddm.service.d/20-hyperos-installer.conf /usr/share/wayland-sessions/hyperos-installer.desktop
rmdir /etc/systemd/system/sddm.service.d 2>/dev/null || true
rm -f /etc/sudoers.d/hyperos-installer /usr/local/bin/shasta-kiosk-session.sh /usr/share/applications/shasta-installer.desktop
rm -f /run/shasta-kiosk-active /run/shasta-go-live
systemctl daemon-reload >/dev/null 2>&1 || true

say "пересборка initramfs"
CHROOT_EOF
chmod +x "$TARGET/tmp/shasta-chroot.sh"

export NEW_HOST NEW_USER NEW_FULL NOPASS TZONE LOC KBD
export WANT_ZRAM="$WANT_SWAP"
export SHASTA_PASSWORD="${SHASTA_PASSWORD:-}"
set +e
chroot "$TARGET" /bin/bash /tmp/shasta-chroot.sh 2>&1 | while IFS= read -r l; do log "${l#LOG|}"; done
CH_RC="${PIPESTATUS[0]}"
set -e
[ "$CH_RC" -eq 0 ] || die "ошибка настройки системы в chroot"
unset SHASTA_PASSWORD
rm -f "$TARGET/tmp/shasta-chroot.sh"

prog 86 FSTAB "подключение остальных дисков"
USER_IDS="$(chroot "$TARGET" sh -c "id -u '$NEW_USER'; id -g '$NEW_USER'" 2>/dev/null | tr '\n' ' ')"
if [ -f /usr/local/lib/hyperos/fstab_extra.py ]; then
    set +e
    EXTRA="$(lsblk -J -b -p -o NAME,TYPE,FSTYPE,UUID,LABEL,PARTLABEL,SIZE,PARTTYPE,TRAN,RM \
        | python3 /usr/local/lib/hyperos/fstab_extra.py --root "$ROOT_PART" --efi "${EFI_PART:-}" --boot "$(findmnt -no SOURCE /cdrom 2>/dev/null)" \
            --ids "${USER_IDS:-1000 1000}" --swap "$([ "$MODE" = CUSTOM ] && echo 1 || echo 0)" 2>>"$LOGFILE")"
    set -e
    if [ -n "$EXTRA" ]; then
        printf '%s\n' "# остальные разделы (nofail: если диск отключён, система всё равно загрузится)" "$EXTRA" >> "$TARGET/etc/fstab"
        while read -r _ mp _; do case "$mp" in /media/*) mkdir -p "$TARGET$mp" ;; esac; done <<< "$EXTRA"
        while IFS= read -r l; do log "fstab: $l"; done <<< "$EXTRA"
    fi
fi
GPU_ARGS="$(tr ' ' '\n' < /proc/cmdline | grep -E '^(modprobe\.blacklist=|nouveau\.|nvidia([-_]drm)?\.|amdgpu\.|radeon\.|i915\.|xe\.|video=|nomodeset$|systemd\.setenv=LIBGL)' | awk '!s[$0]++' | tr '\n' ' ' || true)"
if ls /proc/driver/nvidia/gpus/* >/dev/null 2>&1 && ! printf '%s' "$GPU_ARGS" | grep nouveau >/dev/null; then GPU_ARGS="modprobe.blacklist=nouveau nvidia-drm.modeset=1 nvidia-drm.fbdev=1 $GPU_ARGS"; fi
GPU_ARGS="${GPU_ARGS% }"
if [ -n "$GPU_ARGS" ]; then
    printf '# параметры видеокарты: те же, с которыми работала установка\nGRUB_CMDLINE_LINUX_DEFAULT="$GRUB_CMDLINE_LINUX_DEFAULT %s"\n' "$GPU_ARGS" > "$TARGET/etc/default/grub.d/96-hyperos-gpu.cfg"
    { echo "# создано установщиком HyperOS"; printf '%s\n' $GPU_ARGS | sed -n 's/^modprobe\.blacklist=//p' | tr ',' '\n' | sed '/^$/d; s/^/blacklist /'; } > "$TARGET/etc/modprobe.d/hyperos-gpu.conf"
    log "видеодрайвер: $GPU_ARGS"
fi
if lsblk -rno FSTYPE | grep -iE '^(ntfs|bitlocker)$' >/dev/null; then printf '0.0 0 0.0\n0\nLOCAL\n' > "$TARGET/etc/adjtime"; log "часы: местное время, как в Windows"; fi
C="$TARGET/etc/chrony/chrony.conf"; [ ! -f "$C" ] || grep '^rtcsync' >/dev/null "$C" || echo rtcsync >> "$C"
if [ -f "$TARGET/usr/lib/os-probes/mounted/20macosx" ]; then
    chroot "$TARGET" dpkg-statoverride --force-all --update --add root root 0644 /usr/lib/os-probes/mounted/20macosx >>"$LOGFILE" 2>&1 || chmod 0644 "$TARGET/usr/lib/os-probes/mounted/20macosx"
fi
echo 'GRUB_DISABLE_OS_PROBER=false' > "$TARGET/etc/default/grub.d/97-hyperos-osprober.cfg"

if ! ls "$TARGET"/boot/vmlinuz-* >/dev/null 2>&1; then
    KV="$(ls "$TARGET/lib/modules" | sort -V | tail -n1)"
    [ -n "$KV" ] && [ -f /cdrom/casper/vmlinuz ] || die "в системе нет ядра"
    log "ядро $KV скопировано с установочного носителя"; cp /cdrom/casper/vmlinuz "$TARGET/boot/vmlinuz-$KV"
fi

prog 88 INITRAMFS "сборка образа ядра"
set +e
chroot "$TARGET" sh -c 'for k in /boot/vmlinuz-*; do v=${k#/boot/vmlinuz-}; [ -d /lib/modules/$v ] || continue; if [ -f /boot/initrd.img-$v ]; then update-initramfs -u -k $v; else update-initramfs -c -k $v; fi || exit 1; done' 2>&1 | while IFS= read -r l; do log "$l"; done
IN_RC="${PIPESTATUS[0]}"
set -e
[ "$IN_RC" -eq 0 ] || die "update-initramfs завершился с ошибкой"
ls "$TARGET"/boot/initrd.img-* >/dev/null 2>&1 || die "initrd не создан: система не загрузится"
for f in "$TARGET"/boot/initrd.img-*; do
    [ -f "$f" ] || continue
    n="$(lsinitramfs "$f" 2>/dev/null | grep -ci casper || true)"
    [ "${n:-0}" -eq 0 ] || die "в $(basename "$f") осталось $n файлов casper: система не загрузится"
done

# 8. GRUB
prog 93 BOOTLOADER "установка загрузчика GRUB"
if [ "$HAS_EFI" = "1" ]; then
    EFI_OK=0
    if [ "$BOOT_MODE" = "UEFI" ]; then
        chroot "$TARGET" grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=HyperOS --recheck >>"$LOGFILE" 2>&1 && EFI_OK=1
    fi
    if [ "$EFI_OK" = "0" ]; then
        log "EFI: установка без записи в NVRAM"
        chroot "$TARGET" grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=HyperOS --no-nvram --recheck >>"$LOGFILE" 2>&1 \
            || die "grub-install (UEFI) завершился с ошибкой"
    fi
    chroot "$TARGET" grub-install --target=x86_64-efi --efi-directory=/boot/efi --removable --no-nvram --recheck >>"$LOGFILE" 2>&1 || true
    mkdir -p "$TARGET/boot/efi/EFI/BOOT"
    if [ ! -s "$TARGET/boot/efi/EFI/BOOT/BOOTX64.EFI" ]; then
        if [ -f "$TARGET/boot/efi/EFI/HyperOS/grubx64.efi" ]; then cp -f "$TARGET/boot/efi/EFI/HyperOS/grubx64.efi" "$TARGET/boot/efi/EFI/BOOT/BOOTX64.EFI"
        elif [ -f "$TARGET/boot/efi/EFI/HyperOS/shimx64.efi" ]; then cp -f "$TARGET/boot/efi/EFI/HyperOS/shimx64.efi" "$TARGET/boot/efi/EFI/BOOT/BOOTX64.EFI"
        else die "не найден .efi загрузчик в EFI/HyperOS"; fi
    fi
fi
PTT="$(lsblk -dno PTTYPE "$GRUB_DISK" || true)"
if [ "$BOOT_MODE" = "LEGACY" ] || [ "$PTT" = "dos" ] || lsblk -lno PARTTYPE "$GRUB_DISK" | grep -i '^21686148-6449-6e6f-744e-656564454649$' >/dev/null; then
    if chroot "$TARGET" grub-install --target=i386-pc --recheck "$GRUB_DISK" >>"$LOGFILE" 2>&1; then
        BIOS_OK=1
        RPN="$(lsblk -no PARTN "$ROOT_PART" | head -n1)"
        if [ -n "$RPN" ]; then
            if [ "$PTT" = "dos" ]; then parted -s "$GRUB_DISK" set "$RPN" boot on >>"$LOGFILE" 2>&1 || true
            else parted -s "$GRUB_DISK" set "$RPN" legacy_boot on >>"$LOGFILE" 2>&1 || true; fi
        fi
    else
        BIOS_OK=0
        [ "$BOOT_MODE" = "UEFI" ] || { [ "$HAS_EFI" = "1" ] || die "grub-install (BIOS) завершился с ошибкой"; log "BIOS-загрузчик не установлен, остаётся EFI"; }
    fi
fi
chroot "$TARGET" update-grub >>"$LOGFILE" 2>&1 || die "update-grub завершился с ошибкой"
[ -s "$TARGET/boot/grub/grub.cfg" ] || die "grub.cfg не создан"
grep -q 'boot=casper' "$TARGET/boot/grub/grub.cfg" && die "в grub.cfg остался boot=casper"
grep -q "$ROOT_UUID" "$TARGET/boot/grub/grub.cfg" || die "в grub.cfg нет корневого раздела"
[ -z "$GPU_ARGS" ] || grep -F -- "${GPU_ARGS%% *}" >/dev/null "$TARGET/boot/grub/grub.cfg" || die "в grub.cfg нет параметров видеокарты: после установки был бы чёрный экран"
chroot "$TARGET" findmnt --verify >>"$LOGFILE" 2>&1 || log "findmnt: замечания к fstab, см. $LOGFILE"
if [ "$HAS_EFI" = "1" ]; then
    [ -s "$TARGET/boot/efi/EFI/BOOT/BOOTX64.EFI" ] || die "на разделе EFI нет BOOTX64.EFI"
fi
if [ "$HAS_EFI" != "1" ]; then
    [ -d "$TARGET/boot/grub/i386-pc" ] || die "GRUB i386-pc не установлен"
fi

prog 98 CLEANUP "завершение"
sync
for m in boot/efi dev/pts dev proc sys/firmware/efi/efivars sys run; do umount -l "$TARGET/$m" 2>/dev/null || true; done
umount -R "$TARGET" 2>/dev/null || true
sync
trap - ERR
PCT=100
printf 'PROGRESS|100|DONE|OK\n'
log "Установка завершена"
exit 0
