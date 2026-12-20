# Implementação funcional v0.2.0

## Implementado nesta entrega
- Inicialização e encerramento de uma instância FluidSynth própria do aplicativo.
- Criação de uma saída de áudio independente usando o backend padrão detectado pelo FluidSynth.
- Carregamento de SoundFonts SF2/SF3 e enumeração de presets.
- Seleção de preset para canal MIDI.
- Mixer inicial de 16 canais com volume por CC7, panorama por CC10, mute e solo via volume por canal.
- Ativação/desativação de Reverb e Chorus.
- Salvamento, listagem, carregamento e exclusão de cenas JSON em AppDataLocation/scenes, incluindo volume master, volume/pan por canal, mute/solo e Reverb/Chorus.
- Pipeline de compilação no GitHub Actions.

## Limitações explícitas
- MIDI físico ainda não está conectado nesta versão; a tela informa isso sem simular uma conexão.
- A seleção de driver/dispositivo e parâmetros avançados de áudio ainda não está exposta.
- Cenas restauram volume, panorama, mute, solo e estados globais de Reverb/Chorus; ainda não recarregam SoundFonts ausentes nem reaplicam presets por canal.
- Volume e panorama por canal usam os controladores MIDI CC7 e CC10; ainda não há entrada MIDI física nem controles de ganho DSP independentes por faixa.

## Isolamento
O aplicativo cria e destrói sua própria instância FluidSynth. Não executa comandos de sistema, não altera arquivos de configuração do FluidSynth, PipeWire, PulseAudio ou ALSA, não inicia servidor global e não encerra outros processos.
