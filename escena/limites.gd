class_name Limites
extends RefCounted

#Area jugable
const IZQUIERDA: int = -950
const DERECHA: int = 950
const ARRIBA: int = -430
const ABAJO: int = 430

#Limites de la camara
const CAMARA_IZQUIERDA: int = -1000
const CAMARA_DERECHA: int = 1000
const CAMARA_ARRIBA: int = -560
const CAMARA_ABAJO: int = 560

#Límite efectivo del area jugable
static func limitar(posicion: Vector2) -> Vector2:
	return Vector2(
		clampf(posicion.x, IZQUIERDA, DERECHA),
		clampf(posicion.y, ARRIBA, ABAJO)
	)

#Comprueba si una posición esta dentro del area jugable para los puntos de aparición
static func contiene(posicion: Vector2) -> bool:
	return (
		posicion.x >= IZQUIERDA and posicion.x <= DERECHA
		and posicion.y >= ARRIBA and posicion.y <= ABAJO
	)

static func aplicar_limites_camara(camara: Camera2D) -> void:
	camara.limit_left = CAMARA_IZQUIERDA
	camara.limit_right = CAMARA_DERECHA
	camara.limit_top = CAMARA_ARRIBA
	camara.limit_bottom = CAMARA_ABAJO
