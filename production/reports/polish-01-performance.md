# Relatório de Performance — Template de Horror (Loop Jogável)

> **Fase:** team-polish / FASE 1 (Avaliação)
> **Data:** 2026-12-08
> **Responsável:** Performance Analyst
> **Escopo:** menu principal, gameplay dos setores 01 e 02, telas de pausa,
> game over e ending, tempos de carga/inicialização e estabilidade de memória.
> **Natureza do projeto:** template/graybox — a arte e o áudio são placeholders
> (CC0). **A ausência de arte final não é um problema de performance**; é o
> principal **risco futuro** e é tratada como tal neste relatório.

> **Revalidação em Godot 4.8 (2026-12-12):** o orçamento foi reexecutado no
> mesmo host com `tools/perf_check.sh --headless` (14 verificações) e
> `--windowed` (23 verificações), ambos com `RESULTADO: OK`. Não houve mudança
> de gameplay, layout ou configuração de performance; as cenas apenas receberam
> a migração de formato do 4.8 (UIDs/`unique_id`), e a engine foi atualizada de
> 4.7.2 para 4.8 (ADR-0010).
>
> | Cenário (windowed) | frame p95 | draw calls | primitivas | RAM | VRAM |
> |---|---|---|---|---|---|
> | Menu | 0,626 ms | 11 | 586 | 109,12 MB | 39,32 MB |
> | Sector 01 ativo | 1,141 ms | 16 | 232 | 132,27 MB | 120,32 MB |
> | Sector 02 ativo | 1,521 ms | 45 | 620 | 132,75 MB | 120,58 MB |
>
> Inicialização: `sector_from_request_ms=198,1`. Vazamento em 20 trocas:
> `delta_objects=6`, `delta_mem_mb=0,13`, `peak_orphans=0`, `final_orphans=0`.
> No modo headless, `frame_ms_p95` ficou entre 6,951 ms e 7,956 ms; a diferença
> em relação ao windowed é esperada pelo renderer dummy e pela forma de medição.
> A seção 2.1 abaixo mantém o ambiente original da medição de 2026-12-08.

---

## 1. Resumo executivo

O loop jogável **roda com folga extrema** no hardware de medição. Em 1080p
(nominal), o custo de CPU + submissão ficou entre **0,40 ms e 0,78 ms por
frame** (média), com p95 ≤ **1,21 ms** e pico de **2,77 ms** — tudo **muito
abaixo do orçamento de 16,67 ms** para 60 FPS. O frame limitado por apresentação
(compositor com vsync) fica em **~5 ms (~200 FPS)**. Contagem de draw calls
(11–27) e primitivas (≤ 1.040) é trivial, como esperado de uma cena graybox.

Não há **violação de orçamento** hoje nem **vazamento** detectado: 20 transições
de setor ida-e-volta mantiveram objetos, nós, órfãos, recursos e memória
estáveis. Os 5 riscos/gargalos abaixo são **antecipatórios** (arte final, sombras,
apresentação em GPU fraca, custo de boot do LimboAI e um vazamento benigno de
teardown de áudio), priorizados por impacto potencial.

**Entregável criado:** ferramenta reutilizável `tools/perf_probe.gd` (comentada
em pt-BR), que não altera cenas/scripts de jogo e não faz parte do gate
`tools/validate.sh`.

---

## 2. Metodologia e ambiente

### 2.1 Ambiente de medição

| Item | Valor |
|------|-------|
| Engine | Godot 4.7.2 stable (`ed1daf0bf`), Forward+, Jolt Physics |
| SO | CachyOS, Linux 7.3.7-2 |
| CPU | Intel Xeon E5-2697A v4 @ 2.60 GHz (16C/32T) |
| RAM | 31 GiB |
| GPU | AMD Radeon RX 6600M (RADV NAVI23), Vulkan 1.4 |
| Driver de vídeo | X11 via compositor **Smithay X WM** |
| Monitores | 3440×1440 (host); janela do jogo fixada em **1205×1388** pelo WM |

### 2.2 Ferramenta: `tools/perf_probe.gd`

Sonda `SceneTree` reutilizável (roda como main loop via `--script`), no mesmo
estilo de `tests/runner.gd`. Ela troca de cena por conta própria e **não** altera
cenas, scripts de jogo, `project.godot` ou o pipeline de export.

Cenários:

