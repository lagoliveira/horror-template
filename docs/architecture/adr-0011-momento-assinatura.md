# ADR-0011: Momento assinatura e espera do ending

## Status
Aceito (estendido no P2: assets próprios, coleta como evidência, captions e
haptics)

## Date
2026-12-12 (P2 em 2026-12-14)

## Context

### Problem Statement

O brief de referência define o **momento assinatura**: ao coletar o segundo item,
a ambiência muda, a luz do corredor falha e a passagem se abre com um som
distante, sem popup de objetivo. A demo não implementava essa reação.

A implementação esbarra em um conflito de fluxo: o `lore_b` declara
`ending_id = &"ending_truth"` e o `GameManager` dispara o ending assim que o
leitor de lore fecha (ADR-0006). Se o momento rodasse apenas na coleta, ele
aconteceria atrás do leitor e a tela de ending cobriria a cena logo depois — o
jogador nunca veria a porta abrir.

Travar o `SectorGate` até o segundo item também não serve: o setor 02 e o
`EndingTrigger` de `ending_escape` deixariam de ser alcançáveis no fluxo normal.

### Constraints

- Godot 4.8; `tools/validate.sh` sem `ERROR`/`WARNING`.
- Gate continua interativo; setor 02 e `ending_escape` preservados.
- Sem combate, sem popup de objetivo, sem susto isolado (anti-pilares).
- Sem novo estado global, sem acoplar `SignatureMoment` a `LevelManager`.
- Orçamento de 60 FPS @1080p e export Linux inalterados.
- Custo de áudio e de animação restrito a um setor por vez.

### Requirements

- Reação única por sessão, reaplicada sem áudio ao recarregar o setor.
- Porta, luz, ambiência e som distante sincronizados.
- Ending automático visível depois da reação; endings explícitos não esperam.
- Comportamento determinístico no gate headless.

## Decision

### 1. Nó de conteúdo, sem bloquear o gate

`scripts/environment/signature_moment.gd` (`SignatureMoment`) é um nó de cena
configurado por exports. Ele escuta `EventBus.item_collected`, compara
`ItemManager.get_collected_item_count()` com `required_item_count` e, na primeira
vez que a condição é cumprida:

- desliza o `DoorPanel` por `door_open_offset` em `door_open_seconds`;
- pisca e apaga a `LightCold` (desligando o `LightFlicker`, se houver; luzes sem
  o script recebem apenas o tween de energia);
- pede a troca de ambiência (vazio desliga a camada);
- toca um `AudioStreamPlayer3D` posicionado na passagem.

O `SectorGate` não é alterado: continua interativo e independente da contagem de
itens. Assim, o setor 02 e o `ending_escape` permanecem alcançáveis, e a
passagem aberta é uma leitura visual do estado do mundo, não uma trava.

### 2. Início na retomada, não durante a pausa

A coleta do segundo item também abre o leitor de lore e pausa a árvore no mesmo
frame. Por isso o `SignatureMoment`:

- arma a reação na coleta e adia a checagem com `call_deferred`;
- inicia a animação só quando `GameManager.get_state() == &"RUNNING"`,
  escutando `EventBus.game_state_changed`.

Se a coleta ocorrer sem leitor de lore (`auto_open_on_unlock = false`), a reação
começa no frame seguinte, sem pausa. Se o jogador voltar ao setor com a condição
já cumprida, o estado final (porta aberta, luz apagada) é reaplicado sem animação
nem áudio.

Como a árvore fica pausada durante a leitura, tanto o tween da porta quanto o da
luz usam `TWEEN_PAUSE_PROCESS` e o nó usa `PROCESS_MODE_ALWAYS`.

### 3. Espera do ending no GameManager

`GameManager.hold_next_ending(seconds)` registra a espera máxima pedida por uma
reação ambiental. O ending automático passa por `_request_ending()`:

- sem espera, dispara na hora (comportamento anterior);
- com espera, agenda `_trigger_ending_after()` e só então chama
  `trigger_ending()`;
- endings explícitos (`EndingTrigger`) continuam imediatos.

A espera é consumida uma única vez e zerada em `start_new_game()`,
`enter_menu_state()`, `trigger_game_over()` e `trigger_ending()`. Se o jogador
pausar durante a espera, o ending volta a ficar pendente e é disparado no próximo
`resume_game()`. O `SignatureMoment` usa `ending_hold_seconds = 3.2`, acima dos
1,4 s da falha de luz, para que a reação seja percebida antes do desfecho.

### 4. Invalidação da espera em voo

`_trigger_ending_after()` é uma corrotina que aguarda um `SceneTreeTimer`. Zerar
`_pending_ending_id` e `_ending_hold_seconds` não cancela o timer já agendado:
sem uma geração, reiniciar/morrer dentro da espera faria o ending disparar na
sessão nova (QA-S1-21-01). Por isso o `GameManager` mantém `_ending_epoch`:

