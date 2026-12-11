# Análise de Estágio do Projeto — Horror Template

> **Data:** 2026-12-11
> **Estágio:** Release `v1.0.0` — template completo e usável
> **Marco de referência:** [Marco 01 — Template de Horror Completo](milestones/milestone-01-template-completo.md)
> **Pareceres:** Creative Director, Technical Director e Producer

---

## 1. Veredito

O projeto **saiu de Production e de Polish**. O loop de demonstração, a
arquitetura, a suíte headless, o orçamento de performance e o export Linux estão
concluídos e validados. O marco 01 foi marcado como concluído e o primeiro passe
de polimento recebeu sign-off.

O baseline **`v1.0.0`** fecha a camada de produtização mínima: versionamento, CI,
contrato documentado, identidade, brief de referência e guia de derivação.

**Completude como template reutilizável: ~90%.** O que resta (localização,
presets Windows/macOS e ferramentas de dev) é evolução pós-v1.0, não bloqueio de
adoção.

---

## 2. Completude por área

| Área | Completude | Evidências | Lacunas |
|---|---:|---|---|
| Código e arquitetura | ~95% | 84 scripts GDScript (~9.100 linhas), 12 cenas, 5 autoloads, HSM LimboAI, recursos de dados, 8 ADRs | — |
| Loop jogável de demonstração | ~85% | Menu → 2 setores → 2 itens/lore → gate → morte/ending; HUD, pausa e restart | Graybox, 2 setores; save/load fora de escopo por design |
| Testes e qualidade | ~85% | 266+ checks funcionais, gate `tools/validate.sh` verde, 37 checks de performance | CI remoto ainda não executado; sem métrica formal de cobertura |
| Documentação | ~90% | README, 4 guias, release checklist, ADR-0007, brief de referência e relatórios | — |
| Reutilização como template | ~80% | Export isolado, licença MIT, áudio CC0, acessibilidade, branding, guia de derivação | Sem i18n, ferramentas de dev e presets Windows/macOS |
| Gestão de produção | ~90% | Sprint 01, marco, riscos atualizados, git e tag `v1.0.0` | Remote e branch protection pendentes |

### Evidências objetivas

- `tools/validate.sh`: 8 etapas, exit `0`, sem `ERROR`/`WARNING`.
- Suíte: runner 99 + áudio 89 + UI 35 + conteúdo 43 + settings/acessibilidade = **266+ checks**.
- Performance: 60 FPS @1080p, draw calls, triângulos, RAM/VRAM e carga dentro do orçamento aprovado.
- Export: `build/linux/HorrorTemplate.x86_64`, validado com `--release-smoke`.
- Clone limpo da tag `v1.0.0-rc.1`: `tools/validate.sh` e `tools/export_release.sh` verdes.
- Release `v1.0.0`: gate e export reexecutados com branding e ADR-0007.
- `production/reports/polish-01-signoff.md`: **APROVADO**.

---

## 3. Lacunas identificadas

### L-01 — Reprodutibilidade e versionamento (crítica)
O projeto não tinha repositório git, tag de baseline nem CI. A regressão dependia
de execução local manual, e um clone limpo não era validado automaticamente.

**Pergunta:** o v1.0 será publicado em repositório remoto (GitHub/GitLab) ou continuará
apenas local? Se remoto, qual plataforma?

**Resolução:** S1-18 concluída — `git init` em `main`, workflow de CI e tags
`v1.0.0-rc.1` e `v1.0.0`. Falta apenas configurar o remote e a proteção de branch.

### L-02 — Localização não scaffoldeada
Há 14 chamadas `tr()` em scripts, mas textos de `.tscn` (`ending_screen`,
`game_over_screen`, `hud`) seguem hardcoded em pt-BR. Não existe catálogo CSV/PO,
locale `en` nem configuração de traduções no `project.godot`.

**Pergunta:** o v1.0 precisa de `pt_BR` + `en`, ou localização fica para o v1.1?

**Resolução:** S1-11 concluída — `translations/strings.csv` com `pt_BR`, `en` e
`es`, chaves aplicadas em cenas/recursos, seletor de idioma em runtime e
`tests/localization_smoke.gd` no gate. ADR-0009 e
`docs/guides/localizacao.md` documentam o pipeline.

### L-03 — Identidade e materiais de adoção
Ícone e nome ainda são genéricos (`icon.svg` padrão, “Horror Template”). Falta um guia
“copiar → renomear → limpar demo → criar o primeiro setor”, que é o caminho real de
adoção do template.

**Pergunta:** qual identidade e nome o template deve ter? Há restrição de licença/marca?

**Resolução:** S1-16 concluída — ícone e splash próprios, `config/name`,
`description` e `version` atualizados; guia em `docs/guides/derivar-projeto.md`.

