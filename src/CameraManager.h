#pragma once

#include <QObject>
#include <QPointer>
#include <QSize>
#include <QStringList>
#include <QVariantList>
#include <QVector>
#include <QImage>

QT_BEGIN_NAMESPACE
class QCamera;
class QCameraImageCapture;
class QMediaRecorder;
class QTimer;
QT_END_NAMESPACE

class MediaLibrary;
class ThemeWatcher;

/**
 * CameraManager
 * -------------
 * Owns the QtMultimedia capture pipeline and everything derived from it:
 *
 *  - live enumeration of /dev/video* devices through QCameraInfo, including
 *    hot-plug notifications (QCameraInfo::deviceListChanged)
 *  - resolution / frame-rate probing via QCameraImageCapture::searchViewfinderSettings
 *  - still capture, video recording, guided panorama stitching
 *  - post-processing of every saved frame with the same mirror / digital zoom /
 *    colour filter the viewfinder is showing, so what you see is what you get
 *  - the MediaLibrary (favorites, trash, thumbnails, JSON metadata)
 *
 * When no capture device exists the manager switches to a fully functional
 * *simulated* pipeline: a bundled synthetic viewfinder scene drives the same
 * filter / zoom / mirror / panorama / capture code paths. That keeps the whole
 * UI - and the headless CI screenshot tests - exercised without hardware.
 */
class CameraManager : public QObject
{
    Q_OBJECT
    // ---- devices ----------------------------------------------------------
    Q_PROPERTY(QVariantList devices      READ devices      NOTIFY devicesChanged)
    Q_PROPERTY(int          deviceIndex  READ deviceIndex  WRITE setDeviceIndex NOTIFY deviceIndexChanged)
    Q_PROPERTY(QString      deviceName   READ deviceName   NOTIFY deviceIndexChanged)
    Q_PROPERTY(bool         hasCamera    READ hasCamera    NOTIFY devicesChanged)

    // ---- video modes ------------------------------------------------------
    Q_PROPERTY(QVariantList videoModes   READ videoModes   NOTIFY videoModesChanged)
    Q_PROPERTY(int          modeIndex    READ modeIndex    WRITE setModeIndex NOTIFY modeIndexChanged)
    Q_PROPERTY(QString      modeLabel    READ modeLabel    NOTIFY modeIndexChanged)
    Q_PROPERTY(QString      shortLabel   READ shortLabel   NOTIFY modeIndexChanged) // "1080p"
    Q_PROPERTY(int          frameWidth   READ frameWidth   NOTIFY modeIndexChanged)
    Q_PROPERTY(int          frameHeight  READ frameHeight  NOTIFY modeIndexChanged)
    Q_PROPERTY(int          frameRate    READ frameRate    NOTIFY modeIndexChanged)

    // ---- pipeline ---------------------------------------------------------
    Q_PROPERTY(QObject     *camera       READ cameraObject NOTIFY cameraChanged)
    Q_PROPERTY(bool         recording    READ recording    NOTIFY recordingChanged)
    Q_PROPERTY(QString      recordTime   READ recordTime   NOTIFY recordTimeChanged)
    Q_PROPERTY(bool         busy         READ busy         NOTIFY busyChanged)
    Q_PROPERTY(QString      statusText   READ statusText   NOTIFY statusTextChanged)

    // ---- render state mirrored from the viewfinder (drives capture) -------
    Q_PROPERTY(bool         mirrored     READ mirrored     WRITE setMirrored NOTIFY mirroredChanged)
    Q_PROPERTY(double       zoom         READ zoom         WRITE setZoom     NOTIFY zoomChanged)
    Q_PROPERTY(QString      filter       READ filter       WRITE setFilter   NOTIFY filterChanged)

    // ---- panorama ---------------------------------------------------------
    Q_PROPERTY(bool         panoramaActive  READ panoramaActive  NOTIFY panoramaActiveChanged)
    Q_PROPERTY(int          panoramaFrames  READ panoramaFrames  NOTIFY panoramaFramesChanged)
    Q_PROPERTY(int          panoramaTarget  READ panoramaTarget  CONSTANT)

    // ---- misc -------------------------------------------------------------
    Q_PROPERTY(MediaLibrary *library     READ library      CONSTANT)
    Q_PROPERTY(ThemeWatcher *settings    READ settings     CONSTANT)
    Q_PROPERTY(QString      savePath     READ savePath     NOTIFY savePathChanged)
    Q_PROPERTY(QString      lastShot     READ lastShot     NOTIFY lastShotChanged)

public:
    explicit CameraManager(ThemeWatcher *settings, QObject *parent = nullptr);
    ~CameraManager() override;

