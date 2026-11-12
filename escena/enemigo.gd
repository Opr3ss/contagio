class_name Enemigo
extends CharacterBody2D

const VELOCIDAD_BASE = 128.0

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

func _ready() -> void:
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
	if hacia.length() <= _distancia_contacto(direccion):
		velocity = Vector2.ZERO
		return
	
	velocity = direccion * velocidad
	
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
