# Sign-off — Primeiro Polimento do Template de Horror (FASE 6 / team-polish)

> **Data:** 2026-12-09
> **Pipeline:** `team-polish` (performance + visual + áudio + QA)
> **Veredito:** **APROVADO** para fechamento do primeiro passe de polimento.
> **Gate:** `tools/validate.sh` exit 0, sem `ERROR`/`WARNING`.
> **Release:** `build/linux/HorrorTemplate.x86_64` reexportado e validado.

---

## 1. Entregas por fase

| Fase | Entrega | Evidência |
|---|---|---|
| 1 — Avaliação | Baseline de performance e sonda reutilizável | `production/reports/polish-01-performance.md`, `tools/perf_probe.gd` |
| 2 — Hardening | Política de vsync/FPS, job de performance separado, contagem de sombras | `project.godot`, `tools/perf_check.sh`, relatório de performance |
| 3 — Visual | Atmosfera, flicker, highlight de foco, bob/shake de câmera, orçamento de sombras | `production/reports/polish-01-visual.md` |
| 4 — Áudio | 21 WAVs CC0, bus `Ambience`, mix com limitador, crossfade, SFX, variações de passo, teardown | `production/reports/polish-01-audio.md`, `assets/audio/CREDITS.md` |
| 5 — QA/Hardening | Regressão, casos de borda, soak, stress e release | `production/reports/polish-01-qa.md` |
| 6 — Sign-off | Este documento | — |

---

## 2. Resultado final

### 2.1 Gate e testes

| Etapa | Resultado |
|---|---|
| `editor_import` | OK |
| `boot` | OK |
| `runner` | 99 passaram, 0 falharam |
| `audio_smoke` | 89 verificações OK |
| `ui_smoke` | 35 verificações OK |
| `content_smoke` | 43 verificações OK |
| **Total funcional** | **266 checks** |

### 2.2 Performance

| Métrica | Pior medição | Orçamento | Situação |
|---|---:|---:|---|
| Frame p95 | 1,13 ms | 16,67 ms | OK |
| Draw calls | 46 | 500 | OK |
| Primitivas | 644 | 1.000.000 | OK |
| RAM estática | 94,99 MB | 300 MB | OK |
| VRAM | 88,46 MB | 512 MB | OK |
| Carga do setor | 204 ms | 1.000 ms | OK |
| Luzes com sombra/setor | 3 | 3 | OK |

- `perf_check.sh --headless`: 14 verificações OK.
- `perf_check.sh --windowed`: 23 verificações OK.
- Soak: 900 frames sem erro/warning; 20 ciclos de setor com 0 órfãos e memória
  estável.

### 2.3 Release

- Export em staging limpo, sem `godot_ai`, `_mcp_game_helper`, `tests/`,
  `tools/` ou `.godot/`.
- Boot do binário sem `ERROR`/`WARNING`.
- `-- --release-smoke` validou menu + carga de `sector_01`.
- Nenhuma referência a ferramentas de dev no binário.

---

## 3. Critérios de pronto

- [x] Loop jogável: menu → exploração → item/lore → gate → morte/ending → restart.
- [x] HUD com crosshair, prompt contextual e painel de status.
- [x] Áudio placeholder em Music, SFX, UI e Ambience, com passos posicionais.
- [x] Suíte headless e gate sem `ERROR`/`WARNING`.
- [x] Performance dentro do orçamento aprovado (60 FPS @1080p com folga).
- [x] Export Linux limpo e validado.
- [x] Sign-off explícito do usuário sobre o resultado do polimento (aprovado em 2026-12-09).

---

## 4. Correção de regressão encontrada no QA

O polimento expôs um erro de `get_meta` no `interaction_highlight.gd` quando o
alvo não tinha o metadado `highlight_mesh`. A correção usa `has_meta()` antes da
leitura, preserva o destaque dos gates e mantém o gate oficial limpo.

---

## 5. Limitação conhecida

`--quit-after` (encerramento forçado do motor) pode reportar playbacks de áudio
vivos com driver real, pois ignora o gancho de quit gracioso. O fluxo real do
jogador e o gate headless não são afetados. Detalhes em `polish-01-qa.md` §5 e no
cabeçalho de `scripts/autoload/sound_manager.gd`.

---

## 6. Arquivos alterados/criados nesta rodada

**Performance/hardening:**
- `project.godot` (vsync/FPS documentados)
- `tools/perf_probe.gd`, `tools/perf_check.sh`

**Visual:**
- `scenes/main/game.tscn` (`WorldEnvironment`)
- `scenes/levels/sector_01.tscn`, `scenes/levels/sector_02.tscn`
- `scenes/player/player.tscn`
- `scripts/components/camera/camera_component.gd`
- `scripts/components/light/light_flicker.gd`
- `scripts/vfx/interaction_highlight.gd`
- `assets/shaders/interaction_highlight.gdshader`

**Áudio:**
- `assets/audio/**` (21 WAVs + imports, `CREDITS.md`)
- `scripts/autoload/sound_manager.gd`
- `scripts/components/audio/audio_component.gd`
- `default_bus_layout.tres`
- `tools/generate_audio_placeholders.py`

**Testes/documentação:**
- `tests/audio_smoke.gd`
- `production/reports/polish-01-performance.md`
- `production/reports/polish-01-visual.md`
- `production/reports/polish-01-audio.md`
- `production/reports/polish-01-qa.md`
- `production/reports/polish-01-signoff.md` (este arquivo)
- `production/sprints/sprint-01.md`

**Release:**
- `build/linux/HorrorTemplate.x86_64` (+ `liblimboai...so`) reexportado.

---

## 7. Próximos passos sugeridos

1. Escuta manual do mix em fones e caixas para calibrar volumes finais.
2. Substituir placeholders por arte/áudio finais mantendo o orçamento e rodando
   `tools/perf_check.sh`.
3. Decidir sobre menu de opções (S1-08) e CI remoto (S1-18), que dependem de
   escolhas do usuário.
4. Manter `tools/validate.sh` como gate obrigatório a cada mudança.
