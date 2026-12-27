hyper_overlay_active() { [ "$(findmnt -n -o FSTYPE / 2>/dev/null)" = overlay ] && mountpoint -q /media/root-ro 2>/dev/null; }
hyper_persist() {
  local fn=$1
  "$fn"
  if hyper_overlay_active && command -v overlayroot-chroot >/dev/null 2>&1; then
    overlayroot-chroot /bin/bash -c "$(declare -f "$fn"); $fn" || echo "ПРЕДУПРЕЖДЕНИЕ: не удалось записать изменение в постоянный слой" >&2
  fi
}
hyper_need_root() { [ "$(id -u)" = 0 ] || { echo "нужны права администратора (запускай через pkexec/sudo)" >&2; exit 77; }; }
