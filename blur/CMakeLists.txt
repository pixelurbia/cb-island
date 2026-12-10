cmake_minimum_required(VERSION 3.21)
project(cbblur LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 6.5 REQUIRED COMPONENTS Core Gui Qml Quick)
find_package(KF6WindowSystem REQUIRED)
qt_policy(SET QTP0001 NEW)

# QML module "org.cbmonitor.blur": one type, BlurBehind.
qt_add_qml_module(cbblur
    URI org.cbmonitor.blur
    VERSION 1.0
    PLUGIN_TARGET cbblur
    SOURCES blurbehind.h blurbehind.cpp
    OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/qml/org/cbmonitor/blur
)
target_link_libraries(cbblur PRIVATE Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick KF6::WindowSystem)
