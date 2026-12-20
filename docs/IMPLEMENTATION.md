# Implementação funcional v0.2.0

## Implementado nesta entrega
- Inicialização e encerramento de uma instância FluidSynth própria do aplicativo.
- Criação de uma saída de áudio independente usando o backend padrão detectado pelo FluidSynth.
- Carregamento de SoundFonts SF2/SF3 e enumeração de presets.
- Seleção de preset para canal MIDI.
- Interface inicial do mixer de 16 canais, com controles de volume, mute e solo.
- Ativação/desativação de Reverb e Chorus.
- Salvamento, listagem, carregamento e exclusão de cenas JSON em AppDataLocation/scenes.
- Pipeline de compilação no GitHub Actions.

## Limitações explícitas
- MIDI físico ainda não está conectado nesta versão; a tela informa isso sem simular uma conexão.
- A seleção de driver/dispositivo e parâmetros avançados de áudio ainda não está exposta.
- Cenas ainda não restauram automaticamente um SoundFont ausente nem a seleção de preset por canal.
- O controle de volume individual por canal requer uma camada de ganho por canal; não se deve confundir com o volume master do FluidSynth.

## Isolamento
O aplicativo cria e destrói sua própria instância FluidSynth. Não executa comandos de sistema, não altera arquivos de configuração do FluidSynth, PipeWire, PulseAudio ou ALSA, não inicia servidor global e não encerra outros processos.
