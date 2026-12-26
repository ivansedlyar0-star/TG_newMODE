#include "perfmonitor.h"

#include <QFile>
#include <QTextStream>
#include <QVariantMap>
#include <algorithm>
#include <unistd.h>

PerfMonitor::PerfMonitor(qint64 startupMs, QObject* parent)
    : QObject(parent)
    , m_startupMs(startupMs)
{
    m_rssMb = currentRssMb();
    m_frameTimer.start();
    m_windowTimer.start();
    m_sampleTimer.setInterval(1000);
    connect(&m_sampleTimer, &QTimer::timeout, this, &PerfMonitor::sample);
    m_sampleTimer.start();
}

void PerfMonitor::recordFrameSwapped() {
    qint64 ns = m_frameTimer.nsecsElapsed();
    m_frameTimer.restart();
    double ms = static_cast<double>(ns) / 1e6;
    if (ms > 0.1 && ms < 1000.0) {
        if (m_frameDeltasMs.size() >= 240) m_frameDeltasMs.removeFirst();
        m_frameDeltasMs.push_back(ms);
    }
    m_frameCount++;
}

double PerfMonitor::currentRssMb() const {
    QFile f("/proc/self/statm");
    if (!f.open(QIODevice::ReadOnly)) return 0.0;
    QByteArray line = f.readLine();
    QList<QByteArray> parts = line.split(' ');
    if (parts.size() < 2) return 0.0;
    bool ok = false;
    qint64 rssPages = parts[1].toLongLong(&ok);
    if (!ok) return 0.0;
    long pageSize = sysconf(_SC_PAGESIZE);
    return (static_cast<double>(rssPages) * static_cast<double>(pageSize)) / (1024.0 * 1024.0);
}

void PerfMonitor::sample() {
    m_rssMb = currentRssMb();
    double elapsedSec = static_cast<double>(m_windowTimer.elapsed()) / 1000.0;
    if (elapsedSec > 0.01) {
        m_fps = static_cast<double>(m_frameCount) / elapsedSec;
    }
    m_frameCount = 0;
    m_windowTimer.restart();

    if (!m_frameDeltasMs.isEmpty()) {
        QVector<double> sorted = m_frameDeltasMs;
        std::sort(sorted.begin(), sorted.end());
        int idx = static_cast<int>(sorted.size() * 0.95);
        idx = std::clamp(idx, 0, static_cast<int>(sorted.size()) - 1);
        m_frameMsP95 = sorted[idx];
    }
    emit statsUpdated();
}

QVariantMap PerfMonitor::snapshot() const {
    return {
        {"rss_mb", currentRssMb()},
        {"fps", m_fps},
        {"frame_ms_p95", m_frameMsP95},
        {"startup_ms", static_cast<double>(m_startupMs)},
        {"rhi_backend", m_rhiBackend},
    };
}
