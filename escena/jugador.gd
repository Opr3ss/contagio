extends CharacterBody2D

const velocidad = 200

func _physics_process(_delta: float) -> void:
	# 1. Obtener la dirección del movimiento (Teclas WASD o Flechas)
	var direction_x = Input.get_axis("izquierda", "derecha")
	var direction_y = Input.get_axis("arriba", "abajo")
	
	# 2. Aplicar la velocidad en los ejes X e Y
	if direction_x or direction_y:
		velocity.x = direction_x * velocidad
		velocity.y = direction_y * velocidad
	else:
		velocity.x = move_toward(velocity.x, 0, velocidad)
		velocity.y = move_toward(velocity.y, 0, velocidad)

	# 3. ¡LA FUNCIÓN CLAVE! Esto mueve al personaje y procesa los choques
	move_and_slide()
