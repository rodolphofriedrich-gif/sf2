# Arquitetura inicial

## Camadas

### Interface (Qt Quick / QML)
Responsável por apresentação, navegação, acessibilidade e interação. Não chama a API FluidSynth diretamente.

### Aplicação e casos de uso
Coordena ações como carregar SoundFont, selecionar preset, conectar MIDI e alterar parâmetros. Expõe modelos e propriedades para QML.

### Domínio
Representa canais, partes, instrumentos, SoundFonts, presets, roteamento e configurações sem depender de Qt ou FluidSynth sempre que possível.

### Adaptadores
- **FluidSynthAdapter:** encapsula criação, configuração, eventos e destruição do sintetizador.
- **MidiBackend:** descoberta, conexão e recebimento de eventos MIDI.
- **AudioConfiguration:** enumera e valida opções de driver, dispositivo e buffer.

### Infraestrutura
Persistência de preferências, logs, diagnóstico e integração com o sistema operacional.

## Regras para o motor

- Uma única autoridade controla o ciclo de vida da instância FluidSynth.
- A interface nunca mantém ponteiros para objetos nativos do motor.
- Mudanças estruturais (carregar/remover SoundFont, trocar driver ou reiniciar) são operações coordenadas fora da thread de áudio.
- Controles em tempo real usam caminho seguro e limitado; parâmetros não suportados são desabilitados ou claramente identificados.
- O fechamento deve interromper entradas, finalizar o processamento e liberar recursos em ordem definida.
- O aplicativo não deve iniciar automaticamente um segundo servidor ou processo FluidSynth sem necessidade.

## MIDI e canais

A entrada MIDI e a estrutura interna de partes/canais serão modeladas separadamente. Isso permite avaliar, sem prometer comportamento incorreto, múltiplas partes independentes que recebam eventos do mesmo canal MIDI.

## Áudio

A primeira implementação deve usar o backend suportado pela instalação detectada. A seleção entre ALSA, JACK e PipeWire será baseada em disponibilidade real, não em opções fictícias na interface.

## Concorrência

A thread de interface não deve bloquear esperando o motor. Operações demoradas terão estado assíncrono e retorno de erro explícito. A thread de áudio não deve acessar QML, arquivos, rede ou locks de longa duração.
