class_name Animaciones
extends RefCounted

#Nombres de animacion compartidos por jugador y enemigos
const DERECHA := &"mover_der"
const IZQUIERDA := &"mover_izq"
const ARRIBA := &"mover_arriba"
const ABAJO := &"mover_abajo"
const QUIETO := &"idle"

#Traduce una direccion a su animacion.
#prioridad_horizontal: en diagonal gana el eje X (jugador); si es false gana el eje dominante (enemigos)
static func de_direccion(direccion: Vector2, prioridad_horizontal := false) -> StringName:
	if direccion == Vector2.ZERO:
		return QUIETO
	
	var usa_horizontal := absf(direccion.x) > absf(direccion.y)
	if prioridad_horizontal and not is_zero_approx(direccion.x):
		usa_horizontal = true
	
	if usa_horizontal:
		return DERECHA if direccion.x > 0.0 else IZQUIERDA
	
	return ABAJO if direccion.y > 0.0 else ARRIBA

#Evita reiniciar la animacion (y la busqueda por nombre) en cada frame
static func reproducir(sprite: AnimatedSprite2D, animacion: StringName) -> void:
	if sprite.animation != animacion:
		sprite.play(animacion)
