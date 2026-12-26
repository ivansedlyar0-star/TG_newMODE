#pragma once

#include <QElapsedTimer>
#include <QObject>
#include <QTimer>
#include <QVector>

class PerfMonitor : public QObject {
    Q_OBJECT
    Q_PROPERTY(double rssMb READ rssMb NOTIFY statsUpdated)
    Q_PROPERTY(double fps READ fps NOTIFY statsUpdated)
    Q_PROPERTY(double frameMsP95 READ frameMsP95 NOTIFY statsUpdated)
    Q_PROPERTY(double startupMs READ startupMs CONSTANT)
    Q_PROPERTY(QString rhiBackend READ rhiBackend WRITE setRhiBackend NOTIFY statsUpdated)

public:
    explicit PerfMonitor(qint64 startupMs, QObject* parent = nullptr);

    double rssMb() const { return m_rssMb; }
    double fps() const { return m_fps; }
    double frameMsP95() const { return m_frameMsP95; }
    double startupMs() const { return static_cast<double>(m_startupMs); }
    QString rhiBackend() const { return m_rhiBackend; }
    void setRhiBackend(const QString& b) { m_rhiBackend = b; emit statsUpdated(); }

    void recordFrameSwapped();
    Q_INVOKABLE double currentRssMb() const;
    Q_INVOKABLE QVariantMap snapshot() const;

signals:
    void statsUpdated();

private:
    void sample();

    qint64 m_startupMs = 0;
    double m_rssMb = 0.0;
    double m_fps = 0.0;
    double m_frameMsP95 = 0.0;
    QString m_rhiBackend = "Vulkan/OpenGL";
    QElapsedTimer m_frameTimer;
    QVector<double> m_frameDeltasMs;
    int m_frameCount = 0;
    QElapsedTimer m_windowTimer;
    QTimer m_sampleTimer;
};
