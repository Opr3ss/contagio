extends Node2D

var direccion: Vector2 = Vector2(1,0)
var velocidad: int = 5

func _physics_process(delta: float) -> void:
	direccion = Input.get_vector("izquierda", "derecha", "arriba", "abajo")
	
	
	position += direccion * velocidad
	
