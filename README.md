# FluidSynth Studio Linux

Aplicativo desktop de síntese SoundFont para Linux, em português brasileiro, baseado na biblioteca **FluidSynth**.

O projeto é independente do aplicativo Android `fluidsynth-android`. A proposta é oferecer uma interface desktop própria para tocar instrumentos SoundFont (SF2) em tempo real com teclado MIDI externo, mixer multicanal e controles avançados.

## Objetivos

- Interface em português brasileiro (pt-BR).
- Reutilizar a biblioteca FluidSynth instalada no sistema, sem manter um segundo motor de síntese.
- Entrada MIDI por ALSA Sequencer, com arquitetura preparada para outras opções de roteamento.
- Saída de áudio configurável, inicialmente pela infraestrutura suportada pelo FluidSynth no sistema.
- Biblioteca de SoundFonts e seleção de bancos/presets.
- Mixer com 16 canais MIDI, volume, mute, solo e seleção de instrumento.
- Efeitos e parâmetros de síntese com limites validados.
- Persistência local de configurações e organização modular do código.
- Pacote instalável para distribuições Debian/Ubuntu (.deb).

## Tecnologias planejadas

- C++20
- Qt 6 / Qt Quick (QML)
- FluidSynth (biblioteca do sistema)
- CMake

As dependências e versões mínimas serão confirmadas durante a inspeção do ambiente Linux de desenvolvimento.

## Princípios de arquitetura

1. **Motor isolado:** a camada de integração FluidSynth será independente da interface.
2. **Sem duplicação do motor:** a aplicação usará a biblioteca FluidSynth do sistema sempre que compatível.
3. **Áudio em tempo real:** callbacks e processamento de áudio não devem executar operações bloqueantes, alocação desnecessária ou acesso à interface.
4. **MIDI separado da UI:** descoberta, conexão e roteamento MIDI ficarão em módulos próprios.
5. **Recursos por canal:** estado de mixer e atribuições serão explícitos, evitando alterações acidentais entre canais.
6. **Configuração segura:** dispositivos, buffers e parâmetros serão validados antes de aplicar alterações.
7. **Testes antes de integração:** módulos de domínio e configuração terão testes automatizados.

## Estrutura planejada

```text
.
├── CMakeLists.txt
├── README.md
├── docs/
│   ├── ARCHITECTURE.md
│   └── ROADMAP.md
├── src/
│   ├── app/
│   ├── audio/
│   ├── fluidsynth/
│   ├── midi/
│   ├── soundfonts/
│   ├── mixer/
│   └── settings/
├── qml/
│   ├── components/
│   └── screens/
└── tests/
```

A estrutura será criada gradualmente, conforme as dependências e a arquitetura forem verificadas no notebook de desenvolvimento.

## Estado atual

**Fase inicial — definição e verificação do ambiente.**

Nenhum dispositivo de áudio ou MIDI é alterado pelo projeto nesta fase. A integração com o FluidSynth será implementada somente após confirmar as bibliotecas e os dispositivos disponíveis no sistema.

## Nome

Nome do aplicativo: **FluidSynth Studio Linux**  
Nome atual do repositório: `sf2`
