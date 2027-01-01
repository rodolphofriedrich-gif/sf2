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

Para gerar o pacote Debian:

```bash
cpack --config build/CPackConfig.cmake -G DEB
```

## Modelo do mixer — versão 0.5.0 (em desenvolvimento)

O mixer agora trabalha com **faixas**, e não mais com um canal MIDI fixo por strip.

- O projeto inicia com 8 faixas e permite criar, duplicar ou excluir faixas até o limite de 16.
- Cada faixa recebe um canal MIDI de entrada (MIDI 1 a 16) ou **Todos**.
- Mais de uma faixa pode receber o mesmo canal MIDI.
- As até 16 faixas ficam empilhadas verticalmente em uma lista com rolagem, sem paginação.
- Cada faixa possui nome, volume, pan, mute, solo, Reverb, Chorus e Panic individual.
- Cada faixa pode conter várias camadas de instrumentos SoundFont.
- Cada instrumento possui volume, pan, mute, solo, zona de teclado e trim individual de Reverb/Chorus.
- Fader de faixa e volume do instrumento são multiplicados. O pan efetivo combina o pan da faixa com o deslocamento do instrumento.
- Cada faixa usa duas linhas: identificação/MIDI/instrumento na primeira; PAN, envios, M/S/PANIC e volume na segunda. Nome e SoundFont usam reticências e dica com o conteúdo completo.
- A interface usa paleta grafite/violeta, seleção visual com barra lateral colorida e LED de atividade MIDI por canal recebido.
- O solo de faixa é exclusivo; o solo de instrumento atua somente dentro da faixa correspondente.

### Fórmulas de mixagem

- Volume efetivo = volume da faixa × volume do instrumento, respeitando mute e solo.
- Pan efetivo = clamp(pan da faixa + pan do instrumento − 0,5).
- Reverb efetivo = clamp(Reverb da faixa + trim do instrumento − 64).
- Chorus efetivo = clamp(Chorus da faixa + offset do instrumento).

O trim de Reverb em 64 e o offset de Chorus em 0 são neutros. Assim, é possível ajustar os efeitos no instrumento sem perder o controle geral da faixa.

### Roteamento MIDI

Cada porta ALSA pode seguir os canais enviados pelo controlador ou aplicar um canal de roteamento forçado. Depois dessa etapa, todas as faixas configuradas para receber o canal correspondente recebem o mesmo evento.

CC7 e CC10 recebidos do controlador atualizam o volume e o pan das faixas que recebem aquele canal. Os demais controles compatíveis são encaminhados às camadas correspondentes.

## Outros recursos

- Instância própria do FluidSynth, isolada das outras aplicações.
- Salvamento automático da última sessão e restauração na próxima abertura, incluindo SoundFonts carregados, instrumentos/camadas, mixagem, efeitos, rotas MIDI e workspace selecionado.
- Botões de reset por área: mixer, camada de instrumento, envelope, filtro, LFO, Reverb/Chorus, DSP master, volume MASTER e roteamento MIDI.
- Carregamento de SoundFonts SF2/SF3, filtro de presets e atribuição à camada ativa, com opção de adicionar uma nova camada ou substituir a camada selecionada.
- Teclado virtual de duas oitavas para testar instrumentos.
- Detecção automática de conexão e remoção de portas MIDI pelo ALSA System Announce.
- Roteamento de channel aftertouch e polyphonic key pressure para faixas/camadas compatíveis com o canal e a zona de teclas.
- Histórico dos dez eventos MIDI mais recentes e logs categorizados.
- Botão PANIC global e Panic por faixa.
- Busca de SoundFonts e presets.
- Edição numérica direta de todos os parâmetros de mixagem, síntese e efeitos, com validação, limites, unidades e ajuste pelo controle deslizante.
- Edição por camada de ADSR de amplitude e filtro, cutoff/resonância low-pass SF2, envelope de filtro, vibrato, transposição e fine tune.
- Reverb e Chorus globais com parâmetros reais do motor FluidSynth (room size/damping/width/level; voices/level/rate/depth/waveform).
- Arrastar e soltar SF2/SF3 na janela e abertura por linha de comando.
- Cenas com salvamento atômico, renomeação, duplicação, importação e exportação.
- Integração com o desktop Linux, ícone SVG, metadados AppStream e pacote DEB.

