#include "qrprovider.h"

#include <QPainter>
#include <QUrl>
#include <QVector>
#include <cstdint>

namespace {
// Compact pure-C++ QR Code encoder (Versions 1..6, Byte mode, ECC Level L)
// Handles up to 134 bytes (Telegram `tg://login?token=...` URLs are ~50 bytes -> Version 3/4!).
struct QrVer { int ver; int dim; int dataCw; int ecCw; int alignPos; };
static constexpr QrVer kVersions[] = {
    {1, 21, 19,  7,  0},
    {2, 25, 34, 10, 18},
    {3, 29, 55, 15, 22},
    {4, 33, 80, 20, 26},
    {5, 37, 108, 26, 30},
    {6, 41, 136, 18, 34}, // 2 blocks for v6, handled below or capped at v5 (106 bytes)
};

static uint8_t gfMul(uint8_t a, uint8_t b) {
    uint8_t r = 0;
    for (int i = 0; i < 8; ++i) {
        if (b & 1) r ^= a;
        bool hi = (a & 0x80) != 0;
        a <<= 1;
        if (hi) a ^= 0x1D;
        b >>= 1;
    }
    return r;
}

static QVector<uint8_t> rsCompute(const QVector<uint8_t>& data, int ecLen) {
    QVector<uint8_t> gen(ecLen + 1, 0);
    gen[0] = 1;
    uint8_t root = 1;
    for (int i = 0; i < ecLen; ++i) {
        for (int j = i + 1; j >= 1; --j) {
            gen[j] = gen[j - 1] ^ gfMul(gen[j], root);
        }
        gen[0] = gfMul(gen[0], root);
        root = gfMul(root, 2);
    }
    // Reverse so gen[0] is highest degree
    std::reverse(gen.begin(), gen.end());

    QVector<uint8_t> rem(ecLen, 0);
    for (uint8_t b : data) {
        uint8_t factor = b ^ rem[0];
        for (int i = 0; i < ecLen - 1; ++i) rem[i] = rem[i + 1];
        rem[ecLen - 1] = 0;
        for (int i = 0; i < ecLen; ++i) rem[i] ^= gfMul(gen[i + 1], factor);
    }
    return rem;
}

static uint32_t bchFormat(int data5) {
    int d = data5 << 10;
    int g = 0x537;
    for (int i = 14; i >= 10; --i) {
        if (d & (1 << i)) d ^= g << (i - 10);
    }
    return static_cast<uint32_t>(((data5 << 10) | d) ^ 0x5412);
}

static QImage encodeQrMatrix(const QByteArray& raw) {
    // Support up to 106 bytes (Version 1..5, single RS block -> clean & exact)
    int len = qMin(raw.size(), 106);
    int vi = 0;
    while (vi < 4 && (len + 2) > kVersions[vi].dataCw) vi++;
    const auto& v = kVersions[vi];
    int n = v.dim;

    // Bit buffer: mode 0100 (Byte) + 8-bit length + bytes + terminator + pad bytes
    QVector<uint8_t> bits;
    auto pushBits = [&](int val, int count) {
        for (int i = count - 1; i >= 0; --i) bits.push_back((val >> i) & 1);
    };
    pushBits(0b0100, 4);
    pushBits(len, 8);
    for (int i = 0; i < len; ++i) pushBits(static_cast<uint8_t>(raw[i]), 8);
    int maxBits = v.dataCw * 8;
    int term = qMin(4, maxBits - bits.size());
    pushBits(0, term);
    while (bits.size() % 8 != 0) bits.push_back(0);

    QVector<uint8_t> dataCw;
    for (int i = 0; i < bits.size(); i += 8) {
        uint8_t b = 0;
        for (int k = 0; k < 8; ++k) b = static_cast<uint8_t>((b << 1) | bits[i + k]);
        dataCw.push_back(b);
    }
    uint8_t pad[2] = {0xEC, 0x11};
    int pi = 0;
    while (dataCw.size() < v.dataCw) dataCw.push_back(pad[pi++ & 1]);

    QVector<uint8_t> allCw = dataCw;
    allCw.append(rsCompute(dataCw, v.ecCw));

    QVector<int> grid(n * n, -1);     // -1 unset, 0 white, 1 black
    QVector<bool> func(n * n, false);

    auto setF = [&](int r, int c, int val) {
        if (r >= 0 && r < n && c >= 0 && c < n) {
            grid[r * n + c] = val;
            func[r * n + c] = true;
        }
    };

    auto drawFinder = [&](int r0, int c0) {
        for (int dr = -1; dr <= 7; ++dr) {
            for (int dc = -1; dc <= 7; ++dc) {
                int r = r0 + dr, c = c0 + dc;
                if (r < 0 || r >= n || c < 0 || c >= n) continue;
                bool border = (dr == -1 || dr == 7 || dc == -1 || dc == 7);
                bool outer = (dr == 0 || dr == 6 || dc == 0 || dc == 6);
                bool center = (dr >= 2 && dr <= 4 && dc >= 2 && dc <= 4);
                setF(r, c, (!border && (outer || center)) ? 1 : 0);
            }
        }
    };

    drawFinder(0, 0);
    drawFinder(0, n - 7);
    drawFinder(n - 7, 0);

    if (v.alignPos > 0) {
        int ar = v.alignPos, ac = v.alignPos;
        for (int dr = -2; dr <= 2; ++dr) {
            for (int dc = -2; dc <= 2; ++dc) {
                bool on = (qMax(qAbs(dr), qAbs(dc)) != 1);
                setF(ar + dr, ac + dc, on ? 1 : 0);
            }
        }
    }

    for (int i = 8; i < n - 8; ++i) {
        setF(6, i, (i % 2 == 0) ? 1 : 0);
        setF(i, 6, (i % 2 == 0) ? 1 : 0);
    }
    setF(4 * v.ver + 9, 8, 1); // dark module

    // Reserve format areas
    for (int i = 0; i < 9; ++i) {
        if (!func[8 * n + i]) setF(8, i, 0);
        if (!func[i * n + 8]) setF(i, 8, 0);
    }
    for (int i = 0; i < 8; ++i) {
        if (!func[8 * n + (n - 1 - i)]) setF(8, n - 1 - i, 0);
        if (!func[(n - 1 - i) * n + 8]) setF(n - 1 - i, 8, 0);
    }

    // Place data bits in zigzag
    int totalBits = allCw.size() * 8;
    int bitIdx = 0;
    bool up = true;
    for (int col = n - 1; col >= 1; col -= 2) {
        if (col == 6) col--;
        for (int step = 0; step < n; ++step) {
            int row = up ? (n - 1 - step) : step;
            for (int dx = 0; dx < 2; ++dx) {
                int c = col - dx;
                if (func[row * n + c]) continue;
                int bit = 0;
                if (bitIdx < totalBits) {
                    bit = (allCw[bitIdx / 8] >> (7 - (bitIdx % 8))) & 1;
                    bitIdx++;
                }
                // Apply mask 0: (row + c) % 2 == 0
                if ((row + c) % 2 == 0) bit ^= 1;
                grid[row * n + c] = bit;
            }
        }
        up = !up;
    }

    // Format info for ECC L (01) + Mask 0 (000) -> 0b01000
    uint32_t fmt = bchFormat(0b01000);
    for (int i = 0; i <= 5; ++i) setF(8, i, (fmt >> (14 - i)) & 1);
    setF(8, 7, (fmt >> 8) & 1);
    setF(8, 8, (fmt >> 7) & 1);
    setF(7, 8, (fmt >> 6) & 1);
    for (int i = 0; i <= 5; ++i) setF(5 - i, 8, (fmt >> i) & 1);

    for (int i = 0; i < 8; ++i) setF(8, n - 1 - i, (fmt >> i) & 1);
    for (int i = 0; i < 7; ++i) setF(n - 7 + i, 8, (fmt >> (14 - i)) & 1);

    int padMod = 2;
    QImage img(n + padMod * 2, n + padMod * 2, QImage::Format_ARGB32);
    img.fill(Qt::white);
    for (int r = 0; r < n; ++r) {
        for (int c = 0; c < n; ++c) {
            if (grid[r * n + c] == 1) {
                img.setPixelColor(c + padMod, r + padMod, QColor("#141824"));
            }
        }
    }
    return img;
}
} // namespace

QrImageProvider::QrImageProvider() : QQuickImageProvider(QQuickImageProvider::Image) {}

QImage QrImageProvider::renderQr(const QByteArray& data, int targetPx) {
    QImage mat = encodeQrMatrix(data);
    return mat.scaled(targetPx, targetPx, Qt::KeepAspectRatio, Qt::FastTransformation);
}

QImage QrImageProvider::requestImage(const QString& id, QSize* size, const QSize& requestedSize) {
    QByteArray payload = QUrl::fromPercentEncoding(id.toUtf8()).toUtf8();
    int px = requestedSize.width() > 0 ? requestedSize.width() : 280;
    QImage out = renderQr(payload, px);
    if (size) *size = out.size();
    return out;
}
