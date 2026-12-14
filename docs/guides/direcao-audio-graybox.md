# Direção de áudio do graybox — Template de Horror

> **Status:** direção para o graybox; P0.1, P1.1–P1.5 e o P2 (assets próprios,
> evidência, captions/haptics, mix) implementados. O restante continua como
> recomendação de produção/escuta. A escuta técnica do P1 (2026-12-13) corrigiu
> o listener 3D fixo; a do P2 (2026-12-14) desmascarou a porta e a segunda
> batida. Falta a sessão humana.
> **Data:** 2026-12-14
> **Escopo:** identidade sonora, mapa de camadas por contexto, momento assinatura,
> mix e dinâmica, coerência arte/áudio, acessibilidade e implementação no contrato
> atual.
> **Fontes:** `design/reference-brief.md`, `docs/architecture/adr-0011-momento-assinatura.md`,
> `production/reports/playtest-signature-moment.md`, `production/reports/polish-01-audio.md`,
> `production/reports/polish-01-visual.md`, `production/reports/listening-signature-p1.md`,
> `production/reports/listening-signature-p2.md`,
> `scripts/autoload/sound_manager.gd`, `scripts/environment/signature_moment.gd`,
> `scenes/levels/sector_01.tscn`, `scenes/levels/sector_02.tscn`,
> `tools/generate_audio_placeholders.py`, `tools/generate_signature_audio.py`,
> `assets/audio/CREDITS.md`, `default_bus_layout.tres`.

**Como ler os rótulos deste documento:**

- **Placeholder** — WAV CC0 gerado por `tools/generate_audio_placeholders.py` ou
  parâmetro provisório de cena. Serve para provar o fluxo, não para definir a
  identidade final.
- **Alvo** — som/parâmetro de produção. Pode exigir asset novo, pequeno ajuste de
  cena ou pequena extensão de código, sempre dentro do contrato de
  `EventBus`/`SoundManager`/`AudioComponent` e dos ADR-0003/0011.
- **P0** — fazer agora, sem código nem asset novo; só cena, recurso de áudio ou
  validação.
- **P1** — antes do próximo playtest/milestone; pode exigir asset ou pequeno
  ajuste de código.
- **P2** — polimento, acessibilidade ampliada ou produção de assets finais.

---

## 0. Resumo executivo

1. A identidade sonora é **“silêncio habitado”**: o som não explica nem celebra;
   ele localiza, pressiona e deixa o jogador ler o espaço. O medo vem de
   antecipação, textura, corte e leitura espacial, não de susto.
2. O momento assinatura está funcional, mas hoje tem quatro fragilidades:
   o som principal é **posicional e nasce atrás** do jogador (~157°); a ambiência
   faz **fade de 0,8 s**, não um corte; a música de gameplay **continua tocando**
   e o `ui_resume` toca exatamente no `t=0`; e **não há segunda batida** dentro da
   janela de 3,2 s.
3. A solução de legibilidade é uma combinação de **camada não posicional de
   pressão/sub**, **corte rápido de ambiência**, **segunda batida posicional aos
   ~1,8 s**, **supressão do `ui_resume`** e **duck/parada da música** durante a
   janela. O visual entra como redundância (pulso curto de luz ambiente), não como
   muleta principal.
4. A camada de pressão deve ficar no bus **SFX**, nunca só na ambiência: se o
   jogador silenciar a ambiência, o beat ainda precisa existir. O som posicional
   continua no bus SFX e preserva a direção quando o jogador vira.
5. O mix do graybox deve tratar **ambiência como chão**, **música como textura
   abaixo do chão**, **SFX como evento** e **UI acima de tudo**. O limitador do
   Master é rede de segurança, não ferramenta de mixagem.
6. O que dá para fazer só com os exports/cena atuais é limitado: dá para melhorar
   presença e foco do som posicional, mas **não** dá para criar segunda batida,
   camada não posicional, corte rápido, duck de música ou som da falha elétrica.
   Isso está separado na seção 3.5/3.6 e priorizado na seção 8.

---

## 1. Identidade sonora e vínculo com pilares

### 1.1 A identidade: “silêncio habitado”

O jogo não tem trilha que conduz o jogador pela mão. O espaço tem **room tone**
próprio, e o silêncio é um material. A sensação-alvo é a de estar dentro de um
lugar que continua funcionando sem você: ventilação, metal, eletricidade, ar
escapando, passos que revelam o piso. O som deve fazer o jogador **parar para
escutar**, não esperar o próximo acorde.

Diretrizes de paleta:

| Dimensão | Escolha | Motivo |
|---|---|---|
| Acústico vs sintético | Híbrido, ~70% acústico/field-recording-like e ~30% sintético (sub, drone, filtro) | Mantém materialidade industrial sem depender de samples externos e dá controle de baixa frequência. |
| Limpo vs distorcido | Limpo; saturação leve só em metal e elétrica | Distorção constante vira “combate” ou “monstro”; o desconforto vem da textura, não do volume. |
| Seco vs reverberado | Seco e próximo para evidências; distante filtrado para o corredor | Sem reverb convolution; se houver reverb, curto, barato e no bus SFX, nunca no Master. |
| Esparso vs denso | Esparso; no máximo 2–3 eventos simultâneos relevantes | Densidade tira o silêncio e a leitura espacial. |
| Grave vs agudo | Grave como pressão; médio-agudo como detalhe e ar | O grave é sentido mesmo de costas; o agudo localiza e dá textura. |
| Mono vs estéreo | 3D sempre mono; música/ambiência mono-compatível | Evita cancelamento de fase e garante leitura em caixa de TV, fone e mono. |
| Loop vs one-shot | Loop é chão; one-shot é evento | Loop não deve “cantar” nem virar melodia; one-shot carrega causalidade. |

**Referências de escuta (sensação, não cópia):** o room tone de *Alien: Isolation*,
os drones industriais e o silêncio de *Silent Hill 2*, a economia e a ausência de
música como recompensa de *Inside*, a ambiência diegética de *Darkwood* e os
corredores de baixa frequência de *The Shining*. Não usar samples dessas obras;
usar apenas como bússola de sensação.

### 1.2 Vínculo com os três pilares

| Pilar | Como o áudio serve | Teste de decisão |
|---|---|---|
| **1. Tensão pelo ambiente** | O som é o mapa de ameaça: o corredor “responde”, a luz elétrica falha, o ar muda. O silêncio e o sub grave carregam a pressão; não há vocabulário de combate. | Se a ideia precisa de inimigo, arma, HP ou “hype”, ela não entra. |
| **2. Descoberta narrativa integrada** | Item e lore soam íntimos, secos e diegéticos: papel, fita, metal, clique. O mundo reage **depois** da leitura; o som não reapresenta a história como cutscene. | Se o som celebra o jogador (chime, fanfarra, “rare”), ele está errado. |
| **3. Consequência narrativa clara** | Morte e ending têm assinaturas distintas e causalmente legíveis. O jogador consegue dizer “o corredor mudou → a porta abriu → o ending veio”. | Se o jogador não explica por que morreu/encerrou, a cadeia sonora/visual falhou. |

### 1.3 Anti-pilares: o que o som nunca faz

| Anti-pilar | O que evitar | Alternativa alinhada |
|---|---|---|
| **Combate / power fantasy** | Tambores, metais épicos, risers, power chords, impactos com “hit-stop”, growls, música de perseguição. | Pressão de sala, drone, sub, silêncio, textura metálica. O sub é **pressão**, não golpe. |
| **Loot / inventário / crafting** | Chime ascendente, sparkle, stinger de raridade, som de “recompensa”. | Manuseio de papel/fita/metal; som curto, seco, sem nota musical. |
| **Jumpscare barato** | Stinger súbito e alto, screech, “boo” chord, falso cue, riser que termina em nada. | Antecipação, corte de ambiência, segunda batida discreta, leitura espacial. Se o som assusta mais do que informa, cortar. |

### 1.4 O que o áudio deve fazer o jogador sentir

- **Autonomia (SDT):** o jogador escolhe virar, aproximar, olhar. O áudio dá
  motivo, não empurra.
- **Competência:** o jogador aprende a ler sala, luz e som; o corredor escuro
  passa a ser informação, não punição.
- **Isolamento:** a ambiência é o “outro” do jogo; não há voz amiga, rádio ou
  música de conforto.

---

## 2. Mapa de camadas por contexto

### 2.1 Tabela geral

Prioridade: **1 = mais alto** no mix daquele contexto. “Estado” distingue
placeholder de alvo.

| Contexto | Função dramática | Loops | One-shots | Prioridade de mix | Estado |
|---|---|---|---|---|---|
| **Menu** | O prédio em repouso; expectativa, não ação. | `menu_ambience` + `menu_loop` | `ui_confirm`, `ui_cancel` | UI 1; música 2; ambiência 3 | Placeholder |
| **Setor 01 — exploração** | Ler o espaço, achar evidências, perceber a saída. | `sector_01_ambience` + `gameplay_loop` | passos 3D, `interaction_focus`, `item_pickup`, `gate_transition` | passos/eventos 1–2; ambiência 3; música 4 | Placeholder |
| **Setor 01 — momento assinatura** | O lugar responde à exploração; o jogador percebe que alterou o mundo. | ambiência em corte; música em duck/parada | sub não posicional, porta distante, falha elétrica, segunda batida | sub/corte/segunda batida 1; porta/luz 2; música 3 | Ver seção 3 |
| **Setor 02 — exploração/aproximação** | O “lado de fora” do corredor; ar mais frio, saída próxima. | `sector_02_ambience` + `gameplay_loop` | passos 3D, `gate_transition`, `ending_stinger` | eventos/porta 1–2; ambiência 3; música 4 | Placeholder |
| **Pausa** | Interrupção; o mundo continua, mas o jogador saiu. | música/ambiência continuam | `ui_pause`, UI | UI 1; música 2 (duck); ambiência 3 | Atual sem duck |
| **Leitura de lore** | O mundo recua; a evidência fica íntima. | música/ambiência continuam | narração (UI), UI | narração 1; UI 2; música 3 (duck); ambiência 4 | Atual sem duck |
| **Morte / game over** | Consequência ambiental; corte, não espetáculo. | `game_over` | `death_stinger` | stinger 1; música 2; UI 3; ambiência em fade | Placeholder |
| **Ending** | Encerramento; ambiguidade, não triunfo. | `ending` | `ending_stinger` | stinger/música 1; UI 2; ambiência em fade | Placeholder |
| **Transição de setor** | Passagem física pesada; nova base sonora. | crossfade de ambiência | `gate_transition` | porta 1; ambiência 2; música 3 | Placeholder |

