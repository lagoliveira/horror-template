# Sprint 01 — 2026-12-07 a 2026-12-18

## Objetivo do Sprint

Fechar o loop jogável de horror e a base de qualidade do template: menu → exploração → item/lore → gate → morte/ending, com HUD, áudio placeholder, testes headless e export Linux limpo.

## Capacidade

- Total de dias úteis: 10 (2 semanas, segunda a sexta)
- Buffer (20%): 2 dias reservados para imprevistos
- Disponível: 8 dias
- Comprometido em Must Have: 7,5 dias
- Folga não alocada: 0,5 dia

> Regra: Must Have é o compromisso do sprint. Should Have só entra se a folga de 0,5 dia for suficiente ou se houver corte explícito. Nice to Have fica para o Sprint 02.

## Progresso

| Tarefa | Status | Evidência |
|---|---|---|
| S1-01 — Fluxo de UI | Concluída | `main_menu.tscn` como cena inicial; `PauseMenu`, `GameOverScreen` e `EndingScreen` em `game.tscn`; restart a partir de pausa/morte/ending. |
| S1-02 — Lore/ending sob pausa | Concluída | Fila de unlocks no `LoreReader`; ending pendente no `GameManager`; caso de 2 lore no mesmo frame coberto pelo smoke test. |
| S1-03 — HUD mínimo | Concluída | Crosshair, prompt contextual, toast de item e painel de status; getters read-only no `ItemManager`. |
| S1-04 — Conteúdo de demonstração | Concluída | `sector_01`/`sector_02` fechados, 2 itens e 2 lore, `SectorGate`, `DeathTrigger` e `EndingTrigger`; `tests/content_smoke.gd` cobre coleta A/B, ending automático, troca de setor, ending explícito e game over. |
| S1-05 — Áudio placeholder e mix | Concluída | 21 WAVs CC0 (4 trilhas, 4 UI, 10 SFX, 3 ambiências) gerados por `tools/generate_audio_placeholders.py`; `SoundManager` com dicionários default, pool de 4 vozes de SFX, ambiência em crossfade, sons de pausa/retomada e teardown; bus `Ambience` + limitador no Master; `AudioComponent` com variantes de passo em round-robin; `tests/audio_smoke.gd` com 89 verificações. |
| S1-06 — Suíte de testes e validação | Concluída | `tests/runner.gd` com 99 verificações unitárias e de integração (ItemManager, LevelManager, menu, conteúdo, pausa/morte, setores e triggers); `tools/validate.sh` roda editor, boot, runner e smoke tests, falhando em exit code diferente de zero ou `ERROR`/`WARNING`; `tests/README.md` documenta cobertura e como adicionar casos. |
| S1-07 — Export Linux e isolamento de dev | Concluída | `export_presets.cfg` para Linux/X11; `tools/export_release.sh` monta staging sem `addons/godot_ai`, `_mcp_game_helper`, `[editor_plugins]`, `tests/`, `tools/` e `.godot/`, exporta e valida o binário com `-- --release-smoke`; `.gitignore` cobre `.godot/`, `build/`, `*.log` e `*.tmp`; README documenta templates, comando e ausência de git. |
| S1-13 — Polimento de interação | Concluída (polish 01) | Highlight Fresnel no alvo focado via `InteractionHighlight`, com metadado `highlight_mesh` para gates; verbo contextual e progresso de hold já cobertos pela HUD/interação; som de foco `interaction_focus` com debounce de 120 ms. Relatório: `production/reports/polish-01-visual.md`. |
| S1-15 — Orçamento de performance e profiling | Concluída (polish 01) | Orçamento aprovado (16,67 ms, ≤500 draw calls, ≤1M triângulos, ≤300 MB RAM, ≤512 MB VRAM, ≤1.000 ms de carga, ≤3 luzes com sombra/setor); sonda `tools/perf_probe.gd` e job `tools/perf_check.sh` (headless/windowed); medições dentro do orçamento. Relatório: `production/reports/polish-01-performance.md`. |
| S1-08 — Menu de opções e persistência | Concluída | `SettingsManager` persiste volumes de `Master`/`Music`/`SFX`/`UI`/`Ambience`, sensibilidade, inverter Y e FOV em `user://settings.cfg`; painel reutilizável `options_menu.tscn` no menu e na pausa, com restaurar padrões; câmera consome as preferências; `tests/settings_smoke.gd` cobre limites, aplicação de bus, persistência e a cena. |
| S1-09 — Guias de uso e checklist de release | Concluída | `docs/guides/como-criar-setor.md`, `docs/guides/itens-lore-endings.md` e `docs/guides/release-checklist.md` com exemplos copiáveis; README linka os guias; `LICENSE` MIT e créditos de assets (áudio CC0) documentados. Relatório: `production/reports/feature-02-guides.md`. |
| S1-14 — Recursos órfãos e campos reservados | Concluída | Removidos `CharacterStats`, `StaminaData`, `CharacterDefinition.stats/stamina/input_profile/camera_mode` e `ItemDefinition.effects`; ADRs 0002/0004/0006 anotados; README e guia atualizados; runner ganhou teste de contrato dos recursos. |
| S1-10 — Acessibilidade base | Concluída | `options_menu.tscn` com abas Áudio/Controles/Acessibilidade; escala de texto 100%–150% via `UIScale` sem acúmulo; remapeamento de teclado e gamepad das 8 ações com troca em conflito; reduzir movimento desliga bob/shake; legendas de lore com narração no bus `UI`; `SettingsManager` persiste tudo; `tests/accessibility_smoke.gd` com 48 verificações; layout validado em 1080p e 720p (100% e 150%). Relatório: `production/reports/feature-04-accessibility.md`. |
| S1-20 — Atualização para Godot 4.8 | Concluída | `config/features` em `"4.8"`; `GODOT_BIN` padrão, `GODOT_VERSION` do CI e templates de export em 4.8; cenas migradas com `uid`/`unique_id`; `.translation` regerados pelo importador 4.8; harness de gamepad usa `device = 0` (4.8 ignora `-1` em evento sintético); LimboAI 1.8.1 validado sem recompilação; `tools/validate.sh` (107 verificações + smoke tests) e `tools/export_release.sh` verdes. ADR-0010. |
| S1-21 — Momento assinatura | Concluída | `SignatureMoment` em `sector_01` abre o painel, apaga a `LightCold`, corta a ambiência e toca um som distante ao coletar o segundo item; `EventBus.ambience_requested` integra o `SoundManager`; `GameManager.hold_next_ending()` segura o ending automático por 3,2 s para a reação ser percebida, sem travar o gate nem remover o `ending_escape`; playtest de QA apontou e o `_ending_epoch` corrigiu o ending fantasma ao reiniciar/morrer durante a espera (QA-S1-21-01), com regressão no `content_smoke.gd`; porta, luz, espera, restart e ending cobertos. O P1 de legibilidade adicionou pressão não posicional, segunda batida em 1,8 s, corte de ambiência em 0,2 s, duck de música e supressão do `ui_resume` no lore, com `audio_smoke`/`content_smoke` verdes. A escuta técnica do P1 corrigiu um `AudioListener3D` fixo que prendia o som 3D à origem. O P2 deu assets próprios a L2 (porta distante) e L3 (falha elétrica), trocou a coleta pelo som de evidência (papel/fita), aplicou `Music -16`/`Ambience -14` como provisório medido e adicionou legendas de sons e vibração opcionais; a escuta do P2 desmascarou porta e segunda batida (12–13 dB acima do bed duckado). O kit `production/playtests/signature-p1/` continua pronto para 5–8 jogadores; a validação perceptiva humana e a escuta em alto-falante pequeno seguem pendentes. ADR-0011, guia `docs/guides/itens-lore-endings.md` (seção 8), direção `docs/guides/direcao-audio-graybox.md`, relatórios técnicos `listening-signature-p1.md` e `listening-signature-p2.md` e relatório de playtest. |
| S1-11 — Scaffold de localização | Concluída | `translations/strings.csv` com 108 chaves em `pt_BR`/`en`/`es`; import gera `.translation` versionados; `project.godot` com fallback `pt_BR`; cenas, prompts, placas, itens, lore, setores, personagem e labels de gamepad usam chaves; seletor **Idioma** (Automático + 3 locales) no painel de opções, com troca em runtime e persistência em `user://settings.cfg`; `tests/localization_smoke.gd` no gate valida cobertura, paridade de marcadores, fallback, cenas e recursos. ADR-0009 e guia `docs/guides/localizacao.md`. |
| S1-18 — CI remoto e versionamento | Concluída (baseline + remoto) | Repositório git inicializado em `main`, tags anotadas `v1.0.0-rc.1` e `v1.0.0`; remoto `git@github.com:lagoliveira/horror-template.git`; addon `godot_ai` versionado para o clone de dev e removido do export; workflow `.github/workflows/ci.yml` roda `tools/validate.sh` no job `Gate headless` e `tools/export_release.sh` no job `Export Linux`; jobs verdes no remoto e branch protection ativa no ruleset `main` (`deletion`, `non_fast_forward`, `required_status_checks`). |
| S1-16 — Branding do template | Concluída | Ícone próprio em `icon.svg` (portal iluminado com silhueta), splash em `assets/branding/boot_splash.svg`, `config/name`/`description`/`version` em `project.godot`; nenhuma referência a IP de jogo específico. |
| S1-19 — ADR-0007 e contrato do v1.0 | Concluída | `docs/architecture/adr-0007-fluxo-de-ui-e-pausa.md` documenta estados, motivos de pausa, sobreposições, fluxos, input e alternativas; ADR-0005 emendado (cena inicial `main_menu.tscn`); `design/reference-brief.md` fixa pilares, anti-pilares e momento assinatura; `docs/guides/derivar-projeto.md` fecha o caminho de adoção. |

