# Arquitetura do mixer por faixas

## Conceitos

`Track` representa uma faixa visível no mixer. Ela possui um nome, um canal MIDI de entrada ou o valor -1 (Todos), controles de faixa e uma lista de instrumentos.

`InstrumentLayer` representa um preset SoundFont carregado em um canal interno exclusivo do FluidSynth. O canal interno é alocado entre 16 e 255, permitindo controlar separadamente cada camada.

- A aplicação inicia com oito faixas.
- O máximo atual é dezesseis faixas, empilhadas verticalmente em uma lista com rolagem.
- O máximo de camadas simultâneas continua limitado pelos 240 canais internos reservados de 16 a 255.
- IDs das faixas são estáveis durante a sessão e são armazenados nas cenas.

## Roteamento

1. A porta ALSA é identificada pelo par cliente/porta.
2. O controlador pode preservar o canal MIDI enviado ou forçar um canal 1–16.
3. O evento é entregue a cada faixa cujo `midiChannel` corresponde ao canal efetivo ou esteja configurado como -1 (Todos).
4. Cada instrumento da faixa aplica sua zona `lowKey..highKey`.
5. Notas, note-off, CCs, pitch bend, channel aftertouch e polyphonic key pressure são encaminhados às camadas. A pressão por nota respeita a zona de teclas.

Duas ou mais faixas podem ouvir o mesmo canal MIDI. Isso permite que seus faders, panoramas, mutes, solos e sends sejam independentes.

CC7 e CC10 do controlador atualizam os parâmetros da faixa (volume e pan) em todas as faixas que recebem aquele canal. CC91 e CC93 atualizam os sends-base da faixa. Outros CCs são encaminhados às camadas.

## Mixagem

Para cada camada:

```text
qualquerFaixaSolo = existe faixa com solo
qualquerInstrumentoSolo = existe instrumento solo nesta faixa

silenciada = faixa.muted
          ou (qualquerFaixaSolo e não faixa.solo)
          ou instrumento.muted
          ou (qualquerInstrumentoSolo e não instrumento.solo)

volumeEfetivo = silenciada ? 0 : clamp(faixa.volume * instrumento.volume, 0, 1)
panEfetivo = clamp(faixa.pan + (instrumento.pan - 0.5), 0, 1)
reverbEfetivo = clamp(faixa.reverbSend + (instrumento.reverbSend - 64), 0, 127)
chorusEfetivo = clamp(faixa.chorusSend + instrumento.chorusSend, 0, 127)
```

O solo de faixa é exclusivo entre faixas. O solo de instrumento é exclusivo entre camadas da mesma faixa. Mute permanece independente e tem precedência sobre solo.

O trim de Reverb 64 é neutro; o offset de Chorus 0 é neutro. Os sends-base da faixa são combinados com os ajustes locais da camada.

## Cenas e migração

- Schema 0: cena anterior à versão explicitada.
- Schema 1: cenas antigas com arrays do mixer e camadas.
- Schema 2: versão atual anterior ao modelo Track, incluindo zonas de teclas e sends por canal.
- Schema 3: modelo de faixas e instrumentos independentes.

Ao carregar schemas 0–2, os dezesseis canais antigos são convertidos em dezesseis faixas. Volume, pan, mute, solo, sends, instrumentos, SoundFonts e zonas são preservados. Os instrumentos recebem volume 1.0, pan 0.5, mute/solo desligados, trim de Reverb 64 e offset de Chorus 0. Isso preserva o comportamento do mixer legado.

As cenas novas salvam IDs, nomes, canais de entrada, estado da faixa e parâmetros individuais das camadas. A gravação continua usando `QSaveFile`.

## Interface

- `Main.qml`: workspace proporcional, com aproximadamente 62% para o Track Stack e 38% para o Inspector; a sidebar de páginas foi removida.
- `MixerPage.qml`: lista vertical de faixas, seleção, criação/duplicação/exclusão, reset e teclado virtual no rodapé.
- `MidiTrackStrip.qml`: linha horizontal com colunas alinhadas, canal MIDI, camadas, PAN, sends, M/S/PANIC, fader com escala em dB e LED de atividade MIDI baseado nos eventos recentes.
- `StudioInspector.qml` e `InspectorSection.qml`: rack único com seções recolhíveis para instrumento/timbre, efeitos, cenas, SoundFonts/presets, áudio/MIDI e configurações.
- `InstrumentLayerPopup.qml`: editor avançado opcional da camada; os principais ajustes também estão disponíveis diretamente no Inspector.
- `StudioHeader.qml`: estado do motor, controle Master e Panic global.

## Limites de medição

O LED de cada faixa indica atividade MIDI recente quando o evento corresponde ao canal recebido pela faixa. Ele não é um medidor de áudio. RMS/Peak real por faixa e medidores L/R do Master continuam pendentes porque o caminho de áudio ainda não expõe esses níveis à interface.

## Restrições deliberadas

O ciclo de áudio e o polling ALSA permanecem no mesmo desenho da versão validada. Não foram introduzidas threads concorrentes nem carregamento assíncrono, porque o estado de cada canal FluidSynth precisa permanecer sincronizado com as vozes ativas. A extração do controller em serviços menores será feita separadamente.
