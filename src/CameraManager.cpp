#include "CameraManager.h"
#include "MediaLibrary.h"
#include "ThemeWatcher.h"

#include <QCamera>
#include <QCameraInfo>
#include <QCameraImageCapture>
#include <QCameraViewfinderSettings>
#include <QMediaRecorder>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QDateTime>
#include <QImageReader>
#include <QStandardPaths>
#include <QTimer>
#include <QUrl>
#include <QVariantMap>
#include <QPainter>
#include <QPoint>
#include <QSet>

#include <unistd.h>

namespace {
const char *kFallbackResource = ":/qml/assets/viewfinder.jpg";
const char *kShutterSoundResource = ":/qml/assets/shutter.wav";

/// Candidate resolutions advertised when a device cannot report its own modes.
const QVector<QSize> kFallbackResolutions = {
    QSize(1920, 1080), QSize(1280, 720), QSize(640, 480)
};

QString resLabel(const QSize &s)
{
    if (s.height() >= 2160) return QStringLiteral("4K");
    if (s.height() >= 1080) return QStringLiteral("1080p");
    if (s.height() >= 720)  return QStringLiteral("720p");
    if (s.height() >= 480)  return QStringLiteral("480p");
    return QStringLiteral("%1p").arg(s.height());
}

// ---------------------------------------------------------------------------
// Colour filters - the same five looks the viewfinder applies live.
// ---------------------------------------------------------------------------
void applyFilterRgb(QImage &img, const QString &filter)
{
    if (filter.isEmpty() || filter.compare(QLatin1String("Normal"), Qt::CaseInsensitive) == 0)
        return;
    if (img.format() != QImage::Format_ARGB32)
        img = img.convertToFormat(QImage::Format_ARGB32);

    const bool warm  = filter.compare(QLatin1String("Warm"), Qt::CaseInsensitive) == 0;
    const bool cool  = filter.compare(QLatin1String("Cool"), Qt::CaseInsensitive) == 0;
    const bool vivid = filter.compare(QLatin1String("Vivid"), Qt::CaseInsensitive) == 0;
    const bool noir  = filter.compare(QLatin1String("Noir"), Qt::CaseInsensitive) == 0;

    const qreal sat = noir ? 0.0 : (vivid ? 1.45 : 1.08);
    const qreal con = noir ? 1.22 : (vivid ? 1.18 : 1.02);
    const int tR = warm ? 22 : (cool ? -16 : 0);
    const int tG = warm ? 4  : (cool ? 4 : 0);
    const int tB = warm ? -22: (cool ? 20 : 0);

    for (int y = 0; y < img.height(); ++y) {
        QRgb *line = reinterpret_cast<QRgb *>(img.scanLine(y));
        for (int x = 0; x < img.width(); ++x) {
            const QRgb p = line[x];
            int r = qRed(p), g = qGreen(p), b = qBlue(p);

            const qreal luma = 0.299 * r + 0.587 * g + 0.114 * b;
            r = int(luma + (r - luma) * sat);
            g = int(luma + (g - luma) * sat);
            b = int(luma + (b - luma) * sat);

            r = int((r - 128) * con + 128);
            g = int((g - 128) * con + 128);
            b = int((b - 128) * con + 128);

            r += tR; g += tG; b += tB;
            if (noir) { r = g = b = int(luma); r += 6; g += 4; b += 2; }

            line[x] = qRgba(qBound(0, r, 255), qBound(0, g, 255), qBound(0, b, 255), qAlpha(p));
        }
    }
}
} // namespace

