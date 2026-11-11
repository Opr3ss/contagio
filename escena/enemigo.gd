class_name Enemigo
extends CharacterBody2D

const VELOCIDAD_BASE = 128.0

@export var velocidad: float = VELOCIDAD_BASE

#Distancia a la que el enemigo se detiene al alcanzar al jugador
@export var distancia_contacto := 10.0

#Referencia al nodo de la animación
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

var objetivo: Node2D = null

func _ready() -> void:
	_buscar_objetivo()

#El generador configura el tipo sin tocar los nodos internos
#Se puede llamar antes o despues de add_child
func configurar(frames: SpriteFrames, escala := Vector2.ONE) -> void:
	var sprite := $AnimatedSprite2D as AnimatedSprite2D
	sprite.sprite_frames = frames
	scale = escala

#Se vuelve a buscar si el jugador no existe todavia o fue liberado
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
	if global_position.distance_to(objetivo.global_position) <= distancia_contacto:
		velocity = Vector2.ZERO
		return
	
	var direccion := (objetivo.global_position - global_position).normalized()
	velocity = direccion * velocidad
	
	#Mueve al enemigo y procesa los choques
	move_and_slide()
	
	#Limites mapa
	position = Limites.limitar(position)
	
	# Animacion segun dirección
	Animaciones.reproducir(animated_sprite, Animaciones.de_direccion(direccion))
