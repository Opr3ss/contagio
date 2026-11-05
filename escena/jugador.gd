extends CharacterBody2D

const velocidad = 200.0

const LIMITE_IZQUIERDA = -950
const LIMITE_DERECHA = 950   
const LIMITE_ARRIBA = -430
const LIMITE_ABAJO = 430     

#Referencia al nodo de la animación
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

#Movimiento
func _physics_process(_delta: float) -> void:
	var direction_x = Input.get_axis("izquierda", "derecha")
	var direction_y = Input.get_axis("arriba", "abajo")
	var input_dir = Vector2(direction_x, direction_y)
	
	if input_dir != Vector2.ZERO:
		var direction = input_dir.normalized() #para que no aumente la velocidad en diagonal
		
		velocity = direction * velocidad
	else:
		velocity.x = move_toward(velocity.x, 0, velocidad)
		velocity.y = move_toward(velocity.y, 0, velocidad)
	#Mueve al personaje y procesa los choques
	move_and_slide()
	
	#Limites mapa
	position.x = clamp(position.x, LIMITE_IZQUIERDA, LIMITE_DERECHA)
	position.y = clamp(position.y, LIMITE_ARRIBA, LIMITE_ABAJO)
	
# Animaciones correr
	if velocity.length() > 0:
		
		if direction_x > 0:
			animated_sprite.play("run_der")
			
		elif direction_x < 0:
			animated_sprite.play("run_izq")
			
		elif direction_y < 0:
			animated_sprite.play("run_arriba")
			
		elif direction_y > 0:
			animated_sprite.play("run_abajo")
			
	else:
		animated_sprite.play("idle") 
