# Identidade visual — FluidSynth Studio Linux

## Direção visual

A interface utiliza como referência a organização tátil de equipamentos musicais e o mixer do bs-16i, sem reproduzir sua interface literalmente.

## Paleta

- Fundo principal: azul-marinho profundo (#080D35).
- Superfícies: azul-marinho (#101943) e azul elevado (#17234F).
- Bordas: azul acinzentado (#485783).
- Texto principal: branco azulado (#EDF1FF).
- Texto secundário: azul acinzentado claro (#A3B2D9).
- Acento de controles: âmbar (#D49A42).
- Estados de atenção: dourado discreto.

## Componentes reutilizáveis

- `StudioKnob.qml`: potenciômetro circular com corpo em camadas, indicador claro e legenda.
- `StudioFader.qml`: fader vertical com trilho escuro, nível âmbar e cursor retangular.

Novos controles devem reutilizar esses componentes ou seguir suas medidas, cores, bordas e estados.

## Regras de layout

- Navegação lateral consistente em todas as telas.
- Cabeçalho global com estado do motor e comandos gerais.
- Superfícies com cantos arredondados discretos e contornos finos.
- Hierarquia tipográfica curta e legível.
- Mixer em colunas horizontais, com bancos de 8 canais e Master independente.
- Telas com conteúdo extenso devem permitir rolagem sem comprimir controles.
- A interface deve se adaptar a diferentes larguras de janela sem cortar controles essenciais.

## Regras funcionais

A camada visual não deve simular sucesso de operações ainda não implementadas. Controles sem integração devem ser identificados como visuais/em desenvolvimento ou permanecer desabilitados até receberem um modelo de aplicação real.

A identidade visual não autoriza alterações no FluidSynth instalado, no Qsynth, no REAPER ou nas configurações globais de áudio/MIDI.
