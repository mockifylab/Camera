#pragma once

#include <QObject>
#include <QColor>

QT_BEGIN_NAMESPACE
class QDBusInterface;
class QFileSystemWatcher;
QT_END_NAMESPACE

/**
 * ThemeWatcher
 * ------------
 * Single source of truth for the effective appearance of CuteCamera.
 *
 *  1. On Cutefish OS the system theme is published over DBus by the
 *     `org.cutefish.Settings` service (object /Theme, property `isDarkMode`).
 *     We read it once and subscribe to PropertiesChanged so the UI follows the
 *     system live.
 *  2. When DBus is unavailable (standalone install, CI, Wayland session
 *     without the daemon) we fall back to ~/.config/cutefishos/theme.conf and
 *     watch the file with QFileSystemWatcher.
 *  3. A manual override (System / Dark / Light) coming from the in-app
 *     Settings popover always wins over the detected value and is persisted.
 *
 * The class also reports whether the native FishUI QML module is importable so
 * QML can prefer native metrics while still shipping a complete built-in
 * fallback theme engine.
 */
class ThemeWatcher : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool     darkMode        READ darkMode        NOTIFY darkModeChanged)
    Q_PROPERTY(bool     systemDark      READ systemDark      NOTIFY systemDarkChanged)
    Q_PROPERTY(int      overrideMode    READ overrideMode    WRITE setOverrideMode NOTIFY overrideModeChanged)
    Q_PROPERTY(QString  overrideName    READ overrideName    NOTIFY overrideModeChanged)
    Q_PROPERTY(bool     fishUiAvailable READ fishUiAvailable NOTIFY fishUiAvailableChanged)
    Q_PROPERTY(bool     onCutefishOs    READ onCutefishOs    NOTIFY systemDarkChanged)
    Q_PROPERTY(QString  detectedSource  READ detectedSource  NOTIFY systemDarkChanged)

    // ---- user preferences (persisted) -------------------------------------
    Q_PROPERTY(QString  picturesLocation READ picturesLocation WRITE setPicturesLocation NOTIFY picturesLocationChanged)
    Q_PROPERTY(bool     shutterSound     READ shutterSound     WRITE setShutterSound     NOTIFY shutterSoundChanged)
    Q_PROPERTY(QString  videoFormat      READ videoFormat      WRITE setVideoFormat      NOTIFY videoFormatChanged)
    Q_PROPERTY(QStringList videoFormats  READ videoFormats     CONSTANT)
    Q_PROPERTY(QString  appVersion       READ appVersion       CONSTANT)

public:
    enum Override { FollowSystem = 0, ForceDark = 1, ForceLight = 2 };
    Q_ENUM(Override)

    explicit ThemeWatcher(QObject *parent = nullptr);
    ~ThemeWatcher() override;

    bool darkMode() const { return m_dark; }
    bool systemDark() const { return m_systemDark; }
    int  overrideMode() const { return m_override; }
    void setOverrideMode(int mode);
    QString overrideName() const;
    bool fishUiAvailable() const { return m_fishUi; }
    bool onCutefishOs() const { return m_dbus != nullptr; }
    QString detectedSource() const { return m_source; }

    QString picturesLocation() const { return m_picturesPath; }
    void setPicturesLocation(const QString &path);
    bool shutterSound() const { return m_shutterSound; }
    void setShutterSound(bool on);
    QString videoFormat() const { return m_videoFormat; }
    void setVideoFormat(const QString &fmt);
    QStringList videoFormats() const { return {QStringLiteral("mp4"), QStringLiteral("webm"), QStringLiteral("mov")}; }
    QString appVersion() const;

    /** Re-read the system theme (used by the `--theme` CLI override and tests). */
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void setCliThemeOverride(const QString &name); // "" | "dark" | "light"

signals:
    void darkModeChanged();
    void systemDarkChanged();
    void overrideModeChanged();
    void fishUiAvailableChanged();
    void picturesLocationChanged();
    void shutterSoundChanged();
    void videoFormatChanged();

private slots:
    void onPropertiesChanged(const QString &interface,
                             const QVariantMap &changed,
                             const QStringList &invalidated);
    void onThemeFileChanged(const QString &path);

private:
    void detectFishUi();
    void loadSystemTheme();
    void watchConfigFile();
    void applyEffective();
    void persist();
    void restore();

    QDBusInterface *m_dbus = nullptr;
    QFileSystemWatcher *m_watcher = nullptr;

    bool    m_systemDark = true;
    bool    m_dark       = true;
    int     m_override   = FollowSystem;
    bool    m_cliOverride = false;
    QString m_cliTheme;
    bool    m_fishUi     = false;
    QString m_source     = QStringLiteral("default");

    QString m_picturesPath;
    bool    m_shutterSound = true;
    QString m_videoFormat  = QStringLiteral("mp4");
};
