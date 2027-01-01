# Diretrizes de interação — FluidSynth Studio Linux

## Referências

- [W3C WCAG 2.2 — Target Size (Minimum), SC 2.5.8](https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum): referência mínima de 24 × 24 CSS px, ou espaçamento suficiente entre alvos menores.
- [W3C WCAG 2.2 — Target Size (Enhanced), SC 2.5.5](https://www.w3.org/WAI/WCAG22/Understanding/target-size-enhanced): referência reforçada de 44 × 44 CSS px.
- [Qt 6 — Slider QML Type](https://doc.qt.io/qt-6/qml-qtquick-controls-slider.html): orientação, valor, área de interação e sinal moved().
- [Apple Human Interface Guidelines — Sliders](https://developer.apple.com/design/human-interface-guidelines/sliders): direção consistente dos valores e preenchimento do slider.

As medidas CSS do WCAG não equivalem automaticamente aos pixels lógicos do Qt. Densidade, escala do sistema e distância de visualização devem ser consideradas. Estes valores são metas de projeto, não uma declaração de conformidade formal.

## Decisões aplicadas

| Componente | Área / dimensão | Tratamento |
|---|---:|---|
| Knob | 44 × 44 px lógicos | Arrasto vertical, clique angular, roda, Shift fino e reset |
| Fader de faixa | Área total do controle | Arrasto vertical, clique absoluto, roda e reset |
| Envios REV/CHO | 30 px de altura | Alvo maior que o mínimo de 24 px; arrasto horizontal |
| Botões M/S | 34 px de altura | Alvos ampliados e estados distintos |
| Editar/remover camada | 32 × 32 px | Ações separadas; remoção exige confirmação |
| Menus superiores | 35–36 px de altura | Área clicável consistente |

- Fontes de interface que estavam em 10 px foram elevadas para 11 px nos painéis revisados.
- Valores técnicos usam fonte tabular/monoespaçada quando apropriado.
- Sliders horizontais mantêm o mínimo à esquerda e o máximo à direita; faders verticais mantêm o mínimo embaixo e o máximo em cima.
- `EditableValueSlider` oferece edição direta do número, aceita vírgula ou ponto decimal e unidades, aplica limites e passo, confirma com Enter/Tab ou ao perder foco, cancela com Esc e permite ajuste pela roda do mouse.
- Parâmetros com escala perceptual, como cutoff em Hz, mantêm a edição em unidade real e usam mapeamento logarítmico somente no trilho do slider.
- Valores de PAN e volume de faixa permanecem editáveis por campo numérico junto ao knob/fader.
- O PAN tem escala centralizada e o Shift permite ajuste fino/centralização.
- Mute, Solo, seleção e estado do motor não dependem apenas da cor: há rótulos e alterações visuais.

## Componentização visual

- `EditableValueSlider.qml`: slider com campo numérico sincronizado.
- `StudioKnob.qml`, `StudioFader.qml` e `StudioDragArea.qml`: controles reutilizáveis.
- `MidiTrackStrip.qml`: superfície de uma faixa do mixer.
- `InstrumentEditorPanel.qml`, `EnvelopePanel.qml`, `FilterPanel.qml` e `LfoPanel.qml`: edição de timbre.
- `EffectsRackPanel.qml`, `MasterFxPanel.qml`, `ScenesPanel.qml`, `AudioMidiPanel.qml` e `StudioSettingsPanel.qml`: painéis especializados organizados nos workspaces.
