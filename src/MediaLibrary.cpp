#include "MediaLibrary.h"

#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>
#include <QSet>
#include <algorithm>

namespace {
constexpr int kThumbEdge = 512;

QString dataDir()
{
    const QString base = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation);
    return (base.isEmpty() ? QDir::homePath() + QStringLiteral("/.local/share") : base)
           + QStringLiteral("/cutefish-camera");
}

QString cacheDir()
{
    const QString base = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation);
    return (base.isEmpty() ? QDir::homePath() + QStringLiteral("/.cache") : base)
           + QStringLiteral("/cutefish-camera");
}

QString humanSize(qint64 bytes)
{
    if (bytes <= 0)
        return QStringLiteral("0 KB");
    const double kb = bytes / 1024.0;
    if (kb < 1024.0)
        return QStringLiteral("%1 KB").arg(qRound(kb));
    const double mb = kb / 1024.0;
    if (mb < 1024.0)
        return QStringLiteral("%1 MB").arg(mb, 0, 'f', 1);
    return QStringLiteral("%1 GB").arg(mb / 1024.0, 0, 'f', 2);
}

QString durationText(int ms)
{
    if (ms <= 0)
        return QString();
    const int total = ms / 1000;
    return QStringLiteral("%1:%2")
        .arg(total / 60, 2, 10, QLatin1Char('0'))
        .arg(total % 60, 2, 10, QLatin1Char('0'));
}
} // namespace

MediaLibrary::MediaLibrary(QObject *parent)
    : QAbstractListModel(parent)
{
    QDir().mkpath(thumbDir());
    load();
}

QString MediaLibrary::libraryFile() const
{
    return dataDir() + QStringLiteral("/library.json");
}

QString MediaLibrary::thumbDir() const
{
    return cacheDir() + QStringLiteral("/thumbs");
}

QHash<int, QByteArray> MediaLibrary::roleNames() const
{
    return {
        {IdRole,         "mediaId"},
        {FilePathRole,   "filePath"},
        {FileNameRole,   "fileName"},
        {KindRole,       "kind"},
        {TimestampRole,  "timestamp"},
        {TimeTextRole,   "timeText"},
        {DayLabelRole,   "dayLabel"},
        {FavoriteRole,   "favorite"},
        {DeletedRole,    "deleted"},
        {ThumbRole,      "thumbPath"},
        {DurationRole,   "durationText"},
        {PixelSizeRole,  "pixelSize"},
        {FileSizeRole,   "fileSize"},
        {IsVideoRole,    "isVideo"},
    };
}

int MediaLibrary::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : m_filtered.size();
}

QVariant MediaLibrary::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_filtered.size())
        return {};
    const Entry &e = m_all.at(m_filtered.at(index.row()));

    switch (role) {
    case IdRole:        return e.id;
    case FilePathRole:  return e.path;
    case FileNameRole:  return QFileInfo(e.path).fileName();
    case KindRole:      return e.kind;
    case TimestampRole: return e.created;
    case TimeTextRole:  return QDateTime::fromMSecsSinceEpoch(e.created).toString(QStringLiteral("yyyy-MM-dd hh:mm"));
    case DayLabelRole: {
        const QDate d = QDateTime::fromMSecsSinceEpoch(e.created).date();
        const QDate today = QDate::currentDate();
        if (d == today)            return QStringLiteral("Today");
        if (d == today.addDays(-1)) return QStringLiteral("Yesterday");
        return d.toString(QStringLiteral("yyyy-MM-dd"));
    }
    case FavoriteRole:  return e.favorite;
    case DeletedRole:   return e.deleted;
    case ThumbRole:     return e.thumb;
    case DurationRole:  return durationText(e.durationMs);
    case PixelSizeRole: return e.size.isValid()
                              ? QStringLiteral("%1 x %2").arg(e.size.width()).arg(e.size.height())
                              : QString();
    case FileSizeRole:  return humanSize(QFileInfo(e.path).size());
    case IsVideoRole:   return e.kind == QLatin1String("video");
    }
    return {};
}

void MediaLibrary::rebuildFiltered()
{
    beginResetModel();
    m_filtered.clear();
    for (int i = 0; i < m_all.size(); ++i) {
        const Entry &e = m_all.at(i);
        switch (m_view) {
        case Favorites: if (!e.deleted && e.favorite) m_filtered.append(i); break;
        case Trash:     if (e.deleted)                m_filtered.append(i); break;
        default:        if (!e.deleted)               m_filtered.append(i); break;
        }
    }
    endResetModel();
}

