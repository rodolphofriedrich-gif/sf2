# FluidSynth Studio Linux

Aplicativo desktop Qt 6/QML para síntese SoundFont no Linux, usando a biblioteca FluidSynth instalada no sistema.

## Compilar
```bash
sudo apt install git cmake ninja-build g++ pkg-config qt6-base-dev qt6-declarative-dev libfluidsynth-dev
git clone https://github.com/rodolphofriedrich-gif/sf2.git
cd sf2
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel
./build/fluidsynth-studio
``

## Estado
A versão 0.2.0 implementa inicialização isolada do FluidSynth, saída de áudio própria, carregamento SF2/SF3, listagem de presets, seleção de programa por canal, controles de mixer em desenvolvimento, efeitos globais e gerenciamento básico de cenas. Consulte [docs/IMPLEMENTATION.md](docs/IMPLEMENTATION.md) para limitações conhecidas.

O aplicativo não modifica a instalação do FluidSynth nem configurações globais de áudio/MIDI. A entrada MIDI utiliza o driver ALSA Sequencer do FluidSynth, com conexão automática às fontes disponíveis. O ganho por canal é aplicado individualmente a todas as camadas. A validação física com teclado/controlador ainda é necessária.
