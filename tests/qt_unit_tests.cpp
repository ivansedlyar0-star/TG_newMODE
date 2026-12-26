#include "chatmodel.h"
#include "messagemodel.h"
#include "qrprovider.h"
#include "themeengine.h"

#include <QElapsedTimer>
#include <QTemporaryDir>
#include <QtTest/QtTest>

class RevolverTgTests : public QObject {
    Q_OBJECT
private slots:
    void testThemePresetsAndZeroOpacity() {
        QTemporaryDir tmp;
        ThemeEngine t(tmp.path());
        t.applyPreset("transparent");
        QCOMPARE(t.bubbleInOpacity(), 0.0);
        QCOMPARE(t.bubbleOutOpacity(), 0.0);
        QCOMPARE(t.layoutMode(), QString("classic"));

        t.applyPreset("rei");
        QCOMPARE(t.layoutMode(), QString("revolver"));
        QVERIFY(t.revolverCurve() > 20.0);

        t.setMyCustomBadgeText("баланс: 7.4 gram");
        t.setMyTrackTitle("deftones-sl..");
        t.save();

        ThemeEngine t2(tmp.path());
        QCOMPARE(t2.myCustomBadgeText(), QString("баланс: 7.4 gram"));
        QCOMPARE(t2.myTrackTitle(), QString("deftones-sl.."));
    }

    void testFriendThemeStashRestore() {
        QTemporaryDir tmp;
        ThemeEngine t(tmp.path());
        t.applyPreset("rei");
        QCOMPARE(t.layoutMode(), QString("revolver"));

        t.applyFriendThemeTemporary({{"layoutMode", "classic"}, {"bubbleInOpacity", 0.0}});
        QVERIFY(t.previewingFriendTheme());
        QCOMPARE(t.layoutMode(), QString("classic"));
        QCOMPARE(t.bubbleInOpacity(), 0.0);

        t.restoreOwnTheme();
        QVERIFY(!t.previewingFriendTheme());
        QCOMPARE(t.layoutMode(), QString("revolver"));
        QVERIFY(t.bubbleInOpacity() > 0.2);
    }

    void testThemeExportImportJson() {
        QTemporaryDir tmp;
        ThemeEngine t(tmp.path());
        t.applyPreset("cyber");
        t.setBubbleInOpacity(0.12);
        QString json = t.exportThemeJson();

        ThemeEngine t2(tmp.path());
        t2.applyPreset("sakura");
        QVERIFY(t2.importThemeJson(json));
        QCOMPARE(t2.layoutMode(), QString("revolver"));
        QVERIFY(qAbs(t2.bubbleInOpacity() - 0.12) < 0.001);
    }

    void testChatModel5000ChatsPerformance() {
        ChatModel m;
        QVector<ChatItem> items;
        items.reserve(5000);
        for (int i = 0; i < 5000; ++i) {
            items.push_back({i + 1, i + 1, QString("Chat %1").arg(i), QString("u%1").arg(i),
                             (i % 4 == 0) ? "channel" : "user", "hello", 1700000000 - i,
                             i, i % 5, i, true, i < 3, false, false, i % 10 == 0, "⚡", "", ""});
        }
        QElapsedTimer timer;
        timer.start();
        m.setChats(std::move(items));
        qint64 loadMs = timer.elapsed();
        QCOMPARE(m.totalCount(), 5000);
        QCOMPARE(m.rowCount(), 5000);
        QVERIFY2(loadMs < 200, "Sorting/loading 5,000 chats should take < 200ms");

        timer.restart();
        m.setSearchQuery("Chat 4999");
        qint64 filterMs = timer.elapsed();
        QCOMPARE(m.rowCount(), 1);
        QVERIFY2(filterMs < 50, "Filtering 5,000 chats should take < 50ms");
    }

    void testMessageModelIncrementalUpdates() {
        MessageModel mm;
        mm.setActiveChat(10);
        mm.appendMessage({1, 10, 10, "A", "hi", 100, false, true, 0, "", "", "", "", false, false, 0});
        mm.appendMessage({2, 10, 1, "B", "yo", 101, true, true, 1, "A", "hi", "", "", false, false, 0});
        QCOMPARE(mm.rowCount(), 2);

        mm.editMessage({2, 10, 1, "B", "yo edited", 101, true, true, 1, "A", "hi", "", "", false, true, 0});
        QCOMPARE(mm.data(mm.index(1), MessageModel::TextRole).toString(), QString("yo edited"));

        mm.deleteMessages(10, {1});
        QCOMPARE(mm.rowCount(), 1);
    }

    void testQrEncoderProducesValidMatrix() {
        QImage qr = QrImageProvider::renderQr("tg://login?token=AQIDBAUGBwgJCgsMDQ4PEA", 280);
        QVERIFY(!qr.isNull());
        QCOMPARE(qr.width(), 280);
        QCOMPARE(qr.height(), 280);
        // Ensure both white background and dark modules exist
        bool hasDark = false, hasLight = false;
        for (int y = 0; y < qr.height(); y += 4) {
            for (int x = 0; x < qr.width(); x += 4) {
                int lum = qGray(qr.pixel(x, y));
                if (lum < 80) hasDark = true;
                if (lum > 220) hasLight = true;
            }
        }
        QVERIFY(hasDark && hasLight);
    }
};

QTEST_MAIN(RevolverTgTests)
#include "qt_unit_tests.moc"
