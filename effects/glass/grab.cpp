// SPDX-FileCopyrightText: 2026 Embededly Inc.
// SPDX-License-Identifier: GPL-2.0-or-later

#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusReply>
#include <QDBusUnixFileDescriptor>
#include <QImage>
#include <QVariantMap>
#include <cstdio>
#include <thread>
#include <unistd.h>

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    const QStringList a = app.arguments();
    const bool win = a.value(1) == QLatin1String("window");
    const QString out = a.value(win ? 3 : 2);
    if (out.isEmpty() || (!win && a.value(1) != QLatin1String("screen"))) {
        fprintf(stderr, "hyper-grab screen FILE [cursor] | window ID FILE [cursor]\n");
        return 2;
    }
    int fd[2];
    if (pipe(fd) != 0) {
        return 3;
    }
    QByteArray data;
    std::thread reader([&] {
        QByteArray buf(1 << 20, Qt::Uninitialized);
        ssize_t n;
        while ((n = read(fd[0], buf.data(), buf.size())) > 0) {
            data.append(buf.constData(), n);
        }
    });
    QVariantMap opt{{QStringLiteral("native-resolution"), true}, {QStringLiteral("include-cursor"), a.last() == QLatin1String("cursor")}};
    if (win) {
        opt.insert(QStringLiteral("include-decoration"), true);
        opt.insert(QStringLiteral("include-shadow"), true);
    }
    QDBusMessage m = QDBusMessage::createMethodCall(QStringLiteral("org.kde.KWin"), QStringLiteral("/org/kde/KWin/ScreenShot2"), QStringLiteral("org.kde.KWin.ScreenShot2"),
                                                    win ? QStringLiteral("CaptureWindow") : QStringLiteral("CaptureActiveScreen"));
    QVariantList args;
    if (win) {
        args << a.value(2);
    }
    {
        args << opt << QVariant::fromValue(QDBusUnixFileDescriptor(fd[1]));
        m.setArguments(args);
    }
    close(fd[1]);
    const QDBusReply<QVariantMap> r = QDBusConnection::sessionBus().call(m, QDBus::Block, 8000);
    m = QDBusMessage();
    args.clear();
    reader.join();
    if (!r.isValid()) {
        fprintf(stderr, "%s\n", qPrintable(r.error().message()));
        return 1;
    }
    const QVariantMap v = r.value();
    const int w = v.value(QStringLiteral("width")).toInt(), h = v.value(QStringLiteral("height")).toInt(), stride = v.value(QStringLiteral("stride")).toInt();
    if (w < 1 || h < 1 || data.size() < qsizetype(stride) * h) {
        fprintf(stderr, "short data\n");
        return 1;
    }
    const QImage img(reinterpret_cast<const uchar *>(data.constData()), w, h, stride, QImage::Format(v.value(QStringLiteral("format")).toInt()));
    return img.save(out, "PNG", 85) ? 0 : 1;
}