Validação: `tools/validate.sh` termina com exit `0` e sem `ERROR`/`WARNING`; cobre `--editor --quit`, `--quit-after 3`, `tests/runner.gd`, `tests/audio_smoke.gd`, `tests/settings_smoke.gd`, `tests/localization_smoke.gd`, `tests/accessibility_smoke.gd`, `tests/ui_smoke.gd` e `tests/content_smoke.gd`. `tools/export_release.sh` gera `build/linux/HorrorTemplate.x86_64` (+ `liblimboai...so`), valida boot no menu, novo jogo e carga de `sector_01` sem referências a `godot_ai`/`_mcp_game_helper` no binário ou nos logs. O primeiro polimento também roda `tools/perf_check.sh --headless/--windowed` (job separado do gate) e está documentado em `production/reports/polish-01-*.md`.

## Base de Planejamento

- **Marco:** [Template de Horror Completo](../milestones/milestone-01-template-completo.md), criado nesta rodada.
- **Sprint anterior:** nenhum; este é o Sprint 01.
- **Design docs:** `design/gdd/` não existe. O escopo funcional do template está no `README.md` e nos ADRs 0001–0006.
- **Risk register:** [risk-register.md](../risk-register/risk-register.md), criado nesta rodada.
- **Capacidade assumida:** 10 dias úteis, com 2 dias de buffer (20%) e 8 dias disponíveis.

