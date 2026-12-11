# Como criar um setor

Este guia mostra o caminho completo para adicionar uma área jogável ao template:
montar a cena 3D, descrever o setor em um `SectorData`, registrar no
`LevelManager` e ligar as portas de entrada/saída.

> Referências de código: `resources/levels/sector_data.gd`,
> `scripts/main/level_manager.gd`, `scripts/environment/sector_gate.gd`.
> Exemplos prontos: `scenes/levels/sector_01.tscn` e `sector_02.tscn`.

## 1. Crie a cena do setor

1. Duplique `scenes/levels/sector_01.tscn` e renomeie para
   `scenes/levels/sector_03.tscn`.
2. Renomeie o nó raiz para algo único, por exemplo `Sector03`.
3. Ajuste geometria, colisões, materiais e luzes.

Regras que a cena precisa cumprir:

- A raiz é um `Node3D` e a cena é autossuficiente: o `LevelManager` a instancia
  dentro de `LevelContainer`, sem passar referências.
- Paredes e piso são `StaticBody3D` na camada `world` (bit 1). Copie a
  configuração dos `StaticBody3D` existentes em vez de definir números soltos.
- Nada de `change_scene()` dentro da cena. Trocas passam por `SectorGate` →
  `LevelManager` → `GameManager` (ADR-0005).
- Mantenha no máximo **3 luzes com sombra** por setor e use `shadow_enabled =
  false` em luzes de preenchimento. O orçamento é 60 FPS @1080p
  (`production/reports/polish-01-performance.md`).
- A origem do setor é o ponto de referência dos spawns. Posicione o conteúdo em
  torno de `(0, 0, 0)` para facilitar o ajuste de `spawn_points`.

## 2. Declare os spawns

Spawn é o ponto onde o Player aparece ao entrar no setor. Você pode usar um
`Vector3` explícito (mais simples) ou um nó `Node3D` da cena (mais visual).

```gdscript
# resources/levels/sector_03_data.tres (campo spawn_points)
spawn_points = {
	&"default": Vector3(0, 0.1, 8),
	&"from_sector_02": Vector3(0, 0.1, -10),
}
```

- `default` é usado quando o gate não especifica outro spawn.
- Sempre inclua `default`; se o ID pedido não existir, o `LevelManager` cai para
  o primeiro spawn do dicionário e depois para o `PlayerSpawn` do `game.tscn`.
- O Y do spawn deve ficar acima do piso (o Player tem colisão e gravidade).
- Se preferir nós, adicione `Marker3D` na cena e aponte o valor do dicionário
  para o caminho do nó.

## 3. Crie o `SectorData`

Crie `resources/levels/sector_03_data.tres` com o script
`res://resources/levels/sector_data.gd`:

```gdscript
[gd_resource type="Resource" script_class="SectorData" format=3]

[ext_resource type="PackedScene" path="res://scenes/levels/sector_03.tscn" id="1_scene"]
[ext_resource type="Script" path="res://resources/levels/sector_data.gd" id="2_data"]

[resource]
script = ExtResource("2_data")
id = &"sector_03"
scene = ExtResource("1_scene")
display_name = "Setor 03 — Subsolo"
music_context = &"gameplay"
spawn_points = {
&"default": Vector3(0, 0.1, 8),
&"from_sector_02": Vector3(0, 0.1, -10)
}
next_sectors = Array[StringName]([&"sector_02"])
```

Campos:

| Campo | Obrigatório | Uso |
|---|---|---|
| `id` | Sim | ID estável em `snake_case`; é a chave usada por gates e saves. |
| `scene` | Sim | `PackedScene` do setor. |
| `display_name` | Não | Nome para UI/transições. |
| `music_context` | Não | Contexto enviado ao `SoundManager` ao entrar (padrão `gameplay`). |
| `spawn_points` | Recomendado | Mapa `spawn_id -> Vector3` ou `Node3D`. |
| `next_sectors` | Não | Metadado de progressão; não carrega nada sozinho. |

`id` e `scene` precisam estar preenchidos para `SectorData.is_valid()` aceitar o
registro.

## 4. Registre no `LevelManager`

Abra `scenes/main/game.tscn`, selecione o nó `LevelManager` e adicione o novo
`.tres` ao array `Sectors`, ao lado de `sector_01_data.tres` e
`sector_02_data.tres`.

O `LevelManager` valida cada `SectorData` no `_ready()`; recurso inválido ou ID
duplicado é recusado com erro. Se preferir registrar por código (por exemplo em
uma cena de teste):

```gdscript
@onready var level_manager: Node = $LevelManager

func _ready() -> void:
	var data := load("res://resources/levels/sector_03_data.tres") as SectorData
	if not level_manager.try_register_sector(data):
		push_error("SectorData inválido ou duplicado.")
```

Use `try_register_sector()` em testes para não emitir erro esperado; o gate
`tools/validate.sh` falha em qualquer `ERROR`.

## 5. Ligue as portas

Adicione um `Area3D` com o script `scripts/environment/sector_gate.gd` na cena
do setor de origem:

```gdscript
[node name="GateToSector03" type="Area3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1.4, -11.85)
script = ExtResource("1_gate")
metadata/highlight_mesh = NodePath("../DoorPanel")
target_sector_id = &"sector_03"
target_spawn_id = &"from_sector_02"
requires_interaction = true
interaction_prompt = "Descer"

[node name="CollisionShape3D" type="CollisionShape3D" parent="GateToSector03"]
shape = SubResource("BoxShape3D_gate")
```

- `target_sector_id` precisa existir no `LevelManager`.
- `target_spawn_id` precisa existir em `spawn_points` do setor de destino.
- `requires_interaction = true` mostra o prompt e exige `interact()`; `false`
  troca ao encostar.
- `metadata/highlight_mesh` é opcional: aponta para a malha que recebe o
  destaque visual do componente de interação.
- Coloque também um gate de volta no setor novo, apontando para o setor anterior
  e para um spawn adequado.

## 6. Teste

```bash
# Gate completo (importa, inicia, roda testes; falha em ERROR/WARNING)
tools/validate.sh

# Se você adicionou cobertura em tests/content_smoke.gd
godot --headless --path . --script res://tests/content_smoke.gd
```

Checklist manual no jogo:

1. `Novo Jogo` carrega `sector_01` sem erro no console.
2. Caminhe até o gate, veja o prompt e interaja.
3. O fade acontece, o setor novo carrega e o Player aparece no spawn correto.
4. Volte pelo gate de retorno e confirme que o setor anterior foi descarregado
   (nenhum nó duplicado em `LevelContainer`).
5. Abra a pausa e retome: a troca de setor não deve ficar “presa”.

## Erros comuns

| Sintoma | Causa provável |
|---|---|
| `SectorData inválido` no boot | `id` vazio ou `scene` não definida. |
| Player cai pelo chão | Spawn abaixo do piso ou piso sem colisão na camada `world`. |
| Gate não responde | `target_sector_id` não registrado ou máscara de colisão errada. |
| Player aparece no lugar errado | `target_spawn_id` inexistente; o fallback usou outro spawn. |
| FPS baixo no setor | Muitas luzes com sombra ou malhas densas; revise o orçamento. |
