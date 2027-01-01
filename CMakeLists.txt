cmake_minimum_required(VERSION 3.21)
project(FluidSynthStudioLinux VERSION 0.5.0 LANGUAGES CXX)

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
    src/app/StudioControllerTracks.cpp
    src/app/StudioControllerMixer.cpp
    src/app/StudioControllerMidi.cpp
    src/app/StudioControllerScenes.cpp
    src/app/StudioControllerSceneValidation.cpp
    src/app/StudioControllerEngine.cpp
    src/app/StudioController.h
    src/audio/AudioFxProcessor.cpp
    src/audio/AudioFxProcessor.h
)

qt_add_qml_module(fluidsynth-studio
    URI FluidSynthStudio
    VERSION 1.0
    RESOURCE_PREFIX "/"
    QML_FILES
        qml/Main.qml
        qml/StudioKnob.qml
        qml/AudioFxControl.qml
        qml/EditableValueSlider.qml
        qml/OnScreenKeyboard.qml
        qml/StudioFader.qml
        qml/StudioDragArea.qml
        qml/StudioTheme.qml
        qml/StudioScrollBar.qml
        qml/StudioHeader.qml
        qml/MasterMeterChannel.qml
        qml/InspectorSection.qml
        qml/StudioInspector.qml
        qml/SoundLayerWorkspace.qml
        qml/FxMasterWorkspace.qml
        qml/SoundFontsWorkspace.qml
        qml/AudioMidiWorkspace.qml
        qml/ProjectWorkspace.qml
        qml/InstrumentEditorPanel.qml
        qml/EnvelopePanel.qml
        qml/FilterPanel.qml
        qml/LfoPanel.qml
        qml/EffectsRackPanel.qml
        qml/ScenesPanel.qml
        qml/AudioMidiPanel.qml
        qml/StudioSettingsPanel.qml
        qml/MasterFxPanel.qml
        qml/InstrumentLayerPopup.qml
        qml/MidiTrackStrip.qml
        qml/MixerPage.qml
)

target_link_libraries(fluidsynth-studio PRIVATE
    Qt6::Quick
    Qt6::QuickControls2
    Qt6::Widgets
    PkgConfig::FLUIDSYNTH
    PkgConfig::ALSA
)

target_compile_options(fluidsynth-studio PRIVATE -Wall -Wextra -Wpedantic)
include(GNUInstallDirs)
install(TARGETS fluidsynth-studio RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
install(FILES packaging/fluidsynth-studio.desktop
        DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
install(FILES packaging/fluidsynth-studio.svg
        DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps)
install(FILES packaging/org.fluidsynthstudio.FluidSynthStudio.metainfo.xml
        DESTINATION ${CMAKE_INSTALL_DATADIR}/metainfo)

include(CTest)
if(BUILD_TESTING)
    find_package(Qt6 6.4 REQUIRED COMPONENTS Test)
    qt_add_executable(scene_validation_tests
        tests/SceneValidationTests.cpp
        src/app/StudioController.cpp
        src/app/StudioControllerTracks.cpp
        src/app/StudioControllerMixer.cpp
        src/app/StudioControllerMidi.cpp
        src/app/StudioControllerScenes.cpp
        src/app/StudioControllerSceneValidation.cpp
        src/app/StudioControllerEngine.cpp
        src/app/StudioController.h
        src/audio/AudioFxProcessor.cpp
        src/audio/AudioFxProcessor.h
    )
    target_include_directories(scene_validation_tests PRIVATE
        ${CMAKE_CURRENT_SOURCE_DIR}/src)
    target_link_libraries(scene_validation_tests PRIVATE
        Qt6::Test Qt6::Widgets Qt6::Quick Qt6::QuickControls2
        PkgConfig::FLUIDSYNTH PkgConfig::ALSA)
    add_test(NAME scene_validation_tests COMMAND scene_validation_tests)

    qt_add_executable(audio_fx_tests
        tests/AudioFxProcessorTests.cpp
        src/audio/AudioFxProcessor.cpp
        src/audio/AudioFxProcessor.h)
    target_link_libraries(audio_fx_tests PRIVATE Qt6::Test PkgConfig::FLUIDSYNTH)
    add_test(NAME audio_fx_processor COMMAND audio_fx_tests)
    set_tests_properties(scene_validation_tests PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen")

    add_executable(fluidsynth_headless_test tests/FluidSynthHeadlessRender.cpp)
    target_link_libraries(fluidsynth_headless_test PRIVATE PkgConfig::FLUIDSYNTH)
    add_test(NAME fluidsynth_headless_render
        COMMAND fluidsynth_headless_test
            /usr/share/sounds/sf2/TimGM6mb.sf2
            ${CMAKE_CURRENT_BINARY_DIR}/fluidsynth-headless-render.wav)
endif()

set(CPACK_PACKAGE_NAME "fluidsynth-studio")
set(CPACK_PACKAGE_VENDOR "FluidSynth Studio Linux")
set(CPACK_PACKAGE_DESCRIPTION_SUMMARY "Workstation SoundFont MIDI para Linux")
set(CPACK_PACKAGE_VERSION ${PROJECT_VERSION})
set(CPACK_PACKAGE_CONTACT "https://github.com/rodolphofriedrich-gif/sf2")
set(CPACK_GENERATOR "DEB")
set(CPACK_DEBIAN_PACKAGE_MAINTAINER "FluidSynth Studio Linux")
set(CPACK_DEBIAN_PACKAGE_SHLIBDEPS ON)
set(CPACK_DEBIAN_PACKAGE_DEPENDS
    "qml6-module-qtquick, qml6-module-qtquick-controls, qml6-module-qtquick-layouts, qml6-module-qtqml-workerscript, qml6-module-qtquick-templates, qml6-module-qtquick-window, qt6-qpa-plugins")
include(CPack)
