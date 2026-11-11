extends CharacterBody2D

#20% mas lento que el jugador (200)
const VELOCIDAD_BASE = 160.0

@export var velocidad: float = VELOCIDAD_BASE

#Referencia al nodo de la animación
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

var objetivo: Node2D = null

func _ready() -> void:
	objetivo = get_tree().get_first_node_in_group("jugador")

#Movimiento: persigue al jugador y choca con el resto del mundo
func _physics_process(_delta: float) -> void:
	if objetivo == null:
		velocity = Vector2.ZERO
		return

	var direccion = (objetivo.global_position - global_position).normalized()
	
	if direccion == Vector2.ZERO:
		velocity = Vector2.ZERO
		return
	
	velocity = direccion * velocidad
	
	#Mueve al enemigo y procesa los choques
	move_and_slide()
	
	#Limites mapa
	position.x = clamp(position.x, Limites.IZQUIERDA, Limites.DERECHA)
	position.y = clamp(position.y, Limites.ARRIBA, Limites.ABAJO)
	
	# Animaciones segun la dirección dominante (solo hay 4 direcciones)
	if abs(direccion.x) > abs(direccion.y):
		
		if direccion.x > 0:
			animated_sprite.play("mover_der")
			
		else:
			animated_sprite.play("mover_izq")
			
	elif direccion.y > 0:
		animated_sprite.play("mover_abajo")
		
	else:
		animated_sprite.play("mover_arriba")
