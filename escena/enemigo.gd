class_name Enemigo
extends CharacterBody2D

const VELOCIDAD_BASE: float = 128.0

#Separacion entre enemigos para que no se apilen
const RADIO_SEPARACION: float = 16.0
const FUERZA_SEPARACION: float = 90.0
#Solape antes de empujar entre enemigos
const SOLAPE_TOLERADO: float = 4.0

#Margen extra de ataque: evita que los empujones cancelen ataques
const MARGEN_ATAQUE: float = 10.0

#Cuanto retrocede al recibir un golpe y cuanto tarda en frenar
const IMPULSO_RETROCESO: float = 160.0
const FRENO_RETROCESO: float = 900.0

@export var velocidad: float = VELOCIDAD_BASE
@export var distancia_contacto: float = 10.0
@export var dano := 5
@export var intervalo_ataque := 1.5

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var vida: Vida = $Vida
@onready var barra: BarraVida = $BarraVida

var objetivo: Node2D = null

#Cuanto le frenan los otros enemigos por solaparse (0 = libre, 1 = totalmente tapado)
var _solape := 0.0

#Tiempo acumulado pegado al jugador y retroceso pendiente
var _tiempo_ataque := 0.0
var _empuje := Vector2.ZERO

#Apunta al enemigo en la lista enemigos y busca al jugador
func _ready() -> void:
	add_to_group("enemigos")
	_buscar_objetivo()
	vida.cambio.connect(_on_vida_cambio)
	vida.murio.connect(_morir)
	_tiempo_ataque = intervalo_ataque

#Aplica aspecto, vida y daño del tipo de enemigo
func configurar(frames: SpriteFrames, escala := Vector2.ONE, vida_maxima := 40, dano_ := 5) -> void:
	var sprite := $AnimatedSprite2D as AnimatedSprite2D
	sprite.sprite_frames = frames
	scale = escala
	#Distancia de parada boss
	if escala != Vector2.ONE:
		distancia_contacto = 76.0
	var vida_nodo := $Vida as Vida
	vida_nodo.maximo = vida_maxima
	vida_nodo.actual = vida_maxima
	dano = dano_
	var barra_nodo := $BarraVida as BarraVida
	barra_nodo.configurar(28.0 * sqrt(escala.x), 30.0 if escala == Vector2.ONE else 64.0)

func _buscar_objetivo() -> void:
	objetivo = get_tree().get_first_node_in_group("jugador") as Node2D

#Punto de colisión del enemigo pra la dirección que se le da al proyectil
func centro_colision() -> Vector2:
	var forma := get_node_or_null("CollisionShape2D") as Node2D
	return forma.global_position if forma != null else global_position

func _on_vida_cambio(actual: int, maximo: int) -> void:
	barra.actualizar(actual, maximo)

#Enemigo recibe golpe: resta vida, retroceso y parpadeo rojo
func recibir_dano(cantidad := 1, desde := Vector2.ZERO) -> bool:
	if not vida.recibir(cantidad):
		return false
	if desde != Vector2.ZERO:
		_empuje = (global_position - desde).normalized() * IMPULSO_RETROCESO
	_parpadear()
	return true

func _parpadear() -> void:
	animated_sprite.modulate = Color(1.0, 0.35, 0.35)
	var tween := create_tween()
	tween.tween_property(animated_sprite, "modulate", Color.WHITE, 0.12)

#XP que da el enemigo, se deriva de la vida
func experiencia() -> int:
	return maxi(1, roundi(vida.maximo / 4.0))

#Al morir, el enemigo da XP, se hace trasparente y desaparece
func _morir() -> void:
	set_physics_process(false)
	$CollisionShape2D.set_deferred("disabled", true)
	remove_from_group("enemigos")
	barra.visible = false
	
	if is_instance_valid(objetivo) and objetivo.has_method("agregar_experiencia"):
		objetivo.agregar_experiencia(experiencia())
	
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.25)
	tween.tween_callback(queue_free)

#Localiza al jugador si no lo tiene ya localizado
func _physics_process(delta: float) -> void:
	if not is_instance_valid(objetivo):
		objetivo = null
		_buscar_objetivo()
		if objetivo == null:
			velocity = Vector2.ZERO
			return
	
	#Se detiene al contacto
	var hacia := objetivo.global_position - global_position
	var direccion := hacia.normalized()
	var separacion := _separacion()		#Para evitar que se apilen
	
	var distancia := hacia.length()
	var en_contacto := distancia <= distancia_contacto
	#Se ataca con margen extra para que el empujon entre enemigos no cancele los ataques
	var en_rango_ataque := distancia <= distancia_contacto + MARGEN_ATAQUE
	
	var acercamiento := direccion * velocidad
	if en_contacto:
		acercamiento = Vector2.ZERO
	#El que esta tapado por otros frena, asi se reparten en vez de apilarse
	velocity = acercamiento * (1.0 - _solape) + separacion + _empuje
	
	#El retroceso se va frenando
	_empuje = _empuje.move_toward(Vector2.ZERO, FRENO_RETROCESO * delta)
	
	#Mueve al enemigo y procesa los choques
	move_and_slide()
	
	#Limites mapa sin colision
	position = Limites.limitar(position)
	
	#Ataque periodico mientras esta pegado al jugador
	_tiempo_ataque = minf(_tiempo_ataque + delta, intervalo_ataque)
	if en_rango_ataque and _tiempo_ataque >= intervalo_ataque:
		_tiempo_ataque = 0.0
		_atacar_jugador()
	
	Animaciones.reproducir(animated_sprite, Animaciones.de_direccion(direccion))

func _atacar_jugador() -> void:
	if objetivo != null and objetivo.has_method("recibir_dano"):
		objetivo.recibir_dano(dano, global_position)

#Guarda en cache la lista de enemigos para no generarla constantemente
static var _cache_frame_enemigos := -1
static var _cache_lista_enemigos: Array = []

#Devuelve la lista de enemigos
static func lista_enemigos_cached(arbol: SceneTree) -> Array:
	var frame := Engine.get_physics_frames()
	if frame != _cache_frame_enemigos:
		_cache_frame_enemigos = frame
		_cache_lista_enemigos = arbol.get_nodes_in_group("enemigos")
	return _cache_lista_enemigos

#Empuje para apartarse de los otros enemigos
func _separacion() -> Vector2:
	var empuje := Vector2.ZERO
	_solape = 0.0
	for nodo in lista_enemigos_cached(get_tree()):
		var otro := nodo as Node2D
		if otro == null or otro == self:
			continue
		
		var contacto := RADIO_SEPARACION * (scale.x + otro.scale.x)
		var diferencia := global_position - otro.global_position
		var dist_sq := diferencia.length_squared()
		if dist_sq >= contacto * contacto:
			continue
		var distancia := sqrt(dist_sq)
		
		var solape := contacto - distancia - SOLAPE_TOLERADO
		if solape <= 0.0:
			continue
		_solape = maxf(_solape, solape / contacto)
		
		#El mas pequeño se aparta mas y el grande menos
		var peso := otro.scale.x / (scale.x + otro.scale.x)
		if distancia < 0.001:
			diferencia = Vector2.RIGHT.rotated(randf() * TAU)
			distancia = 0.001
		
		empuje += diferencia / distancia * (solape / contacto) * FUERZA_SEPARACION * peso
	
	return empuje.limit_length(FUERZA_SEPARACION)
