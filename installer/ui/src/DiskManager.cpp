#include "DiskManager.hpp"

#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <algorithm>
#include <unistd.h>

QString DiskInfo::kind() const
{
    if (tran == "nvme" || name.startsWith("nvme")) return QStringLiteral("NVMe SSD");
    if (name.startsWith("mmcblk")) return QStringLiteral("eMMC / SD");
    if (tran == "usb") return QStringLiteral("USB");
    if (tran == "sata" || tran == "ata" || tran.isEmpty()) return rotational ? QStringLiteral("SATA HDD") : QStringLiteral("SATA SSD");
    return rotational ? QStringLiteral("HDD") : QStringLiteral("SSD");
}

DiskManager::DiskManager(QObject *parent) : QObject(parent) {}

bool DiskManager::isUefi() { return QFileInfo::exists(QStringLiteral("/sys/firmware/efi")); }

QString DiskManager::privileged(const QString &program, QStringList &args)
{
    if (geteuid() == 0) return program;
    args.prepend(program);
    args.prepend(QStringLiteral("-n"));
    return QStringLiteral("sudo");
}

QString DiskManager::run(const QString &program, const QStringList &argsIn, bool *ok, QString *err, int timeoutMs)
{
    QStringList args = argsIn;
    QString prog = program;
    static const QStringList readOnly = {QStringLiteral("lsblk"), QStringLiteral("findmnt"), QStringLiteral("blkid")};
    if (!readOnly.contains(program)) prog = privileged(program, args);
    QProcess p;
    p.start(prog, args);
    if (!p.waitForStarted(5000)) {
        if (ok) *ok = false;
        if (err) *err = QStringLiteral("cannot start ") + program;
        return {};
    }
    if (!p.waitForFinished(timeoutMs)) { p.kill(); p.waitForFinished(2000); }
    const bool good = p.exitStatus() == QProcess::NormalExit && p.exitCode() == 0;
    if (ok) *ok = good;
    if (err) *err = QString::fromUtf8(p.readAllStandardError()).trimmed();
    return QString::fromUtf8(p.readAllStandardOutput());
}

QString DiskManager::bootDiskName() const
{
    const QStringList mounts = {QStringLiteral("/cdrom"), QStringLiteral("/run/live/medium"), QStringLiteral("/lib/live/mount/medium"),
                                QStringLiteral("/run/initramfs/live")};
    for (const QString &m : mounts) {
        bool ok = false;
        const QString src = run(QStringLiteral("findmnt"), {QStringLiteral("-no"), QStringLiteral("SOURCE"), m}, &ok).trimmed();
        if (!ok || src.isEmpty()) continue;
        QString dev = src;
        const int br = dev.indexOf('[');          // "/dev/sdb1[/subdir]"
        if (br > 0) dev = dev.left(br);
        if (!dev.startsWith(QStringLiteral("/dev/"))) continue;
        const QString pk = run(QStringLiteral("lsblk"), {QStringLiteral("-no"), QStringLiteral("PKNAME"), dev}).split('\n').value(0).trimmed();
        if (!pk.isEmpty()) return pk;
        return QFileInfo(dev).fileName();
    }
    return {};
}

QString DiskManager::parentDisk(const QString &partPath)
{
    const QString pk = run(QStringLiteral("lsblk"), {QStringLiteral("-no"), QStringLiteral("PKNAME"), partPath}).split('\n').value(0).trimmed();
    return pk.isEmpty() ? QString() : QStringLiteral("/dev/") + pk;
}

static qint64 jsonInt(const QJsonValue &v)
{
    if (v.isDouble()) return qint64(v.toDouble());
    if (v.isString()) return v.toString().toLongLong();
    return 0;
}
static bool jsonBool(const QJsonValue &v)
{
    if (v.isBool()) return v.toBool();
    if (v.isString()) return v.toString() == QLatin1String("1") || v.toString() == QLatin1String("true");
    if (v.isDouble()) return v.toDouble() != 0;
    return false;
}

