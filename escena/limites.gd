class_name Limites
extends RefCounted

#Area jugable: hasta donde pueden llegar jugador y enemigos
const IZQUIERDA = -950
const DERECHA = 950
const ARRIBA = -430
const ABAJO = 430

#Limites de la camara: coinciden con los bordes del mapa
const CAMARA_IZQUIERDA = -1000
const CAMARA_DERECHA = 1000
const CAMARA_ARRIBA = -560
const CAMARA_ABAJO = 560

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
