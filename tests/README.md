# Testes headless

O projeto usa testes `SceneTree` executados pelo próprio Godot, sem framework
externo. O gate principal é `tools/validate.sh`; os smoke tests continuam
disponíveis para depuração focada.

## Requisitos

- Godot 4.8 com suporte a `--headless`.
- Binário padrão:
  `/mnt/Xray256/Godot v4.8 stable/Godot v4.8 stable`
- Para usar outro binário:

```bash
GODOT_BIN=/caminho/para/godot tools/validate.sh
```

## Gate de validação

```bash
tools/validate.sh
```

O script roda, nesta ordem:

1. `--headless --editor --quit` — importa e compila o projeto.
2. `--headless --quit-after 3` — inicia a cena principal por alguns frames.
3. `tests/runner.gd` — casos unitários e de integração.
4. `tests/audio_smoke.gd` — streams, loops, buses, roteamento e duck de áudio.
5. `tests/settings_smoke.gd` — preferências persistentes e painel de opções.
6. `tests/localization_smoke.gd` — traduções, locale, fallback e cobertura.
7. `tests/accessibility_smoke.gd` — escala de texto, remapeamento e legendas.
8. `tests/ui_smoke.gd` — fluxo de UI focado.
9. `tests/content_smoke.gd` — conteúdo, setores e gatilhos focado.

O gate falha se qualquer etapa retornar exit code diferente de zero **ou** se o
log contiver `ERROR` ou `WARNING`. Por isso, testes não devem exercitar caminhos
que emitam erro/warning esperado; use APIs de teste que não logam (por exemplo,
`LevelManager.try_register_sector()`).

## Integração contínua

O workflow [`.github/workflows/ci.yml`](../.github/workflows/ci.yml) roda em
push para `main`, pull request e execução manual:

- **Gate headless:** instala as dependências, baixa o Godot 4.8 pinado e roda
  `tools/validate.sh`.
- **Export Linux:** baixa os templates oficiais, roda `tools/export_release.sh`
  e publica `build/linux/` como artefato.

O binário do Godot não é versionado; o CI o obtém da release oficial. Localmente,
use `GODOT_BIN=/caminho/para/godot tools/validate.sh`.

## Runner principal

```bash
godot --headless --path . --script res://tests/runner.gd
```

O runner imprime `PASS`/`FAIL` por verificação e um resumo final. Sai com `0`
quando tudo passa e `1` se qualquer verificação falhar. Cobertura atual:

| Caso | Cobertura |
|---|---|
| Unitário — `ItemManager` | Registro de itens/lore, coleta idempotente, sinais emitidos uma vez, conclusão de lore, prontidão de ending, reset de sessão. |
| Unitário — `LevelManager` | Registro de setor válido, recusa de setor nulo/inválido e de duplicata sem sobrescrever. |
| Integração — menu | Boot em `MENU`, `interact` espelhado em `ui_accept`, início de jogo com E física. |
| Integração — conteúdo | Carga de `game.tscn`/`sector_01`, HUD, fila de lore com dois unlocks no mesmo frame, ending automático e restart. |
| Integração — pausa/morte | `pause_requested`, resume por gamepad, `trigger_game_over`, telas visíveis e volta ao menu. |
| Integração — setores/triggers | `SectorGate` para `sector_02`, reposicionamento no spawn, `EndingTrigger` e `DeathTrigger`. |

## Smoke tests focados

Úteis quando uma área falha e você quer um log menor:

```bash
godot --headless --path . --script res://tests/ui_smoke.gd
godot --headless --path . --script res://tests/content_smoke.gd
godot --headless --path . --script res://tests/audio_smoke.gd
godot --headless --path . --script res://tests/settings_smoke.gd
godot --headless --path . --script res://tests/localization_smoke.gd
godot --headless --path . --script res://tests/accessibility_smoke.gd
```

`content_smoke.gd` também valida o momento assinatura: após fechar o leitor de
`lore_b`, o jogo permanece em `RUNNING`, a pressão não posicional dispara, o
painel da passagem abre, a luz do corredor apaga, a música sofre duck, a segunda
batida toca aos 1,8 s e só então o ending automático é emitido (ADR-0011). O
teste também confere que o fechamento do lore não toca `ui_resume`, que L2 usa
`sfx_signature_distant_door_01.wav`, que `_light_failure_fired` e o stream de L3
estão ativos, e que as legendas e a vibração são pedidas.

`audio_smoke.gd` também garante que o `game.tscn` não tenha um
`AudioListener3D` fixo: a `Camera3D` do Player precisa ser o listener 3D, para
que sons posicionais sigam o jogador e girem com a câmera. Ele confere ainda que
`item_pickup` aponta para `sfx_item_evidence_01.wav` (coleta como evidência).

