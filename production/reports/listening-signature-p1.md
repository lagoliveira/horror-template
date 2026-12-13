# Escuta técnica do momento assinatura — P1

> **Data:** 2026-12-13
> **Responsável:** Áudio (execução no agente principal)
> **Build/commit de referência:** `1709434` + correção do listener 3D desta sessão
> **Escopo:** medir o mix real do motor no ponto em que o jogador fecha o lore do
> item B, conferir as duas batidas do P1, a atenuação da porta, o corte de
> ambiência, o duck de música e a espacialização. **Não substitui** a escuta
> humana com 5–8 jogadores; prepara e qualifica essa sessão.
> **Veredito:** **CONCERNS** — o P1 está audível e sem clipping, mas a escuta
> revelou um **bug de espacialização** (listener 3D fixo na origem, corrigido
> nesta sessão), uma **primeira batida sem transiente** e uma **dependência de
> sub** que pode sumir em alto-falantes de notebook/TV. Falta a validação
> perceptiva humana.

---

## 1. Por que uma escuta técnica

O gate headless suprime playback; os smoke tests verificam fiação, streams e
flags, não o som que sai do Master. Para não gastar a sessão com 5–8 jogadores
em problemas que dá para medir antes, esta passada capturou o **Master real do
motor** durante o momento, com o Player na pose de coleta do item B.

O que foi medido:

1. Nível e headroom do evento contra o bed de música/ambiência.
2. Envelope das duas batidas (ataque, dip, segunda batida, cauda).
3. Atenuação real da porta a 17 m e o panning resultante.
4. Conteúdo espectral das camadas (sub vs médio), para prever leitura em
   alto-falantes pequenos.
5. Efeito do corte de ambiência e do duck de música no bed.

O que **não** foi medido: preferência, susto, sensação de “silêncio habitado” e
compreensão do ending. Isso é da sessão humana.

---

## 2. Método

| Etapa | Como |
|---|---|
| Carga | `game.tscn` real, setor 01, estado `RUNNING` |
| Pose | Player em `(6, 1, 5.5)`, ao lado do item B, olhando para +Z (porta atrás) e para −Z (porta à frente) |
| Disparo | `SignatureMoment._start()` direto, sem leitor de lore e sem ending, para isolar a reação |
| Captura | `AudioEffectCapture` no bus Master, PCM 16 bits, 44,1 kHz, 3,6 s |
| Controle | Mesma captura sem disparo (bed) e um player 3D de teste 3 m à direita da câmera |
| Análise | `ffmpeg` (`astats`, `ebur128`, bandas), envelope RMS de 100 ms e comparação L/R |
| Sondas | Scripts temporários em `/tmp/opencode/signature-p1/`; nada disso é versionado |

O Master tem um `AudioEffectHardLimiter`; o pico do evento ficou **14,8 dB abaixo
de 0 dBFS**, então o limitador não atuou.

---

## 3. Resultados

### 3.1 Níveis no ponto do jogador

| Sinal | RMS | Pico | Leitura |
|---|---:|---:|---|
| Bed sem evento (3,6 s) | −31,5 dBFS | −21,9 dBFS | música + ambiência antes do beat |
| Evento, de costas (3,6 s) | −27,3 dBFS | −14,8 dBFS | +4,2 dB RMS sobre o bed |
| Evento, de frente (3,6 s) | −27,2 dBFS | −15,3 dBFS | praticamente igual |
| Loudness integrado (costas) | −29,0 LUFS | — | amostra curta, com muito bed |

O evento tem **14,8 dB de headroom** até 0 dBFS. Não há clipping nem compressão
do limitador. O bed medido é o trecho inicial do loop de gameplay (o mais alto);
em outros pontos do loop o contraste tende a ser maior.

### 3.2 Envelope das duas batidas

Janelas RMS de 100 ms, captura de costas:

```
0,0–0,1 s  −36,1 dBFS   bed
0,1–0,2 s  −30,1        ataque da pressão
0,2–0,3 s  −24,4
0,3–0,7 s  −23,0 a −21,9   corpo da 1ª batida
0,8–1,7 s  −23,3 a −33,1   dip
1,8–2,1 s  −27,9 a −26,8   2ª batida
2,2–2,8 s  −34,0 a −36,8   cauda
2,8–3,6 s  −32,1 a −32,6   bed + cauda baixa
```

Leituras:

- A **primeira batida é um swell**, não um transiente: o pico do WAV de pressão
  está em ~703 ms. O ataque de 250 ms foi intencional para não virar jumpscare,
  mas significa que o “beat 1” chega tarde em relação ao corte de ambiência.
- A **segunda batida é distinta**: sobe ~6 dB acima do bed e tem conteúdo de
  médio (120–500 Hz) que a pressão não tem.
- O dip entre as batidas é de ~11 dB, não silêncio. O “silêncio habitado” é
  relativo; o bed de música duckada continua audível.
- A cauda da segunda batida (1,6 s a partir de 1,8 s) chega a ~3,4 s e
  **sobrepõe o ending em ~0,2 s**. Nesse ponto ela já está no fade final e cai
  para ~−38 dBFS, então o stinger do ending deve mascarar; validar na sessão se
  o corte parece abrupto. Se incomodar, encurtar o WAV para ~1,4 s ou antecipar
  a segunda batida para 1,7 s.

### 3.3 Espectro: a pressão é quase toda sub

RMS por banda nos WAVs originais:

| Camada | 20–120 Hz | 120–500 Hz | 500–2k Hz | 2k–8k Hz |
|---|---:|---:|---:|---:|
| `sfx_signature_pressure_01` | **−15,9** | −32,0 | −56,1 | −72,5 |
| `sfx_signature_second_beat_01` | −24,4 | **−27,9** | −40,8 | −58,6 |
| `sfx_signature_second_pulse_01` | −21,5 | −38,6 | −63,3 | −90,9 |
| `gate_transition` (porta) | −17,0 | −22,0 | −26,2 | −27,4 |

A pressão tem **16 dB de diferença** entre o sub e o médio. Em notebook, TV ou
soundbar sem subwoofer, a camada que deveria garantir a percepção “de costas”
pode simplesmente sumir. A porta e a segunda batida são mais seguras nesses
dispositivos porque têm médio.

Isso não é motivo para refazer o asset antes da escuta: é um critério da sessão.
O kit inclui uma passada em alto-falante de notebook/TV.

### 3.4 Porta a 17 m e panning

- Distância real do ponto de escuta até a porta: **17,0 m**.
- Atenuação inverse a `unit_size=11`: **−8,1 dB**.
- A porta isolada (música/ambiência paradas) ficou em **−34,9 dBFS** (L) e
  **−34,1 dBFS** (R): **0,8 dB** de diferença L/R.
- No mix completo, a diferença L/R da janela da porta é **0,1 dB**.

O panning de amplitude não codifica frente/trás; virar 180° mantém a fonte do
mesmo lado (a correlação mono entre “de costas” e “de frente” foi 0,91, com
diferença principalmente de fase do loop). **A direção fina é visual**; o áudio
é o chamariz. Isso precisa entrar no roteiro: perguntar “de onde veio?” pode
produzir respostas “da esquerda” ou “de trás”, mas não “da porta ao norte”.

### 3.5 Bug encontrado e corrigido: listener 3D fixo

`scenes/main/game.tscn` tinha um `AudioListener3D` em `(0, 1.6, 0)`, com
`current = true`, herdado do baseline. Com ele, **todo som 3D era ouvido a
partir da origem do mapa**, não da câmera: a porta ficava a 11,85 m fixos, não
girava com o jogador e não panorizava. A captura antes da correção tinha L/R
**idênticos** em 100% dos frames.