### 2.2 Notas por contexto

**Menu.** O menu não deve parecer uma “tela de título”, e sim o prédio em
repouso. O loop de ambiência é o chão; a música é um drone lento, sem melodia
reconhecível. UI seca, curta, sem brilho. O jogador deve sentir que está prestes
a entrar, não que está sendo recebido.

**Setor 01.** É o setor da assinatura. A luz quente marca interesse/coleta; a
luz fria marca saída; o vermelho marca perigo. O áudio deve acompanhar:
zumbido grave e próximo perto do item; ar e metal distante perto da saída;
sub/elétrica baixa perto do void. Passos são a principal informação de piso e
velocidade; não devem ser substituídos por música.

**Setor 02.** É a consequência espacial do setor 01. Mais ar, menos “sala
fechada”, saída visível. A ambiência pode ter uma camada de vento/estrutura
externa; o loop de gameplay continua como textura. Não há momento assinatura
aqui; o `EndingTrigger` explícito é o evento. A porta de retorno é mais pesada
que a passagem do setor 01.

**Pausa.** Hoje a música e a ambiência continuam no volume normal e só o
`ui_pause` marca a transição. Para horror, o mundo pode continuar, mas deve
**recuar**: música -3 dB e ambiência -2 dB, sem trocar de loop. Isso preserva a
sensação de que o lugar não parou. Requer pequeno ajuste no `SoundManager`
(P2).

**Leitura de lore.** A árvore pausa; a narração (se existir) fica em primeiro
plano no bus UI. Música e ambiência devem recuar -4 dB para a leitura respirar.
O leitor já mostra o texto quando as legendas estão ligadas; o som não deve
competir com a voz. Requer duck por motivo de pausa (P2).

**Morte.** O `death_stinger` atual é uma queda com cluster dissonante; funciona
como “consequência”, mas ainda é um stinger. O alvo é mais Ambiental: o som do
void “engole” a sala (corte de ambiência + queda grave + silêncio), sem grito,
sem impacto de combate. O jogador deve entender “o chão me matou”, não “um
inimigo me acertou”.

**Ending.** O ending automático (`ending_truth`) e o explícito
(`ending_escape`) usam hoje o mesmo stinger e a mesma música. O alvo é separar:
`truth` = grave, suspenso, sem resolução; `escape` = ar, vento, alívio contido,
sem fanfarra. O `SoundManager` hoje ignora o `ending_id` em
`_on_ending_requested`; usar o ID para escolher o stinger é uma extensão P2 de
baixo custo.

---

## 3. Direção do momento assinatura

### 3.1 O problema de legibilidade

Geometria confirmada no playtest e nas cenas:

- `ItemB` em `(6, 1, 4)`; o jogador fecha o lore voltado para +Z, para o item.
- `DoorPanel` em `(0, 1.35, -11.92)`; a passagem está atrás, a ~157°.
- `LightCold` em `(0, 3.2, -9.5)`, `range = 8.5 m`; a ~14,8 m de B, portanto
  **fora do alcance** da luz.
- O som posicional (`SignatureDistant`) está na porta, a ~15,3 m do jogador.
- A reação visual nasce fora do campo de visão; os únicos gatilhos para virar
  são o corte de ambiência, o som posicional atrás e a última linha do Registro
  II (“O corredor atrás de mim ficou escuro.”).

O objetivo não é “avisar com UI”, e sim fazer o **corpo** perceber que a sala
mudou, mesmo de costas, e dar um motivo para virar dentro dos 3,2 s. A solução
tem três camadas de legibilidade:

1. **Não posicional e imediata:** sub/pressão + corte de ambiência. Funciona
   de costas, com olhos fechados, e não depende de panning.
2. **Posicional e direcional:** porta e falha elétrica no lugar certo. Funciona
   quando o jogador vira ou quando o som espalha pela sala.
3. **Segunda batida:** um evento discreto aos ~1,8 s, que preenche o vazio entre
   o fim da reação visual (1,4 s) e o ending (3,2 s) e recompensa quem virou.

### 3.2 Sequência temporal alvo (0–3,2 s)

A tabela abaixo é o **alvo de produção**. Os tempos atuais de placeholder estão
na seção 3.5.

| t | Evento | Camada | Posição | Nível alvo | Observação |
|---:|---|---|---|---|---|
| 0,00 | Estado volta a `RUNNING`; `ui_resume` **suprimido**; começa o corte de ambiência; porta e luz começam; começa o sub | L1/L2/L4/L5 | Não posicional + porta | Sub -18 dBFS; porta -10 dBFS efetivo | O primeiro frame não pode ter blip de UI. |
| 0,00–0,25 | Ataque lento do sub; ambiência cai 6 dB | L1/L4 | Não posicional | Sub sobe de -30 a -18 dBFS | Sem clique, sem transiente. |
| 0,05–0,15 | Porta distante começa; painel começa a deslizar | L2 | Porta | -12 a -10 dBFS efetivo | O som deve preceder a percepção visual de quem vira. |
| 0,20–0,40 | Primeira piscada da luz; tick/hum drop elétrico | L3 | `LightCold` | -20 a -18 dBFS efetivo | Sem “zap”; é filamento/relé. |
| 0,25 | Ambiência em silêncio (fade 0,2–0,3 s) | L4 | Não posicional | -inf | O “buraco” é o cue mais forte. |
| 0,30–0,60 | Sub no pico; jogador já pode virar | L1 | Não posicional | -18 a -16 dBFS | Deve ser sentido, não “ouvido como música”. |
| 0,80–0,90 | Acento mecânico da porta; painel ~65% aberto | L2 | Porta | -12 dBFS | Primeira janela de leitura. |
| 1,20 | Porta totalmente aberta | L2 | Porta | cauda | O visual termina; o som pode ter um pequeno “settle”. |
| 1,40 | Luz apagada; sub em cauda | L2/L3 | Corredor | -24 dBFS | Início do corredor escuro. |
| 1,60–1,90 | **Segunda batida**: metal se acomoda + pequeno pulso não posicional | L5 | Porta + não posicional | -18 a -16 dBFS | O “turn cue”; mais discreto que a primeira porta. |
| 2,20 | Piso de quase silêncio; nenhum evento novo | L6 | Não posicional | -30 dBFS ou silêncio | Deixar o jogador ler o escuro. |
| 3,20 | Ending solicitado; stinger + música de ending | L7 | Não posicional | -12 dBFS | O overlay entra depois da leitura. |

**Regra de ouro:** o intervalo 1,4–3,2 s não pode ser um “nada” com música
alegre. Ele é o **silêncio escuro** onde o jogador entende o que aconteceu. A
música de gameplay deve ser ducked/parada nesse intervalo; a segunda batida é o
único evento permitido.

### 3.3 Camadas e posicionamento

| Camada | Tipo de player | Onde | Função | Conteúdo | Prioridade |
|---|---|---|---|---|---|
| **L1 — Pressão** | `AudioStreamPlayer` (não posicional), bus SFX | Global | Dizer “a sala mudou” sem direção | Sub 32–55 Hz + harmônico 90–140 Hz + ar filtrado; 2,8 s; ataque 0,25 s; pico 0,7 s; cauda 2,6 s | 1 |
| **L2 — Porta distante** | `AudioStreamPlayer3D`, bus SFX | `SignatureDistant` na porta | Dar direção e materialidade | Groan mecânico grave + metal distante; 2,2 s; sem thump de porta próxima | 2 |
| **L3 — Falha elétrica** | `AudioStreamPlayer3D`, bus SFX | `LightCold` | Amarrar som e luz | Tick de filamento + queda de hum 50 Hz; 1,2 s; sem zap | 3 |
| **L4 — Corte de ambiência** | `SoundManager` (2 players) | Global | Abrir o “buraco” | Fade rápido de 0,2–0,3 s para -inf | 1 |
| **L5 — Segunda batida** | `AudioStreamPlayer3D` + pequeno `AudioStreamPlayer` | Porta + global | Recompensar quem vira; preencher a janela | Metal se acomodando 70–110 Hz + ressonância 300–800 Hz; 1,6 s; pulso sub de 0,8 s | 2 |
| **L6 — Música** | `SoundManager` | Global | Tirar a “rede de segurança” | Duck de -10 a -12 dB por 2,6–2,8 s, ou parada | 3 |
| **L7 — Silêncio/room tone** | — | Global | Deixar o escuro “respirar” | Nenhum evento; só cauda de sub/ambiência | 4 |
| **L8 — UI** | `SoundManager` | Global | Não competir | `ui_resume` suprimido; nenhum outro UI | 0 (remover) |

**O que é posicional e o que não é:**

- **Não posicional:** L1 (pressão), L4 (corte), L6 (música), L8 (UI). São os
  canais que funcionam de costas e com o jogador parado.
- **Posicional:** L2 (porta), L3 (luz), L5 (segunda batida). São os canais que
  dão direção e recompensam o giro.
- **Não usar panning como única pista:** em 157° atrás, o panning estéreo é
  ambíguo; sem HRTF, o cérebro não localiza bem frente/trás. Por isso L1/L4 são
  obrigatórios.

### 3.4 Parâmetros iniciais sugeridos

Valores de partida para o graybox; ajustar por escuta, não por cálculo isolado.

