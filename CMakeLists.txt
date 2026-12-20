cmake_minimum_required(VERSION 3.21)

project(FluidSynthStudioLinux
    VERSION 0.1.0
    DESCRIPTION "SoundFont player and synthesizer control studio for Linux"
    LANGUAGES CXX
)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)

find_package(Qt6 6.4 REQUIRED COMPONENTS Quick)

find_package(PkgConfig REQUIRED)
pkg_check_modules(FLUIDSYNTH REQUIRED IMPORTED_TARGET fluidsynth)

qt_add_executable(fluidsynth-studio
    src/main.cpp
)

qt_add_qml_module(fluidsynth-studio
    URI FluidSynthStudio
    VERSION 1.0
    QML_FILES
        qml/Main.qml
        qml/StudioKnob.qml
        qml/StudioFader.qml
)

target_link_libraries(fluidsynth-studio
    PRIVATE
        Qt6::Quick
        PkgConfig::FLUIDSYNTH
)

install(TARGETS fluidsynth-studio
    RUNTIME DESTINATION bin
)