| Cenário | O que mede |
|--------|-----------|
| `menu` | Menu principal parado |
| `sector01` | `game.tscn` com setor 01 no spawn |
| `sector01_active` | Setor 01 com movimento + corrida + lanterna + giro de câmera |
| `sector02` | Transição real sector_01 → sector_02 |
| `sector02_active` | Setor 02 em modo ativo |
| `pause` | Setor 01 com árvore pausada (overlay de pausa) |
| `game_over` | Setor 01 em `GAME_OVER` |
| `ending` | Setor 01 em `ENDING` |
| `startup` | Tempo até o menu e até o setor jogável |
| `leak_cycles` | 20 transições de setor observando crescimento |

Saída em linhas estáveis `PERF_WINDOW` / `PERF_SUMMARY` / `PERF_LOAD` /
`PERF_LEAK` / `PERF_ERROR` para parsing. Não usa `push_warning`/`push_error`.

Exemplo (janela real, GPU):

```bash
GODOT_BIN=/caminho/godot
$GODOT_BIN --path . --resolution 1920x1080 --windowed \
  --script res://tools/perf_probe.gd -- --scenario=sector01 --warmup=60 --frames=300
```

Headless (CPU/memória/vazamento — **não** mede render):

```bash
$GODOT_BIN --headless --path . \
  --script res://tools/perf_probe.gd -- --scenario=leak_cycles
```

### 2.3 Limitações explícitas (honestidade dos números)

1. **Resolução da janela:** o compositor Smithay X WM **ignora** pedidos de
   tamanho (`window_set_size` / `--resolution`). A janela efetiva ficou em
   **1205×1388 ≈ 1,67 MP**, ~19% menos pixels que 1080p (2,07 MP). Os números de
   GPU são, portanto, **levemente otimistas**; o custo de CPU/submissão **não**
   depende disso.
2. **`--headless` = renderer dummy:** draw calls, primitivas e VRAM retornam 0.
   Headless foi usado só para startup e vazamento/contagem de objetos.
3. **Monitores `TIME_PROCESS`, `TIME_PHYSICS_PROCESS`, `TIME_FPS` e `PHYSICS_3D_*`
   retornam 0 (ou 1,0) sob main loop `--script`** neste build. Eles **não** foram
   usados como sinal de CPU. O custo de CPU foi derivado de **delta de wall-clock**
   e de **cenários diferenciais** (menu vs. setor vs. setor ativo).
4. **Binário de release não aceita overrides de caminho** (compilado sem
   `disable_path_overrides`); portanto a sonda **não roda no binário exportado**.
   A comparação debug×release foi feita por **diferença de tempo de processo**
   (`--quit-after`) e não via `--script`.
5. **Alocações sub-frame em GDScript** (churn de `RefCounted`) não são observáveis
   diretamente; usamos **contagem de objetos/nós/recursos** como proxy (estável).
6. **O `PERF_SUMMARY` em janela imprime um `ERROR: 1 resources still in use` de
   teardown de áudio** (ver §7) — artefato de encerramento com driver de áudio
   real, **ausente em headless**. Não afeta o gate.

---

## 3. Métricas medidas — frame, render e memória

Janela real, vsync desligado, warmup 60 / medição 300 frames. `frame_ms` é
CPU+submissão (uncapped). "presente ~5 ms" é o frame limitado pelo compositor.

| Cenário | frame mean (ms) | p95 (ms) | max (ms) | draw calls (mean/max) | primitivas (mean/max) | RAM estática (MB) | VRAM (MB) | nós | objetos |
|---------|-----------------|----------|----------|-----------------------|-----------------------|-------------------|-----------|-----|---------|
| menu | 0,396 | 0,589 | 0,861 | 11 / 11 | 586 / 586 | 82,78 | 36,72 | 27 | 1731 |
| sector01 | 0,739 | 1,004 | 1,604 | 17 / 17 | 268 / 268 | 92,37 | 114,34 | 150 | 2015 |
| sector01_active | 0,730 | 0,995 | 1,541 | 9,7 / 16 | 146 / 232 | 92,37 | 114,34 | 150 | 2015 |
| sector02 | 0,773 | 1,210 | 1,546 | 11 / 11 | 168 / 168 | 92,43 | 114,34 | 143 | 2008 |
| sector02_active | 0,782 | 1,212 | 2,774 | 14,1 / 18 | 204 / 260 | 92,70 | 114,59 | 143 | 2012 |
| pause | 0,741 | 1,068 | 1,251 | 27 / 27 | 1040 / 1040 | 92,80 | 114,74 | 150 | 2021 |
| game_over | 0,749 | 1,098 | 1,528 | 24 / 24 | 926 / 926 | 92,79 | 114,74 | 150 | 2021 |
| ending | 0,762 | 1,033 | 1,711 | 24 / 24 | 912 / 912 | 92,80 | 114,74 | 150 | 2021 |

