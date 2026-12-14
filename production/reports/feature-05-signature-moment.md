# Feature 05 — Momento Assinatura (S1-21)

> **Data:** 2026-12-12
> **Responsável:** Game Designer + Gameplay Programmer (execução no agente principal)
> **Status:** Concluído

## 1. Objetivo

Implementar o momento assinatura descrito em `design/reference-brief.md`: ao
coletar o segundo item, o ambiente responde sem popup — a passagem se abre, a
luz do corredor falha, a ambiência muda e um som distante marca a alteração.
O `SectorGate` continua interativo para preservar o setor 02 e o
`ending_escape`.

## 2. Problema de fluxo

O ending automático do `lore_b` dispara ao fechar o leitor. Se a reação rodasse
apenas na coleta, ela aconteceria atrás do leitor e a tela de ending cobriria a
cena em seguida. Travar o gate também não servia: o setor 02 deixaria de ser
alcançável no fluxo normal.

Solução (ADR-0011): a reação é armada na coleta, começa quando o jogo retorna a
`RUNNING` e o ending automático espera `ending_hold_seconds` (3,2 s). Endings
explícitos por `EndingTrigger` não esperam.

## 3. Alterações

| Arquivo | Mudança |
|---|---|
| `scripts/environment/signature_moment.gd` (**novo**) | Nó de reação por exports: condição por contagem de itens, porta, luz, ambiência, som 3D e reaplicação de estado final. |
| `scripts/autoload/event_bus.gd` | Novo sinal `ambience_requested(ambience_id)`. |
| `scripts/autoload/sound_manager.gd` | Consome `ambience_requested` via `set_ambience()`; ID vazio faz fade-out. |
| `scripts/autoload/game_manager.gd` | `hold_next_ending()`, `_request_ending()` e `_trigger_ending_after()`; espera zerada em sessão/menu/morte/ending. |
| `scenes/levels/sector_01.tscn` | `SignatureMoment`, `SignatureDistant` (AudioStreamPlayer3D) e `ending_hold_seconds` padrão. |
| `tests/content_smoke.gd` | Verifica painel aberto, luz apagada, pressão, segunda batida, duck, ausência de `ui_resume`, estado `RUNNING` durante a reação e ending após a espera. |
| `scenes/levels/sector_01.tscn` (P1) | `SignaturePressure`, `SignatureSecondBeat`, `SignatureSecondPulse` e novos exports. |
| `scenes/main/game.tscn` (escuta) | `AudioListener3D` fixo removido; a câmera do Player é o listener 3D. |
| `scripts/autoload/sound_manager.gd` (P1) | `duck_music()`, corte de 0,2 s para ambiência vazia e supressão do `ui_resume` em retomada de lore. |
| `tests/audio_smoke.gd` (escuta) | Regressão: `game.tscn` sem `AudioListener3D` fixo e câmera do Player `current`. |
| `tools/generate_signature_audio.py` (**novo**) | Placeholders CC0 de pressão, segunda batida e pulso. |
| `tools/generate_signature_audio.py` (P2) | Passa a gerar porta distante, falha elétrica e coleta como evidência. |
| `scripts/autoload/event_bus.gd` (P2) | Sinais `caption_requested(caption_key, duration)` e `haptic_requested(weak, strong, duration)`. |
| `scripts/autoload/settings_manager.gd` (P2) | `sound_captions_enabled`, `haptics_enabled`, persistência, setters e `_on_haptic_requested`. |
| `scripts/ui/hud.gd` / `scenes/ui/hud.tscn` (P2) | `%CaptionPanel`/`%CaptionLabel`/`%CaptionTimer` e fila de legendas. |
| `scripts/ui/options_menu.gd` (P2) | Checkboxes de legendas de sons e vibração. |
| `scripts/autoload/sound_manager.gd` (P2) | `item_pickup` aponta para `sfx_item_evidence_01.wav`. |
| `scenes/levels/sector_01.tscn` (P2) | `SignatureDistant` com asset próprio; `SignatureLightFailure` e export `light_failure_player_path`. |
| `default_bus_layout.tres` (P2) | `Music -16` / `Ambience -14` (provisório medido). |
| `translations/strings.csv` (P2) | Opções e legendas de assinatura em pt_BR/en/es. |
| `docs/guides/direcao-audio-graybox.md` (**novo**) | Direção de áudio do graybox e estado do P0/P1. |
| `docs/architecture/adr-0011-momento-assinatura.md` (**novo**) | Decisão, alternativas e consequências. |
| `production/reports/listening-signature-p1.md` (**novo**) | Escuta técnica do P1 e achados de espacialização. |
| `production/playtests/signature-p1/` (**novo**) | Kit do playtest perceptivo com 5–8 jogadores. |
| `docs/guides/itens-lore-endings.md` | Seção 8 com reuso do momento assinatura. |
| `README.md`, `tests/README.md`, sprint | Conteúdo de demonstração, cobertura e S1-21. |

