extends CharacterBody2D

const VELOCIDAD = 200.0

#Al tocar un enemigo el jugador se mueve mas lento
@export var factor_ralentizacion := 0.8

#Ataque melee
@export var dano_melee := 25
@export var cooldown_melee := 0.5
@export var alcance_melee := 22.0

#Jeringa automatica
@export var escena_proyectil: PackedScene
@export var intervalo_disparo := 1.5
@export var alcance_disparo := 320.0
@export var dano_proyectil := 20
@export var velocidad_proyectil := 420.0

#Referencia al nodo de la animación
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

#Detecta enemigos en contacto (no bloquean el movimiento)
@onready var detector_enemigos: Area2D = $DetectorEnemigos

@onready var camara: Camera2D = $Camera2D

@onready var vida: Vida = $Vida
@onready var golpe: Area2D = $Golpe
@onready var temporizador_disparo: Timer = $TemporizadorDisparo

#Enemigos que estan tocando el detector
var enemigos_en_contacto := 0

#Ultima direccion de movimiento (para el melee y la jeringa)
var _ultima_direccion := Vector2.DOWN
var _puede_atacar := true
#True mientras se reproduce la pose de golpe melee
var _atacando := false
#Enemigos ya golpeados en el swing actual (evita dobles golpes)
var _enemigos_golpeados: Array = []

#Parpadeo al recibir daño: se reutiliza para que varios golpes seguidos no
#creen tweens compitiendo por el mismo canal de alpha
var _tween_parpadeo: Tween = null

func _ready() -> void:
	#Los limites viven en Limites, no en la escena
	Limites.aplicar_limites_camara(camara)
	detector_enemigos.body_entered.connect(_on_detector_enemigos_body_entered)
	detector_enemigos.body_exited.connect(_on_detector_enemigos_body_exited)
	golpe.body_entered.connect(_on_golpe_body_entered)
	temporizador_disparo.timeout.connect(_disparar)
	temporizador_disparo.start(intervalo_disparo)
	vida.murio.connect(_on_vida_murio)
	animated_sprite.animation_finished.connect(_on_animacion_terminada)
	
	#Cono de golpe de 90 grados hacia donde mira el jugador
	var radio_golpe := alcance_melee + 8.0
	var forma_golpe := ConvexPolygonShape2D.new()
	var puntos := PackedVector2Array()
	puntos.append(Vector2.ZERO)
	puntos.append(Vector2(cos(deg_to_rad(45.0)), sin(deg_to_rad(45.0))) * radio_golpe)
	puntos.append(Vector2(cos(deg_to_rad(-45.0)), sin(deg_to_rad(-45.0))) * radio_golpe)
	forma_golpe.points = puntos
	($Golpe.get_node("CollisionShape2D") as CollisionShape2D).shape = forma_golpe
	
	#Efecto visual de slash (procedural, sin asset externo)
	var slash := Line2D.new()
	slash.name = "Slash"
	slash.width = 6.0
	slash.default_color = Color(1.0, 0.95, 0.6, 0.9)
	slash.visible = false
	for i in range(8):
		var a := deg_to_rad(-45.0 + 90.0 * float(i) / 7.0)
		slash.add_point(Vector2(cos(a), sin(a)) * 24.0)
	add_child(slash)

func _on_detector_enemigos_body_entered(_body: Node2D) -> void:
	enemigos_en_contacto += 1

func _on_detector_enemigos_body_exited(_body: Node2D) -> void:
	enemigos_en_contacto = maxi(enemigos_en_contacto - 1, 0)

#Movimiento
func _physics_process(_delta: float) -> void:
	var entrada := Vector2(
		Input.get_axis("izquierda", "derecha"),
		Input.get_axis("arriba", "abajo")
	)
	
	#Al tocar un enemigo se ralentiza
	var velocidad_actual := VELOCIDAD
	if enemigos_en_contacto > 0:
		velocidad_actual *= factor_ralentizacion
	
	if entrada != Vector2.ZERO:
		#Normalizado para que no aumente la velocidad en diagonal
		velocity = entrada.normalized() * velocidad_actual
		_ultima_direccion = entrada.normalized()
	else:
		velocity.x = move_toward(velocity.x, 0.0, VELOCIDAD)
		velocity.y = move_toward(velocity.y, 0.0, VELOCIDAD)
	
	#Mueve al personaje y procesa los choques
	move_and_slide()
	
	#Limites mapa
	position = Limites.limitar(position)
	
	#Animacion segun la entrada (no la velocidad, para que no parpadee contra las paredes)
	#Durante el golpe melee se mantiene la pose de ataque
	if not _atacando:
		Animaciones.reproducir(animated_sprite, Animaciones.de_direccion(entrada, true))
	
	if Input.is_action_just_pressed("atacar"):
		_atacar()