Contexto de cena (`_count_scene_nodes`):

- **sector_01:** 140 nós, 17 `MeshInstance3D`, **7 luzes** (inclui a lanterna do
  player), 4 `Area3D`, 10 `StaticBody3D`, 1 `CharacterBody3D`.
- **sector_02:** 133 nós, 18 `MeshInstance3D`, **4 luzes**, 2 `Area3D`,
  10 `StaticBody3D`, 1 `CharacterBody3D`.
- Player: 1 `SpotLight3D` (lanterna, `shadow_enabled`, oculta por padrão).

Leitura:

- **Menus/overlays de UI** têm mais draw calls/primitivas que os setores
  (ex.: `pause` = 27 draw calls / 1.040 primitivas) porque o HUD usa `Control`
  com `draw` em canvas; ainda assim é custo desprezível.
- **Modo ativo reduz** draw calls médios (17 → 9,7 no setor 01) por
  culling de frustum quando a câmera gira — não é regressão.
- **VRAM** sobe de ~37 MB (menu) para ~114 MB (gameplay): texturas (72 MB),
  buffers (26 MB), lump de cena. Delta de RAM estática ao entrar no gameplay
  ≈ **+9,6 MB** (malhas/luzes/texturas do setor).

---

## 4. Custo de CPU por sistema (análise diferencial)

Como os monitores de tempo do engine não funcionam sob `--script` (§2.3), o
custo por sistema foi inferido por **diferenças entre cenários** + leitura de
código. Todos os números abaixo são **ordem de grandeza**, não instrumentação
por função (não modificamos scripts de gameplay para medir).

| Sistema | Onde (arquivo:linha) | Custo observado | Notas |
|--------|----------------------|-----------------|-------|
| Pipeline do player (input→HSM→`move_and_slide`→interação→áudio→luz→hooks) | `scripts/characters/character_base.gd:59`, `:66`; `scripts/components/component.gd:81`,`:87` | ~0,33 ms (sector01 − menu) | Um único `CharacterBody3D`; `_process` itera câmera + `_process_component` de 6 componentes |
| LevelManager (carga assíncrona de setor) | `scripts/main/level_manager.gd:182`,`:190`,`:192` | Pico pontual na troca, ~0 em regime | `load_threaded_request`; `queue_free` do setor antigo; player persistente reposicionado |
| HUD | `scenes/ui/hud.tscn` | Incluído no total de UI | Sem `_process` pesado |
| EventBus (sinais) | `scripts/autoload/event_bus.gd` | Desprezível | Sinais conectados/desconectados em pares (§6) |
| Áudio | `scripts/autoload/sound_manager.gd` | Desprezível em regime | 2 `AudioStreamPlayer`; `play_ui`/`set_music_context` |
| Física (Jolt) | — | Não isolável (monitores=0) | 10 corpos estáticos + 1 personagem por setor; delta de frame ~0,3–0,4 ms |
| IA / LimboAI | `scenes/player/player.tscn` (único `LimboHSM`) | Incluído no pipeline do player | **Nenhum agente de IA nos setores** — só a HSM do player |

Diferenças-chave: `sector01` (0,739) − `menu` (0,396) ≈ **0,34 ms** = custo de
mundo + player + física do setor 01. `sector01_active` ≈ `sector01` confirma que
movimento/corrida/lanterna giram o mesmo orçamento (culling compensa o resto).
`sector02_active` tem o maior pico (2,77 ms) mas a média é 0,78 ms — é ruído de
compositor, não carga sustentada.

---

## 5. Inicialização e carga

`PERF_LOAD` (tempo a partir do primeiro frame do script; **não** inclui boot do
engine):

| Métrica | Janela real | Headless |
|--------|-------------|----------|
| Menu pronto | **37,1 ms** | 27,1 ms |
| Setor jogável após pedido (`start_new_game`) | **184,8 ms** | 131,4 ms |
| Setor jogável desde o início do script | **226,2 ms** | 186,0 ms |

