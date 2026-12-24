#include "ThemeWatcher.h"

#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusMessage>
#include <QDir>
#include <QFileInfo>
#include <QFileSystemWatcher>
#include <QGuiApplication>
#include <QSettings>
#include <QStandardPaths>
#include <QStringList>
#include <QSysInfo>
#include <QVariant>
#include <QProcessEnvironment>
#include <QLibraryInfo>

namespace {
constexpr auto kService  = "org.cutefish.Settings";
constexpr auto kPath     = "/Theme";
constexpr auto kProp     = "isDarkMode";

QString configDir()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation)
           + QStringLiteral("/cutefishos");
}

QString themeConfPath()
{
    return configDir() + QStringLiteral("/theme.conf");
}

QString appConfPath()
{
    return configDir() + QStringLiteral("/cutefish-camera.conf");
}

QString defaultPicturesDir()
{
    const QString pics = QStandardPaths::writableLocation(QStandardPaths::PicturesLocation);
    return (pics.isEmpty() ? QDir::homePath() + QStringLiteral("/Pictures") : pics)
           + QStringLiteral("/CuteCamera");
}
} // namespace

ThemeWatcher::ThemeWatcher(QObject *parent)
    : QObject(parent)
    , m_watcher(new QFileSystemWatcher(this))
{
    connect(m_watcher, &QFileSystemWatcher::fileChanged, this, &ThemeWatcher::onThemeFileChanged);
    connect(m_watcher, &QFileSystemWatcher::directoryChanged, this, &ThemeWatcher::onThemeFileChanged);
    detectFishUi();
    restore();
    loadSystemTheme();
    watchConfigFile();
    applyEffective();
}

ThemeWatcher::~ThemeWatcher() = default;

void ThemeWatcher::detectFishUi()
{
    // FishUI ships as a QML module ("import FishUI 1.0"). Look for its qmldir
    // in every known import path without ever loading it - QML decides that.
    QStringList roots;
    roots << QProcessEnvironment::systemEnvironment().value(QStringLiteral("QML_IMPORT_PATH")).split(QLatin1Char(':'), Qt::SkipEmptyParts)
          << QProcessEnvironment::systemEnvironment().value(QStringLiteral("QML2_IMPORT_PATH")).split(QLatin1Char(':'), Qt::SkipEmptyParts)
          << QLibraryInfo::location(QLibraryInfo::Qml2ImportsPath)
          << QStringLiteral("/usr/lib/x86_64-linux-gnu/qt5/qml")
          << QStringLiteral("/usr/lib/qt5/qml")
          << QStringLiteral("/usr/local/lib/qt5/qml");
    roots.removeDuplicates();

    for (const QString &root : std::as_const(roots)) {
        if (root.isEmpty())
            continue;
        if (QFileInfo::exists(root + QStringLiteral("/FishUI/qmldir"))) {
            m_fishUi = true;
            break;
        }
    }
}

void ThemeWatcher::loadSystemTheme()
{
    // ---- 1. DBus (real Cutefish OS session) --------------------------------
    auto *iface = new QDBusInterface(QString::fromLatin1(kService),
                                     QString::fromLatin1(kPath),
                                     QString::fromLatin1("org.freedesktop.DBus.Properties"),
                                     QDBusConnection::sessionBus(), this);
    if (iface && iface->isValid()) {
        m_dbus = iface;
        const QVariant v = iface->property(kProp);
        if (v.isValid()) {
            m_systemDark = v.toBool();
            m_source = QStringLiteral("dbus:org.cutefish.Settings");
        }
        QDBusConnection::sessionBus().connect(QString::fromLatin1(kService),
                                              QString::fromLatin1(kPath),
                                              QStringLiteral("org.freedesktop.DBus.Properties"),
                                              QStringLiteral("PropertiesChanged"),
                                              this, SLOT(onPropertiesChanged(QString,QVariantMap,QStringList)));
        return;
    }
    if (iface)
        iface->deleteLater();

    // ---- 2. ~/.config/cutefishos/theme.conf --------------------------------
    QSettings s(themeConfPath(), QSettings::IniFormat);
    if (s.contains(QStringLiteral("Theme/isDarkMode"))) {
        m_systemDark = s.value(QStringLiteral("Theme/isDarkMode")).toBool();
        m_source = QStringLiteral("file:theme.conf");
        return;
    }
    if (s.contains(QStringLiteral("isDarkMode"))) {
        m_systemDark = s.value(QStringLiteral("isDarkMode")).toBool();
        m_source = QStringLiteral("file:theme.conf");
        return;
    }

    // ---- 3. Generic XDG / KDE hint, then hard default (dark) ---------------
    const QString colorScheme = qEnvironmentVariable("COLORFGBG");
    if (!colorScheme.isEmpty()) {
        const QStringList parts = colorScheme.split(QLatin1Char(';'));
        if (parts.size() == 2)
            m_systemDark = parts.at(1).toInt() >= 7 ? false : true;
        m_source = QStringLiteral("env:COLORFGBG");
        return;
    }
    m_systemDark = true;
    m_source = QStringLiteral("builtin-default");
}

