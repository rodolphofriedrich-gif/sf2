# Implementação funcional v0.2.0 — registro histórico

> **Nota:** este arquivo registra o estado histórico da entrega v0.2.0. Não representa a lista atual de recursos ou limitações. Para o estado atual, consulte [README.md](../README.md), [ARCHITECTURE.md](ARCHITECTURE.md) e [ROADMAP.md](ROADMAP.md).

## Implementado nesta entrega
- Inicialização e encerramento de uma instância FluidSynth própria do aplicativo.
- Criação de uma saída de áudio independente usando o backend padrão detectado pelo FluidSynth.
- Carregamento de SoundFonts SF2/SF3 e enumeração de presets.
- Seleção de preset para canal MIDI, com suporte a múltiplas camadas por canal.
- Mixer inicial de 16 canais com volume por CC7, panorama por CC10, mute e solo via volume por canal.
- Ativação/desativação de Reverb e Chorus.
- Entrada MIDI via ALSA Sequencer com porta própria e roteamento por dispositivo para os 16 canais lógicos.
- Salvamento, listagem, carregamento e exclusão de cenas JSON em AppDataLocation/scenes, incluindo:
  - volume master;
  - volume/pan por canal;
  - mute/solo;
  - Reverb/Chorus;
  - camadas de instrumentos por canal (SoundFont, banco, programa e caminho);
  - SoundFont ativo.
- Pipeline de compilação no GitHub Actions.

## Limitações explícitas
- A seleção de driver/dispositivo e parâmetros avançados de áudio ainda não está exposta.
- Cenas restauram camadas de instrumentos por canal quando os SoundFonts referenciados ainda estão carregados **ou** quando o caminho salvo (`soundFontPath`) ainda existe no disco. SoundFonts movidos/removidos precisam ser recarregados manualmente.
- Program Change MIDI recebido por hardware não substitui as camadas escolhidas no mixer.
- Volume e panorama por canal usam os controladores MIDI CC7 e CC10. Ainda não há controles de ganho DSP independentes por faixa.
- Não há realce visual (medição, peak meter) nem persistência de preferências globais da interface (tema, idioma).
- A validação física com teclados/controladores MIDI reais ainda é necessária.

## Isolamento
O aplicativo cria e destrói sua própria instância FluidSynth. Não executa comandos de sistema, não altera arquivos de configuração do FluidSynth, PipeWire, PulseAudio ou ALSA, não inicia servidor global e não encerra outros processos.
