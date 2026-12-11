# ADR-0009: Arquitetura de localização

## Status
Aceito

## Date
2026-12-11

## Context

### Problem Statement

O template v1.0 foi publicado com a interface e o conteúdo de demonstração
escritos diretamente em português do Brasil. Não existia catálogo de strings,
locale alternativo, configuração de `TranslationServer` nem caminho documentado
para um time derivado traduzir o jogo. Isso bloqueava a distribuição do template
para equipes fora do Brasil e deixava o pipeline de i18n como dívida técnica.

### Constraints

- Godot 4.7.2, sem dependência externa nem plugin de tradução.
- `pt_BR` continua sendo o idioma-fonte e o fallback para não mudar o
  comportamento padrão do template.
- O gate `tools/validate.sh` não pode emitir `ERROR`/`WARNING`.
- O locale do ambiente headless pode ser `en_US`; os testes precisam fixar o
  idioma para serem determinísticos.
- O export Linux precisa carregar as traduções sem o editor.
- A localização não pode alterar gameplay, orçamento de 60 FPS nem o pipeline de
  export além do necessário.

### Requirements

- Inglês, português do Brasil e espanhol na mesma release.
- Chaves estáveis para UI, prompts, placas 3D, itens, lore, setores e labels de
  gamepad.
- Fallback previsível para qualquer locale do sistema.
- Troca de idioma em runtime, com persistência em `user://settings.cfg`.
- Cobertura automatizada de chaves e paridade de marcadores de formatação.
- Pipeline documentado para adicionar novos idiomas e novas strings.

## Decision

### 1. Formato: CSV no repositório, binário importado versionado

`translations/strings.csv` é a fonte da verdade. A primeira coluna é `keys` e as
demais são os locales:

```csv
keys,pt_BR,en,es
MENU_NEW_GAME,Novo Jogo,New Game,Nuevo Juego
```

O importador `csv_translation` do Godot gera
`translations/strings.<locale>.translation` e `strings.csv.import`. Os binários
`.translation` **são versionados**: o job de export não abre o editor e precisa
deles prontos no checkout. O `.import` também é versionado para manter o UID e
as opções de import estáveis.

Vantagens do CSV:

- Uma única planilha revisável por tradutores, sem ferramenta proprietária.
- `keys` em ASCII, estáveis e independentes do texto exibido.
- Fácil de validar em script (cobertura, colunas vazias, marcadores).

### 2. Idioma-fonte e fallback

- Idioma-fonte: `pt_BR`.
- `internationalization/locale/fallback="pt_BR"` em `project.godot`.
- Locales carregados: `pt_BR`, `en`, `es`.
- Qualquer locale não suportado resolve para `pt_BR` no `TranslationServer`.

`SettingsManager` traduz o locale do sistema para a variante suportada mais
próxima (`pt* → pt_BR`, `es* → es`, `en* → en`; demais → `pt_BR`).

### 3. Chaves em cenas e conteúdo; `tr()` na saída

- Cenas (`.tscn`) guardam a **chave** em `text` e `interaction_prompt`, não o
  texto traduzido. O `Label`/`Button`/`Label3D` do Godot resolve a chave
  automaticamente no desenho (`auto_translate_mode` herdado, padrão `ALWAYS`).
- Recursos player-facing (`ItemDefinition.display_name/description`,
  `LoreEntry.title/body`, `SectorData.display_name`,
  `CharacterDefinition.display_name/description`) também guardam chaves.
- Scripts que montam texto em runtime chamam `tr()` explicitamente
  (HUD, leitor de lore, telas de morte/ending, opções e labels de gamepad).

Regra prática: **o dado guarda a chave; quem exibe traduz**. Assim o mesmo
recurso pode ser traduzido sem duplicar `.tres` por idioma.

### 4. Troca de idioma em runtime

`SettingsManager` ganha:

- `language` (código do locale; vazio = automático).
- `DEFAULT_LANGUAGE := "pt_BR"` e `SUPPORTED_LANGUAGES := ["pt_BR", "en", "es"]`.
- `set_language(code)` — valida, aplica no `TranslationServer`, emite `changed`.
- `get_supported_languages()`.
- Persistência em `[ui] language` de `user://settings.cfg`.
- Reset de preferências volta para `pt_BR`.

O seletor **Idioma** fica no topo da aba **Acessibilidade** de
`options_menu.tscn` com as opções
“Automático (sistema)”, “Português (Brasil)”, “English” e “Español”. Ao trocar:

1. `SettingsManager.set_language()` aplica o locale e emite `changed`.
2. O painel reconstrói abas, seletor e linhas criadas por código (`tr()`).
3. HUD e leitor de lore escutam `changed` e reaplicam textos dinâmicos.
4. Labels estáticos de cena são redesenhados pelo próprio Godot.

### 5. Cobertura de conteúdo

A planilha cobre:

- Menus, pausa, game over, ending e opções.
- HUD, prompts de interação, painel de status e dicas de controle.
- Placas 3D (`SAÍDA`, `NÃO PISE`).
- Itens, lore, nomes e descrições de setores e personagem padrão.
- Rótulos de ações e botões de gamepad.

Nomes próprios de arquivos, IDs (`item_a`, `sector_01`) e chaves permanecem em
ASCII e **não** são traduzidos.

### 6. Validação

`tests/localization_smoke.gd` (adicionado ao gate) verifica:

- As três traduções carregam e batem com o CSV versionado.
- Toda chave tem texto não vazio nos três idiomas.
- Marcadores de formatação (`%s`, `%d`, `%.1f`) são idênticos entre locales.
- `TranslationServer` troca de locale e cai no fallback `pt_BR`.
- Todo `text`/`interaction_prompt` de `.tscn` é uma chave existente.
- Todo campo player-facing de `.tres` é uma chave existente.
- Uma cena real resolve a chave via `atr()`.

Os testes existentes fixam/restauram o locale para não depender da máquina.

## Alternatives

### Alternative 1: Uma cena/recurso por idioma

- **Pros:** zero `tr()` em runtime.
- **Cons:** duplica cenas, recursos e lógica; qualquer ajuste de layout precisa
  ser repetido por idioma.
- **Rejection Reason:** inviável de manter e contrário ao modelo de dados único.

### Alternative 2: Dicionário GDScript por idioma

- **Pros:** simples de começar, sem importador.
- **Cons:** não integra com `TranslationServer`, não tem fallback automático,
  não funciona com `atr()` de controles e exige código próprio de troca.
- **Rejection Reason:** reinventa o sistema nativo do Godot.

### Alternative 3: `.po`/gettext

- **Pros:** formato maduro para tradutores e ferramentas de CAT.
- **Cons:** mais arquivos, fluxo de import menos direto para um template pequeno;
  o CSV já cobre o escopo e é nativamente importado.
- **Rejection Reason:** custo de processo maior sem ganho proporcional no v1.0.

### Alternative 4: Detectar o idioma do sistema como padrão

- **Pros:** experiência localizada sem configuração.
- **Cons:** tornaria testes e comportamento padrão dependentes da máquina; o
  template deixaria de abrir em português por padrão.
- **Rejection Reason:** `pt_BR` fixo preserva o comportamento do v1.0; o modo
  automático fica explícito no seletor.

## Consequences

### Positive

- Template distribuível para times em inglês, português e espanhol.
- Chaves estáveis permitem revisão de texto sem tocar em cenas/recursos.
- Fallback determinístico e troca de idioma em runtime.
- Cobertura automatizada evita chave órfã, tradução vazia e `%s` divergente.
- Pipeline CSV cabe no export sem ferramenta extra.

### Negative / Trade-offs

- Cenas e recursos ficam menos legíveis (`MENU_NEW_GAME` em vez do texto final).
- Os binários `.translation` precisam ser regerados e versionados quando o CSV
  muda; esquecer o reimport gera divergência detectada pelo teste.
- Textos em `pt_BR` no CSV são a fonte; mudanças de copy exigem editar a planilha.
- Tradução de qualidade ainda depende de revisão humana; o teste garante
  cobertura, não fluência.

### Follow-ups

- Novos idiomas entram como nova coluna no CSV, novo `.translation` versionado e
  novo item no seletor + `SUPPORTED_LANGUAGES`.
- Novas strings devem nascer como chave no CSV e ser referenciadas por cena,
  recurso ou `tr()`.
- O guia `docs/guides/localizacao.md` documenta o fluxo de edição e reimport.
- Textos com plural/gênero complexos podem exigir revisão do formato no futuro;
  o v1.0 cobre apenas interpolação simples.

## Relations

- **ADR-0003:** `SettingsManager` é o dono das preferências; o idioma é mais uma
  preferência persistida, não um novo autoload.
- **ADR-0007 / ADR-0008:** o seletor entra no painel de opções reutilizado no
  menu e na pausa; a troca de idioma emite `changed` como as demais preferências.
- **ADR-0006:** itens e lore guardam chaves nos mesmos campos player-facing.
- **S1-11:** implementação desta decisão; `tests/localization_smoke.gd` no gate.