void MediaLibrary::setView(int view)
{
    if (view < 0 || view > Trash || view == m_view)
        return;
    m_view = view;
    rebuildFiltered();
    emit viewChanged();
}

int MediaLibrary::totalCount() const
{
    int n = 0;
    for (const Entry &e : m_all) if (!e.deleted) ++n;
    return n;
}

int MediaLibrary::favoriteCount() const
{
    int n = 0;
    for (const Entry &e : m_all) if (!e.deleted && e.favorite) ++n;
    return n;
}

int MediaLibrary::trashCount() const
{
    int n = 0;
    for (const Entry &e : m_all) if (e.deleted) ++n;
    return n;
}

void MediaLibrary::emitCounts()
{
    emit entriesChanged();
}

int MediaLibrary::indexOfId(const QString &id) const
{
    for (int i = 0; i < m_all.size(); ++i)
        if (m_all.at(i).id == id)
            return i;
    return -1;
}

QString MediaLibrary::pathFor(int row) const
{
    if (row < 0 || row >= m_filtered.size())
        return {};
    return m_all.at(m_filtered.at(row)).path;
}

QString MediaLibrary::idFor(int row) const
{
    if (row < 0 || row >= m_filtered.size())
        return {};
    return m_all.at(m_filtered.at(row)).id;
}

int MediaLibrary::visibleCount() const
{
    return m_filtered.size();
}

QVariantMap MediaLibrary::infoFor(const QString &id) const
{
    QVariantMap out;
    const int i = indexOfId(id);
    if (i < 0)
        return out;
    const Entry &e = m_all.at(i);
    const QFileInfo fi(e.path);
    QString meta;
    if (e.size.isValid())
        meta += QStringLiteral("%1 x %2").arg(e.size.width()).arg(e.size.height());
    const qint64 bytes = fi.size();
    if (bytes > 0)
        meta += (meta.isEmpty() ? QString() : QStringLiteral("  \u00b7  ")) + humanSize(bytes);
    const QString when = QDateTime::fromMSecsSinceEpoch(e.created).toString(QStringLiteral("yyyy-MM-dd hh:mm"));
    if (!when.isEmpty())
        meta += (meta.isEmpty() ? QString() : QStringLiteral("  \u00b7  ")) + when;
    if (e.kind == QLatin1String("video") && e.durationMs > 0)
        meta += QStringLiteral("  \u00b7  ") + durationText(e.durationMs);

    out.insert(QStringLiteral("name"), fi.fileName());
    out.insert(QStringLiteral("path"), e.path);
    out.insert(QStringLiteral("meta"), meta);
    out.insert(QStringLiteral("favorite"), e.favorite);
    out.insert(QStringLiteral("deleted"), e.deleted);
    out.insert(QStringLiteral("isVideo"), e.kind == QLatin1String("video"));
    out.insert(QStringLiteral("thumb"), e.thumb.isEmpty() ? e.path : e.thumb);
    return out;
}

int MediaLibrary::rowForId(const QString &id) const
{
    const int i = indexOfId(id);
    return m_filtered.indexOf(i);
}

// ---------------------------------------------------------------------------
// persistence
// ---------------------------------------------------------------------------
void MediaLibrary::load()
{
    m_all.clear();
    QFile f(libraryFile());
    if (!f.open(QIODevice::ReadOnly)) {
        rebuildFiltered();
        return;
    }
    const QJsonDocument doc = QJsonDocument::fromJson(f.readAll());
    if (!doc.isArray()) {
        rebuildFiltered();
        return;
    }
    for (const QJsonValue &v : doc.array()) {
        const QJsonObject o = v.toObject();
        Entry e;
        e.id         = o.value(QStringLiteral("id")).toString();
        e.path       = o.value(QStringLiteral("path")).toString();
        e.kind       = o.value(QStringLiteral("kind")).toString(QStringLiteral("photo"));
        e.thumb      = o.value(QStringLiteral("thumb")).toString();
        e.created    = static_cast<qint64>(o.value(QStringLiteral("created")).toDouble());
        e.deletedAt  = static_cast<qint64>(o.value(QStringLiteral("deletedAt")).toDouble());
        e.durationMs = o.value(QStringLiteral("duration")).toInt();
        e.favorite   = o.value(QStringLiteral("favorite")).toBool();
        e.deleted    = o.value(QStringLiteral("deleted")).toBool();
        e.size       = QSize(o.value(QStringLiteral("w")).toInt(), o.value(QStringLiteral("h")).toInt());
        if (e.id.isEmpty() || e.path.isEmpty())
            continue;
        m_all.append(e);
    }
    std::sort(m_all.begin(), m_all.end(), [](const Entry &a, const Entry &b) {
        return a.created > b.created;
    });
    rebuildFiltered();
}

