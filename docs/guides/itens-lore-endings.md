# Itens, lore e endings

Este guia cobre o conteúdo narrativo do template: como criar um item coletável,
uma entrada de lore, um gatilho de morte e um ending — incluindo a progressão
que dispara um ending automaticamente quando o lore necessário é desbloqueado.

> Referências: `scripts/items/item_definition.gd`, `scripts/lore/lore_entry.gd`,
> `scripts/items/pickup_item.gd`, `scripts/autoload/item_manager.gd`,
> `scripts/autoload/game_manager.gd`, ADR-0004 e ADR-0006.
> Exemplos prontos: `resources/items/item_a.tres`, `resources/lore/lore_a.tres`,
> `scenes/levels/sector_01.tscn` (itens e `DeathTrigger`),
> `scenes/levels/sector_02.tscn` (`EndingTrigger`).

## 1. Entenda o fluxo

```
PickupItem.interact()
   └─ ItemManager.collect(item_id)
        ├─ EventBus.item_collected
        └─ ItemManager.unlock_lore(...) para cada lore_entries
             └─ EventBus.lore_unlocked
                  └─ GameManager._on_lore_unlocked()
                       └─ ItemManager.get_ready_ending_ids()
                            └─ GameManager.trigger_ending() se houver ending pronto
```

- `ItemManager` guarda os dados e o progresso da sessão; não abre UI nem toca
  áudio.
- `LoreReader` escuta `lore_unlocked`, pausa o jogo, exibe o texto e toca a
  narração opcional (`LoreEntry.audio`) no bus `UI`.
- `GameManager` avalia endings consultando o `ItemManager`; o gatilho físico
  (`EndingTrigger`) apenas declara o ID.
- Tudo é por sessão: `reset_session()` limpa coleta/lore ao reiniciar.

## 2. Crie uma entrada de lore

Crie `resources/lore/lore_c.tres`:

```gdscript
[gd_resource type="Resource" script_class="LoreEntry" format=3]

[ext_resource type="Script" path="res://scripts/lore/lore_entry.gd" id="1_lore"]

[resource]
script = ExtResource("1_lore")
id = &"lore_c"
subject_id = &"subsolo"
title = "Registro III — O Subsolo"
body = "A porta atrás do arquivo não estava na planta. O ar desce frio e cheira a terra molhada.

Alguém escreveu o meu nome na parede. A tinta ainda está fresca."
required_lore_ids = Array[StringName]([&"lore_b"])
ending_id = &"ending_truth"
```

Campos:

| Campo | Uso |
|---|---|
| `id` | ID estável em `snake_case`; obrigatório. |
| `subject_id` | Agrupa entradas do mesmo personagem/evento. |
| `title` / `body` | Texto exibido pelo `LoreReader`; `body` aceita múltiplas linhas. |
| `required_lore_ids` | Outros lore que precisam estar desbloqueados para esta entrada ficar **completa**. |
| `ending_id` | Ending liberado quando a entrada está desbloqueada e completa. Vazio = nenhum. |
| `audio` | Narração opcional tocada no bus `UI`; com legendas desligadas, a transcrição desta entrada é ocultada. |

Regras práticas:

- `required_lore_ids` cria uma cadeia de leitura; o lore em si é desbloqueado
  junto com o item, mas só conta como completo quando os pré-requisitos também
  estão desbloqueados.
- Use **um** `ending_id` por cadeia. `GameManager` dispara o primeiro ending
  pronto na ordem em que os lore foram desbloqueados; vários endings concorrentes
  no mesmo momento tornam a escolha imprevisível.
- Não referencie um lore que não será registrado por nenhum item: ele nunca
  ficará completo e o ending nunca dispara.

## 3. Crie o item

Crie `resources/items/item_c.tres`:

```gdscript
[gd_resource type="Resource" script_class="ItemDefinition" format=3]

[ext_resource type="Script" path="res://scripts/lore/lore_entry.gd" id="1_lore"]
[ext_resource type="Resource" path="res://resources/lore/lore_c.tres" id="2_lore_c"]
[ext_resource type="Script" path="res://scripts/items/item_definition.gd" id="3_item"]

[resource]
script = ExtResource("3_item")
id = &"item_c"
display_name = "Chave do Subsolo"
description = "Uma chave pequena, sem etiqueta, presa a um cordão de nylon."
lore_entries = Array[ExtResource("1_lore")]([ExtResource("2_lore_c")])
```

