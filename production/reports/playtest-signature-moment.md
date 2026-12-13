# Playtest — Momento Assinatura (S1-21)

> **Data:** 2026-12-12
> **Responsável:** QA Lead
> **Build/commit:** `96b1f0e` — *Implementa momento assinatura no setor 01*
> **Escopo:** validar em jogo o momento assinatura do setor 01 — reação
> audiovisual ao coletar o segundo item, espera de 2,4 s antes do ending
> automático, legibilidade espacial, compreensão do desfecho, acessibilidade e
> regressões do fluxo de pausa/reinício.
> **Veredito:** **CONCERNS** — o caminho principal funciona e o gate está
> verde, mas há **1 bug S2** (ending fantasma após reiniciar durante a espera) e
> **2 riscos de legibilidade P1** que precisam ser tratados antes do milestone.

---

> **Follow-up (2026-12-13):** este playtest foi feito antes do P1 e antes da
> escuta técnica. O P1 adicionou pressão não posicional, segunda batida, corte de
> 0,2 s, duck e supressão do `ui_resume`. A escuta técnica encontrou e corrigiu
> um `AudioListener3D` fixo que prendia todo som 3D à origem; as conclusões
> deste relatório sobre “direção” do som devem ser relidas com
> `production/reports/listening-signature-p1.md`. O roteiro humano atualizado
> está em `production/playtests/signature-p1/`.

---

## 1. Objetivo

Validar, com evidência reproduzível, que o jogador percebe que **sua exploração
alterou o lugar** ao coletar o segundo item, sem popup de objetivo, conforme o
contrato do momento assinatura em `design/reference-brief.md`:

> "Ao coletar o segundo item, o ambiente responde: a ambiência muda, a luz do
> corredor falha e a passagem se abre com um som distante. O jogador percebe que
> sua exploração alterou o lugar, sem popup de objetivo."

Perguntas de validação:

1. A reação começa **depois** de fechar o leitor de `lore_b`, à vista do jogador?
2. A espera de **2,4 s** é suficiente para a reação ser lida antes do ending?
3. O gate continua interativo **sem os dois itens** e ainda entrega
   `ending_escape`?
4. A relação espacial **item_b (6, 1, 4) → porta (z ≈ -11,9)** e a `LightCold`
   é legível na posição em que o jogador fecha o lore?
5. O jogador entende **por que** o ending apareceu (pilar 3)?
6. A reação tem canais redundantes para acessibilidade (áudio/visual/texto) e o
   modo de redução de movimento não quebra a leitura?
7. Regressões: a espera vaza para endings explícitos? Pausar durante a espera
   devolve o ending no resume? Reiniciar zera itens e espera?

---

## 2. Método

| Frente | Técnica | Objetivo |
|---|---|---|
| Revisão estática | Leitura de `signature_moment.gd`, `game_manager.gd`, `item_manager.gd`, `sector_01.tscn`, `content_smoke.gd`, ADR-0011 | Confirmar contrato, estados e caminhos de borda |
| Gate oficial | `tools/validate.sh` | Regressão completa do projeto |
| Testes automatizados | `tests/runner.gd`, `tests/content_smoke.gd` | Cobertura funcional e de conteúdo |
| Sondas de runtime | Scripts `SceneTree` temporários em `/tmp/opencode/` (sem alterar o projeto) | Medir tempos, estados, áudio e vazamentos de espera |
| Captura windowed | Godot Vulkan + screenshots em marcos de tempo + métricas de luminância (ImageMagick) | Evidência quantitativa da falha de luz/abertura da porta |
| Build exportado | `build/linux/HorrorTemplate.x86_64` headless e windowed | Confirmar que a feature está no binário distribuível |
| Playtest humano | Roteiro de 5–10 min (seção 5) | Validar percepção e compreensão com jogador real |

**Não foram alterados código, cenas ou balanceamento.** Todas as sondas são
arquivos temporários fora do repositório (`/tmp/opencode/`). O único arquivo
novo no repositório é este relatório.

---

## 3. Ambiente

