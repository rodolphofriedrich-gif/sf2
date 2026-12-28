# Arquitetura do FluidSynth Studio Linux

## Camadas

### Interface (Qt Quick / QML)
Responsável por apresentação, navegação, acessibilidade e interação. A interface não chama a API FluidSynth diretamente.

A interface é organizada em componentes reutilizáveis:

- `Main.qml`: janela principal, navegação entre telas e diálogos globais.
- `StudioTheme.qml`: paleta, tipografia e tokens visuais compartilhados.
- `StudioHeader.qml`: cabeçalho e estado do motor.
- `StudioNavigation.qml`: navegação lateral.
- `MixerPage.qml`, `SoundFontsPage.qml`, `EffectsPage.qml`, `TimbrePage.qml`, `ScenesPage.qml`, `AudioMidiPage.qml` e `SettingsPage.qml`: telas independentes.
- `MidiChannelStrip.qml`: faixa reutilizável de canal MIDI.
- `StudioKnob.qml` e `StudioFader.qml`: controles visuais reutilizáveis.

As telas recebem explicitamente `appWindow`, `studio` e `theme`. A janela principal mantém o estado compartilhado e expõe funções para abrir diálogos, evitando referências diretas a IDs de componentes que estão fora do escopo da tela.

### Aplicação e casos de uso
Coordena ações como carregar SoundFont, selecionar preset, conectar MIDI e alterar parâmetros. Expõe modelos e propriedades para QML.

### Domínio
Representa canais, partes, instrumentos, SoundFonts, presets, roteamento e configurações sem depender de Qt ou FluidSynth sempre que possível.

### Adaptadores
- **FluidSynthAdapter:** encapsula criação, configuração, eventos e destruição do sintetizador.
- **MidiBackend:** descoberta, conexão e recebimento de eventos MIDI.
- **AudioConfiguration:** enumera e valida opções de driver, dispositivo e buffer.

### Infraestrutura
Persistência de preferências, logs, diagnóstico e integração com o sistema operacional.

## Regras para o motor

- Uma única autoridade controla o ciclo de vida da instância FluidSynth.
- A interface nunca mantém ponteiros para objetos nativos do motor.
- Mudanças estruturais (carregar/remover SoundFont, trocar driver ou reiniciar) são operações coordenadas fora da thread de áudio.
- Controles em tempo real usam caminho seguro e limitado; parâmetros não suportados são desabilitados ou claramente identificados.
- O fechamento deve interromper entradas, finalizar o processamento e liberar recursos em ordem definida.
- O aplicativo não deve iniciar automaticamente um segundo servidor ou processo FluidSynth sem necessidade.

## MIDI e canais

A entrada MIDI e a estrutura interna de partes/canais são modeladas separadamente. Múltiplas camadas podem receber os eventos direcionados ao mesmo canal lógico. O mapeamento por dispositivo é configurado na tela Áudio e MIDI.

## Áudio

A seleção entre ALSA, JACK e PipeWire deve ser baseada em disponibilidade real, não em opções fictícias na interface.

## Concorrência

A thread de interface não deve bloquear esperando o motor. Operações demoradas terão estado assíncrono e retorno de erro explícito. A thread de áudio não deve acessar QML, arquivos, rede ou locks de longa duração.

## Convenções para novas telas

1. Criar um componente QML independente em `qml/`.
2. Receber dependências por propriedades explícitas, evitando acessar IDs internos de outros componentes.
3. Manter estado de navegação e diálogos globais em `Main.qml`; estado estritamente local deve ficar na tela.
4. Registrar o novo arquivo em `QML_FILES` no `CMakeLists.txt`.
5. Não implementar parâmetros visuais como se fossem funcionais sem conexão com o controlador real.


## Cadeia DSP master

O `AudioFxProcessor` é executado dentro do callback de síntese de `new_fluid_audio_driver2()`. Ele chama `fluid_synth_process()` na thread de síntese, soma os retornos estéreo de Reverb/Chorus aos canais secos e aplica o processamento DSP master antes do áudio seguir para o backend configurado pelo FluidSynth. Não há segundo dispositivo de áudio nem mudança nas configurações globais do sistema.

Os parâmetros que podem ser alterados pela interface são publicados em `std::atomic`, evitando mutexes, alocações e chamadas de UI na thread de áudio. Os buffers do Delay são pré-alocados na construção do processador. O estado temporal dos filtros, detector de envelope e Delay pertence exclusivamente à thread de síntese. A leitura dos medidores usa valores atômicos.

A cadeia atual é master estéreo. Os canais de áudio de cada faixa ainda são somados pelo FluidSynth antes do processamento externo; portanto, EQ, Gate, Compressor, Drive, Delay e largura estéreo são globais. Reverb e Chorus continuam com os envios por faixa já suportados pelo motor.


## Organização do controlador

As implementações de `StudioController` foram divididas em unidades de compilação por responsabilidade, mantendo a API Qt/QML e o estado compartilhado da classe:
- `StudioController.cpp`: construção, ciclo de vida e utilitários comuns.
- `StudioControllerEngine.cpp`: motor FluidSynth, SoundFonts e efeitos.
- `StudioControllerMidi.cpp`: entrada MIDI, roteamento e eventos.
- `StudioControllerTracks.cpp`: faixas, camadas, mixagem e presets.
- `StudioControllerScenes.cpp`: validação, persistência, importação e exportação de cenas.

O painel Master DSP também foi isolado em `MasterFxPanel.qml`; os controles reutilizáveis permanecem em componentes próprios.
