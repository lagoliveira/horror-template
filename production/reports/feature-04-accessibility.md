# Feature 04 — Acessibilidade Base (S1-10)

> **Data:** 2026-12-10
> **Responsável:** Accessibility Specialist + UI Programmer (execução no agente principal)
> **Status:** Concluído

## 1. Objetivo

Fechar a lacuna de acessibilidade do template com uma base utilizável em jogos
derivados: legendas para lore com áudio, escala de texto, remapeamento das ações
principais e redução de movimento, tudo persistido e validado em 1080p e 720p.

## 2. Entregas

| Artefato | Conteúdo |
|---|---|
| `scripts/ui/ui_scale.gd` | Multiplicador de fontes (100%–150%) com metadado de tamanho base; aplica na árvore atual, em controles criados depois e no fallback global. |
| `scripts/autoload/settings_manager.gd` | Novos campos e persistência: `ui_text_scale`, `reduce_motion`, `subtitles_enabled`, `_key_bindings`, `_joypad_bindings`; aplicação no `InputMap` e na UI; `reset_key_bindings()`, `reset_joypad_bindings()`, `get_key_binding_label()` e `get_joypad_binding_label()`. |
| `scenes/ui/options_menu.tscn` + `scripts/ui/options_menu.gd` | Abas **Áudio**, **Controles** e **Acessibilidade**; colunas de teclado e gamepad por ação; captura de tecla/botão com `Esc` para cancelar; sliders/checks dos novos ajustes; abas roláveis com `follow_focus`. |
| `scripts/components/camera/camera_component.gd` | Consulta `reduce_motion` por frame e zera bob, sway, roll e shake. |
| `scenes/ui/lore_reader.tscn` + `scripts/ui/lore_reader.gd` | `NarrationPlayer` no bus `UI`; transcrição condicionada às legendas apenas quando a entrada tem áudio; stream liberado ao fechar. |
| `tests/accessibility_smoke.gd` | 48 verificações: limites e aplicação da escala, persistência, remapeamento de teclado/gamepad, conflito/reset, índice zero do botão A, captura de gamepad no menu e legendas com narração. |
| `tools/validate.sh` + `tests/README.md` | Novo passo no gate e documentação da cobertura. |
| `README.md` + `docs/architecture/adr-0008-preferencias-e-opcoes.md` | Documentação da seção de acessibilidade e emenda à decisão de preferências. |

## 3. Decisões

- **Escala de texto por override de fontes:** o valor base fica em metadado
  (`ui_scale_base_font_size`), então reaplicar 100%–150% não acumula. Também
  ajusta `ThemeDB.fallback_font_size` para controles sem override próprio.
- **Apenas entradas de teclado e botões de gamepad são remapeáveis:** os eixos
  analógicos (sticks e gatilhos) e o mouse permanecem fixos para não quebrar o
  fluxo acessível padrão; `pause` e `zoom` ficam fora da lista exposta.
- **Conflito troca as entradas:** mapear uma ação para a tecla/botão de outra
  ação remapeável inverte as duas entradas no mesmo dispositivo, evitando ação
  sem controle.
- **A sentinela de "sem botão" é -1:** no Godot o botão A tem índice 0, então
  `0` não pode representar ausência; o teste cobre explicitamente esse caso.
- **Reduzir movimento é só conforto:** bob, sway, roll e shake são desligados; a
  velocidade de caminhada/corrida e a dificuldade não mudam.
- **Legendas controlam o corpo do lore:** entradas com `LoreEntry.audio` ocultam
  a transcrição quando as legendas estão desligadas; entradas só-texto continuam
  sempre visíveis. A narração usa o bus `UI`.
- **Abas roláveis:** cada aba usa `ScrollContainer` com `follow_focus`; em 720p
  com texto a 150% o conteúdo rola e o botão “Voltar” permanece visível.

## 4. Validação

### Gate

`tools/validate.sh` termina com exit `0` e sem `ERROR`/`WARNING`, cobrindo:

- `--editor --quit` e boot `--quit-after 3`;
- `tests/runner.gd` (107 verificações);
- `audio_smoke`, `settings_smoke`, `accessibility_smoke` (48 verificações),
  `ui_smoke` e `content_smoke`.

O `accessibility_smoke` salva e restaura o snapshot do jogador, então não
contamina `user://settings.cfg`. O teste espera o servidor de áudio liberar o
playback de narração antes do teardown, evitando vazamento no gate.

### Performance

`tools/perf_check.sh --headless` e `--windowed` passaram com folga:

| Métrica | 1080p windowed | Limite |
|---|---|---|
| Frame p95 (setor 01) | 0,922 ms | ≤ 16,67 ms |
| Draw calls (setor 01) | 21 | ≤ 500 |
| Primitivas (setor 01) | 300 | ≤ 1.000.000 |
| RAM estática (setor 01) | 96,79 MB | ≤ 300 MB |
| VRAM (setor 01) | 91,05 MB | ≤ 512 MB |
| Carga do setor | 227,9 ms | ≤ 1.000 ms |
| Luzes com sombra (setor 01) | 3 | ≤ 3 |

O modulo de vazamento em 20 trocas de setor ficou em +6 objetos e +0,13 MB,
ambos dentro do limite. Nenhuma mudança introduziu custo perceptível de frame.

### Export

`tools/export_release.sh` gerou `build/linux/HorrorTemplate.x86_64` e validou o
binário com `-- --release-smoke` (menu + `sector_01`), sem referências a
`godot_ai`/`_mcp_game_helper`.

### Teste visual

O painel foi renderizado fora da janela em viewports de 1920×1080 e 1280×720,
com escala de texto em 100% e 150%, nas três abas. Em todos os casos o painel
ficou inteiro dentro do viewport; em 720p/150% as abas rolam e os botões
“Restaurar padrões”/“Voltar” continuam acessíveis. O jogo usa stretch
`canvas_items`/`expand`, então numa janela 720p a UI lógica de 1080p é reduzida
junto — o teste em viewport nativo de 720p é o cenário mais restritivo.

## 5. Limitações e próximos passos

- Leitor de tela e navegação por screen reader não fazem parte desta base; o
  template expõe foco e rótulos, mas o jogo derivado deve validar com NVDA/Orca
  se esse público for alvo.
- Contraste de cores não foi auditado além do tema atual; a paleta de horror
  escura pode exigir um modo de alto contraste no jogo derivado.
- As strings de UI continuam em português (S1-11 cobre localização).
- A escala de texto não redimensiona ícones de checkbox; o texto e os rótulos
  acompanham 100%–150%, mas ícones continuam no tamanho do tema.