## Diagnóstico de Lacunas

O projeto já tem a arquitetura de componentes, HSM, autoloads, recursos de dados e gatilhos. O que falta para ser um **template completo** é a camada que prova e demonstra essa arquitetura.

| Área | Estado atual | Lacuna | Tarefa | Prioridade |
|---|---|---|---|---|
| Fluxo de UI | `GameManager` tem estados MENU, GAME_OVER e ENDING, mas `res://scenes/ui/main_menu.tscn` não existe. `player_died`, `ending_requested` e `status_requested` não têm consumidor. `start_new_game()` não reinicia a partir de GAME_OVER/ENDING. | Sem menu, pausa, tela de morte/ending e restart; o jogo trava após o fim. | S1-01 | Must |
| Progressão lore/ending | `LoreReader.auto_open_on_unlock` pausa a árvore. Vários `lore_unlocked` no mesmo frame sobrescrevem `_was_running`, e `GameManager.trigger_ending()` é ignorado em PAUSED. | Soft-lock e ending perdido ao coletar item com duas ou mais entradas de lore. | S1-02 | Must |
| HUD e feedback | `interaction_focus_changed` e `item_collected` não têm consumidor. Não há crosshair, prompt de interação nem painel de status. | O jogador não vê o que é interativo nem o próprio progresso. | S1-03 | Must |
| Conteúdo de exemplo | `resources/items/`, `resources/lore/` e `scenes/items/` não existem. `sector_01` é um piso 20×20 sem paredes, gates ou triggers. | O loop central do template não é demonstrável. | S1-04 | Must |
| Áudio | `assets/` está vazio. `SoundManager.ui_sounds`/`music_tracks` estão vazios e `AudioComponent` não tem stream de passos. | O sistema de áudio não é validado e a experiência não é de horror. | S1-05 | Must |
| Testes e CI | `tests/` e `tools/` não existem. O README declara a estratégia de testes como pendente. | Sem regressão automatizada para uma base que se diz “template”. | S1-06 | Must |
| Export | Não há `export_presets.cfg` nem `.gitignore`. `_mcp_game_helper` e o plugin `godot_ai` estão no projeto. | Build de release não reproduzível e risco de incluir ferramentas de dev. | S1-07 | Must |
| Opções | Não há menu de configurações nem persistência de preferências. | Sensibilidade, volume, inverter Y e FOV não ajustáveis. | S1-08 | Should |
| Documentação de uso | O README é uma boa referência arquitetural, mas falta um guia passo a passo de “como criar setor, item, lore e ending”. | Curva de adoção alta para quem copia o template. | S1-09 | Should |
| Acessibilidade | Sem legendas para lore com áudio, escala de texto ou remapeamento. | O template exclui parte do público. | S1-10 | Should |
| Localização | Strings de UI estão hardcoded em português. | i18n não preparada para jogos derivados. | S1-11 | Should |
| Ferramentas de dev | `scripts/dev/` não existe. | Debug e iteração lentos. | S1-12 | Should |
| Polimento de interação | Sem outline, verbo contextual ou progresso de hold. | Feedback de interação fraco para um jogo de exploração. | S1-13 | Should |
| Recursos órfãos | `CharacterStats`, `StaminaData` e `ItemDefinition.effects` estão reservados e sem consumidor; o README pede decisão. | Template carrega campos mortos e ambíguos. | S1-14 | Should |
| Performance, branding e variação | Sem metas de performance, identidade própria ou terceiro setor. | Template menos crível e menos útil. | S1-15 a S1-19 | Nice |

