# Registro de Riscos — Horror Template

**Atualizado:** 2026-12-11
**Marco:** [Template de Horror Completo](../milestones/milestone-01-template-completo.md)

| ID | Risco | Probabilidade | Impacto | Mitigação | Dono | Status |
|---|---|---|---|---|---|---|
| R-01 | UI de fluxo ausente deixa o jogo travado após morte/ending e impede o boot em menu. | Alta | Alto | S1-01 entregue; boot, pausa, morte, ending e restart cobertos por runner e smoke tests. | ui-programmer | Mitigado |
| R-02 | Export incluir `_mcp_game_helper`/`addons/godot_ai` e quebrar o build de release. | Média | Alto | Staging limpo em `tools/export_release.sh`; binário validado com `--release-smoke`. | devops-engineer | Mitigado |
| R-03 | Ausência de repositório git e CI remoto impede rastreabilidade e regressão automatizada. | Alta | Médio | Repositório git em `main` com tags `v1.0.0-rc.1`/`v1.0.0`; remote e branch protection ativos; workflow `.github/workflows/ci.yml` verde nos jobs de gate e export. | producer | Mitigado |
| R-04 | Warnings de inferência tratados como erro quebram a suíte headless. | Média | Médio | Gate roda `--editor --quit` e trata `ERROR`/`WARNING` como falha; evitar `:=` a partir de `Variant`. | godot-specialist | Mitigado |
| R-05 | Escopo do template virar produção de um jogo completo. | Média | Alto | Demo mínima de 2 setores; critérios de aceite fechados; arte final fora de escopo. | producer | Aberto |
| R-06 | Assets de áudio com licença incerta. | Baixa | Médio | 21 WAVs CC0 gerados localmente; créditos em `assets/audio/CREDITS.md`. | sound-designer | Mitigado |
| R-07 | Incompatibilidade entre Godot 4.7.2 e LimboAI 1.8.1. | Baixa | Alto | Versões pinadas; gate headless e export Linux verdes. | godot-specialist | Mitigado |
| R-08 | Múltiplos `lore_unlocked` no mesmo frame causarem soft-lock e perda de ending. | Alta | Alto | Fila no `LoreReader` e ending pendente no `GameManager`; caso coberto por teste dedicado. | gameplay-programmer | Mitigado |
| R-09 | Textos hardcoded e falta de pipeline de tradução impedem a distribuição externa do template. | Alta | Médio | CSV único (`pt_BR`/`en`/`es`), chaves em cenas/recursos, seletor em runtime e `tests/localization_smoke.gd` no gate; binários `.translation` versionados. | localization-lead | Mitigado |
| R-10 | Binário `.translation` divergir do CSV por esquecimento de reimport. | Média | Médio | `localization_smoke` compara cada mensagem carregada com o CSV versionado e falha o gate. | godot-specialist | Mitigado |
