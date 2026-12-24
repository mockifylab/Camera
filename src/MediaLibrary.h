#pragma once

#include <QAbstractListModel>
#include <QDateTime>
#include <QImage>
#include <QSize>
#include <QVector>
#include <QVariantMap>

/**
 * MediaLibrary
 * ------------
 * Persistent catalogue of everything CuteCamera has captured. It doubles as
 * the QML list model backing the Library gallery view.
 *
 * Metadata lives in ~/.local/share/cutefish-camera/library.json so favorites
 * and soft-deleted (Trash) entries survive restarts without touching the real
 * files. Thumbnails are rendered once into ~/.cache/cutefish-camera/thumbs.
 */
class MediaLibrary : public QAbstractListModel
{
    Q_OBJECT
    Q_PROPERTY(int view            READ view        WRITE setView      NOTIFY viewChanged)
    Q_PROPERTY(int totalCount      READ totalCount   NOTIFY entriesChanged)
    Q_PROPERTY(int favoriteCount   READ favoriteCount NOTIFY entriesChanged)
    Q_PROPERTY(int trashCount      READ trashCount   NOTIFY entriesChanged)
    Q_PROPERTY(int visibleCount    READ visibleCount NOTIFY viewChanged)
    Q_PROPERTY(QString libraryFile READ libraryFile  CONSTANT)
    Q_PROPERTY(QString thumbDir    READ thumbDir     CONSTANT)
    Q_PROPERTY(QString lastCapture READ lastCapture  NOTIFY lastCaptureChanged)
    Q_PROPERTY(QString lastCaptureThumb READ lastCaptureThumb NOTIFY lastCaptureChanged)

public:
    enum View { AllCaptures = 0, Favorites = 1, Trash = 2 };
    Q_ENUM(View)

    enum Roles {
        IdRole = Qt::UserRole + 1,
        FilePathRole,
        FileNameRole,
        KindRole,          // "photo" | "video"
        TimestampRole,     // ms since epoch
        TimeTextRole,      // "2026-12-24 15:04"
        DayLabelRole,      // "Today" / "Yesterday" / date - used for section hints
        FavoriteRole,
        DeletedRole,
        ThumbRole,
        DurationRole,      // "00:12" for videos, "" for photos
        PixelSizeRole,     // "4032 x 3024"
        FileSizeRole,      // "2.4 MB"
        IsVideoRole
    };
    Q_ENUM(Roles)

    struct Entry {
        QString  id;
        QString  path;
        QString  kind = QStringLiteral("photo");
        QString  thumb;
        qint64   created = 0;
        qint64   deletedAt = 0;
        int      durationMs = 0;
        QSize    size;
        bool     favorite = false;
        bool     deleted = false;
    };

    explicit MediaLibrary(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    int  view() const { return m_view; }
    void setView(int view);
    int  totalCount() const;
    int  favoriteCount() const;
    int  trashCount() const;
    int  visibleCount() const;
    QString libraryFile() const;
    QString thumbDir() const;
    QString lastCapture() const { return m_lastCapture; }
    QString lastCaptureThumb() const { return m_lastThumb; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE QString pathFor(int row) const;
    Q_INVOKABLE QString idFor(int row) const;
    Q_INVOKABLE int rowForId(const QString &id) const;
    /// Everything the lightbox needs about one entry in a single call.
    Q_INVOKABLE QVariantMap infoFor(const QString &id) const;

    Q_INVOKABLE void toggleFavorite(const QString &id);
    Q_INVOKABLE void moveToTrash(const QString &id);
    Q_INVOKABLE void restore(const QString &id);
    Q_INVOKABLE void deletePermanently(const QString &id);
    Q_INVOKABLE void emptyTrash();
    Q_INVOKABLE void rename(const QString &id, const QString &newBaseName);

    /// Registers a freshly captured still. Generates the thumbnail + metadata.
    Q_INVOKABLE QString addPhoto(const QString &filePath, const QSize &pixelSize = QSize());
    /// Registers a freshly captured video; `poster` may be empty.
    Q_INVOKABLE QString addVideo(const QString &filePath, const QString &poster, int durationMs);

    /// Scans the save directory for files created outside the app and imports them.
    void rescanDirectory(const QString &dir);

signals:
    void viewChanged();
    void entriesChanged();
    void lastCaptureChanged();
    void captureAdded(const QString &id, const QString &path);

private:
    void load();
    void save() const;
    QString makeThumbnail(const QString &sourcePath, const QString &id) const;
    int indexOfId(const QString &id) const;
    void rebuildFiltered();
    void emitCounts();

    QVector<Entry> m_all;
    QVector<int>   m_filtered;   // indices into m_all currently visible
    int            m_view = AllCaptures;
    QString        m_lastCapture;
    QString        m_lastThumb;
};