| Parâmetro | Atual (placeholder) | Sugestão P0 (cena/export) | Alvo P1 (com assets novos) | Por quê |
|---|---:|---:|---:|---|
| `SignatureDistant.stream` | `gate_transition.wav` (1,25 s) | Manter no P0 | `sfx_signature_door_distant_01.wav` (2,2 s) | O gate transition tem thump de porta próxima; não é “passagem distante”. |
| `SignatureDistant.volume_db` | **-3,0 (aplicado)** | **-3,0** | -3,0 a -2,0 | A 15,3 m com `unit_size` 11, a atenuação inverse-distance é `11/(11+15,3) ≈ 0,42`, ~-7,6 dB; -3 fica ~-14,6 dB efetivo (bus SFX -4). |
| `SignatureDistant.unit_size` | **11,0 (aplicado)** | **11,0** | 10,0–12,0 | Mantém distância; não inflar para 20 (o som pareceria colado). |
| `SignatureDistant.max_distance` | 40,0 | 40,0 | 30,0–40,0 | 40 cobre o setor; 30 já basta. |
| `SignatureDistant.panning_strength` | **0,5 (aplicado)** | **0,5** | 0,8–1,0 + L1 não posicional | 0,5 reduz o “atrás” sem perder toda a direção; no P1, L1 assume a legibilidade de costas. |
| `SignatureDistant.pitch_scale` | **0,95 (aplicado, testar)** | **0,95** | 1,0 no asset final | Abaixa levemente e alonga; não passar de -5% para não virar “porta lenta de desenho”. |
| `SignatureDistant` atenuação | inverse distance (default) | Manter | Manter + filtro low-pass de distância: 900–1200 Hz, -3 a -6 dB | Distância é timbre, não só volume. Se o filtro não existir no inspetor 4.8, usar `pitch_scale`/volume. |
| `SignatureDistant.max_db` | 3,0 (default) | Manter | Manter | Evita boost artificial perto da fonte. |
| `SignatureDistant.bus` | SFX | Manter | Manter | A camada precisa sobreviver ao mute de Ambience. |
| L1 `volume_db` | — | — | -10 a -8 (asset peak -6 dBFS) | Efetivo ~-18 a -16 dBFS; sentido, não doloroso. |
| L5 `volume_db` | — | — | -8 a -6 (porta) / -18 a -14 (sub) | Mais discreto que L2; confirmação, não novo susto. |
| L3 `volume_db` | — | — | -12 a -9 | Elétrico, não “zap”. |
| `door_open_seconds` | 1,2 | **1,2** (não mudar sem asset novo) | 1,4–1,6 | Se estender, o thump do placeholder dessincroniza. |
| `light_failure_seconds` | 1,4 | **1,4** | 1,6 | Alinhar com L3 e com a segunda batida. |
| `ending_hold_seconds` | 3,2 | **3,2** | 3,2–3,6 | 3,2 já dá ~1,8 s de silêncio escuro; 3,6 se o playtest mostrar que ainda falta tempo. |
| `ambience_id` | `&""` (vazio) | **`&""`** | `&""` | O corte é o cue; um loop “after” suaviza a reação. |
| Fade da ambiência | 0,8 s (fixo) | 0,8 s (não há export) | **0,2–0,3 s** para ID vazio | “Corte” não é “suck out”; mudança pequena no `SoundManager`. |
| Música na janela | 0 dB relativo (continua) | Sem mudança no P0 | **-10 a -12 dB** por 2,6–2,8 s, ou parada | A música mascara o sub e o corte. |
| `ui_resume` no `t=0` | Toca (0,2 s, 440→660 Hz) | Sem mudança no P0 | **Suprimir quando a pausa era `lore`** | Blip brilhante de menu compete com o beat. |

**Cálculo de referência para o som posicional:** o `AudioStreamPlayer3D` do
Godot usa, por padrão, o modelo *inverse distance*:
`atenuação = unit_size / (unit_size + distância)`. Com `unit_size = 10` e
distância ≈15,3 m, a atenuação é `10 / 25,3 ≈ 0,40`, ou ~-8,1 dB. Com
`volume_db = -6` e bus SFX em -4 dB, o efetivo fica em ≈-18,1 dBFS. Com
`volume_db = -3` e `unit_size = 11`, a atenuação é `11 / 26,3 ≈ 0,42`
(~-7,6 dB), e o efetivo sobe para ≈-14,6 dBFS — cerca de 3,5 dB mais presente,
sem parecer colado. Medir por escuta: o modelo não é a lei física de queda
quadrática.

### 3.5 O que dá para fazer só com os exports/cena atuais

**Dá para fazer (P0):**

- **Ajustado (P0.1):** `SignatureDistant` na cena com `volume_db`, `unit_size`,
  `max_distance`, `panning_strength`, `pitch_scale` e `bus`. Filtro de atenuação
  continua pendente de escuta.
- Ajustar `door_open_seconds`, `light_failure_seconds`, `ending_hold_seconds`,
  `ambience_id`, `door_open_offset` e os `NodePath` no `SignatureMoment`.
- Ajustar volumes-base em `default_bus_layout.tres` (Music/Ambience) para o corte
  ficar mais perceptível. Isso não é código, mas afeta o jogo inteiro; validar por
  escuta.
- Testar a pose real de coleta com olhos fechados/de costas e medir o tempo até
  a percepção.

**Não dava para fazer só com os exports/cena de então (P1 implementado):**

- Criar uma camada **não posicional** de sub/pressão — resolvido com
  `pressure_player_path` e `SignaturePressure`.
- Criar uma **segunda batida** aos 1,8 s — resolvido com
  `second_beat_delay_seconds` e os dois players de confirmação.
- Fazer o corte de ambiência em 0,2–0,3 s — resolvido no `SoundManager`, sem
  mudar a assinatura de `ambience_requested`.
- **Duckar a música** durante a janela — resolvido com `duck_music()`.
- **Suprimir o `ui_resume`** no fechamento do lore — resolvido no
  `SoundManager`.
- Tocar um som de **falha elétrica** na `LightCold` — ainda pendente (P1.6).
- **Legendar** sons não falados ou dar **vibração** — ainda pendente (P2);
  `subtitles_enabled` cobre narração de lore, não ambiência/SFX.

### 3.6 O que exige novo som/asset ou pequena extensão de código

Sem criar autoload, middleware ou dependência externa. As extensões propostas
ficam no `SignatureMoment` (exports), no `SoundManager` (fade/duck) e, se
aprovado, em um sinal de legenda no `EventBus` (P2).

| Necessidade | Menor caminho dentro do contrato | Esforço | Observação |
|---|---|---|---|
| L1 pressão não posicional | Novo `AudioStreamPlayer` na cena + export `pressure_player_path: NodePath`; `play()` no `_play_moment()` | 0,5–1 dia | Não passa pelo pool de SFX; não é cortado por outros one-shots. |
| L2 porta distante | Novo WAV + trocar o `stream` do `SignatureDistant` | 0,5 dia | Pode ser só cena, sem código. |
| L3 falha elétrica | Novo `AudioStreamPlayer3D` na `LightCold` + export `light_audio_player_path`; `play()` junto com `_fail_light()` | 0,5 dia | Sincronizar com o tween da luz. |
| L5 segunda batida | Novo player + export `second_beat_player_path`; `play()` com `create_timer(1.8)` ou `Tween` | 0,5–1 dia | Timer com `process_always` para funcionar se pausar. |
| L4 corte rápido | `SoundManager._fade_out_ambience` usar 0,2–0,3 s quando o ID for vazio; crossfade de setor continua 0,8 s | 0,5 h | Não mudar a assinatura de `ambience_requested`. |
| L6 duck de música | Novo export `music_duck_db`/`music_duck_seconds` no `SignatureMoment` + método `duck_music()` no `SoundManager`, ou usar um `music_context` “signature” com track de 3,2 s | 0,5–1 dia | Evitar parar a música via contexto vazio: o resume pode reiniciar. |
| L8 `ui_resume` | `GameManager` guardar o motivo da última pausa; `SoundManager` não tocar `ui_resume` se foi `lore` | 1–2 h | Não afetar pausa de menu. |
| Captions | `EventBus.caption_requested(text_key, duration)` + overlay no HUD + chaves de tradução | 1–2 dias | P2; requer ADR por ampliar o EventBus. |
| Haptics | `Input.start_joy_vibration` no `SignatureMoment` ou componente no player + opção `haptics_enabled` | 0,5–1 dia | P2; gamepad apenas. |

### 3.7 A segunda batida: por que e como

**Por quê.** A primeira batida (sub + corte) diz “a sala mudou”. A segunda diz
“a mudança está ali, vire”. Ela preenche o intervalo de 1,4–3,2 s, que hoje é
silêncio com música, e dá uma recompensa perceptiva para quem virou. Sem ela, o
jogador que não virou só vê o ending e pode achar que o jogo “acabou do nada”.

**Quando.** Entre 1,8 e 2,0 s. Antes disso, o jogador ainda está processando o
texto e o primeiro beat; depois de 2,2 s, sobra pouco tempo antes do ending.

**O que.** Um metal se acomodando/estrutura cedendo: corpo grave (70–110 Hz) +
ressonância metálica (300–800 Hz), 1,6 s, sem transiente forte, sem riser. Nível
efetivo -18 a -16 dBFS, mais discreto que a porta. Um pequeno pulso não
posicional de sub (0,8 s, -22 a -18 dBFS) garante que quem não virou ainda sinta
algo.

**O que não fazer.** Não tocar o mesmo `gate_transition` duas vezes: soa como
duas portas. Não usar um riser ou um acorde que “resolve”; isso é vocabulário de
jumpscare/triunfo. Não colocar a segunda batida depois de 2,6 s; o ending chega
em 3,2 s.

**Alternativa de uma batida contínua.** Se a equipe preferir um evento único,
estender `door_open_seconds` para 1,6–1,8 s e usar um asset de porta com acento
mecânico em 1,6 s; a falha de luz vai até 1,8–2,0 s e a espera do ending para
3,4 s. É mais simples, mas perde a separação “primeiro eu percebo, depois eu
viro”. Recomendação: duas batidas.

### 3.8 Erros a evitar

- Sub alto ecurto = jumpscare. O sub deve ter ataque lento e cauda; o corte faz
  o trabalho.
- `panning_strength = 0` no único som de porta = perde a direção. Use uma camada
  não posicional separada.
- `unit_size` alto (20+) = a porta parece estar ao lado. Prefira volume + filtro
  de distância.
- Confiar só no texto do Registro II. Ele é pista narrativa, não cue de áudio.
- Deixar `ui_resume` tocar no `t=0`. É um blip de menu competindo com o beat.
- Usar `gate_transition.wav` como “som distante” na produção. É placeholder e
  tem thump de porta próxima.
