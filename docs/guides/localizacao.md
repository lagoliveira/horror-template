# Guia de localização

Como adicionar, revisar e validar textos traduzidos no template. A decisão de
arquitetura está no
[ADR-0009](../architecture/adr-0009-arquitetura-de-localizacao.md).

## Visão geral

```
translations/
├── strings.csv                 # Fonte da verdade (pt_BR, en, es)
├── strings.csv.import          # Preserva UID/opções do importador
├── strings.en.translation      # Gerado pelo Godot (versionar)
├── strings.es.translation      # Gerado pelo Godot (versionar)
└── strings.pt_BR.translation   # Gerado pelo Godot (versionar)
```

- `pt_BR` é o idioma-fonte e o fallback do projeto.
- Cenas e recursos guardam **chaves**; a tradução acontece na exibição.
- `SettingsManager` persiste o idioma em `user://settings.cfg` e aplica em
  runtime pelo seletor **Idioma** das opções.

## Regras de chave e texto

- Chaves em `UPPER_SNAKE_CASE`, ASCII, estáveis para sempre que possível.
- Prefixos por área: `MENU_`, `PAUSE_`, `HUD_`, `LORE_`, `OPTIONS_`, `ACTION_`,
  `ITEM_`, `SECTOR_`, `PROMPT_`, `SIGN_`, `GAMEPAD_`.
- Não traduza IDs de recurso (`item_a`, `sector_01`) nem nomes de nó.
- Preserve os marcadores de formatação (`%s`, `%d`, `%.1f`) em todas as colunas.
- Quebras de linha dentro de uma célula são reais (o CSV as aceita entre
  aspas); o teste confere que os textos chegam intactos.

## Adicionar uma string

1. Abra `translations/strings.csv`.
2. Adicione uma linha com a chave e os textos nos três idiomas:

```csv
keys,pt_BR,en,es
MENU_NEW_GAME,Novo Jogo,New Game,Nuevo Juego
HUD_DOOR_LOCKED,A porta está trancada.,The door is locked.,La puerta está cerrada.
```

3. Reimporte e regere os binários:

```bash
GODOT_BIN=/caminho/para/godot tools/validate.sh
```

O primeiro passo do gate (`--editor --quit`) reimporta o CSV e atualiza os
`.translation`. Alternativamente, abra o editor e salve o projeto.

4. Use a chave:

- **Cena:** `text = "HUD_DOOR_LOCKED"` em `Label`, `Button` ou `Label3D`.
- **Recurso:** `display_name = "ITEM_ACCESS_CARD"`, `title = "LORE_A_TITLE"`.
- **Script dinâmico:** `label.text = tr("HUD_DOOR_LOCKED")` ou com formatação:
  `tr("HUD_ITEMS") % [coletados, total]`.

5. Rode o gate e confirme que `localization_smoke` passou.

## Adicionar um idioma

Exemplo para francês (`fr`):

1. Adicione a coluna `fr` ao CSV (todas as linhas precisam de valor).
2. Reimporte para gerar `translations/strings.fr.translation`.
3. Em `scripts/autoload/settings_manager.gd`, adicione `"fr"` a
   `SUPPORTED_LANGUAGES`.
4. Em `scripts/ui/options_menu.gd`, adicione o código em `LANGUAGE_CODES` e a
   chave do rótulo em `LANGUAGE_KEYS`; crie `LANGUAGE_FR` no CSV.
5. Em `project.godot`, adicione o caminho do `.translation` em
   `internationalization/locale/translations`.
6. Em `tests/localization_smoke.gd`, adicione `"fr"` à constante `LOCALES`.
7. Rode `tools/validate.sh`, versione o `.translation` e o CSV.

## Onde cada texto é aplicado

| Origem | Como traduz | Quando atualiza |
|---|---|---|
| `text` de cena (`Label`, `Button`, `Label3D`) | Auto-tradução do Godot (`atr`) | Ao trocar o locale |
| `interaction_prompt` de cena | `tr()` na HUD | Ao trocar o locale |
| `ItemDefinition`, `LoreEntry`, `SectorData`, `CharacterDefinition` | `tr()` em quem exibe | Ao trocar o locale |
| Linhas montadas por código nas opções | `tr()` + reconstrução | Ao trocar o locale |
| Labels de gamepad (`SettingsManager`) | `tr()` no getter | Ao trocar o locale |
| HUD e leitor de lore | `tr()` em `SettingsManager.changed` | Ao trocar o locale |

## Validar

```bash
# Gate completo (inclui localization_smoke)
tools/validate.sh

# Só a localização
GODOT_BIN=/caminho/para/godot \
  godot --headless --path . --script res://tests/localization_smoke.gd
```

O teste falha se:

- uma tradução não carregar;
- uma chave estiver vazia em qualquer idioma;
- o binário `.translation` divergir do CSV (esqueceu de reimportar);
- os marcadores `%s`/`%d` forem diferentes entre locales;
- uma cena ou recurso guardar texto hardcoded em vez de chave;
- o fallback para `pt_BR` não funcionar.

## Checklist de revisão de tradução

- [ ] Texto cabe no layout em 1080p e 720p (atalhos longos quebram linha).
- [ ] Termos de UI são consistentes com o restante do jogo.
- [ ] Nomes próprios, marcas e placeholders foram preservados.
- [ ] Acentuação e pontuação estão corretas para o locale.
- [ ] `localization_smoke` e `tools/validate.sh` passam sem `ERROR`/`WARNING`.

## Limitações conhecidas

- O formato atual cobre interpolação simples; plural e gênero complexos exigem
  evolução do pipeline (múltiplas chaves ou revisão do formato).
- A qualidade da tradução depende de revisão humana; o teste garante cobertura e
  consistência, não fluência.
- Não há seletor de idioma fora do painel de opções; o padrão é `pt_BR`.
