# Feature 02 — Guias de Uso e Checklist de Release (S1-09)

> **Data:** 2026-12-09
> **Responsável:** Writer + Producer (execução no agente principal)
> **Status:** Concluído

## 1. Objetivo

Reduzir a curva de adoção do template e fechar o processo de publicação com
documentação copiável, licença de código definida e créditos de assets
explícitos.

## 2. Entregas

| Artefato | Conteúdo |
|---|---|
| `docs/guides/como-criar-setor.md` | Cena 3D, camadas, orçamento de luzes, spawns, `SectorData`, registro no `LevelManager`, `SectorGate`, testes e erros comuns. |
| `docs/guides/itens-lore-endings.md` | `ItemDefinition`, `LoreEntry`, `PickupItem`, `DeathTrigger`, `EndingTrigger`, cadeia `required_lore_ids`/`ending_id`, ordem de disparo e testes. |
| `docs/guides/release-checklist.md` | Congelamento de escopo, licenças/créditos, gate, performance, conteúdo, export, validação da build empacotada, distribuição, limitações e sign-off. |
| `LICENSE` | MIT para o código do template. |
| `README.md` | Seção “Guias passo a passo”, seção “Licenciamento” e árvore de diretórios atualizada. |

## 3. Decisões

- **Licença do código:** MIT, escolhida pelo usuário. Permissiva, curta e
  compatível com uso comercial em jogos derivados.
- **Áudio:** mantido em CC0, conforme `assets/audio/CREDITS.md`; o README
  diferencia código (MIT), áudio placeholder (CC0) e assets substituídos.
- **Sem alteração de runtime:** S1-09 é documentação e licenciamento; nenhum
  script, cena ou teste funcional foi modificado.
- **Guias derivados do código real:** os exemplos usam os mesmos caminhos,
  campos e contratos de `SectorData`, `ItemDefinition`, `LoreEntry`,
  `ItemManager` e `GameManager`.

## 4. Conteúdo dos guias

### Criar setor

- Checklist de cena (`Node3D`, `StaticBody3D` na camada `world`, sem
  `change_scene`).
- Máximo de 3 luzes com sombra por setor.
- Exemplo completo de `sector_03_data.tres`.
- Registro via array `Sectors` do `LevelManager` e via
  `try_register_sector()` em testes.
- Gate com `target_sector_id`/`target_spawn_id`, highlight e retorno.

### Itens, lore e endings

- Fluxo `PickupItem → ItemManager → EventBus → GameManager`.
- Exemplo de `LoreEntry` com `required_lore_ids` e `ending_id`.
- Exemplo de `ItemDefinition` vinculando lore.
- Morte narrativa com `DeathTrigger` e ending físico com `EndingTrigger`.
- Explicação do ending automático por progressão e do caso de pausa do
  `LoreReader` (ending fica pendente e dispara no resume).

### Release

- Orçamento de performance aprovado (16,67 ms, ≤500 draw calls, ≤1M triângulos,
  ≤300 MB RAM, ≤512 MB VRAM, ≤1.000 ms de carga, ≤3 luzes com sombra).
- Export com `.tpz`, artefatos esperados e staging limpo.
- Execução do binário fora da pasta do projeto.
- Limitação conhecida do `--quit-after` com driver real e mix que exige escuta.
- Tabela de sign-off por área.

## 5. Validação

| Verificação | Resultado |
|---|---|
| `tools/validate.sh` | OK — 7 etapas, sem `ERROR`/`WARNING` |
| Links do README | Guias e `LICENSE` existem nos caminhos citados |
| Exemplos `.tres` | Carregados em runtime headless e validados (`is_valid()`, campos e vínculo de lore) |
| Gate de performance | Sem alteração de runtime; última medição segue válida |

## 6. Arquivos

**Novos:**
- `docs/guides/como-criar-setor.md`
- `docs/guides/itens-lore-endings.md`
- `docs/guides/release-checklist.md`
- `LICENSE`
- `production/reports/feature-02-guides.md` (este arquivo)

**Alterados:**
- `README.md` (guias, licenciamento, árvore de diretórios e pendências)
- `production/sprints/sprint-01.md` (S1-09 concluída)

## 7. Pendências registradas

- CI remoto ainda não existe; o gate é local (`tools/validate.sh`).
- Apenas Linux/X11 configurado no export.
- Localização e acessibilidade seguem no backlog (S1-10/S1-11). **Atualização:**
  acessibilidade base concluída no S1-10; localização segue no S1-11.
- O copyright do `LICENSE` usa “Horror Template contributors”; jogos derivados
  devem substituir pelo titular real.