O custo de carga do setor (~185 ms janela) é dominado por `load_threaded_request`
+ upload de texturas/malhas na GPU (headless é ~53 ms mais rápido por não
subir VRAM). Ordem de grandeza confortável; não há tela de loading bloqueante.

**Boot do processo (wall-clock, `--quit-after`):** debug ≈ **712 ms**; release ≈
**583 ms**. O release inicia **~130 ms (~18%) mais rápido** por não carregar o
autoload `_mcp_game_helper` do godot_ai e por empacotar `.pck` embutido.

---

## 6. Alocações, recriação de nós e vazamentos

**Teste de vazamento (`leak_cycles`, 20 transições ida-e-volta):**

| Métrica | Base | Final | Δ | Pico |
|--------|------|-------|---|------|
| Objetos | 2013 | 2012 | **−1** | — |
| Nós | 150 | 150 | **0** | 150 |
| Órfãos | 0 | 0 | **0** | 0 |
| Recursos | 121 | 121 | **0** | — |
| RAM estática | 91,80 MB | 91,90 MB | **+0,10 MB** | — |

Headless: Δ objetos 0, Δ memória +0,04 MB. **Conclusão: a troca de setor não
recria nem vaza nós/recursos.** Evidências de código:

- `level_manager.gd:190` faz `queue_free()` do setor anterior antes de
  instanciar o novo (`:192`); o `Player` é persistente e apenas reposicionado.
- `item_component.gd:64-67` faz `queue_free()` e zera a referência do visual.
- Sinais: 32 `connect` no código contra 24 linhas de `is_connected`/`disconnect`
  — pares em `pause_menu`, `game_over`, `ending` e HUD (todos desconectam em
  `_exit_tree`). Sem conexões penduradas.
- Fila do `LoreReader` (`lore_reader.gd:24`,`:68`,`:104-105`) usa `Array` +
  `pop_front`; é curta e drenada por `await`, sem crescimento ilimitado.
- Não há `Timer.new()` nem `instantiate()` dentro de `_process`/`_physics_process`
  em lugar nenhum (os dois `instantiate` estão em carga de setor e item equipado).

**Único achado de memória (benigno, só no encerramento):** com **driver de áudio
real**, ao sair o engine reporta:

```
WARNING: 2 ObjectDB instances were leaked at exit
ERROR: 1 resources still in use
  Leaked instance: AudioStreamWAV / AudioStreamPlaybackWAV
  Resource still in use: res://assets/audio/music/menu_loop.wav
```

O `SoundManager` **limpa** corretamente em `_exit_tree`
(`sound_manager.gd:94-107`, `:143-145`), mas o *playback* da trilha ainda segura
o `AudioStreamWAV` no instante do teardown do `ObjectDB`. **Em headless (driver
Dummy) não ocorre** — `--headless --quit-after 3` gera **0 ERROR/WARNING** — por
isso o gate `tools/validate.sh` passa. É **teardown-only**, não vaza durante o
jogo, e **não** se acumula. Ainda assim vale silenciar (§9) para manter logs
limpos e evitar falsos alarmes em CI com áudio real.

---

## 7. LimboAI com e sem carregado

LimboAI é uma **GDExtension nativa** (4–6 MB por plataforma) e é a **base de
classe** da HSM do projeto: `CharacterStateMachine extends LimboHSM` e os estados
`extends LimboState`. **Remover o addon quebra o parse das scripts** — logo a
comparação "sem LimboAI" **não é viável sem reescrever a arquitetura de HSM**.

O que foi medido de forma **não destrutiva** (micro-projeto descartável em
`/tmp`, sem tocar no projeto principal):

- **Custo de init isolado:** projeto mínimo sem addon = **517 ms** (mín. de 8
  boots); com a mesma `.gdextension`/`.so` = **780 ms** → **≈ +263 ms de boot
  único** (lib *debug/editor*, 6 MB; o release usa a `.so` menor de 4 MB, então o
  custo real de release tende a ser menor). Validação: `ClassDB.class_exists`
  de `LimboHSM`/`LimboState` = `true` só com o addon presente.
- **Custo em regime:** só materializa quando há nós HSM. O template cria
  **exatamente 1** HSM (o player) e **não há agentes de IA / behavior trees nos
  setores** (grep em `scenes/` só encontra `player.tscn`). Portanto o custo
  contínuo do LimboAI está **dentro** do ~0,33 ms do pipeline do player.