## 4. Comportamento

1. O jogador coleta o segundo item; o leitor de lore abre e pausa a árvore.
2. Ao fechar, o jogo volta a `RUNNING`: a pressão não posicional e o som
   distante tocam, o painel desliza 2 m, a `LightCold` pisca e apaga, a
   ambiência corta em 0,2 s e a música sofre duck de 10 dB.
3. Aos 1,8 s, a segunda batida (metal na passagem + pulso não posicional)
   preenche a janela; o jogador tem tempo de virar sem popup de objetivo.
4. O jogo permanece em `RUNNING` por 3,2 s; o ending automático é emitido só
   depois disso.
5. Um restart zera itens e a espera; a espera em voo é invalidada por geração,
   então reiniciar/morrer durante a janela não dispara ending na sessão nova. O
   setor 01 recarregado aplica o estado final sem repetir som/animação.

## 5. Performance e acessibilidade

- Nenhuma luz, malha, textura ou draw call novo: o `SignatureMoment` reutiliza a
  porta e a `LightCold` existentes.
- O P1 adiciona três players leves (dois não posicionais e um 3D) e três WAVs
  mono; não há convolution nem processamento por frame. O playback continua
  suprimido em headless.
- A reação respeita a redução de movimento? O tween da porta continua sendo
  movimento de mundo, não de câmera; a opção de acessibilidade atual cobre
  bob/shake da câmera. A porta aberta também é o estado final persistente, então
  não depende de perceber a animação.

## 6. Evidências

- `tools/validate.sh`: **OK**, sem `ERROR`/`WARNING`; runner com **108
  verificações** e todos os smoke tests (incluindo `content_smoke`).
- `tests/content_smoke.gd`: `OK` em todas as verificações, incluindo
  `painel da passagem abriu`, `luz do corredor falhou`,
  `pressão disparou no beat`, `segunda batida disparou`,
  `música ducked durante o beat` e `A+B dispara o ending após a reação`.
- `tests/audio_smoke.gd`: `OK`, incluindo o duck de música, o retorno ao
  volume original e a regressão do listener 3D (câmera do Player `current`, sem
  `AudioListener3D` fixo).
- `tools/export_release.sh`: **Export OK**, com smoke de menu + `sector_01`.
- Escuta técnica do P1 (`production/reports/listening-signature-p1.md`):
  captura do Master real com pico em −14,8 dBFS (14,8 dB de headroom, sem
  limitador), bed em ~−31,5 dBFS RMS, duas batidas distintas e diferença L/R da
  porta de 0,8 dB isolada. O listener 3D fixo foi encontrado e corrigido; a
  pressão é quase toda sub (16 dB de diferença para o médio) e pode sumir em
  notebook/TV.
- Kit do playtest perceptivo em `production/playtests/signature-p1/`: protocolo,
  roteiro literal, ficha imprimível e planilha para 5–8 jogadores.