void MediaLibrary::save() const
{
    QJsonArray arr;
    for (const Entry &e : m_all) {
        QJsonObject o;
        o.insert(QStringLiteral("id"), e.id);
        o.insert(QStringLiteral("path"), e.path);
        o.insert(QStringLiteral("kind"), e.kind);
        o.insert(QStringLiteral("thumb"), e.thumb);
        o.insert(QStringLiteral("created"), static_cast<double>(e.created));
        o.insert(QStringLiteral("deletedAt"), static_cast<double>(e.deletedAt));
        o.insert(QStringLiteral("duration"), e.durationMs);
        o.insert(QStringLiteral("favorite"), e.favorite);
        o.insert(QStringLiteral("deleted"), e.deleted);
        o.insert(QStringLiteral("w"), e.size.width());
        o.insert(QStringLiteral("h"), e.size.height());
        arr.append(o);
    }
    QDir().mkpath(dataDir());
    QFile f(libraryFile());
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate))
        f.write(QJsonDocument(arr).toJson(QJsonDocument::Indented));
}

void MediaLibrary::refresh()
{
    // Drop entries whose files vanished, then regenerate missing thumbnails.
    bool changed = false;
    for (int i = m_all.size() - 1; i >= 0; --i) {
        if (!QFileInfo::exists(m_all.at(i).path)) {
            m_all.removeAt(i);
            changed = true;
        } else if (m_all.at(i).thumb.isEmpty() || !QFileInfo::exists(m_all.at(i).thumb)) {
            m_all[i].thumb = makeThumbnail(m_all.at(i).path, m_all.at(i).id);
            changed = true;
        }
    }
    rebuildFiltered();
    if (changed)
        save();
    emitCounts();
}

QString MediaLibrary::makeThumbnail(const QString &sourcePath, const QString &id) const
{
    QImage src(sourcePath);
    if (src.isNull())
        return {};
    const QImage scaled = src.size().width() > kThumbEdge || src.size().height() > kThumbEdge
        ? src.scaled(kThumbEdge, kThumbEdge, Qt::KeepAspectRatio, Qt::SmoothTransformation)
        : src;
    QDir().mkpath(thumbDir());
    const QString out = thumbDir() + QStringLiteral("/%1.jpg").arg(id);
    scaled.save(out, "JPG", 82);
    return out;
}

QString MediaLibrary::addPhoto(const QString &filePath, const QSize &pixelSize)
{
    const QFileInfo fi(filePath);
    if (!fi.exists())
        return {};

    Entry e;
    e.id = QString::fromLatin1(QCryptographicHash::hash(
                 fi.absoluteFilePath().toUtf8() + QByteArray::number(fi.birthTime().toMSecsSinceEpoch()),
                 QCryptographicHash::Md5).toHex().left(16));
    e.path    = fi.absoluteFilePath();
    e.kind    = QStringLiteral("photo");
    e.created = fi.birthTime().isValid() ? fi.birthTime().toMSecsSinceEpoch() : QDateTime::currentMSecsSinceEpoch();
    e.size    = pixelSize.isValid() ? pixelSize : QSize();

    QImage img(e.path);
    if (!img.isNull() && !e.size.isValid())
        e.size = img.size();
    e.thumb = makeThumbnail(e.path, e.id);

    m_all.prepend(e);
    m_lastCapture = e.path;
    m_lastThumb   = e.thumb.isEmpty() ? e.path : e.thumb;

    rebuildFiltered();
    save();
    emit lastCaptureChanged();
    emitCounts();
    emit captureAdded(e.id, e.path);
    return e.id;
}

