# CuteCamera

A native camera and media-capture application for **Cutefish OS**, written in
C++17 and Qt 5.15 / QML. It targets X11 + KWin and reproduces the Cutefish
window look: frameless, 14 px rounded corners, client-side shadow, drag-to-move
and edge resize.

![CuteCamera in dark and light mode](docs/screenshots/hero.png)

---

## Gallery

All of these are real captures of the built binary (Xvfb screen grabs and the
`--screenshot=` flag), not mock-ups.

<table>
  <tr>
    <td><img src="docs/screenshots/01-dark-photo.png" width="420" alt="Photo mode, dark"></td>
    <td><img src="docs/screenshots/02-light-photo.png" width="420" alt="Photo mode, light"></td>
  </tr>
  <tr>
    <th>Photo mode - dark</th>
    <th>Photo mode - light</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/03-dark-library.png" width="420" alt="Library, dark"></td>
    <td><img src="docs/screenshots/12-dark-settings.png" width="420" alt="Settings, dark"></td>
  </tr>
  <tr>
    <th>Library - dark</th>
    <th>Settings (theme override, save path, format)</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/05-dark-portrait.png" width="420" alt="Portrait bokeh"></td>
    <td><img src="docs/screenshots/06-dark-panorama.png" width="420" alt="Panorama mode"></td>
  </tr>
  <tr>
    <th>Portrait - simulated depth of field</th>
    <th>Panorama - guided capture</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/08-dark-filter-warm.png" width="420" alt="Warm filter"></td>
    <td><img src="docs/screenshots/09-dark-filter-noir.png" width="420" alt="Noir filter"></td>
  </tr>
  <tr>
    <th>Filter strip - Warm</th>
    <th>Filter strip - Noir</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/13-dark-recording.png" width="420" alt="Recording"></td>
    <td><img src="docs/screenshots/14-dark-lightbox.png" width="420" alt="Media viewer"></td>
  </tr>
  <tr>
    <th>Video mode - REC 00:02</th>
    <th>Media viewer</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/11-dark-countdown.png" width="420" alt="Self timer"></td>
    <td><img src="docs/screenshots/10-dark-zoom-2x.png" width="420" alt="2x digital zoom"></td>
  </tr>
  <tr>
    <th>3 second self-timer</th>
    <th>2x digital zoom</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/04-light-library.png" width="420" alt="Library, light"></td>
    <td><img src="docs/screenshots/15-light-settings.png" width="420" alt="Settings, light"></td>
  </tr>
  <tr>
    <th>Library - light</th>
    <th>Settings - light</th>
  </tr>
</table>

---

## Features

**Capture**
- Photo, Video, Portrait and Panorama modes.
- Real `QtMultimedia` capture pipeline (`QCamera` / `QCameraImageCapture` /
  `QMediaRecorder`) with `/dev/video*` enumeration and per-device resolution +
  frame-rate probing.
- Digital zoom (1x / 1.5x / 2x), mirror, rule-of-thirds grid, 3 / 5 / 10 s
  self-timer, and a live filter strip: *Normal, Warm, Cool, Vivid, Noir*.
- Portrait mode applies a radial depth-of-field simulation to the live preview
  and to the saved frame.
- Panorama mode collects guided frames and stitches them into a single image.
- When no capture device is present the app falls back to a bundled demo scene
  so the whole UI remains explorable (this is what CI and `xvfb-run` use).

**Library**
- All captures, favourites and trash, backed by
  `~/.local/share/cutefish-camera/library.json` with a thumbnail cache under
  `~/.cache/cutefish-camera/thumbs`.
- Full-size media viewer with prev/next stepping, favourite, move-to-trash and
  video playback.

**Theming**
- Dark and light themes that follow the system appearance read from
  `~/.config/cutefishos/theme.conf` and, when available, the DBus service
  `org.cutefish.Settings` (`isDarkMode` property, live `PropertiesChanged`).
- Manual override in *Settings → Appearance*, persisted per user.
- Uses `import FishUI 1.0` when the Cutefish component library is installed and
  falls back to the built-in theme engine otherwise.

---

## Building

### Requirements

Debian / Ubuntu (22.04 tested):

```
sudo apt install build-essential cmake pkg-config \
    qtbase5-dev qtdeclarative5-dev qtquickcontrols2-5-dev \
    qtmultimedia5-dev libqt5svg5-dev libqt5x11extras5-dev libxcb1-dev
```

Optional, for visual verification on a headless machine:

```
sudo apt install xvfb x11-utils imagemagick xdotool
```

### Compile

```
cmake -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build -j$(nproc)
```

The binary lands at `build/cutefish-camera`. The build is warning-free with
`-Wall -Wextra`.

X11/KWin integration is compiled in automatically when `xcb` and
`Qt5X11Extras` are found; pass `-DCUTECAMERA_X11=OFF` to skip it.

### Run

```
./build/cutefish-camera
```

---

## Command line

