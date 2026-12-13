# Relatório de Áudio — Template de Horror (FASE 4 / team-polish)

> **Data:** 2026-12-09
> **Responsável:** Sound Designer (execução) / auditoria e fechamento no agente principal
> **Escopo:** mix, ambiência, SFX globais, variações de passo, eventos e teardown de áudio.
> **Restrições respeitadas:** nenhum sinal novo no `EventBus`; nenhuma edição de cena,
> gameplay, `project.godot` ou pipeline de export. Assets continuam **CC0 sintetizados
> localmente**, sem samples de terceiros.
>
> **Atualização 2026-12-13:** o P1 do momento assinatura adicionou 3 WAVs
> (`sfx_signature_pressure_01`, `sfx_signature_second_beat_01`,
> `sfx_signature_second_pulse_01`), gerados por
> `tools/generate_signature_audio.py`. O inventário canônico atualizado está em
> `assets/audio/CREDITS.md`; este relatório permanece como fechamento da Fase 4.

---

## 1. Resumo executivo

A Fase 4 fechou a camada de áudio do template com **21 WAVs CC0**, mix em quatro
buses, ambiência por setor com crossfade, SFX de foco/coleta/porta/stingers,
variações de passo em round-robin e encerramento gracioso do mixer.

O resultado foi validado por três frentes:

1. `tests/audio_smoke.gd` — **89 verificações** de streams, loops, buses,
   roteamento, casos de borda e componente de passos.
2. Fechamento normal com driver de áudio real — sem `ERROR`, `WARNING` ou
   recursos vivos no teardown.
3. `tools/validate.sh` — gate completo verde, sem `ERROR`/`WARNING`.

O único comportamento conhecido é o encerramento **forçado** por `--quit-after`,
que ignora o gancho de fechamento e pode reportar playbacks vivos; o caminho real
de saída do jogo (botão Sair/fechar janela) está limpo.

---

## 2. Inventário de assets

Todos os arquivos usam WAV PCM mono, 22.050 Hz, 16 bits. One-shots usam
compressão QOA (`compress/mode=2`); loops de música e ambiência usam
`edit/loop_mode=2` (Forward), com ambiência sem compressão (`compress/mode=0`).

### 2.1 Música (4)

| Arquivo | Duração | Loop | Uso |
|---|---:|---|---|
| `music/menu_loop.wav` | 8,00 s | Sim | Menu principal |
| `music/gameplay_loop.wav` | 10,00 s | Sim | Gameplay e pausa |
| `music/game_over.wav` | 3,00 s | Não | Tela de game over |
| `music/ending.wav` | 4,00 s | Não | Tela de ending |

### 2.2 UI (4)

| Arquivo | Duração | Uso |
|---|---:|---|
| `ui/ui_confirm.wav` | 0,13 s | Confirmação |
| `ui/ui_cancel.wav` | 0,16 s | Cancelar/voltar |
| `ui/ui_pause.wav` | 0,20 s | RUNNING → PAUSED (motivo `menu`) |
| `ui/ui_resume.wav` | 0,20 s | PAUSED → RUNNING |

### 2.3 SFX (10)

| Arquivo | Duração | Uso |
|---|---:|---|
| `sfx/footstep.wav` | 0,14 s | Passo base (caminhada) |
| `sfx/footstep_walk_02.wav` | 0,14 s | Variação de caminhada |
| `sfx/footstep_walk_03.wav` | 0,14 s | Variação de caminhada |
| `sfx/footstep_run_01.wav` | 0,11 s | Corrida |
| `sfx/footstep_run_02.wav` | 0,11 s | Corrida |
| `sfx/interaction_focus.wav` | 0,07 s | Foco de interação (debounce 120 ms) |
| `sfx/item_pickup.wav` | 0,60 s | Coleta de item |
| `sfx/gate_transition.wav` | 1,25 s | Troca de setor (após a primeira) |
| `sfx/death_stinger.wav` | 1,80 s | Game over |
| `sfx/ending_stinger.wav` | 2,40 s | Ending |

