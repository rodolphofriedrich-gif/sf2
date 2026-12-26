#include <fluidsynth.h>

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <vector>

namespace {
void writeU16(std::ofstream &file, std::uint16_t value)
{
    const char bytes[2] = {
        static_cast<char>(value & 0xff),
        static_cast<char>((value >> 8) & 0xff)
    };
    file.write(bytes, sizeof(bytes));
}

void writeU32(std::ofstream &file, std::uint32_t value)
{
    const char bytes[4] = {
        static_cast<char>(value & 0xff),
        static_cast<char>((value >> 8) & 0xff),
        static_cast<char>((value >> 16) & 0xff),
        static_cast<char>((value >> 24) & 0xff)
    };
    file.write(bytes, sizeof(bytes));
}

bool writeWaveFile(const std::filesystem::path &path,
                   const std::vector<float> &left,
                   const std::vector<float> &right)
{
    if (left.size() != right.size() || left.empty())
        return false;

    const std::uint32_t dataBytes = static_cast<std::uint32_t>(left.size() * 2 * sizeof(std::int16_t));
    std::ofstream file(path, std::ios::binary);
    if (!file)
        return false;

    file.write("RIFF", 4);
    writeU32(file, 36 + dataBytes);
    file.write("WAVEfmt ", 8);
    writeU32(file, 16);
    writeU16(file, 1);       // PCM
    writeU16(file, 2);       // stereo
    writeU32(file, 44100);
    writeU32(file, 44100 * 2 * sizeof(std::int16_t));
    writeU16(file, 2 * sizeof(std::int16_t));
    writeU16(file, 16);
    file.write("data", 4);
    writeU32(file, dataBytes);

    for (std::size_t i = 0; i < left.size(); ++i) {
        const auto convert = [](float sample) {
            const float clipped = std::clamp(sample, -1.0f, 1.0f);
            return static_cast<std::int16_t>(std::lround(clipped * 32767.0f));
        };
        writeU16(file, static_cast<std::uint16_t>(convert(left[i])));
        writeU16(file, static_cast<std::uint16_t>(convert(right[i])));
    }

    file.flush();
    return file.good();
}
}

int main(int argc, char *argv[])
{
    if (argc != 3) {
        std::cerr << "Usage: fluidsynth_headless_test <soundfont.sf2> <output.wav>\n";
        return 2;
    }

    fluid_settings_t *settings = new_fluid_settings();
    if (!settings)
        return 3;

    fluid_settings_setnum(settings, "synth.sample-rate", 44100.0);
    fluid_settings_setint(settings, "synth.polyphony", 64);
    fluid_settings_setint(settings, "synth.midi-channels", 16);
    fluid_settings_setnum(settings, "synth.gain", 0.8);

    fluid_synth_t *synth = new_fluid_synth(settings);
    if (!synth) {
        delete_fluid_settings(settings);
        return 4;
    }

    const int soundFontId = fluid_synth_sfload(synth, argv[1], 1);
    if (soundFontId < 0 ||
        fluid_synth_program_select(synth, 0, soundFontId, 0, 0) != FLUID_OK ||
        fluid_synth_noteon(synth, 0, 60, 100) != FLUID_OK) {
        delete_fluid_synth(synth);
        delete_fluid_settings(settings);
        std::cerr << "Failed to load SoundFont or start test note\n";
        return 5;
    }

    constexpr std::size_t frames = 44100;
    std::vector<float> left(frames, 0.0f);
    std::vector<float> right(frames, 0.0f);
    const int renderResult = fluid_synth_write_float(
        synth, static_cast<int>(frames),
        left.data(), 0, 1, right.data(), 0, 1);
    fluid_synth_noteoff(synth, 0, 60);

    float peak = 0.0f;
    for (std::size_t i = 0; i < frames; ++i) {
        peak = std::max(peak, std::abs(left[i]));
        peak = std::max(peak, std::abs(right[i]));
    }

    const std::filesystem::path outputPath(argv[2]);
    const bool waveWritten = renderResult == FLUID_OK &&
                             peak > 0.001f &&
                             writeWaveFile(outputPath, left, right);
    const std::uintmax_t expectedSize = 44 + frames * 2 * sizeof(std::int16_t);
    const bool sizeValid = waveWritten &&
                           std::filesystem::file_size(outputPath) == expectedSize;

    delete_fluid_synth(synth);
    delete_fluid_settings(settings);

    if (!sizeValid) {
        std::cerr << "Headless render failed; peak=" << peak
                  << " renderResult=" << renderResult << '\n';
        return 6;
    }

    std::cout << "Rendered 1 second of non-silent stereo PCM to "
              << outputPath << " (peak=" << peak << ")\n";
    return 0;
}