- Colocar L1/L4 só na ambiência. Se o jogador mutar Ambience, o beat desaparece.

### 3.9 Estado da implementação (P1 + P2)

Implementado no graybox, dentro do contrato atual:

| Item | Onde | Estado |
|---|---|---|
| L1 pressão não posicional | `SignaturePressure` em `sector_01.tscn` | `sfx_signature_pressure_01.wav`, bus `SFX`, `volume_db=-8`. |
| L2 porta distante | `SignatureDistant` | `sfx_signature_distant_door_01.wav` próprio, `volume_db=1`, `unit_size=11`, `panning_strength=0.5`. |
| L3 falha elétrica | `SignatureLightFailure` em `SignatureMoment` | `sfx_signature_light_failure_01.wav`; export `light_failure_player_path`; dispara junto do tween da luz. |
| L5 segunda batida | `SignatureSecondBeat` (3D) + `SignatureSecondPulse` (global) | Toca aos 1,8 s; o 3D fica na passagem, o pulso garante leitura de costas. |
| Coleta como evidência | `SoundManager.DEFAULT_SFX_PATHS[&"item_pickup"]` | `sfx_item_evidence_01.wav` (papel/fita); mesmo ID e bus, sem chime. |
| Corte rápido de ambiência | `SoundManager.set_ambience(&"")` | `0,2 s`; crossfade de setor continua `0,8 s`. |
| Duck de música | `SoundManager.duck_music()` | `-10 dB` por `2,8 s`, com ataque `0,15 s` e retorno `0,35 s`. |
| `ui_resume` suprimido | `SoundManager._on_game_state_changed()` | Pausa `lore` não toca blip; menu continua. |
| Mix | `default_bus_layout.tres` | `Music -16` / `Ambience -14` (provisório medido). |
| Legendas de sons | `EventBus.caption_requested` + `%CaptionPanel` no HUD | Opcional em `sound_captions_enabled`; fila de 2 linhas; chaves sem spoiler. |
| Vibração | `EventBus.haptic_requested` + `SettingsManager` | Opcional em `haptics_enabled`; só com gamepad; duas batidas pedem pulso. |
| Listener 3D | `scenes/main/game.tscn` | **Corrigido na escuta do P1:** `AudioListener3D` fixo removido; a câmera do Player é o listener. Regressão em `audio_smoke`. |

Ainda pendente: validação com 5–8 jogadores, escuta em alto-falante pequeno e
decisão final de loudness. Os WAVs novos são placeholders CC0 gerados por
`tools/generate_signature_audio.py`.

**Achados da escuta técnica do P1 (2026-12-13):** o bed medido no ponto do
jogador ficou em ~−31,5 dBFS RMS e o pico do evento em −14,8 dBFS, com 14,8 dB
de headroom e sem limitador. A primeira batida é um swell (pico em ~0,7 s), não
um transiente; a segunda fica ~6 dB acima do bed. A pressão tem 16 dB de
diferença entre 20–120 Hz e 120–500 Hz, então pode sumir em notebook/TV sem
subwoofer. A porta a 17 m tem apenas 0,8 dB de diferença L/R isolada; o panning
não codifica frente/trás. Detalhes em `production/reports/listening-signature-p1.md`.

**Achados da escuta técnica do P2 (2026-12-14):** a porta e a segunda batida
ficavam abaixo do bed duckado. Com o mix novo e os níveis corrigidos, a porta
subiu ~6,4 dB e a segunda batida ~6,9 dB; as duas ficam 12–13 dB acima do bed
na janela do evento. O bed duckado caiu ~4 dB com `Music -16` / `Ambience -14`.
Números em `production/reports/listening-signature-p2.md`; protocolo humano em
`production/playtests/signature-p1/`.

---

## 4. Mix e dinâmica

### 4.1 Alvos por bus

Os valores de bus são **trims operacionais**; LUFS é alvo de medição. Os
placeholders atuais são pequenos e normalizados, então os números abaixo são um
ponto de partida para escuta, não uma verdade medida.

| Bus | Atual | Alvo provisório | Conteúdo | Alvo de loudness/peak |
|---|---:|---:|---|---|
| `Master` | 0 dB | 0 dB | Soma final + limiter | -20 a -18 LUFS-I em gameplay; -18 em morte/ending; true peak ≤ -1,0 dBTP |
| `Music` | -16 dB | -16 dB | Trilhas/drones | -24 a -20 LUFS-I em gameplay; -20 no menu; -18 no ending |
| `SFX` | -4 dB | -4 dB | Passos, foco, item, porta, stingers, assinatura | -18 a -12 LUFS-S em eventos; one-shots com peak -6 a -3 dBFS |
| `UI` | -8 dB | -8 dB | UI e narração de lore | -22 a -18 LUFS-I; narração inteligível |
| `Ambience` | -14 dB | -14 dB | Loops de menu/setor | -30 a -26 LUFS-I; chão, nunca protagonista |

**Por que subir Ambience e descer Music:** a música estava 6 dB acima da
ambiência no layout, mas a ambiência é a identidade do jogo. O alvo é a
ambiência ser o chão audível e a música uma textura 2–4 dB abaixo. O corte de
ambiência fica muito mais perceptível. O P2 aplicou `Music -16` / `Ambience -14`
como **provisório medido**: o bed duckado caiu ~4 dB e as camadas do evento
passaram a ficar 12–13 dB acima dele. Ainda é decisão de escuta; se a ambiência
“engolir” os passos, subir o SFX ou reduzir o loop, não a música.

### 4.2 Headroom e limiter

- `AudioEffectHardLimiter` no `Master` é **rede de segurança**, não compressor
  de mixagem. Manter `pre_gain` em 0 e ceiling em **-1,0 dBTP** (se o placeholder
  estiver em -0,1, ajustar).
- Deixar 3–6 dB de headroom antes do limiter no momento mais alto (ending
  stinger + música + cauda). Redução do limiter **≤ 3 dB**; se passar, baixar o
  asset/trim, não “empurrar” o limiter.
- One-shots com peak de asset em **-6 a -3 dBFS**, não 0,9 normalizado. O
  `item_pickup` atual (0,82) e o `gate_transition` (0,9) somam com outros
  one-shots; o limiter segura, mas pode bombear.
- Sem reverb convolution, sem `AudioEffectReverb` no Master. Se precisar de
  espaço, um reverb curto e barato no bus SFX, com wet baixo; não no momento
  assinatura (o silêncio é o efeito).

### 4.3 Relação música / ambiência / SFX

- **Exploração:** ambiência é o chão; música 2–4 dB abaixo; SFX 6–10 dB acima do
  chão. Passos e foco ficam audíveis sem competir com o room tone.
- **Momento assinatura:** ambiência cai para -inf; música duck -10 a -12 dB;
  L1/L2/L3 são os únicos eventos; L5 é a segunda batida. O silêncio entre 2,2 e
  3,2 s é intencional.
- **Menu:** música pode liderar (mas sem melodia épica); ambiência 3–4 dB abaixo;
  UI acima.
- **Leitura:** narração no UI é a prioridade; música/ambiência -4 dB; passos
  param porque o jogador está pausado.
- **Morte/ending:** stingers e música lideram; ambiência some em 0,8 s; UI de
  menu não compete.

### 4.4 Comportamento em pausa, menu, leitura, morte e ending

| Estado | Música | Ambiência | SFX | UI | Observação |
|---|---|---|---|---|---|
| **Menu** | `menu` | `menu` | nenhum | `ui_*` | O prédio em repouso. |
| **RUNNING — setor 01** | `gameplay` | `sector_01` | passos, foco, item, porta | pause | Estado normal. |
| **RUNNING — assinatura** | duck/stop | corte rápido | L1/L2/L3/L5 | resume suprimido | 0–3,2 s. |
| **PAUSED — menu** | `gameplay` (-3 dB) | `sector_01` (-2 dB) | nenhum | `ui_pause`/`ui_resume` | O mundo continua, mas recua. |
| **PAUSED — lore** | `gameplay` (-4 dB) | `sector_01` (-4 dB) | nenhum | narração + `ui_*` | A leitura manda. |
| **GAME_OVER** | `game_over` | fade 0,8 s | `death_stinger` | reinício | Corte, não espetáculo. |
| **ENDING** | `ending` | fade 0,8 s | `ending_stinger` | retorno | Ambiguidade, não triunfo. |
| **Transição de setor** | `gameplay` | crossfade 0,8 s | `gate_transition` | — | Porta pesada; nova base. |

### 4.5 Riscos de clipping e de mono

- **Soma de one-shots:** `item_pickup` + `gate_transition` + `ending_stinger`
  podem coincidir em fluxos rápidos. O pool de 4 vozes evita corte, mas não soma;
  o limiter protege. Ainda assim, baixar peaks e revisar o `SFX` trim.
- **Sub + porta + ending:** no momento assinatura, L1/L2/L3 não coincidem com o
  ending stinger (3,2 s depois). Se a segunda batida atrasar, não deixar passar
  de 2,6 s para não somar com o ending.
- **Mono:** todo 3D é mono; a ambiência e a música devem ser mono-compatíveis.
  Testar em um alto-falante só; se o sub sumir, o harmônico 90–140 Hz está fraco.
- **Fadiga:** evitar tons sustentados em 2–4 kHz; o ouvido cansa e o horror vira
  irritação. Preferir 300–800 Hz para metal e 5–8 kHz para ar.
- **Limiter bombeando:** se o limiter reduzir >3 dB no ending, a música e o
  stinger estão altos demais; reequilibrar, não aumentar o ceiling.

### 4.6 Custo de runtime

- O template já tem 1 música, 1 UI, 4 SFX, 2 ambiência, 1 passo 3D e 1 assinatura
  3D. Adicionar L1/L3/L5 leva a ~3 players extras; total < 12 vozes.
- Todos os streams 3D são mono; loops de ambiência/música podem ser mono ou
  estéreo mono-compatível. Sem convolution, sem reverb pesado, sem processamento
  por frame.
- `max_distance` limita a propagação; não há oclusão dinâmica. O custo de CPU é
  desprezível frente ao orçamento de 16,67 ms (60 FPS).
