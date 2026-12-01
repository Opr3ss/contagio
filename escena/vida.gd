class_name Vida
extends Node

#Avisos cambios en vida
signal cambio(actual: int, maximo: int)
signal murio

@export var maximo := 100
var actual := 0

func _ready() -> void:
	actual = maximo
	cambio.emit(actual, maximo)

func esta_vivo() -> bool:
	return actual > 0

func recibir(cantidad := 1) -> bool:
	if not esta_vivo():
		return false
	actual = maxi(actual - cantidad, 0)
	cambio.emit(actual, maximo)
	if actual == 0:
		murio.emit()
	return true

func curar(cantidad := 1) -> void:
	if not esta_vivo():
		return
	actual = mini(actual + cantidad, maximo)	#Suma vida sin superar el máximo
	cambio.emit(actual, maximo)