Os passos continuam posicionais (`AudioStreamPlayer3D`) no `AudioComponent`; os
demais SFX são não posicionais no pool do `SoundManager`.

### 2.4 Ambiência (3)

| Arquivo | Duração | Loop | Uso |
|---|---:|---|---|
| `ambience/menu_ambience.wav` | 8,00 s | Sim | Menu |
| `ambience/sector_01_ambience.wav` | 12,00 s | Sim | Setor 01 |
| `ambience/sector_02_ambience.wav` | 12,00 s | Sim | Setor 02 |

---

## 3. Geração, licença e reprodutibilidade

- Gerador: `tools/generate_audio_placeholders.py` (determinístico, com seeds).
- Licença: **CC0 1.0 Universal**; créditos e tabela completa em
  `assets/audio/CREDITS.md`.
- Regeneração:

```bash
python3 tools/generate_audio_placeholders.py
"/caminho/Godot" --headless --path . --import
```

Nenhum asset depende de download externo, então o template continua
reproduzível offline.

---

## 4. Mix e buses

`default_bus_layout.tres`:

| Bus | Volume | Destino | Conteúdo |
|---|---:|---|---|
| `Master` | 0 dB | saída | Soma final + `AudioEffectHardLimiter` |
| `Music` | -12 dB | `Master` | Trilhas |
| `SFX` | -4 dB | `Master` | Passos 3D, foco, coleta, porta, stingers |
| `UI` | -8 dB | `Master` | Confirmação, cancelamento, pausa, retomada |
| `Ambience` | -18 dB | `Master` | Loops de menu/setor |

O `AudioEffectHardLimiter` no Master protege a soma de stinger + porta + coleta,
que pode chegar perto de 0 dBFS com os placeholders normalizados. O balanço é
provisório e deve ser reavaliado pelo audio-director quando houver assets finais.

---

## 5. Mapa de eventos

Nenhum sinal foi criado. O `SoundManager` apenas consome o `EventBus` existente:

| Sinal | Ação |
|---|---|
| `game_state_changed` | Escolhe trilha (`menu`, `gameplay`, `game_over`, `ending`), liga/desliga ambiência e toca `ui_pause`/`ui_resume`. |
| `music_context_changed` | Troca a trilha por contexto; contexto sem stream para a música. |
| `ui_sound_requested` | Toca o UI correspondente; IDs ausentes são ignorados. |
| `interaction_focus_changed` | Toca `interaction_focus` com debounce de 120 ms e proteção contra oscilação do raycast. |
| `item_collected` | Toca `item_pickup`. |
| `player_died` | Toca `death_stinger`. |
| `ending_requested` | Toca `ending_stinger`. |
| `sector_changed` | Primeira carga só define ambiência; trocas seguintes tocam `gate_transition` e fazem crossfade. |

O `SoundManager` roda em `PROCESS_MODE_ALWAYS`, então UI, música e ambiência
continuam funcionando durante a pausa.

---

## 6. Ambiência e crossfade

- Dois `AudioStreamPlayer` no bus `Ambience` (`AmbiencePlayerA/B`).
- Troca com fade de **0,8 s**; o loop anterior só é liberado ao fim do fade.
- Repetir o ID ativo não reinicia o loop.
- ID desconhecido desliga a camada com fade.
- Primeiro setor da sessão estabelece a base sem tocar som de porta; trocas
  seguintes tocam `gate_transition`.
- `GAME_OVER`/`ENDING` desligam a ambiência e deixam a música em primeiro plano;
  a próxima carga de setor vira a nova base.

---

## 7. Passos

`AudioComponent`:

- Usa o stream base da cena quando não há variantes.
- Carrega por padrão 3 variantes de caminhada e 2 de corrida (CC0), com arrays
  exportados podendo sobrescrever.
