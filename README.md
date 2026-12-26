# FluidSynth Studio Linux

Aplicativo desktop Qt 6/QML para tocar instrumentos SoundFont no Linux, usando uma instância própria da biblioteca FluidSynth instalada no sistema.

## Dependências

```bash
sudo apt install git cmake ninja-build g++ pkg-config qt6-base-dev qt6-declarative-dev qt6-qpa-plugins qml6-module-qtquick qml6-module-qtquick-controls qml6-module-qtquick-layouts qml6-module-qtqml-workerscript qml6-module-qtquick-templates qml6-module-qtquick-window libfluidsynth-dev libasound2-dev timgm6mb-soundfont
```

## Compilar e testar

```bash
git clone https://github.com/rodolphofriedrich-gif/sf2.git
cd sf2
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel
ctest --test-dir build --output-on-failure
./build/fluidsynth-studio
```

Para gerar um pacote Debian depois da compilação:

```bash
cpack --config build/CPackConfig.cmake -G DEB
```

A integração com o desktop instala o arquivo `.desktop`, o ícone SVG e os metadados AppStream.

## Recursos implementados (0.3.0)

- Instância própria do FluidSynth, isolada das outras aplicações.
- Carregamento de SoundFonts SF2/SF3 e seleção de presets.
- Mixer de 16 canais lógicos, com camadas de vários instrumentos no mesmo canal.
- Volume, PAN, Mute múltiplo e Solo exclusivo.
- Sends independentes de Reverb (CC91) e Chorus (CC93) por canal.
- Zonas de teclado por camada (key range), permitindo splits e sobreposições.
- Entrada MIDI por ALSA Sequencer, conexão individual de controladores e seleção de canal de destino.
- Atualização automática da lista de dispositivos ao conectar/remover portas MIDI (ALSA System Announce).
- Histórico dos dez eventos MIDI mais recentes para diagnóstico.
- Logs categorizados para motor FluidSynth, MIDI/ALSA e gerenciamento de cenas.
- Seleção de faixa de notas por instrumento dentro de um canal MIDI.
- Controle por canal do envio de Reverb e Chorus via CC91/CC93.
- Teclado virtual de duas oitavas para testar instrumentos sem controlador físico.
- Comando PANIC para interromper notas presas.
- Busca de SoundFonts e filtragem de presets.
- Salvamento atômico de cenas com validação de nomes e schema versionado (versões 0 a 2); cenas antigas continuam compatíveis.
- Renomear e duplicar cenas, além de importar/exportar JSON, com validação e gravação atômica.
- Arrastar e soltar arquivos SF2/SF3 na janela.
- Atalhos: Ctrl+S (nova cena), Ctrl+O (carregar SoundFont), Ctrl+L (motor), F5 (atualizar MIDI), Delete (excluir cena selecionada).
- Inicialização opcional por linha de comando: `--soundfont arquivo.sf2`, `--scene nome` e `--version`.
- Diálogo Sobre, tooltips em controles e avisos modais para falhas importantes.

## Organização da interface

A interface usa Qt Quick/QML e tema escuro grafite. Os tokens visuais ficam em `qml/StudioTheme.qml`; as telas são componentes independentes e `Main.qml` coordena navegação, diálogos, atalhos e arrastar/soltar.

A arquitetura atual ainda centraliza funções de áudio, MIDI, mixer e cenas em `StudioController`. A separação em serviços menores será feita incrementalmente, sem substituir a instância FluidSynth já funcional nem colocar chamadas concorrentes no motor de áudio sem uma estratégia de sincronização comprovada.

## Limitações conhecidas / próximos passos

- O carregamento de SoundFont ainda é síncrono; torná-lo assíncrono exige sincronização explícita com o ciclo de áudio.
- O polling MIDI atual foi mantido por estabilidade; a substituição por `QSocketNotifier` requer validar descritores e comportamento em diferentes backends ALSA.
- Os medidores RMS/peak por canal ainda não foram implementados. A interface não simula níveis de áudio.
- Delay, Compressor, edição real de timbre/NRPN, sends de efeitos por canal, key-split/zone, render WAV, playback de arquivos MIDI e MIDI clock ainda não estão implementados.
- Preferências persistentes e tradução completa PT/EN ainda não estão implementadas.
- Testes automatizados cobrem validação de nomes, renomeação/duplicação de cenas e renderização PCM estéreo headless de 1 segundo com SoundFont de referência; testes físicos de áudio/MIDI continuam necessários.

O aplicativo não modifica a instalação do FluidSynth nem as configurações globais de áudio/MIDI do sistema. Testes físicos com áudio e controladores continuam necessários para a validação final.
