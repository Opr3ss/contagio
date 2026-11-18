class_name Limites
extends RefCounted

#Area jugable: hasta donde pueden llegar jugador y enemigos
const IZQUIERDA: int = -950
const DERECHA: int = 950
const ARRIBA: int = -430
const ABAJO: int = 430

#Limites de la camara: coinciden con los bordes del mapa
const CAMARA_IZQUIERDA: int = -1000
const CAMARA_DERECHA: int = 1000
const CAMARA_ARRIBA: int = -560
const CAMARA_ABAJO: int = 560

#Recorta una posicion al area jugable
static func limitar(posicion: Vector2) -> Vector2:
	return Vector2(
		clampf(posicion.x, IZQUIERDA, DERECHA),
		clampf(posicion.y, ARRIBA, ABAJO)
	)

static func contiene(posicion: Vector2) -> bool:
	return (
		posicion.x >= IZQUIERDA and posicion.x <= DERECHA
		and posicion.y >= ARRIBA and posicion.y <= ABAJO
	)

#Unica fuente de verdad de los limites de la camara
static func aplicar_limites_camara(camara: Camera2D) -> void:
	camara.limit_left = CAMARA_IZQUIERDA
	camara.limit_right = CAMARA_DERECHA
	camara.limit_top = CAMARA_ARRIBA
	camara.limit_bottom = CAMARA_ABAJO