#Devuelve true si el golpe entra (los i-frames viven en Vida)
func recibir_dano(cantidad := 1, _desde := Vector2.ZERO) -> bool:
	if not vida.recibir(cantidad):
		return false
	
	#Al morir ya hay otro tween para el fade
	if vida.esta_vivo():
		_parpadear()
	
	return true

func _parpadear() -> void:
	if _tween_parpadeo != null and _tween_parpadeo.is_valid():
		_tween_parpadeo.kill()
	
	_tween_parpadeo = create_tween()
	_tween_parpadeo.tween_property(animated_sprite, "modulate:a", 0.3, 0.08)
	_tween_parpadeo.tween_property(animated_sprite, "modulate:a", 1.0, 0.08)
	_tween_parpadeo.set_loops(3)

func _atacar() -> void:
	if not _puede_atacar or not vida.esta_vivo():
		return
	
	_puede_atacar = false
	_atacando = true
	_enemigos_golpeados.clear()
	
	golpe.position = Vector2.ZERO
	golpe.rotation = _ultima_direccion.angle()
	golpe.monitoring = true
	
	#Asegura que todos los enemigos ya solapados reciban el golpe
	await get_tree().physics_frame
	for body in golpe.get_overlapping_bodies():
		_on_golpe_body_entered(body)
	
	#Pose de golpe melee: dura todo el cooldown
	animated_sprite.speed_scale = 1.0 / cooldown_melee
	animated_sprite.play(Animaciones.de_direccion_ataque(_ultima_direccion, true))
	
	#Efecto visual de slash
	if has_node("Slash"):
		var slash := $Slash as Node2D
		slash.visible = true
		slash.rotation = _ultima_direccion.angle()
		slash.scale = Vector2.ONE
		slash.modulate.a = 1.0
		var tween_slash := create_tween()
		tween_slash.tween_property(slash, "scale", Vector2(1.3, 1.3), 0.15)
		tween_slash.parallel().tween_property(slash, "modulate:a", 0.0, 0.15)
		tween_slash.tween_callback(func():
			slash.visible = false
			slash.scale = Vector2.ONE
		)
	
	#Golpe visual corto (squash)
	var tween := create_tween()
	tween.tween_property(animated_sprite, "scale", Vector2(1.12, 0.92), 0.06)
	tween.tween_property(animated_sprite, "scale", Vector2.ONE, 0.1)
	
	await get_tree().create_timer(0.1).timeout
	golpe.monitoring = false
	await get_tree().create_timer(cooldown_melee).timeout
	_puede_atacar = true

func _on_golpe_body_entered(body: Node2D) -> void:
	if not (body is Enemigo):
		return
	if body in _enemigos_golpeados:
		return
	_enemigos_golpeados.append(body)
	(body as Enemigo).recibir_dano(dano_melee, global_position)

func _disparar() -> void:
	if not vida.esta_vivo() or escena_proyectil == null:
		return
	
	var direccion := _direccion_disparo()
	var proyectil := escena_proyectil.instantiate()
	get_parent().add_child(proyectil)
	proyectil.configurar(direccion, dano_proyectil, velocidad_proyectil)
	#Nace cerca del jugador: si naciera mas alla del enemigo pegado (18 px) la
	#jeringa aparecia detras de el y lo atravesaba sin tocarlo
	proyectil.global_position = global_position + direccion * 6.0

#Apunta al enemigo mas cercano dentro del alcance; si no hay, hacia donde mira
func _direccion_disparo() -> Vector2:
	var mejor_centro := Vector2.ZERO
	var mejor_distancia := alcance_disparo
	var encontrado := false
	
	for nodo in get_tree().get_nodes_in_group("enemigos"):
		var enemigo := nodo as Enemigo
		if enemigo == null or enemigo.vida == null or not enemigo.vida.esta_vivo():
			continue
		
		#Se apunta al centro del hitbox, no al origen del sprite (esta desplazado)
		var centro := enemigo.centro_colision()
		var distancia := global_position.distance_to(centro)
		if distancia < mejor_distancia:
			mejor_centro = centro
			mejor_distancia = distancia
			encontrado = true
	
	if encontrado:
		return (mejor_centro - global_position).normalized()
	
	return _ultima_direccion

func _on_animacion_terminada() -> void:
	if String(animated_sprite.animation).begins_with("ataque_"):
		_atacando = false
		animated_sprite.speed_scale = 1.0

func _on_vida_murio() -> void:
	set_physics_process(false)
	detector_enemigos.set_deferred("monitoring", false)
	temporizador_disparo.stop()
	$CollisionShape2D.set_deferred("disabled", true)
	
	var tween := create_tween()
	tween.tween_property(animated_sprite, "modulate", Color(1.0, 0.2, 0.2, 0.0), 0.5)