- `_request_ending()` incrementa a geração ao agendar;
- `_reset_ending_hold()` incrementa a geração ao iniciar sessão, voltar ao menu,
  morrer ou encerrar;
- `_trigger_ending_after()` captura a geração e aborta se ela mudou.

Isso cobre restart e game over durante a espera sem alterar o comportamento de
pausa/resume (o ending pausado continua pendente e retorna no resume).

### 5. Ambiência pelo EventBus

`EventBus.ambience_requested(ambience_id)` é uma intenção nova, consumida pelo
`SoundManager` com `set_ambience()`. ID vazio faz fade-out da camada, o que
transforma o corte de ambiência em parte da reação sem criar um caminho paralelo
de áudio. A conexão existente via `sector_changed` continua valendo para trocas
de setor.

### 6. Reforço do beat e legibilidade de costas (P1)

O playtest mostrou que a reação visual nasce atrás do jogador (a passagem fica a
~157° da pose de coleta de B) e que o som posicional sozinho não garante a
leitura. A direção de áudio do graybox
(`docs/guides/direcao-audio-graybox.md`) propôs duas batidas; a implementação
manteve o contrato de `EventBus`/`SoundManager`/`AudioComponent`:

- **L1 — pressão não posicional:** `SignaturePressure` toca no `t=0`, no bus
  `SFX`, para o corpo perceber a mudança mesmo de costas.
- **L5 — segunda batida:** `SignatureSecondBeat` (3D, na passagem) e
  `SignatureSecondPulse` (não posicional) tocam aos `1,8 s`, entre o fim da
  reação visual e o ending.
- **Corte rápido:** `set_ambience(&"")` usa `0,2 s`; o crossfade de setor
  continua em `0,8 s`.
- **Duck de música:** `SoundManager.duck_music(-10 dB, 2,8 s)` abre espaço para
  o sub e o corte, sem parar/reiniciar a trilha.
- **Sem blip de menu:** `ui_resume` não toca quando a pausa anterior era
  `lore`; a retomada do menu mantém o som.

O `SignatureMoment` cancela a segunda batida e o duck ao sair da árvore, para
não vazarem para um setor/sessão novos. Em headless o playback continua
suprimido; os testes verificam a fiação e os flags de diagnóstico.

### 7. Listener 3D na câmera do Player

A escuta técnica do P1 (2026-12-13) encontrou um `AudioListener3D` fixo em
`(0, 1.6, 0)`, com `current = true`, herdado do baseline em `game.tscn`. Com
ele, todo som 3D era ouvido da origem do mapa: a porta ficava a 11,85 m fixos,
não seguia o jogador e não girava com a câmera. A captura do Master tinha L/R
idênticos em 100% dos frames.

Decisão: remover o nó e deixar a `Camera3D` do Player como listener, o padrão do
Godot 4. A distância da porta volta aos 17,0 m previstos no P0.1 e o panning
passa a existir (controle de 3 m à direita: +6 dB). O panning de amplitude
continua sem distinguir frente/trás; a direção fina é visual. A regressão em
`tests/audio_smoke.gd` falha se um `AudioListener3D` fixo voltar ao `game.tscn`
ou se a câmera do Player deixar de ser `current`.

### 8. P2: assets próprios, evidência e redundância de canais

A escuta técnica do P1 mostrou que a porta ainda usava o `gate_transition`
reaproveitado e que não havia falha elétrica audível; a captura do P2 mostrou
que a porta e a segunda batida ficavam abaixo do bed duckado na janela do beat.
O P2 fechou essas lacunas sem novo autoload e sem tocar no fluxo:

- **L2 — porta distante:** `sfx_signature_distant_door_01.wav` substitui o
  `gate_transition` em `SignatureDistant`; `+1 dB` na cena e modos de médio
  (145–330 Hz) no asset, para não depender de sub.
- **L3 — falha elétrica:** `sfx_signature_light_failure_01.wav` em um
  `AudioStreamPlayer` em `SignatureMoment`, disparado no mesmo ponto do
  `_fail_light()`; export `light_failure_player_path`.
- **Coleta como evidência:** o ID `item_pickup` e o bus `SFX` continuam iguais;
  só o stream padrão passa a `sfx_item_evidence_01.wav` (papel/fita, sem chime
  de recompensa).
- **Mix:** `Music -16` / `Ambience -14` aplicado como provisório medido; o bed
  duckado caiu ~4 dB e as camadas do evento ficaram 12–13 dB acima dele.
- **Captions:** `EventBus.caption_requested(caption_key, duration)` alimenta um
  painel com fila no HUD, opcional em `sound_captions_enabled`. As chaves
  descrevem som, não significado.
- **Haptics:** `EventBus.haptic_requested(weak, strong, duration)` é consumido
  pelo `SettingsManager`, que chama `Input.start_joy_vibration` apenas com
  `haptics_enabled` e gamepad conectado. As duas batidas pedem pulsos; headless
  não tem gamepad, então os testes verificam a contagem.

