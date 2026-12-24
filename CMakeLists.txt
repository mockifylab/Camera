cmake_minimum_required(VERSION 3.16)

project(cutefish-camera
    VERSION 1.0.0
    DESCRIPTION "CuteCamera - native camera & media capture app for Cutefish OS"
    LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)
set(CMAKE_INCLUDE_CURRENT_DIR ON)

if(NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type" FORCE)
endif()

set(QT_MIN_VERSION "5.15.0")

find_package(Qt5 ${QT_MIN_VERSION} REQUIRED COMPONENTS
    Core Gui Qml Quick QuickControls2 Multimedia MultimediaWidgets DBus Svg Concurrent)

option(CUTECAMERA_X11 "Enable X11/KWin native window integration" ON)

set(CUTECAMERA_SOURCES
    src/main.cpp
    src/ThemeWatcher.cpp
    src/CameraManager.cpp
    src/MediaLibrary.cpp
    src/X11WindowHelper.cpp
    qml/qml.qrc
)

add_executable(${PROJECT_NAME} ${CUTECAMERA_SOURCES})

target_compile_options(${PROJECT_NAME} PRIVATE -Wall -Wextra -Wno-unused-parameter)

target_link_libraries(${PROJECT_NAME} PRIVATE
    Qt5::Core Qt5::Gui Qt5::Qml Qt5::Quick Qt5::QuickControls2
    Qt5::Multimedia Qt5::MultimediaWidgets Qt5::DBus Qt5::Svg Qt5::Concurrent)

target_compile_definitions(${PROJECT_NAME} PRIVATE
    APP_VERSION="${PROJECT_VERSION}"
    APP_ORGANIZATION="cutefish")

# ---------------------------------------------------------------------------
# Optional X11 / KWin integration (_KDE_NET_WM_SHADOW, window type hints).
# Compiled only when the headers exist so the app also builds on Wayland-only
# or minimal CI images.
# ---------------------------------------------------------------------------
if(CUTECAMERA_X11)
    find_path(XCB_INCLUDE_DIR xcb/xcb.h)
    find_library(XCB_LIBRARY NAMES xcb)
    find_package(Qt5X11Extras QUIET)

    if(XCB_INCLUDE_DIR AND XCB_LIBRARY AND Qt5X11Extras_FOUND)
        message(STATUS "CuteCamera: enabling X11/KWin shadow integration")
        target_compile_definitions(${PROJECT_NAME} PRIVATE CUTECAMERA_HAVE_X11=1)
        target_include_directories(${PROJECT_NAME} PRIVATE ${XCB_INCLUDE_DIR})
        target_link_libraries(${PROJECT_NAME} PRIVATE ${XCB_LIBRARY} Qt5::X11Extras)
    else()
        message(STATUS "CuteCamera: xcb/Qt5X11Extras not found - using QML drop shadow only")
    endif()
endif()

include(GNUInstallDirs)

install(TARGETS ${PROJECT_NAME} RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
install(FILES data/cutefish-camera.desktop
        DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
install(FILES data/icons/cutefish-camera.svg
        DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps)
install(DIRECTORY data/icons/
        DESTINATION ${CMAKE_INSTALL_DATADIR}/${PROJECT_NAME}/icons)
