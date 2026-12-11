# Registro de Riscos — Horror Template

**Atualizado:** 2026-12-05
**Marco:** [Template de Horror Completo](../milestones/milestone-01-template-completo.md)

| ID | Risco | Probabilidade | Impacto | Mitigação | Dono | Status |
|---|---|---|---|---|---|---|
| R-01 | UI de fluxo ausente deixa o jogo travado após morte/ending e impede o boot em menu. | Alta | Alto | Executar S1-01 primeiro; testar boot, pausa, morte, ending e restart em headless. | ui-programmer | Aberto |
| R-02 | Export incluir `_mcp_game_helper`/`addons/godot_ai` e quebrar o build de release. | Média | Alto | Staging limpo em `tools/export_release.sh`; validar binário exportado. | devops-engineer | Aberto |
| R-03 | Ausência de repositório git e CI remoto impede rastreabilidade e regressão automatizada. | Alta | Médio | Criar validação local em S1-06; `git init` + CI remoto em S1-18. | producer | Aberto |
| R-04 | Warnings de inferência tratados como erro quebram a suíte headless. | Média | Médio | Rodar `--headless --editor --quit` e `tools/validate.sh` antes de cada entrega; evitar `:=` a partir de `Variant`. | godot-specialist | Aberto |
| R-05 | Escopo do template virar produção de um jogo completo. | Média | Alto | Demo mínima de 2 setores; critérios de aceite fechados; arte final fora de escopo. | producer | Aberto |
| R-06 | Assets de áudio com licença incerta. | Baixa | Médio | Usar apenas CC0; registrar créditos em `assets/audio/CREDITS.md`. | sound-designer | Aberto |
| R-07 | Incompatibilidade entre Godot 4.7.2 e LimboAI 1.8.1. | Baixa | Alto | Pinar versões; validar headless e export a cada sprint. | godot-specialist | Aberto |
| R-08 | Múltiplos `lore_unlocked` no mesmo frame causarem soft-lock e perda de ending. | Alta | Alto | Corrigir fila no `LoreReader` e ending pendente no `GameManager` (S1-02); teste dedicado. | gameplay-programmer | Aberto |