QVector<DiskInfo> DiskManager::disks(bool excludeBootMedia) const
{
    QVector<DiskInfo> out;
    const QString bootDisk = excludeBootMedia ? bootDiskName() : QString();
    const QString json = run(QStringLiteral("lsblk"), {QStringLiteral("-J"), QStringLiteral("-b"), QStringLiteral("-d"), QStringLiteral("-o"),
                              QStringLiteral("NAME,SIZE,MODEL,TRAN,RM,TYPE,ROTA,PTTYPE")});
    const QJsonArray arr = QJsonDocument::fromJson(json.toUtf8()).object().value(QStringLiteral("blockdevices")).toArray();
    for (const QJsonValue &v : arr) {
        const QJsonObject o = v.toObject();
        if (o.value(QStringLiteral("type")).toString() != QLatin1String("disk")) continue;
        DiskInfo d;
        d.name = o.value(QStringLiteral("name")).toString();
        if (d.name.startsWith(QLatin1String("zram")) || d.name.startsWith(QLatin1String("loop")) || d.name.startsWith(QLatin1String("sr")) || d.name.startsWith(QLatin1String("ram")))
            continue;
        if (!bootDisk.isEmpty() && d.name == bootDisk) continue;
        d.path = QStringLiteral("/dev/") + d.name;
        d.size = jsonInt(o.value(QStringLiteral("size")));
        if (d.size < 1000000000LL) continue;
        d.model = o.value(QStringLiteral("model")).toString().trimmed();
        d.tran = o.value(QStringLiteral("tran")).toString();
        d.removable = jsonBool(o.value(QStringLiteral("rm")));
        d.rotational = jsonBool(o.value(QStringLiteral("rota")));
        d.ptable = o.value(QStringLiteral("pttype")).toString();
        const QString pj = run(QStringLiteral("lsblk"), {QStringLiteral("-J"), QStringLiteral("-b"), QStringLiteral("-p"), QStringLiteral("-o"),
                                 QStringLiteral("NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT,PARTN,PARTTYPE,TYPE"), d.path});
        const QJsonArray top = QJsonDocument::fromJson(pj.toUtf8()).object().value(QStringLiteral("blockdevices")).toArray();
        for (const QJsonValue &tv : top) {
            const QJsonArray ch = tv.toObject().value(QStringLiteral("children")).toArray();
            for (const QJsonValue &cv : ch) {
                const QJsonObject c = cv.toObject();
                if (c.value(QStringLiteral("type")).toString() != QLatin1String("part")) continue;
                PartInfo p;
                p.path = c.value(QStringLiteral("name")).toString();
                p.size = jsonInt(c.value(QStringLiteral("size")));
                p.fstype = c.value(QStringLiteral("fstype")).toString();
                p.label = c.value(QStringLiteral("label")).toString();
                p.mountpoint = c.value(QStringLiteral("mountpoint")).toString();
                p.partn = int(jsonInt(c.value(QStringLiteral("partn"))));
                p.partType = c.value(QStringLiteral("parttype")).toString();
                d.parts.push_back(p);
            }
        }
        std::sort(d.parts.begin(), d.parts.end(), [](const PartInfo &a, const PartInfo &b) { return a.partn < b.partn; });
        out.push_back(d);
    }
    return out;
}

DiskInfo DiskManager::disk(const QString &devPath) const
{
    for (const DiskInfo &d : disks(true)) if (d.path == devPath) return d;
    return {};
}

void DiskManager::settle(const QString &diskPath)
{
    run(QStringLiteral("partprobe"), {diskPath});
    run(QStringLiteral("udevadm"), {QStringLiteral("settle"), QStringLiteral("--timeout=10")});
}

QVector<DiskManager::FreeRegion> DiskManager::freeRegions(const QString &diskPath) const
{
    QVector<FreeRegion> out;
    const QString txt = run(QStringLiteral("parted"), {QStringLiteral("-sm"), diskPath, QStringLiteral("unit"), QStringLiteral("MiB"), QStringLiteral("print"), QStringLiteral("free")});
    for (const QString &line : txt.split('\n')) {
        if (!line.contains(QLatin1String("free;"))) continue;
        const QStringList f = line.split(':');
        if (f.size() < 4) continue;
        FreeRegion r;
        r.startMiB = QString(f[1]).remove(QStringLiteral("MiB")).toDouble();
        r.endMiB = QString(f[2]).remove(QStringLiteral("MiB")).toDouble();
        if (r.endMiB - r.startMiB >= 1.0) out.push_back(r);
    }
    return out;
}