Correção: o nó foi removido; a `Camera3D` do Player passa a ser o listener, como
é padrão no Godot 4. Depois da correção:

| Teste | Antes | Depois |
|---|---|---|
| L/R idênticos no evento | 100% | 55% dos frames ativos diferem |
| Controle 3 m à direita | não medido | R +6,0 dB (panning funciona) |
| Porta isolada L/R | 0,0 dB | 0,8 dB |
| Distância da porta | 11,85 m fixos | 17,0 m a partir do jogador |

A regressão está em `tests/audio_smoke.gd` (`game.tscn` não pode voltar a ter um
`AudioListener3D` fixo; a câmera do Player precisa ser `current`).

### 3.6 Corte de ambiência e duck

- `set_ambience(&"")` corta em 0,2 s, como projetado; não houve clique audível
  na captura.
- O duck de −10 dB por 2,8 s funciona; a música volta ao volume original.
- O bed duckado ainda fica em ~−32 dBFS no trecho medido. O “buraco” percebido
  vem mais do duck do que da ambiência, porque a ambiência já estava ~8 dB
  abaixo da música. Se a intenção é um corte mais dramático, o rebalanceamento
  `Music −16` / `Ambience −14` (P0.3) continua candidato — mas deve ser julgado
  de ouvido, não só por número.

---

## 4. Conclusões acionáveis

### Corrigido nesta sessão

1. **Listener 3D fixo removido** de `game.tscn`; câmera do Player é o listener.
2. **Regressão** em `audio_smoke.gd` para impedir a reintrodução.

### Antes da sessão humana

3. Rodar o kit `production/playtests/signature-p1/` com 5–8 jogadores.
4. Incluir uma passada em **alto-falante de notebook/TV** para testar a
   dependência de sub da pressão.
5. Não prometer “direção da porta” nas perguntas; medir **vontade de virar** e
   **leitura visual** da porta/luz.

### Depois da sessão, se os dados pedirem

6. **Primeira batida**: se a maioria não a perceber como “batida”, considerar um
   transiente curto e seco no t=0 (sem subir o nível) ou antecipar o corpo da
   pressão. Não fazer antes de ouvir; o swell é parte do anti-jumpscare.
7. **Pressão em alto-falantes pequenos**: se sumir, adicionar um componente
   médio discreto (ex.: 180–300 Hz) ou aceitar que a porta/segunda batida
   carregam o evento nesses dispositivos.
8. **Panning**: se o jogador não localizar a porta, testar `panning_strength`
   0,75–1,0 nos players 3D; lembrar que frente/trás não é resolvido por panning.
9. **Mix**: decidir se o template deve mirar o LUFS −20 a −18 do guia ou assumir
   um graybox mais baixo; o headroom atual permite subir sem clipping.

---

## 5. O que esta escuta não prova

- Não prova que o jogador **sente** o momento, nem que entende o ending.
- Não valida o tempo de 3,2 s com pessoas reais.
- Não valida legendas, haptics, mono de TV ou fones; o teste de canal continua
  pendente.
- A captura foi feita com o loop de música em um trecho específico; o bed varia
  ao longo dos 10 s do loop.
- A captura é do Master do motor, mas não reproduz a resposta de frequência de
  um alto-falante real. A passada em notebook/TV do kit cobre essa lacuna.

---

## 6. Evidências e arquivos

- Capturas temporárias: `/tmp/opencode/signature-p1/capture_*.wav` (não
  versionadas).
- Sondas: `capture_moment.gd`, `pan_game_probe.gd`, `door_pan_probe.gd`,
  `render_mix.sh` em `/tmp/opencode/signature-p1/`.
- Kit humano: `production/playtests/signature-p1/`.
- Regressão: `tests/audio_smoke.gd`.
- Direção: `docs/guides/direcao-audio-graybox.md` §3.9, §5.4, §8.