Conclusão: LimboAI é **aceitável** — um custo de boot único de ordem **0,26 s** e
custo por-frame limitado a uma HSM. Reavaliar apenas se forem adicionados NPCs
com behavior trees/navegação.

---

## 8. Debug (editor) × Release

Comparação por tempo de processo (`--quit-after 2` vs `--quit-after 3002`,
vsync desligado), melhor de 3 rodadas:

| Binário | Boot (ms) | Frame de menu (ms) | FPS (menu, uncapped) |
|--------|-----------|--------------------|----------------------|
| Debug (editor 4.7.2) | ~712 | ~0,38 | ~2500–2700 |
| Release (`build/linux/HorrorTemplate.x86_64`) | ~583 | ~0,38 | ~2500–2700 |

- **Release boota ~130 ms mais rápido** (sem o autoload `_mcp_game_helper`;
  confirmado por `game.gd` recusar release se o helper existir).
- **Frame de regime é idêntico** (menu graybox, limitado por apresentação). Não
  há ganho de FPS mensurável do release *neste template* porque o custo de CPU é
  mínimo; o ganho é em **tempo de boot e ausência de tooling**.
- Não foi possível rodar a sonda no release (overrides de caminho desativados) e
  o release sempre abre a cena inicial (menu) — não dá para trocar para
  `game.tscn` por CLI. Setores são idênticos em ambos os binários.

---

## 9. Orçamento — 60 FPS @ 1080p (APROVADO em 2026-12-08)

> **Status: APROVADO pelo usuário/Technical Director em 2026-12-08.** Os valores
> abaixo são o orçamento de produção vigente e são verificados automaticamente
> por `tools/perf_check.sh` (ver §13). Os números da Fase 1 foram preservados.

Alvo: **16,67 ms/frame**, 1080p. Orçamento **por categoria**:

### Frame time (16,67 ms)

| Categoria | Orçamento | Real medido | Status |
|-----------|-----------|-------------|--------|
| Lógica de gameplay (input/HSM/componentes/EventBus/HUD) | 3,00 ms | incluído no total | OK (total < 1 ms) |
| Física (Jolt) | 2,00 ms | incluído no total | OK |
| Renderização (submissão Forward+ + sombras) | 8,00 ms | incluído no total | OK |
| Áudio | 0,50 ms | ~0 | OK |
| IA (LimboAI HSM/agentes) | 1,00 ms | 1 HSM no player | OK |
| UI/Apresentação (menus/overlays) | 1,00 ms | ≤ overlay UI | OK |
| Reserva / jitter | 1,17 ms | — | — |
| **Total** | **16,67 ms** | **0,40–0,78 ms (p95 ≤ 1,21; max 2,77)** | **OK** |

### Render e memória

| Recurso | Orçamento APROVADO | Medido (graybox) | Headroom |
|--------|--------------------|------------------|----------|
| Draw calls / frame | **≤ 500** | 11–27 | ~18–45× |
| Triângulos / frame | **≤ 1.000.000** | ~0,6–1,0 mil (primitivas) | ~1.000× |
| RAM estática | **≤ 300 MB** | 82,8–92,8 MB | ~3× |
| VRAM | **≤ 512 MB** | 36,7–114,7 MB | ~4,5× |
| Luzes com sombra por setor | **≤ 3** (somente luzes do setor; lanterna do player é à parte) | sector_01 = 3, sector_02 = 2 | no limite em sector_01 — vigiar |
| Tempo até setor jogável | **≤ 1.000 ms** (desde o pedido de carga) | ~185 ms | ~5× |

> **Nota de calibração:** os orçamentos de render/memória reservam margem para a
> **arte final**. Hoje são folgados porque a cena é graybox; o orçamento existe
> justamente para **conter a arte final** antes que ela chegue.

---

## 10. Top 5 gargalos e riscos priorizados

Sem violações atuais; a tabela é **antecipatória**, ordenada por impacto ×
probabilidade. Esforço/risco em escala Baixo/Médio/Alto.

