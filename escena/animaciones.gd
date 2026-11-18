class_name Animaciones
extends RefCounted

const DERECHA := &"mover_der"
const IZQUIERDA := &"mover_izq"
const ARRIBA := &"mover_arriba"
const ABAJO := &"mover_abajo"
const QUIETO := &"idle"

#Animaciones de golpe melee
const ATAQUE_DERECHA := &"ataque_der"
const ATAQUE_IZQUIERDA := &"ataque_izq"
const ATAQUE_ARRIBA := &"ataque_arriba"
const ATAQUE_ABAJO := &"ataque_abajo"

#Animaciones de muerte
const MUERTE_DERECHA := &"dying_der"
const MUERTE_IZQUIERDA := &"dying_izq"
const MUERTE_ARRIBA := &"dying_arriba"
const MUERTE_ABAJO := &"dying_abajo"

#Traduce una direccion a su animacion.
static func de_direccion(direccion: Vector2, prioridad_horizontal := false) -> StringName:
	if direccion.is_zero_approx():
		return QUIETO
	
	#Control sobre usar animacion lateral o vertical
	var usa_horizontal := absf(direccion.x) > absf(direccion.y)
	if prioridad_horizontal and not is_zero_approx(direccion.x):
		usa_horizontal = true
	
	if usa_horizontal:
		return DERECHA if direccion.x > 0.0 else IZQUIERDA
	
	return ABAJO if direccion.y > 0.0 else ARRIBA

#Variante para el golpe melee
static func de_direccion_ataque(direccion: Vector2, prioridad_horizontal := false) -> StringName:
	if direccion.is_zero_approx():
		return ATAQUE_ABAJO
	
	var usa_horizontal := absf(direccion.x) > absf(direccion.y)
	if prioridad_horizontal and not is_zero_approx(direccion.x):
		usa_horizontal = true
	
	if usa_horizontal:
		return ATAQUE_DERECHA if direccion.x > 0.0 else ATAQUE_IZQUIERDA
	
	return ATAQUE_ABAJO if direccion.y > 0.0 else ATAQUE_ARRIBA

#Variante para la muerte: reutiliza la direccion del jugador
static func animacion_muerte(direccion: Vector2, prioridad_horizontal := false) -> StringName:
	if direccion.is_zero_approx():
		return MUERTE_ABAJO
	
	var usa_horizontal := absf(direccion.x) > absf(direccion.y)
	if prioridad_horizontal and not is_zero_approx(direccion.x):
		usa_horizontal = true
	
	if usa_horizontal:
		return MUERTE_DERECHA if direccion.x > 0.0 else MUERTE_IZQUIERDA
	
	return MUERTE_ABAJO if direccion.y > 0.0 else MUERTE_ARRIBA

#Evita reiniciar la animacion en cada frame
static func reproducir(sprite: AnimatedSprite2D, animacion: StringName) -> void:
	#Evita errores si la animacion no existe en este sprite (p. ej. enemigos sin idle)
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(animacion):
		return
	if sprite.animation != animacion:
		sprite.play(animacion)
