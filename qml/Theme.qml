pragma Singleton
import QtQuick 2.15
import CuteCamera 1.0

/*
 * Theme.qml
 * ---------
 * The complete colour + metric token set for CuteCamera, matching the Cutefish
 * OS palette in both appearances. Every value is derived from ThemeCtl.darkMode,
 * which flips live when the system theme changes over DBus or when the user
 * picks a manual override in Settings.
 */
QtObject {
    readonly property bool dark: ThemeCtl.darkMode

    // ---- window shell -----------------------------------------------------
    readonly property int    windowRadius:      14
    readonly property color  windowBorder:      dark ? "#38383C" : "#D8D8DC"
    readonly property color  windowShadow:      dark ? "#8C000000" : "#40000000"

    // ---- surfaces ---------------------------------------------------------
    readonly property color  sidebarBg:         dark ? "#222224" : "#F5F5F7"
    readonly property color  sidebarSeparator:  dark ? "#323235" : "#E2E2E6"
    readonly property color  mainBg:            dark ? "#262628" : "#FFFFFF"
    readonly property color  viewfinderBg:      dark ? "#1B1B1D" : "#EDEDF0"

    // ---- text -------------------------------------------------------------
    readonly property color  textPrimary:       dark ? "#F2F2F7" : "#1C1C1E"
    readonly property color  textSecondary:     dark ? "#98989D" : "#6C6C70"
    readonly property color  textHeader:        "#8E8E93"
    readonly property color  textOnGlass:       "#FFFFFF"

    // ---- accents ----------------------------------------------------------
    readonly property color  accent:            dark ? "#34C759" : "#28A745"
    readonly property color  accentSoftBg:      dark ? "#24382C" : "#E2F4E8"
    readonly property color  danger:            "#FF3B30"

    // ---- pills & controls -------------------------------------------------
    readonly property color  pillBg:            dark ? "#323235" : "#F0F0F3"
    readonly property color  pillHover:         dark ? "#3C3C40" : "#E6E6EA"
    readonly property color  pillPressed:       dark ? "#48484C" : "#DCDCE1"
    readonly property color  pillActive:        dark ? "#3C3C41" : "#E4E4EA"
    readonly property color  windowBtnBg:       dark ? "#323235" : "#E4E4E8"
    readonly property color  windowBtnHover:    dark ? "#444448" : "#D4D4D8"
    readonly property color  windowBtnPressed:  dark ? "#505056" : "#C8C8CE"
    readonly property color  windowBtnIcon:     dark ? "#E5E5EA" : "#3A3A3C"
    readonly property color  itemHover:         dark ? "#2C2C2E" : "#EAEAEF"
    readonly property color  itemPressed:       dark ? "#343437" : "#E0E0E6"

    // ---- glass / overlays -------------------------------------------------
    readonly property color  glassBg:           "#78242426"
    readonly property color  glassBorder:       "#38FFFFFF"
    readonly property color  statusPillBg:      "#6618181A"
    readonly property color  gridLine:          "#40FFFFFF"
    readonly property color  menuBg:            dark ? "#2C2C2F" : "#FFFFFF"
    readonly property color  menuBorder:        dark ? "#3C3C40" : "#E0E0E4"
    readonly property color  menuHover:         dark ? "#3A3A3E" : "#F2F2F5"
    readonly property color  scrim:             dark ? "#F0000000" : "#E614141A"
    readonly property color  shutterRing:       "#FFFFFF"
    readonly property color  shutterFill:       "#FFFFFF"
    readonly property color  shutterRecord:     "#FF3B30"

    // ---- typography -------------------------------------------------------
    // Cutefish OS ships Inter as the interface face; the list degrades cleanly
    // on systems that do not have it installed.
    readonly property string fontFamily:
        "Inter, \"SF Pro Text\", \"Segoe UI\", \"Noto Sans\", \"DejaVu Sans\", sans-serif"
    readonly property int    fontCaption: 11
    readonly property int    fontBody:    13
    readonly property int    fontControl: 13

    // ---- metrics ----------------------------------------------------------
    readonly property int    sidebarWidth:   196
    readonly property int    toolbarHeight:  52
    readonly property int    contentMargin:  18
    readonly property int    pillRadius:     8
    readonly property int    itemHeight:     34
    readonly property int    pillHeight:     30
    readonly property int    iconSize:       18

    readonly property bool   fishUi: ThemeCtl.fishUiAvailable
    readonly property string themeSource: ThemeCtl.detectedSource
}