void ThemeWatcher::watchConfigFile()
{
    const QString file = themeConfPath();
    if (QFileInfo::exists(file)) {
        m_watcher->addPath(file);
    } else {
        // Watch the parent directory so the file is picked up as soon as
        // cutefish-settings creates it.
        const QString dir = QFileInfo(file).absolutePath();
        if (QFileInfo::exists(dir))
            m_watcher->addPath(dir);
    }
}

void ThemeWatcher::onThemeFileChanged(const QString &path)
{
    Q_UNUSED(path)
    // The directory watcher fires when the file appears - re-arm and reload.
    watchConfigFile();
    const bool before = m_systemDark;
    loadSystemTheme();
    if (before != m_systemDark) {
        emit systemDarkChanged();
        applyEffective();
    }
}

void ThemeWatcher::onPropertiesChanged(const QString &interface,
                                       const QVariantMap &changed,
                                       const QStringList &invalidated)
{
    Q_UNUSED(invalidated)
    if (interface != QLatin1String("org.freedesktop.DBus.Properties"))
        return;
    if (!changed.contains(QLatin1String(kProp)))
        return;

    const bool before = m_systemDark;
    m_systemDark = changed.value(QLatin1String(kProp)).toBool();
    m_source = QStringLiteral("dbus:org.cutefish.Settings");
    if (before != m_systemDark) {
        emit systemDarkChanged();
        applyEffective();
    }
}

void ThemeWatcher::applyEffective()
{
    bool next;
    if (m_cliOverride)
        next = (m_cliTheme == QLatin1String("dark"));
    else if (m_override == ForceDark)
        next = true;
    else if (m_override == ForceLight)
        next = false;
    else
        next = m_systemDark;

    if (next != m_dark) {
        m_dark = next;
        emit darkModeChanged();
    }
}

void ThemeWatcher::refresh()
{
    const bool before = m_systemDark;
    loadSystemTheme();
    if (before != m_systemDark)
        emit systemDarkChanged();
    applyEffective();
}

void ThemeWatcher::setCliThemeOverride(const QString &name)
{
    const int mode = name.toLower() == QLatin1String("dark")  ? ForceDark
                   : name.toLower() == QLatin1String("light") ? ForceLight
                                                              : FollowSystem;
    m_cliOverride = (mode != FollowSystem);
    m_cliTheme = name.toLower();
    if (mode != FollowSystem && mode != m_override) {
        m_override = mode;
        emit overrideModeChanged();
    }
    applyEffective();
}

QString ThemeWatcher::overrideName() const
{
    switch (m_override) {
    case ForceDark:  return QStringLiteral("Dark");
    case ForceLight: return QStringLiteral("Light");
    default:         return QStringLiteral("System");
    }
}

void ThemeWatcher::setOverrideMode(int mode)
{
    if (mode < FollowSystem || mode > ForceLight || mode == m_override)
        return;
    m_override = mode;
    m_cliOverride = false; // an explicit in-app choice outranks --theme=
    persist();
    emit overrideModeChanged();
    applyEffective();
}

void ThemeWatcher::setPicturesLocation(const QString &path)
{
    const QString clean = QDir::cleanPath(path);
    if (clean.isEmpty() || clean == m_picturesPath)
        return;
    m_picturesPath = clean;
    persist();
    emit picturesLocationChanged();
}

void ThemeWatcher::setShutterSound(bool on)
{
    if (on == m_shutterSound)
        return;
    m_shutterSound = on;
    persist();
    emit shutterSoundChanged();
}

void ThemeWatcher::setVideoFormat(const QString &fmt)
{
    const QString lower = fmt.toLower();
    if (lower.isEmpty() || lower == m_videoFormat)
        return;
    m_videoFormat = lower;
    persist();
    emit videoFormatChanged();
}

QString ThemeWatcher::appVersion() const
{
#ifdef APP_VERSION
    return QStringLiteral(APP_VERSION);
#else
    return QStringLiteral("1.0.0");
#endif
}

void ThemeWatcher::restore()
{
    QSettings s(appConfPath(), QSettings::IniFormat);
    m_override     = s.value(QStringLiteral("General/themeOverride"), FollowSystem).toInt();
    m_picturesPath = s.value(QStringLiteral("General/savePath"), defaultPicturesDir()).toString();
    m_shutterSound = s.value(QStringLiteral("General/shutterSound"), true).toBool();
    m_videoFormat  = s.value(QStringLiteral("General/videoFormat"), QStringLiteral("mp4")).toString();
}

void ThemeWatcher::persist()
{
    QSettings s(appConfPath(), QSettings::IniFormat);
    s.setValue(QStringLiteral("General/themeOverride"), m_override);
    s.setValue(QStringLiteral("General/savePath"), m_picturesPath);
    s.setValue(QStringLiteral("General/shutterSound"), m_shutterSound);
    s.setValue(QStringLiteral("General/videoFormat"), m_videoFormat);
}