## Tarefas

### Must Have (Caminho Crítico)

| ID | Tarefa | Agent/Owner | Est. Dias | Dependências | Critérios de Aceite |
|---|---|---|---|---|---|
| S1-01 | Fechar o fluxo de UI: menu principal, pausa, game over e ending | ui-programmer + godot-specialist | 2,0 | — | `scenes/ui/main_menu.tscn` vira a cena principal e o boot cai em MENU com Novo Jogo, Opções (placeholder) e Sair. `game.tscn` recebe `PauseMenu`, `GameOverScreen` e `EndingScreen` em `CanvasLayer` com `PROCESS_MODE_ALWAYS`, ligados a `pause_requested`, `player_died`, `ending_requested` e `game_state_changed`. `GameManager.start_new_game()` reinicia a sessão e recarrega `game.tscn` quando chamado de GAME_OVER/ENDING; `go_to_menu()` encontra a cena sem warning. Pausa, morte, ending e restart não deixam mouse preso nem árvore pausada. Validação headless de boot, novo jogo, pausa, morte, ending e restart sem `ERROR`/`WARNING`. |
| S1-02 | Corrigir progressão de lore/ending sob pausa e múltiplos unlocks | gameplay-programmer + ui-programmer | 0,5 | S1-01 | `LoreReader` enfileira unlocks, pausa uma única vez e mantém `_was_running` correto; fechar o leitor retoma o jogo uma única vez. `GameManager` guarda ending pendente quando a avaliação ocorre em PAUSED e o dispara ao retomar. Teste headless coleta um item com 2 lore no mesmo frame, confirma que o ending é emitido e que o estado final não é PAUSED. Nenhum `lore_unlocked` é perdido. |
| S1-03 | HUD mínimo e feedback de interação | ui-programmer | 0,5 | S1-01, S1-02 | Crosshair e prompt contextual (“E — Interagir” / “Segure E”) via `EventBus.interaction_focus_changed`. Toast de item coletado via `EventBus.item_collected`; painel de status via `EventBus.status_requested` com contagem de itens/lore, usando getters read-only novos no `ItemManager`. HUD não consome input de gameplay e permanece legível em 1080p e 720p. Sem warnings headless. |
| S1-04 | Conteúdo de demonstração do loop completo | level-designer + gameplay-programmer + writer | 2,0 | S1-03 | `sector_01` fechado com paredes, iluminação e 2 itens coletáveis; `sector_02` mínimo acessível por `SectorGate`. `resources/items/`, `resources/lore/` e `scenes/items/` criados com pelo menos 2 itens e 2 entradas de lore; `resources/levels/sector_02_data.tres` registrado em `game.tscn`. Cadeia completa: coletar A → lore A; coletar B → lore B; A+B completa → `ending_id`; `EndingTrigger` solicita o ending. `DeathTrigger` causa game over e `SectorGate` troca de setor reposicionando o player. Percurso de 5–10 min sem warnings/erros. |
| S1-05 | Áudio placeholder e mix básico | sound-designer + gameplay-programmer | 0,5 | — | Pelo menos 1 loop de menu, 1 de gameplay, 1 de game over, 1 de ending, 2 SFX de UI e 1 stream de passos. `SoundManager.ui_sounds` e `music_tracks` preenchidos; `AudioComponent` com stream. Buses Music, SFX e UI audíveis e balanceados; nenhum stream nulo em runtime. Créditos e licenças CC0 registrados em `assets/audio/CREDITS.md`. |
| S1-06 | Suíte de testes headless e script de validação | qa-tester + godot-specialist | 1,0 | S1-04 | `tests/runner.gd` (SceneTree) executa casos unitários e de integração com resumo pass/fail e exit code. Cobertura mínima: `ItemManager` (coleta idempotente, lore completo, endings), `LevelManager` (registro/duplicata), triggers (morte/ending), carregamento de `game.tscn` e fluxo de UI de S1-01/S1-02. `tools/validate.sh` roda `--headless --editor --quit`, `--quit-after 3` e a suíte, falhando em `ERROR`/`WARNING`. `tests/README.md` documenta como rodar. |
| S1-07 | Pipeline de export Linux e isolamento das ferramentas de dev | devops-engineer + godot-specialist | 1,0 | S1-01, S1-06 | `export_presets.cfg` para Linux/X11. `tools/export_release.sh` gera um staging limpo sem `addons/godot_ai`, sem `_mcp_game_helper`, sem a entrada do plugin em `[editor_plugins]`, sem `tests/`, `tools/` e `.godot/`. O binário exportado inicia no menu, começa um novo jogo e chega ao setor; o log não referencia `godot_ai`. `.gitignore` cobre `.godot/`, `build/`, `*.log` e `*.tmp`. README documenta o comando e a limitação de não haver git inicializado. |

