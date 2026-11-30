class_name Animaciones
extends RefCounted

#Movimiento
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

#Variantes golpe melee
static func de_direccion_ataque(direccion: Vector2, prioridad_horizontal := false) -> StringName:
	if direccion.is_zero_approx():
		return ATAQUE_ABAJO
	
	var usa_horizontal := absf(direccion.x) > absf(direccion.y)
	if prioridad_horizontal and not is_zero_approx(direccion.x):
		usa_horizontal = true
	
	if usa_horizontal:
		return ATAQUE_DERECHA if direccion.x > 0.0 else ATAQUE_IZQUIERDA
	
	return ATAQUE_ABAJO if direccion.y > 0.0 else ATAQUE_ARRIBA

#Variantes muerte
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
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(animacion):
		return
	if sprite.animation != animacion:
		sprite.play(animacion)
