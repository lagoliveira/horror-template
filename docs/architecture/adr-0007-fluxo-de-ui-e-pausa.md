# ADR-0007: Fluxo de UI, menus e pausa

## Status
Aceito

## Date
2026-12-11

## Context

### Problem Statement

O ADR-0005 definiu `game.tscn` como composition root do gameplay, mas o projeto
não tinha menu principal, tela de pausa, game over, ending nem restart. O jogo
ficava preso após a morte ou o ending, e a leitura de lore pausava a árvore sem
um dono claro do motivo da pausa. Também era necessário reutilizar o painel de
opções (ADR-0008) no menu e na pausa sem duplicar cenas ou lógica.

### Constraints

- Godot 4.7.2, sem dependência externa.
- `GameManager` é o único dono do estado global (ADR-0003).
- Gameplay só roda em `RUNNING` (ADR-0002).
- A árvore pode estar pausada; a UI precisa continuar processando.
- O gate `tools/validate.sh` não pode emitir `ERROR`/`WARNING`.
- O fluxo precisa funcionar por teclado e gamepad, com mouse liberado nos menus.

### Requirements

- Boot no menu principal, com Novo Jogo, Opções e Sair.
- Pausa, retomada, reinício, game over, ending e retorno ao menu sem travar.
- Motivo da pausa distinguível (`menu` vs `lore`).
- Ending avaliado durante a pausa não pode ser perdido.
- Vários `lore_unlocked` no mesmo frame não podem causar soft-lock.
- Opções reutilizadas no menu e na pausa.
- Nenhuma tela altera o estado global diretamente; todas publicam intenções.

## Decision

### 1. Cena inicial e composition roots

- `scenes/ui/main_menu.tscn` é a cena inicial (`run/main_scene`).
- `scenes/main/game.tscn` continua sendo o composition root do gameplay.
- `GameManager` (autoload) faz a transição de alto nível entre menu e jogo; as
  cenas não chamam `change_scene_to_file()` diretamente para trocar de contexto.

### 2. Máquina de estados

`GameManager` mantém os estados `BOOT`, `MENU`, `RUNNING`, `PAUSED`,
`GAME_OVER` e `ENDING` e emite `EventBus.game_state_changed(previous, current)`
a cada transição.

| Estado | Gameplay | Árvore pausada | Mouse | UI visível |
|---|---|---|---|---|
| `MENU` | não | não | visível | `MainMenu` |
| `RUNNING` | sim | não | capturado | HUD |
| `PAUSED` (`menu`) | não | sim | visível | `PauseMenu` |
| `PAUSED` (`lore`) | não | sim | visível | `LoreReader` |
| `GAME_OVER` | não | não | visível | `GameOverScreen` |
| `ENDING` | não | não | visível | `EndingScreen` |

Transições válidas:

- `MENU → RUNNING` por `start_new_game()`.
- `RUNNING → PAUSED` por `pause_game(reason)`; motivo padrão `menu`.
- `PAUSED → RUNNING` por `resume_game()`.
- `RUNNING → GAME_OVER` por `trigger_game_over(cause)`.
- `RUNNING → ENDING` por `trigger_ending(ending_id)`.
- Qualquer estado de jogo → `MENU` por `go_to_menu()`.

Chamadas fora do estado válido são no-op idempotentes, não erro. Isso protege
sinais duplicados (por exemplo, dois gatilhos no mesmo frame).

### 3. Pausa por motivo

`GameManager` registra `_pause_reason` (`menu` ou `lore`). A UI consulta
`get_pause_reason()` para decidir qual sobreposição mostrar:

- `PauseMenu` só aparece em `PAUSED` com motivo `menu`.
- `LoreReader` só abre em `RUNNING` ou em `PAUSED` com motivo `lore`.
- O HUD permanece montado, mas oculto fora de `RUNNING` quando apropriado.

A pausa do menu é solicitada por `EventBus.pause_requested`; a pausa do lore é
solicitada diretamente pelo `LoreReader` com `GameManager.pause_game(PAUSE_LORE)`.

### 4. Sobreposições de UI

`game.tscn` contém uma única `UILayer` (`CanvasLayer`) com:

```
UILayer
├── HUD
├── LoreReader
├── PauseMenu
├── GameOverScreen
└── EndingScreen
```

- Cada tela é uma cena separada em `scenes/ui/`.
- Todas usam `process_mode = PROCESS_MODE_ALWAYS` para reagir com a árvore
  pausada.
- A `UILayer` não é pausada; o gameplay abaixo dela é.
- `MainMenu` e `OptionsMenu` vivem fora de `game.tscn`; o painel de opções é a
  mesma cena (`options_menu.tscn`) usada na pausa.

### 5. Fluxos

**Novo jogo:** `MainMenu → GameManager.start_new_game()` → reseta
`ItemManager`, limpa ending pendente, despausa, entra em `RUNNING` e carrega
`game.tscn` (ou apenas inicializa, se a cena já for a atual).

**Pausa:** `ui_cancel`/`pause` → `EventBus.pause_requested` → `GameManager`
pausa a árvore, libera o mouse e entra em `PAUSED/ menu` → `PauseMenu` aparece.