| Flag | Meaning |
| --- | --- |
| `--theme=dark\|light` | Force a theme for this run (does not touch the saved preference). |
| `--view=photo\|video\|portrait\|panorama\|library\|favorites\|trash` | Open directly on a view. |
| `--screenshot=PATH` | Write a PNG of the rendered window and exit. |
| `--screenshot-delay=MS` | Wait before taking that screenshot. |
| `--matte=COLOR` | Paint a background matte so the rounded corners are visible in a capture. |
| `--save-path=DIR` | Override the capture directory for this run. |
| `--exit-after=MS` | Quit automatically, useful in CI. |
| `--no-x11-shadow` | Skip the `_KDE_NET_WM_SHADOW` request and use the QML shadow only. |

Headless smoke test for every theme/view combination:

```
for t in dark light; do
  for v in photo video portrait panorama library favorites trash; do
    xvfb-run -a ./build/cutefish-camera --theme=$t --view=$v --exit-after=2000
  done
done
```

This is expected to produce **no output at all** — no compiler, QML or runtime
warnings.

---

## Repository layout

```
CMakeLists.txt            Qt5-only CMake build, optional X11 detection
debian/                   dpkg-buildpackage metadata (control, rules, changelog,
                          compat, copyright, source/format)
data/                     .desktop entry and the scalable application icon
src/
  main.cpp                QGuiApplication, QML registration, CLI options
  ThemeWatcher.*          system appearance detection + persistence (singleton)
  CameraManager.*         device probing, capture, filters, zoom, panorama
  MediaLibrary.*          capture index, favourites, trash, thumbnails
  X11WindowHelper.*       frameless hints, _KDE_NET_WM_SHADOW, resize
qml/
  main.qml                window, drag/resize, mode routing, overlays
  Theme.qml               design tokens for both themes (module CuteTheme)
  qml.qrc                 all QML + assets compiled into the binary
  components/             Sidebar, TopToolbar, ViewfinderCanvas,
                          FloatingCaptureDock, FilterStrip, LibraryGridView,
                          MediaLightbox, SettingsDialog, VectorIcon
  assets/                 demo scene, shutter click, application icon
```

All QML lives in the Qt resource system, so the binary is self-contained and
there is no runtime QML search path to configure.

---

## Design tokens

| Element | Dark | Light |
| --- | --- | --- |
| Window background (`mainBg`) | `#262628` | `#FFFFFF` |
| Sidebar (`sidebarBg`) | `#222224` | `#F5F5F7` |
| Viewfinder surface (`viewfinderBg`) | `#1B1B1D` | `#EDEDF0` |
| Primary text | `#F2F2F7` | `#1C1C1E` |
| Secondary text | `#98989D` | `#6C6C70` |
| Accent | `#34C759` | `#28A745` |
| Pill (inactive) | `#323235` | `#F0F0F3` |
| Pill (active) | `#3C3C41` | `#E4E4EA` |
| Window border | `#38383C` | `#D8D8DC` |

The full token list lives in `qml/Theme.qml` (QML module `CuteTheme 1.0`,
singleton `Theme`).

Geometry: window 980 × 620 (minimum 780 × 500), sidebar 196 px, toolbar 52 px,
toolbar pills 30 px tall with 8 px radius, capture dock 268 × 68 with 20 px
radius, shutter 48 px ring around a 38 px inner disc, library thumbnail 42 × 42
with 9 px radius.

---

## Packaging

```
dpkg-buildpackage -us -uc -b
sudo apt install ../cutefish-camera_1.0.0-1_amd64.deb
```

The package installs `/usr/bin/cutefish-camera`, a `.desktop` entry and the
hicolor icon. `gstreamer1.0-plugins-good` is recommended so that MJPEG and H.264
webcams work out of the box.

---

## Known limitations

- **`_KDE_NET_WM_SHADOW` layout.** The property is written as four 32-bit
  margins followed by an `(left + right + 1) × (top + bottom + 1)` ARGB32
  9-slice, which is what KWin expects in practice. The exact shadow parameters
  (26 px margins, 14 px corner radius, 0.62 strength) were tuned visually rather
  than derived from published KDE documentation, so on a differently themed KWin
  the halo may read slightly heavier or lighter than the native one. Pass
  `--no-x11-shadow` to fall back to the in-QML shadow.
- **Text fringing under software GL.** Qt 5.15's OpenGL scene graph caches
  glyphs with LCD subpixel antialiasing. On a real desktop this is what the
  user's fontconfig `rgba` setting asks for; under `Xvfb` + `llvmpipe` it can
  show faint red/blue edges in screenshots. `QT_QUICK_BACKEND=software` removes
  it but also disables `QtGraphicalEffects`, so it is not a usable default.
- **Panorama stitching** is a translational blend of sequential frames, not a
  full homography solve; fast pans or moving subjects will show seams.
- **Portrait bokeh** is a radial blur simulation. There is no depth sensor or
  person segmentation, so it blurs by distance from the frame centre.

---

## License

GPL-3.0-or-later. See [LICENSE](LICENSE).
