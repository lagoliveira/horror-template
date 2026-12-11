# Relatório de QA e Hardening — Template de Horror (FASE 5 / team-polish)

> **Data:** 2026-12-09
> **Responsável:** QA Lead / agente principal
> **Escopo:** regressão completa, casos de borda de áudio/UI, soak, stress,
> performance e validação do binário exportado.
> **Veredito:** **PASS** — gate, performance e release verdes; uma limitação de
> encerramento forçado documentada e sem impacto no fluxo real do jogador.

---

## 1. Matriz de execução

| # | Frente | Comando | Resultado |
|---|---|---|---|
| 1 | Gate oficial | `tools/validate.sh` | **OK** — 6 etapas, 0 `ERROR`/`WARNING` |
| 2 | Editor/import | `--headless --editor --quit` | **OK** |
| 3 | Boot | `--headless --quit-after 3` | **OK** |
| 4 | Runner unitário/integração | `tests/runner.gd` | **OK** — 99 passaram, 0 falharam |
| 5 | Áudio | `tests/audio_smoke.gd` | **OK** — 89 verificações |
| 6 | UI | `tests/ui_smoke.gd` | **OK** — 35 verificações |
| 7 | Conteúdo | `tests/content_smoke.gd` | **OK** — 43 verificações |
| 8 | Performance headless | `tools/perf_check.sh --headless` | **OK** — 14 verificações |
| 9 | Performance windowed | `tools/perf_check.sh --windowed` | **OK** — 23 verificações |
| 10 | Soak headless | `--headless --quit-after 900` | **OK** — sem erro/warning |
| 11 | Encerramento real | quit gracioso com driver de áudio | **OK** — sem vazamentos no log |
| 12 | Export release | `tools/export_release.sh` | **OK** — boot + `--release-smoke` |

**Total de verificações automatizadas:** 99 + 89 + 35 + 43 = **266** checks
funcionais, além de 37 checks de performance.

---

## 2. Gate e regressão

O primeiro `tools/validate.sh` desta fase **falhou** no `ui_smoke`:

```
ERROR: The object does not have any 'meta' values with the key 'highlight_mesh'.
   at: get_meta (core/object/object.cpp:1053)
   scripts/vfx/interaction_highlight.gd:64
```

**Causa:** no Godot 4.7, `get_meta(chave, default)` ainda emite `ERROR` quando a
chave não existe. O caminho de foco com alvo sem o metadado (caso do `FakeTarget`
do smoke) disparava o erro, e o gate trata `ERROR` como falha.

**Correção:** consultar `has_meta()` antes de `get_meta()`, mantendo o suporte ao
metadado `highlight_mesh` dos gates. Nenhuma mudança de comportamento visual ou
gameplay.

**Re-execução:** gate completo verde, sem `ERROR`/`WARNING`.

---

## 3. Casos de borda cobertos

### 3.1 Áudio

Adicionados ao `audio_smoke.gd` nesta fase:

- IDs desconhecidos de UI e SFX são ignorados sem alterar o stream atual.
- Repetir a ambiência ativa não reinicia o loop nem altera o volume.
- ID de ambiência desconhecido desliga a camada sem erro.
- Todos os 4 buses têm volume audível, não estão mudos e enviam ao `Master`.
- Os 21 streams esperados (UI, SFX, música e ambiência) existem e têm duração.
- Música e ambiência em loop; one-shots sem loop forçado.
- Pool de 4 vozes de SFX e par de players de ambiência.

### 3.2 UI / fluxo

O `ui_smoke` cobre, entre outros:

- Boot no menu, novo jogo, pausa por menu e por lore.
- Fila de dois lore no mesmo frame.
- Ending pendente ao retomar, restart a partir do ending.
- HUD, prompt contextual e dica de controles com botões de gamepad (B/Start/X).
- Game over e retorno ao menu.

### 3.3 Conteúdo

O `content_smoke` cobre coleta A/B, ending automático, troca de setor, ending
explícito, game over e reinício de sessão.

---

## 4. Soak e stress

| Teste | Carga | Resultado |
|---|---|---|
| Soak de boot headless | 900 frames | Sem `ERROR`/`WARNING`; exit 0 |
| Ciclos de setor | 20 transições (`leak_cycles`) | `delta_objects=6` (≤10), `delta_mem=0.13 MB` (≤2 MB), 0 órfãos |
| Frame p95 (windowed) | menu/setor 01/setor 02 | 0,53 / 0,83 / 1,13 ms (orçamento 16,67 ms) |
| Draw calls | pior cenário | 46 (orçamento 500) |
| Primitivas | pior cenário | 644 (orçamento 1.000.000) |
| VRAM | pior cenário | 88,46 MB (orçamento 512 MB) |
| RAM estática | pior cenário | 94,99 MB (orçamento 300 MB) |
| Luzes com sombra | setor 01 / setor 02 | 3 / 2 (orçamento ≤3) |
| Carga do setor | startup | 204 ms (orçamento 1.000 ms) |

O soak com driver de áudio real confirmou que o **fechamento normal** libera
playbacks e streams sem vazamento.

---

## 5. Limitação conhecida

`--quit-after` força o encerramento e ignora o gancho de quit gracioso do
`SoundManager`. Com driver de áudio real, esse caminho específico reporta:

```
WARNING: 4 ObjectDB instances were leaked at exit
ERROR: 2 resources still in use at exit
```

Isso **não ocorre** no fluxo do jogador (menu → Sair ou fechar janela) nem no
gate headless, que não inicia playback. A limitação está documentada no cabeçalho
de `sound_manager.gd` e no relatório de áudio. Não foi tratada como bug de release
porque o binário exportado usa o caminho normal de encerramento.

---

## 6. Export de release

`tools/export_release.sh` foi reexecutado após todo o polimento:

- Staging limpo sem `addons/godot_ai`, `_mcp_game_helper`, `[editor_plugins]`,
  `tests/`, `tools/` e `.godot/`.
- Binário: `build/linux/HorrorTemplate.x86_64`.
- Boot headless do binário: sem `ERROR`/`WARNING`.
- `-- --release-smoke`: menu + carga de `sector_01` validados.
- Nenhuma referência a ferramentas de dev no binário ou nos logs.

---

## 7. Riscos residuais

| Risco | Prob. | Impacto | Mitigação |
|---|---|---|---|
| Balanço de áudio subjetivo | Média | Baixo | Placeholders CC0; revisar com assets finais. |
| Vazamento no quit forçado | Baixa | Baixo | Documentado; caminho real limpo. |
| Setor novo sem ambiência | Baixa | Baixo | Registrar ID em `DEFAULT_AMBIENCE_PATHS`/`SECTOR_AMBIENCE`. |
| Arte final elevar draw calls/VRAM | Média | Médio | Orçamento e `tools/perf_check.sh` já disponíveis. |

---

## 8. Recomendação

**Aprovado para sign-off do primeiro polimento.** O template mantém o loop
jogável, o gate está limpo, o orçamento de performance tem folga ampla e o
binário de release foi revalidado com o conteúdo final desta rodada.
