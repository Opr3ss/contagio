extends Node

#Genera un objeto de boost en un punto al azar del mapa cada cierto tiempo.
#Solo hay un boost sin recoger a la vez: si ya hay uno, ese tick no genera otro.

@export var escena_boost: PackedScene

@export_node_path("Node2D") var contenedor_ruta: NodePath

@export_group("Ritmo")
@export var intervalo := 30.0
@export var duracion := 15.0

@export_group("Tipos")
#Probabilidad de que salga velocidad. El resto se reparte a partes iguales
#entre dano y cadencia (0.2 = 20% velocidad, 40% dano, 40% cadencia)
@export_range(0.0, 1.0) var probabilidad_velocidad := 0.2

@export_group("Aparicion")
@export var margen := 90.0
@export var distancia_minima_jugador := 150.0

const RADIO_LIBRE := 16.0
const INTENTOS := 12

@onready var temporizador: Timer = $TemporizadorBoost
@onready var contenedor: Node2D = _buscar_contenedor()

#Consulta reutilizada para descartar puntos sobre arboles/arbustos
var _consulta: PhysicsShapeQueryParameters2D

func _ready() -> void:
	_crear_consulta()
	temporizador.timeout.connect(_on_temporizador_timeout)
	temporizador.start(intervalo)

func detener() -> void:
	temporizador.stop()
	set_process(false)

func _buscar_contenedor() -> Node2D:
	if contenedor_ruta.is_empty():
		return null
	return get_node_or_null(contenedor_ruta) as Node2D

func _crear_consulta() -> void:
	var forma := CircleShape2D.new()
	forma.radius = RADIO_LIBRE
	
	_consulta = PhysicsShapeQueryParameters2D.new()
	_consulta.shape = forma
	_consulta.collision_mask = 1
	_consulta.collide_with_bodies = true

func _on_temporizador_timeout() -> void:
	if not _hay_boost_en_mapa():
		_crear_boost()
	temporizador.start(intervalo)

func _hay_boost_en_mapa() -> bool:
	for nodo in get_tree().get_nodes_in_group("boosts"):
		if is_instance_valid(nodo) and not nodo.is_queued_for_deletion():
			return true
	return false

func _crear_boost() -> void:
	if escena_boost == null or contenedor == null:
		push_error("GeneradorBoost sin 'escena_boost' o 'contenedor' asignado")
		return
	
	var punto := _punto_aleatorio()
	if punto == Vector2.INF:
		return
	
	var boost := escena_boost.instantiate() as Boost
	if boost == null:
		push_error("La escena de boost no usa boost.gd")
		return
	
	boost.tipo = _elegir_tipo()
	boost.duracion = duracion
	boost.position = punto
	contenedor.add_child(boost, true)

#Velocidad es menos probable; dano y cadencia se reparten el resto
func _elegir_tipo() -> int:
	if randf() < probabilidad_velocidad:
		return Boost.Tipo.VELOCIDAD
	return Boost.Tipo.DANO if randf() < 0.5 else Boost.Tipo.CADENCIA

#Punto al azar dentro del area jugable, libre de obstaculos y no pegado al jugador
func _punto_aleatorio() -> Vector2:
	var jugador := get_tree().get_first_node_in_group("jugador") as Node2D
	
	for _intento in INTENTOS:
		var punto := Vector2(
			randf_range(Limites.IZQUIERDA + margen, Limites.DERECHA - margen),
			randf_range(Limites.ARRIBA + margen, Limites.ABAJO - margen)
		)
		
		if jugador != null and punto.distance_to(jugador.global_position) < distancia_minima_jugador:
			continue
		
		if _esta_libre(punto):
			return punto
	
	return Vector2.INF

func _esta_libre(punto: Vector2) -> bool:
	_consulta.transform = Transform2D(0.0, punto)
	var espacio := get_viewport().world_2d.direct_space_state
	return espacio.intersect_shape(_consulta, 1).is_empty()