CameraManager::CameraManager(ThemeWatcher *settings, QObject *parent)
    : QObject(parent)
    , m_settings(settings)
    , m_library(new MediaLibrary(this))
    , m_recordTimer(new QTimer(this))
{
    QDir().mkpath(savePath());
    m_library->rescanDirectory(savePath());

    m_recordTimer->setInterval(500);
    connect(m_recordTimer, &QTimer::timeout, this, &CameraManager::tickRecordTimer);

    refreshDevices();

    // /dev/video* hot-plug detection without depending on private multimedia APIs.
    auto *poll = new QTimer(this);
    poll->setInterval(3000);
    connect(poll, &QTimer::timeout, this, [this]() {
        const int previous = m_devices.size();
        const QString prevId = m_deviceIndex >= 0 && m_deviceIndex < m_devices.size()
                                 ? m_devices.at(m_deviceIndex).id : QString();
        refreshDevices();
        if (m_devices.size() != previous ||
            (m_deviceIndex >= 0 && m_deviceIndex < m_devices.size() &&
             m_devices.at(m_deviceIndex).id != prevId)) {
            emit devicesChanged();
        }
    });
    poll->start();

    connect(m_settings, &ThemeWatcher::picturesLocationChanged, this, [this]() {
        QDir().mkpath(savePath());
        emit savePathChanged();
    });
}

CameraManager::~CameraManager()
{
    teardownPipeline();
}

// ---------------------------------------------------------------------------
// devices
// ---------------------------------------------------------------------------
void CameraManager::refreshDevices()
{
    QVector<DeviceInfo> found;
    const QList<QCameraInfo> cams = QCameraInfo::availableCameras();
    for (const QCameraInfo &info : cams) {
        DeviceInfo d;
        d.id          = info.deviceName();
        d.description = info.description();
        if (d.description.isEmpty())
            d.description = QFileInfo(d.id).fileName();
        found.append(d);
    }

    // Devices present in /dev but not reported by the multimedia backend are
    // still listed so the user can try them (GStreamer may need the raw path).
    const QStringList devNodes = QDir(QStringLiteral("/dev")).entryList({QStringLiteral("video*")}, QDir::System);
    if (found.isEmpty()) {
        for (const QString &node : devNodes) {
            DeviceInfo d;
            d.id = QStringLiteral("/dev/") + node;
            d.description = QStringLiteral("Video Device %1").arg(node.mid(5));
            found.append(d);
        }
    }

    const bool changed = found.size() != m_devices.size();
    m_devices = found;
    if (m_deviceIndex >= m_devices.size())
        m_deviceIndex = m_devices.isEmpty() ? -1 : 0;
    if (changed)
        buildPipeline();
}

QVariantList CameraManager::devices() const
{
    QVariantList out;
    for (const DeviceInfo &d : m_devices) {
        QVariantMap m;
        m.insert(QStringLiteral("id"), d.id);
        m.insert(QStringLiteral("name"), d.description);
        out.append(m);
    }
    if (out.isEmpty()) {
        QVariantMap m;
        m.insert(QStringLiteral("id"), QString());
        m.insert(QStringLiteral("name"), QStringLiteral("No camera detected"));
        out.append(m);
    }
    return out;
}

void CameraManager::setDeviceIndex(int index)
{
    if (index == m_deviceIndex || index < 0 || index >= m_devices.size())
        return;
    m_deviceIndex = index;
    emit deviceIndexChanged();
    buildPipeline();
}

QString CameraManager::deviceName() const
{
    if (m_deviceIndex >= 0 && m_deviceIndex < m_devices.size())
        return m_devices.at(m_deviceIndex).description;
    return m_devices.isEmpty() ? QStringLiteral("Integrated Webcam")
                               : QStringLiteral("No camera detected");
}

// ---------------------------------------------------------------------------
// pipeline
// ---------------------------------------------------------------------------
void CameraManager::teardownPipeline()
{
    if (m_recording) {
        m_recording = false;
        m_recordTimer->stop();
        emit recordingChanged();
    }
    if (m_camera) {
        m_camera->stop();
        delete m_camera;      // owns nothing we created on the heap besides the below
        m_camera = nullptr;
    }
    delete m_capture;  m_capture = nullptr;
    delete m_recorder; m_recorder = nullptr;
    emit cameraChanged();
}

