# Escuta técnica do momento assinatura — P2

> **Data:** 2026-12-14
> **Responsável:** Áudio (execução no agente principal)
> **Build/commit de referência:** `e244b97` + P2 no working tree
> **Escopo:** validar os assets próprios de L2 (porta distante) e L3 (falha
> elétrica), a coleta como evidência, o rebalanceamento `Music -16` /
> `Ambience -14` e a fiação de captions/haptics. **Não substitui** a escuta
> humana com 5–8 jogadores.
> **Veredito:** **CONCERNS resolvidos no mensurável** — L2 e a segunda batida
> estavam mascaradas pelo bed; o timbre e os níveis foram corrigidos e medidos
> de novo. Ainda falta confirmar de ouvido, em especial em alto-falante pequeno.

---

## 1. O que mudou desde o P1

| Item | P1 | P2 |
|---|---|---|
| L2 porta distante | `gate_transition` reaproveitado a `-3 dB` | `sfx_signature_distant_door_01.wav` próprio, `+1 dB` na cena |
| L3 falha elétrica | Sem som; só o tween da luz | `sfx_signature_light_failure_01.wav` + export `light_failure_player_path` |
| Coleta | Chime de duas notas (`item_pickup.wav`) | `sfx_item_evidence_01.wav` (papel/fita), mesmo ID e bus |
| Buses | `Music -12` / `Ambience -18` | `Music -16` / `Ambience -14` (provisório) |
| Acessibilidade | Legendas de narração | Legendas de sons (`caption_requested`) e vibração (`haptic_requested`) |

O objetivo desta passada era responder a uma pergunta objetiva: **as camadas
novas sobrevivem ao bed duckado no ponto do jogador?** No P1 a porta e a segunda
batida ficaram abaixo do bed na janela em que deveriam aparecer.

---

## 2. Método

| Etapa | Como |
|---|---|
| Carga | `game.tscn` real, setor 01, `RUNNING` |
| Pose | Player em `(6, 1, 5.5)`, ao lado do item B; porta a ~17 m |
| Captura A | Master com o mix completo: bed (3,6 s), coleta (1,2 s) e evento (3,6 s) |
| Captura B | Mesma cena com `SFX` mutado, para isolar o bed **depois** do duck |
| Captura C | Cada camada sozinha, com `Music`/`Ambience` mutados (`solo`) |
| Presets | `old` (`Music -12` / `Ambience -18`) e `new` (`Music -16` / `Ambience -14`) |
| Análise | RMS/pico, envelope de 100 ms, bandas 20–120 / 120–500 / 500–2k / 2–8k, L/R |
| Sondas | `/tmp/opencode/p2-audio/capture_mix.gd` e `capture_layers.gd` (não versionadas) |

O `AudioEffectHardLimiter` do Master não atuou em nenhuma captura.

---

## 3. Resultados

### 3.1 Rebalanceamento de buses

| Preset | Bed antes do evento | Bed duckado | Pico do bed duckado |
|---|---:|---:|---:|
| `old` | −31,2 dBFS RMS | −37,4 dBFS RMS | −25,9 dBFS |
| `new` | −32,2 dBFS RMS | −41,3 dBFS RMS | −27,9 dBFS |

O bed caiu 1,0 dB antes do beat e **3,9 dB durante o duck**. É esse ganho que dá
espaço às camadas de evento. O custo é 1 dB de nível no chão de exploração;
aceitável porque a ambiência subiu de `-18` para `-14` no mesmo movimento (o bed
medido é dominado pela música).

### 3.2 Camadas isoladas (mix novo, música/ambiência mudas)

| Camada | RMS | Pico | Instante do pico | L/R |
|---|---:|---:|---:|---|
| L1 pressão | −27,8 dBFS | −18,0 dBFS | 706 ms | 0,0 dB |
| L2 porta | −33,7 dBFS | −20,6 dBFS | 435 ms | 0,8 dB |
| L3 falha elétrica | −31,3 dBFS | −17,5 dBFS | 25 ms | 0,0 dB |
| L5 segunda batida | −35,3 dBFS | −19,4 dBFS | 66 ms | 0,8 dB |
| Coleta (evidência) | −33,6 dBFS | −12,8 dBFS | 104 ms | 0,0 dB |

**Correção feita nesta sessão:** a porta passou de pico −27,0 / RMS −40,5 para
pico −20,6 / RMS −33,7 (**+6,4 dB**), e a segunda batida de pico −26,3 / RMS
−42,2 para pico −19,4 / RMS −35,3 (**+6,9 dB**). O bed duckado na janela do
evento é ~−46 dBFS; as duas camadas agora ficam **12–13 dB acima** dele.

### 3.3 Envelope contra o bed duckado

Janelas de 100 ms; delta = evento − bed duckado:

```
0,2 s  +23,0 dB   ataque da pressão
0,4 s  +27,2 dB   corpo da 1ª batida
0,9 s  +25,3 dB   pico da pressão / porta
1,4 s  +19,0 dB   dip
1,8 s  +20,4 dB   2ª batida
2,1 s  +19,2 dB   cauda da 2ª batida
2,5 s   +6,3 dB   fade da cauda
2,7 s   −1,1 dB   cauda já abaixo do bed que volta
```

A segunda batida é claramente um segundo evento, não uma cauda da primeira. A
cauda continua baixa e o bed volta a dominar antes do ending — comportamento
desejado para não competir com o stinger.

### 3.4 Espectro e leitura em alto-falante pequeno

Conteúdo dos WAVs gerados (22,05 kHz, mono, RMS por banda):

| Asset | 20–120 Hz | 120–500 Hz | 500–2k Hz | 2k–8k Hz |
|---|---:|---:|---:|---:|
| `sfx_signature_distant_door_01` | **−17,8** | −36,2 | −45,8 | −51,3 |
| `sfx_signature_light_failure_01` | **−18,1** | −25,7 | −41,7 | −31,1 |
| `sfx_item_evidence_01` | −50,9 | −38,1 | **−29,5** | **−29,4** |

- A porta continua liderada pelo grave (18 dB), mas é a **única camada do beat
  com médio relevante**: no ponto do jogador, 120–500 Hz da porta fica ~22 dB
  acima da pressão na mesma banda. Em notebook/TV, é o que sobra.
- A falha elétrica tem médio e agudo (estalo + zumbido), então atravessa
  alto-falantes pequenos.
- A coleta como evidência é predominantemente 500 Hz–8 kHz: papel/fita, sem nota
  musical. Não soa como recompensa.
- O `AudioStreamPlayer3D` aplica o filtro de distância padrão, que reduz ainda
  mais o médio da porta a 17 m; por isso o ganho de +4 dB na cena e os modos
  145–330 Hz no asset.

### 3.5 Acessibilidade

- `EventBus.caption_requested` e `EventBus.haptic_requested` existem e estão
  cobertos por testes headless (fila de legendas, opção desligada, contagem de
  pulsos).
- As legendas não revelam o significado: descrevem som (“zumbido grave; estalos
  elétricos e uma porta ao longe”), não “a passagem abriu”.
- Headless não tem gamepad; os testes verificam a preferência e a contagem de
  pulsos, não o motor de vibração.

---

## 4. Conclusões acionáveis

### Aplicado nesta sessão

1. **L2** com asset próprio, mais 4 dB e modos de médio (145–330 Hz).
2. **L5** +7 dB na cena para não sumir atrás do bed duckado.
3. **L3** com asset próprio, sincronizado com a falha da luz.
4. **Coleta** como evidência (papel/fita) no mesmo ID `item_pickup`.
5. **Mix** `Music -16` / `Ambience -14` aplicado como provisório medido.

### Antes da sessão humana

6. Rodar o kit `production/playtests/signature-p1/` (roteiro C/A/B).
7. **Feito:** escuta da porta em notebook/TV sem sub confirmada pelo responsável
   em 2026-12-14; sem medição numérica registrada neste relatório. Se um novo
   teste apontar que o médio some, subir só o médio dela, não o grave.
8. Verificar se a coleta de papel/fita é lida como “evidência” e não como
   “peguei um item” na pergunta aberta.

### Depois da sessão, se os dados pedirem

9. **Porta:** se ainda parecer colada, testar `panning_strength` 0,75–1,0; o
   panning não resolve frente/trás.
10. **Mix:** decidir o alvo de loudness do template; o graybox segue ~10 LU
    abaixo do −20 a −18 LUFS-I do guia.
11. **Segunda batida:** se soar como segunda porta, encurtar o decay ou reduzir
    a ressonância de 300–800 Hz.

---

## 5. O que esta escuta não prova

- Não prova percepção, susto, compreensão do ending nem tempo de giro.
- Não valida captions/haptics com pessoas surdas ou com gamepad real.
- Não reproduz a resposta de frequência de um alto-falante; o teste de canal
  continua no kit.
- A captura usa um trecho específico do loop de música; o bed varia nos 10 s.
- O rebalanceamento é provisório até a escuta humana.

---

## 6. Evidências e arquivos

- Capturas temporárias: `/tmp/opencode/p2-audio/*.wav` (não versionadas).
- Sondas: `capture_mix.gd`, `capture_layers.gd` em `/tmp/opencode/p2-audio/`.
- Assets: `assets/audio/sfx/sfx_signature_distant_door_01.wav`,
  `sfx_signature_light_failure_01.wav`, `sfx_item_evidence_01.wav`.
- Gerador: `tools/generate_signature_audio.py`.
- Mix: `default_bus_layout.tres`.
- Direção: `docs/guides/direcao-audio-graybox.md` §3.9, §5.6, §8.
- Kit humano: `production/playtests/signature-p1/`.
