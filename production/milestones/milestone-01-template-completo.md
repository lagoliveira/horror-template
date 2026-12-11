# Marco 01 — Template de Horror Completo

**Status:** Concluído
**Início:** 2026-12-07
**Alvo:** 2026-12-18
**Baseline:** `v1.0.0-rc.1` (2026-12-11)
**Sprint atual:** [Sprint 01](../sprints/sprint-01.md)
**Sign-off técnico:** [polish-01-signoff.md](../reports/polish-01-signoff.md)

## Objetivo

Transformar o template funcional em um **template completo, autoexplicativo e exportável**: com fluxo de UI fechado, loop de horror demonstrável, áudio placeholder, testes headless e build de release limpo.

## Critérios de Saída

- [x] Boot em menu principal; novo jogo, pausa, morte, ending, restart e retorno ao menu funcionam sem travar.
- [x] HUD mínimo com crosshair, prompt de interação e painel de status.
- [x] Loop de demonstração completo: explorar → coletar item → desbloquear lore → completar condição → ending; gate entre setores; morte narrativa.
- [x] Áudio placeholder em todos os buses (Music, SFX, UI, Ambience) e passos do personagem.
- [x] Suíte headless própria + script de validação com exit code 0 e sem `ERROR`/`WARNING`.
- [x] Export Linux limpo, sem `addons/godot_ai`, `_mcp_game_helper`, `tests/` ou `tools/`.
- [x] Documentação de uso do template e checklist de release.

## Escopo

### Dentro

- UI de fluxo (menu, pausa, game over, ending).
- Correção da progressão de lore/ending sob pausa.
- HUD e feedback de interação.
- Dois setores de demonstração em graybox, itens, lore, gates e triggers.
- Áudio placeholder CC0 e mix básico.
- Testes headless e validação local.
- Export Linux e isolamento das ferramentas de desenvolvimento.

### Fora

- Combate, inimigos, dano, HP, respawn e retry.
- Save/load e persistência de sessão (o template é sessão única por design).
- Multiplayer, loja, telemetria e live ops.
- Arte final, narrativa longa e localização completa.
- Segundo idioma, acessibilidade avançada e remapeamento completo (backlog Should/Nice).

## Definição de “Template Completo”

Um desenvolvedor deve conseguir copiar a pasta, abrir no Godot, rodar a demo, entender o loop principal e substituir conteúdo sem ler todos os scripts. O template precisa **provar** o que documenta: UI, itens, lore, endings, setores, morte, áudio, testes e export.

## Riscos Principais

Ver [registro de riscos](../risk-register/risk-register.md). Os riscos R-01 (UI ausente), R-02 (export contaminado por ferramentas de dev) e R-05 (escopo virar jogo) são os que mais ameaçam este marco.
