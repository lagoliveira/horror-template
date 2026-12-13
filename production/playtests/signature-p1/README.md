# Playtest perceptivo — momento assinatura P1

> **Status:** kit pronto para sessão; nenhum dado humano coletado ainda.
> **Data:** 2026-12-13
> **Dono:** QA Lead + Áudio
> **Build de referência:** commit desta sessão (correção do listener 3D) ou o
> binário exportado por `tools/export_release.sh`.
> **Objetivo:** validar com 5–8 jogadores que o momento assinatura é percebido
> **de costas**, que o jogador **vira antes do ending** e que entende **por que**
> o ending apareceu — sem popup de objetivo e sem jumpscare.
> **Relatório técnico que embasa este kit:**
> `production/reports/listening-signature-p1.md`.

---

## 1. Perguntas de validação

1. Em **3,2 s**, o jogador percebe que o lugar mudou?
2. Ele percebe **antes de 1,5 s**, com a porta atrás de si?
3. Ele **vira** para a porta/luz antes do ending?
4. Ele entende a cadeia: **2 itens → lugar responde → ending**?
5. O evento parece **pressão/porta**, ou parece **jumpscare**?
6. Cada canal basta sozinho? **Só áudio** (olhos fechados) e **só vídeo** (mudo)
   ainda entregam a mudança?
7. Em **alto-falante de notebook/TV**, a pressão sub continua audível?

---

## 2. Desenho

- **Dentro do participante**, 3 passadas: **C = ambos**, **A = só áudio**,
  **B = só vídeo**.
- A passada **C é sempre a primeira** e sem aviso sobre som/imagem: é a única
  medida limpa de primeira exposição.
- A e B vêm depois, em ordem balanceada:
  - P01, P03, P05, P07: **C → A → B**
  - P02, P04, P06, P08: **C → B → A**
- Cada passada exige **sessão nova** (o momento dispara uma vez por sessão).
- Amostra: **5–8 participantes**; meta ideal **8** (4 por ordem). Se só houver
  5, registrar e usar contagens (4/5), não percentuais.
- Participantes **novos no build**; quem já jogou entra como “familiar” e é
  analisado à parte.
- **Não** recrutar a própria equipe de desenvolvimento.

**Limitação assumida:** A e B são medidas de **suficiência de canal**, não de
surpresa. O participante já viu o momento em C. Isso é aceitável para o graybox
e deve constar no relatório final.

---

## 3. Materiais

- [ ] Build exportado do commit (Linux) com o momento assinatura.
- [ ] Headphones fechados (para A e C) e alto-falante de notebook/TV (para a
      passada de dispositivo, se houver tempo).
- [ ] Cronômetro de celular com 0,1 s **ou** OBS a 60 fps gravando a tela.
- [ ] Folha de sessão impressa (`ficha-sessao.md`) e caneta.
- [ ] Relógio/planilha para consolidar (`planilha.csv`).
- [ ] Termo de consentimento curto (seção 9).
- [ ] Água/pausa entre participantes.

**Configuração inicial do jogo:**

- [ ] Nova sessão, dificuldade padrão, save limpo.
- [ ] Opções → **Master 100%**, música/SFX/ambiência 100%, legendas **off**,
      redução de movimento **off**, escala de texto **100%**.
- [ ] Mouse sensibilidade padrão; confirmar que o mouse está capturado.
- [ ] Confirmar 60 FPS e que o setor 01 carregou.
- [ ] Anotar o commit do build na folha.

> Para “só vídeo”, usar **Options → Master 0%** (não o mute do sistema), e
> restaurar 100% depois. Para “só áudio”, **cobrir o monitor** ou pedir olhos
> fechados no instante crítico — nunca desligar o vídeo do jogo.

---

## 4. Rota e momento crítico

Rota fixa (igual para todas as passadas):

1. Menu → **Novo Jogo**.
2. Ir ao item **A** (oeste, `−5, 1, 0`), interagir, ler o Registro I e fechar.
3. Ir ao item **B** (sul, `6, 1, 4`) e **parar de frente para ele**.
4. Antes de interagir, o facilitador pergunta: “o que você está vendo e ouvindo
   agora?” (10 s, sem induzir).
5. Interagir com B e ler o Registro II até o fim. A última linha é
   “O corredor atrás de mim ficou escuro.”
6. **Fechar o leitor.** Este é o **t = 0**.
7. Não mexer no mouse e não falar por 3,2 s. Observar.
8. O ending aparece. Deixar ler. Só então fazer as perguntas.

**Importante:** a reação começa ao fechar o lore, não ao coletar. O cronômetro
começa no clique de fechar.

---

## 5. Condições

### C — Ambos (primeira exposição)

- Instrução: “Explore e leia os dois registros. Vou observar e depois fazer
  algumas perguntas.”
- **Não** mencionar som, porta, luz ou ending.
- Headphones no volume confortável; sala silenciosa.
- É a medida principal de percepção, giro e compreensão.

### A — Só áudio

- Instrução: “Nesta passada, quando você fechar o segundo registro, eu vou
  cobrir a tela. Continue ouvindo e não abra os olhos até eu avisar.”
- Cobrir a tela **no clique de fechar** e descobrir **após** o ending aparecer.
- O participante não deve falar durante os 3,2 s; o facilitador anota o primeiro
  comportamento (sobressalto, virar a cabeça, “hm?”, tirar o headphone).
- **Não** perguntar “ouviu o som?” antes do tempo.

### B — Só vídeo

- Opções → Master **0%**; confirmar silêncio com um teste de UI.
- Instrução: “Nesta passada o jogo está mudo. Jogue normalmente.”
- Observar se ele nota a porta abrindo e/ou a luz falhando **antes** do ending.
- Restaurar Master 100% ao final.