    QVariantList devices() const;
    int deviceIndex() const { return m_deviceIndex; }
    void setDeviceIndex(int index);
    QString deviceName() const;
    bool hasCamera() const { return m_camera != nullptr; }

    QVariantList videoModes() const;
    int modeIndex() const { return m_modeIndex; }
    void setModeIndex(int index);
    QString modeLabel() const;
    QString shortLabel() const;
    int frameWidth() const;
    int frameHeight() const;
    int frameRate() const;

    QObject *cameraObject() const;
    bool recording() const { return m_recording; }
    QString recordTime() const;
    bool busy() const { return m_busy; }
    QString statusText() const;

    bool mirrored() const { return m_mirrored; }
    void setMirrored(bool on);
    double zoom() const { return m_zoom; }
    void setZoom(double z);
    QString filter() const { return m_filter; }
    void setFilter(const QString &f);

    bool panoramaActive() const { return m_panoramaActive; }
    int panoramaFrames() const { return m_panoramaFrames; }
    int panoramaTarget() const { return 4; }

    MediaLibrary *library() const { return m_library; }
    ThemeWatcher *settings() const { return m_settings; }
    QString savePath() const;
    QString lastShot() const { return m_lastShot; }

    Q_INVOKABLE void refreshDevices();
    Q_INVOKABLE void capturePhoto();          // returns synchronously; result via photoSaved()
    Q_INVOKABLE void startRecording();
    Q_INVOKABLE void stopRecording();
    Q_INVOKABLE void toggleRecording();

    Q_INVOKABLE void beginPanorama();
    Q_INVOKABLE void pushPanoramaFrame();
    Q_INVOKABLE void finishPanorama();
    Q_INVOKABLE void cancelPanorama();

    /// Renders the synthetic scene with the active filter/zoom/mirror applied.
    Q_INVOKABLE QImage simulatedFrame(const QSize &size) const;
    /// "file:///..." url of the bundled fallback scene (empty if unavailable).
    Q_INVOKABLE QString fallbackSceneUrl() const;
    /// Resource url of the bundled shutter click sound.
    Q_INVOKABLE QString shutterSoundUrl() const;
    /// True when a sound server / ALSA node looks reachable, so QML can skip
    /// creating a SoundEffect (and therefore an audio backend) otherwise.
    Q_INVOKABLE bool audioOutputAvailable() const;

signals:
    void devicesChanged();
    void deviceIndexChanged();
    void videoModesChanged();
    void modeIndexChanged();
    void cameraChanged();
    void recordingChanged();
    void recordTimeChanged();
    void busyChanged();
    void statusTextChanged();
    void mirroredChanged();
    void zoomChanged();
    void filterChanged();
    void savePathChanged();
    void lastShotChanged();
    void panoramaActiveChanged();
    void panoramaFramesChanged();
    void photoSaved(const QString &path);
    void videoSaved(const QString &path);
    void panoramaSaved(const QString &path);
    void errorOccurred(const QString &message);

private:
    struct VideoMode { int width; int height; int fps; };
    struct DeviceInfo { QString id; QString description; };

    void buildPipeline();
    void teardownPipeline();
    void probeModes();
    void applyViewfinderSettings();
    QString uniqueFileName(const QString &base, const QString &suffix) const;
    QImage postProcess(const QImage &in) const;
    void setBusy(bool b);
    void setRecording(bool r);
    void simulatePhoto();
    void simulateVideoStop();
    QImage grabCurrentFrame() const;
    void onImageSaved(const QString &path);
    void handleRecorderState(bool started);
    void tickRecordTimer();

    ThemeWatcher *m_settings = nullptr;
    MediaLibrary *m_library = nullptr;

    QVector<DeviceInfo> m_devices;
    int m_deviceIndex = -1;

    QCamera *m_camera = nullptr;
    QCameraImageCapture *m_capture = nullptr;
    QMediaRecorder *m_recorder = nullptr;

    QVector<VideoMode> m_modes;
    int m_modeIndex = 0;

    bool m_recording = false;
    bool m_busy = false;
    bool m_mirrored = false;
    double m_zoom = 1.0;
    QString m_filter = QStringLiteral("Normal");
    qint64 m_recordStart = 0;
    QString m_pendingVideoPath;
    QString m_pendingPosterPath;
    QTimer *m_recordTimer = nullptr;

    bool m_panoramaActive = false;
    int  m_panoramaFrames = 0;
    QVector<QImage> m_panoramaShots;

    QString m_lastShot;
    mutable QString m_fallbackScene;
    mutable QImage m_simSource;
};