O `ItemDefinition` é descritivo: id, nome, descrição, ícone, cena visual e lore
associado. Efeitos de gameplay ficam de fora do recurso (o campo reservado
`effects` foi removido no S1-14); um jogo derivado cria o próprio sistema quando
tiver uma regra concreta.

## 4. Coloque o item no mundo

1. Instancie `scenes/items/pickup_item.tscn` dentro da cena do setor.
2. Posicione acima do piso (o item é uma `Area3D`).
3. No inspetor, defina `definition` com o `.tres` criado.
4. `item_id` pode ficar vazio: o `PickupItem` deriva de `definition.id`.
5. Ajuste `interaction_prompt` (ex.: `"Pegar chave"`).
6. `equip_on_pickup` só é necessário se o item tiver `world_scene` e você quiser
   que o `ItemComponent` o equipe visualmente.

```gdscript
[node name="ItemC" parent="." instance=ExtResource("3_pickup")]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 4, 1, 2)
definition = ExtResource("4_item_c")
interaction_prompt = "Pegar chave"
```

Não é preciso registrar o item em código: o `PickupItem._ready()` chama
`ItemManager.register_item(definition)`.

## 5. Morte narrativa

O template não tem HP nem dano. Use `DeathTrigger` em um volume para levar ao
game over:

```gdscript
[node name="VoidTrap" type="Area3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 8, 1, -8)
script = ExtResource("2_death")
cause = &"void"

[node name="CollisionShape3D" type="CollisionShape3D" parent="VoidTrap"]
shape = SubResource("BoxShape3D_void_trigger")
```

- `cause` é a causa narrativa enviada em `EventBus.player_died`.
- A `PlayerTriggerArea` configura camadas/máscara automaticamente; a cena só
  precisa da `CollisionShape3D`.
- A guarda de estado do `GameManager` torna o gatilho idempotente.

## 6. Ending por gatilho físico

Para um ending incondicional (ex.: atravessar a saída), adicione um
`EndingTrigger`:

```gdscript
[node name="EndingTrigger" type="Area3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1.4, -7.2)
script = ExtResource("2_ending")
ending_id = &"ending_escape"

[node name="CollisionShape3D" type="CollisionShape3D" parent="EndingTrigger"]
shape = SubResource("BoxShape3D_ending")
```

`ending_id` vazio gera `ERROR` (e o gate falha). O gatilho só dispara em
`RUNNING`; em pausa/ending/game over a chamada é ignorada.

## 7. Ending por progressão de lore

Este é o caminho “narrativo”: quando o último lore de uma cadeia é desbloqueado
e todos os `required_lore_ids` já estão desbloqueados, o `GameManager` dispara o
`ending_id` daquela entrada.

Exemplo com dois itens:

```text
item_a → lore_a (sem ending)
item_b → lore_b (required_lore_ids = [lore_a], ending_id = ending_truth)
```

1. Coletar `item_a` desbloqueia `lore_a`; `lore_a` não tem pré-requisitos, mas
   também não declara ending — nada acontece.
2. Coletar `item_b` desbloqueia `lore_b`. Como `lore_a` já está desbloqueado,
   `lore_b` fica completa e `ending_truth` é liberado.
3. Se o jogo estiver em `RUNNING`, o ending dispara imediatamente. Se o
   `LoreReader` tiver pausado para mostrar `lore_b`, o ending fica pendente e
   dispara em `resume_game()`, depois que o leitor fecha. Uma reação ambiental
   pode pedir uma espera antes do desfecho com
   `GameManager.hold_next_ending()` (ver seção 8).

Para exigir uma ordem de leitura, basta encadear `required_lore_ids`. Para
liberar o mesmo ending por caminhos alternativos, use o mesmo `ending_id` em
mais de uma entrada — mas mantenha apenas uma cadeia ativa por vez para evitar
disputa de ordem.

## 8. Momento assinatura (opcional)

`scripts/environment/signature_moment.gd` é o exemplo de reação ambiental da
demo: ao cumprir `required_item_count` (2 itens), ele abre visualmente o painel
da passagem, apaga a luz do corredor, pede a troca de ambiência e toca um som
distante. A cena `sector_01.tscn` configura o nó; o `SectorGate` **não** é
travado.