| # | Risco | Evidência | Impacto potencial | Esforço | Risco | Dono sugerido |
|---|-------|-----------|-------------------|---------|-------|----------------|
| 1 | **Arte final ainda ausente** — draw calls, triângulos e VRAM vão multiplicar | Graybox: 11–27 draw calls, ~1k primitivas, 115 MB VRAM | **Alto** (é o que mais pode estourar 16,67 ms) | Médio | Baixo | art-director + technical-artist |
| 2 | **Sombras de luzes Omni no Forward+** — cada luz com sombra adiciona passes | sector_01 ~3 omni `shadow_enabled` + lanterna `shadow_enabled` | **Médio** (escala com arte/luzes finais) | Baixo | Baixo | technical-artist |
| 3 | **Apresentação/compositor em GPU fraca** — cena trivial já é present-bound ~5 ms aqui; GPUs integradas/Steam Deck diferem | menu: CPU 0,4 ms mas ~5 ms por apresentação | **Médio** (validar em alvo mínimo) | Baixo | Médio (não temos o alvo) | engine-programmer + performance-analyst |
| 4 | **Custo de boot do LimboAI (~0,26 s) + dependência nativa** | init isolado 517→780 ms | **Baixo–Médio** (one-time; afeta só boot) | Alto p/ remover (reescrever HSM) | Alto | technical-director (manter) |
| 5 | **Vazamento benigno de áudio no teardown** (só driver real) | `menu_loop.wav`/`AudioStreamPlaybackWAV` retidos no exit | **Baixo** (log sujo / possível falso alarme em CI) | Baixo | Baixo | sound-designer + engine-programmer |

---

## 11. Regressões desde o último relatório

**Nenhuma** — este é o **primeiro** relatório de performance do projeto (não há
baseline anterior). A partir daqui, cada merge para `main` deve comparar com esta
tabela (§3) e/ou rodar a sonda para detectar regressão (ver §12, item 1).

---

## 12. Recomendações de Fase 2 (baixo risco)

> Este analista **recomenda e atribui**; não implementa diretamente.

1. **Guardar o baseline e automatizar a checagem** (devops-engineer +
   performance-analyst): guardar as linhas `PERF_SUMMARY` deste relatório e criar
   um job de perf **separado** do gate (não alterar `tools/validate.sh`) que roda
   `perf_probe` no hardware de CI e falha se `frame_ms_p95` ou `draw_calls`
   passarem do orçamento da §9.
2. **Política de vsync/fps para o build de envio** (engine-programmer): hoje o
   jogo não capa FPS; em menus isso queima GPU à toa. Definir vsync ligado (ou
   `Engine.max_fps = 60`) como padrão de produção — a sonda usa uncapped só para
   medir.
3. **Orçamento de sombras por setor** (technical-artist): fixar ≤ 3 luzes com
   sombra por setor (2 omni + lanterna) e marcar props pequenos como
   `shadow_enabled = false`. Revisar ao trazer a arte final.
4. **Sanidade de áudio no exit** (sound-designer + engine-programmer): liberar
   explicitamente o playback da trilha antes do quit (ou documentar como
   teardown-only) para manter logs limpos em CI com áudio real.
5. **Validação em alvo mínimo** (performance-analyst): repetir a sonda em GPU
   integrada / Steam Deck e registrar o frame present-bound; hoje só temos a
   RX 6600M.
6. **Ao integrar arte final:** rodar `perf_probe` a cada lote de assets e usar
   LOD/occlusion se draw calls/triângulos aproximarem do orçamento.

---

## 13. Fase 2 — Hardening (2026-12-08)

Objetivo: deixar a base **pronta para a arte final e para CI**, sem hotspot a
corrigir (nenhum cenário viola o orçamento). Escopo enxuto, executado em
paralelo com outros agentes — **nenhum arquivo de gameplay/áudio/cena foi
tocado**.

### 13.1 Mudanças

| Arquivo | Mudança | Natureza |
|--------|---------|----------|
| `project.godot` | `display/window/vsync/vsync_mode=1` e `application/run/max_fps=0` (com comentários pt-BR) | Política de produção |
| `tools/perf_check.sh` | **Novo** job de perf separado do gate; valida o orçamento aprovado | CI de performance |
| `tools/perf_probe.gd` | (a) força `Engine.max_fps=0` **sempre** (garante uncapped mesmo em headless); (b) conta `scene_shadow_lights` e `scene_shadow_lights_sector` | Sonda |
| `production/reports/polish-01-performance.md` | Este relatório (orçamento aprovado + esta seção) | Documentação |