**Retomada:** botão ou `ui_cancel` → `EventBus.resume_requested` →
`GameManager.resume_game()` → despausa, captura o mouse e, se houver ending
pendente, dispara `trigger_ending()`.

**Morte/ending:** gatilho chama `GameManager.trigger_game_over()` ou
`trigger_ending()` → estado muda, mouse é liberado, tela correspondente aparece
→ **Tentar de Novo/Recomeçar** chama `start_new_game()`; **Menu Principal**
chama `go_to_menu()`.

**Lore:** `lore_unlocked` → `LoreReader` enfileira e abre a primeira entrada,
pausando com motivo `lore`. Ao fechar a última, retoma o jogo. Se um ending foi
avaliado durante a pausa, `GameManager` o guarda em `_pending_ending_id` e o
dispara em `resume_game()`.

### 6. Input e mouse

- O gameplay só lê input em `RUNNING` (ADR-0002).
- Menus usam `ui_accept`/`ui_cancel` e o clique; `interact` é espelhado em
  `ui_accept` para confirmação por gamepad.
- O mouse é liberado em `MENU`, `PAUSED`, `GAME_OVER` e `ENDING`, e capturado em
  `RUNNING` (exceto em headless).
- `Esc` fecha opções antes de fechar a pausa; `Esc` no menu não sai do jogo.

### 7. Reutilização do painel de opções

`options_menu.tscn` é instanciado no `MainMenu` e no `PauseMenu`. Ele:

- Constrói os controles em runtime (áudio, controles, acessibilidade).
- Grava em `user://settings.cfg` ao fechar e em “Restaurar padrões”.
- Emite `closed` para o pai decidir o que fazer.
- Não conhece `GameManager` nem altera o estado global.

## Alternatives

### Alternative 1: Cada menu como cena principal independente

- **Pros:** isolamento total entre telas.
- **Cons:** perde o player e o estado de sessão ao pausar; recarregar `game.tscn`
  para abrir opções destrói a sessão.
- **Rejection Reason:** pausa precisa manter o mundo vivo e pausado.

### Alternative 2: UI dentro do `GameManager`

- **Pros:** um único dono do fluxo.
- **Cons:** autoload passaria a conhecer nós de cena, temas e layouts; viola o
  ADR-0003 e dificulta testar a UI isoladamente.
- **Rejection Reason:** `GameManager` orquestra estado, não desenha telas.

### Alternative 3: Pausar a árvore sem registrar o motivo

- **Pros:** menos estado.
- **Cons:** `PauseMenu` e `LoreReader` brigariam pela mesma sobreposição; fechar
  o lore retomaria o jogo mesmo com o menu de pausa aberto.
- **Rejection Reason:** o motivo é necessário para compor as sobreposições.

### Alternative 4: Disparar ending imediatamente durante a pausa do lore

- **Pros:** sem estado pendente.
- **Cons:** a tela de ending apareceria por baixo do leitor de lore; a transição
  ficaria ambígua e o jogador perderia a leitura.
- **Rejection Reason:** o ending deve esperar o fechamento da UI de lore.

### Alternative 5: Uma cena de menu por contexto (boot/pausa/morte)

- **Pros:** cada tela com layout próprio.
- **Cons:** duplicação de botões, estilos e lógica de navegação.
- **Rejection Reason:** as telas compartilham o mesmo padrão e tema; a separação
  por cena já resolve o layout sem duplicar fluxo.

## Consequences

### Positive

- Um único dono do estado global, com transições idempotentes e testáveis.
- Pausa de menu e pausa de lore coexistem sem sobreposição indevida.
- Ending e múltiplos unlocks não se perdem.
- O painel de opções é reutilizado sem duplicação.
- Fluxo validado headless por runner e smoke tests de UI/conteúdo.

### Negative / Trade-offs

- `GameManager` acumula a máquina de estados e a composição de transições; é o
  ponto mais sensível a regressão.
- A UI depende de `PROCESS_MODE_ALWAYS`; um nó esquecido pode continuar
  processando durante a pausa.
- O motivo da pausa é um `StringName` sem enum tipado; erros de digitação só
  aparecem em runtime/teste.
- O menu principal é uma cena separada, então o estado de sessão não sobrevive à
  ida ao menu (por design, sem save/load).

### Follow-ups

- Novas telas devem entrar na `UILayer` e reagir a `game_state_changed`, sem
  chamar `change_scene_to_file()` diretamente.
- Novos motivos de pausa exigem atualizar `get_pause_reason()` e a matriz de
  visibilidade da UI.
- O ADR-0005 foi emendado: a cena inicial é `main_menu.tscn`, não `game.tscn`.

## Relations

- **ADR-0002:** gameplay só roda em `RUNNING`; input é lido pelo
  `InputComponent`.
- **ADR-0003:** `GameManager` é o dono do estado global; UI não é autoload.
- **ADR-0004:** morte e ending sem combate; `trigger_game_over`/`trigger_ending`
  são as entradas únicas.
- **ADR-0005:** composição de `game.tscn` e fluxo de setores; emenda da cena
  inicial.
- **ADR-0008:** `SettingsManager` e o painel de opções reutilizado.
