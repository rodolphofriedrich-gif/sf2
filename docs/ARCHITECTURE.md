# Arquitetura do FluidSynth Studio Linux

## Estrutura atual — versão 0.5.0 em desenvolvimento

Aplicativo desktop Qt 6/QML. A interface conversa com `StudioController`; somente o controlador acessa ALSA e a API FluidSynth. O processamento master está isolado em `AudioFxProcessor`.

### Interface QML

- `Main.qml`: janela principal, estado global, persistência de workspace e diálogos.
- `StudioHeader.qml`: navegação das seis áreas, estado do motor, PANIC e medidor master.
- `MixerPage.qml` e `MidiTrackStrip.qml`: mixer, faixas e camadas.
- `SoundLayerWorkspace.qml`: instrumento, envelope, filtro e LFO em grade responsiva.
- `FxMasterWorkspace.qml`: Reverb/Chorus globais e Master DSP.
- `SoundFontsWorkspace.qml`: biblioteca SF2/SF3, filtro de presets e atribuição à camada.
- `AudioMidiWorkspace.qml`: dispositivos MIDI, conexões e roteamento.
- `ProjectWorkspace.qml`: cenas, snapshots e configurações do estúdio.
- `InstrumentEditorPanel.qml`, `EnvelopePanel.qml`, `FilterPanel.qml`, `LfoPanel.qml`: painéis de síntese por camada.
- `EffectsRackPanel.qml`, `MasterFxPanel.qml`, `ScenesPanel.qml`, `AudioMidiPanel.qml`, `StudioSettingsPanel.qml`: painéis especializados reutilizados pelos workspaces.
- `EditableValueSlider.qml`, `AudioFxControl.qml`, `MasterMeterChannel.qml`: campo numérico/slider, controle DSP e medição estéreo.
- `StudioKnob.qml`, `StudioFader.qml`, `StudioDragArea.qml`: controles de interação reutilizáveis.
- `InstrumentLayerPopup.qml`, `InspectorSection.qml`, `StudioTheme.qml`, `StudioScrollBar.qml`, `OnScreenKeyboard.qml`: componentes de apoio.

As telas recebem dependências por propriedades explícitas. IDs locais não devem ser acessados de outros componentes.

### Controlador C++

`StudioController` continua sendo a fachada Qt/QML e mantém o estado de faixas, camadas, MIDI, SoundFonts e cenas. Para reduzir o arquivo monolítico sem alterar a API pública, as implementações foram distribuídas por responsabilidade:

- `StudioController.cpp`: construção, ciclo de vida e utilitários comuns.
- `StudioControllerEngine.cpp`: ciclo de vida do FluidSynth, SoundFonts, presets globais e efeitos nativos.
- `StudioControllerMidi.cpp`: descoberta/conexão ALSA, roteamento e eventos MIDI.
- `StudioControllerTracks.cpp`: criação/remoção/duplicação de faixas, presets e camadas.
- `StudioControllerMixer.cpp`: estado de mixagem, Mute/Solo, envios, volume, PAN e aplicação de síntese por camada.
- `StudioControllerScenes.cpp`: captura, aplicação, importação/exportação e persistência de cenas.
- `StudioControllerSceneValidation.cpp`: validação de nomes e schema JSON.

A divisão atual é por unidade de compilação: os módulos ainda compartilham o estado privado da classe `StudioController`. Uma extração futura para serviços independentes deve ser feita com testes de contrato e sem duplicar a autoridade do motor.

### Áudio

`AudioFxProcessor` é executado no callback de síntese de `new_fluid_audio_driver2()`. Chama `fluid_synth_process()`, soma os retornos estéreo de Reverb/Chorus e aplica DSP master antes da saída. Não cria um segundo dispositivo de áudio nem altera as configurações globais do sistema.

Os parâmetros editáveis são publicados por `std::atomic`; os buffers do Delay são pré-alocados. O estado temporal dos filtros, envelopes e Delay pertence à thread de síntese. O processamento EQ, Gate, Compressor, Drive, Delay, largura estéreo e Limiter é global no master; Reverb e Chorus são globais no FluidSynth e recebem valores de envio por faixa e offsets por camada. Os medidores Peak/RMS do master são calculados separadamente para L/R e publicados por propriedades atômicas.

### Persistência da última sessão

O `StudioController` mantém uma sessão automática em `QStandardPaths::AppDataLocation/last-session.json`. O arquivo é gravado de forma atômica com debounce após alterações no mixer, camadas, SoundFonts, parâmetros de síntese, master, efeitos, roteamento MIDI e seleção de módulo/faixa/camada.

Na abertura normal, o aplicativo inicia sua instância FluidSynth, recarrega os SoundFonts dos caminhos salvos, aplica o snapshot da sessão e tenta restabelecer as rotas MIDI por nome de dispositivo. Se um arquivo SoundFont não existir mais, a restauração continua com os arquivos disponíveis. Argumentos explícitos de linha de comando (`--soundfont`, `--scene` ou arquivos posicionais) prevalecem sobre a restauração automática.

### MIDI, faixas e camadas

- O mixer suporta até 16 faixas.
- Uma faixa pode receber um canal MIDI específico ou todos os canais.
- Várias camadas de instrumento podem compartilhar o mesmo canal lógico; cada camada recebe um canal interno do FluidSynth.
- Solo de faixa é exclusivo entre faixas; Solo de camada é exclusivo dentro da faixa. Mute pode ser aplicado independentemente.
- A remoção de camada libera sua posição lógica e atualiza a seleção para uma camada ainda válida.

## Regras de manutenção

1. A interface nunca mantém ponteiros para objetos nativos do motor.
2. Mudanças estruturais no FluidSynth devem respeitar o ciclo de vida da thread de áudio.
3. O callback de áudio não deve acessar QML, arquivos, rede ou operações bloqueantes.
4. Parâmetros não suportados não devem aparecer como controles funcionais.
5. Novos componentes QML devem ser registrados em `QML_FILES` no `CMakeLists.txt`.
6. Toda nova fonte C++ deve ser registrada nos alvos do aplicativo e dos testes que a utilizam.

## Arquivos antigos removidos

Foram removidas telas QML de uma arquitetura anterior (`AudioMidiPage`, `EffectsPage`, `MidiChannelStrip`, `ScenesPage`, `SettingsPage`, `SoundFontsPage`, `TimbrePage` e `StudioNavigation`). Elas não eram registradas no módulo QML nem utilizadas pela janela principal.

## Interface e acessibilidade

As medidas de alvos, tamanhos de fontes, controles e referências normativas estão documentadas em [INTERACTION_GUIDELINES.md](INTERACTION_GUIDELINES.md).
