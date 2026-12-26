# Roteiro de desenvolvimento

## Núcleo
- [x] Aplicação Qt 6/QML e navegação.
- [x] Instância FluidSynth isolada e ciclo de vida.
- [x] Saída de áudio própria usando backend padrão disponível.
- [x] Carregamento SF2/SF3 e enumeração de presets.
- [x] Seleção de programa por canal.
- [x] Reverb e Chorus globais.
- [x] Persistência básica de cenas.
- [x] Entrada MIDI ALSA Sequencer e roteamento.
- [x] Ganho independente por canal, mute/solo efetivos.
- [x] Restauração de camadas e programas por canal nas cenas.
- [ ] Recarregamento automático de SoundFonts ausentes (parcial: tenta pelo caminho salvo).

## Mixer e instrumentos
- [ ] Mixer 16 canais com medição, pan e controles completos.
- [ ] Biblioteca SF2 com ativação, remoção, favoritos e busca.
- [ ] Partes independentes e roteamento de múltiplas partes por canal de entrada.

## Edição e áudio
- [ ] Edição de timbre compatível com recursos do FluidSynth.
- [ ] Painel de edição inspirado no CS-80.
- [ ] Configuração de driver, dispositivo, sample rate, buffer e latência.
- [ ] Diagnóstico de áudio/MIDI e testes de estabilidade.

## Cenas e distribuição
- [x] Cenas completas incluindo camadas, presets, mixer e parâmetros.
- [ ] Troca rápida de cenas.
- [ ] Testes automatizados e testes prolongados.
- [ ] Pacote .deb e integração com desktop Linux.
