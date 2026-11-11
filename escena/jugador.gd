extends CharacterBody2D

const velocidad = 200.0

#Al tocar un enemigo el jugador se mueve mas lento
@export var factor_ralentizacion := 0.8

#Referencia al nodo de la animación
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

#Detecta enemigos en contacto (no bloquean el movimiento)
@onready var detector_enemigos: Area2D = $DetectorEnemigos

#Movimiento
func _physics_process(_delta: float) -> void:
	var direction_x = Input.get_axis("izquierda", "derecha")
	var direction_y = Input.get_axis("arriba", "abajo")
	var input_dir = Vector2(direction_x, direction_y)
	
	#Al tocar un enemigo se ralentiza
	var velocidad_actual := velocidad
	if detector_enemigos.has_overlapping_bodies():
		velocidad_actual *= factor_ralentizacion
		
	#Para que no aumente la velocidad en diagonal
	if input_dir != Vector2.ZERO:
		var direction = input_dir.normalized() 
		
		velocity = direction * velocidad_actual
	else:
		velocity.x = move_toward(velocity.x, 0, velocidad)
		velocity.y = move_toward(velocity.y, 0, velocidad)
	#Mueve al personaje y procesa los choques
	move_and_slide()
	
	#Limites mapa
	position.x = clamp(position.x, Limites.IZQUIERDA, Limites.DERECHA)
	position.y = clamp(position.y, Limites.ARRIBA, Limites.ABAJO)
	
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
