# Publicação na itch.io — checklist operacional

> **Escopo:** distribuir o **template-fonte** (não um jogo exportado) como build
> de validação fechada. O pacote abre no Godot 4.8 em Linux, Windows ou macOS.
> **Página:** o texto público fica em [`ITCH_PAGE.md`](ITCH_PAGE.md), em inglês
> principal com pt-BR e espanhol.
> **Idioma dos READMEs do zip:** `README.md` (EN), `README.pt-BR.md`,
> `README.es.md`; o guia completo interno segue em
> `README-completo.pt-BR.md`.

## 1. Gerar o pacote

```bash
tools/package_template.sh
```

Saídas:

- `build/dist/HorrorTemplate-1.0.0-source.zip` (~33 MB);
- `build/dist/HorrorTemplate-1.0.0-source.zip.sha256`;
- `build/logs/package_clean_test.log`.

O script já faz o staging limpo (sem `.git`, `.godot`, `build/`, `production/`,
`addons/godot_ai`), remove o autoload MCP, sobrepõe os READMEs públicos e roda
`tools/validate.sh` no zip extraído em diretório limpo. **Não pule essa etapa.**

Para conferir o checksum:

```bash
cd build/dist && sha256sum -c HorrorTemplate-1.0.0-source.zip.sha256
```

## 2. Criar o projeto na itch.io

- **Tipo:** Tool / Game development (não “Game”).
- **Título:** `Horror Template — Godot 4.8 First-Person Horror Starter`.
- **Classificação:** gratuito ou “pay what you want”; sem preço fixo na validação.
- **Tags sugeridas:** `godot`, `godot-engine`, `template`, `horror`, `first-person`, `game-development`.
- **Plataformas:** marcar **Windows, Linux e macOS** (o projeto-fonte abre nos
  três), mesmo que o preset de export incluso seja só Linux/X11.
- **Visibilidade inicial:** **Restricted / unlisted** (link oculto) ou protegido
  por senha. Não publicar como página pública antes do feedback dos testers.

## 3. Upload

- Envie `HorrorTemplate-1.0.0-source.zip` como **download**; desmarque “This file
  will be played in the browser”.
- Preencha o campo de versão com `1.0.0` e o changelog com uma linha: “Initial
  source template release; Godot 4.8; demo content is placeholder.”
- Cole a descrição de `distribution/ITCH_PAGE.md` (a seção inglesa primeiro;
  pt-BR e espanhol já vêm abaixo).
- Inclua 3–5 screenshots reais do build (menu, exploração, leitor de lore,
  opções de acessibilidade). Ainda não há screenshots versionadas; capture do
  jogo em execução.

## 4. Teste antes de liberar

1. Baixe o zip da própria página da itch (testa o arquivo publicado, não o
   local).
2. Extraia em uma pasta limpa e abra `project.godot` no Godot 4.8.
3. Rode `F5` e percorra: menu → novo jogo → coletar os dois itens → ler o lore →
   ver o momento assinatura → ending.
4. Abra **Opções** e confira áudio, controles e acessibilidade (escala de texto,
   legendas, vibração).
5. Rode `GODOT_BIN=/caminho/para/godot tools/validate.sh` no projeto extraído.
6. Confira o SHA-256 baixado contra o `.sha256` gerado.

## 5. Feedback dos testers

- A validação é feita por **devs/jogadores da itch.io**; não há playtest interno
  de 5–8 pessoas como gate desta entrega.
- Peça, no comentário fixado ou formulário: versão do Godot, sistema, o que
  abriu/falhou e a saída de `tools/validate.sh`.
- O que observar no momento assinatura: percebeu a mudança de costas? virou antes
  do ending? a porta/luz foram lidas? o áudio sumiu em notebook/TV?
- A escuta em notebook/TV sem sub foi **confirmada pelo responsável** em
  2026-12-14; registre qualquer novo achado no relatório de escuta.

## 6. Só depois do feedback

- Corrigir blockers, atualizar `config/version` e regenerar o pacote.
- Promover a página para pública quando o fluxo estiver estável.
- Publicar uma build exportada (Linux e, se houver demanda, Windows/macOS) só
  quando houver presets e templates configurados para cada plataforma.