- Medir com `tools/perf_check.sh --headless` e `--windowed`; comparar p95 antes/
  depois. Se o p95 subir mais que ~0,1 ms, investigar, mas o esperado é ruído.

---

## 5. Coerência arte/áudio (curta)

### 5.1 O que o relatório visual já fixou

`production/reports/polish-01-visual.md` define:

- Tom frio, baixo contraste, sombras pesadas, névoa curta; `WorldEnvironment`
  com `ambient_light_energy = 0.28`, `tonemap_exposure = 1.05`, `adjustment`
  (brightness 0.98, contrast 1.12, saturation 0.85), fog density 0.012, sem SSAO/
  glow/volumetric fog.
- Guia de luz: **âmbar quente = interesse/coleta**, **azul frio = saída**,
  **vermelho = perigo/void**. `LightCold` com energia 1.1 e range 8.5;
  `LightVoid` com flicker sutil; `LightExit` no setor 02.
- 3 luzes com sombra no setor 01, 2 no setor 02; sem novas luzes.
- Leitura espacial: a lanterna do player é a ferramenta; a reação visual pode
  nascer fora do campo de visão na pose de coleta de B.

### 5.2 Como o beat acompanha luz, fog e paleta

| Momento | Visual (já existe) | Áudio (alvo) | Coerência |
|---|---|---|---|
| 0,0–0,3 s | `LightCold` começa a piscar; corredor ainda iluminado | Sub/pressão + corte de ambiência | O “corpo” sente antes de ver; a luz confirma. |
| 0,3–0,8 s | Flicker da `LightCold`; painel começa a deslizar | Porta distante + tick elétrico | A luz e o metal contam a mesma história. |
| 0,8–1,4 s | Porta abre; luz cai a 0; corredor escurece | Acento da porta + cauda do sub | A passagem é um “vão” escuro, não um efeito. |
| 1,4–1,8 s | Corredor escuro; fog/fundo apagado | Silêncio; música duck | O vazio é o evento. |
| 1,8–2,0 s | Nenhum novo visual obrigatório | Segunda batida (metal se acomoda) | O som chama o olhar de volta ao vão. |
| 2,2–3,2 s | Escuro; ending overlay só no fim | Quase silêncio | O jogador lê o que mudou. |
| 3,2 s | Overlay de ending | Stinger + música | O desfecho é consequência, não susto. |

### 5.3 Ajustes de cena recomendados (não editados)

Nada nesta seção foi aplicado; são recomendações para o dono da cena.

| # | Recomendação | Onde | Custo | Por que |
|---|---|---|---|---|
| **R1** | Pulso curto da `LightCold`: energia 1.1→1.4 e range 8.5→11 por ~0,4 s no início da reação, antes de falhar | `sector_01.tscn` / tween | 1 tween, sem luz nova | Pode iluminar o corredor/periferia por um instante, mesmo de costas. |
| **R2** | Pulso de luz ambiente global: `ambient_light_energy` 0.28→0.36 por 0,2 s e volta, sincronizado com o sub | `game.tscn` (`WorldEnvironment`) | 1 tween | É visível de qualquer direção; melhor redundância visual sem UI. |
| **R3** | Pulso leve da `LightFill` (0.35→0.5) na segunda batida | `sector_01.tscn` | 1 tween | Reforça o “turn cue” sem nova luz. |
| **R4** | Fog density 0.012→0.015 por 1,5 s a partir de 1,2 s | `game.tscn` | 1 tween | Faz o vão aberto parecer mais profundo/escuro. |
| **R5** | Não adicionar camera shake, flash branco ou partícula | — | — | Anti-jumpscare; `reduce_motion` não cobre flash. |

**Prioridade visual:** R2 + R1 são as mais valiosas; R3/R4 são opcionais. Se só
uma for possível, **R2** (pulso ambiente) é a que funciona de costas. Não usar
UI/popup para “avisar”; o brief proíbe e a solução sonora já cobre.

### 5.4 Teste de leitura espacial

1. Ficar na pose natural de coleta de B, olhando para +Z.
2. Fechar o lore e **não mexer no mouse** por 1,5 s.
3. Perguntar: “aconteceu algo?”; “de onde veio?”; “você sentiu vontade de virar?”
4. Repetir com olhos fechados e com áudio apenas.
5. Repetir com vídeo apenas (sem áudio) e ver se R2/R1 + lore bastam.
6. Meta: 4/5 percebem a mudança antes de 1,5 s; 4/5 viram antes do ending.

### 5.5 Escuta técnica do P1 (2026-12-13)

Antes da sessão humana, o Master real do motor foi capturado no ponto de coleta
do item B (`AudioEffectCapture`, 3,6 s). O que isso mudou:

- **Listener 3D:** o `game.tscn` tinha um `AudioListener3D` fixo em `(0, 1.6, 0)`,
  herdado do baseline. Todo som 3D era ouvido da origem, não da câmera: a porta
  não seguia o jogador nem girava. O nó foi removido e a câmera do Player passou
  a ser o listener; `audio_smoke` agora impede a reintrodução.
- **Nível:** pico do evento em −14,8 dBFS, bed em ~−31,5 dBFS RMS, sem atuação
  do limitador. Há headroom para subir o mix se a escuta humana pedir.
- **Duas batidas:** a primeira é um swell com pico em ~0,7 s; a segunda tem
  transiente e médio, ~6 dB acima do bed. São distintas, mas a primeira não é
  um “hit” imediato.
- **Sub x médio:** a pressão é 16 dB mais forte em 20–120 Hz do que em
  120–500 Hz. Em notebook/TV sem sub, a porta e a segunda batida carregam o
  evento; a pressão pode sumir.
- **Panning:** a porta isolada tem 0,8 dB de diferença L/R a 17 m. O panning de
  amplitude não distingue frente/trás; a direção fina é visual. O roteiro do
  playtest não deve prometer “direção da porta”.

Relatório completo: `production/reports/listening-signature-p1.md`.

### 5.6 Escuta técnica do P2 (2026-12-14)

Mesma pose e mesmo método, com dois presets de bus (`old`/`new`), o bed duckado
capturado com `SFX` mudo e cada camada capturada sozinha. O que mudou:

- **Porta e segunda batida estavam mascaradas** no P1: a porta isolada tinha
  RMS −40,5 dBFS e a segunda batida −42,2 dBFS, abaixo do bed duckado (~−37,4).
  Com os assets novos, `+1 dB` na porta, `+5 dB` na segunda batida e o mix novo,
  a porta foi para RMS −33,7 / pico −20,6 e a segunda para RMS −35,3 / pico
  −19,4: **12–13 dB acima** do bed duckado.
- **Mix:** o bed duckado caiu de −37,4 para −41,3 dBFS RMS (~4 dB), o que abre
  espaço para o evento sem subir o SFX.
- **Espectro da porta:** continua liderada pelo sub, mas ganhou modos em
  145–330 Hz; é a única camada do beat com médio relevante (no ponto do jogador,
  ~22 dB acima da pressão nessa banda).
- **Falha elétrica:** estalo + zumbido com médio/agudo; atravessa alto-falante
  pequeno e sincroniza com o tween da luz.
- **Coleta:** papel/fita em 500 Hz–8 kHz, pico em ~104 ms. Deixou de ser chime.
- **Headroom:** pico do evento em −12,5 dBFS e o da coleta em −12,8 dBFS; o
  limitador não atuou.

Relatório completo: `production/reports/listening-signature-p2.md`.

---

## 6. Acessibilidade e redundância de canais

### 6.1 O que já existe

| Recurso | Onde | Cobertura | Limite |
|---|---|---|---|
| Legendas de narração | `SettingsManager.subtitles_enabled`, `LoreReader` | Mostra o texto quando o lore tem áudio; lore só-texto continua visível | Não cobre SFX por si só. |
| Legendas de sons | `SettingsManager.sound_captions_enabled`, `hud.gd` | Fila no HUD para eventos não verbais via `caption_requested` | Não legenda passos/UI; texto sem spoiler. |
| Vibração | `SettingsManager.haptics_enabled`, `EventBus.haptic_requested` | Pulsos nas duas batidas com gamepad conectado | Sem gamepad no PC/headless; é redundância, não substituto. |
| Volume por bus | `SettingsManager.set_bus_volume` | Master, Music, SFX, UI, Ambience (0–1, mute em 0) | Não há “night mode”/compressão. |
| Redução de movimento | `SettingsManager.reduce_motion`, `CameraComponent` | Desliga bob/shake de câmera | Porta/luz continuam animando (correto). |
| Escala de texto | `SettingsManager.ui_text_scale` | 100–150% | Não afeta áudio. |
| Remapeamento | `SettingsManager` | Teclado/gamepad | Não afeta áudio. |
| Localização | `TranslationServer`, `strings.csv` | pt_BR/en/es, incluindo chaves de legenda de som | Chave nova exige as três colunas. |
| Headless | `SoundManager`, `SignatureMoment` | Não inicia playback; roteamento testado | Não valida percepção. |

### 6.2 O que falta

| Lacuna | Impacto | Menor solução | Status |
|---|---|---|---|
| Legenda de sons não falados | Jogador surdo não recebe o beat da porta/sub | Overlay de caption no HUD + `caption_requested` | **Feito no P2** (`sound_captions_enabled`). |
| Cue visual não direcional | Jogador de costas não vê a reação | R2 (pulso ambiente) ou R1 (pulso da luz) | P1/P2 pendente. |
| Vibração | Jogador com gamepad e sem áudio não sente o beat | `Input.start_joy_vibration` opcional | **Feito no P2** (`haptics_enabled`). |
| Duck de música/ambiência na leitura | Narração compete com o loop | Duck por motivo de pausa | P2 pendente. |
| “Night mode”/compressão | Volume baixo à noite esconde detalhes | Compressor leve no Master, opcional | P2 pendente. |
| Teste de mono/caixa de TV | Sub pode sumir | Harmônico 90–140 Hz + teste | P1; asset novo tem médio, teste pendente. |

### 6.3 Legenda de sons não falados

Implementado no P2. O overlay de legenda fica no HUD (não é popup de objetivo):

