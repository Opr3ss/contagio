extends Node

#Genera enemigos periodicamente, fuera de la vista de la camara

@export var escena_enemigo: PackedScene

@export_group("Tipos")
@export var tipos: Array[SpriteFrames] = []
@export var pesos: Array[float] = []
@export var sprite_boss: SpriteFrames

@export_group("Ritmo")
@export var intervalo_inicial := 2.5
@export var intervalo_minimo := 0.8
@export var reduccion_por_minuto := 0.35

@export_group("Boss")
@export var retraso_primer_boss := 60.0
@export var intervalo_boss := 45.0

@export_group("Aparicion")
@export var margen_fuera_pantalla := 60.0
@export var distancia_minima := 380.0

@onready var temporizador_enemigos: Timer = $TemporizadorEnemigos
@onready var temporizador_boss: Timer = $TemporizadorBoss
@onready var contenedor: Node2D = get_parent().get_node("Entidades") as Node2D
@onready var jugador: Node2D = get_tree().get_first_node_in_group("jugador")

var tiempo_inicio := 0

func _ready() -> void:
	tiempo_inicio = Time.get_ticks_msec()
	temporizador_enemigos.timeout.connect(_on_temporizador_enemigos_timeout)
	temporizador_boss.timeout.connect(_on_temporizador_boss_timeout)
	temporizador_enemigos.start(intervalo_inicial)
	temporizador_boss.start(retraso_primer_boss)

func _on_temporizador_enemigos_timeout() -> void:
	var frames := _elegir_tipo()
	if frames != null:
		_crear_enemigo(frames, Vector2.ONE)
	
	#Cada vez mas seguido
	temporizador_enemigos.start(_intervalo_actual())

func _on_temporizador_boss_timeout() -> void:
	if sprite_boss != null:
		_crear_enemigo(sprite_boss, Vector2(2, 2))
	temporizador_boss.start(intervalo_boss)

func _intervalo_actual() -> float:
	var minutos := (Time.get_ticks_msec() - tiempo_inicio) / 60000.0
	return maxf(intervalo_inicial - reduccion_por_minuto * minutos, intervalo_minimo)

#Elige un tipo al azar (el boss no)
func _elegir_tipo() -> SpriteFrames:
	if tipos.is_empty():
		return null
	
	if pesos.size() != tipos.size():
		return tipos.pick_random()
	
	var total := 0.0
	for peso in pesos:
		total += peso
	
	var valor := randf() * total
	for i in tipos.size():
		valor -= pesos[i]
		if valor <= 0.0:
			return tipos[i]
	
	return tipos[tipos.size() - 1]

func _crear_enemigo(frames: SpriteFrames, escala: Vector2) -> void:
	var punto := _punto_aparicion()
	if punto == Vector2.INF:
		return
	
	var enemigo := escena_enemigo.instantiate() as CharacterBody2D
	var sprite := enemigo.get_node("AnimatedSprite2D") as AnimatedSprite2D
	sprite.sprite_frames = frames
	enemigo.scale = escala
	enemigo.position = punto
	contenedor.add_child(enemigo, true)

func _punto_aparicion() -> Vector2:
	if jugador == null:
		return Vector2.INF
	
	var vista := get_viewport().get_visible_rect().size
	var radio := maxf(vista.x, vista.y) * 0.5 + margen_fuera_pantalla
	
	for _intento in 10:
		var angulo := randf() * TAU
		var punto := jugador.global_position + Vector2(cos(angulo), sin(angulo)) * radio
		punto.x = clampf(punto.x, Limites.IZQUIERDA, Limites.DERECHA)
		punto.y = clampf(punto.y, Limites.ARRIBA, Limites.ABAJO)
		
		if punto.distance_to(jugador.global_position) < distancia_minima:
			continue
		
		if _esta_libre(punto):
			return punto
	
	return Vector2.INF

func _esta_libre(punto: Vector2) -> bool:
	var forma := CircleShape2D.new()
	forma.radius = 12.0
	
	var parametros := PhysicsShapeQueryParameters2D.new()
	parametros.shape = forma
	parametros.transform = Transform2D(0.0, punto)
	parametros.collision_mask = 1
	parametros.collide_with_bodies = true
	
	var espacio := get_viewport().world_2d.direct_space_state
	return espacio.intersect_shape(parametros, 1).is_empty()
