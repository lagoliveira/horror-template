# Análise de Estágio do Projeto — Horror Template

> **Data:** 2026-12-11
> **Estágio:** Release Candidate (`v1.0.0-rc.1`) — Polish concluído, baseline em formalização
> **Marco de referência:** [Marco 01 — Template de Horror Completo](milestones/milestone-01-template-completo.md)
> **Pareceres:** Creative Director, Technical Director e Producer

---

## 1. Veredito

O projeto **não está mais em Production**. O loop de demonstração, a arquitetura, a suíte
headless, o orçamento de performance e o export Linux estão concluídos e validados. O
marco 01 foi marcado como concluído e o primeiro passe de polimento recebeu sign-off.

O que separa o projeto de um **v1.0 distribuível** não é código de gameplay: é a camada
de **produtização do template** — versionamento, contrato documentado, identidade,
materiais de adoção e portabilidade.

**Completude estimada como template reutilizável: 80–85%.**

---

## 2. Completude por área

| Área | Completude | Evidências | Lacunas |
|---|---:|---|---|
| Código e arquitetura | ~90% | 84 scripts GDScript (~9.100 linhas), 12 cenas, 5 autoloads, HSM LimboAI, recursos de dados, 8 ADRs | Falta ADR-0007 (fluxo de UI/menus) |
| Loop jogável de demonstração | ~85% | Menu → 2 setores → 2 itens/lore → gate → morte/ending; HUD, pausa e restart | Graybox, 2 setores; save/load fora de escopo por design |
| Testes e qualidade | ~85% | 266+ checks funcionais, gate `tools/validate.sh` verde, 37 checks de performance | Sem CI remoto; sem métrica formal de cobertura |
| Documentação | ~75% | README arquitetural, 3 guias passo a passo, release checklist, relatórios | Sem `design/`, sem guia “como derivar um projeto”, sem ADR-0007 |
| Reutilização como template | ~65% | Export isolado, licença MIT, áudio CC0, acessibilidade base | Sem i18n, branding, ferramentas de dev, presets Windows/macOS |
| Gestão de produção | ~80% | Sprint 01, marco, registro de riscos, relatórios de polish | Risk register desatualizado (2026-12-05); sem git/tag |

### Evidências objetivas

- `tools/validate.sh`: 8 etapas, exit `0`, sem `ERROR`/`WARNING`.
- Suíte: runner 99 + áudio 89 + UI 35 + conteúdo 43 + settings/acessibilidade = **266+ checks**.
- Performance: 60 FPS @1080p, draw calls, triângulos, RAM/VRAM e carga dentro do orçamento aprovado.
- Export: `build/linux/HorrorTemplate.x86_64`, validado com `--release-smoke`.
- Clone limpo da tag `v1.0.0-rc.1`: `tools/validate.sh` e `tools/export_release.sh` verdes.
- `production/reports/polish-01-signoff.md`: **APROVADO**.

---

## 3. Lacunas identificadas

### L-01 — Reprodutibilidade e versionamento (crítica)
Não há repositório git, tag de baseline nem CI. A regressão depende de execução local
manual, e um clone limpo não é validado automaticamente.

**Pergunta:** o v1.0 será publicado em repositório remoto (GitHub/GitLab) ou continuará
apenas local? Se remoto, qual plataforma?

**Resolução:** S1-18 concluída — `git init` em `main`, workflow de CI e tag
`v1.0.0-rc.1`. Falta apenas configurar o remote e a proteção de branch.

### L-02 — Localização não scaffoldeada
Há 14 chamadas `tr()` em scripts, mas textos de `.tscn` (`ending_screen`,
`game_over_screen`, `hud`) seguem hardcoded em pt-BR. Não existe catálogo CSV/PO,
locale `en` nem configuração de traduções no `project.godot`.

**Pergunta:** o v1.0 precisa de `pt_BR` + `en`, ou localização fica para o v1.1?

**Resolução:** S1-11 se o template for distribuído a outros times; caso contrário, v1.1.

### L-03 — Identidade e materiais de adoção
Ícone e nome ainda são genéricos (`icon.svg` padrão, “Horror Template”). Falta um guia
“copiar → renomear → limpar demo → criar o primeiro setor”, que é o caminho real de
adoção do template.

**Pergunta:** qual identidade e nome o template deve ter? Há restrição de licença/marca?

**Resolução:** S1-16 + guia de derivação.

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

**Resolução:** S1-19 + brief de referência.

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

## 5. Plano para promover a v1.0

### Antes da tag `v1.0.0` (~1 dia)

| Ordem | Tarefa | Esforço | Critério de saída |
|---|---|---:|---|
| 1 | **S1-18** — git, CI e tag de baseline | 4–6 h | **Concluída:** commit inicial, tag `v1.0.0-rc.1` e workflow de gate + export |
| 2 | **S1-19** — ADR-0007 + notas/limites do v1.0 | 1–2 h | Decisão de UI registrada; escopo do template explícito |
| 3 | **S1-16** — branding + guia de derivação | 2–3 h | Nome/ícone próprios; passo a passo copiável |
| 4 | **Brief de referência** | ~1 h | 1 página com pilares, anti-pilares e momento assinatura |

### Pós-v1.0

| Tarefa | Prioridade | Observação |
|---|---|---|
| S1-11 — localização (CSV/PO, `pt_BR` + `en`) | Alta (se externo) | Inclui `tr()` nos `.tscn` |
| S1-12 — ferramentas de dev (overlay F3) | Média | Apenas builds de debug |
| Presets Windows/macOS + smoke tests | Média | Depende de plataformas-alvo |
| S1-17 — terceiro setor | Baixa/opcional | Não bloqueia o v1.0 |

---

## 6. Definição de pronto do v1.0

- [ ] Repositório git com commit inicial e tag `v1.0.0`.
- [x] Baseline `v1.0.0-rc.1` com CI de validação e export.
- [ ] CI remoto verde em ambiente limpo.
- [ ] ADR-0007 aceito e limitações do template documentadas.
- [ ] Guia de derivação e identidade mínima publicados.
- [ ] Risk register atualizado com status reais.
- [ ] `tools/validate.sh` e `tools/export_release.sh` verdes na tag.

---

## 7. Próxima ação recomendada

Fechar o baseline com **S1-18** (git + CI + tag `v1.0.0-rc.1`) — **concluído** —
e seguir para **S1-19**, **S1-16** e o brief de referência. Ao final, reexecutar o
gate e criar a tag `v1.0.0`.
