#pragma once

#include <QColor>
#include <QtGlobal>

class QWindow;

/**
 * X11WindowHelper
 * ---------------
 * Native X11 integration for the frameless CuteCamera window.
 *
 *  - advertises the KDE shadow extension (_KDE_NET_WM_SHADOW) so KWin - the
 *    compositor shipped by Cutefish OS - can composite a server-side shadow
 *    that follows our 14px rounded corners instead of a rectangular one;
 *  - sets _NET_WM_WINDOW_TYPE_NORMAL and _MOTIF_WM_HINTS so plain X11 window
 *    managers also leave the window undecorated;
 *  - is a complete no-op on Wayland / when xcb is unavailable, in which case
 *    QML's own drop shadow keeps the window looking identical.
 */
namespace X11WindowHelper
{
bool isAvailable();

/// Margins (in px) the app reserves around its content for the shadow.
int applyShadow(QWindow *window, int margins, int contentRadius, qreal strength = 0.55);

/// Removes WM-side decorations through the Motif hint (belt and braces with
/// Qt::FramelessWindowHint).
void clearDecorations(QWindow *window);
} // namespace X11WindowHelper
