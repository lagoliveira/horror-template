# Feature 03 — Recursos Órfãos e Campos Reservados (S1-14)

> **Data:** 2026-12-09
> **Responsável:** Godot Specialist + Game Designer (execução no agente principal)
> **Status:** Concluído

## 1. Objetivo

Eliminar contrato morto do template: decidir o destino de `CharacterStats`,
`StaminaData` e `ItemDefinition.effects`, além de outros campos declarados como
reservados sem consumidor. S1-14 exige que nenhum campo reservado permaneça sem
justificativa.

## 2. Decisão

**Remover** os recursos e campos sem consumidor, em vez de mantê-los como
promessa de extensão. O template é de horror atmosférico sem combate, HP, dano,
corrida ou respiração; manter os campos:

- não altera nenhum comportamento;
- mente sobre a API disponível (o README chegou a apontar consumidores
  inexistentes);
- obriga jogos derivados a herdar dados ambíguos em saves e no inspetor.

Um jogo derivado que precise desses sistemas deve criar os próprios recursos e
conectá-los a um consumidor real antes de adicioná-los ao personagem.

### Removido

| Item | Motivo |
|---|---|
| `resources/character/character_stats.gd` (`CharacterStats`) | Sem combate/HP/dano no escopo. |
| `resources/character/stamina_data.gd` (`StaminaData`) | Sem corrida/respiração no escopo. |
| `CharacterDefinition.stats` | Referenciava `CharacterStats`. |
| `CharacterDefinition.stamina` | Referenciava `StaminaData`. |
| `CharacterDefinition.input_profile` | Nenhum consumidor; o `InputComponent` usa o `InputMap` direto. |
| `CharacterDefinition.camera_mode` | Nenhum consumidor; o escopo é primeira pessoa fixa. |
| `ItemDefinition.effects` | Array reservado sem sistema de efeitos. |

### Mantido

- `CharacterDefinition.movement` — consumido por `MovementComponent`.
- `CharacterDefinition.physics_layers` — consumido por `CharacterBase`.
- `CharacterDefinition.display_name`/`description` — metadados descritivos.
- `ItemDefinition.icon` e `LoreEntry.audio` — dados opcionais de conteúdo para UI
  e narração; não são contrato de gameplay e não bloqueiam o escopo atual.

## 3. Alterações

- `resources/character/character_definition.gd`: removidos `stats`, `stamina`,
  `input_profile` e `camera_mode`; `movement` permanece no grupo “Dados”.
- `scripts/items/item_definition.gd`: removido `effects`.
- `resources/character/character_stats.gd` e `stamina_data.gd` (e `.uid`)
  apagados.
- `tests/runner.gd`: novo caso `unit/conhecimento de recursos`, que inspeciona
  `get_property_list()` e falha se os campos órfãos voltarem.
- ADR-0002: removida a referência a `input_profile` na justificativa da
  alternativa rejeitada.
- ADR-0004: consequência e plano de migração atualizados; nota de atualização
  S1-14 adicionada.
- ADR-0006: `effects` removido do exemplo de `ItemDefinition`; nota de
  atualização S1-14 adicionada.
- `README.md`: árvore de recursos, tabela do `CharacterDefinition`, hierarquia de
  classes e lista de resources atualizadas.
- `docs/guides/itens-lore-endings.md`: menção a `effects` substituída pela
  orientação de criar um sistema próprio.
- `production/sprints/sprint-01.md`: S1-14 registrada como concluída.

## 4. Validação

| Verificação | Resultado |
|---|---|
| `tools/validate.sh` | OK — 7 etapas, sem `ERROR`/`WARNING` |
| `tests/runner.gd` | 107 passaram, 0 falharam (+8 verificações) |
| `tests/content_smoke.gd` | OK — itens/lore/endings sem regressão |
| `tools/export_release.sh` | OK — binário reexportado e smoke aprovado |
| Busca por referências | Nenhum script/cena/recurso usa os campos removidos |

## 5. Impacto e migração

- **Jogos derivados:** se algum `.tres` local definir `stats`, `stamina`,
  `input_profile`, `camera_mode` ou `effects`, o Godot ignora a propriedade
  desconhecida ao carregar (com aviso no editor). O projeto base não tinha
  nenhum `.tres` usando esses campos.
- **Saves:** nenhum save do template serializa `CharacterDefinition` ou
  `ItemDefinition`; não há migração necessária.
- **Compatibilidade:** mudança de API do template, registrada como parte do
  S1-14; não há releases públicos anteriores.

## 6. Pendências

- `LoreEntry.audio` continua sem consumidor no `LoreReader`; é conteúdo opcional
  e deve ser conectado no S1-10 (legendas/narração) ou removido se o escopo não
  incluir voz. **Resolvido no S1-10:** o `LoreReader` toca a narração no bus
  `UI` e usa as legendas para controlar a transcrição.