O `content_smoke` cobre os sinais, `_light_failure_fired` e o stream de L2; o
`accessibility_smoke` cobre persistência, checkbox, fila de legendas e contagem
de vibração; o `audio_smoke` cobre o stream de evidência.

## Consequences

### Positive

- O momento assinatura fica visível, com ordem clara: coleta → leitura → reação
  → ending.
- O gate e os dois endings continuam demonstráveis no mesmo percurso.
- Nenhum estado global novo: a espera é um campo interno do `GameManager`.
- A reação é opcional por cena; setores sem `SignatureMoment` não mudam.
- `content_smoke.gd` cobre porta aberta, luz apagada, espera, duas batidas,
  duck de música, supressão do `ui_resume` e ending.
- A legibilidade de costas melhora sem UI: pressão não posicional + corte de
  ambiência + segunda batida.
- O P2 dá a L2/L3 assets próprios e uma coleta diegética; o momento deixa de
  depender de um som de porta reaproveitado.
- Legendas de sons e vibração cobrem o beat sem popup de objetivo e são
  desligáveis nas opções.

### Negative

- O ending automático atrasa ~3,2 s; testes que o aguardavam no frame seguinte
  precisam esperar a reação.
- A espera é invalidada por geração; um restart/morte durante a janela não deixa
  ending fantasma na sessão nova (regressão coberta por `content_smoke.gd`).
- Um segundo ending automático durante a espera é ignorado se já houver um
  pendente (comportamento já existente para múltiplos lore no mesmo frame).
- O jogador pode continuar atravessando o gate antes de coletar o segundo item;
  a passagem aberta é feedback, não progressão bloqueante.
- O template ganha três players e três WAVs de assinatura; continuam sendo
  placeholders CC0 e podem ser substituídos sem mudar o contrato.
- O P2 acrescenta mais três WAVs (porta, falha elétrica, evidência) e duas
  preferências novas em `settings.cfg`; o custo de runtime continua sendo um
  player por camada e nenhum processamento por frame.
- O rebalanceamento `Music -16` / `Ambience -14` é provisório até a escuta
  humana; números em `production/reports/listening-signature-p2.md`.
- O duck de música e o corte rápido são perceptíveis e pedem validação por
  escuta; o guia de áudio registra os alvos de produção.

### Neutral

- `SignatureMoment` é conteúdo de demo, não contrato do template; quem deriva
  pode remover o nó ou trocar os exports.
- O `SoundManager` não decide quando a ambiência muda; apenas executa a
  intenção publicada.

## Validation

- `content_smoke.gd` cobre porta aberta, luz apagada, espera, ending e restart
  durante a espera sem ending fantasma (QA-S1-21-01).
- O playtest de S1-21 (2026-12-12) confirmou o caminho principal e apontou dois
  riscos: a janela de 2,4 s era curta para virar ~157° e a reação visual podia
  nascer fora do campo de visão. A espera subiu para 3,2 s.
- A direção de áudio do graybox (2026-12-13) definiu duas batidas e camadas
  não posicionais. O P1 foi implementado: `content_smoke.gd` verifica pressão,
  segunda batida, duck e ausência de `ui_resume` ao fechar o lore; o áudio-only
  e o vídeo-only ainda pedem playtest com 5–8 jogadores.
- A escuta técnica do P1 (2026-12-13) mediu o Master real, corrigiu o listener
  3D fixo e adicionou regressão em `audio_smoke.gd`; os números e as pendências
  estão em `production/reports/listening-signature-p1.md`.
- O P2 (2026-12-14) mediu o mix com dois presets de bus e cada camada isolada.
  A porta e a segunda batida estavam mascaradas; subiram ~6,4 e ~6,9 dB e o bed
  duckado caiu ~4 dB. Os números estão em
  `production/reports/listening-signature-p2.md`. A escuta humana continua
  pendente.

## Alternatives Considered

1. **Travar o gate até o segundo item.** Rejeitado: torna o setor 02 e o
   `ending_escape` inalcançáveis no fluxo normal, porque o ending automático
   aparece antes da travessia.
2. **Mover o ending automático para o setor 02.** Rejeitado: mudaria o contrato
   de conteúdo do ADR-0006 e o gatilho explícito já existente no setor 02.
3. **Deixar a reação atrás do leitor de lore, sem espera.** Rejeitado: a
   mudança de porta/luz não seria percebida e o momento assinatura ficaria só
   como estado de fundo.
4. **Popup ou texto de objetivo anunciando a mudança.** Rejeitado pelo brief:
   a reação deve ser lida no ambiente, sem UI.
5. **Guardar o `SceneTreeTimer` e cancelá-lo no restart.** Possível, mas o timer
   não expõe cancelamento direto e a corrotina continuaria viva; a geração
   (`_ending_epoch`) é mais simples e cobre restart, menu, morte e ending.
6. **Uma batida contínua (porta estendida) em vez de duas.** Mais simples, mas
   perde a separação “primeiro eu percebo, depois eu viro”; a segunda batida
   usa melhor a janela de 3,2 s e foi a direção escolhida.