```gdscript
[node name="SignatureMoment" type="Node" parent="."]
script = ExtResource("7_signature")
door_panel_path = NodePath("../DoorPanel")
light_path = NodePath("../LightCold")
distant_player_path = NodePath("../SignatureDistant")
light_failure_player_path = NodePath("SignatureLightFailure")
pressure_player_path = NodePath("SignaturePressure")
second_beat_player_path = NodePath("SignatureSecondBeat")
second_pulse_player_path = NodePath("SignatureSecondPulse")
```

- `door_open_seconds` e `light_failure_seconds` controlam a animação.
- `ending_hold_seconds` (3,2 s na demo) mantém o jogo em `RUNNING` antes do
  ending automático, para que a reação seja percebida. A espera é consumida uma
  vez e não afeta endings explícitos por `EndingTrigger`; reiniciar/morrer
  durante a janela invalida a espera em voo.
- `pressure_player_path` e `second_pulse_player_path` são camadas **não
  posicionais** (bus `SFX`): funcionam com o jogador de costas. O primeiro toca
  no fechamento do lore; o segundo confirma a segunda batida.
- `light_failure_player_path` toca a falha elétrica junto do tween da luz. É um
  `AudioStreamPlayer` no bus `SFX`, não posicional: o estalo representa a rede do
  corredor, não um ponto no espaço.
- `sound_captions_enabled` e `haptics_enabled` (opções) controlam a legenda do
  som no HUD e os pulsos de gamepad emitidos nas duas batidas.
- `second_beat_delay_seconds` (1,8 s) agenda a segunda batida posicional na
  passagem, entre o fim da reação visual e o ending.
- `music_duck_db` / `music_duck_seconds` abrem espaço na música durante a
  janela; `0` desliga o duck.
- `ambience_id` vazio corta a ambiência em 0,2 s; um ID existente troca a camada
  pelo `SoundManager` no crossfade normal.
- Fechar o leitor de lore não toca `ui_resume`; a retomada do menu mantém o som.
- Em headless o playback não toca; o resto da reação continua determinístico.
- Se o setor recarregar com a condição já cumprida, o estado final é reaplicado
  sem repetir animação ou áudio.

Os WAVs das camadas do momento são placeholders CC0 gerados por
`tools/generate_signature_audio.py` (`sfx_signature_pressure_01.wav`,
`sfx_signature_distant_door_01.wav`, `sfx_signature_light_failure_01.wav`,
`sfx_signature_second_beat_01.wav`, `sfx_signature_second_pulse_01.wav`). A
coleta também usa um som de evidência (`sfx_item_evidence_01.wav`) no mesmo ID
`item_pickup`. A direção de produção está em
`docs/guides/direcao-audio-graybox.md`.

O nó é conteúdo de demonstração, não contrato do template: quem deriva pode
removê-lo, trocar os exports ou criar outra reação usando os mesmos sinais
(`item_collected`, `game_state_changed` e `ambience_requested`).

## 9. Testes

```bash
tools/validate.sh
```

`tests/content_smoke.gd` já valida o corpus da demo (itens registrados, lore,
cadeia e ending). Se você adicionar conteúdo novo, estenda esse teste com
`ItemManager.register_item()`/`unlock_lore()` diretos, sem instanciar cenas.

Checklist manual:

1. O item aparece, o prompt mostra o verbo correto e a coleta remove a cena.
2. O `LoreReader` abre com título e corpo corretos e retoma o jogo ao fechar.
3. Coletar fora de ordem não completa a cadeia.
4. O ending dispara uma única vez e a `EndingScreen` mostra o ID.
5. Reiniciar zera itens e lore (novo `Novo Jogo`/`Reiniciar`).

## Erros comuns

| Sintoma | Causa provável |
|---|---|
| `ItemDefinition inválida` | `id` vazio no `.tres`. |
| Item não pode ser coletado | `definition` nulo e `item_id` não registrado. |
| Lore não abre | `id` vazio ou entrada não vinculada a nenhum item. |
| Ending não dispara | `required_lore_ids` aponta para lore não registrado/desbloqueado. |
| Ending errado dispara | Duas entradas prontas ao mesmo tempo; o primeiro desbloqueio vence. |
| `EndingTrigger sem ending_id` | Campo `ending_id` vazio na cena. |