- Linha inferior, no máximo 2 linhas, 2,0–2,5 s, sem bloquear input.
- Opção separada `sound_captions_enabled` (não depende de `subtitles_enabled`,
  que continua sendo narração de lore).
- Fila em `hud.gd`/`hud.tscn` (`%CaptionPanel`, `%CaptionLabel`,
  `%CaptionTimer`); ao sair de `RUNNING`, a fila é limpa.
- Chaves em `translations/strings.csv`:
  - `CAPTION_SIGNATURE_OPEN` — “Um zumbido grave; estalos elétricos e uma porta
    ao longe.”
  - `CAPTION_SIGNATURE_SECOND_BEAT` — “Metal se acomoda ao longe.”
- Não legendar cada passo ou cada clique de UI; só eventos de leitura
  narrativa/espacial.
- Implementação: `EventBus.caption_requested(caption_key, duration)` consumido
  pelo HUD; **sem autoload novo**.
- O texto descreve o som, não o significado. “A passagem abriu” seria spoiler.

### 6.4 Vibração

Implementado no P2:

- Opcional e desligável (`haptics_enabled`); gamepad apenas.
- `SignatureMoment` emite `EventBus.haptic_requested` nas duas batidas
  (0,20/0,55/0,40 no início e 0,15/0,28/0,22 aos 1,8 s; o segundo é mais fraco).
- `SettingsManager` chama `Input.start_joy_vibration` só com a opção ligada e
  `Input.get_connected_joypads()` não vazio; sem gamepad, não faz nada.
- Não usar vibração contínua nem “rumble” de combate.
- Não acoplar a `reduce_motion`; são opções diferentes.

### 6.5 Testes de canal

| Teste | O que desliga | Critério |
|---|---|---|
| Só áudio | Vídeo/monitor desligado ou olhos fechados | 4/5 descrevem “a sala mudou” antes de 1,5 s. |
| Só vídeo | Áudio mudo | 4/5 percebem R2/R1 + porta/luz + texto. |
| Ambos | Padrão | 4/5 viram e explicam o ending. |
| Legendas on/off | `sound_captions_enabled` | Legenda de som aparece/some; narração de lore independe. |
| Vibração on/off | `haptics_enabled` | Pulso nas duas batidas só com gamepad e opção ligada. |
| Redução de movimento | `reduce_motion` | Porta/luz continuam legíveis; sem shake. |
| Mono | Um alto-falante | Sub não some; sem cancelamento. |
| Volume 50% | SFX/Ambience pela metade | Beat ainda audível; sem distorção. |
| Mute Ambience | Bus Ambience em 0 | L1 (SFX) ainda toca; corte não é a única pista. |
| Mute SFX | Bus SFX em 0 | Visual + lore + caption (se houver) bastam. |
| Headless | `--headless` | Sem playback, sem `ERROR`/`WARNING`; `validate.sh` verde. |

### 6.6 Regras de mix para acessibilidade

- Nunca colocar cue crítico **só** em `Ambience` ou `Music`. O beat principal
  (L1) vai no `SFX`.
- SFX críticos têm redundância visual (R2/R1) e, se possível, caption.
- Narração no `UI`, com música/ambiência ducked.
- Evitar depender de panning para informação crítica; usar camada não posicional.
- O limiter protege, mas não substitui headroom; não usar “volume boost” como
  acessibilidade.

---

## 7. Implementação no contrato atual

### 7.1 Campos e sinais usados

| Sinal/campo | Quem emite | Quem consome | Uso no momento assinatura |
|---|---|---|---|
| `EventBus.item_collected(item_id)` | `ItemManager` | `SignatureMoment`, `SoundManager` | Arma a reação e toca `item_pickup`. |
| `EventBus.game_state_changed(previous, current)` | `GameManager` | `SignatureMoment`, `SoundManager` | Inicia a reação em `RUNNING`; troca música/ambiência. |
| `EventBus.ambience_requested(ambience_id)` | `SignatureMoment` | `SoundManager.set_ambience` | ID vazio = fade-out da ambiência. |
| `EventBus.sector_changed(sector_id)` | `LevelManager` | `SoundManager` | Base de ambiência por setor. |
| `EventBus.ending_requested(ending_id)` | `GameManager` | `SoundManager` | Stinger de ending; hoje ignora o ID. |
| `EventBus.player_died(cause)` | `GameManager` | `SoundManager` | Stinger de morte. |
| `SignatureMoment.distant_player_path` | Cena | `SignatureMoment` | Player 3D da passagem. |
| `SignatureMoment.pressure_player_path` | Cena | `SignatureMoment` | Camada L1 não posicional. |
| `SignatureMoment.second_beat_player_path` / `second_pulse_player_path` | Cena | `SignatureMoment` | L5 posicional + confirmação global. |
| `SignatureMoment.music_duck_db` / `music_duck_seconds` | Cena/script | `SoundManager.duck_music` | Duck da música na janela. |
| `SignatureMoment.ending_hold_seconds` | Cena/script | `GameManager.hold_next_ending` | Espera do ending automático (3,2 s). |
| `SoundManager.set_ambience` | Autoload | — | Crossfade/fade-out; default 0,8 s. |
| `SettingsManager.subtitles_enabled` | Autoload | `LoreReader` | Legendas de narração; não cobre SFX. |

**Contrato preservado:** nenhum autoload novo, nenhum middleware, nenhuma
dependência externa. As extensões propostas são exports de cena e métodos
internos do `SoundManager`/`GameManager`.

### 7.2 Dados de cena

| Nó/cena | Valor atual | Papel |
|---|---|---|
| `sector_01/ItemB` | `(6, 1, 4)` | Pose de coleta; referência de legibilidade. |
| `sector_01/DoorPanel` | `(0, 1.35, -11.92)` | Passagem; alvo do som distante. |
| `sector_01/LightCold` | `(0, 3.2, -9.5)`, energia 1.1, range 8.5 | Falha visual; alvo de L3. |
| `sector_01/SignatureDistant` | `(0, 1.35, -11.85)`, bus SFX, `volume_db=-3`, `unit_size=11`, `max_distance=40`, `panning_strength=0.5`, `pitch_scale=0.95` | Player 3D existente; P0.1 aplicado. |
| `sector_01/SignatureMoment` | `door_panel_path`, `light_path`, `distant_player_path`, `pressure_player_path`, `second_beat_player_path`, `second_pulse_player_path` | Reação por exports; segunda batida em 1,8 s e duck de música. |
| `sector_01/SignaturePressure` / `SignatureSecondBeat` / `SignatureSecondPulse` | players locais no bus `SFX` | L1/L5 implementadas com placeholders. |
| `sector_01/GateToSector02` | `(0, 1.4, -11.85)` | Gate; não é travado pelo momento. |
| `sector_02/ExitPanel` / `LightExit` | `(0, 1.35, -7.92)` / `(0, 3.2, -6.5)` | Saída; ending_escape. |
| `sector_02/EndingTrigger` | `(0, 1.4, -7.2)` | Ending explícito. |
| `game/WorldEnvironment` | ambient 0.28, fog 0.012 | Alvo de R2/R4 (recomendação). |
| `default_bus_layout.tres` | Master/Music/SFX/UI/Ambience + limiter | Alvo de rebalance (P0/P1). |
| `lore_reader/NarrationPlayer` | bus UI | Narração; legendas. |

### 7.3 Placeholder vs alvo

| Item | Estado atual | Alvo | Ação |
|---|---|---|---|
| `SignatureDistant.stream` | `gate_transition.wav` (1,25 s) | `sfx_signature_door_distant_01.wav` (2,2 s) | Substituir; não usar gate transition como assinatura. |
| `SignatureDistant.volume_db` | -3,0 | -3,0 | Aplicado (P0.1). |
| `SignatureDistant.unit_size` | 11,0 | 11 (P0) | Aplicado (P0.1). |
| `SignatureDistant.panning_strength` | 0,5 | 0,5 (P0) / 0,9 + L1 (P1) | Aplicado (P0.1). |
| `SignatureDistant.pitch_scale` | 0,95 | 0,95 (P0, testar) | Aplicado (P0.1); validar por escuta. |
| `ambience_id` | `&""` | `&""` | Manter; o corte é o cue. |
| `door_open_seconds` | 1,2 | 1,2 (P0) / 1,4–1,6 (P1) | Só estender com asset novo. |
| `light_failure_seconds` | 1,4 | 1,4 (P0) / 1,6 (P1) | Alinhar com L3. |
| `ending_hold_seconds` | 3,2 | 3,2 (P0) / 3,2–3,6 (P1) | Manter; validar. |
| `item_pickup.wav` | Chime ascendente 880/1318 + sparkle | Papel/fita, sem nota | Substituir; hoje parece recompensa de loot. |
| `gate_transition.wav` | Porta pesada + thump | Porta próxima (gate) e porta distante (assinatura) separadas | Separar assets. |
| `ending.wav` | Acorde C maior (C3/E3/G3/C4) | Drone/cluster suspenso, sem resolução | Substituir; hoje resolve demais. |
| `ending_stinger.wav` | Acorde + shimmer | Impacto grave + cauda, sem shimmer | Substituir; remover “triunfo”. |
| `death_stinger.wav` | Sweep + cluster | Colapso ambiental + silêncio | Ajustar/substituir. |
| `menu_ambience.wav` | Pad tonal 8 s | Room tone/HVAC 16–24 s | Substituir. |
| `sector_01_ambience.wav` | Pad tonal 12 s | Room tone industrial 16–24 s | Substituir. |
| `sector_02_ambience.wav` | Pad tonal 12 s | Ar frio/estrutura 16–24 s | Substituir. |
| `music/menu_loop.wav` | Pad 8 s | Drone lento, sem melodia | Substituir. |
| `music/gameplay_loop.wav` | Pad 10 s | Drone esparso, sem melodia | Substituir ou usar como fallback. |
| `ui_*.wav` | Tons musicais | Cliques/relés secos | Ajustar; manter inteligibilidade. |
| `footstep*.wav` | 3 walk + 2 run CC0 | Variantes por piso (metal, concreto, papel) | Produção; manter round-robin/jitter. |
| L1/L5 | Implementadas com 3 placeholders | Substituir os WAVs por produção | P1.1/P1.2 feitos; L3 (falha elétrica) continua pendente. |
| Captions/haptics | Não existem | Overlay + vibração opcional | P2. |