**Total Must Have:** 7,5 dias.

### Should Have

| ID | Tarefa | Agent/Owner | Est. Dias | Dependências | Critérios de Aceite |
|---|---|---|---|---|---|
| S1-08 | Menu de opções e persistência de preferências | ui-programmer + godot-specialist | 1,0 | S1-01 | Sensibilidade do mouse, volume Master/Music/SFX/UI, inverter Y e FOV ajustáveis; valores salvos em `user://settings.cfg` e aplicados no boot. Botão “Restaurar padrões”. |
| S1-09 | Guia de uso do template e checklist de release | writer + producer | 1,0 | S1-04, S1-07 | `docs/guides/como-criar-setor.md`, `docs/guides/itens-lore-endings.md` e `docs/guides/release-checklist.md` com exemplos copiáveis; README linka os guias; `LICENSE` do código e créditos de assets definidos. |
| S1-10 | Acessibilidade base | accessibility-specialist + ui-programmer | 1,5 | S1-01, S1-03 | Legendas para lore com áudio; escala de texto de 100% a 150%; remapeamento das ações principais; opção de reduzir shake/motion. Testado em 1080p e 720p. |
| S1-11 | Scaffold de localização | localization-lead + ui-programmer | 1,0 | S1-01, S1-03 | Strings de UI em CSV; `tr()` aplicado nos textos de interface; locales `pt_BR`, `en` e `es` com fallback; troca de idioma em runtime; pipeline documentado. |
| S1-12 | Ferramentas de desenvolvimento | tools-programmer | 0,5 | S1-04 | Overlay F3 com FPS, estado global, setor e posição; teleporte para spawn; desbloquear todo o lore; recarregar setor. Ferramentas disponíveis apenas em builds de debug. |
| S1-13 | Polimento de interação | ui-programmer + technical-artist | 1,0 | S1-03, S1-04 | Outline/highlight no alvo em foco; verbo por tipo de interativo; progresso visual de hold; som sutil de foco. Sem custo perceptível de performance. |
| S1-14 | Resolver recursos órfãos e campos reservados | godot-specialist + game-designer | 0,5 | — | Decidir e documentar o destino de `CharacterStats`, `StaminaData` e `ItemDefinition.effects`: dar consumidor no escopo do template ou remover os campos e recursos. README e ADRs atualizados; nenhum campo reservado sem justificativa. |

