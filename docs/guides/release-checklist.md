# Checklist de release

Checklist para publicar um jogo derivado deste template (ou uma nova versão do
próprio template). Siga na ordem: cada bloco depende do anterior.

> Comandos assumem a raiz do projeto. O gate oficial é `tools/validate.sh`; o
> job de performance é `tools/perf_check.sh`; o empacotamento é
> `tools/export_release.sh`.

## 1. Congelamento de escopo

- [ ] Escopo da versão fechado; nenhuma feature nova entra depois deste ponto.
- [ ] Bugs conhecidos triados: bloqueadores corrigidos, o restante documentado.
- [ ] Conteúdo placeholder substituído (arte, áudio, lore, nomes).
- [ ] `config/name`, `config/version` e `config/description` em `project.godot`
      refletem a versão que será publicada.

## 2. Licenças e créditos

- [ ] `LICENSE` na raiz define a licença do **código** do projeto derivado.
- [ ] Créditos de assets atualizados; o áudio placeholder é CC0
      (`assets/audio/CREDITS.md`), mas assets substituídos precisam da licença
      deles registrada.
- [ ] Nenhum asset de terceiros sem permissão de redistribuição.
- [ ] Avisos de licença de dependências incluídos (Godot, LimboAI).
- [ ] Nome, marca e ícone não violam direitos de terceiros.

## 3. Gate de qualidade

```bash
tools/validate.sh
```

Critérios de aprovação:

- [ ] Exit code `0`.
- [ ] Nenhum `ERROR` ou `WARNING` no log.
- [ ] `editor_import`, `boot`, `runner`, `audio_smoke`, `settings_smoke`,
      `localization_smoke`, `accessibility_smoke`, `ui_smoke` e `content_smoke`
      verdes.
- [ ] Contagem do runner igual ou maior que a da versão anterior (sem testes
      removidos silenciosamente).
- [ ] Localização manual: trocar entre Português/English/Español no painel,
      confirmar menus/HUD/lore/opções traduzidos e persistência após reiniciar.
- [ ] Acessibilidade manual: texto a 150% em 720p sem cortes, abas roláveis,
      remapeamento de teclado e gamepad com troca em conflito, legendas on/off e
      redução de movimento.
- [ ] Workflow `.github/workflows/ci.yml` verde no commit da release (jobs
      `Gate headless` e `Export Linux`).

## 4. Performance

```bash
tools/perf_check.sh --headless
tools/perf_check.sh --windowed
```

Orçamento aprovado:

| Métrica | Limite |
|---|---|
| Frame | ≤ 16,67 ms (60 FPS) |
| Draw calls | ≤ 500 |
| Triângulos | ≤ 1.000.000 |
| RAM | ≤ 300 MB |
| VRAM | ≤ 512 MB |
| Carga de setor | ≤ 1.000 ms |
| Luzes com sombra por setor | ≤ 3 |

- [ ] Ambos os jobs retornam `RESULTADO: OK`.
- [ ] Nenhum vazamento novo (`leak.*` dentro do limite).
- [ ] Teste manual em 1080p e 720p, com vsync ligado
      (`display/window/vsync/vsync_mode=1`, `max_fps=0`).
- [ ] Sem stutter perceptível ao trocar de setor ou abrir os menus.

## 5. Conteúdo e fluxo

Jogue a build do início ao fim e confirme:

- [ ] Boot cai no menu principal; mouse visível e foco em **Novo Jogo**.
- [ ] Novo jogo, pausa, retomada, reinício, game over e ending funcionam.
- [ ] Opções abrem no menu e na pausa; volumes, sensibilidade, inverter Y e FOV
      aplicam na hora e persistem após fechar e reabrir o jogo.
- [ ] **Restaurar padrões** volta aos valores originais.
- [ ] Todos os setores carregam, portas ligam origem/destino e o Player aparece
      no spawn correto.
- [ ] Itens coletáveis, lore e endings disparam como projetado.
- [ ] Navegação só por teclado e só por gamepad, sem mouse.
- [ ] Textos de UI, prompts, placas, itens e lore aparecem traduzidos no idioma
      escolhido; nenhuma chave crua (`MENU_...`, `ITEM_...`) vaza para a tela.
- [ ] Nenhum texto cortado ou fora da tela em 16:9.

## 6. Export

```bash
GODOT_TEMPLATES_TPZ=/caminho/Godot_v4.7.2-stable_export_templates.tpz \
  tools/export_release.sh
```

- [ ] Templates oficiais do Godot 4.7.2 instalados (ou `.tpz` informado).
- [ ] Script termina com `Export OK` e `Smoke: menu + sector_01 validados`.
- [ ] `build/linux/HorrorTemplate.x86_64` existe e executa.
- [ ] `liblimboai.linux.template_release.x86_64.so` está junto do executável.
- [ ] Staging limpo: sem `addons/godot_ai`, `_mcp_game_helper`, `[editor_plugins]`,
      `tests/`, `tools/` nem `.godot/`.
- [ ] Log de inicialização não cita `godot_ai` nem `_mcp_game_helper`.
- [ ] `-- --release-smoke` passa no binário exportado.

## 7. Validação da build empacotada

Execute o binário fora da pasta do projeto (para provar que o `.pck` embutido
basta):

```bash
mkdir -p /tmp/horror-release-test
cp build/linux/HorrorTemplate.x86_64 \
   build/linux/liblimboai.linux.template_release.x86_64.so \
   /tmp/horror-release-test/
cd /tmp/horror-release-test
./HorrorTemplate.x86_64
```

- [ ] Abre sem erro de recurso ausente.
- [ ] Áudio toca (música, UI, passos) em máquina com driver real.
- [ ] Fecha pelo menu **Sair** sem travar e sem mensagem de vazamento no console.
- [ ] `user://settings.cfg` é criado e reutilizado entre execuções.

## 8. Empacotamento e distribuição

- [ ] Nome do arquivo e versão definidos (ex.: `HorrorTemplate-1.0.0-linux.zip`).
- [ ] Zip contém executável + biblioteca do LimboAI + `LICENSE` + créditos.
- [ ] Checksum gerado e publicado junto do download.
- [ ] Instruções de execução no README de distribuição (permissão de execução,
      dependências de sistema).
- [ ] Página de loja/repositório com descrição, capturas e requisitos.

## 9. Limitações conhecidas

Registre no changelog da release quando aplicável:

- **`--quit-after` com driver de áudio real** pode reportar 4 `ObjectDB`
  instances e 2 resources vivos. É limitação de encerramento abrupto do motor; o
  caminho normal de quit (menu **Sair**) encerra limpo.
- **Mix final** exige escuta manual; os testes validam streams, loops, buses e
  roteamento, não balanço artístico.
- **Conteúdo de demo** é placeholder CC0; revise antes de publicar.

## 10. Sign-off

| Área | Responsável | OK |
|---|---|---|
| Código e gate | Programação | [ ] |
| Performance | Programação/TA | [ ] |
| Conteúdo e narrativa | Design/Narrativa | [ ] |
| Áudio | Áudio | [ ] |
| UI e acessibilidade | UI/UX | [ ] |
| Licenças e créditos | Produção | [ ] |
| Build e distribuição | Produção/DevOps | [ ] |

Data da release: `____-__-__`
Versão: `______`
Hash do commit/artefato: `________________`

> Registre a tag git (`vX.Y.Z`), o hash do commit e, quando houver, o checksum
> do zip publicado. Eles são o identificador do artefato.