### 7.4 Novos WAVs propostos (sem editar o gerador)

**Não editar `tools/generate_audio_placeholders.py`.** Os arquivos abaixo são
propostas de produção; podem ser gerados por um gerador separado aprovado ou
por foley/síntese fora do template. Registrar licença em
`assets/audio/CREDITS.md` e configurar loop/compressão no `.import`.

> **P2:** o gerador separado `tools/generate_signature_audio.py` já produziu
> `sfx_signature_distant_door_01.wav` (2,6 s), `sfx_signature_light_failure_01.wav`
> (1,5 s) e `sfx_item_evidence_01.wav` (0,95 s). A tabela abaixo continua sendo
> o alvo de produção; os nomes realizados estão em `assets/audio/CREDITS.md`.

| Arquivo | Duração | Conteúdo | Loop | Bus | Nível alvo | Observações |
|---|---:|---|---|---|---:|---|
| `sfx_signature_pressure_01.wav` | 2,8 s | Sub 32–55 Hz + harmônico 90–140 Hz + ar filtrado; ataque 0,25 s, pico 0,7 s, cauda 2,6 s | Não | SFX | Peak -6 dBFS; -18 a -16 dBFS efetivo | Sem transiente/clique; high-pass 28 Hz; mono. |
| `sfx_signature_door_distant_01.wav` | 2,2 s | Groan mecânico grave + metal distante; acento em 1,4–1,6 s | Não | SFX | Peak -6 dBFS; -12 a -10 dBFS efetivo | Mono; sem thump de porta próxima; distância é timbre. |
| `sfx_signature_second_beat_01.wav` | 1,6 s | Metal se acomodando: 70–110 Hz + ressonância 300–800 Hz | Não | SFX | Peak -8 dBFS; -18 a -16 dBFS efetivo | Sem transiente forte; não é riser. |
| `sfx_signature_light_failure_01.wav` | 1,2 s | Tick de filamento + queda de hum 50 Hz | Não | SFX | Peak -8 dBFS; -20 a -18 dBFS efetivo | Sem “zap”; combinar com flicker. |
| `sfx_item_paper_01.wav` | 0,45 s | Papel/cartão manuseado, seco | Não | SFX | Peak -6 dBFS | Sem nota musical. |
| `sfx_item_tape_01.wav` | 0,6 s | Caixa de fita + plástico + clique | Não | SFX | Peak -6 dBFS | Sem chime; evidência, não recompensa. |
| `amb_sector_01_roomtone_loop.wav` | 16–24 s | HVAC + metal distante + sub de sala | Sim | Ambience | -26 LUFS-I | Loop sem clique; sem parciais melódicos. |
| `amb_sector_02_air_loop.wav` | 16–24 s | Ar frio + vento externo + estrutura | Sim | Ambience | -26 LUFS-I | Mais ar, menos sala fechada. |
| `mus_menu_drone_loop.wav` | 16–24 s | Drone lento, sem melodia | Sim | Music | -24 LUFS-I | O prédio em repouso. |
| `mus_sector_01_drone_loop.wav` | 24–32 s | Drone grave, filtro lento | Sim | Music | -24 LUFS-I | Textura, não trilha. |
| `mus_ending_truth.wav` | 6–8 s | Quinta grave + batimento lento, sem resolução | Não | Music | -20 LUFS-I | Sem shimmer/major. |
| `mus_ending_escape.wav` | 6–8 s | Vento/ar distante, alívio contido | Não | Music | -20 LUFS-I | Sem fanfarra. |
| `sfx_ending_truth_stinger.wav` | 3–4 s | Colapso grave + cauda metálica | Não | SFX | Peak -6 dBFS | Sem acorde maior. |
| `sfx_ending_escape_stinger.wav` | 2,5–3 s | Vento/porta distante + ar | Não | SFX | Peak -6 dBFS | Sem triunfo. |

**Formato e orçamento:**

| Categoria | Formato | Sample rate | Canais | Loop | Budget |
|---|---|---|---:|---|---|
| SFX one-shot | WAV PCM 16-bit | 44,1 kHz | Mono | Não | < 500 KB por arquivo |
| Ambiência | WAV PCM 16-bit | 44,1 kHz | Mono (mono-compatível) | Sim (`edit/loop_mode=2`) | < 3 MB por loop |
| Música | WAV PCM 16-bit (ou OGG se o pipeline aprovar) | 44,1 kHz | Estéreo mono-compatível | Sim | < 6 MB por faixa |
| Narração | WAV/OGG | 44,1 kHz | Mono | Não | < 2 MB por entrada |
| Total de áudio | — | — | — | — | < 40 MB no build |

Nomes seguem `[categoria]_[contexto]_[nome]_[variante].[ext]`:
`sfx_signature_pressure_01.wav`,
`sfx_signature_door_distant_01.wav`,
`sfx_signature_second_beat_01.wav`,
`sfx_signature_light_failure_01.wav`.

### 7.5 Checklist de aceite

**Fluxo e causalidade**

- [ ] A reação começa **depois** de fechar o lore, em `RUNNING`, não atrás do
      leitor nem durante a pausa.
- [ ] Porta abre, luz falha, ambiência corta e som distante toca na ordem
      esperada.
- [ ] Ending automático espera os 3,2 s; endings explícitos não esperam.
- [ ] Reiniciar/morrer durante a janela não deixa ending fantasma nem áudio
      fantasma na sessão nova.
- [ ] Voltar ao setor 01 com a condição cumprida reaplica o estado final sem
      repetir som/animação.

**Legibilidade do beat**

- [ ] De costas, com olhos fechados, 4/5 percebem a mudança antes de 1,5 s.
- [ ] 4/5 viram antes do ending e veem a porta aberta/corredor escuro.
- [ ] 4/5 explicam o ending: segundo item → lore → sala mudou → porta/luz →
      ending.
- [ ] A segunda batida não parece um segundo susto nem uma segunda porta.
- [ ] O `ui_resume` não toca no `t=0` quando a pausa era do lore.

**Mix e técnica**

- [ ] `SignatureDistant` audível a 15–17 m, sem parecer colado; panning não é a
      única pista.
- [ ] L1 no bus SFX; mutar Ambience não apaga o beat.
- [ ] Limiter reduz ≤3 dB no pico; true peak ≤ -1 dBTP.
- [ ] Sem clipping, sem bombeamento, sem fadiga em 2–4 kHz.
- [ ] Headless: sem playback, sem `ERROR`/`WARNING`; `tools/validate.sh` verde.
- [ ] Performance: +2–3 players, sem convolution; p95 dentro do orçamento
      (60 FPS @1080p).

**Acessibilidade**

- [ ] Só áudio, só vídeo e ambos funcionam.
- [ ] Legendas de lore on/off; caption de SFX (se existir) on/off.
- [ ] `reduce_motion` não esconde porta/luz.
- [ ] Mono/caixa de TV: sub não some.
- [ ] Volume a 50% e mute por bus testados.
- [ ] Captions localizados em pt_BR/en/es (se implementados).

**Conteúdo e manutenção**

- [ ] `gate_transition.wav` não é o som final da assinatura.
- [ ] `item_pickup.wav` não é chime de recompensa na produção.
- [ ] Novos assets em `CREDITS.md`, com licença.
- [ ] Nomes de arquivo seguem a convenção.
- [ ] Nenhum autoload/middleware/dependência externa novo.
- [ ] Nenhuma edição em `tools/generate_audio_placeholders.py` nesta tarefa.

### 7.6 Testes e gate

- **Gate:** `tools/validate.sh` precisa terminar em `OK`, sem `ERROR`/`WARNING`.
- **Áudio:** `tests/audio_smoke.gd` cobre streams, loops, buses, pool e o duck
  de música; `content_smoke.gd` cobre os players L1/L5, o duck, a segunda
  batida e a ausência de `ui_resume` ao fechar o lore. L3, quando entrar, deve
  ser coberto do mesmo jeito.
- **Conteúdo:** `tests/content_smoke.gd` cobre porta, luz, espera e ending; manter
  a cobertura de restart durante a espera.
- **Sondas:** usar scripts temporários em `/tmp/opencode/` para medir tempos e
  volumes; não alterar o projeto.
- **Performance:** `tools/perf_check.sh --headless` e `--windowed`; comparar p95,
  RAM e draw calls. Áudio não deve mover o p95 de forma relevante.
- **Build:** `tools/export_release.sh`; conferir que os assets novos entram no
  staging e que o headless do build não emite warning.

---

## 8. Recomendações priorizadas

### P0 — agora, sem código e sem asset novo

| # | Ação | Onde | Esforço | Critério de verificação |
|---|---|---|---|---|
| P0.1 | **Aplicado em `5631fd3`, revisado no P2:** `SignatureDistant` com `volume_db=1`, `unit_size=11`, `max_distance=40`, `panning_strength=0.5`; o `pitch_scale=0.95` do P0.1 foi retirado no P1 | `sector_01.tscn` | 0,5 h | De costas/olhos fechados, o som é claramente audível; não parece colado; sem clipping. |
| P0.2 | Manter `door_open_seconds=1.2`, `light_failure_seconds=1.4`, `ending_hold_seconds=3.2`; não estender sem asset novo | `SignatureMoment`/cena | 0,2 h | Porta/luz terminam antes do ending; sem dessincronia com o placeholder. |
| P0.3 | **Aplicado no P2 como provisório medido:** `Music -16` / `Ambience -14`; o bed duckado caiu ~4 dB e as camadas do evento ficaram 12–13 dB acima dele. A decisão final continua de ouvido | `default_bus_layout.tres` | 0,5 h | O corte de ambiência fica mais perceptível; passos ainda audíveis; sem clipping. |
| P0.4 | **Feito:** documentar e aceitar as limitações do placeholder: `gate_transition` como som distante, `ui_resume` no `t=0`, fade de 0,8 s | este guia | 0,2 h | Time ciente; P1 cobre. |
| P0.5 | **Kit pronto:** teste de pose real com 5–8 jogadores, C/A/B e dispositivo | `production/playtests/signature-p1/` | 0,5–1 dia | 4/5 percebem antes de 1,5 s; 4/5 viram antes do ending; registrar o que falhou. |
| P0.6 | **Feito:** remover o `AudioListener3D` fixo do `game.tscn`; a câmera do Player é o listener 3D; regressão em `audio_smoke` | `game.tscn`, `tests/audio_smoke.gd` | 0,2 h | Som 3D segue a câmera; L/R deixa de ser idêntico; gate verde. |

