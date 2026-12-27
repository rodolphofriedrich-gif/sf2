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

## Modelo do mixer — versão 0.4.0

O mixer agora trabalha com **faixas**, e não mais com um canal MIDI fixo por strip.

- O projeto inicia com 8 faixas e permite criar, duplicar ou excluir faixas até o limite de 16.
- Cada faixa recebe um canal MIDI de entrada (MIDI 1 a 16) ou **Todos**.
- Mais de uma faixa pode receber o mesmo canal MIDI.
- As até 16 faixas ficam empilhadas verticalmente em uma lista com rolagem, sem paginação.
- Cada faixa possui nome, volume, pan, mute, solo, Reverb, Chorus e Panic individual.
- Cada faixa pode conter várias camadas de instrumentos SoundFont.
- Cada instrumento possui volume, pan, mute, solo, zona de teclado e trim individual de Reverb/Chorus.
- Fader de faixa e volume do instrumento são multiplicados. O pan efetivo combina o pan da faixa com o deslocamento do instrumento.
- As faixas são linhas horizontais com colunas alinhadas, seleção visual e LED de atividade MIDI real por canal recebido.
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
- Carregamento de SoundFonts SF2/SF3 e seleção de presets.
- Teclado virtual de duas oitavas para testar instrumentos.
- Detecção automática de conexão e remoção de portas MIDI pelo ALSA System Announce.
- Roteamento de channel aftertouch e polyphonic key pressure para faixas/camadas compatíveis com o canal e a zona de teclas.
- Histórico dos dez eventos MIDI mais recentes e logs categorizados.
- Botão PANIC global e Panic por faixa.
- Busca de SoundFonts e presets.
- Arrastar e soltar SF2/SF3 na janela e abertura por linha de comando.
- Cenas com salvamento atômico, renomeação, duplicação, importação e exportação.
- Integração com o desktop Linux, ícone SVG, metadados AppStream e pacote DEB.

## Cenas e compatibilidade

O schema atual é a versão 3 e salva faixas, canais de entrada, camadas e todos os parâmetros independentes.

Cenas anteriores (sem versão e schemas 1 e 2) são migradas automaticamente para 16 faixas: cada canal antigo vira uma faixa, mantendo volume, pan, mute, solo, sends e instrumentos. Os novos controles por instrumento recebem valores neutros para preservar a mixagem anterior.

O formato e as regras estão em [docs/TRACK_MIXER.md](docs/TRACK_MIXER.md).

## Organização da interface

A interface usa Qt Quick/QML e tema escuro grafite/âmbar. O workspace elimina a sidebar e divide a área em Track Stack vertical à esquerda (aproximadamente 62%) e Inspector/Rack à direita (aproximadamente 38%). O Inspector reúne instrumento/timbre, efeitos, cenas, SoundFonts/presets, áudio/MIDI e configurações em seções recolhíveis. O Master e o Panic global ficam no cabeçalho; teclado virtual e atividade MIDI recente ficam no rodapé. O LED de faixa indica atividade MIDI, não nível de áudio.

O `StudioController` ainda concentra o estado do motor, MIDI, mixagem e cenas. A extração em serviços menores permanece planejada, mas não é feita junto desta mudança para reduzir o risco de regressões no áudio em tempo real.

## Limitações conhecidas

- O carregamento de SoundFont continua síncrono.
- O polling MIDI ALSA foi mantido por estabilidade.
- Não há medidores RMS/Peak reais por faixa nem medidor L/R do Master; a interface não recebe esses níveis do caminho de áudio.
- Seleção de dispositivo de saída, taxa de amostragem e buffer ainda não estão expostos no Inspector.
- Delay, Compressor, edição de timbre por NRPN, MIDI Learn, playback de arquivos MIDI, MIDI Clock/MTC e render WAV no aplicativo ainda não estão implementados.
- Preferências persistentes e tradução completa PT/EN ainda não estão implementadas.

O aplicativo não altera a instalação global do FluidSynth nem as configurações de áudio/MIDI do sistema, Qsynth ou REAPER.