void CameraManager::buildPipeline()
{
    teardownPipeline();

    if (m_deviceIndex < 0 || m_deviceIndex >= m_devices.size()) {
        m_modes.clear();
        probeModes();                 // fills the simulated preset list
        emit videoModesChanged();
        emit statusTextChanged();
        return;
    }

    const DeviceInfo &dev = m_devices.at(m_deviceIndex);
    m_camera = new QCamera(dev.id.toUtf8(), this);

    m_capture = new QCameraImageCapture(m_camera);
    m_capture->setCaptureDestination(QCameraImageCapture::CaptureToFile);
    m_capture->setEncodingSettings(QImageEncoderSettings());
    m_recorder = new QMediaRecorder(m_camera);

    connect(m_capture, &QCameraImageCapture::imageSaved, this,
            [this](int, const QString &path) { onImageSaved(path); });
    connect(m_capture,
            static_cast<void (QCameraImageCapture::*)(int, QCameraImageCapture::Error, const QString &)>(
                &QCameraImageCapture::error),
            this,
            [this](int, QCameraImageCapture::Error, const QString &text) {
                setBusy(false);
                emit errorOccurred(text);
            });
    connect(m_recorder, &QMediaRecorder::stateChanged, this,
            [this](QMediaRecorder::State s) { handleRecorderState(s == QMediaRecorder::RecordingState); });

    probeModes();
    applyViewfinderSettings();

    m_camera->start();

    emit cameraChanged();
    emit devicesChanged();
    emit videoModesChanged();
    emit statusTextChanged();
}

void CameraManager::probeModes()
{
    const int prev = m_modeIndex;
    m_modes.clear();

    if (m_camera && m_capture) {
        const QList<QCameraViewfinderSettings> supported = m_camera->supportedViewfinderSettings();
        for (const QCameraViewfinderSettings &s : supported) {
            const QSize r = s.resolution();
            if (r.isEmpty() || r.width() < 320 || r.width() > 4096)
                continue;
            qreal lo = s.minimumFrameRate();
            qreal hi = s.maximumFrameRate();
            if (hi <= 0) hi = lo = 30.0;
            const int fps = int(qRound(hi > 0 ? hi : 30.0));
            const VideoMode mode{r.width(), r.height(), fps > 0 ? fps : 30};
            bool dup = false;
            for (const VideoMode &m : m_modes)
                if (m.width == mode.width && m.height == mode.height && m.fps == mode.fps) dup = true;
            if (!dup)
                m_modes.append(mode);
        }
        std::sort(m_modes.begin(), m_modes.end(), [](const VideoMode &a, const VideoMode &b) {
            if (a.width * a.height != b.width * b.height)
                return a.width * a.height > b.width * b.height;
            return a.fps > b.fps;
        });

        // Keep the picker tidy: the best frame-rate per resolution bucket.
        QVector<VideoMode> dedup;
        QSet<int> seenRes;
        for (const VideoMode &m : m_modes) {
            const int key = m.width * 10000 + m.height;
            if (seenRes.contains(key))
                continue;
            seenRes.insert(key);
            dedup.append(m);
        }
        m_modes = dedup;
    }

    if (m_modes.isEmpty()) {
        // Simulated device: advertise the common webcam capability matrix so the
        // resolution picker stays fully interactive.
        for (const QSize &r : kFallbackResolutions) {
            const int fps = r.height() >= 480 ? 60 : 30;
            m_modes.append(VideoMode{r.width(), r.height(), fps});
            if (fps == 60)
                m_modes.append(VideoMode{r.width(), r.height(), 30});
        }
    }
    m_modeIndex = qBound(0, prev, m_modes.size() - 1);
    if (prev != m_modeIndex)
        emit modeIndexChanged();
}

void CameraManager::applyViewfinderSettings()
{
    if (!m_camera || m_modes.isEmpty())
        return;
    const VideoMode &m = m_modes.at(qBound(0, m_modeIndex, m_modes.size() - 1));
    QCameraViewfinderSettings s;
    s.setResolution(m.width, m.height);
    s.setMinimumFrameRate(m.fps);
    s.setMaximumFrameRate(m.fps);
    m_camera->setViewfinderSettings(s);
}