**Racional da política de vsync/FPS:**

- **vsync habilitado (`vsync_mode=1`)** por padrão de produção: evita tearing e
  amarra a apresentação ao refresh do monitor. (É o default do Godot; agora está
  **explícito e documentado**.)
- **`run/max_fps=0` (sem teto global):** 60 FPS é a meta **mínima** de orçamento,
  **não** um limite. Capar globalmente em 60 (a) estrangularia os testes headless
  do gate `tools/validate.sh` (que roda `--script` sem a sonda), deixando-os
  lentos, e (b) reduziria a suavidade em monitores >60 Hz. O vsync já limita a
  apresentação; a CPU/submissão tem folga de >20×.
- **A sonda mede sempre uncapped**, independentemente da política: `_configure_window()`
  agora faz `Engine.max_fps = 0` **antes** de qualquer retorno headless e desliga
  o vsync quando há janela real.

> **Trade-off registrado:** com vsync ligado e `max_fps=0`, um monitor de 144 Hz
> roda o jogo a 144 FPS (acima da meta de 60). Isso é intencional (60 é piso,
> não teto). Se o time quiser poupar GPU, o ponto de mudança é `run/max_fps`
> (ver §13.4, risco R2).

### 13.2 Job de performance — `tools/perf_check.sh`

- **Separado do gate**: não é chamado por `tools/validate.sh`.
- **Modos**: `--headless` (padrão) e `--windowed`; aceita `GODOT_BIN` e
  `PERF_WARMUP`/`PERF_FRAMES`.
- **Cenários**: `menu`, `sector01_active`, `sector02_active` (frame/render/RAM/
  sombras), `startup` (carga) e `leak_cycles` (20 trocas).
- **Headless**: valida `frame_ms_p95`, RAM, carga, vazamento e nº de luzes com
  sombra por setor; **ignora explicitamente** draw calls/primitivas/VRAM
  ("renderer dummy").
- **Windowed**: valida **também** draw calls, primitivas e VRAM (render real).
- `set -euo pipefail`, mensagens pt-BR, parsing robusto de `PERF_SUMMARY` /
  `PERF_LOAD` / `PERF_LEAK` / `PERF_ERROR`, exit **0/1**.

Comandos:

```bash
# CPU/memória/startup/vazamento (sem display)
tools/perf_check.sh --headless

# Render real completo (exige display)
tools/perf_check.sh --windowed

# Binário alternativo
GODOT_BIN=/caminho/godot tools/perf_check.sh --windowed
```

### 13.3 Resultados (antes → depois)

| Item | Antes (Fase 1) | Depois (Fase 2) |
|------|----------------|-----------------|
| Política vsync/FPS | Vsync implícito (default), FPS ilimitado sem documentação | **Vsync explícito = 1**, `max_fps=0` documentado |
| Sonda em headless | Poderia herdar teto de FPS se o projeto tivesse um | **Sempre uncapped** (`max_fps=0` forçado) |
| Luzes com sombra/setor | Observação manual (§3) | Métrica `scene_shadow_lights_sector` machine-checked |
| Verificação de orçamento | Manual | **`tools/perf_check.sh`** (headless + windowed) |

Saída real do `perf_check`:

- **Headless:** `RESULTADO: OK — 14 verificações dentro do orçamento aprovado.`
  (exit 0). Ex.: `frame_ms_p95` 6,95–8,01 ms; RAM 63,9–69,7 MB; startup
  `sector_from_request_ms=130,9 ms`; leak `delta_objects=0`, `delta_mem_mb=0,04`,
  órfãos 0; `scene_shadow_lights_sector` = 3 (sector01) / 2 (sector02).
- **Windowed:** `RESULTADO: OK — 23 verificações dentro do orçamento aprovado.`
  (exit 0). Ex.: `draw_calls_max` 11–21; `primitives_max` 272–586;
  `video_mem_mb` 27,9–86,3; `frame_ms_p95` 0,47–0,85 ms; startup 181,5 ms.
- **Boot direto** `--headless --quit-after 3`: exit 0, **0** ERROR/WARNING.
- **Teste negativo** (cópia temporária com `frame_ms_p95<=1,0`): retornou
  `FALHOU — 3 de 11` e **exit 1**, comprovando o caminho de falha.

