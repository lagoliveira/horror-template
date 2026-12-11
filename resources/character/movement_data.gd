class_name MovementData
extends Resource
## Parâmetros de movimentação terrestre consumidos pelo MovementComponent.
##
## É apenas dado de configuração: o componente dono de move_and_slide() lê estes
## valores; nada aqui aplica física ou lê input. Ausente, o componente recorre
## aos fallbacks exportados nele mesmo.


@export_group("Velocidade")
## Velocidade horizontal alvo ao andar (unidades/s).
@export_range(0.1, 20.0, 0.1) var walk_speed: float = 3.0
## Velocidade horizontal alvo ao correr (unidades/s), aplicada quando o input
## de corrida está ativo.
@export_range(0.1, 20.0, 0.1) var run_speed: float = 5.0

@export_group("Aceleração")
## Taxa de aproximação da velocidade alvo quando há intenção de movimento.
@export_range(0.1, 100.0, 0.1) var acceleration: float = 12.0
## Taxa de aproximação de zero quando não há intenção de movimento.
@export_range(0.1, 100.0, 0.1) var deceleration: float = 16.0

@export_group("Gravidade")
## Aceleração de queda aplicada quando o corpo não está no chão (unidades/s²).
@export_range(0.0, 50.0, 0.1) var gravity: float = 9.8
## Limite inferior da velocidade vertical (queda terminal).
@export_range(0.0, 100.0, 0.1) var max_fall_speed: float = 30.0