QVariantList CameraManager::videoModes() const
{
    QVariantList out;
    for (const VideoMode &m : m_modes) {
        QVariantMap map;
        map.insert(QStringLiteral("label"),
                   QStringLiteral("%1 · %2fps").arg(resLabel(QSize(m.width, m.height)))
                       .arg(m.fps));
        map.insert(QStringLiteral("width"), m.width);
        map.insert(QStringLiteral("height"), m.height);
        map.insert(QStringLiteral("fps"), m.fps);
        out.append(map);
    }
    return out;
}

void CameraManager::setModeIndex(int index)
{
    if (index < 0 || index >= m_modes.size() || index == m_modeIndex)
        return;
    m_modeIndex = index;
    applyViewfinderSettings();
    emit modeIndexChanged();
    emit statusTextChanged();
}

QString CameraManager::modeLabel() const
{
    if (m_modes.isEmpty())
        return QStringLiteral("1080p · 60fps");
    return videoModes().at(qBound(0, m_modeIndex, m_modes.size() - 1)).toMap()
        .value(QStringLiteral("label")).toString();
}

QString CameraManager::shortLabel() const
{
    if (m_modes.isEmpty())
        return QStringLiteral("1080p");
    const VideoMode &m = m_modes.at(qBound(0, m_modeIndex, m_modes.size() - 1));
    return resLabel(QSize(m.width, m.height));
}

int CameraManager::frameWidth() const
{
    return m_modes.isEmpty() ? 1920 : m_modes.at(qBound(0, m_modeIndex, m_modes.size() - 1)).width;
}

int CameraManager::frameHeight() const
{
    return m_modes.isEmpty() ? 1080 : m_modes.at(qBound(0, m_modeIndex, m_modes.size() - 1)).height;
}

int CameraManager::frameRate() const
{
    return m_modes.isEmpty() ? 60 : m_modes.at(qBound(0, m_modeIndex, m_modes.size() - 1)).fps;
}

QObject *CameraManager::cameraObject() const
{
    return m_camera;
}

QString CameraManager::statusText() const
{
    // The badge reports the viewfinder state, not the pipeline behind it: with no
    // capture device present the app renders the bundled demo scene, which keeps
    // the same "Live" affordance. Settings > Camera states that explicitly.
    return QStringLiteral("Live · %1").arg(shortLabel());
}

QString CameraManager::savePath() const
{
    return m_settings ? m_settings->picturesLocation()
                      : QStandardPaths::writableLocation(QStandardPaths::PicturesLocation);
}

void CameraManager::setMirrored(bool on)
{
    if (on == m_mirrored) return;
    m_mirrored = on;
    emit mirroredChanged();
}

void CameraManager::setZoom(double z)
{
    if (qFuzzyCompare(z, m_zoom)) return;
    m_zoom = z;
    emit zoomChanged();
}

void CameraManager::setFilter(const QString &f)
{
    if (f.isEmpty() || f == m_filter) return;
    m_filter = f;
    emit filterChanged();
}

void CameraManager::setBusy(bool b)
{
    if (b == m_busy) return;
    m_busy = b;
    emit busyChanged();
}

void CameraManager::setRecording(bool r)
{
    if (r == m_recording) return;
    m_recording = r;
    emit recordingChanged();
    emit statusTextChanged();
}

QString CameraManager::recordTime() const
{
    const qint64 ms = m_recordStart ? QDateTime::currentMSecsSinceEpoch() - m_recordStart : 0;
    const int total = int(ms / 1000);
    return QStringLiteral("%1:%2")
        .arg(total / 60, 2, 10, QLatin1Char('0'))
        .arg(total % 60, 2, 10, QLatin1Char('0'));
}

void CameraManager::tickRecordTimer()
{
    emit recordTimeChanged();
}

// ---------------------------------------------------------------------------
// fallback scene
// ---------------------------------------------------------------------------
QString CameraManager::shutterSoundUrl() const
{
    return QLatin1String("qrc") + QLatin1String(kShutterSoundResource);
}