QString MediaLibrary::addVideo(const QString &filePath, const QString &poster, int durationMs)
{
    const QFileInfo fi(filePath);
    if (!fi.exists())
        return {};

    Entry e;
    e.id = QString::fromLatin1(QCryptographicHash::hash(
                 fi.absoluteFilePath().toUtf8() + QByteArray::number(fi.birthTime().toMSecsSinceEpoch()),
                 QCryptographicHash::Md5).toHex().left(16));
    e.path       = fi.absoluteFilePath();
    e.kind       = QStringLiteral("video");
    e.created    = fi.birthTime().isValid() ? fi.birthTime().toMSecsSinceEpoch() : QDateTime::currentMSecsSinceEpoch();
    e.durationMs = durationMs;

    if (!poster.isEmpty() && QFileInfo::exists(poster)) {
        e.size = QImage(poster).size();
        e.thumb = makeThumbnail(poster, e.id);
    }
    if (e.thumb.isEmpty())
        e.thumb = poster;

    m_all.prepend(e);
    m_lastCapture = e.path;
    m_lastThumb   = e.thumb;

    rebuildFiltered();
    save();
    emit lastCaptureChanged();
    emitCounts();
    emit captureAdded(e.id, e.path);
    return e.id;
}

void MediaLibrary::rescanDirectory(const QString &dir)
{
    QDir d(dir);
    if (!d.exists())
        return;
    const QStringList exts {QStringLiteral("*.jpg"), QStringLiteral("*.jpeg"), QStringLiteral("*.png"),
                            QStringLiteral("*.mp4"), QStringLiteral("*.webm"), QStringLiteral("*.mov")};
    const QStringList files = d.entryList(exts, QDir::Files, QDir::Time);
    QSet<QString> known;
    for (const Entry &e : m_all)
        known.insert(e.path);

    bool added = false;
    for (const QString &name : files) {
        const QString abs = d.absoluteFilePath(name);
        if (known.contains(abs))
            continue;
        const QString suffix = QFileInfo(abs).suffix().toLower();
        if (suffix == QStringLiteral("mp4") || suffix == QStringLiteral("webm") || suffix == QStringLiteral("mov"))
            addVideo(abs, QString(), 0);
        else
            addPhoto(abs, QSize());
        added = true;
    }
    if (added)
        rebuildFiltered();
}

void MediaLibrary::toggleFavorite(const QString &id)
{
    const int i = indexOfId(id);
    if (i < 0)
        return;
    m_all[i].favorite = !m_all[i].favorite;
    save();
    const int row = m_filtered.indexOf(i);
    rebuildFiltered();
    emitCounts();
    if (row >= 0)
        emit dataChanged(index(row, 0), index(row, 0), {FavoriteRole});
}

void MediaLibrary::moveToTrash(const QString &id)
{
    const int i = indexOfId(id);
    if (i < 0)
        return;
    m_all[i].deleted = true;
    m_all[i].deletedAt = QDateTime::currentMSecsSinceEpoch();
    save();
    rebuildFiltered();
    emitCounts();
}

void MediaLibrary::restore(const QString &id)
{
    const int i = indexOfId(id);
    if (i < 0)
        return;
    m_all[i].deleted = false;
    m_all[i].deletedAt = 0;
    save();
    rebuildFiltered();
    emitCounts();
}

void MediaLibrary::deletePermanently(const QString &id)
{
    const int i = indexOfId(id);
    if (i < 0)
        return;
    QFile::remove(m_all.at(i).path);
    if (!m_all.at(i).thumb.isEmpty())
        QFile::remove(m_all.at(i).thumb);
    save();
    m_all.removeAt(i);
    rebuildFiltered();
    emitCounts();
}

void MediaLibrary::emptyTrash()
{
    for (int i = m_all.size() - 1; i >= 0; --i) {
        if (!m_all.at(i).deleted)
            continue;
        QFile::remove(m_all.at(i).path);
        if (!m_all.at(i).thumb.isEmpty())
            QFile::remove(m_all.at(i).thumb);
        m_all.removeAt(i);
    }
    save();
    rebuildFiltered();
    emitCounts();
}

void MediaLibrary::rename(const QString &id, const QString &newBaseName)
{
    const int i = indexOfId(id);
    if (i < 0 || newBaseName.trimmed().isEmpty())
        return;
    const QFileInfo fi(m_all.at(i).path);
    const QString target = fi.absolutePath() + QLatin1Char('/') + newBaseName.trimmed()
                           + QLatin1Char('.') + fi.suffix();
    if (target == fi.absoluteFilePath() || QFileInfo::exists(target))
        return;
    if (QFile::rename(fi.absoluteFilePath(), target)) {
        m_all[i].path = target;
        save();
        rebuildFiltered();
        emitCounts();
    }
}