- `tools/perf_check.sh --headless`: **14/14** dentro do orçamento.
- `tools/perf_check.sh --windowed`: **23/23** dentro do orçamento; p95 de
  **0,937 ms** no setor 01 e **1,313 ms** no setor 02, 21 draw calls no setor
  01 e 45 no setor 02, mantendo as 3 luzes com sombra do setor 01.
- Playtest de S1-21 (`production/reports/playtest-signature-moment.md`): achado
  **S2 QA-S1-21-01** corrigido com `_ending_epoch`; `content_smoke.gd` cobre
  restart durante a espera sem ending fantasma. A espera subiu de 2,4 s para
  3,2 s para dar tempo de virar até a porta.
- Direção de áudio do graybox (`docs/guides/direcao-audio-graybox.md`) e P1
  implementado: duas batidas, pressão não posicional, corte rápido, duck de
  música e `ui_resume` suprimido no fechamento do lore.

## 7. P2 — assets próprios, evidência e acessibilidade

O P2 fechou as pendências de áudio do P1 sem novo autoload e sem mudar o fluxo:

| Item | Implementação |
|---|---|
| L2 porta distante | `sfx_signature_distant_door_01.wav` (2,6 s) substitui o `gate_transition`; `volume_db=1` e modos de médio no asset. |
| L3 falha elétrica | `sfx_signature_light_failure_01.wav` (1,5 s) em `SignatureLightFailure`; dispara com o tween da luz. |
| Coleta como evidência | `sfx_item_evidence_01.wav` (0,95 s) no mesmo ID `item_pickup` e bus `SFX`. |
| Mix | `Music -16` / `Ambience -14`; bed duckado ~4 dB abaixo e camadas 12–13 dB acima dele. |
| Legendas de sons | `EventBus.caption_requested` + fila no HUD; `sound_captions_enabled`; chaves sem spoiler. |
| Vibração | `EventBus.haptic_requested` + `SettingsManager`; `haptics_enabled`; só com gamepad. |

**Comportamento de acessibilidade:** a legenda aparece na linha inferior do HUD
por ~2 s, descreve o som (“zumbido grave; estalos elétricos e uma porta ao
longe”) e não revela que a passagem abriu. A vibração dá dois pulsos curtos nas
batidas; sem gamepad, não faz nada. Nenhuma das duas substitui a reação visual.

**Medição:** o P2 mostrou que a porta isolada estava em RMS −40,5 dBFS e a
segunda batida em −42,2 dBFS, abaixo do bed duckado. Com os assets novos e os
níveis corrigidos, foram para −33,7 e −35,3 dBFS, 12–13 dB acima do bed. O pico
do evento ficou em −12,5 dBFS, sem atuar o limiter. Detalhes em
`production/reports/listening-signature-p2.md`.

**Cobertura:** `content_smoke` verifica L2/L3, `_light_failure_fired`, as duas
legendas e a contagem de vibração; `accessibility_smoke` cobre persistência,
checkbox, fila de legendas e opção desligada; `audio_smoke` cobre o stream de
evidência; `settings_smoke` espera 5 controles de acessibilidade.

## 8. Pendências

- Nenhuma pendência de implementação para o escopo da demo.
- A validação perceptiva será feita pelos devs/jogadores da itch.io na build de
  validação fechada (sem playtest interno de 5–8 pessoas como gate). O kit em
  `production/playtests/signature-p1/` continua disponível para uma rodada
  interna se necessário.
- Legendas de sons e vibração estão implementadas e cobertas por teste headless,
  mas ainda não foram validadas com pessoas surdas nem com gamepad real.
- A escuta em notebook/TV sem sub foi confirmada pelo responsável em 2026-12-14;
  a decisão de `panning_strength` e de transiente da primeira batida continua
  aberta até o feedback dos testers.
- Se o jogo derivado trocar o `lore_b` ou o `ending_truth`, ajustar
  `required_item_count` e `ending_hold_seconds` ao novo ritmo.