> **Nota honesta de medição:** em headless há um **piso de ~6,9 ms/frame**
> inerente ao main loop (mesmo com `max_fps=0`), então `frame_ms_p95` headless é
> proxy de CPU/estabilidade, não medição fina de GPU. No modo janela, o tamanho
> efetivo varia conforme o WM (ex.: 1001×672 a 1205×1388 neste host); as
> contagens de render e a VRAM permanecem válidas.

### 13.4 Riscos residuais

| # | Risco | Mitigação / observação |
|---|-------|------------------------|
| R1 | **sector_01 está exatamente no limite** de 3 luzes com sombra | Qualquer 4ª luz com sombra no setor **falha o `perf_check`** (guarda intencional). Edição de cenas é do technical-artist; a sonda apenas mede. |
| R2 | **`max_fps=0` + vsync** deixa telas >60 Hz rodarem acima de 60 FPS (gasto de GPU) | Intencional (60 = piso). Para poupar GPU, alterar `application/run/max_fps` (ex.: 60) — **decisão do technical-director**; cap global afeta testes headless. |
| R3 | **Vazamento benigno de áudio no teardown** (só com driver real) | **Não corrigido** — arquivo `scripts/autoload/sound_manager.gd` é do sound-designer (paralelo). Registrado em §6 e §12.4. Ausente em headless; não afeta o `perf_check` headless. |
| R4 | **Orçamento de sombra conta só luzes do setor**, exclui a lanterna do player | Interpretação documentada; a lanterna é `SpotLight` dinâmica do player, não luz de setor. Se o time quiser contá-la, ajustar a regra em `perf_check.sh`. |
| R5 | **GPU de referência única** (RX 6600M) | Validar em alvo mínimo (iGPU/Steam Deck) antes do release — §12.5. |
| R6 | Arte final ausente | Orçamentos já reservam margem; re-rodar `perf_check` a cada lote de assets. |

### 13.5 Necessidades registradas (arquivos de outros donos)

Nenhum arquivo proibido foi editado. Para fechar as pendências acima no futuro:

- **`scripts/autoload/sound_manager.gd` (sound-designer):** liberar o playback
  da trilha antes do quit para eliminar o ERROR de teardown com áudio real.
- **`scenes/levels/sector_01.tscn` (technical-artist):** manter ≤ 3 luzes com
  sombra no setor; marcar props pequenos como `shadow_enabled=false`.

---

## Anexo A — Como reproduzir

```bash
GODOT_BIN=/mnt/Xray256/Godot_v4.7.2-stable_linux.x86_64/Godot_v4.7.2-stable_linux.x86_64

# Frame + render + memória (janela real => mede GPU)
for sc in menu sector01 sector01_active sector02 sector02_active pause game_over ending; do
  $GODOT_BIN --path . --resolution 1920x1080 --windowed \
    --script res://tools/perf_probe.gd -- --scenario=$sc --warmup=60 --frames=300 \
    | grep -E "PERF_SUMMARY|PERF_ERROR"
done

# Inicialização
$GODOT_BIN --path . --windowed --script res://tools/perf_probe.gd -- --scenario=startup | grep PERF_LOAD

# Vazamento / recriação de nós (20 trocas de setor)
$GODOT_BIN --headless --path . --script res://tools/perf_probe.gd -- --scenario=leak_cycles | grep PERF_LEAK

# Gate oficial (inalterado)
tools/validate.sh
```

## Anexo B — Arquivos tocados

**Fase 1:**
- **Criado:** `tools/perf_probe.gd` (sonda reutilizável, pt-BR, fora do gate).
- **Criado:** `production/reports/polish-01-performance.md` (este relatório).

**Fase 2 (Hardening, 2026-12-08):**
- **Alterado:** `project.godot` — **somente** `display/window/vsync/vsync_mode=1`
  e `application/run/max_fps=0` (+ comentários pt-BR). Nenhuma outra chave mudou.
- **Criado:** `tools/perf_check.sh` — job de perf separado do gate (headless/windowed).
- **Alterado:** `tools/perf_probe.gd` — `max_fps=0` sempre + contagem de luzes com
  sombra do setor (`scene_shadow_lights_sector`).

- **Não alterados:** cenas, scripts de gameplay/áudio, balanceamento,
  `addons/godot_ai`, `addons/**`, pipeline de export, `tools/validate.sh`,
  `tests/**`, `README.md`.
- **Necessidades para outros donos:** ver §13.5 (sound_manager, sector_01).