### Nice to Have

| ID | Tarefa | Agent/Owner | Est. Dias | Dependências | Critérios de Aceite |
|---|---|---|---|---|---|
| S1-15 | Orçamento de performance e profiling | performance-analyst | 0,5 | S1-04 | Metas de 60 FPS em 1080p; orçamento de draw calls, triângulos e memória; relatório com gargalos e recomendações. |
| S1-16 | Branding do template | art-director | 0,5 | — | Ícone, splash e nome próprios; nenhuma referência a IP de jogo específico. |
| S1-17 | Terceiro setor / vertical slice | level-designer | 1,5 | S1-04 | Setor adicional com variação de iluminação e áudio, conectado por gate; opcional para demonstrar escala. |
| S1-18 | CI remoto e versionamento | devops-engineer | 0,5 | S1-06, S1-07 | `git init` e workflow de CI rodando `tools/validate.sh` e export; branch protection documentada. Requer decisão do usuário sobre repositório remoto. |
| S1-19 | Revisão de ADRs pós-UI | lead-programmer | 0,5 | S1-01, S1-02 | ADR-0007 para fluxo de UI/menus e pausa; ADRs existentes atualizados se houver desvio. |

## Fora de Escopo neste Sprint

- Combate, inimigos, dano, HP, respawn e retry.
- Save/load e persistência de sessão (o template é sessão única por design).
- Multiplayer, loja, telemetria e live ops.
- Arte final, narrativa longa e localização completa.
- Acessibilidade avançada, menu de opções, ferramentas de dev e polimento de interação (backlog Should/Nice).

