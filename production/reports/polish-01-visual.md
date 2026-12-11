# Relatório de Polimento Visual — Template de Horror (FASE 3 / team-polish)

> **Data:** 2026-12-08  
> **Responsável:** Technical Artist  
> **Escopo:** primeiro passe de atmosfera/feedback visual (graybox) nos setores 01/02, player e HUD de interação.  
> **Restrições respeitadas:** sem assets externos de licença incerta; sem edição de `project.godot`, `tools/**`, áudio/bus/sound_manager, EventBus, LevelManager, Game, interaction_component, testes, README, sprints, addons. Nenhum `tools/validate.sh`, `--editor --quit` ou `tools/export_release.sh` executado.

## 1. Direção visual (contida, coerente com graybox)

Objetivo: reforçar leitura de horror industrial/liminal sem refazer arte.

- **Tom:** frio, baixo contraste de cor, sombras pesadas, névoa curta para "apagar" o fundo.
- **Guia de luz:** quente âmbar = zona de interesse/coleta; frio azulado = saída; vermelho = perigo (void). A lanterna do player continua sendo a ferramenta de leitura.
- **Legibilidade:** sinais "SAÍDA"/"NÃO PISE" mais visíveis; destaque sutil no item focado.
- **Conforto:** bob/sway e shake são pequenos e desligáveis por export; sem shake no ending.

## 2. Mudanças por arquivo/cena

| Arquivo | Mudança | Motivo / custo |
|---|---|---|
| `scenes/main/game.tscn` (somente `WorldEnvironment`) | Ambiente ajustado: `ambient_light_energy` 0.35→0.28, cor ambiente mais fria, `tonemap_exposure` 1.05, `adjustment` ligado (brightness 0.98, contrast 1.12, saturation 0.85), `fog_enabled` leve (`density` 0.012, cor escura, `volumetric_fog_enabled=false`, `ssao_enabled=false`, `glow_enabled=false`). | Atmosfera mais opressiva com custo baixo. Fog não-volumétrico e sem SSAO/glow evita custo de pós-processo pesado. |
| `scenes/levels/sector_01.tscn` | `LightCold` (saída) levemente mais fria/brilhante (0.9→1.1, range 8.0→8.5) para guiar saída; `LightVoid` ganhou flicker sutil via script; placas `ExitSign`/`VoidWarning` com modulate mais legível. ExtResource do flicker adicionada. | Guia de leitura + tensão localizada no perigo. Sem novas luzes. |
| `scenes/levels/sector_02.tscn` | `LightExit` reforçada (1.6→1.8, range 8.0→8.5) com flicker muito leve; `ExitSign` mais legível. ExtResource do flicker adicionada. | Reforça objetivo de escape; mantém orçamento. |
| `scenes/player/player.tscn` | Adicionado nó `InteractionHighlight` (Node) com script de destaque. Nenhuma mudança em física/input/colisão/câmera/áudio. | Feedback visual de interação sem tocar em `interaction_component.gd`. |
| `scripts/components/camera/camera_component.gd` | Bob/sway sutil baseado na velocidade horizontal real do corpo (não no input) + shake curto no sinal `EventBus.player_died`; ambos desligáveis por exports (`bob_enabled`, `shake_enabled`). Retorno suave ao repouso; sem bob quando gameplay desabilitado. Preserva pitch/yaw existentes. | Juice contido; sem motion sickness por padrão baixo; sem alterar jogabilidade. |
| `scripts/components/light/light_flicker.gd` (**novo**) | Flicker determinístico (senos) modulando `light_energy` em torno do valor base; exports para habilitar/ajuste. Sem alocação por frame, sem Timer/Random por tick. | Custo desprezível (1 cálculo/frame por luz com script). |
| `scripts/vfx/interaction_highlight.gd` (**novo**) | Escuta `EventBus.interaction_focus_changed`; aplica `material_overlay` Fresnel aditivo compartilhado no `MeshInstance3D` do alvo focado; aceita o metadado `highlight_mesh` para alvos sem malha própria (gates); limpa ao perder foco/sair. Não aloca material por foco. | S1-13: feedback de foco. 1 draw extra apenas no alvo focado. |
| `assets/shaders/interaction_highlight.gdshader` (**novo**) | Shader espacial `unshaded`, `blend_add`, `depth_draw_never`, `cull_disabled`; fresnel + pulso suave. | Barato e legível sobre graybox. |
| `scripts/ui/hud.gd` | **Não alterado** (conforme propriedade). | — |
| `scripts/components/interaction/interaction_component.gd` | **Não alterado** (conforme restrição). | — |

## 3. Contagem de luzes e sombras (por setor)

### Sector 01 (`sector_01.tscn`)
| Luz | Tipo | Sombra | Observação |
|---|---:|:---:|---|
| LightWarm | OmniLight3D | **SIM** | Zona quente/itens |
| LightCold | OmniLight3D | **SIM** | Guia da saída |
| LightVoid | OmniLight3D | **SIM** | Perigo (flicker sutil) |
| LightFill | OmniLight3D | não | Preenchimento barato |
| PickupItem Glow (x2 instâncias) | OmniLight3D | não | Já existente, shadow off |

**Total setor 01:** 4 luzes Omni no cenário, **3 com sombra**.

### Sector 02 (`sector_02.tscn`)
| Luz | Tipo | Sombra | Observação |
|---|---:|:---:|---|
| LightWarm | OmniLight3D | **SIM** | Centro |
| LightExit | OmniLight3D | **SIM** | Guia da saída (flicker leve) |
| LightFill | OmniLight3D | não | Preenchimento |

