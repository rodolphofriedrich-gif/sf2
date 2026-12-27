# Roteiro de desenvolvimento

## Mixer baseado em faixas — versão 0.4.0
- [x] Separar faixa do mixer e canal MIDI de entrada.
- [x] Roteamento de uma faixa para MIDI 1–16 ou Todos.
- [x] Permitir múltiplas faixas recebendo o mesmo canal MIDI.
- [x] Faixas dinâmicas em stack vertical com rolagem até 16 faixas.
- [x] Adicionar, duplicar, renomear e excluir faixas.
- [x] Volume, pan, mute, solo, sends e Panic por faixa.
- [x] Volume, pan, mute, solo, zona de teclas e trims de efeitos por instrumento.
- [x] Editor avançado de camada e edição rápida no Inspector unificado.
- [x] Seleção visual de faixa e LED de atividade MIDI correspondente ao canal recebido.
- [x] Workspace sem sidebar: Track Stack à esquerda e Inspector com accordions à direita.
- [x] Master e Panic global no cabeçalho; teclado e atividade MIDI no rodapé.
- [x] Paleta grafite/violeta, faixa em duas linhas, valores/escala do fader sem sobreposição e seleção Track ↔ Inspector.
- [x] Accordions independentes para manter vários módulos do Rack abertos.
- [x] Remoção do painel duplicado de SoundFonts; seleção única com busca e lista de presets.
- [x] Roteamento de CC7/CC10 para as faixas que recebem o canal de entrada.
- [x] Roteamento MIDI de dispositivo com opção de seguir o canal recebido ou forçar um canal.
- [x] Schema de cena v4 com migração automática dos schemas 0–3, salvando controles globais FX e geradores por camada.
- [x] Testes unitários para criação, duplicação, exclusão, seleção de canal e solo de faixa.

## Estabilidade e arquitetura
- [x] Salvamento atômico, importação/exportação e validação das cenas.
- [x] Teste headless de renderização PCM estéreo com SoundFont de referência.
- [ ] Extrair SceneStore e persistência sem alterar comportamento.
- [ ] Extrair MidiInput com testes de conexão, hotplug e roteamento por canal.
- [ ] Extrair SynthEngine mantendo uma instância própria do motor.
- [ ] Substituir o timer de polling ALSA por QSocketNotifier após validação em diferentes hardwares.
- [ ] Migrar tracks para QAbstractListModel após medir a atualização de interface.
- [ ] Carregamento assíncrono de SoundFonts com sincronização segura com áudio.
- [ ] Configuração persistente de preferências.

## Síntese e efeitos do FluidSynth
- [x] ADSR de amplitude por camada, com escalas relativas ao envelope original do SoundFont.
- [x] ADSR de modulação do filtro por camada, com controle de envelope e gráfico.
- [x] Filtro low-pass SF2 por camada: cutoff, ressonância e amount do envelope.
- [x] Transpose, fine tune e vibrato (rate/depth) por camada.
- [x] Ajustes reais de Reverb e Chorus globais via API de efeitos do FluidSynth.
- [ ] Delay, EQ, Drive e Compressor; exigem uma cadeia DSP adicional, não exposta como módulo nativo neste caminho.
- [ ] Filtros High-pass/Band-pass/Notch; o gerador de filtro SF2 usado pelo motor é low-pass.

## Recursos musicais
- [ ] Medição RMS/peak real por faixa.
- [ ] MIDI Learn e atribuição configurável de CCs.
- [x] Roteamento de channel aftertouch e polyphonic key pressure para camadas compatíveis.
- [ ] RPN/NRPN.
- [ ] Curvas de velocity.
- [ ] Playback de arquivos MIDI e render offline WAV.
- [ ] MIDI Clock/MTC e transição suave de cenas.
- [ ] Sends adicionais e efeitos por instrumento.

## Qualidade e distribuição
- [ ] Testes de integração de cenas v0/v1/v2/v3/v4 com SoundFonts de referência.
- [ ] Testes físicos prolongados de áudio e MIDI em diferentes controladores.
- [ ] Validar pacote DEB em instalação limpa.
- [ ] Publicar licença do projeto.
- [ ] Flatpak/AppImage.
- [ ] Internacionalização PT/EN.