## Cenas e compatibilidade

O schema atual é a versão 5 e salva faixas, canais de entrada, camadas, parâmetros de síntese por camada e parâmetros da cadeia DSP master.

Cenas anteriores (sem versão e schemas 1 a 4) continuam compatíveis. Os controles novos recebem valores neutros ao migrar, preservando a mixagem original.

O formato e as regras estão em [docs/TRACK_MIXER.md](docs/TRACK_MIXER.md).

## Organização da interface

A interface usa Qt Quick/QML e tema escuro grafite/violeta. A navegação principal é organizada em seis workspaces de tela inteira: Mixer, Som/Camada, FX & Master, SoundFonts, Áudio & MIDI e Projeto. Cada workspace é um componente QML independente, com cartões em grade responsiva e reutilização dos painéis e controles existentes. A barra de contexto global mantém a faixa, camada e canal MIDI selecionados; o cabeçalho reúne navegação, estado do motor, medidor master estéreo Peak/RMS por canal e indicador de clip. O rodapé mantém teclado virtual, canal e atividade MIDI recente. O Mixer preserva as faixas e seus controles de mixagem.

O `StudioController` ainda concentra o estado do motor, MIDI, mixagem e cenas. A extração em serviços menores permanece planejada, mas não é feita junto desta mudança para reduzir o risco de regressões no áudio em tempo real.

## Limitações conhecidas

- O carregamento de SoundFont continua síncrono.
- O polling MIDI ALSA foi mantido por estabilidade.
- Não há medidores RMS/Peak independentes por faixa; o medidor master fornece Peak e RMS separados para os canais L/R.
- Seleção de dispositivo de saída, taxa de amostragem e buffer ainda não estão expostos na área Áudio & MIDI.
- O filtro atualmente é o low-pass nativo do SoundFont; high-pass, band-pass e notch não estão disponíveis neste caminho.
- MIDI Learn, playback de arquivos MIDI, MIDI Clock/MTC e render WAV no aplicativo ainda não estão implementados.
- A cadeia DSP externa (EQ, filtros, Gate, Compressor, Drive, Delay, estéreo e Limiter) atua no master estéreo; processamento independente por faixa ainda não existe.
- O medidor L/R do Master está implementado no cabeçalho; os medidores RMS/Peak por faixa continuam pendentes.
- A seleção de dispositivo de saída, taxa de amostragem e buffer pela interface, atalhos configuráveis e tradução completa PT/EN ainda não estão implementados. A última sessão salva a configuração de instrumentos e processamento, mas mantém o backend de áudio padrão do sistema.

O aplicativo não altera a instalação global do FluidSynth nem as configurações de áudio/MIDI do sistema, Qsynth ou REAPER.


## Processamento de áudio master

O motor usa o callback `new_fluid_audio_driver2()` do FluidSynth para renderizar o sintetizador e aplicar uma cadeia DSP no fluxo estéreo antes de enviá-lo ao backend de áudio configurado no sistema. Isso mantém o backend de saída existente e não altera as configurações globais do PipeWire, PulseAudio ou ALSA.

A cadeia master inclui EQ de três bandas, filtros passa-altas e passa-baixas, Noise Gate, compressor, saturação/Drive, Delay estéreo, largura estéreo, ganho de entrada/saída, limiter de pico e medidores Peak/RMS. Reverb e Chorus continuam usando os processadores nativos do FluidSynth. Os parâmetros DSP são armazenados nas cenas (schema v5).

Nesta etapa, os processadores externos atuam no master estéreo. O processamento independente por faixa ou instrumento depende de barramentos de áudio separados e permanece fora deste primeiro estágio.


## Diretrizes de interação e acessibilidade

Os controles principais usam áreas de interação ampliadas, valores visíveis e ajustes incrementais. Os critérios de tamanho de alvo, legibilidade e orientação dos sliders estão documentados em [docs/INTERACTION_GUIDELINES.md](docs/INTERACTION_GUIDELINES.md).
