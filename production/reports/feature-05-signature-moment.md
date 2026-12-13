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

## 7. Pendências

- Nenhuma para o escopo da demo.
- A validação perceptiva do P1 (4/5 percebem de costas antes de 1,5 s; 4/5
  viram antes do ending) ainda precisa de playtest com 5–8 jogadores e escuta
  dos novos placeholders. O kit está em `production/playtests/signature-p1/`.
- A escuta técnica recomenda testar a pressão em alto-falante de notebook/TV,
  decidir se a primeira batida precisa de transiente e se `panning_strength`
  0,5 é suficiente; nada disso deve mudar antes da sessão humana.
- Se o jogo derivado trocar o `lore_b` ou o `ending_truth`, ajustar
  `required_item_count` e `ending_hold_seconds` ao novo ritmo.