| Item | Valor |
|---|---|
| Engine | Godot **4.8.stable** (`/mnt/Xray256/Godot v4.8 stable/Godot v4.8 stable`) |
| Renderer | Vulkan Forward+ |
| GPU | AMD Radeon RX 6600M |
| SO | Linux |
| Resolução das capturas | 1280×720 solicitado (textura reportada 776×1388 em capturas de tela cheia) |
| Commit | `96b1f0e` (árvore limpa antes das sondas) |
| Build exportado | `build/linux/HorrorTemplate.x86_64` (timestamp 10:21, commit 10:22) |
| Áudio | `SoundManager` + `AudioStreamPlayer3D` `SignatureDistant` (headless não toca áudio, por design) |

---

## 4. Script de playtest humano (5–10 min)

Executar **duas passadas**: (A) padrão e (B) acessibilidade — texto a 150%,
legendas ligadas e redução de movimento ligada.

### Preparação

- [ ] Iniciar nova sessão pelo menu (save limpo).
- [ ] Confirmar 60 FPS estável e mouse capturado.
- [ ] Anotar configurações de acessibilidade usadas.

### Rota principal (passada A)

1. **0:00–1:30** — Andar até o item A (oeste, `-5, 1, 0`). Interagir, ler o
   Registro I e fechar. Confirmar que o jogo volta a RUNNING.
2. **1:30–3:00** — Ir até o item B (sul, `6, 1, 4`). **Antes de interagir**,
   olhar ao redor e registrar: direção da porta, posição da luz fria e o que
   está atrás do jogador.
3. **3:00–3:30** — Interagir com o item B e ler o Registro II até o fim. A
   última linha é "O corredor atrás de mim ficou escuro." **Fechar o leitor.**
4. **3:30–3:33 (janela crítica)** — Sem mexer no mouse por 1 s, observar:
   - a ambiência corta?
   - há som distante? de que direção?
   - a porta se abre?
   - a luz do corredor pisca/apaga?
   - você sentiu vontade de virar? Virou?
5. **3:33–3:36** — Se virou, observar a porta aberta e o corredor escuro. O
   ending "A Verdade" deve aparecer em ~2,4 s após fechar o lore.
6. **Pós-ending** — Responder: *Por que o ending apareceu?* e *O que mudou no
   cenário?* sem reler textos.

### Variações obrigatórias

7. **Ordem invertida** — Reiniciar e coletar **B primeiro**, depois A. A reação
   deve ocorrer ao fechar o lore do **segundo** item, independentemente da
   ordem.
8. **Gate sem itens** — Reiniciar e ir direto ao gate (norte). Ele deve abrir e
   levar ao setor 02; na área final, `ending_escape` deve disparar.
9. **Pausa durante a espera** — Na janela de 2,4 s, abrir o menu (Esc), esperar
   3 s e retomar. O ending deve aparecer **imediatamente após o resume**.
10. **Reinício durante a espera (repro do bug)** — Na janela de 2,4 s, abrir o
    menu e clicar **Reiniciar**. Observar a nova sessão por 4 s: **não deveria**
    aparecer nenhum ending (ver QA-S1-21-01).

### Perguntas pós-sessão (escala 1–5 + resposta livre)

- Você percebeu alguma mudança no ambiente ao fechar o segundo registro? O quê?
- A mudança aconteceu antes ou depois do ending?
- Você entendeu por que o ending foi acionado?
- A luz apagada e a porta aberta fizeram sentido com o texto lido?
- Algo pareceu perdido, escuro demais ou rápido demais?
- Com legendas/áudio desligados (passada B), a cena continuou compreensível?

---

## 5. Checklist de observação e critérios

| # | Item | Critério de PASS |
|---|---|---|
| 1 | Reação após fechar `lore_b` | Porta/luz/ambiência/som começam **após** o leitor fechar, não atrás dele |
| 2 | Espera de 2,4 s | Ending não aparece antes de a reação terminar; jogador tem tempo de virar e ler |
| 3 | Gate sem itens | Gate interativo com 0 itens; `ending_escape` dispara no setor 02 |
| 4 | Legibilidade espacial | Da posição de coleta de B, porta e luz são localizáveis sem conhecimento prévio |
| 5 | Compreensão do ending | Jogador explica o ending ligando exploração → reação → desfecho |
| 6 | Acessibilidade | Reação compreensível só com áudio, só com vídeo e com redução de movimento |
| 7 | Regressões | Sem vazamento de espera; pausa/resume devolve ending; restart zera itens e espera |

