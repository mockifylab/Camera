#include "CameraManager.h"
#include "MediaLibrary.h"
#include "ThemeWatcher.h"
#include "X11WindowHelper.h"

#include <QCommandLineParser>
#include <QDebug>
#include <QDir>
#include <QFileInfo>
#include <QImage>
#include <QPainter>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QSurfaceFormat>
#include <QTimer>
#include <QVariantMap>
#include <QtQml>

namespace {

/// Grabs the fully rendered window (including its alpha channel) and quits.
/// Used by the automated visual verification pass under xvfb.
void grabAndQuit(QQuickWindow *window, const QString &target, const QString &matte)
{
    if (!window)
        return;
    QImage shot = window->grabWindow();
    if (shot.isNull()) {
        qWarning("CuteCamera: window grab failed");
        QGuiApplication::quit();
        return;
    }
    if (!matte.isEmpty()) {
        QImage flat(shot.size(), QImage::Format_ARGB32);
        flat.fill(QColor(matte));
        QPainter p(&flat);
        p.drawImage(0, 0, shot);
        p.end();
        shot = flat;
    }
    QDir().mkpath(QFileInfo(target).absolutePath());
    if (shot.save(target))
        qInfo("CuteCamera: wrote %s (%dx%d)", qPrintable(target), shot.width(), shot.height());
    else
        qWarning("CuteCamera: could not write %s", qPrintable(target));
    QGuiApplication::quit();
}

} // namespace

