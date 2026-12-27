#pragma once
#include <QObject>
#include <QString>
#include <QStringList>
#include <QVector>

// Описание раздела (строка таблицы менеджера разделов).
struct PartInfo {
    QString path;        // /dev/sda1, /dev/nvme0n1p2, /dev/mmcblk0p1 (имя берётся только из lsblk, номера не угадываются)
    QString label;
    QString fstype;
    QString mountpoint;  // текущая точка монтирования в Live-системе
    QString partType;    // GUID типа раздела (PARTTYPE)
    qint64 size = 0;     // байты
    int partn = 0;       // номер раздела в таблице (PARTN)
    bool isBiosGrub() const { return partType.compare("21686148-6449-6e6f-744e-656564454649", Qt::CaseInsensitive) == 0; }
};

// Описание физического диска.
struct DiskInfo {
    QString path;        // /dev/sda
    QString name;        // sda
    QString model;
    QString tran;        // sata / nvme / usb / ata ...
    QString ptable;      // gpt / dos / пусто
    qint64 size = 0;
    bool removable = false;
    bool rotational = false;
    QVector<PartInfo> parts;
    // Человекочитаемый тип накопителя: "NVMe SSD", "SATA SSD", "SATA HDD", "USB", "eMMC / SD".
    QString kind() const;
    double sizeGB() const { return double(size) / 1e9; }
};

// Работа с дисками: lsblk -J, защита загрузочной флешки, parted / mkfs.
class DiskManager : public QObject {
    Q_OBJECT
public:
    explicit DiskManager(QObject *parent = nullptr);

    static bool isUefi();                              // существует ли /sys/firmware/efi
    QString bootDiskName() const;                      // диск, с которого загружена флешка (например "sdb"), либо пустая строка
    QVector<DiskInfo> disks(bool excludeBootMedia = true) const;
    DiskInfo disk(const QString &devPath) const;
    static QString parentDisk(const QString &partPath); // lsblk -no PKNAME -> /dev/xxx

    // Операции ручной разметки. Возвращают true при успехе, иначе заполняют error.
    bool removePartition(const QString &partPath, QString *error);
    bool createPartition(const QString &diskPath, qint64 sizeMB, const QString &type, QString *error); // type: ext4 | efi | swap | biosgrub
    bool formatPartition(const QString &partPath, const QString &fs, QString *error);                   // fs: ext4 | vfat | swap

    // Выполнить команду (при необходимости через sudo -n), вернуть stdout. ok=false, если код возврата != 0.
    static QString run(const QString &program, const QStringList &args, bool *ok = nullptr, QString *err = nullptr, int timeoutMs = 120000);

private:
    static QString privileged(const QString &program, QStringList &args);
    struct FreeRegion { double startMiB = 0; double endMiB = 0; };
    QVector<FreeRegion> freeRegions(const QString &diskPath) const;
    static void settle(const QString &diskPath);
};