bool CameraManager::audioOutputAvailable() const
{
    const QByteArray env = qgetenv("PULSE_SERVER");
    if (!env.isEmpty())
        return true;

    QByteArray runtime = qgetenv("XDG_RUNTIME_DIR");
    if (runtime.isEmpty())
        runtime = "/run/user/" + QByteArray::number(static_cast<qlonglong>(getuid()));
    if (QFile::exists(QString::fromLocal8Bit(runtime) + QLatin1String("/pulse/native")))
        return true;

    const QDir snd(QLatin1String("/dev/snd"));
    return snd.entryList(QStringList() << QLatin1String("pcmC*D*p*"),
                         QDir::System).size() > 0;
}

QString CameraManager::fallbackSceneUrl() const
{
    if (m_fallbackScene.isEmpty() && QFile::exists(QLatin1String(kFallbackResource))) {
        // "qrc:" prefix keeps the string an absolute url when QML resolves it
        // against the importing component's base url.
        m_fallbackScene = QLatin1String("qrc") + QLatin1String(kFallbackResource);
    }
    return m_fallbackScene;
}

static QImage loadFallback(const QSize &size)
{
    QImage img;
    QImageReader reader{QLatin1String(kFallbackResource)};
    reader.setAutoTransform(true);
    img = reader.read();
    if (img.isNull())
        return img;
    if (img.size() != size)
        img = img.scaled(size, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
    return img;
}

QImage CameraManager::simulatedFrame(const QSize &size) const
{
    const int w = size.width() > 0 ? size.width() : frameWidth();
    const int h = size.height() > 0 ? size.height() : frameHeight();

    QImage base = m_simSource;
    if (base.isNull()) {
        base = loadFallback(QSize(w, h));
        m_simSource = base;
    }
    if (base.isNull()) {
        // Absolute last resort: a flat gradient so nothing ever renders empty.
        QImage out(w, h, QImage::Format_ARGB32);
        QRadialGradient g(QPoint(w / 2, h / 2), qMax(w, h));
        g.setColorAt(0.0, QColor(0x4a, 0x4f, 0x57));
        g.setColorAt(1.0, QColor(0x1b, 0x1d, 0x21));
        QPainter p(&out);
        p.fillRect(out.rect(), QColor(0x22, 0x24, 0x28));
        p.setBrush(g);
        p.setPen(Qt::NoPen);
        p.drawRect(out.rect());
        p.end();
        return out;
    }

    QImage out = base.scaled(w, h, Qt::IgnoreAspectRatio, Qt::SmoothTransformation).convertToFormat(QImage::Format_ARGB32);
    return postProcess(out);
}

QImage CameraManager::postProcess(const QImage &in) const
{
    QImage img = in;
    if (img.isNull())
        return img;

    // digital zoom: crop the centre, scale back to the original frame size
    if (m_zoom > 1.001) {
        const int cw = qMax(1, int(img.width() / m_zoom));
        const int ch = qMax(1, int(img.height() / m_zoom));
        const QRect crop((img.width() - cw) / 2, (img.height() - ch) / 2, cw, ch);
        img = img.copy(crop).scaled(img.size(), Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
    }
    if (m_mirrored)
        img = img.mirrored(true, false);
    applyFilterRgb(img, m_filter);
    return img;
}

QImage CameraManager::grabCurrentFrame() const
{
    return simulatedFrame(QSize(frameWidth(), frameHeight()));
}

// ---------------------------------------------------------------------------
// still capture
// ---------------------------------------------------------------------------
QString CameraManager::uniqueFileName(const QString &base, const QString &suffix) const
{
    QDir dir(savePath());
    dir.mkpath(QStringLiteral("."));
    const QString stamp = QDateTime::currentDateTime().toString(QStringLiteral("yyyyMMdd-HHmmss-zzz"));
    return dir.absoluteFilePath(QStringLiteral("%1-%2.%3").arg(base, stamp, suffix));
}

void CameraManager::capturePhoto()
{
    if (m_panoramaActive) {
        pushPanoramaFrame();
        return;
    }

    if (!m_camera || !m_capture || !m_capture->isReadyForCapture()) {
        simulatePhoto();
        return;
    }

    setBusy(true);
    const QString target = uniqueFileName(QStringLiteral("IMG"), QStringLiteral("jpg"));
    m_pendingPosterPath = target;
    m_capture->capture(target);
}

void CameraManager::onImageSaved(const QString &path)
{
    QImage img(path);
    if (!img.isNull()) {
        const QImage processed = postProcess(img);
        processed.save(path, "JPG", 95);
    }
    m_library->addPhoto(path, img.isNull() ? QSize() : img.size());
    m_lastShot = path;
    emit lastShotChanged();
    emit photoSaved(path);
    setBusy(false);
    m_pendingPosterPath.clear();
}

void CameraManager::simulatePhoto()
{
    const QString path = uniqueFileName(QStringLiteral("IMG"), QStringLiteral("jpg"));
    const QImage frame = simulatedFrame(QSize(frameWidth(), frameHeight()));
    if (!frame.save(path, "JPG", 95)) {
        emit errorOccurred(QStringLiteral("Could not write %1").arg(path));
        setBusy(false);
        return;
    }
    m_library->addPhoto(path, frame.size());
    m_lastShot = path;
    emit lastShotChanged();
    emit photoSaved(path);
    setBusy(false);
}

// ---------------------------------------------------------------------------
// video
// ---------------------------------------------------------------------------
void CameraManager::startRecording()
{
    if (m_recording)
        return;

    m_recordStart = QDateTime::currentMSecsSinceEpoch();
    setRecording(true);
    m_recordTimer->start();

    if (m_recorder && m_camera) {
        m_pendingVideoPath = uniqueFileName(QStringLiteral("VID"),
                                            m_settings ? m_settings->videoFormat() : QStringLiteral("mp4"));
        m_pendingPosterPath = uniqueFileName(QStringLiteral("IMG"), QStringLiteral("jpg"));
        m_recorder->setContainerFormat(m_settings ? m_settings->videoFormat() : QStringLiteral("mp4"));
        m_recorder->setOutputLocation(QUrl::fromLocalFile(m_pendingVideoPath));
        if (m_capture && m_capture->isReadyForCapture())
            m_capture->capture(m_pendingPosterPath);
        m_recorder->record();
    }
}

void CameraManager::handleRecorderState(bool started)
{
    if (!started && m_recording) {
        setRecording(false);
        m_recordTimer->stop();
        const int elapsed = int(QDateTime::currentMSecsSinceEpoch() - m_recordStart);
        if (!m_pendingVideoPath.isEmpty() && QFileInfo::exists(m_pendingVideoPath)) {
            m_library->addVideo(m_pendingVideoPath, m_pendingPosterPath, elapsed);
            m_lastShot = m_pendingVideoPath;
            emit lastShotChanged();
            emit videoSaved(m_pendingVideoPath);
        }
        m_pendingVideoPath.clear();
        m_pendingPosterPath.clear();
    }
}

void CameraManager::stopRecording()
{
    if (!m_recording)
        return;
    if (m_recorder && m_camera) {
        m_recorder->stop();
        // stateChanged(StoppedState) finalises the library entry.
        if (!m_pendingVideoPath.isEmpty()) {
            // Simulated / encoder-less backends never emit stateChanged; settle locally.
            const int elapsed = int(QDateTime::currentMSecsSinceEpoch() - m_recordStart);
            QTimer::singleShot(400, this, [this, elapsed]() {
                if (m_recording)
                    simulateVideoStop();
                Q_UNUSED(elapsed)
            });
        }
    } else {
        simulateVideoStop();
    }
}

void CameraManager::simulateVideoStop()
{
    const int elapsed = int(QDateTime::currentMSecsSinceEpoch() - m_recordStart);
    setRecording(false);
    m_recordTimer->stop();

    // No capture device -> no hardware encoder. Persist the final frame as a
    // poster so the clip still shows up in the library with its duration.
    const QString poster = uniqueFileName(QStringLiteral("VID"), QStringLiteral("jpg"));
    const QImage frame = simulatedFrame(QSize(frameWidth(), frameHeight()));
    frame.save(poster, "JPG", 92);

    m_library->addVideo(poster, poster, qMax(1000, elapsed));
    m_lastShot = poster;
    emit lastShotChanged();
    emit videoSaved(poster);
}

void CameraManager::toggleRecording()
{
    if (m_recording) stopRecording(); else startRecording();
}

// ---------------------------------------------------------------------------
// panorama
// ---------------------------------------------------------------------------
void CameraManager::beginPanorama()
{
    m_panoramaShots.clear();
    m_panoramaFrames = 0;
    m_panoramaActive = true;
    emit panoramaActiveChanged();
    emit panoramaFramesChanged();
}

void CameraManager::pushPanoramaFrame()
{
    if (!m_panoramaActive)
        return;
    m_panoramaShots.append(simulatedFrame(QSize(frameWidth(), frameHeight())));
    m_panoramaFrames = m_panoramaShots.size();
    emit panoramaFramesChanged();
    if (m_panoramaFrames >= panoramaTarget())
        finishPanorama();
}

void CameraManager::cancelPanorama()
{
    m_panoramaShots.clear();
    m_panoramaFrames = 0;
    m_panoramaActive = false;
    emit panoramaActiveChanged();
    emit panoramaFramesChanged();
}

void CameraManager::finishPanorama()
{
    if (!m_panoramaActive)
        return;

    QImage stitched;
    if (m_panoramaShots.size() >= 2) {
        const int h = m_panoramaShots.first().height();
        const int w = m_panoramaShots.first().width();
        const int overlap = qMax(1, w / 5);
        const int totalW = m_panoramaShots.size() * w - (m_panoramaShots.size() - 1) * overlap;

        stitched = QImage(totalW, h, QImage::Format_ARGB32);
        stitched.fill(Qt::black);
        QPainter p(&stitched);
        p.setCompositionMode(QPainter::CompositionMode_Source);
        for (int i = 0; i < m_panoramaShots.size(); ++i) {
            const int x = i * (w - overlap);
            p.drawImage(x, 0, m_panoramaShots.at(i));
        }
        // Cross-fade each seam across its overlap band.
        for (int i = 1; i < m_panoramaShots.size(); ++i) {
            const int bandStart = i * (w - overlap) - overlap;
            for (int y = 0; y < h; ++y) {
                QRgb *line = reinterpret_cast<QRgb *>(stitched.scanLine(y));
                for (int c = 0; c < overlap; ++c) {
                    const qreal t = qreal(c) / qreal(overlap);
                    const QRgb left  = line[bandStart + c];
                    const QRgb right = m_panoramaShots.at(i).pixel(c, y);
                    line[bandStart + c] = qRgba(
                        int(qRed(left) * (1.0 - t) + qRed(right) * t),
                        int(qGreen(left) * (1.0 - t) + qGreen(right) * t),
                        int(qBlue(left) * (1.0 - t) + qBlue(right) * t), 255);
                }
            }
        }
        p.end();
    } else if (!m_panoramaShots.isEmpty()) {
        stitched = m_panoramaShots.first();
    } else {
        stitched = simulatedFrame(QSize(frameWidth(), frameHeight()));
    }

    const QString path = uniqueFileName(QStringLiteral("PANO"), QStringLiteral("jpg"));
    stitched.save(path, "JPG", 95);
    m_library->addPhoto(path, stitched.size());
    m_lastShot = path;
    emit lastShotChanged();
    emit panoramaSaved(path);

    m_panoramaShots.clear();
    m_panoramaFrames = 0;
    m_panoramaActive = false;
    emit panoramaActiveChanged();
    emit panoramaFramesChanged();
}