int main(int argc, char *argv[])
{
    // The app draws 100% of its own chrome, so force a deterministic control
    // style instead of inheriting the platform theme's metrics.
    // LCD subpixel filtering produces coloured fringes once the scene is
    // composited through the rounded-corner FBO layer; grayscale AA matches the
    // design export.
    qputenv("QT_LCD_TEXT", "0");

    // QStandardPaths warns (and falls back to /tmp) when the runtime dir is
    // missing, e.g. in a bare X session. Create it quietly.
    if (qEnvironmentVariableIsEmpty("XDG_RUNTIME_DIR")) {
        QString user = QString::fromUtf8(qgetenv("USER"));
        if (user.isEmpty())
            user = QStringLiteral("default");
        const QString runtime = QDir::tempPath() + QStringLiteral("/cutefish-camera-runtime-") + user;
        if (QDir().mkpath(runtime)) {
            QFile::setPermissions(runtime, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
            qputenv("XDG_RUNTIME_DIR", runtime.toUtf8());
        }
    }
    qputenv("QT_QUICK_CONTROLS_STYLE", "Default");
    qputenv("QT_QUICK_CONTROLS_FALLBACK_STYLE", "Default");

#if QT_VERSION >= QT_VERSION_CHECK(5, 10, 0)
    QCoreApplication::setAttribute(Qt::AA_EnableHighDpiScaling);
    QCoreApplication::setAttribute(Qt::AA_UseHighDpiPixmaps);
#endif

    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("cutefish-camera"));
    app.setApplicationDisplayName(QStringLiteral("Camera"));
    app.setOrganizationName(QStringLiteral("cutefish"));
    app.setOrganizationDomain(QStringLiteral("cutefishos.com"));
    app.setApplicationVersion(QStringLiteral(APP_VERSION));
    app.setWindowIcon(QIcon(QStringLiteral(":/qml/assets/app-icon.svg")));

    QCommandLineParser parser;
    parser.setApplicationDescription(
        QStringLiteral("CuteCamera - camera and media capture for Cutefish OS"));
    parser.addHelpOption();
    parser.addVersionOption();

    const QCommandLineOption themeOpt(QStringList{QStringLiteral("theme")},
        QStringLiteral("Force the appearance: dark | light (default: follow system)."),
        QStringLiteral("name"));
    const QCommandLineOption shotOpt(QStringList{QStringLiteral("screenshot")},
        QStringLiteral("Capture the window to <path> and exit."),
        QStringLiteral("path"));
    const QCommandLineOption shotDelayOpt(QStringList{QStringLiteral("screenshot-delay")},
        QStringLiteral("Delay before --screenshot, in ms (default 1200)."),
        QStringLiteral("ms"), QStringLiteral("1200"));
    const QCommandLineOption matteOpt(QStringList{QStringLiteral("matte")},
        QStringLiteral("Paint the window backdrop <color> behind the rounded corners."),
        QStringLiteral("color"));
    const QCommandLineOption viewOpt(QStringList{QStringLiteral("view")},
        QStringLiteral("Open on a specific pane: photo|video|portrait|panorama|"
                       "library|favorites|trash."),
        QStringLiteral("name"));
    const QCommandLineOption exitOpt(QStringList{QStringLiteral("exit-after")},
        QStringLiteral("Quit automatically after <ms>."),
        QStringLiteral("ms"));
    const QCommandLineOption noX11Opt(QStringList{QStringLiteral("no-x11-shadow")},
        QStringLiteral("Skip the _KDE_NET_WM_SHADOW hint."));
    const QCommandLineOption saveOpt(QStringList{QStringLiteral("save-path")},
        QStringLiteral("Override the capture directory."),
        QStringLiteral("path"));

    parser.addOptions({themeOpt, shotOpt, shotDelayOpt, matteOpt, viewOpt, exitOpt, noX11Opt, saveOpt});
    parser.process(app);

    // An 8-bit alpha buffer is required for true 14px rounded window corners.
    QSurfaceFormat fmt = QSurfaceFormat::defaultFormat();
    fmt.setAlphaBufferSize(8);
    QSurfaceFormat::setDefaultFormat(fmt);

    ThemeWatcher theme;
    if (parser.isSet(themeOpt))
        theme.setCliThemeOverride(parser.value(themeOpt));
    if (parser.isSet(saveOpt))
        theme.setPicturesLocation(parser.value(saveOpt));

    CameraManager camera(&theme);

    qmlRegisterUncreatableType<ThemeWatcher>("CuteCamera", 1, 0, "ThemeWatcher",
                                             QStringLiteral("Provided by the application"));
    qmlRegisterUncreatableType<CameraManager>("CuteCamera", 1, 0, "CameraController",
                                              QStringLiteral("Provided by the application"));
    qmlRegisterUncreatableType<MediaLibrary>("CuteCamera", 1, 0, "MediaLibraryModel",
                                             QStringLiteral("Provided by the application"));
    qmlRegisterSingletonInstance("CuteCamera", 1, 0, "ThemeCtl", &theme);
    qmlRegisterSingletonInstance("CuteCamera", 1, 0, "CameraCtl", &camera);

    // The QML colour-token singleton lives in its own module URI. Registering it
    // inside "CuteCamera" would be a cycle: Theme.qml itself imports CuteCamera to
    // read ThemeCtl.darkMode.
    qmlRegisterSingletonType(QUrl(QStringLiteral("qrc:/qml/Theme.qml")),
                             "CuteTheme", 1, 0, "Theme");

    QVariantMap cli;
    cli.insert(QStringLiteral("matte"), parser.isSet(matteOpt) ? parser.value(matteOpt) : QString());
    cli.insert(QStringLiteral("view"), parser.isSet(viewOpt) ? parser.value(viewOpt) : QString());
    cli.insert(QStringLiteral("noX11Shadow"), parser.isSet(noX11Opt));

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("CliOptions"), cli);

    const QUrl url(QStringLiteral("qrc:/qml/main.qml"));
    engine.load(url);

    QQuickWindow *window = nullptr;
    const auto objs = engine.rootObjects();
    for (QObject *o : objs) {
        window = qobject_cast<QQuickWindow *>(o);
        if (window)
            break;
    }
    if (!window)
        return 1;

    // Native window integration: KWin shadow hint + undecorated type hints.
    if (!parser.isSet(noX11Opt)) {
        X11WindowHelper::clearDecorations(window);
        X11WindowHelper::applyShadow(window, 26, 14, 0.62);
    }

    const bool wantsShot = parser.isSet(shotOpt);
    const int delay = wantsShot ? parser.value(shotDelayOpt).toInt() : 0;

    if (wantsShot) {
        QTimer::singleShot(delay + 600, window, [&]() {
            grabAndQuit(window, parser.value(shotOpt),
                        parser.isSet(matteOpt) ? parser.value(matteOpt) : QString());
        });
    }
    if (parser.isSet(exitOpt)) {
        QTimer::singleShot(parser.value(exitOpt).toInt(), &app, &QGuiApplication::quit);
    }

    return app.exec();
}
