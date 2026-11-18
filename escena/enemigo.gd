class_name Enemigo
extends CharacterBody2D

const VELOCIDAD_BASE: float = 128.0

#Separacion entre enemigos: ya no chocan entre si, este empuje evita que se apilen
const RADIO_SEPARACION: float = 16.0
const FUERZA_SEPARACION: float = 90.0
#Solape que se tolera antes de empujar (evita temblar cuando ya estan parados)
const SOLAPE_TOLERADO: float = 4.0

#Mitad del cuerpo visible del jugador (su sprite es de 48x48 y el dibujo ocupa unos 27x46)
const MEDIO_JUGADOR: Vector2 = Vector2(13.5, 23.0)

#Cuanto se mete el borde del enemigo agrandado dentro del jugador al detenerse
const PENETRACION: float = 6.0

#Margen extra para atacar: evita que un pequeño empujón cancele el ataque
const MARGEN_ATAQUE: float = 10.0

#Cuanto retrocede al recibir un golpe y cuanto tarda en frenar
const IMPULSO_RETROCESO: float = 160.0
const FRENO_RETROCESO: float = 900.0

@export var velocidad: float = VELOCIDAD_BASE

#Distancia a la que se detiene un enemigo de tamaño normal (los agrandados paran al tocar al jugador)
@export var distancia_contacto: float = 10.0

#Daño que hace al jugador y cada cuanto (el generador lo ajusta por tipo)
@export var dano := 5
@export var intervalo_ataque := 1.5

#Referencia al nodo de la animación
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

@onready var vida: Vida = $Vida
@onready var barra: BarraVida = $BarraVida

var objetivo: Node2D = null

#Escala que se le dio con configurar() y mitad del dibujo de cada animacion (cache)
var _escala := Vector2.ONE
var _medios_visibles := {}

#Cuanto le frenan los otros enemigos por solaparse (0 = libre, 1 = totalmente tapado)
var _solape := 0.0

#Tiempo acumulado pegado al jugador y retroceso pendiente
var _tiempo_ataque := 0.0
var _empuje := Vector2.ZERO

func _ready() -> void:
	add_to_group("enemigos")
	_buscar_objetivo()
	vida.cambio.connect(_on_vida_cambio)
	vida.murio.connect(_morir)
	barra.actualizar(vida.actual, vida.maximo)
	#Empieza cargado: el primer golpe al entrar en contacto es inmediato
	_tiempo_ataque = intervalo_ataque

func configurar(frames: SpriteFrames, escala := Vector2.ONE, vida_maxima := 40, dano_ := 5) -> void:
	var sprite := $AnimatedSprite2D as AnimatedSprite2D
	sprite.sprite_frames = frames
	scale = escala
	_escala = escala
	_medios_visibles.clear()
	
	#Se usan $ directos porque configurar() corre antes de add_child() y las @onready aun no existen
	var vida_nodo := $Vida as Vida
	vida_nodo.maximo = vida_maxima
	vida_nodo.actual = vida_maxima
	dano = dano_
	
	var barra_nodo := $BarraVida as BarraVida
	barra_nodo.configurar(28.0 * sqrt(escala.x))
	barra_nodo.actualizar(vida_nodo.actual, vida_nodo.maximo)

func _buscar_objetivo() -> void:
	objetivo = get_tree().get_first_node_in_group("jugador") as Node2D

#Centro del hitbox en coordenadas globales. El CollisionShape2D esta desplazado
#respecto al origen del sprite (y escalado en el boss), asi que no vale global_position
func centro_colision() -> Vector2:
	var forma := get_node_or_null("CollisionShape2D") as Node2D
	return forma.global_position if forma != null else global_position

func _on_vida_cambio(actual: int, maximo: int) -> void:
	barra.actualizar(actual, maximo)

#Devuelve true si el golpe entra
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

func detener_para_muerte() -> void:
	set_physics_process(false)
	$CollisionShape2D.set_deferred("disabled", true)
	remove_from_group("enemigos")
	if is_instance_valid(barra):
		barra.visible = false

func _morir() -> void:
	set_physics_process(false)
	$CollisionShape2D.set_deferred("disabled", true)
	remove_from_group("enemigos")
	barra.visible = false
	
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.25)
	tween.tween_callback(queue_free)

