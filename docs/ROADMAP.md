# Roteiro de desenvolvimento

## Entregue — versão 0.4.1

- [x] Mixer baseado em até 16 faixas, com 8 iniciais, rolagem vertical e seleção.
- [x] Roteamento por canal MIDI 1–16 ou Todos; múltiplas faixas podem receber o mesmo canal.
- [x] Volume, PAN, Mute, Solo exclusivo, envios Reverb/Chorus e Panic por faixa.
- [x] Camadas de instrumento independentes por faixa, com volume, PAN, Mute/Solo, zona de teclas e trims de efeitos.
- [x] Adicionar, editar/substituir e remover camadas com confirmação e seleção atualizada.
- [x] Controles de PAN, volume, REV e CHO com clique, arrasto, roda, ajuste fino e reset.
- [x] Entrada MIDI ALSA, roteamento por dispositivo, CC7/CC10 e aftertouch.
- [x] Editor de timbre por camada: ADSR, filtro low-pass SF2, vibrato, transposição e fine tune.
- [x] Reverb/Chorus nativos do FluidSynth.
- [x] Cadeia DSP master em tempo real: EQ, filtros HP/LP, Gate, Compressor, Drive, Delay estéreo, largura, ganho e Limiter.
- [x] Medidores Peak/RMS do master.
- [x] Cenas schema v5, validação, migração, salvamento atômico, importação/exportação e persistência do rack DSP.
- [x] Salvamento automático da última sessão e restauração de SoundFonts, instrumentos, mixagem, efeitos, rotas MIDI e seleção visual.
- [x] Botões de reset por área de configuração, sem remover SoundFonts, faixas, camadas ou cenas.
- [x] Separação do controlador em unidades de compilação por domínio e extração dos painéis QML do Inspector.
- [x] Remoção de telas QML antigas não utilizadas.
- [x] Diretrizes de interação documentadas e alvos de controles ampliados.
- [x] CI: compilação, testes unitários, renderização headless, pacote DEB e inicialização QML.

## Estabilidade e arquitetura

- [ ] Extrair SceneStore e persistência em serviço independente, com testes de contrato.
- [ ] Extrair MidiInput com testes de conexão, hotplug e roteamento por canal.
- [ ] Extrair SynthEngine mantendo uma única autoridade sobre a instância FluidSynth.
- [ ] Substituir polling ALSA por QSocketNotifier após validação em diferentes hardwares.
- [ ] Migrar faixas para QAbstractListModel após medir atualizações e custo de renderização.
- [ ] Carregamento assíncrono de SoundFonts com sincronização segura com a thread de áudio.
- [ ] Preferências de dispositivo de áudio, taxa de amostragem e buffer pela interface. A última sessão já persiste o estado musical e o processamento, mas não altera o backend global do sistema.

## Recursos musicais e áudio

- [ ] MIDI Learn e atribuição configurável de CCs.
- [ ] RPN/NRPN e curvas de velocity.
- [ ] Playback de arquivos MIDI, MIDI Clock/MTC e render offline WAV.
- [ ] Sends adicionais e processamento DSP por faixa/instrumento.
- [ ] Medidores RMS/Peak por faixa e medição L/R independente no Master.
- [ ] Transição suave de cenas.

## Qualidade e distribuição

- [ ] Testes físicos prolongados de áudio e MIDI em diferentes controladores e interfaces.
- [ ] Validar pacote DEB em instalação limpa e em diferentes versões suportadas do Ubuntu.
- [ ] Publicar licença do projeto.
- [ ] Flatpak/AppImage.
- [ ] Internacionalização PT/EN completa.
