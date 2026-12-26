#pragma once

#include <QQuickImageProvider>
#include <QImage>

// Lightweight built-in QR code image provider (no external qrencode dependency)
// Uses pure ISO/IEC 18004 Byte-mode QR encoding for real Telegram QR login URLs.
class QrImageProvider : public QQuickImageProvider {
public:
    QrImageProvider();
    QImage requestImage(const QString& id, QSize* size, const QSize& requestedSize) override;
    static QImage renderQr(const QByteArray& data, int targetPx = 320);
};
