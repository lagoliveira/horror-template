# Créditos e licenças de áudio

Todos os arquivos em `assets/audio/` são **placeholders CC0** sintetizados
localmente pelos scripts `tools/generate_audio_placeholders.py` (base) e
`tools/generate_signature_audio.py` (momento assinatura). Não há samples,
gravações ou trechos de terceiros.

- **Licença:** CC0 1.0 Universal (domínio público). Use, modifique e redistribua
  livremente, inclusive em projetos comerciais, sem exigência de atribuição.
- **Texto da licença:** https://creativecommons.org/publicdomain/zero/1.0/
- **Gerado em:** 2026-12-08; camadas do momento assinatura em 2026-12-13;
  porta distante, falha elétrica e coleta como evidência em 2026-12-14.
- **Formato:** WAV PCM mono, 22.050 Hz, 16 bits.
- **Loops:** música e ambiência usam `edit/loop_mode=2` (Forward) no `.wav.import`
  e são sintetizadas com ciclos inteiros no período para emendar sem clique.
  Ambiência fica sem compressão (`compress/mode=0`); one-shots usam QOA
  (`compress/mode=2`).

## Música

| Arquivo | Papel | Duração | Loop | Observação |
|---|---|---|---|---|
| `music/menu_loop.wav` | Trilha de menu | 8,00 s | Sim | Pad grave sintetizado; loop fechado em ciclo inteiro. |
| `music/gameplay_loop.wav` | Trilha de gameplay | 10,00 s | Sim | Pad mais denso para exploração. |
| `music/game_over.wav` | Música de game over | 3,00 s | Não | Tom descendente com decaimento. |
| `music/ending.wav` | Música de ending | 4,00 s | Não | Acorde sustentado com ataque e release. |

## UI

| Arquivo | Papel | Duração | Loop | Observação |
|---|---|---|---|---|
| `ui/ui_confirm.wav` | Confirmação de UI | 0,13 s | Não | Dois tons curtos ascendentes. |
| `ui/ui_cancel.wav` | Cancelar/voltar | 0,16 s | Não | Tom curto descendente. |
| `ui/ui_pause.wav` | Pausa de menu | 0,20 s | Não | Sweep descendente; disparado em RUNNING→PAUSED (motivo `menu`). |
| `ui/ui_resume.wav` | Retomada | 0,20 s | Não | Sweep ascendente; disparado em PAUSED→RUNNING. |

## SFX

| Arquivo | Papel | Duração | Loop | Observação |
|---|---|---|---|---|
| `sfx/footstep.wav` | Passo base (andando) | 0,14 s | Não | Ruído filtrado + thump grave; primeira variante do round-robin. |
| `sfx/footstep_walk_02.wav` | Passo andando, variação 2 | 0,14 s | Não | Seed e altura diferentes da base. |
| `sfx/footstep_walk_03.wav` | Passo andando, variação 3 | 0,14 s | Não | Mais ruído, thump mais grave. |
| `sfx/footstep_run_01.wav` | Passo correndo, variação 1 | 0,11 s | Não | Mais curto, thump mais alto; usado acima de 4 u/s. |
| `sfx/footstep_run_02.wav` | Passo correndo, variação 2 | 0,11 s | Não | Seed alternativa para corrida. |
| `sfx/interaction_focus.wav` | Foco de interação | 0,07 s | Não | Tick curto; SoundManager aplica debounce de 120 ms. |
| `sfx/item_pickup.wav` | Coleta de item (legado) | 0,60 s | Não | Chime de duas notas com brilho de ruído. Mantido no disco, mas fora do mapa padrão desde o P2. |
| `sfx/sfx_item_evidence_01.wav` | Coleta como evidência (P2) | 0,95 s | Não | Papel/fita: farfalhar curto + clique de fita. Substitui o chime em `item_pickup`. |
| `sfx/gate_transition.wav` | Transição de porta/setor | 1,25 s | Não | Deslize metálico + baque de fechamento; disparado em `sector_changed` (após a primeira carga). |
| `sfx/sfx_signature_distant_door_01.wav` | Porta distante do momento assinatura (L2) | 2,60 s | Não | Madeira sob tensão: modos 41–89 Hz + médios 145–330 Hz para presença em notebook/TV. |
| `sfx/sfx_signature_light_failure_01.wav` | Falha elétrica do momento assinatura (L3) | 1,50 s | Não | Estalo + zumbido curto + queda de energia; sincronizado com a luz do corredor. |
| `sfx/sfx_signature_pressure_01.wav` | Pressão não posicional do momento assinatura | 2,80 s | Não | Sub lento + harmônico + ar; ataque 0,25 s, pico 0,7 s, cauda longa. |
| `sfx/sfx_signature_second_beat_01.wav` | Segunda batida posicional | 1,60 s | Não | Metal se acomodando: 70–110 Hz + ressonâncias 317–761 Hz, sem transiente forte. |
| `sfx/sfx_signature_second_pulse_01.wav` | Pulso não posicional da segunda batida | 0,80 s | Não | Sub curto de 38 Hz para confirmar o beat de costas. |
| `sfx/death_stinger.wav` | Game over | 1,80 s | Não | Queda grave, cluster dissonante e sopro de ruído. |
| `sfx/ending_stinger.wav` | Ending | 2,40 s | Não | Acorde ascendente com brilho e release longo. |

