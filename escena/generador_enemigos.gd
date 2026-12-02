extends Node

#Genera enemigos periodicamente, fuera de la vista de la cÁmara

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
@export var tiempos_boss: Array[float] = [60.0, 180.0]	#Segundos de juego a los que sale cada boss
@export var escala_boss := Vector2(6, 6)
@export var vida_boss := 600
@export var dano_boss := 20

@export_group("Aparicion")
@export var margen_fuera_pantalla := 60.0
@export var distancia_minima := 380.0

const RADIO_APARICION := 12.0
const ANGULOS_ALTERNATIVOS: Array[float] = [0.0, PI]

@onready var temporizador_enemigos: Timer = $TemporizadorEnemigos
@onready var contenedor: Node2D = _buscar_contenedor()

var _jugador: Node2D = null

var _consulta_aparicion: PhysicsShapeQueryParameters2D

#Tiempo de juego transcurrido, no cuenta las pausas
var tiempo_juego := 0.0

#Bosses ya generados, se guarda en la partida para no repetirlos al cargar
var indice_boss := 0

func _ready() -> void:
	_crear_consulta_aparicion()
	temporizador_enemigos.timeout.connect(_on_temporizador_enemigos_timeout)
	temporizador_enemigos.start(intervalo_inicial)

	#Si hay partida guardada, restaurarla
	if Guardado.existe():
		var jugador := get_tree().get_first_node_in_group("jugador")
		Guardado.cargar(jugador, self, contenedor)

func _process(delta: float) -> void:
	tiempo_juego += delta
	_comprobar_boss()

#Bosses a tiempos fijos de juego
func _comprobar_boss() -> void:
	if sprite_boss == null or indice_boss >= tiempos_boss.size():
		return
	if escena_enemigo == null or contenedor == null:
		return
	if tiempo_juego < tiempos_boss[indice_boss]:
		return
	if _crear_enemigo(sprite_boss, escala_boss, vida_boss, dano_boss):
		indice_boss += 1

#Vuelve a calcular el boss pendiente (lo usa Guardado)
func recalcular_boss() -> void:
	indice_boss = 0
	while indice_boss < tiempos_boss.size() and tiempo_juego >= tiempos_boss[indice_boss]:
		indice_boss += 1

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

func intervalo_actual() -> float:
	var minutos := tiempo_juego / 60.0
	return maxf(intervalo_inicial - reduccion_por_minuto * minutos, intervalo_minimo)

#Elige un tipo de enemigo al azar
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

func _crear_enemigo(frames: SpriteFrames, escala: Vector2, vida_maxima: int, dano: int) -> bool:
	if escena_enemigo == null or contenedor == null:
		push_error("Generador sin 'escena_enemigo' o 'contenedor' asignado")
		return false
	
	var punto := _punto_aparicion()
	if punto == Vector2.INF:
		return false
	
	var enemigo := escena_enemigo.instantiate() as Enemigo
	if enemigo == null:
		push_error("La escena de enemigo no usa enemigo.gd")
		return false
	
	enemigo.position = punto
	enemigo.configurar(frames, escala, vida_maxima, dano)
	contenedor.add_child(enemigo, true)
	return true

#Punto fuera de la vista actual de la camara y libre de obstaculos
func _punto_aparicion() -> Vector2:
	var jugador := _obtener_jugador()
	if jugador == null:
		return Vector2.INF
	
	var vista := _rect_vista()
	var centro := vista.get_center()
	var media := vista.size * 0.5 + Vector2.ONE * margen_fuera_pantalla
	
	#Buscador de punto de spawn
	for _intento in 10:
		var angulo := randf() * TAU
		for desfase in ANGULOS_ALTERNATIVOS:
			var punto := _punto_en_perimetro(centro, media, angulo + desfase)
			
			#Descartar los lados que caen fuera del mapa
			if not Limites.contiene(punto):
				continue
			
			#Evita aparecer encima del jugador
			if punto.distance_to(jugador.global_position) < distancia_minima:
				continue
			
			if _esta_libre(punto):
				return punto
	
	return Vector2.INF

#Rectangulo se ve en el momento para que el spawn sea fuera
func _rect_vista() -> Rect2:
	var vista := get_viewport()
	var lienzo := vista.get_canvas_transform()
	var pantalla := vista.get_visible_rect()
	var tamano := pantalla.size / lienzo.get_scale()
	var centro := lienzo.affine_inverse() * (pantalla.position + pantalla.size * 0.5)
	return Rect2(centro - tamano * 0.5, tamano)

#Coordenada fuera de vision del spawn
func _punto_en_perimetro(centro: Vector2, media: Vector2, angulo: float) -> Vector2:
	var direccion := Vector2.from_angle(angulo)
	var distancia_borde := 1.0 / maxf(absf(direccion.x) / media.x, absf(direccion.y) / media.y)
	return centro + direccion * distancia_borde

#comprueba que no haya obstáculo en el punto
func _esta_libre(punto: Vector2) -> bool:
	_consulta_aparicion.transform = Transform2D(0.0, punto)
	var espacio := get_viewport().world_2d.direct_space_state
	return espacio.intersect_shape(_consulta_aparicion, 1).is_empty()
