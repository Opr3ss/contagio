class_name Enemigo
extends CharacterBody2D

const VELOCIDAD_BASE = 128.0

#Separacion entre enemigos: ya no chocan entre si, este empuje evita que se apilen
const RADIO_SEPARACION = 16.0
const FUERZA_SEPARACION = 90.0
#Solape que se tolera antes de empujar (evita temblar cuando ya estan parados)
const SOLAPE_TOLERADO = 4.0

#Mitad del cuerpo visible del jugador (su sprite es de 48x48 y el dibujo ocupa unos 27x46)
const MEDIO_JUGADOR = Vector2(13.5, 23.0)

#Cuanto se mete el borde del enemigo agrandado dentro del jugador al detenerse
const PENETRACION = 6.0

@export var velocidad: float = VELOCIDAD_BASE

#Distancia a la que se detiene un enemigo de tamaño normal (los agrandados paran al tocar al jugador)
@export var distancia_contacto: float = 10.0

#Referencia al nodo de la animación
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

var objetivo: Node2D = null

#Escala que se le dio con configurar() y mitad del dibujo de cada animacion (cache)
var _escala := Vector2.ONE
var _medios_visibles := {}

#Cuanto le frenan los otros enemigos por solaparse (0 = libre, 1 = totalmente tapado)
var _solape := 0.0

func _ready() -> void:
	add_to_group("enemigos")
	_buscar_objetivo()

func configurar(frames: SpriteFrames, escala := Vector2.ONE) -> void:
	var sprite := $AnimatedSprite2D as AnimatedSprite2D
	sprite.sprite_frames = frames
	scale = escala
	_escala = escala
	_medios_visibles.clear()

func _buscar_objetivo() -> void:
	objetivo = get_tree().get_first_node_in_group("jugador") as Node2D

#Movimiento persigue al jugador y choca con el resto del mundo
func _physics_process(_delta: float) -> void:
	if not is_instance_valid(objetivo):
		objetivo = null
		_buscar_objetivo()
		if objetivo == null:
			velocity = Vector2.ZERO
			return
	
	#Se detiene al contacto
	var hacia := objetivo.global_position - global_position
	var direccion := hacia.normalized()
	var separacion := _separacion()
	
	var acercamiento := direccion * velocidad
	#Dentro de la distancia de contacto ya no se acerca
	if hacia.length() <= _distancia_contacto(direccion):
		acercamiento = Vector2.ZERO
	#El que esta tapado por otros frena: asi se reparten en vez de apilarse
	velocity = acercamiento * (1.0 - _solape) + separacion
	
	#Mueve al enemigo y procesa los choques
	move_and_slide()
	
	#Limites mapa
	position = Limites.limitar(position)
	
	# Animacion segun dirección
	Animaciones.reproducir(animated_sprite, Animaciones.de_direccion(direccion))

#Los enemigos agrandados se detienen cuando el borde de su dibujo toca el del jugador
func _distancia_contacto(direccion: Vector2) -> float:
	#Los normales mantienen la distancia fija de siempre
	if _escala == Vector2.ONE:
		return distancia_contacto
	
	var medio := _medio_visible(animated_sprite.animation)
	if medio == Vector2.ZERO:
		return distancia_contacto
	
	#Distancia al borde de cada rectangulo (el del enemigo y el del jugador) en esa direccion
	var dx := maxf(absf(direccion.x), 0.001)
	var dy := maxf(absf(direccion.y), 0.001)
	var borde_enemigo := minf(medio.x / dx, medio.y / dy)
	var borde_jugador := minf(MEDIO_JUGADOR.x / dx, MEDIO_JUGADOR.y / dy)
	return borde_enemigo + borde_jugador - PENETRACION

#Mitad del dibujo ya escalado, sin contar el relleno transparente del PNG
func _medio_visible(anim: StringName) -> Vector2:
	if _medios_visibles.has(anim):
		return _medios_visibles[anim]
	
	var mitad := Vector2.ZERO
	var frames := animated_sprite.sprite_frames
	if frames != null and frames.has_animation(anim):
		var textura := frames.get_frame_texture(anim, 0)
		if textura != null:
			mitad = textura.get_image().get_used_rect().size * 0.5 * animated_sprite.scale * scale
	
	_medios_visibles[anim] = mitad
	return mitad

#Empuje para apartarse de los otros enemigos (ya no colisionan entre ellos)
func _separacion() -> Vector2:
	var empuje := Vector2.ZERO
	_solape = 0.0
	for nodo in get_tree().get_nodes_in_group("enemigos"):
		var otro := nodo as Node2D
		if otro == null or otro == self:
			continue
		
		#Cuerpo de cada uno segun su escala: el boss ocupa mucho mas que un virus
		var contacto := RADIO_SEPARACION * (scale.x + otro.scale.x)
		var diferencia := global_position - otro.global_position
		var distancia := diferencia.length()
		if distancia >= contacto:
			continue
		
		var solape := contacto - distancia - SOLAPE_TOLERADO
		if solape <= 0.0:
			continue
		_solape = maxf(_solape, solape / contacto)
		
		#El mas pequeño se aparta mas y el grande casi no se mueve
		var peso := otro.scale.x / (scale.x + otro.scale.x)
		if distancia < 0.001:
			#Mismo punto: apartarse en una direccion cualquiera
			diferencia = Vector2.RIGHT.rotated(randf() * TAU)
			distancia = 0.001
		
		empuje += diferencia / distancia * (solape / contacto) * FUERZA_SEPARACION * peso
	
	return empuje.limit_length(FUERZA_SEPARACION)
