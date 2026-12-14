# Horror Template

Template de projeto para **horror atmosférico em primeira pessoa** no **Godot 4.8**, com arquitetura baseada em componentes e máquina de estados hierárquica (LimboAI).

> **Este é um template de desenvolvimento, não um jogo finalizado.** A demo usa
> graybox e áudio placeholder CC0. A arquitetura, a UI, a acessibilidade, a
> localização, os testes e o pipeline de export estão implementados e validados;
> o conteúdo é seu para substituir.

**Idiomas:** [English](README.md) · Português (BR) · [Español](README.es.md)

---

## O que vem no pacote

- **Personagem por componentes**: câmera, movimento, interação, itens, lanterna, áudio e input isolados.
- **HSM determinística** (LimboAI 1.8.1) conduzida pelo `CharacterBase`.
- **Autoloads**: `EventBus`, `ItemManager`, `GameManager`, `SoundManager`, `SettingsManager`.
- **Resources de dados**: `CharacterDefinition`, `MovementData`, `SectorData`, `ItemDefinition`, `LoreEntry`.
- **Gatilhos de ambiente**: `DeathTrigger`, `EndingTrigger`, `SectorGate`, `PickupItem`.
- **Fluxo de UI completo**: menu, HUD, pausa, leitor de lore, game over e endings.
- **Setores** com `LevelManager`, carregamento assíncrono e spawns.
- **Acessibilidade**: escala de texto 100–150%, remapeamento de teclado/gamepad, redução de movimento, legendas de lore, legendas de sons não verbais e vibração opcional.
- **Localização**: `pt_BR` (fonte/fallback), `en` e `es` em `translations/strings.csv`, com troca em runtime.
- **Demo de dois setores**: 2 itens, 2 entradas de lore, gate, morte e ending.
- **Suíte headless** e gate `tools/validate.sh` (falha em qualquer `ERROR`/`WARNING`).
- **Pipeline de export Linux/X11** com staging limpo que remove ferramentas de dev.

## Requisitos

- **Godot 4.8-stable** (Forward+, Jolt Physics).
- **Linux, Windows ou macOS** para abrir e rodar o projeto.
- O GDExtension **LimboAI 1.8.1** já está em `addons/limboai`.
- Só o preset de export **Linux/X11** vem configurado. Exportar para Windows/macOS exige criar o preset e instalar os templates do Godot.

## Começando

1. Baixe e extraia o zip.
2. No Godot 4.8, escolha **Import**, selecione `project.godot` e clique em **Import & Edit**.
3. Pressione **F5** (ou o botão Play).

A primeira abertura importa os assets e pode demorar um pouco. Se o projeto pedir
uma cena principal, use `res://scenes/ui/main_menu.tscn`.

## Controles

| Ação | Teclado / Mouse | Gamepad |
|---|---|---|
| Mover | `W` `A` `S` `D` | Stick esquerdo |
| Olhar | Mouse | Stick direito |
| Correr | `Shift` | Gatilho direito |
| Interagir | `E` | `X` / Quadrado |
| Lanterna | `F` | `Y` / Triângulo |
| Status | `T` | `B` / Círculo |
| Zoom | Botão direito | Botão direito superior |
| Pausa | `Esc` | `Start` |

Todas as ações principais podem ser remapeadas em **Opções → Controles**. `E` e
o botão de interação do gamepad também confirmam o controle focado nos menus.

## Estrutura do projeto

```
project.godot
export_presets.cfg          # preset Linux/X11
addons/limboai/             # HSM e behavior trees (MIT)
assets/                     # Arte placeholder e áudio CC0
docs/                       # Guias e ADRs
resources/                  # Dados de personagem, item, lore e setor
scenes/                     # Player, setores, jogo e UI
scripts/                    # Componentes, autoloads, UI e ambiente
tests/                      # Runner headless e smoke tests
tools/                      # Validação, export, performance e geradores de áudio
```

O guia completo de desenvolvimento está em
[`README-completo.pt-BR.md`](README-completo.pt-BR.md).

## Validação

```bash
# Gate completo: importação, boot, runner e smoke tests (falha em ERROR/WARNING)
GODOT_BIN=/caminho/para/godot tools/validate.sh
```

## Exportação

```bash
GODOT_BIN=/caminho/para/godot tools/export_release.sh
```

O script monta um staging limpo, remove o addon de desenvolvimento e valida o
binário exportado. Saída em `build/linux/`.

Para Windows ou macOS, adicione o preset em **Projeto → Exportar**, instale os
templates do Godot 4.8 e exporte normalmente. O projeto roda nos três sistemas;
apenas a lista de presets vem só com Linux por padrão.

## Localização

`translations/strings.csv` é a fonte da verdade. As colunas são os locales; todo
`text` e prompt de interação nas cenas usa uma chave. Para adicionar idioma ou
editar texto, siga `docs/guides/localizacao.md` e reimporte os recursos de
tradução.

## Acessibilidade

- Escala de texto de 100% a 150%, persistida em `user://settings.cfg`.
- Remapeamento de teclado e gamepad das ações principais.
- Redução de movimento desliga bob e shake da câmera.
- Legendas de narração de lore e legendas de sons não verbais são opções separadas.
- Vibração opcional; sem controle conectado, não faz nada.

## Licença e créditos

- **Código:** MIT — veja [`LICENSE`](LICENSE).
- **Áudio placeholder:** CC0 1.0 — veja [`assets/audio/CREDITS.md`](assets/audio/CREDITS.md).
- **LimboAI:** MIT — veja [`addons/limboai/LICENSE.md`](addons/limboai/LICENSE.md).
- **Godot Engine:** MIT.

Substitua os placeholders pelos seus assets e mantenha os avisos de terceiros ao
distribuir um jogo derivado.

## Limitações conhecidas

- Arte graybox, áudio CC0 sintetizado e narrativa de demonstração; não é conteúdo final.
- Sem combate, inimigos, HP, dano ou respawn por design.
- Apenas o preset de export Linux/X11 está configurado.
- O momento assinatura e os setores da demo são conteúdo de exemplo, para
  substituir ou remover ao derivar seu projeto.

## Feedback

Use os comentários da página na itch.io ou o issue tracker do repositório. Relatos
com versão do Godot, sistema e saída de `tools/validate.sh` ajudam mais.