---

## 6. Evidências executadas

### 6.1 Gate e suítes

| Comando | Resultado |
|---|---|
| `tools/validate.sh` | **Validação OK** — editor/import, boot, runner, audio, settings, localização, acessibilidade, UI e conteúdo; 0 `ERROR`/`WARNING` |
| `tests/runner.gd` | **108 passaram, 0 falharam** |
| `tests/content_smoke.gd` | **50 verificações OK** (inclui porta, luz, espera, restart, gate sem itens e `ending_escape`) |
| `tools/perf_check.sh --headless` | **OK** — sector01 `frame_ms_p95=7,93 ms`, RAM 108,34 MB, 3 luzes com sombra |
| `build/linux/HorrorTemplate.x86_64 --headless --quit-after 3` | **exit 0**, sem `ERROR`/`WARNING` |
| `strings build/.../HorrorTemplate.x86_64` | Contém `signature_moment.gd` e `SignatureMoment` — build inclui a feature |

### 6.2 Tempos da reação (sondas headless)

| Marco | Medida |
|---|---|
| Porta (`DoorPanel.position.x`) | `0,0 → 2,0` entre ~1,2 s e ~1,6 s após fechar o lore |
| Luz (`LightCold.light_energy`) | `1,1 → 0,0` até ~1,6 s (3 piscadas + apagão) |
| `EventBus.ending_requested` | `ending_truth` em **2.371 / 2.378 / 2.398 ms** após fechar o lore |
| Estado no fim da reação | `RUNNING` em 1,2 s e 1,6 s; `ENDING` em ~2,4 s |
| Início da reação | 1 frame após `close()` do `LoreReader` (porta já em movimento em `AFTER_A`) |

### 6.3 Luminância (capturas windowed, crop central 280×360 na direção da porta)

| Tempo | Média | Leitura |
|---|---|---|
| t0 | 0,0154 | cena iluminada |
| t250 | 0,0087 | primeira queda |
| t600 | 0,0050 | piscando |
| t1100 | 0,0241 | pico do flicker |
| t1600 | 0,00248 | luz apagada |
| t2100 | 0,00248 | corredor escuro |
| t2400 | 0,0183 | overlay do ending |

A sequência de luminância confirma a falha visível da luz (queda + pico de
flicker + apagão). Capturas na posição natural de coleta de B (olhando para
baixo/sul) mostram médias de quadro `0,00495 → 0,00214 → 0,00115 → 0,00174` até
2,2 s, ou seja, **a reação visual acontece fora do campo de visão** nessa pose.

### 6.4 Áudio

| Medida | Valor |
|---|---|
| Ambiência antes da reação | `sector_01` |
| Ambiência no início da reação | vazia (camada desligada) |
| `SignatureDistant.playing` | `true` |
| Distância do som ao player | 15,33 m |
| Estado em 1,2 s | `RUNNING` (som progredindo, ending ainda não) |

### 6.5 Pausa, resume e reinício

| Cenário | Resultado |
|---|---|
| Pausa a 350 ms da espera | `PAUSED`, `pending=""`, `hold=0,0` |
| 3,55 s ainda pausado | `PAUSED`, `pending=ending_truth` |
| Resume | `ENDING` em **15 ms** — ending devolvido corretamente |
| Restart | `RUNNING`, itens `0`, lore `0`, `hold=0,0`, `pending=""` |
| Ending explícito com hold pendente | `ENDING` em **4 ms** — hold não bloqueia explícito |
| **Restart durante a espera** | **`ENDING`/`ending_truth` na sessão nova ~1,9 s após o restart, com 0 itens** |
| **Game over → restart durante a espera** | **`ENDING`/`ending_truth` ~2,4 s após fechar o lore, na sessão nova** |

