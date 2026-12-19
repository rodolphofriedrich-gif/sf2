# Roteiro de desenvolvimento

## Fase 0 — Ambiente e diagnóstico
- [ ] Identificar distribuição e versão do Linux.
- [ ] Confirmar versões de FluidSynth, Qt 6, CMake e compilador.
- [ ] Identificar bibliotecas de desenvolvimento já instaladas.
- [ ] Mapear dispositivos e servidores de áudio disponíveis.
- [ ] Mapear entradas e portas MIDI, incluindo o Yamaha P95b.
- [ ] Registrar a configuração funcional atual antes de instalar dependências.

## Fase 1 — Fundação do aplicativo
- [ ] Criar aplicação Qt 6 / QML em C++.
- [ ] Definir tema escuro e identidade visual.
- [ ] Implementar navegação e localização pt-BR.
- [ ] Criar testes básicos e integração contínua.

## Fase 2 — Integração FluidSynth
- [ ] Criar módulo isolado de ciclo de vida do sintetizador.
- [ ] Detectar biblioteca e versão em tempo de execução.
- [ ] Configurar driver e saída de áudio sem alterar configurações globais.
- [ ] Implementar carregamento e descarregamento seguro de SoundFonts.
- [ ] Implementar eventos MIDI e seleção de presets.
- [ ] Validar encerramento, erros e recuperação do motor.

## Fase 3 — MIDI e mixer
- [ ] Descobrir portas MIDI ALSA.
- [ ] Conectar e desconectar dispositivos.
- [ ] Implementar 16 canais, volume, mute e solo.
- [ ] Implementar seleção de banco, programa e instrumento por canal.
- [ ] Avaliar roteamento de múltiplas partes independentes, inclusive quando compartilham canal MIDI de entrada.

## Fase 4 — SoundFonts e edição
- [ ] Biblioteca SF2 com importação, ativação e remoção.
- [ ] Busca de bancos e presets.
- [ ] Controles de síntese compatíveis com os recursos reais do FluidSynth.
- [ ] Reverb e Chorus com parâmetros validados.
- [ ] Presets e configurações persistentes.

## Fase 5 — Áudio e acabamento
- [ ] Seleção de dispositivo e driver.
- [ ] Taxa de amostragem, buffer e latência.
- [ ] Medidores e diagnóstico de áudio/MIDI.
- [ ] Testes prolongados de estabilidade e desempenho.
- [ ] Empacotamento .deb e instruções de instalação.

## Regras de segurança técnica
- Não modificar nem substituir a instalação funcional do FluidSynth sem necessidade comprovada.
- Não executar instalação de pacotes ou mudanças no sistema sem revisar o impacto.
- Não fazer chamadas bloqueantes ou operações de UI na thread de áudio.
- Não presumir que uma configuração ou driver existe: detectar e apresentar as opções disponíveis.
- Manter motor, MIDI, áudio, domínio e interface em módulos separados.
