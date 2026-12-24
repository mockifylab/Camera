#include "X11WindowHelper.h"

#include <QGuiApplication>
#include <QImage>
#include <QWindow>

#ifdef CUTECAMERA_HAVE_X11
#include <QX11Info>
#include <xcb/xcb.h>

#include <cmath>
#include <cstdlib>
#include <vector>

namespace {

xcb_atom_t intern(xcb_connection_t *c, const char *name)
{
    const QByteArray n = QByteArray(name);
    xcb_generic_error_t *err = nullptr;
    xcb_atom_t atom = XCB_ATOM_NONE;
    if (auto *reply = xcb_intern_atom_reply(c, xcb_intern_atom(c, 0, n.size(), n.constData()), &err)) {
        atom = reply->atom;
        free(reply);
    }
    if (err)
        free(err);
    return atom;
}

} // namespace

namespace X11WindowHelper {

bool isAvailable()
{
    return QGuiApplication::platformName() == QLatin1String("xcb")
           && QX11Info::isPlatformX11();
}

int applyShadow(QWindow *window, int margins, int contentRadius, qreal strength)
{
    if (!isAvailable() || !window || margins <= 0)
        return 0;

    xcb_connection_t *c = QX11Info::connection();
    if (!c || xcb_connection_has_error(c))
        return 0;

    const xcb_window_t win = static_cast<xcb_window_t>(window->winId());
    const int l = margins, r = margins, t = margins, b = margins;

    // _KDE_NET_WM_SHADOW is a 9-slice texture: the four corner blocks are used
    // verbatim, the edge bands are stretched from the single centre row/column,
    // so the picture only has to be (l+r+1) x (t+b+1) pixels.
    const int w = l + r + 1;
    const int h = t + b + 1;

    QImage img(w, h, QImage::Format_ARGB32);
    img.fill(Qt::transparent);

    // The window body is the 1px centre cell; everything outside it receives a
    // soft falloff shaped by the window corner radius.
    const qreal cx = l + 0.5;
    const qreal cy = t + 0.5;
    const qreal radius = qMax(1.0, qreal(contentRadius));

    for (int y = 0; y < h; ++y) {
        auto *line = reinterpret_cast<QRgb *>(img.scanLine(y));
        for (int x = 0; x < w; ++x) {
            // signed distance to the rounded body: a box of zero half-size with
            // corner radius `radius` degenerates to a circle around the centre.
            const qreal dist = std::hypot(std::fabs(x - cx), std::fabs(y - cy)) - radius;
            if (dist <= 0.0) {
                line[x] = qRgba(0, 0, 0, 0);
                continue;
            }
            const qreal norm = dist / margins;
            const qreal fall = std::pow(qMax(0.0, 1.0 - norm), 2.4);
            line[x] = qRgba(0, 0, 0, int(qBound(0.0, fall * strength * 255.0, 255.0)));
        }
    }

    std::vector<uint32_t> data;
    data.reserve(size_t(4) + size_t(w) * size_t(h));
    data.push_back(uint32_t(l));
    data.push_back(uint32_t(r));
    data.push_back(uint32_t(t));
    data.push_back(uint32_t(b));
    for (int y = 0; y < h; ++y) {
        const QRgb *line = reinterpret_cast<const QRgb *>(img.constScanLine(y));
        for (int x = 0; x < w; ++x)
            data.push_back(uint32_t(line[x]));
    }

    const xcb_atom_t atom = intern(c, "_KDE_NET_WM_SHADOW");
    if (atom == XCB_ATOM_NONE)
        return 0;
    xcb_change_property(c, XCB_PROP_MODE_REPLACE, win, atom, XCB_ATOM_CARDINAL, 32,
                        uint32_t(data.size()), data.data());
    xcb_flush(c);
    return margins;
}

void clearDecorations(QWindow *window)
{
    if (!isAvailable() || !window)
        return;
    xcb_connection_t *c = QX11Info::connection();
    if (!c || xcb_connection_has_error(c))
        return;

    const xcb_window_t win = static_cast<xcb_window_t>(window->winId());

    const xcb_atom_t typeAtom = intern(c, "_NET_WM_WINDOW_TYPE");
    const xcb_atom_t normal = intern(c, "_NET_WM_WINDOW_TYPE_NORMAL");
    if (typeAtom != XCB_ATOM_NONE && normal != XCB_ATOM_NONE)
        xcb_change_property(c, XCB_PROP_MODE_REPLACE, win, typeAtom, XCB_ATOM_ATOM, 32, 1, &normal);

    // _MOTIF_WM_HINTS = flags | functions | decorations | inputMode | status
    const xcb_atom_t motif = intern(c, "_MOTIF_WM_HINTS");
    if (motif != XCB_ATOM_NONE) {
        uint32_t hints[5] = {2 /* MWM_HINTS_DECORATIONS */, 0, 0 /* none */, 0, 0};
        xcb_change_property(c, XCB_PROP_MODE_REPLACE, win, motif, XCB_ATOM_CARDINAL, 32, 5, hints);
    }
    xcb_flush(c);
}

} // namespace X11WindowHelper

#else // !CUTECAMERA_HAVE_X11

namespace X11WindowHelper {
bool isAvailable() { return false; }
int applyShadow(QWindow *, int, int, qreal) { return 0; }
void clearDecorations(QWindow *) {}
} // namespace X11WindowHelper

#endif
