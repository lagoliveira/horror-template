# Brief de Referência — Demo do Horror Template

> **Não é GDD.** Define o que a demo do template demonstra e o tom de referência.
> Conteúdo (nomes, textos, arte, áudio, setores e desfechos) é **substituível** por quem derivar o projeto.

## O que a demo demonstra
- **Loop (uma linha):** Explorar → Interagir/coletar → Desbloquear lore → Abrir passagem → Cumprir condição → Ending (ou morte ambiental).
- **Percurso mínimo:** 2 setores em graybox conectados por `SectorGate`, 2 itens, 2 entradas de lore e 2 endings (automático por condição completa e `EndingTrigger` explícito).
- **Ameaça sem combate:** `DeathTrigger` prova game over narrativo/ambiental, sem HP, dano ou respawn (ADR-0004).
- **Fluxo de produto:** menu, HUD, leitor de lore, pausa, game over e ending com retomada/reinício (ADR-0007).
- **Base pronta para derivação:** acessibilidade (texto 100–150%, legendas, redução de movimento, remapeamento teclado/gamepad) e localização em runtime (`pt_BR`/`en`/`es`, ADR-0009) como prova do template.

## Tom
Horror atmosférico em primeira pessoa: isolamento, ambiguidade e desconforto contido. O espaço sugere perigo e história sem explicação excessiva. Sem ironia, sem espetáculo de ação, sem sensação de poder.

## Pilares (3)
1. **Tensão pelo ambiente.** Luz, som, silêncio e layout carregam a ameaça; o jogador avança lendo o espaço, não por confronto. *Teste:* se uma ideia exige inimigo, arma ou stats, não entra.
2. **Descoberta narrativa integrada.** Itens e lore revelam o passado em fragmentos e alteram a progressão no próprio mundo (gates/condições). *Teste:* se a história depende de cutscene ou texto solto fora do contexto, simplificar.
3. **Consequência narrativa clara.** Morte e ending são gatilhos legíveis do ambiente ou da condição cumprida, com encerramento e retorno/reinício sem punição de combate. *Teste:* se o jogador não entende por que morreu/encerrou, a sinalização falhou.

## Anti-pilares (3)
- **Combate ou power fantasy:** sem armas, HP, dano, inimigos, perseguição de combate ou escalada de poder.
- **Loot/inventário/crafting como progressão:** itens são evidências narrativas e chaves de condição, não recurso de economia.
- **Jumpscare barato ou susto sem construção:** o medo vem de antecipação, contexto e coerência; nenhum susto isolado substitui atmosfera.

## Momento assinatura
Ao coletar o segundo item, o ambiente responde: a ambiência muda, a luz do corredor falha e a passagem se abre com um som distante. O jogador percebe que sua exploração alterou o lugar, sem popup de objetivo.

## Contrato para quem deriva
**Manter (contrato do template):**
- Sistemas e contratos: `SectorData`, `ItemDefinition`, `LoreEntry`, `GameManager`, `ItemManager`, `LevelManager`, `SettingsManager`.
- Decisões e fluxo: ADRs, morte/ending sem combate, UI/pausa, gate headless, pipeline de export.
- Qualidade base: conteúdo data-driven, acessibilidade, localização e orçamento/perf (60 FPS @1080p).

**Substituir (identidade do jogo):**
- Arte, iluminação, áudio, textos, nomes, itens, lore, setores, endings e duração.
- Marca/nome/ícone/splash, tema, regras de progressão e qualquer leitura narrativa específica.

## Critérios de sucesso da demo
- Jogador novo entende o objetivo e completa o loop em **5–10 minutos** sem ler o README.
- Os 2 setores, 2 itens, 2 lore e 2 endings (automático + explícito) funcionam sem travar ou perder progressão.
- Morte e ending são claros e oferecem reinício ou retorno ao menu.
- Experiência legível com **texto a 150%**, legendas ativas e controle/gamepad.
- Mantém **60 FPS a 1080p** no hardware de referência.