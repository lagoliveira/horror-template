# Como derivar um projeto a partir do template

Este guia percorre o caminho de **copiar o template e transformá-lo no seu jogo**:
renomear, remover a demo, trocar o protagonista e o conteúdo, validar e exportar.
Siga na ordem; cada etapa assume a anterior concluída.

> O template é uma base de **exploração de horror sem combate**. A demo existe
> para provar o loop e os sistemas, não para ser o seu jogo.

## 1. Copie e versione

1. Copie a pasta do template (ou use “Use this template” no repositório) para o
   diretório do seu projeto.
2. Inicialize um repositório próprio:

```bash
git init -b main
git add -A
git commit -m "Base inicial do jogo"
```

3. Instale o Godot **4.7.2** e confirme o gate antes de mudar qualquer coisa:

```bash
GODOT_BIN=/caminho/para/godot tools/validate.sh
```

O gate precisa passar no template intacto. Se falhar antes das suas mudanças,
corrija o ambiente (templates de export, dependências) primeiro.

## 2. Renomeie a identidade

Em `project.godot`, ajuste:

```ini
[application]
config/name="Nome do Seu Jogo"
config/description="Descrição curta do seu jogo."
config/version="0.1.0"
config/icon="res://icon.svg"
```

- Substitua `icon.svg` e `assets/branding/boot_splash.svg` pela sua marca.
- Atualize o título do `README.md` e o aviso de licença em `LICENSE`.
- Se o nome do executável mudar, ajuste `export_path` em `export_presets.cfg` e
  o `OUTPUT` em `tools/export_release.sh` (ou use `OUTPUT_DIR`/`PRESET_NAME`).

## 3. Remova o conteúdo de demonstração

Apague ou substitua, nesta ordem:

| Conteúdo | Arquivos |
|---|---|
| Setores | `scenes/levels/sector_01.tscn`, `sector_02.tscn` e `resources/levels/sector_0*_data.tres` |
| Itens | `resources/items/item_a.tres`, `item_b.tres` e instâncias em `scenes/levels/` |
| Lore | `resources/lore/lore_a.tres`, `lore_b.tres` |
| Gatilhos | nós `PickupItem`, `SectorGate`, `DeathTrigger`, `EndingTrigger` nas cenas de setor |
| Textos de exemplo | `display_name` dos `SectorData`, nomes de itens/lore e endings |

Depois de remover, registre seus setores no `LevelManager` em
`scenes/main/game.tscn`:

```gdscript
sectors = Array[Resource]([ExtResource("seu_sector_data")])
```

E ajuste o setor inicial em `scripts/main/game.gd`:

```gdscript
const INITIAL_SECTOR: StringName = &"seu_setor"
```

> Não deixe recursos órfãos apontando para cenas apagadas. O gate e o import do
> editor acusam referências quebradas.

## 4. Troque o protagonista

1. Edite `resources/character/player_definition.tres` com o `CharacterDefinition`
   do seu protagonista.
2. Ajuste `resources/character/movement_data.gd`/valores de movimento se o tom
   do jogo pedir outro ritmo.
3. Ajuste a câmera em `scenes/player/player.tscn` (FOV base, altura, bob).
4. Se o seu jogo tiver outro conjunto de ações, revise `project.godot` e o
   remapeamento em `SettingsManager` (teclado e gamepad).

## 5. Troque áudio e mix

- Substitua os WAVs em `assets/audio/` mantendo os nomes usados pelo
  `SoundManager`, ou registre novos streams no dicionário.
- Ajuste volumes-base em `default_bus_layout.tres` (`Music`, `SFX`, `UI`,
  `Ambience`).
- Atualize `assets/audio/CREDITS.md` com a licença real dos novos assets.
- Rode `tools/validate.sh`; o smoke de áudio confere streams, loops e buses.

## 6. Ajuste UI e acessibilidade

- Textos de UI e conteúdo vivem em `translations/strings.csv` (chaves em
  `pt_BR`/`en`/`es`). Para o jogo derivado, edite o CSV, reimporte e siga
  [`localizacao.md`](localizacao.md). Evite voltar a hardcodar texto em cenas ou
  recursos.
- O painel de opções é compartilhado entre menu e pausa; mantenha a estrutura de
  abas, o seletor **Idioma** e o botão “Restaurar padrões”.
- Preserve a escala de texto, o remapeamento e as legendas: são requisitos de
  acessibilidade do template.

## 7. Valide e exporte

```bash
tools/validate.sh
tools/perf_check.sh --headless
tools/export_release.sh
```

- O gate precisa terminar com exit `0` e sem `ERROR`/`WARNING`.
- Meça a performance depois de trocar arte/luzes; o orçamento é 60 FPS @1080p.
- O export Linux só inclui o jogo: `addons/godot_ai`, `tests/`, `tools/` e
  `build/` ficam fora do staging.

## 8. Checklist de derivação

- [ ] `config/name`, `config/description`, `config/version` e ícone atualizados.
- [ ] Conteúdo de demonstração removido/substituído.
- [ ] Setor inicial e setores registrados no `LevelManager`.
- [ ] Protagonista e movimento ajustados.
- [ ] Áudio e créditos atualizados.
- [ ] Gate verde e performance dentro do orçamento.
- [ ] Export validado com `--release-smoke`.
- [ ] Licença e créditos do jogo derivado definidos.
