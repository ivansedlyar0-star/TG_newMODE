cmake_minimum_required(VERSION 3.22)
project(RevolverTG VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Qml Quick QuickControls2 QuickEffects Multimedia Network Svg)

set(TGCORE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../core" CACHE PATH "Path to Rust tgcore")
set(TGCORE_LIB_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../target/release" CACHE PATH "Path to compiled libtgcore.so")

add_executable(RevolverTG
    src/main.cpp
    src/themeengine.cpp
    src/themeengine.h
    src/chatmodel.cpp
    src/chatmodel.h
    src/messagemodel.cpp
    src/messagemodel.h
    src/perfmonitor.cpp
    src/perfmonitor.h
    src/syncclient.cpp
    src/syncclient.h
    src/tgbridge.cpp
    src/tgbridge.h
    src/mytelegramauth.cpp
    src/mytelegramauth.h
    src/qrprovider.cpp
    src/qrprovider.h
    resources.qrc
)

target_include_directories(RevolverTG PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/src
    ${TGCORE_DIR}/include
)

target_link_directories(RevolverTG PRIVATE ${TGCORE_LIB_DIR})

target_link_libraries(RevolverTG PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    Qt6::Quick
    Qt6::QuickControls2
    Qt6::QuickEffects
    Qt6::Multimedia
    Qt6::Network
    Qt6::Svg
    tgcore
)

set_target_properties(RevolverTG PROPERTIES
    BUILD_RPATH "${TGCORE_LIB_DIR}"
    INSTALL_RPATH "$ORIGIN"
)

# Unit test target for ThemeEngine & ChatModel performance
find_package(Qt6 QUIET COMPONENTS Test)
if(Qt6Test_FOUND)
    enable_testing()
    add_executable(RevolverTG_Tests
        ../tests/qt_unit_tests.cpp
        src/themeengine.cpp
        src/themeengine.h
        src/chatmodel.cpp
        src/chatmodel.h
        src/messagemodel.cpp
        src/messagemodel.h
        src/qrprovider.cpp
        src/qrprovider.h
        src/mytelegramauth.cpp
        src/mytelegramauth.h
    )
    target_include_directories(RevolverTG_Tests PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src)
    target_link_libraries(RevolverTG_Tests PRIVATE Qt6::Core Qt6::Gui Qt6::Quick Qt6::Network Qt6::Test)
    add_test(NAME RevolverTG_Tests COMMAND RevolverTG_Tests)
endif()
