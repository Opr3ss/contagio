extends Node

#Genera enemigos periodicamente, fuera de la vista de la camara

@export var escena_enemigo: PackedScene

@export_node_path("Node2D") var contenedor_ruta: NodePath

@export_group("Tipos")
@export var tipos: Array[SpriteFrames] = []
@export var pesos: Array[float] = []	#Control frecuencia relativa de aparicion de enemigos
@export var vidas: Array[int] = []
@export var danos: Array[int] = []
@export var sprite_boss: SpriteFrames

@export_group("Ritmo")
@export var intervalo_inicial := 2.5
@export var intervalo_minimo := 0.8
@export var reduccion_por_minuto := 0.35

@export_group("Boss")
@export var retrasos_boss: Array[float] = [60.0, 120.0]
@export var escala_boss := Vector2(6, 6)
@export var vida_boss := 600
@export var dano_boss := 20

@export_group("Aparicion")
@export var margen_fuera_pantalla := 60.0
@export var distancia_minima := 380.0

const RADIO_APARICION := 12.0
const ANGULOS_ALTERNATIVOS: Array[float] = [0.0, PI]

@onready var temporizador_enemigos: Timer = $TemporizadorEnemigos
@onready var temporizador_boss: Timer = $TemporizadorBoss
@onready var contenedor: Node2D = _buscar_contenedor()

var _jugador: Node2D = null

var _consulta_aparicion: PhysicsShapeQueryParameters2D

var tiempo_inicio := 0

#Bosses ya generados; se guarda en la partida para no repetirlos al cargar
var indice_boss := 0

func _ready() -> void:
	tiempo_inicio = Time.get_ticks_msec()
	
	_crear_consulta_aparicion()
	
	temporizador_enemigos.timeout.connect(_on_temporizador_enemigos_timeout)
	temporizador_boss.timeout.connect(_on_temporizador_boss_timeout)
	temporizador_enemigos.start(intervalo_inicial)
	_programar_boss()

	#Si hay partida guardada, restaurarla
	if Guardado.existe():
		var jugador := get_tree().get_first_node_in_group("jugador")
		Guardado.cargar(jugador, self, contenedor)

func detener() -> void:
	var t1 := get_node_or_null("TemporizadorEnemigos") as Timer
	var t2 := get_node_or_null("TemporizadorBoss") as Timer
	if t1 != null:
		t1.stop()
	if t2 != null:
		t2.stop()
	set_process(false)

func _buscar_contenedor() -> Node2D:
	if contenedor_ruta.is_empty():
		return null
	return get_node_or_null(contenedor_ruta) as Node2D

func _crear_consulta_aparicion() -> void:
	var forma := CircleShape2D.new()
	forma.radius = RADIO_APARICION
	
	_consulta_aparicion = PhysicsShapeQueryParameters2D.new()
	_consulta_aparicion.shape = forma
	_consulta_aparicion.collision_mask = 1
	_consulta_aparicion.collide_with_bodies = true

func _obtener_jugador() -> Node2D:
	if not is_instance_valid(_jugador):
		_jugador = get_tree().get_first_node_in_group("jugador") as Node2D
	return _jugador

func _on_temporizador_enemigos_timeout() -> void:
	var indice := _elegir_indice()
	if indice >= 0:
		_crear_enemigo(tipos[indice], Vector2.ONE, _vida_de(indice), _dano_de(indice))
	
	#Cada vez mas seguido
	temporizador_enemigos.start(intervalo_actual())

func _on_temporizador_boss_timeout() -> void:
	if sprite_boss != null:
		_crear_enemigo(sprite_boss, escala_boss, vida_boss, dano_boss)
	indice_boss += 1
	_programar_boss()

#Programa el siguiente boss pendiente; si ya no quedan, deja el timer parado
func _programar_boss() -> void:
	if indice_boss >= retrasos_boss.size():
		temporizador_boss.stop()
		return
	temporizador_boss.start(retrasos_boss[indice_boss])

#Espera hasta el proximo boss; 0 si ya no queda ninguno (lo usa Guardado)
func espera_siguiente_boss() -> float:
	if indice_boss >= retrasos_boss.size():
		return 0.0
	return retrasos_boss[indice_boss]

func intervalo_actual() -> float:
	var minutos := (Time.get_ticks_msec() - tiempo_inicio) / 60000.0
	return maxf(intervalo_inicial - reduccion_por_minuto * minutos, intervalo_minimo)

#Elige un tipo al azar (el boss no) y devuelve su indice
func _elegir_indice() -> int:
	if tipos.is_empty():
		return -1
	
	if pesos.size() != tipos.size():
		return randi() % tipos.size()
	
	var total := 0.0
	for peso in pesos:
		total += peso
	
	var valor := randf() * total
	for i in tipos.size():
		valor -= pesos[i]
		if valor <= 0.0:
			return i
	
	return tipos.size() - 1

func _vida_de(indice: int) -> int:
	return vidas[indice] if indice < vidas.size() else 40

func _dano_de(indice: int) -> int:
	return danos[indice] if indice < danos.size() else 5

func _crear_enemigo(frames: SpriteFrames, escala: Vector2, vida_maxima: int, dano: int) -> void:
	if escena_enemigo == null or contenedor == null:
		push_error("Generador sin 'escena_enemigo' o 'contenedor' asignado")
		return
	
	var punto := _punto_aparicion()
	if punto == Vector2.INF:
		return
	
	var enemigo := escena_enemigo.instantiate() as Enemigo
	if enemigo == null:
		push_error("La escena de enemigo no usa enemigo.gd")
		return
	
	enemigo.position = punto
	enemigo.configurar(frames, escala, vida_maxima, dano)
	contenedor.add_child(enemigo, true)

#Punto fuera de la vista actual de la camara y libre de obstaculos
func _punto_aparicion() -> Vector2:
	var jugador := _obtener_jugador()
	if jugador == null:
		return Vector2.INF
	
	var vista := _rect_vista()
	var centro := vista.get_center()
	var media := vista.size * 0.5 + Vector2.ONE * margen_fuera_pantalla
	
	for _intento in 10:
		var angulo := randf() * TAU
		for desfase in ANGULOS_ALTERNATIVOS:
			var punto := _punto_en_perimetro(centro, media, angulo + desfase)
			
			#Descartar los lados que caen fuera del mapa (jugador pegado a un borde)
			if not Limites.contiene(punto):
				continue
			
			if punto.distance_to(jugador.global_position) < distancia_minima:
				continue
			
			if _esta_libre(punto):
				return punto
	
	return Vector2.INF

#Rectangulo del mundo que se ve ahora mismo
func _rect_vista() -> Rect2:
	var vista := get_viewport()
	var lienzo := vista.get_canvas_transform()
	var pantalla := vista.get_visible_rect()
	var tamano := pantalla.size / lienzo.get_scale()
	var centro := lienzo.affine_inverse() * (pantalla.position + pantalla.size * 0.5)
	return Rect2(centro - tamano * 0.5, tamano)

#Punto sobre el borde del rectangulo visible
func _punto_en_perimetro(centro: Vector2, media: Vector2, angulo: float) -> Vector2:
	var direccion := Vector2.from_angle(angulo)
	var distancia_borde := 1.0 / maxf(absf(direccion.x) / media.x, absf(direccion.y) / media.y)
	return centro + direccion * distancia_borde

func _esta_libre(punto: Vector2) -> bool:
	_consulta_aparicion.transform = Transform2D(0.0, punto)
	var espacio := get_viewport().world_2d.direct_space_state
	return espacio.intersect_shape(_consulta_aparicion, 1).is_empty()
