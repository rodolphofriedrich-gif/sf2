# Roteiro de desenvolvimento

## Estabilidade e UX — versão 0.3.0
- [x] Escrita atômica de cenas com QSaveFile.
- [x] Renomeação, duplicação, importação e exportação segura de cenas.
- [x] Validação de nomes de cena e proteção contra path traversal.
- [x] Schema de cena versionado; compatibilidade com cenas legadas sem versão.
- [x] Encerramento gracioso do motor e parada de notas antes de fechar o driver.
- [x] Pitch Bend exposto ao QML.
- [x] Remoção de campos espelhados obsoletos de SoundFont/banco/programa.
- [x] Busca de SoundFonts e filtragem de presets.
- [x] Diálogos de erro para falhas importantes.
- [x] Teclado virtual para teste sem hardware.
- [x] Atalhos de teclado, arrastar/soltar SoundFonts, tooltips e diálogo Sobre.
- [x] Comando Panic.
- [x] Histórico de eventos MIDI recebidos.
- [x] Key range (split/zone) por camada de instrumento.
- [x] Sends de Reverb/Chorus por canal via CC91/CC93.
- [x] Detecção de entrada/remoção de portas MIDI por ALSA System Announce.
- [x] Testes de validação de nomes, renomeação/duplicação segura de cenas e execução pelo CTest/CI.
- [x] Instalação desktop Linux, ícone, metadados AppStream e empacotamento DEB inicial.

## Arquitetura e desempenho
- [ ] Extrair SceneStore e lógica de persistência sem alterar o comportamento observável.
- [ ] Extrair MidiInput com testes de conexão, hotplug e roteamento.
- [ ] Extrair SynthEngine mantendo a instância de motor isolada por aplicação.
- [ ] Substituir o timer de polling ALSA por QSocketNotifier após validação em hardware variado.
- [ ] Migrar os canais para QAbstractListModel após medir o custo real de atualização.
- [ ] Carregamento assíncrono de SoundFonts com política explícita de sincronização com a thread de áudio.
- [ ] Configuração persistente de preferências e parâmetros de áudio.

## Recursos musicais
- [ ] Medição RMS/peak real, sem estimativas baseadas em atividade MIDI.
- [ ] Bank select/RPN avançado quando não coberto pelo seletor de presets.
- [ ] Edição de parâmetros por NRPN quando a implementação FluidSynth/preset suportar o recurso.
- [ ] Curvas de velocity e aftertouch por canal.
- [ ] Render offline para WAV e playback de arquivos MIDI.
- [ ] MIDI Clock/MTC e transição suave entre cenas.

## Qualidade e distribuição
- [x] Teste headless de renderização PCM estéreo com SoundFont de referência.
- [ ] Testes de integração de cenas com SoundFonts de referência.
- [ ] Testes físicos prolongados de áudio e MIDI em diferentes dispositivos.
- [ ] Definir e publicar a licença do projeto antes de distribuição ampla.
- [ ] Validar o pacote DEB em instalações limpas do Ubuntu e outras distribuições Debian.
- [ ] Flatpak/AppImage após estabilizar as dependências e o empacotamento DEB.
- [ ] Internacionalização PT/EN com qsTr/lupdate/lrelease.