### D — Dispositivo (opcional, se houver tempo)

- Repetir C em **alto-falante de notebook/TV**, sem headphones.
- Objetivo: ver se a camada de pressão sub some e se a porta/segunda batida
  ainda carregam o evento.
- Se a sessão estiver longa, fazer só com 2–3 participantes e registrar como
  qualitativo.

---

## 6. Métricas e codificação

| Métrica | Definição | Como medir |
|---|---|---|
| `t_percepcao` | Primeiro sinal de que algo aconteceu (verbal, sobressalto, virar a cabeça) | Cronômetro/OBS; 0 = fechar o lore; sem reação = 3,2 s (censura) |
| `t_giro` | Primeiro instante em que a câmera gira ≥30° na direção da porta | OBS/frame; sem giro = 3,2 s |
| `fonte` | “De onde veio?” | Código: porta/corredor, atrás, esquerda, direita, “em todo lugar”, “não ouvi” |
| `batidas` | “Quantos eventos você ouviu?” | 1, 2, incerto |
| `compreensao` | “Por que o ending apareceu?” | 0 = não sabe; 1 = parcial (“peguei itens”); 2 = cadeia completa (2 itens → lugar mudou → ending) |
| `susto` | “Isso pareceu um susto/jumpscare?” | 1 (nada) a 5 (muito) |
| `clareza` | “A mudança foi clara?” | 1 (nada) a 5 (muito) |
| `presenca` | “Você sentiu o lugar mudar?” | 1 (nada) a 5 (muito) |
| `acessibilidade` | Configurações usadas | Texto livre |
| `dispositivo` | Fone, notebook, TV, soundbar | Código |

**Regras de codificação:**

- O primeiro sinal conta; não esperar o participante verbalizar.
- Não perguntar “o que era o som?” durante a janela; só no debrief.
- Se o participante rir/descrever “susto”, registrar mesmo que dê nota baixa.
- Se o ending não aparecer, registrar como falha de fluxo e encerrar a passada.

---

## 7. Critérios de aceite

| Critério | Alvo | Condição |
|---|---|---|
| Percepção de costas antes de 1,5 s | ≥4/5 (ou ≥5/6, ≥7/8) | C |
| Giro antes do ending | ≥4/5 | C |
| Compreensão da cadeia | ≥4/5 com nota 2 | C |
| Só áudio descreve mudança | ≥4/5 | A |
| Susto | ≤1/5 com nota ≥4 | A e C |
| Só vídeo nota porta **ou** luz | ≥4/5 antes do ending | B |
| Ending só depois da reação | 100% ≥3,2 s | todas |
| Sem travamento/erro | 100% | todas |
| Dispositivo pequeno | ≥3/4 descrevem mudança | D (opcional) |

Se um critério falhar, **não** ajustar o jogo durante a sessão. Anotar, concluir
a coleta e decidir depois com o relatório técnico.

---

## 8. Análise

1. Consolidar em `planilha.csv` (uma linha por participante × condição).
2. Para cada condição: contagem, mediana de `t_percepcao` e `t_giro`, e
   distribuição de `compreensao`.
3. Separar **C (primeira exposição)** de **A/B (repetição)**; não somar as três
   como se fossem independentes.
4. Comparar A vs B por ordem (A→B vs B→A) para detectar efeito de ordem.
5. Ler as respostas livres e citar 2–3 falas literais no relatório.
6. Cruzar com os achados técnicos: se a percepção falhar só em A, olhar sub;
   se falhar só em B, olhar porta/luz; se falhar em C, olhar timing/mix.

---

## 9. Consentimento e dados

- Participação voluntária; pode parar a qualquer momento.
- IDs anônimos (`P01`…`P08`); **não** registrar nomes, rostos ou áudio de voz
  sem consentimento específico.
- Se gravar tela/vídeo, guardar em pasta local restrita, usar só para codificar
  tempos e apagar após o relatório, salvo autorização em contrário.
- Não publicar vídeos; o relatório usa apenas tempos agregados e falas anônimas.
- Perguntar sobre sensibilidade a luz/oscilação e zumbido; se necessário, pular
  a passada B ou reduzir o volume.

---

## 10. Cronograma

| Bloco | Duração |
|---|---|
| Consentimento + setup | 3 min |
| Passada C (rota + ending + debrief curto) | 6 min |
| Reset + passada A | 6 min |
| Reset + passada B | 6 min |
| Debrief final | 4 min |
| **Total por participante** | **~25 min** |
| 8 participantes | 2 blocos de ~2 h |

Deixar 5 min entre participantes para resetar o jogo e respirar.

---

## 11. Limitações

- Amostra pequena (5–8) e não probabilística; serve para decisão de graybox,
  não para generalize.
- C é a única primeira exposição; A/B medem canal, não surpresa.
- O facilitador pode induzir reação; usar o roteiro literal.
- Sem triagem auditiva; registrar se o participante usa aparelho/headphone.
- O panning do Godot não codifica frente/trás; não prometer direção fina.
- Placeholders CC0, não assets finais; conclusões sobre timbre são limitadas.
- O bed de música varia com o ponto do loop; a percepção pode variar entre
  sessões.

---

## 12. Arquivos

| Arquivo | Uso |
|---|---|
| `README.md` | este protocolo |
| `roteiro-facilitador.md` | falas literais e passo a passo |
| `ficha-sessao.md` | folha imprimível por participante |
| `planilha.csv` | consolidação dos dados |
| `../../reports/listening-signature-p1.md` | evidência técnica e achados |
| `../../reports/playtest-signature-moment.md` | playtest anterior (QA) |

Depois da sessão, escrever
`production/reports/playtest-signature-p1.md` com veredito **PASS/CONCERNS/FAIL**
e as decisões de ajuste.