bool DiskManager::removePartition(const QString &partPath, QString *error)
{
    const QString disk = parentDisk(partPath);
    if (disk.isEmpty()) { if (error) *error = QStringLiteral("parent disk not found"); return false; }
    const QString nr = run(QStringLiteral("lsblk"), {QStringLiteral("-no"), QStringLiteral("PARTN"), partPath}).split('\n').value(0).trimmed();
    if (nr.isEmpty()) { if (error) *error = QStringLiteral("partition number not found"); return false; }
    bool ok = false; QString err;
    run(QStringLiteral("umount"), {partPath});
    run(QStringLiteral("swapoff"), {partPath});
    run(QStringLiteral("parted"), {QStringLiteral("-s"), disk, QStringLiteral("rm"), nr}, &ok, &err);
    settle(disk);
    if (!ok && error) *error = err;
    return ok;
}

bool DiskManager::createPartition(const QString &diskPath, qint64 sizeMB, const QString &type, QString *error)
{
    bool ok = false; QString err;
    const DiskInfo di = disk(diskPath);
    if (di.path.isEmpty()) { if (error) *error = QStringLiteral("disk not found"); return false; }
    if (di.ptable.isEmpty()) {
        run(QStringLiteral("parted"), {QStringLiteral("-s"), diskPath, QStringLiteral("mklabel"), QStringLiteral("gpt")}, &ok, &err);
        if (!ok) { if (error) *error = err; return false; }
    }
    const QVector<FreeRegion> regs = freeRegions(diskPath);
    const double need = double(sizeMB);
    const FreeRegion *use = nullptr;
    for (const FreeRegion &r : regs) {
        const double start = r.startMiB < 1.0 ? 1.0 : r.startMiB;
        if (r.endMiB - start >= need) { use = &r; break; }
    }
    if (!use) { if (error) *error = QStringLiteral("not enough free space"); return false; }
    const double start = use->startMiB < 1.0 ? 1.0 : use->startMiB;
    const double end = start + need;
    QString fsArg = QStringLiteral("ext4");
    if (type == QLatin1String("efi")) fsArg = QStringLiteral("fat32");
    else if (type == QLatin1String("swap")) fsArg = QStringLiteral("linux-swap");
    QStringList beforeParts;
    for (const PartInfo &p : di.parts) beforeParts << p.path;
    run(QStringLiteral("parted"), {QStringLiteral("-s"), diskPath, QStringLiteral("mkpart"), QStringLiteral("primary"), fsArg,
                                   QString::number(start, 'f', 0) + QStringLiteral("MiB"), QString::number(end, 'f', 0) + QStringLiteral("MiB")}, &ok, &err);
    if (!ok) { if (error) *error = err; return false; }
    settle(diskPath);
    const DiskInfo after = disk(diskPath);
    QString newPart; int newNr = 0;
    for (const PartInfo &p : after.parts) if (!beforeParts.contains(p.path)) { newPart = p.path; newNr = p.partn; }
    if (newPart.isEmpty() || newNr == 0) { if (error) *error = QStringLiteral("new partition not found"); return false; }
    ok = true;
    if (type == QLatin1String("efi"))
        run(QStringLiteral("parted"), {QStringLiteral("-s"), diskPath, QStringLiteral("set"), QString::number(newNr), QStringLiteral("esp"), QStringLiteral("on")}, &ok, &err);
    else if (type == QLatin1String("biosgrub"))
        run(QStringLiteral("parted"), {QStringLiteral("-s"), diskPath, QStringLiteral("set"), QString::number(newNr), QStringLiteral("bios_grub"), QStringLiteral("on")}, &ok, &err);
    if (!ok) { if (error) *error = err; return false; }
    settle(diskPath);
    return true;
}

bool DiskManager::formatPartition(const QString &partPath, const QString &fs, QString *error)
{
    bool ok = false; QString err;
    run(QStringLiteral("umount"), {partPath});
    if (fs == QLatin1String("ext4")) run(QStringLiteral("mkfs.ext4"), {QStringLiteral("-F"), QStringLiteral("-L"), QStringLiteral("HyperOS_Shasta"), partPath}, &ok, &err, 600000);
    else if (fs == QLatin1String("vfat")) run(QStringLiteral("mkfs.vfat"), {QStringLiteral("-F32"), partPath}, &ok, &err, 120000);
    else if (fs == QLatin1String("swap")) run(QStringLiteral("mkswap"), {partPath}, &ok, &err, 120000);
    else { if (error) *error = QStringLiteral("unknown fs"); return false; }
    if (!ok && error) *error = err;
    return ok;
}