#Movimiento persigue al jugador y choca con el resto del mundo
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
	var separacion := _separacion()
	
	var distancia := hacia.length()
	var distancia_contacto_actual := _distancia_contacto(direccion)
	var en_contacto := distancia <= distancia_contacto_actual
	#Se ataca con margen extra: los empujones de los otros enemigos dejan al
	#enemigo justo fuera de la distancia de contacto y el ataque no salia nunca
	var en_rango_ataque := distancia <= distancia_contacto_actual + MARGEN_ATAQUE
	
	var acercamiento := direccion * velocidad
	#Dentro de la distancia de contacto ya no se acerca
	if en_contacto:
		acercamiento = Vector2.ZERO
	#El que esta tapado por otros frena: asi se reparten en vez de apilarse
	velocity = acercamiento * (1.0 - _solape) + separacion + _empuje
	
	#El retroceso se va frenando
	_empuje = _empuje.move_toward(Vector2.ZERO, FRENO_RETROCESO * delta)
	
	#Mueve al enemigo y procesa los choques
	move_and_slide()
	
	#Limites mapa
	position = Limites.limitar(position)
	
	#Ataque periodico mientras esta pegado al jugador
	#Se carga siempre, tambien mientras persigue fuera de rango: asi el primer
	#golpe sale en cuanto entra en contacto en vez de esperar 1.2 s
	_tiempo_ataque = minf(_tiempo_ataque + delta, intervalo_ataque)
	if en_rango_ataque and _tiempo_ataque >= intervalo_ataque:
		_tiempo_ataque = 0.0
		_atacar_jugador()
	
	# Animacion segun dirección
	Animaciones.reproducir(animated_sprite, Animaciones.de_direccion(direccion))

func _atacar_jugador() -> void:
	if objetivo != null and objetivo.has_method("recibir_dano"):
		objetivo.recibir_dano(dano, global_position)

#Los enemigos agrandados se detienen cuando el borde de su dibujo toca el del jugador
func _distancia_contacto(direccion: Vector2) -> float:
	#Los normales mantienen la distancia fija de siempre
	if _escala == Vector2.ONE:
		return distancia_contacto
	
	var medio := _medio_visible(animated_sprite.animation)
	if medio == Vector2.ZERO:
		return distancia_contacto
	
	#Distancia al borde de cada rectangulo (el del enemigo y el del jugador) en esa direccion
	var dx := maxf(absf(direccion.x), 0.001)
	var dy := maxf(absf(direccion.y), 0.001)
	var borde_enemigo := minf(medio.x / dx, medio.y / dy)
	var borde_jugador := minf(MEDIO_JUGADOR.x / dx, MEDIO_JUGADOR.y / dy)
	return borde_enemigo + borde_jugador - PENETRACION

#Mitad del dibujo ya escalado, sin contar el relleno transparente del PNG
func _medio_visible(anim: StringName) -> Vector2:
	if _medios_visibles.has(anim):
		return _medios_visibles[anim]
	
	var mitad := Vector2.ZERO
	var frames := animated_sprite.sprite_frames
	if frames != null and frames.has_animation(anim):
		var textura := frames.get_frame_texture(anim, 0)
		if textura != null:
			mitad = textura.get_image().get_used_rect().size * 0.5 * animated_sprite.scale * scale
	
	_medios_visibles[anim] = mitad
	return mitad

#Cache compartido: la lista de enemigos cambia poco y get_nodes_in_group aloca cada vez
static var _cache_frame_enemigos := -1
static var _cache_lista_enemigos: Array = []

#Devuelve la lista de enemigos cacheada por frame de fisica
static func lista_enemigos_cached(arbol: SceneTree) -> Array:
	var frame := Engine.get_physics_frames()
	if frame != _cache_frame_enemigos:
		_cache_frame_enemigos = frame
		_cache_lista_enemigos = arbol.get_nodes_in_group("enemigos")
	return _cache_lista_enemigos

#Empuje para apartarse de los otros enemigos (ya no colisionan entre ellos)
func _separacion() -> Vector2:
	var empuje := Vector2.ZERO
	_solape = 0.0
	for nodo in lista_enemigos_cached(get_tree()):
		var otro := nodo as Node2D
		if otro == null or otro == self:
			continue
		
		#Cuerpo de cada uno segun su escala: el boss ocupa mucho mas que un virus
		var contacto := RADIO_SEPARACION * (scale.x + otro.scale.x)
		var diferencia := global_position - otro.global_position
		#Comparacion al cuadrado para evitar sqrt en el caso comun (lejos)
		var dist_sq := diferencia.length_squared()
		if dist_sq >= contacto * contacto:
			continue
		var distancia := sqrt(dist_sq)
		
		var solape := contacto - distancia - SOLAPE_TOLERADO
		if solape <= 0.0:
			continue
		_solape = maxf(_solape, solape / contacto)
		
		#El mas pequeño se aparta mas y el grande casi no se mueve
		var peso := otro.scale.x / (scale.x + otro.scale.x)
		if distancia < 0.001:
			#Mismo punto: apartarse en una direccion cualquiera
			diferencia = Vector2.RIGHT.rotated(randf() * TAU)
			distancia = 0.001
		
		empuje += diferencia / distancia * (solape / contacto) * FUERZA_SEPARACION * peso
	
	return empuje.limit_length(FUERZA_SEPARACION)