## Ordem de Execução Recomendada

1. **S1-01** — sem UI de fluxo, o resto não pode ser validado de ponta a ponta.
2. **S1-02** — corrige o soft-lock de lore/ending antes de criar conteúdo.
3. **S1-03** — dá feedback mínimo para testar interação.
4. **S1-04** — monta o loop demonstrável.
5. **S1-05** — pode rodar em paralelo com S1-04.
6. **S1-06** — depois do conteúdo, para testar o fluxo real.
7. **S1-07** — por último, com UI e testes estáveis.

## Carryover do Sprint Anterior

| Tarefa | Motivo | Nova Estimativa |
|---|---|---|
| Nenhuma | Este é o primeiro sprint de produção do template. A base arquitetural anterior já está concluída e validada. | — |

## Riscos

| Risco | Probabilidade | Impacto | Mitigação |
|---|---|---|---|
| R-01 — UI de fluxo ausente trava o jogo após morte/ending | Alta | Alto | S1-01 é a primeira tarefa; teste headless cobre boot, pausa, morte, ending e restart. |
| R-02 — Export inclui `_mcp_game_helper`/`godot_ai` e quebra o build | Média | Alto | Staging limpo em `tools/export_release.sh`; validar o binário exportado antes de fechar o sprint. |
| R-03 — Sem git/CI, regressões passam despercebidas | Alta | Médio | Repositório git com tag `v1.0.0-rc.1` e workflow de CI rodando gate + export em push/PR; falta configurar remote e branch protection. |
| R-04 — Warnings tratados como erro quebram testes | Média | Médio | Rodar `--headless --editor --quit` e a suíte antes de cada entrega; evitar `:=` a partir de `Variant`. |
| R-05 — Escopo virar jogo completo | Média | Alto | Demo de 2 setores em graybox; arte final e narrativa longa fora de escopo. |
| R-06 — Licença de assets de áudio incerta | Baixa | Médio | Usar apenas CC0 e registrar créditos. |
| R-07 — Incompatibilidade Godot/LimboAI | Baixa | Alto | Pinar Godot 4.8 e LimboAI 1.8.1; validar headless e export. |
| R-08 — Soft-lock por múltiplos `lore_unlocked` | Alta | Alto | S1-02 com teste dedicado de item com 2 lore no mesmo frame. |

## Dependências Externas

- Godot 4.8 em `/mnt/Xray256/Godot v4.8 stable/Godot v4.8 stable`.
- LimboAI 1.8.1 e plugin Godot AI 4.4.2 já instalados em `addons/`.
- Assets de áudio CC0 obtidos de fonte com licença verificável (ou gerados localmente).
- Ambiente headless do Godot (`--headless`) disponível para testes e export.
- Repositório git local inicializado em `main`, com tag `v1.0.0-rc.1`; o CI remoto depende de configurar o remote no GitHub.
- Sign-off do usuário para eventuais desvios dos ADRs 0001–0006.

## Definição de Pronto (DoD) do Sprint

- [ ] Todas as tarefas Must Have concluídas.
- [ ] Todos os critérios de aceite atendidos.
- [ ] Nenhum bug S1 ou S2 nas features entregues.
- [ ] `tools/validate.sh` termina com exit code 0 e sem `ERROR`/`WARNING`.
- [ ] Export Linux inicia no menu, começa um novo jogo e chega ao setor.
- [ ] Documentos atualizados para qualquer desvio de design ou arquitetura.
- [ ] Código revisado por lead-programmer ou godot-specialist.
- [ ] Loop de demonstração jogável de ponta a ponta em até 10 minutos.
