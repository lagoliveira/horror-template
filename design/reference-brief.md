# Brief de Referência — Demo do Horror Template

> **Papel:** este documento não é o GDD de um jogo. Ele define o que a demo do
> template precisa **demonstrar** e qual experiência ela serve de exemplo.
> Times que derivarem um projeto devem substituir o conteúdo, não copiar o tom
> como se fosse uma decisão de produto.

## 1. Fantasia central

Você é um visitante preso em um lugar que não quer que você saia. Não há armas,
inimigos ou combate: a ameaça é o ambiente, a ausência de saída e o que os
objetos dizem sobre quem esteve ali antes.

## 2. Pilares

1. **Exploração tensa** — o jogador anda, observa, escolhe caminhos e sente que o
   espaço está observando de volta. A luz e o som carregam a tensão, não inimigos.
2. **Descoberta narrativa** — itens e lore revelam o lugar em pedaços. O jogador
   monta a história ao coletar, não ao assistir cutscenes.
3. **Ameaça ambiental** — morte e ending vêm de gatilhos do cenário e de
   condições de progressão. O jogador aprende as regras do lugar, não as vence
   em combate.

## 3. Anti-pilares

- **Combate, HP, dano e respawn:** fora de escopo por design (ADR-0004).
- **Loot, inventário e crafting:** itens existem para narrativa e progressão.
- **Jumpscare barato:** o medo vem da antecipação e da coerência do espaço.
- **Humor ou power fantasy:** quebraria o tom de isolamento.
- **Save/load e sessão persistente:** a demo é uma sessão única e curta.

## 4. Loop demonstrado

```
Explorar → Interagir/coletar → Desbloquear lore → Abrir gate
        → Completar condição → Ending (ou morte ambiental)
```

- Duração alvo: **5–10 minutos**.
- Dois setores em graybox conectados por `SectorGate`.
- Dois itens, duas entradas de lore e duas saídas: ending automático ao
  completar a condição e `EndingTrigger` explícito.
- `DeathTrigger` demonstrando game over narrativo sem combate.

## 5. Momento assinatura

Ao coletar o segundo item, a ambiência muda, a luz do corredor pisca e o gate se
abre com um som distante. O jogador entende, sem texto explicativo, que o lugar
**respondeu** à sua exploração. Esse é o momento que a demo precisa provar:
progressão narrativa integrada ao espaço, não uma tela de “missão completa”.

## 6. O que o derivador deve manter

- O contrato dos sistemas: `SectorData`, `ItemDefinition`, `LoreEntry`,
  `GameManager`, `ItemManager`, `LevelManager` e `SettingsManager`.
- O fluxo de UI e pausa (ADR-0007) e a acessibilidade base.
- O gate headless e o pipeline de export.
- O orçamento de performance e a disciplina de conteúdo data-driven.

## 7. O que o derivador deve substituir

- Arte, iluminação, áudio, textos, nomes de itens/lore, endings e duração.
- Identidade visual (`icon.svg`, splash, nome, descrição e versão).
- Número e tema dos setores.
- Qualquer regra de progressão específica da demo.

## 8. Critérios de sucesso da demo

- Um jogador novo entende o objetivo sem ler o README.
- O loop completo roda em 5–10 minutos, sem travar ou perder progressão.
- Morte e ending são claros e permitem reinício ou retorno ao menu.
- A experiência continua legível com texto a 150%, legendas e gamepad.
- O jogo mantém 60 FPS @1080p no hardware de referência.
