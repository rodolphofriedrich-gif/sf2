cmake_minimum_required(VERSION 3.21)
project(FluidSynthStudioLinux VERSION 0.2.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 6.4 REQUIRED COMPONENTS Quick QuickControls2 Widgets)

find_package(PkgConfig REQUIRED)
pkg_check_modules(FLUIDSYNTH REQUIRED IMPORTED_TARGET fluidsynth)
pkg_check_modules(ALSA REQUIRED IMPORTED_TARGET alsa)

qt_add_executable(fluidsynth-studio
    src/main.cpp
    src/app/StudioController.cpp
    src/app/StudioController.h
)

qt_add_qml_module(fluidsynth-studio
    URI FluidSynthStudio
    VERSION 1.0
    RESOURCE_PREFIX "/"
    QML_FILES
        qml/Main.qml
        qml/StudioKnob.qml
        qml/StudioFader.qml
        qml/StudioTheme.qml
        qml/StudioHeader.qml
        qml/StudioNavigation.qml
        qml/MidiChannelStrip.qml
        qml/screens/MixerPage.qml
        qml/screens/SoundFontsPage.qml
        qml/screens/EffectsPage.qml
        qml/screens/TimbrePage.qml
        qml/screens/ScenesPage.qml
        qml/screens/AudioMidiPage.qml
        qml/screens/SettingsPage.qml
)

target_link_libraries(fluidsynth-studio PRIVATE
    Qt6::Quick
    Qt6::QuickControls2
    Qt6::Widgets
    PkgConfig::FLUIDSYNTH
    PkgConfig::ALSA
)

target_compile_options(fluidsynth-studio PRIVATE -Wall -Wextra -Wpedantic)
install(TARGETS fluidsynth-studio RUNTIME DESTINATION bin)
