#!/bin/bash
set -euo pipefail
SRC=${1:-linux-7.2.9.tar.xz}; cd "$(dirname "$0")/../kernel"
apt-get install -y build-essential bc bison flex libssl-dev libelf-dev dwarves libncurses-dev rsync fakeroot
tar xf "$SRC"; cd linux-7.2.9
case "$(uname -r)" in *-generic) ;; *) echo "ОШИБКА: хост должен работать на generic-ядре базы, иначе в конфиге не будет драйверов"; exit 1;; esac
cp /boot/config-"$(uname -r)" .config
[ "${ALLMOD:-0}" = 1 ] && make allmodconfig
make olddefconfig
scripts/config --enable SECURITY_APPARMOR --enable DM_VERITY --enable BLK_DEV_DM --enable DM_CRYPT --enable FANOTIFY \
  --enable CRYPTO_XTS --enable TCG_TPM --enable OVERLAY_FS --enable SQUASHFS --enable USER_NS \
  --disable DEBUG_INFO_DWARF_TOOLCHAIN_DEFAULT --disable SYSTEM_TRUSTED_KEYS --set-str SYSTEM_TRUSTED_KEYS "" --disable SYSTEM_REVOCATION_KEYS
make olddefconfig; make -j"$(nproc)" bindeb-pkg
mv ../linux-image-*.deb ../linux-headers-*.deb . 2>/dev/null || true; mv linux-image-*.deb linux-headers-*.deb .. 2>/dev/null || true
