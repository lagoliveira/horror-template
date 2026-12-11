# ADR-0008: Preferências do jogador e painel de opções

## Status
Aceito

## Date
2026-12-09

## Context

O template tinha um painel de opções apenas como placeholder no menu principal.
Faltavam volume por bus, sensibilidade, inversão do eixo Y, FOV e persistência
entre sessões (S1-08). O ADR-0003 fixou quatro autoloads de jogo e pediu para
evitar proliferar singletons, então a inclusão de preferências precisa de uma
decisão explícita.

### Constraints

- Godot 4.7.2, sem dependência externa.
- O painel precisa funcionar no menu e na pausa (árvore pausada).
- Preferências não podem alterar estado de gameplay nem duplicar o estado do
  `GameManager`.
- O gate `tools/validate.sh` não pode emitir `ERROR`/`WARNING`.
- Volumes devem respeitar `default_bus_layout.tres`; trocar o layout não pode
  apagar o ajuste do jogador.

## Decision

Criar o autoload **`SettingsManager`** (`scripts/autoload/settings_manager.gd`),
com responsabilidade única de preferências persistentes:

- Volume linear por bus (`Master`, `Music`, `SFX`, `UI`, `Ambience`), aplicado
  como multiplicador sobre o volume base do layout; 0% usa mute real.
- Sensibilidade do look, inversão do eixo Y e FOV base.
- Persistência em `user://settings.cfg` via `ConfigFile`, carregada no `_ready`.
- Sinal `changed` para consumidores interessados.
- Nenhuma referência a `GameManager`, `ItemManager` ou `SoundManager`.

A câmera resolve o autoload uma vez em `on_initialized()` e lê sensibilidade,
inversão e FOV por frame. O painel `scenes/ui/options_menu.tscn` é reutilizado
pelo menu principal e pela pausa; constrói os controles em runtime, grava ao
fechar/sair e expõe “Restaurar padrões”.

## Alternatives

### Alternative 1: Guardar preferências no `GameManager`

- **Pros:** nenhum autoload novo.
- **Cons:** mistura estado de sessão com configuração do jogador; `GameManager`
  passaria a depender de `AudioServer` e de persistência.
- **Rejection Reason:** viola a fronteira de responsabilidades do ADR-0003.

### Alternative 2: Configuração só em memória

- **Pros:** simples e sem escrita em disco.
- **Cons:** o jogador perde tudo ao fechar o jogo.
- **Rejection Reason:** o critério de aceite exige persistência.

### Alternative 3: Um autoload por área (áudio, input, câmera)

- **Pros:** separação máxima.
- **Cons:** três singletons para um conjunto pequeno e coeso de preferências.
- **Rejection Reason:** proliferação de autoloads sem ganho real.

## Consequences

### Positive

- Preferências ficam isoladas em um único dono, testável sem carregar gameplay.
- `default_bus_layout.tres` continua sendo a referência de mix; o jogador ajusta
  um multiplicador por cima.
- O mesmo painel serve menu e pausa, sem duplicar cena/script.

### Negative

- Passa a existir um quinto autoload de jogo (além dos quatro do ADR-0003).
- O FOV e a sensibilidade são lidos por frame pela câmera; custo desprezível,
  mas é uma dependência direta da câmera ao autoload (resolvida uma vez).

### Risks

- **Arquivo de preferências corrompido:** `load_settings()` mantém padrões e
  não derruba o jogo.
- **Bus ausente:** `_apply_bus_volume()` ignora o bus sem erro.
- **Teste contaminar sessão real:** `settings_smoke.gd` salva e restaura o
  snapshot original.

## Implementation Notes

- `project.godot [autoload]`: `SettingsManager` após `SoundManager`.
- `scripts/autoload/settings_manager.gd`: estado, persistência e aplicação.
- `scripts/ui/options_menu.gd` + `scenes/ui/options_menu.tscn`: UI reutilizável.
- `scripts/components/camera/camera_component.gd`: consome as preferências.
- `tests/settings_smoke.gd`: limites, aplicação de bus, persistência, reset e
  cena de opções.

## Emenda 2026-12-10 — Acessibilidade base (S1-10)

A mesma fronteira de preferências foi ampliada para cobrir acessibilidade, sem
criar outro autoload nem duplicar estado.

### Decisão

- **Escala de texto 100%–150%** aplicada por `scripts/ui/ui_scale.gd`, que
  multiplica o tamanho base das fontes via override de tema e guarda o valor
  original em metadado para não acumular em reaplicações. O fallback global de
  fonte também é ajustado.
- **Remapeamento de teclas e botões de gamepad** para frente, trás, esquerda,
  direita, correr, interagir, lanterna e status. O manager substitui apenas
  eventos de teclado e de botão no `InputMap`, preservando eixos analógicos,
  mouse, `pause`, `zoom` e a navegação de menus (`ui_accept`/`ui_cancel`).
- **Conflito de entrada** troca as entradas entre as duas ações remapeáveis, no
  mesmo dispositivo, sem deixar uma ação sem tecla ou botão.
- **Reduzir movimento** desliga bob, sway e roll da câmera e zera o shake
  pendente; a velocidade e o gameplay não mudam.
- **Legendas de narração** controlam apenas a visibilidade da transcrição de
  entradas com `LoreEntry.audio`. A narração toca no bus `UI`; lore somente texto
  continua sempre visível.
- **Persistência** de escala, redução de movimento, legendas, teclas e botões no
  mesmo `user://settings.cfg`, com “Restaurar padrões” incluindo os novos
  ajustes.

### Consequências

- O painel passa a ter abas Áudio, Controles e Acessibilidade; a aba Controles
  mostra colunas separadas de teclado e gamepad e cada aba usa rolagem vertical
  com `follow_focus`, então funciona em 720p mesmo com texto a 150%.
- `SettingsManager` continua sem referenciar outros autoloads: a câmera consulta
  `reduce_motion` por frame e o `LoreReader` reage ao sinal `changed`.
- `tests/accessibility_smoke.gd` cobre limites, aplicação sem acúmulo,
  persistência, remapeamento de teclado/gamepad com conflito e reset, índice
  zero do botão A e legendas com narração.

## Related

- ADR-0003 (fronteiras dos autoloads) — este ADR adiciona uma exceção
  justificada e deve ser lido junto.
- S1-08 (menu de opções e persistência).
- S1-10 (acessibilidade base).