---

## 7. Resultados por item

### 7.1 Reação visível após fechar `lore_b` — **PASS**

A coleta arma a reação de forma adiada (`_start_if_running.call_deferred()`), e
o início real ocorre em `_on_game_state_changed` quando o estado volta a
`RUNNING`. As sondas confirmam porta em movimento 1 frame após o `close()` e
`ending_truth` só em ~2,4 s. A reação não fica escondida atrás do leitor.

**Ressalva:** a reação é disparada corretamente, mas na pose natural de coleta
de B ela ocorre **atrás** do jogador (ver 7.4).

### 7.2 Espera de 2,4 s legível — **CONCERNS**

A espera é respeitada: a reação completa (porta + luz) termina em ~1,6 s e o
ending entra em ~2,37–2,40 s, deixando ~0,8 s de "silêncio escuro". O valor é
funcional, mas **curto** para um jogador que ainda está processando o texto e
precisa girar ~157° para ver a porta. Não há indicação de UI (correto pelo
briefing), então a leitura depende inteiramente de áudio + texto de lore.

**Risco:** em playtest humano, jogadores que não viram a tempo relatam "o jogo
só terminou". Recomendação P1 abaixo.

### 7.3 Gate sem itens e `ending_escape` — **PASS**

`content_smoke.gd` confirma: após restart com 0 itens, o `SectorGate` abre,
carrega `sector_02`, reposiciona o player no spawn e, ao entrar na área final,
`EndingTrigger` emite `ending_escape`. O hold do momento assinatura não interfere
no gate nem no ending explícito (ver 7.7).

### 7.4 Legibilidade espacial item_b → porta/`LightCold` — **CONCERNS**

Geometria confirmada em `sector_01.tscn`:

- `ItemB` em `(6, 1, 4)`; player fecha o lore voltado para o sul (+Z), para o
  próprio item.
- `DoorPanel` em `(0, 1,35, -11,92)` e `LightCold` em `(0, 3,2, -9,5)` com
  `range = 8,5 m`.
- Distância item_b → porta ≈ **16 m**; a luz fria está a ≈ **14,8 m** de B,
  **fora do alcance** de 8,5 m.

Ou seja: ao fechar o lore, a porta e a luz estão **atrás** do jogador (~157°),
e a luz não ilumina a área de coleta. Os únicos gatilhos para virar são:

1. corte abrupto da ambiência;
2. som posicional a 15,3 m, atrás do jogador;
3. a última linha do Registro II: "O corredor atrás de mim ficou escuro."

É uma condução **narrativa e sonora**, não visual. Funciona para quem lê e usa
áudio; é frágil para quem está com atenção dividida ou sem áudio. A recomendação
P1 é reforçar o "beat" sem depender de virar (ex.: pulso de luz ambiente curto,
som de porta mais evidente no início, ou leve aumento do range/energia da
`LightCold` durante a reação).

### 7.5 Compreensão do porquê do ending (pilar 3) — **CONCERNS**

