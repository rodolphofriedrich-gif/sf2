# Arquitetura do mixer por faixas

## Conceitos

`Track` representa uma faixa visível no mixer. Ela possui nome, canal MIDI de entrada ou -1 (Todos), controles de faixa e uma lista de instrumentos.

`InstrumentLayer` representa um preset SoundFont carregado em um canal interno exclusivo do FluidSynth. O canal interno é alocado entre 16 e 255.

- O aplicativo inicia com oito faixas.
- O máximo atual é dezesseis faixas, empilhadas verticalmente com rolagem.
- O máximo de camadas simultâneas é limitado pelos 240 canais internos de 16 a 255.
- IDs das faixas são estáveis durante a sessão e são armazenados nas cenas.

## Roteamento

1. A porta ALSA é identificada pelo par cliente/porta.
2. O controlador preserva o canal recebido ou força um canal 1–16.
3. O evento é entregue a cada faixa cujo `midiChannel` corresponde ao canal efetivo ou esteja configurado como -1 (Todos).
4. Cada instrumento aplica sua zona `lowKey..highKey`.
5. Notas, note-off, CCs, pitch bend, channel aftertouch e polyphonic key pressure são encaminhados às camadas.

Duas ou mais faixas podem ouvir o mesmo canal MIDI. Assim, seus faders, panoramas, mutes, solos e sends permanecem independentes.

CC7 e CC10 atualizam volume e PAN das faixas que recebem aquele canal. CC91 e CC93 atualizam os sends-base. Outros CCs compatíveis são encaminhados às camadas.

## Mixagem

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

Solo de faixa é exclusivo entre faixas. Solo de instrumento é exclusivo entre camadas da mesma faixa. Mute é independente e tem precedência sobre Solo.

O trim de Reverb 64 é neutro; o offset de Chorus 0 é neutro.

## Cenas e migração

O schema atual é **v5**. A validação aceita cenas sem versão (v0) e versões 1 a 5.

- Schema 0–2: layouts legados por canal; são convertidos para faixas.
- Schema 3: modelo de faixas e camadas.
- Schema 4: acrescenta parâmetros de síntese individuais por camada (ADSR de amplitude/filtro, low-pass, vibrato, transposição e afinação) e parâmetros globais detalhados de Reverb/Chorus.
- Schema 5: acrescenta o estado da cadeia DSP master (habilitação e parâmetros de EQ, filtros, Gate, Compressor, Drive, Delay, largura e Limiter).

Ao migrar cenas antigas, parâmetros novos recebem valores neutros ou defaults compatíveis, preservando a mixagem anterior. A gravação usa `QSaveFile`.

## Controles de síntese por camada

Cada camada mantém offsets próprios dos geradores SF2, aplicados ao canal FluidSynth privado por `fluid_synth_set_gen`:
- Envelope de amplitude: Attack/Decay/Release como multiplicadores relativos ao SF2 e Sustain como atenuação adicional em dB.
- Envelope de modulação do filtro: Attack/Decay/Release relativos e Sustain como percentual remanescente de modulação.
- Filtro low-pass SF2: cutoff aproximado, ressonância em centibels e amount do envelope em cents.
- Vibrato nativo: escala de rate e profundidade em cents.
- Transposição em semitons e fine tune em cents.

A frequência de cutoff é uma referência aproximada: `fluid_synth_set_gen` aplica offset ao valor base de cada zona SoundFont.

## Cadeia DSP master

O `AudioFxProcessor` processa o sinal estéreo master no callback de áudio. EQ, filtros HP/LP, Noise Gate, Compressor, Drive, Delay, largura estéreo, ganho e Limiter são externos ao FluidSynth e atuam depois da soma das faixas. Peak/RMS são medidos no master estéreo.

Reverb e Chorus continuam nos processadores nativos do FluidSynth, com sends por faixa/camada. DSP independente por faixa ou instrumento depende de barramentos separados e ainda não está implementado.

## Interface

- `Main.qml`: workspace grafite/violeta com Track Stack à esquerda e Inspector à direita.
- `MixerPage.qml`: lista vertical, seleção e ações de faixa.
- `MidiTrackStrip.qml`: identificação/MIDI/camada na primeira linha; PAN, REV/CHO, M/S/PANIC e fader na segunda.
- `StudioInspector.qml`: composição; um módulo ativo por vez.
- Painéis especializados: `InstrumentEditorPanel`, `EnvelopePanel`, `FilterPanel`, `LfoPanel`, `EffectsRackPanel`, `MasterFxPanel`, `ScenesPanel`, `AudioMidiPanel` e `StudioSettingsPanel`.
- `StudioHeader.qml`: estado do motor, Master e Panic global.

O LED da faixa indica atividade MIDI recente, não nível de áudio. RMS/Peak por faixa e medição L/R separada no Master continuam pendentes.

## Restrições deliberadas

O ciclo de áudio e o polling ALSA permanecem no desenho validado. Não foram introduzidas threads concorrentes nem carregamento assíncrono nesta etapa. A extração de serviços independentes do controlador será feita separadamente.