**Total setor 02:** 3 luzes Omni no cenário, **2 com sombra**.

### Player (`player.tscn`)
| Luz | Tipo | Sombra | Observação |
|---|---:|:---:|---|
| Flashlight | SpotLight3D | **SIM** | Desligada por padrão (`visible=false`); controlada pelo LightComponent. |

**Orçamento:** ≤3 luzes com sombra por setor — **ATENDIDO** (3 no setor 01, 2 no setor 02; lanterna do player é única e sob controle do jogador). Nenhuma sombra em props pequenos.

## 4. Custo estimado

- **Fog não-volumétrico + adjustment:** custo fixo baixo de pós-processo de tela (1 pass de fog/adjustment do ambiente). Sem SSAO, sem glow, sem volumetric fog.
- **Flicker:** 2 luzes com script (1 por setor), ~algumas operações trigonométricas/frame por luz. Desprezível.
- **Highlight de interação:** 1 `ShaderMaterial` compartilhado + 1 draw extra apenas enquanto há alvo com `MeshInstance3D` focado. Zero alocação por frame.
- **Bob/sway/shake:** aritmética simples no `_process` da câmera; sem nós extras.
- **Draw calls/primitivas:** sem novas malhas; overlay adiciona no máximo 1 draw quando ativo.
- **VRAM:** sem texturas novas.

Estimativa: impacto esperado bem abaixo da margem do baseline (`polish-01-performance.md`: 0,40–0,78 ms frame; orçamento 16,67 ms). Requer confirmação do performance-analyst no próximo passe de medição.

## 5. Flags/parâmetros de desligamento (degradação graciosa)

| Efeito | Onde | Flag/parâmetro | Default |
|---|---|---|---|
| Bob/sway de câmera | `CameraComponent` (CameraComponent no player) | `bob_enabled` | `true` |
| Shake de morte | `CameraComponent` | `shake_enabled` | `true` |
| Intensidade/frequência do bob | `CameraComponent` | `bob_amplitude`, `bob_sway`, `bob_frequency`, `bob_run_multiplier`, `bob_return_speed` | valores contidos |
| Intensidade/duração shake | `CameraComponent` | `shake_intensity`, `shake_duration` | 0.03 / 0.22s |
| Destaque de interação | `InteractionHighlight` (player.tscn) | `enabled`, `highlight_color` | `true` |
| Flicker por luz | nó `LightVoid`/`LightExit` | `enabled`, `flicker_amount`, `flicker_speed`, `dip_strength` | `true` (leve) |
| Fog/ajuste/tonemap | `WorldEnvironment` em `game.tscn` | propriedades do `Environment` (`fog_enabled`, `adjustment_enabled`, etc.) | fog+adjustment ligados, SSAO/glow/volumetric desligados |

Não há menu de opções ainda; os exports ficam prontos para wiring futuro.

## 6. Comandos de verificação executados

```bash
# Boot/headless rápido (não mexe em .godot de forma invasiva além do normal)
GODOT=/mnt/Xray256/Godot_v4.7.2-stable_linux.x86_64/Godot_v4.7.2-stable_linux.x86_64
$GODOT --headless --path . --quit-after 3

# Smoke UI (existente)
/usr/bin/timeout 120 $GODOT --headless --path . --script res://tests/ui_smoke.gd

# Smoke de conteúdo (existente)
/usr/bin/timeout 180 $GODOT --headless --path . --script res://tests/content_smoke.gd
```

**Resultados:** `--quit-after 3` OK (boot limpo). `tests/ui_smoke.gd` **PASS** (todos os checks OK). `tests/content_smoke.gd` **PASS** ("OK: conteúdo S1-04 validado").

Não executei `tools/validate.sh`, `--editor --quit` nem `tools/export_release.sh` (conflito com trabalho paralelo no mesmo `.godot`).

## 7. Riscos / pendências

1. **Highlight no gate/porta (resolvido)**: o `SectorGate` é um `Area3D` sem `MeshInstance3D` filho. O `InteractionHighlight` agora aceita o metadado `highlight_mesh` (NodePath relativo ao alvo), e os gates apontam para a malha irmã: `GateToSector02` → `../DoorPanel` e `ReturnGate` → `../ReturnPanel`. Nenhuma mudança em interação/gameplay.
2. **Fog global no `WorldEnvironment`**: afeta os dois setores (carregados sob o mesmo `game.tscn`), o que é coerente aqui; se futuramente houver setores externos/diurnos, mover Environment para por-setor.
3. **Camera bob usa velocidade horizontal real**: evita balançar parado contra parede; a heurística de "correndo" usa limiar de velocidade (>3.6). Se `MovementData` mudar muito, o limiar pode ficar levemente desalinhado (visual apenas).
4. **Não medi performance com perf_probe**: ferramenta é do performance-analyst e o `.godot` está em uso paralelo. O custo teórico é baixo (ver seção 4).
5. **Conflito potencial de merge**: `game.tscn` (WorldEnvironment) foi editado por mim; o performance-analyst informou que mexeria em `project.godot` e `tools/perf_check.sh` — sem sobreposição de arquivo. Sound-designer mexe em áudio/bus/sound_manager — sem sobreposição.
6. **Aviso de leak de áudio no exit** (pré-existente, documentado no relatório de performance): não relacionado às mudanças visuais.

## 8. Arquivos novos

- `assets/shaders/interaction_highlight.gdshader`
- `scripts/vfx/interaction_highlight.gd`
- `scripts/components/light/light_flicker.gd`
- `production/reports/polish-01-visual.md` (este relatório)
