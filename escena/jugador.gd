extends CharacterBody2D

const velocidad = 200.0
const LIMITE_IZQUIERDA = -950
const LIMITE_DERECHA = 950   
const LIMITE_ARRIBA = -430
const LIMITE_ABAJO = 430     

func _physics_process(_delta: float) -> void:
	#Movimiento
	var direction_x = Input.get_axis("izquierda", "derecha")
	var direction_y = Input.get_axis("arriba", "abajo")
	
	if direction_x or direction_y:
		velocity.x = direction_x * velocidad
		velocity.y = direction_y * velocidad
	else:
		velocity.x = move_toward(velocity.x, 0, velocidad)
		velocity.y = move_toward(velocity.y, 0, velocidad)

	#Mueve al personaje y procesa los choques
	move_and_slide()
	#Limites mapa
	position.x = clamp(position.x, LIMITE_IZQUIERDA, LIMITE_DERECHA)
	position.y = clamp(position.y, LIMITE_ARRIBA, LIMITE_ABAJO)