- Alterna em round-robin e aplica jitter de pitch de ±4%.
- Acima de `run_speed_threshold` (4 u/s) usa as variantes de corrida.
- Intervalo entre passos modulado pela velocidade, com faixa limitada.
- Sem stream/variantes, permanece silencioso sem erro.

---

## 8. Encerramento e teardown

O mixer precisa de pelo menos um frame para descartar playbacks. Por isso o
`SoundManager` intercepta o fechamento da janela (`auto_accept_quit = false`),
para todo o áudio, solta os streams e adia o `quit()` por dois frames.

Validação com driver real (janela 1280×720, script temporário que chama
`request_quit()` após 120 frames): **sem `ERROR`, `WARNING`, “still in use” ou
objetos vazados**.

Limitação conhecida: `--quit-after` força o encerramento e ignora o gancho; nesse
caminho o log pode reportar 4 instâncias e 2 recursos vivos. O gate headless não
inicia playback, então não é afetado.

---

## 9. Testes e resultados

`tests/audio_smoke.gd` foi ampliado nesta fase para cobrir:

- 4 streams de UI, 5 SFX globais e 4 trilhas, todos com duração > 0.
- 3 loops de ambiência em `AudioStreamWAV` com `loop_mode != DISABLED`.
- Buses `Music`, `SFX`, `UI` e `Ambience` existentes, não mudos, com volume
  audível e envio ao `Master`.
- Roteamento de UI, música, pool de SFX (4 vozes) e par de ambiência.
- Casos de borda: ID de UI/SFX desconhecido não troca o stream; repetir a
  ambiência ativa preserva stream e volume; ID de ambiência desconhecido desliga
  a camada.
- `AudioComponent` injeta o stream no `FootstepPlayer` e usa o bus `SFX`.

Resultado: **89 verificações OK**, exit 0, sem `ERROR`/`WARNING`.

---

## 10. Riscos e pendências

1. **Balanço subjetivo:** os volumes são um ponto de partida técnico; falta
   escuta em fones e caixas para confirmar o mix final.
2. **Assets finais:** ao substituir os placeholders, manter nomes/caminhos ou
   registrar streams nos dicionários exportados e atualizar `CREDITS.md`.
3. **`--quit-after`:** limitação de encerramento forçado, documentada acima e no
   cabeçalho do `sound_manager.gd`.
4. **Ambiência por setor:** novos setores precisam de entrada em
   `DEFAULT_AMBIENCE_PATHS` e `SECTOR_AMBIENCE`; sem isso, a camada fica muda
   (comportamento intencional, sem erro).

---

## 11. Arquivos da fase

**Assets (21 WAVs + imports):**
- `assets/audio/music/*` (4), `assets/audio/ui/*` (4),
  `assets/audio/sfx/*` (10), `assets/audio/ambience/*` (3).

**Scripts/configuração:**
- `scripts/autoload/sound_manager.gd` — dicionários default, ambiência com
  crossfade, debounce de foco, pool de SFX, sons de pausa/retomada, teardown.
- `scripts/components/audio/audio_component.gd` — variantes de passo.
- `default_bus_layout.tres` — bus `Ambience` + limitador no Master.
- `tools/generate_audio_placeholders.py` — gerador dos 21 WAVs.
- `assets/audio/CREDITS.md` — licenças, tabela e instruções.
- `tests/audio_smoke.gd` — cobertura ampliada.

---

## 12. Como reproduzir

```bash
GODOT=/mnt/Xray256/Godot_v4.7.2-stable_linux.x86_64/Godot_v4.7.2-stable_linux.x86_64

# Smoke de áudio (gate)
"$GODOT" --headless --path . --script res://tests/audio_smoke.gd

# Gate completo
tools/validate.sh

# Fechamento normal com driver real (validação manual)
# executar o jogo e sair pelo menu/fechar janela, conferindo o log.
```
