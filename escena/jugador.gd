extends CharacterBody2D

const VELOCIDAD = 200.0

#Al tocar un enemigo el jugador se mueve mas lento
@export var factor_ralentizacion := 0.8

#Referencia al nodo de la animación
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

#Detecta enemigos en contacto (no bloquean el movimiento)
@onready var detector_enemigos: Area2D = $DetectorEnemigos

@onready var camara: Camera2D = $Camera2D

#Enemigos que estan tocando el detector
var enemigos_en_contacto := 0

func _ready() -> void:
	#Los limites viven en Limites, no en la escena
	Limites.aplicar_limites_camara(camara)
	detector_enemigos.body_entered.connect(_on_detector_enemigos_body_entered)
	detector_enemigos.body_exited.connect(_on_detector_enemigos_body_exited)

func _on_detector_enemigos_body_entered(_body: Node2D) -> void:
	enemigos_en_contacto += 1

func _on_detector_enemigos_body_exited(_body: Node2D) -> void:
	enemigos_en_contacto = maxi(enemigos_en_contacto - 1, 0)

#Movimiento
func _physics_process(_delta: float) -> void:
	var entrada := Vector2(
		Input.get_axis("izquierda", "derecha"),
		Input.get_axis("arriba", "abajo")
	)
	
	#Al tocar un enemigo se ralentiza
	var velocidad_actual := VELOCIDAD
	if enemigos_en_contacto > 0:
		velocidad_actual *= factor_ralentizacion
	
	if entrada != Vector2.ZERO:
		#Normalizado para que no aumente la velocidad en diagonal
		velocity = entrada.normalized() * velocidad_actual
	else:
		velocity.x = move_toward(velocity.x, 0.0, VELOCIDAD)
		velocity.y = move_toward(velocity.y, 0.0, VELOCIDAD)
	
	#Mueve al personaje y procesa los choques
	move_and_slide()
	
	#Limites mapa
	position = Limites.limitar(position)
	
	#Animacion segun la entrada (no la velocidad, para que no parpadee contra las paredes)
	Animaciones.reproducir(animated_sprite, Animaciones.de_direccion(entrada, true))
