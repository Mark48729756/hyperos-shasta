#!/usr/bin/env python3
"""Строки /etc/fstab для остальных разделов компьютера. stdin: lsblk -J -b -p -o NAME,TYPE,FSTYPE,UUID,LABEL,PARTLABEL,SIZE,PARTTYPE,TRAN,RM
Пропускаем: корень, EFI, установочную флешку и любые USB/съёмные диски, служебные разделы (MSR, восстановление, bios_grub), мелкие (<1 ГБ)."""
import argparse, json, re, sys
SKIP_TYPES = {"c12a7328-f81f-11d2-ba4b-00a0c93ec93b", "21686148-6449-6e6f-744e-656564454649", "e3c9e316-0b5c-4db8-817d-f92df00215ae",
              "de94bba4-06d1-4d40-a16a-bfd50179d6ac", "0x27", "0xef", "0xee", "0x12"}
def options(fs, uid, gid):
    base = "nofail,x-systemd.device-timeout=10s"
    if fs == "ntfs": return "ntfs-3g", f"{base},uid={uid},gid={gid},umask=022,windows_names"
    if fs in ("exfat", "vfat"): return fs, f"{base},uid={uid},gid={gid},umask=022" + (",utf8" if fs == "vfat" else "")
    return fs, base
def lines(tree, root, efi, boot, uid, gid, swap):
    out, used = [], set()
    def walk(n, disk, chain):
        chain = chain + [n["name"]]
        yield n, disk, chain
        for c in n.get("children") or []: yield from walk(c, disk, chain)
    for disk in tree.get("blockdevices", []):
        nodes = list(walk(disk, disk, [])); names = {n["name"] for n, _, _ in nodes}
        if disk.get("tran") == "usb" or disk.get("rm") in (True, "1", 1) or disk.get("type") not in ("disk",): continue
        if boot and boot.split("[")[0] in names: continue
        for n, _, chain in nodes:
            fs, uuid = (n.get("fstype") or "").lower(), n.get("uuid") or ""
            if n["name"] in (root, efi) or root in chain or n.get("children") or not uuid: continue
            if not re.fullmatch(r"[0-9A-Za-z-]+", uuid) or uuid in used: continue
            if (n.get("parttype") or "").lower() in SKIP_TYPES: continue
            if fs == "swap":
                if swap and root in names: used.add(uuid); out.append(f"UUID={uuid} none swap sw,nofail 0 0")
                continue
            if fs not in ("ntfs", "exfat", "vfat", "ext4", "ext3", "ext2", "btrfs", "xfs") or int(n.get("size") or 0) < 1 << 30: continue
            label = re.sub(r"[^\w.-]+", "_", n.get("label") or "").strip("_.-")[:40]
            name = label or ("Windows" if fs == "ntfs" else "Disk") + "_" + n["name"].rsplit("/", 1)[-1]
            mp, k = name, 2
            while mp.lower() in used: mp = f"{name}_{k}"; k += 1
            used.update((mp.lower(), uuid)); t, o = options(fs, uid, gid)
            out.append(f"UUID={uuid} /media/{mp} {t} {o} 0 0")
    return out
if __name__ == "__main__":
    a = argparse.ArgumentParser()
    for k in ("root", "efi", "boot", "ids", "swap"): a.add_argument("--" + k, default="")
    a = a.parse_args(); ids = (a.ids.split() + ["1000", "1000"])[:2]
    print("\n".join(lines(json.load(sys.stdin), a.root, a.efi, a.boot, ids[0], ids[1], a.swap == "1")))