## Ambiência

| Arquivo | Papel | Duração | Loop | Observação |
|---|---|---|---|---|
| `ambience/menu_ambience.wav` | Ambiente do menu | 8,00 s | Sim | Drone grave + ruído filtrado; crossfade de 0,8 s. |
| `ambience/sector_01_ambience.wav` | Ambiente do setor 01 | 12,00 s | Sim | Camada tonal + banda de ruído média. |
| `ambience/sector_02_ambience.wav` | Ambiente do setor 02 | 12,00 s | Sim | Mais grave e escuro que o setor 01. |

## Mix

Definido em `default_bus_layout.tres`:

| Bus | Volume | Destino | Uso |
|---|---|---|---|
| `Master` | 0 dB | saída | Soma final + `AudioEffectHardLimiter` (teto -0,3 dB). |
| `Music` | -16 dB | `Master` | Trilhas de menu, gameplay, game over e ending. |
| `SFX` | -4 dB | `Master` | Passos 3D, foco, coleta, porta e stingers. |
| `UI` | -8 dB | `Master` | Confirmação, cancelamento, pausa e retomada. |
| `Ambience` | -14 dB | `Master` | Loops não posicionais por setor/menu. |

O rebalanceamento P2 (`Music -16` / `Ambience -14`) foi medido no Master real
(ver `production/reports/listening-signature-p2.md`): o bed caiu de ~−31,2 para
~−32,2 dBFS RMS e o duck da música passou de ~−37,4 para ~−41,3 dBFS RMS,
abrindo ~4 dB para as camadas do evento. Continua **provisório** até a escuta
humana do kit.

O limitador no Master protege contra a soma de stinger + porta + coleta, que
pode passar de 0 dBFS com os placeholders normalizados. O balanço é provisório
e deve ser confirmado pelo audio-director ao substituir os placeholders.

## Variações de passo

O `AudioComponent` do Player carrega as variantes CC0 por padrão (arrays
exportados podem sobrescrevê-las), alterna em round-robin e aplica jitter de
pitch de ±4%. Acima de `run_speed_threshold` (4 u/s) usa as variantes de
corrida; abaixo, as de caminhada. O player continua sendo um
`AudioStreamPlayer3D` no bus `SFX`.

## Como substituir

1. Troque os WAVs mantendo os nomes e caminhos, ou registre outros streams em
   `SoundManager.ui_sounds`, `music_tracks`, `sfx_sounds` e `ambience_tracks`
   (ou nos arrays do `AudioComponent`).
2. Se o loop mudar, ajuste `edit/loop_mode` no `.wav.import` correspondente
   (`2` = Forward) e reimporte.
3. Atualize esta tabela com a nova origem, licença e autoria.
4. Rode `godot --headless --path . --script res://tests/audio_smoke.gd` para
   validar streams, loops, buses e roteamento.

## Como regenerar os placeholders

```bash
python3 tools/generate_audio_placeholders.py
python3 tools/generate_signature_audio.py
godot --headless --path . --import
```
