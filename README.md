# FluidSynth Studio Linux

Aplicativo desktop Qt 6/QML para síntese SoundFont no Linux, usando a biblioteca FluidSynth instalada no sistema.

## Dependências

```bash
sudo apt install git cmake ninja-build g++ pkg-config qt6-base-dev qt6-declarative-dev libfluidsynth-dev libasound2-dev
```

## Compilar

```bash
git clone https://github.com/rodolphofriedrich-gif/sf2.git
cd sf2
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel
./build/fluidsynth-studio
```

## Organização da interface

A interface usa Qt Quick/QML e tema escuro grafite inspirado em estações de trabalho de áudio digital (DAWs). As cores e tokens visuais ficam em `qml/StudioTheme.qml`.

As telas são componentes independentes: Mixer MIDI, SoundFonts, Efeitos, Edição de timbre, Cenas, Áudio e MIDI e Configurações. A janela principal (`qml/Main.qml`) coordena navegação, estado compartilhado e diálogos. Cabeçalho, navegação, faixas de canal, potenciômetros e faders também são componentes reutilizáveis.

A estrutura detalhada e as convenções para novas telas estão em [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Estado

A versão 0.2.0 implementa inicialização isolada do FluidSynth, saída de áudio própria, carregamento SF2/SF3, listagem de presets, atribuição de várias camadas de instrumentos ao mesmo canal lógico, controles de mixer, efeitos globais e gerenciamento básico de cenas.

A entrada MIDI utiliza uma porta própria do ALSA Sequencer. Na tela **Áudio e MIDI**, o usuário pode atualizar a lista de portas de entrada, conectar ou desconectar cada controlador e direcionar cada dispositivo a um dos 16 canais lógicos do mixer. Os eventos de notas, controles e pitch bend são encaminhados para todas as camadas atribuídas ao canal de destino.

O aplicativo não modifica a instalação do FluidSynth nem as configurações globais de áudio/MIDI do sistema. A seleção de dispositivos MIDI é feita dentro do aplicativo. A validação física com teclado/controlador ainda é necessária.