**P0 não inclui** mudanças de código, novas cenas, novos assets ou edição do
gerador. É o máximo que dá para fazer sem tocar no contrato.

### P1 — antes do próximo playtest/milestone

| # | Ação | Onde | Esforço | Critério de verificação |
|---|---|---|---|---|
| P1.1 | **Feito:** L1 pressão não posicional com `sfx_signature_pressure_01.wav`, `AudioStreamPlayer` e `pressure_player_path` | `SignatureMoment`/cena/asset | 0,5–1 dia | Fiação coberta; falta playtest 4/5 antes de 1,5 s. |
| P1.2 | **Feito:** L5 segunda batida com `sfx_signature_second_beat_01.wav` + pulso, players e export; toca em 1,8 s | `SignatureMoment`/cena/asset | 0,5–1 dia | Fiação coberta; falta validar que não parece segunda porta. |
| P1.3 | **Feito:** corte rápido de ambiência para ID vazio em 0,2 s | `sound_manager.gd` | 0,5 h | Crossfade de setor continua 0,8 s; sem clique a validar por escuta. |
| P1.4 | **Feito:** `ui_resume` suprimido quando a pausa anterior foi `lore` | `sound_manager.gd` | 1–2 h | `content_smoke` cobre o fechamento do lore; menu mantém o som. |
| P1.5 | **Feito:** duck de música `-10 dB` por `2,8 s` via `music_duck_db`/`music_duck_seconds` | `SignatureMoment`/`SoundManager` | 0,5–1 dia | `audio_smoke`/`content_smoke` cobrem ataque e retorno; falta escuta. |
| P1.6 | **Feito no P2:** L2 porta distante (`sfx_signature_distant_door_01.wav`) e L3 falha elétrica (`sfx_signature_light_failure_01.wav` + player e export) | cena/assets | 1–1,5 dias | Porta/luz sincronizadas; direção preservada; sem “zap”. |
| P1.7 | **Feito no P2:** `item_pickup` aponta para `sfx_item_evidence_01.wav` (papel/fita), mesmo ID e bus | asset | 0,5 dia | Sem chime; ainda audível; não parece loot. |
| P1.8 | **Parcial no P2:** `Music -16` / `Ambience -14` e porta/segunda batida acima do bed; peaks de asset ainda em −5,2/−9,1 dBFS e ceiling do limiter a revisar | assets/layout | 0,5 dia | Limiter ≤3 dB; true peak ≤ -1 dBTP; sem bombeamento. |
| P1.9 | **Feito no P2:** `audio_smoke` cobre o stream de evidência; `content_smoke` cobre L2/L3, legendas e haptics | testes | 0,5 dia | `validate.sh` verde; sem `ERROR`/`WARNING`. |

**Meta de P1:** 4/5 jogadores percebem a mudança de costas e explicam o ending;
áudio-only e vídeo-only continuam legíveis; sem jumpscare.

### P2 — polimento e produção

| # | Ação | Esforço | Critério |
|---|---|---|---|
| P2.1 | **Feito no P2:** captions de SFX no HUD + `caption_requested` + chaves pt_BR/en/es | 1–2 dias | Surdo/baixo volume entende o beat; não vira popup de objetivo. |
| P2.2 | **Feito no P2:** vibração opcional no gamepad via `haptic_requested` | 0,5–1 dia | Beat sentido sem áudio; desligável. |
| P2.3 | Duck de música/ambiência em pausa e leitura | 0,5 dia | Narração e leitura respiram; menu não perde o som. |
| P2.4 | Variantes de ending por `ending_id` (`truth` vs `escape`) | 1–2 dias | Dois endings soam distintos; `SoundManager` usa o ID. |
| P2.5 | Produção de música/ambiência/footsteps finais | 3–5 dias | Identidade “silêncio habitado”; sem melodia de recompensa. |
| P2.6 | Camadas únicas do setor 02 (ar, estrutura, saída) | 1–2 dias | Setor 02 tem identidade sem novo sistema. |
| P2.7 | Ajuste de reverb curto/filtro de distância | 0,5 dia | Espaço sem custo/Unreal; sem convolution. |
| P2.8 | Teste mono/headphone/TV e “night mode” opcional | 0,5 dia | Sub traduz; volume baixo ainda legível. |

### Critérios de medição

| Métrica | Alvo | Como medir |
|---|---|---|
| Percepção de costas | 4/5 antes de 1,5 s | Playtest com olhos fechados, sem virar. |
| Giro e leitura | 4/5 antes de 3,2 s | Playtest; registrar tempo de giro. |
| Compreensão do ending | 4/5 explicam a cadeia | Pergunta aberta pós-sessão. |
| Áudio-only | 4/5 descrevem a mudança | Sem vídeo. |
| Vídeo-only | 4/5 descrevem a mudança | Sem áudio; R2/R1 + lore. |
| Dispositivo pequeno | 3/4 descrevem a mudança | Notebook/TV sem sub; registrar se a pressão sumiu. |
| Limiter | ≤3 dB de redução | Medidor no Master. |
| True peak | ≤ -1,0 dBTP | Medidor. |
| LUFS-I gameplay | -20 a -18 | Medidor; o graybox medido está ~10 LU abaixo, decisão de mastering pendente. |
| Frame time p95 | Dentro do baseline | `perf_check.sh`; sem regressão relevante. |
| Gate | 0 `ERROR`/`WARNING` | `tools/validate.sh`. |

### Riscos e decisões pendentes

| Risco | Probabilidade | Impacto | Mitigação |
|---|---|---|---|
| Sub virar jumpscare | Média | Alto (anti-pilar) | Ataque lento, nível baixo, sem transiente; testar com 5 pessoas. |
| Pressão sub sumir em notebook/TV | Média | Alto | Porta e segunda batida têm médio; testar dispositivo pequeno; se falhar, adicionar médio discreto. |
| Panning não localizar a porta | Média | Médio | Panning de amplitude não codifica frente/trás; aceitar leitura visual e testar `panning_strength` 0,75–1,0. |
| Segunda batida soar como segunda porta | Média | Médio | Timbre diferente, mais grave/curto, nível menor. |
| Corte rápido clicar | Baixa | Médio | Fade de 0,2 s, não 0; teste de loop/click. |
| Duck de música reiniciar no pause/resume | Média | Médio | Estado de duck no `SoundManager`; testar pausa durante a janela. |
| R2/R1 parecer bug visual | Média | Médio | Sutil, sincronizado, sem flash; validar em captura. |
| `ui_resume` continuar no menu | Baixa | Médio | Condicionar apenas a pausa `lore`; testar menu. |
| Novos assets faltarem emderivações | Média | Baixo | Guardar null; não usar `push_error` para opcionais; documentar. |
| Caption spoiler | Baixa | Baixo | Texto ambíguo, opcional, desligável. |
| Haptics ignorado no PC | Alta | Baixo | Opção clara; testar gamepad. |
| Novos WAVs não emendarem | Média | Médio | Loop points, fades, teste de seam; PCM sem compressão em ambiência. |

**Decisão tomada:** **duas batidas** aprovadas e implementadas no P1, porque
separam “perceber” de “virar” e usam melhor a janela de 3,2 s. A escuta técnica
confirma que são distintas; falta a validação perceptiva humana. Uma batida
contínua (porta estendida) continua como alternativa se o playtest mostrar que
a segunda batida soa como “segunda porta”.

---

## Anexo A — Mapa de arquivos e contratos

| Arquivo | Papel neste documento | Pode mudar? |
|---|---|---|
| `design/reference-brief.md` | Tom, pilares, anti-pilares, momento assinatura | Não (referência) |
| `docs/architecture/adr-0011-momento-assinatura.md` | Gate, espera 3,2 s, `ambience_requested` | Não (referência) |
| `production/reports/playtest-signature-moment.md` | Achados de legibilidade/áudio | Não (referência) |
| `production/reports/polish-01-audio.md` | 21 WAVs, buses, eventos, limiter | Não (referência) |
| `production/reports/polish-01-visual.md` | Paleta, luz, fog, leitura | Não (referência) |
| `scripts/environment/signature_moment.gd` | Exports e sequência | Sim (P1, exports) |
| `scripts/autoload/sound_manager.gd` | Ambiência, música, SFX, UI | Sim (P1, fade/duck/UI) |
| `scripts/autoload/event_bus.gd` | Sinais | Só P2 (captions), com ADR |
| `scripts/components/audio/audio_component.gd` | Passos | Não nesta tarefa |
| `scenes/levels/sector_01.tscn` | Porta, luz, `SignatureDistant` | Sim (P0, parâmetros) |
| `scenes/levels/sector_02.tscn` | Ending, saída | Não nesta tarefa |
| `scenes/main/game.tscn` | `WorldEnvironment` | Só recomendação (R2/R4) |
| `default_bus_layout.tres` | Buses/limiter | Sim (P0/P1, trims) |
| `assets/audio/*` | Placeholders | Sim (P1, assets) |
| `tools/generate_audio_placeholders.py` | Gerador | **Não editar** |

## Anexo B — Glossário curto

- **LUFS-I / LUFS-S:** loudness integrada / short-term; alvo perceptual, não
  pico.
- **dBTP:** true peak; teto de segurança do limiter.
- **`unit_size`:** escala da atenuação do `AudioStreamPlayer3D`; no modelo
  *inverse distance*, `atenuação = unit_size / (unit_size + distância)`. Não é
  o raio de volume máximo.
- **`max_distance`:** distância máxima de audibilidade do player 3D.
- **`panning_strength`:** quanto o player 3D é panoramizado; 0 = não posicional.
- **Room tone:** ruído/ambiente contínuo de uma sala; o “silêncio” que não é
  silêncio.
- **Placeholder:** asset/parâmetro provisório; não define a identidade final.
- **Beat:** evento perceptivo curto (não “batida musical”).