### L-04 — Portabilidade
Apenas o preset Linux/X11 existe e é validado. Não há presets nem smoke tests de
export para Windows, macOS ou Web.

**Pergunta:** Windows/macOS entram no v1.0 ou o alvo continua Linux?

**Resolução:** presets adicionais no v1.1, salvo necessidade imediata.

### L-05 — Contrato documentado do template
Falta o ADR-0007 (fluxo de UI/menus/pausa) e um brief de referência de 1 página com
pilares, anti-pilares e o “momento assinatura” que a demo pretende demonstrar. Isso não
é um GDD de jogo: é o norte de experiência para quem deriva.

**Pergunta:** o brief de referência deve descrever a demo como “exemplo de horror de
exploração sem combate” ou apenas listar os sistemas?

**Resolução:** S1-19 concluída — ADR-0007 aceito, ADR-0005 emendado e
`design/reference-brief.md` publicado.

### L-06 — Ferramentas de desenvolvimento
Não há overlay F3, teleporte, desbloqueio de lore ou recarga de setor (S1-12). Isso não
bloqueia o v1.0, mas aumenta o custo de iteração de quem adota.

**Resolução:** v1.1.

### L-07 — Registro de riscos desatualizado
O `risk-register` está datado de 2026-12-05 e todos os riscos seguem “Aberto”, inclusive
os já mitigados (R-01, R-02, R-08).

**Resolução:** atualizar junto com a tag do baseline.

### L-08 — Terceiro setor (opcional)
S1-17 demonstra escala e variação, mas não é requisito do v1.0.

---

## 4. Pareceres dos diretores

| Diretor | Veredito | Ênfase |
|---|---|---|
| **Producer** | Polish concluído / Pré-Release (RC) | Formalizar baseline: git/CI + tag, ADR-0007, branding e guia de derivação |
| **Technical Director** | Polish técnico (pré-release Linux) | Reprodutibilidade, portabilidade e i18n são os riscos de reuso |
| **Creative Director** | Production funcional / Polish inicial | Falta norte de experiência: pilares, anti-pilares e momento assinatura |

### Reconciliação

- **Localização:** crítica para distribuição externa; opcional para uso interno.
- **Design:** não é necessário um concept de jogo; é necessário um brief de referência
  do que a demo ensina.
- **Git/CI:** consenso — é o item que mais separa “template confiável” de “pasta que
  funciona na máquina do autor”.

---

## 5. Fechamento do v1.0

### Entregas antes da tag `v1.0.0` (~1 dia, concluídas)

| Ordem | Tarefa | Esforço | Critério de saída |
|---|---|---:|---|
| 1 | **S1-18** — git, CI e tag de baseline | 4–6 h | **Concluída:** commit inicial, tag `v1.0.0-rc.1` e workflow de gate + export |
| 2 | **S1-19** — ADR-0007 + notas/limites do v1.0 | 1–2 h | **Concluída:** ADR-0007 aceito, ADR-0005 emendado e brief de referência |
| 3 | **S1-16** — branding + guia de derivação | 2–3 h | **Concluída:** ícone/splash próprios e `docs/guides/derivar-projeto.md` |
| 4 | **Brief de referência** | ~1 h | **Concluída:** `design/reference-brief.md` com pilares e momento assinatura |

### Pós-v1.0

| Tarefa | Prioridade | Observação |
|---|---|---|
| ~~S1-11 — localização (CSV, `pt_BR` + `en` + `es`)~~ | Concluída | `strings.csv`, chaves em `.tscn`/`.tres`, seletor em runtime e ADR-0009 |
| S1-12 — ferramentas de dev (overlay F3) | Média | Apenas builds de debug |
| Presets Windows/macOS + smoke tests | Média | Depende de plataformas-alvo |
| S1-17 — terceiro setor | Baixa/opcional | Não bloqueia o v1.0 |

---

## 6. Definição de pronto do v1.0

- [x] Repositório git com commit inicial e tag `v1.0.0`.
- [x] Baseline `v1.0.0-rc.1` com CI de validação e export.
- [x] CI remoto verde em ambiente limpo, com branch protection ativa.
- [x] ADR-0007 aceito e limitações do template documentadas.
- [x] Guia de derivação e identidade mínima publicados.
- [x] Risk register atualizado com status reais.
- [x] `tools/validate.sh` e `tools/export_release.sh` verdes na tag.

---

## 7. Próxima ação recomendada

O v1.0 está fechado e publicado (remoto, CI verde e branch protection ativa).
O S1-11 adicionou localização `pt_BR`/`en`/`es` com seletor em runtime, ADR-0009 e
guia de localização.

Próxima evolução: **S1-12** (ferramentas de dev) e presets Windows/macOS.
**S1-17** (terceiro setor) segue opcional.
