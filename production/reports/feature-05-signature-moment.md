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
| `tests/content_smoke.gd` | Verifica painel aberto, luz apagada, estado `RUNNING` durante a reação e ending após a espera. |
| `docs/architecture/adr-0011-momento-assinatura.md` (**novo**) | Decisão, alternativas e consequências. |
| `docs/guides/itens-lore-endings.md` | Seção 8 com reuso do momento assinatura. |
| `README.md`, `tests/README.md`, sprint | Conteúdo de demonstração, cobertura e S1-21. |

## 4. Comportamento

1. O jogador coleta o segundo item; o leitor de lore abre e pausa a árvore.
2. Ao fechar, o jogo volta a `RUNNING`: o painel desliza 2 m, a `LightCold`
   pisca e apaga, a ambiência faz fade-out e o som posicional toca na passagem.
3. O jogo permanece em `RUNNING` por 3,2 s; o ending automático é emitido só
   depois disso.
4. Um restart zera itens e a espera; a espera em voo é invalidada por geração,
   então reiniciar/morrer durante a janela não dispara ending na sessão nova. O
   setor 01 recarregado aplica o estado final sem repetir som/animação.

## 5. Performance e acessibilidade

- Nenhuma luz, malha, textura ou draw call novo: o `SignatureMoment` reutiliza a
  porta e a `LightCold` existentes.
- O som posicional é um único player 3D e não toca em headless.
- A reação respeita a redução de movimento? O tween da porta continua sendo
  movimento de mundo, não de câmera; a opção de acessibilidade atual cobre
  bob/shake da câmera. A porta aberta também é o estado final persistente, então
  não depende de perceber a animação.

## 6. Evidências

- `tools/validate.sh`: **OK**, sem `ERROR`/`WARNING`; runner com **108
  verificações** e todos os smoke tests (incluindo `content_smoke`).
- `tests/content_smoke.gd`: `OK` em todas as verificações, incluindo
  `painel da passagem abriu`, `luz do corredor falhou` e `A+B dispara o ending
  após a reação`.
- `tools/export_release.sh`: **Export OK**, com smoke de menu + `sector_01`.
- `tools/perf_check.sh --headless`: **14/14** dentro do orçamento.
- `tools/perf_check.sh --windowed`: **23/23** dentro do orçamento; p95 máximo
  de **0,973 ms** no setor 01, 15 draw calls no setor 01 e 45 no setor 02,
  mantendo as 3 luzes com sombra do setor 01.
- Playtest de S1-21 (`production/reports/playtest-signature-moment.md`): achado
  **S2 QA-S1-21-01** corrigido com `_ending_epoch`; `content_smoke.gd` cobre
  restart durante a espera sem ending fantasma. A espera subiu de 2,4 s para
  3,2 s para dar tempo de virar até a porta; o reforço do beat sonoro/visual
  fica para a direção de áudio do graybox.

## 7. Pendências

- Nenhuma para o escopo da demo.
- Se o jogo derivado trocar o `lore_b` ou o `ending_truth`, ajustar
  `required_item_count` e `ending_hold_seconds` ao novo ritmo.