O encadeamento é: segundo item → Registro II ("o corredor atrás de mim ficou
escuro") → ambiência corta + som distante + porta abre + luz apaga → ending
"A Verdade". A tela de ending exibe o título, mas **não explica a causalidade**.
Para um jogador atento, a leitura funciona; para um jogador que não virou ou não
associou, o ending pode parecer gratuito. Falta uma confirmação leve (não-UI) de
que o mundo mudou — o que é exatamente o risco de 7.2/7.4.

**Ação:** validar em playtest humano com a pergunta "por que o ending apareceu?"
e considerar um segundo "beat" visual/sonoro após o primeiro, ainda dentro da
espera.

### 7.6 Acessibilidade, áudio-only e redução de movimento — **PASS (com notas)**

- **Redução de movimento:** afeta apenas bob/sway/shake da câmera
  (`camera_component.gd`); a porta e a luz são estado de mundo intencional e
  continuam visíveis. Não há risco de o modo esconder a reação.
- **Só vídeo:** porta abrindo + luz piscando/apagando + texto do Registro II
  entregam a cena; o áudio não é obrigatório.
- **Só áudio:** corte da ambiência + som posicional + texto de lore entregam a
  cena; a porta/luz não são obrigatórias.
- **Legendas:** `SettingsManager.subtitles_enabled` cobre a narração do
  `LoreReader`, mas **não** legenda o som distante (não há fala). Isso é
  aceitável, mas vale um P2 (legenda de ambiente/vibração ou indicação sonora
  equivalente).

Nenhuma barreira de acessibilidade bloqueante encontrada.

### 7.7 Regressões — **FAIL parcial (1 S2)**

| Sub-item | Resultado |
|---|---|
| Hold vaza para ending explícito | **PASS** — `trigger_ending` ignora o hold (4 ms) |
| Pausa durante a espera | **PASS** — ending fica pendente e dispara no resume (15 ms) |
| Restart zera itens/lore | **PASS** — `0/0` |
| Restart zera a espera *escalar* | **PASS** — `hold=0,0`, `pending=""` |
| **Restart cancela a espera *em voo*** | **FAIL** — o coroutine `_trigger_ending_after` sobrevive ao restart e dispara `ending_truth` na sessão nova |

**Bug QA-S1-21-01 (S2):** ver seção 8.

---

## 8. Bugs registrados

### QA-S1-21-01 — Ending automático fantasma após reiniciar durante a espera de 2,4 s — **S2 / P1**

**Severidade:** S2 (Major) — quebra a progressão da nova sessão ao encerrá-la
sem que o jogador tenha coletado nada.
**Prioridade:** P1 — deve ser corrigido antes do milestone.
**Componente:** `scripts/autoload/game_manager.gd` (`_request_ending`,
`_trigger_ending_after`, `start_new_game`, `enter_menu_state`,
`trigger_game_over`).

**Descrição:** `_trigger_ending_after()` é uma corrotina no autoload
`GameManager` que aguarda `get_tree().create_timer(seconds)`. `start_new_game()`
zera `_ending_hold_seconds` e `_pending_ending_id`, mas **não invalida a espera
já agendada**. Quando o timer expira, a corrotina vê `_state == RUNNING` (a nova
sessão) e chama `trigger_ending("ending_truth")`.

**Passos de reprodução (headless, determinístico):**

1. Iniciar `game.tscn`, coletar A e B, fechar os dois leitores de lore.
2. Em ~0,4 s após fechar o segundo lore (dentro da espera de 2,4 s), pausar
   (`GameManager.pause_game(&"menu")`).
3. Reiniciar (`GameManager.start_new_game()`).
4. Aguardar ~2,4 s.

**Esperado:** nova sessão em `RUNNING`, 0 itens, sem ending.
**Obtido:** `RUNNING` em `t=468 ms` (itens `0`), depois
`EventBus.ending_requested(ending_truth)` em `t=2371 ms`, estado `ENDING` em
`t=3427 ms` — ending com 0 itens. O mesmo ocorre no caminho
`trigger_game_over` → restart: `GAME_OVER` em 400 ms, restart em 461 ms,
`ending_truth` em 2.378 ms.

**Impacto no jogador:** quem fechar o lore e reiniciar imediatamente (ou morrer
e reiniciar) vê o ending "A Verdade" ~2 s depois de começar a nova partida,
podendo achar que o jogo travou ou que o reinício está quebrado.

**Causa raiz:** ausência de token/geração de sessão ou cancelamento explícito da
espera em `start_new_game`, `enter_menu_state` e `trigger_game_over`.

**Sugestão de correção (não aplicada):** manter um `_session_epoch: int` e
capturá-lo em `_trigger_ending_after`, abortando se mudou; ou guardar o
`SceneTreeTimer` e invalidá-lo/soltar a referência no restart. Alternativa:
checar `_ending_hold_seconds`/`_pending_ending_id` e um `_hold_token` antes de
disparar.

**Cobertura de teste recomendada:** adicionar ao `content_smoke.gd` um caso
"restart dentro da espera não dispara ending na sessão nova" (o probe acima é
reutilizável).

### QA-S1-21-02 — Reação visual nasce fora do campo de visão na pose natural de coleta de B — **S3 / P1 (design)**

**Severidade:** S3 (Minor) — não quebra o fluxo, mas compromete o objetivo do
momento assinatura.
**Descrição:** ao fechar o Registro II, o player está voltado para +Z (item B);
porta e `LightCold` estão atrás (~157°). A `LightCold` (range 8,5 m) não alcança
B (~14,8 m). A reação visual só é vista se o jogador virar, guiado por áudio e
pelo texto.
**Repro:** passada A do roteiro (seção 4), sem virar a câmera após fechar o
lore.
**Recomendação:** ver P1 em 10.2.

---

## 9. Riscos

| Risco | Probabilidade | Impacto | Mitigação |
|---|---|---|---|
| Jogador não percebe a reação e o momento assinatura se perde | Média/Alta | Alto (pilar de identidade) | P1: reforçar beat visual/sonoro e/ou ampliar a espera |
| Ending fantasma após restart durante a espera | Média (janela de 2,4 s, mas restart é comum) | Alto (progressão) | P1: corrigir QA-S1-21-01 + teste de regressão |
| Derivações do template usarem `Light3D` sem `LightFlicker` | Média | Médio (flicker procedural briga com o tween) | Documentar em ADR-0011 que `_fail_light` depende de `enabled` |
| Texto do Registro II ser a única pista de "virar" | Alta | Médio | P1/P2: pista não-textual redundante |
| Som distante não ter legenda/caption | Baixa | Baixo | P2: opção de caption/vibração |

---

## 10. Recomendações priorizadas

### P0 — bloqueante de release

- Nenhuma. Não foi encontrado crash, perda de dados ou bloqueio do caminho
  principal (`A+B`, gate e `ending_escape` funcionam).

### P1 — antes do milestone

1. **Corrigir QA-S1-21-01 (S2):** cancelar/invalidar a espera em voo em
   `start_new_game()`, `enter_menu_state()` e `trigger_game_over()`; adicionar
   teste automatizado no `content_smoke.gd` cobrindo restart e game over durante
   a espera.
2. **Reforçar a legibilidade do momento assinatura:** garantir um "beat" que não
   exija virar — por exemplo, um pulso curto na luz ambiente do corredor,
   início da abertura da porta com som mais evidente, ou aumento temporário do
   alcance/energia da `LightCold`; avaliar estender a espera para **3,0–3,5 s**.
3. **Validar a compreensão em playtest humano** (5–8 jogadores) com as perguntas
   da seção 4; meta: ≥ 4/5 explicam o ending e relatam ter percebido a mudança.

### P2 — polimento

4. Adicionar caption/vibração opcional para o som distante, mantendo a
   redundância de canais.
5. Documentar em ADR-0011 a dependência de `LightFlicker.enabled` em
   `_fail_light()` e o comportamento esperado para luzes sem flicker.
6. Considerar um teste de "re-trigger" do `SignatureMoment` após restart (novo
   nó) para garantir que a condição já cumprida reaplica o estado final sem
   repetir áudio (já coberto por código e `_apply_final_state`, mas sem teste
   dedicado).

---

## 11. Veredito final

**CONCERNS.** O momento assinatura está implementado e o caminho dourado
funciona: a reação começa após o lore, a porta abre, a luz falha, a ambiência
corta, o som distante toca, o ending espera ~2,4 s, o gate sem itens entrega
`ending_escape`, pausa/resume devolve o ending e endings explícitos ignoram o
hold. Gate, runner (108), content_smoke (50), performance headless e build
exportado estão verdes.

Entretanto, **não aprovo para o milestone** enquanto:

- **QA-S1-21-01 (S2)** não for corrigido — reiniciar/morrer dentro da janela de
  2,4 s faz o ending automático vazar para a nova sessão;
- a **legibilidade P1** não for reforçada — na pose natural de coleta de B, a
  reação visual nasce atrás do jogador e depende de áudio + uma linha de texto
  para que ele vire.

Com o S2 corrigido e o beat de legibilidade ajustado, o veredito deve subir para
**PASS**.