## Localização

`tests/localization_smoke.gd` valida o S1-11:

- as três traduções (`pt_BR`, `en`, `es`) carregam e batem com
  `translations/strings.csv`;
- toda chave tem texto não vazio nos três idiomas e os marcadores de formatação
  (`%s`, `%d`) são consistentes;
- `TranslationServer` troca de locale e qualquer locale não suportado cai no
  fallback `pt_BR`;
- todo `text`/`interaction_prompt` de `.tscn` e todo campo player-facing de
  `.tres` é uma chave existente;
- uma cena real resolve o título via `atr()`.

O teste restaura o locale para não contaminar as demais suítes. Para adicionar
um idioma ou uma string, siga `docs/guides/localizacao.md`.

## Preferências e opções

`SettingsManager` (autoload) guarda volume linear por bus (`Master`, `Music`,
`SFX`, `UI`, `Ambience`), sensibilidade do look, inversão do eixo Y, FOV, escala
de texto, redução de movimento, legendas de narração, legendas de sons,
vibração, teclas e botões de gamepad em `user://settings.cfg`. Os volumes são
multiplicadores sobre o volume definido em `default_bus_layout.tres`; 0%
silencia o bus de fato. A câmera consulta sensibilidade, inversão, FOV e
redução de movimento do manager.

`scenes/ui/options_menu.tscn` é reutilizado no menu principal e na pausa. Ele
constrói os controles em runtime, grava ao fechar/sair e restaura padrões. O
`settings_smoke.gd` salva e restaura os valores originais para não contaminar
sessões reais.

## Acessibilidade

`tests/accessibility_smoke.gd` cobre a base de acessibilidade do S1-10 e do P2:

- limites da escala de texto (100%–150%) e aplicação sem acúmulo de override;
- persistência de escala, redução de movimento, legendas de narração, legendas
  de sons, vibração e teclas;
- remapeamento de teclado e gamepad no `InputMap`, com troca em conflito,
  restauração e preservação dos eixos analógicos (inclui o botão A, índice zero);
- leitor de lore com narração: transcrição visível com legendas ligadas, oculta
  para entradas com áudio quando desligadas e sempre visível para lore só-texto;
- captura no menu de opções: a coluna Gamepad grava o botão e atualiza o rótulo;
- legendas de sons: painel do HUD, fila de duas entradas, resolução de chave e
  opção desligada ignorando o pedido;
- vibração: `haptic_pulse_count` sobe com a opção ligada e não muda desligada
  (headless não tem gamepad; o teste verifica a fiação, não o motor).

O teste usa uma `LoreEntry` sintética com `ui_confirm.wav`, salva e restaura o
snapshot do jogador e espera o servidor de áudio liberar o playback antes de
encerrar (evita `WARNING`/`ERROR` de teardown no gate).

## Como adicionar um caso

1. Prefira recursos reais do projeto (`item_a.tres`, `sector_01_data.tres`) para
   testar o contrato que o jogo usa.
2. Use `_check(condição, mensagem)` para registrar uma verificação; falhas usam
   `push_error` e derrubam o exit code.
3. Em modo `--script`, o arquivo é compilado antes dos autoloads. Por isso:
   - acesse autoloads via `root.get_node("GameManager")` e `call()`;
   - não referencie estaticamente scripts que usam autoloads (ex.:
     `LevelManager`) — carregue com `load("res://...")` em runtime;
   - nomes de classe puramente de dados (`ItemDefinition`, `LoreEntry`,
     `SectorData`) podem ser usados normalmente.
4. Evite chamar funções que emitem `push_error`/`push_warning` esperado. Se
   precisar testar rejeição, exponha um caminho sem log, como
   `try_register_sector()`.
5. Rode `tools/validate.sh` antes de concluir a mudança.

## Áudio em headless

O driver de áudio headless é Dummy. O `SoundManager` mantém o roteamento e os
streams atribuídos, mas não inicia playback para não deixar playbacks vivos no
teardown. O `audio_smoke.gd` valida streams, loops, volumes e roteamento; o
balanço subjetivo do mix exige escuta manual em execução com janela.

## Validação do binário exportado

O modo `--release-smoke` é embutido no jogo e só age quando o binário é iniciado
com `-- --release-smoke`: o menu imprime `RELEASE_SMOKE_MENU`, inicia um novo
jogo e, ao carregar `sector_01`, imprime `RELEASE_SMOKE_OK` e encerra. O
`tools/export_release.sh` usa esse modo depois do export e falha se o binário
não bootar, não chegar ao setor ou se o log referenciar `godot_ai` /
`_mcp_game_helper`. Em execuções normais o argumento não existe e o fluxo do
jogo não muda.

