class_name Vida
extends Node

#Vida compartida por jugador y enemigos

signal cambio(actual: int, maximo: int)
signal golpeada(cantidad: int)
signal murio

@export var maximo := 100
#Segundos de invulnerabilidad tras un golpe (0 = sin i-frames)
@export var invulnerabilidad := 0.0

var actual := 0

var _gracia := 0.0

func _ready() -> void:
	actual = maximo
	cambio.emit(actual, maximo)

func _process(delta: float) -> void:
	if _gracia > 0.0:
		_gracia = maxf(_gracia - delta, 0.0)

func esta_vivo() -> bool:
	return actual > 0

#Devuelve true si el golpe entra (false si estaba invulnerable o muerto)
func recibir(cantidad := 1) -> bool:
	if _gracia > 0.0 or not esta_vivo():
		return false

	actual = maxi(actual - cantidad, 0)
	_gracia = invulnerabilidad
	golpeada.emit(cantidad)
	cambio.emit(actual, maximo)

	if actual == 0:
		murio.emit()

	return true

func curar(cantidad := 1) -> void:
	if not esta_vivo():
		return

	actual = mini(actual + cantidad, maximo)
	cambio.emit(actual, maximo)
